// @ts-nocheck
/**
 * Discord → Discord（语言频道互通）的格式化辅助。
 *
 * 背景：之前的实现只处理 text / img 两种元素，@ 提及被直接丢弃，
 * 图片则拼成 `![](cdn-url)` 塞进正文 —— 结果副本里只剩一段难看的
 * CDN 链接，而且没人知道原消息 @ 了谁。本模块负责：
 *   · 把 at 元素解析成「频道里看到的名字」（优先服务器昵称），包成行内代码；
 *   · 收集 img 元素，由调用方下载后作为附件上传，而不是贴链接。
 */
import type { Bot } from "koishi";
import { getBinary, logger } from "../utils";

export interface DiscordRelayImage {
  src: string;
  file?: string;
}

const CACHE_TTL_MS = 5 * 60 * 1000;
export const MAX_RELAY_FILES = 10;

const memberLabelCache = new Map<string, { label: string; expiresAt: number }>();
const guildRoleCache = new Map<string, { byId: Map<string, string>; expiresAt: number }>();

export function __resetDiscordRelayCacheForTest(): void {
  memberLabelCache.clear();
  guildRoleCache.clear();
}

/**
 * 把显示名包成行内代码：`@名字`。
 *
 * 与 QQ → Discord 的 @ 表现保持一致（QQ 侧也是 `@名字`），
 * 且行内代码不会被 Discord 解析成真正的 mention，所以不会 ping 到人。
 * 反引号换成 '，防止名字里的反引号把代码块截断。
 */
export function formatMentionCode(name: string): string {
  const safe = String(name ?? "")
    .replace(/[\r\n\t]+/g, " ")
    .replace(/`/g, "'")
    .replace(/\s+/g, " ")
    .trim();
  return safe ? `\`@${safe}\`` : "";
}

async function lookupRoleName(dcBot: Bot, guildId: string, roleId: string): Promise<string | null> {
  const now = Date.now();
  let entry = guildRoleCache.get(guildId);
  if (!entry || entry.expiresAt <= now) {
    const byId = new Map<string, string>();
    try {
      const res = typeof (dcBot as any).getGuildRoleList === "function"
        ? await (dcBot as any).getGuildRoleList(guildId)
        : await (dcBot as any).internal.getGuildRoles(guildId);
      const list = Array.isArray(res) ? res : res?.data ?? [];
      for (const role of list) {
        if (role?.id) byId.set(String(role.id), String(role.name ?? role.id));
      }
    } catch (error) {
      logger.debug(`[DC→DC] 无法读取服务器身份组列表 ${guildId}：${error}`);
    }
    if (byId.size > 0) {
      entry = { byId, expiresAt: now + CACHE_TTL_MS };
      guildRoleCache.set(guildId, entry);
    }
  }
  return entry?.byId.get(roleId) ?? null;
}

/**
 * 解析 at 元素的显示名。
 *
 * 适配器产出的形状（@satorijs/adapter-discord decodeMessage）：
 *   · 用户提及：<at id="用户ID" name="用户名"/>
 *   · 身份组提及：<at role="身份组ID"/>
 *   · @everyone / @here：<at type="all"/> / <at type="here"/>
 *
 * 用户优先用服务器昵称，其次全局显示名，再其次用户名 —— 与 Discord 频道里
 * 看到的名字一致。解析失败时退回元素自带的用户名 / ID，绝不把提及丢掉。
 */
export async function resolveDiscordMentionLabel(dcBot: Bot, guildId: string, attrs: any): Promise<string> {
  const type = attrs?.type;
  if (type === "all") return "everyone";
  if (type === "here") return "here";

  if (attrs?.role || type === "role") {
    const roleId = String(attrs.role ?? attrs.id ?? "");
    if (roleId && guildId) {
      const roleName = await lookupRoleName(dcBot, guildId, roleId);
      if (roleName) return roleName;
    }
    return attrs?.name ? String(attrs.name) : roleId || "未知身份组";
  }

  const userId = attrs?.id ? String(attrs.id) : "";
  if (!userId) return attrs?.name ? String(attrs.name) : "未知用户";

  const key = `${guildId ?? ""}:${userId}`;
  const now = Date.now();
  const cached = memberLabelCache.get(key);
  if (cached && cached.expiresAt > now) return cached.label;

  let label = "";
  let resolved = false;
  try {
    if (guildId) {
      const member = await (dcBot as any).internal.getGuildMember(guildId, userId);
      label = member?.nick || member?.user?.global_name || member?.user?.username || "";
      if (label) resolved = true;
    }
  } catch (error) {
    logger.debug(`[DC→DC] 无法获取成员昵称 ${userId}：${error}`);
  }
  if (!label) {
    try {
      const user = await (dcBot as any).internal.getUser(userId);
      label = user?.global_name || user?.username || user?.nick || user?.name || "";
      if (label) resolved = true;
    } catch (error) {
      logger.debug(`[DC→DC] 无法获取用户信息 ${userId}：${error}`);
    }
  }
  if (!label) label = attrs?.name || userId;
  if (resolved) memberLabelCache.set(key, { label, expiresAt: now + CACHE_TTL_MS });
  return label;
}

/** 收集正文（含非 ping 的 @ 显示名）与待上传图片。 */
export async function collectDiscordRelayParts(
  dcBot: Bot,
  guildId: string,
  elements: any[],
): Promise<{ text: string; images: DiscordRelayImage[] }> {
  let text = "";
  const images: DiscordRelayImage[] = [];
  for (const element of elements ?? []) {
    switch (element?.type) {
      case "text":
        text += element.attrs?.content ?? "";
        break;
      case "at": {
        const label = await resolveDiscordMentionLabel(dcBot, guildId, element.attrs ?? {});
        text += formatMentionCode(label);
        break;
      }
      case "img": {
        const src = element.attrs?.src || element.attrs?.proxy_url;
        if (src) images.push({ src, file: element.attrs?.file });
        break;
      }
      default:
        // face（自定义表情）等按既有策略不跨频道搬运。
        break;
    }
  }
  return { text, images };
}

/**
 * 下载并塞进 webhook 表单。与 QQ → Discord 的 appendImage 同样的容错：
 * 下载失败重试一次、超限/超过 10 个则计入 skipped，由调用方给出跳转提示。
 * 绝不把原始 CDN 链接拼回正文。
 */
export async function appendDiscordRelayImages(
  form: FormData,
  images: DiscordRelayImage[],
  http: any,
  limitBytes?: number,
  maxFiles: number = MAX_RELAY_FILES,
): Promise<{ uploaded: number; skipped: number }> {
  let uploaded = 0;
  let skipped = 0;
  for (const image of images) {
    if (uploaded >= maxFiles) {
      skipped++;
      continue;
    }
    let [blob, type, error] = await getBinary(image.src, http);
    if (!blob || !type) {
      await new Promise((resolve) => setTimeout(resolve, 500));
      [blob, type, error] = await getBinary(image.src, http);
    }
    if (!blob || !type) {
      skipped++;
      logger.warn(`[DC→DC] 图片下载失败（跳过）：${error ?? "未知原因"} | ${String(image.src).slice(0, 140)}`);
      continue;
    }
    const size = Number((blob as any).size ?? 0);
    if (limitBytes && size > limitBytes) {
      skipped++;
      logger.warn(`[DC→DC] 图片超过上传上限（${size} > ${limitBytes}），跳过：${String(image.src).slice(0, 140)}`);
      continue;
    }
    const ext = (String(type).split("/")[1] || "jpg").replace(/[^a-zA-Z0-9]/g, "") || "jpg";
    const original = typeof image.file === "string" && image.file.trim()
      ? image.file.trim().split(/[\\/]/).pop()
      : "";
    const filename = original && original.length <= 120 ? original : `image-${Date.now()}-${uploaded}.${ext}`;
    form.append(`files[${uploaded}]`, blob, filename);
    uploaded++;
  }
  return { uploaded, skipped };
}

/** 图片没能转发时的提示文字，按目标频道语言给出并链接到原消息。 */
export function imageRelayFallbackNotice(targetLang: string, count: number, jumpUrl: string): string {
  const n = Math.max(1, count);
  const lang = String(targetLang || "").toLowerCase();
  let text: string;
  if (lang.startsWith("zh")) text = `${n} 张图片未能转发，请前往原频道查看`;
  else if (lang.startsWith("ja")) text = `${n} 枚の画像を転送できませんでした。元のチャンネルで確認してください`;
  else if (lang.startsWith("ko")) text = `${n}개의 이미지를 전송하지 못했습니다. 원래 채널에서 확인하세요`;
  else text = `${n} image(s) could not be forwarded — see the original message`;
  return jumpUrl ? `[${text}](${jumpUrl})` : text;
}
