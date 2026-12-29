import { Bot, Context, h } from "koishi";
import sharp from "sharp";
import { BasicType, Config } from "./config";
import { getBinary, logger, toDataUrl } from "./utils";

export interface BridgeRoute {
  from: BasicType;
  to: BasicType;
}

export interface BridgeMessageRecord {
  fromMessageId: string;
  fromPlatform: string;
  fromChannelId: string;
  fromSenderId: string;
  fromSenderName: string;
  toMessageId: string;
  toPlatform: string;
  toChannelId: string;
  onebotRealMessageId: string;
}

export interface DiscordRouteChannel {
  routeChannelId: string;
  thread?: {
    id: string;
    name: string;
    parentName?: string;
  };
}

export function findBridgeRoutes(config: Config, platform: string, selfId: string, channelId: string): BridgeRoute[] {
  const routes: BridgeRoute[] = [];

  for (const constant of config.constant ?? []) {
    if (!constant.enable) continue;

    for (const from of constant.from) {
      if (from.platform !== platform || from.self_id !== selfId || from.channel_id !== channelId) continue;

      for (const to of constant.to) {
        routes.push({ from, to });
      }
    }
  }

  return routes;
}

export function isBridgeableDiscordMessage(message): boolean {
  if (message?.type === undefined) return true;
  return [0, 19].includes(Number(message.type));
}

export async function isBridgeableDiscordChannelMessage(ctx: Context, selfId: string, channelId: string, message): Promise<boolean> {
  if (!isBridgeableDiscordMessage(message)) return false;
  if (message?.type !== undefined) return true;

  try {
    const data = await ctx.bots[`discord:${selfId}`].internal.getChannelMessage(channelId, message.id);
    return isBridgeableDiscordMessage(data);
  } catch (error) {
    logger.error(error);
    return true;
  }
}

export async function resolveDiscordRouteChannel(ctx: Context, config: Config, platform: string, selfId: string, channelId: string): Promise<DiscordRouteChannel> {
  if (platform !== "discord") return { routeChannelId: channelId };

  const dcBot = ctx.bots[`discord:${selfId}`];
  let channel;
  try {
    channel = await dcBot.internal.getChannel(channelId);
  } catch (error) {
    logger.error(error);
    return { routeChannelId: channelId };
  }
  const channelType = Number(channel.type);
  if (channelType === 12) return { routeChannelId: "" };
  if (findBridgeRoutes(config, platform, selfId, channelId).length > 0) return { routeChannelId: channelId };
  if (![10, 11].includes(channelType) || !channel.parent_id) return { routeChannelId: channelId };

  const routes = findBridgeRoutes(config, platform, selfId, channel.parent_id);
  if (routes.length === 0) return { routeChannelId: channelId };

  let parentName: string | undefined;
  if (config.show_discord_channel_name) {
    try {
      const parent = await dcBot.internal.getChannel(channel.parent_id);
      parentName = parent.name ?? channel.parent_id;
    } catch (error) {
      logger.error(error);
    }
  }

  return {
    routeChannelId: channel.parent_id,
    thread: {
      id: channelId,
      name: channel.name ?? channelId,
      parentName,
    },
  };
}

/* ------------------------------------------------------------------ */
/* 合并转发（QQ 聊天记录合并）的内容解析（改动 19）                     */
/* ------------------------------------------------------------------ */

/**
 * 把「合并转发的子消息」规整成上游 forward() 期望的形状：
 *   { sender: { user_id, ... }, message: [ { type, data }, ... ] }
 *
 * 为什么要规整：上游 forward() 直接 `for (const content of contents)` + `content["sender"]["user_id"]`
 * + `for (const element of content["message"])` —— 任何一条不符合这个形状都会整条消息炸掉。
 * 宁可跳过一条，也不要让一次合并转发把整个投递打断。
 */
export function normaliseForwardMessages(items: any): any[] {
  const list = Array.isArray(items) ? items : [];
  const out: any[] = [];
  for (const item of list) {
    if (!item) continue;

    // ① 标准形状：OneBot 的 forward node（有 message 数组）
    if (Array.isArray(item.message)) {
      out.push({
        sender: item.sender && typeof item.sender === "object" ? item.sender : {},
        message: item.message,
      });
      continue;
    }

    // ② 裸字符串：当成一条纯文本
    if (typeof item === "string") {
      out.push({ sender: {}, message: [{ type: "text", data: { text: item } }] });
      continue;
    }

    // ③ 单个 satori 元素（有的适配器会把内容给成 <text>/<image> 元素）
    const seg = satoriElementToSegment(item);
    if (seg) out.push({ sender: {}, message: [seg] });
  }
  return out;
}

/** 把 satori 元素粗转成 OneBot 段落；认不出就返回 null */
function satoriElementToSegment(element: any): any | null {
  const type = element && element.type;
  const attrs = (element && element.attrs) || {};
  if (type === "text") return { type: "text", data: { text: String(attrs.content ?? "") } };
  if (type === "img" || type === "image") return { type: "image", data: { url: String(attrs.src ?? "") } };
  if (type === "at") return { type: "at", data: { qq: String(attrs.id ?? "") } };
  return null;
}

/**
 * 解析一条「合并转发」元素的内容。
 *
 * ★ 关键背景（2026-09-17 实测踩到）：新版适配器（koishi-plugin-adapter-onebot 6.x + NapCat 4.x）
 *   **不再**把子消息内联进 `element.attrs.content`，只给一个 forward id；
 *   上游桥假定 attrs.content 就是数组 → `TypeError: contents is not iterable` →
 *   整条合并转发在 Discord 完全看不到。所以这里：
 *   ① 有内联 content 就用（老适配器/老行为）；
 *   ② 否则用 `get_forward_msg`（适配器已导出为 `getForwardMsg(id)`，返回 data.messages）去拉；
 *   ③ 拉不到就返回空数组 + 原因，调用方退化成一条纯文本提示，**不再抛异常**。
 */
export async function resolveForwardContents(session: any, element: any) {
  const attrs = (element && element.attrs) || {};

  const inline = attrs.content;
  if (Array.isArray(inline) && inline.length) {
    return { contents: normaliseForwardMessages(inline), source: "inline" };
  }

  const id = attrs.id ?? attrs.resId ?? attrs.res_id ?? (attrs.data && attrs.data.id);
  if (!id) {
    return { contents: [], source: "none", reason: "这个 forward 元素里既没有 content 也没有 id" };
  }

  const api: any = session?.onebot ?? session?.bot?.internal;
  const fn = api?.getForwardMsg ?? api?.get_forward_msg;
  if (typeof fn !== "function") {
    return { contents: [], source: "none", reason: "适配器没有暴露 getForwardMsg（取不到转发内容）" };
  }

  try {
    const res: any = await fn.call(api, String(id));
    const messages = Array.isArray(res) ? res : res && Array.isArray(res.messages) ? res.messages : [];
    if (!messages.length) return { contents: [], source: "api", reason: `get_forward_msg(${id}) 没返回任何子消息` };
    return { contents: normaliseForwardMessages(messages), source: "api" };
  } catch (error: any) {
    return { contents: [], source: "api", reason: `get_forward_msg(${id}) 失败：${describeDiscordError(error)}` };
  }
}

/** 取当前上下文中所有已注册的 bot（ctx.bots 是可迭代集合，别假设它是数组） */
function listBots(ctx: Context): any[] {
  const bots: any = (ctx as any).bots;
  if (!bots) return [];
  if (Array.isArray(bots)) return bots;

  const list: any[] = [];
  try {
    for (const bot of bots) list.push(bot);
  } catch (error) {
    // 不可迭代就当作没有 —— 调用方本来就有兜底
  }
  return list;
}

/** 找到当前上下文里的 discord bot（撤回同步等模块要用） */
export function findDiscordBot(ctx: Context): any {
  return listBots(ctx).find(
    (bot: any) => String(bot?.platform ?? "").startsWith("discord") && bot?.selfId,
  );
}

/**
 * 查 channel 表拿 guild_id；查不到就【反查一次并补录】。
 *
 * 为什么需要反查：Koishi 的 channel 表由适配器在收到该频道**第一条事件**时写入，
 * 所以刚接进来的频道（改动 11 加韩语频道时实测 3 次）在被转发第一条消息时还查不到，
 * 引用链接里就会缺 guild 段 —— https://discord.com/channels//CHANNEL/MESSAGE 这种，点不开。
 * 原实现只 warn 一句、等它自愈（确实会自愈，但那条链接已经发出去了）。
 *
 * 现在改成：查不到 → 直接问 Discord 要一次该频道 → 顺手 upsert 进 channel 表。
 * 只对 discord 平台做这件事（onebot 的 guildId 就是群号，本来由适配器写）。
 */
async function resolveGuildId(ctx: Context, platform: string, channelId: string): Promise<string> {
  try {
    const rows = await ctx.database.get("channel", { id: channelId });
    const known = rows[0]?.guildId;
    if (known) return known;
  } catch (error) {
    logger.warn(`读 channel 表失败：${describeDiscordError(error)}`);
  }

  if (!String(platform).startsWith("discord")) return "";

  const bot = findDiscordBot(ctx);
  if (!bot) return "";

  try {
    const channel = await bot.internal.getChannel(channelId);
    const guildId = channel?.guild_id ?? "";
    if (!guildId) return "";

    await ctx.database.upsert("channel", [{ id: channelId, platform: "discord", guildId }]);
    logger.info(`channel 表缺少 ${channelId}，已反查补录 guildId=${guildId}`);
    return guildId;
  } catch (error) {
    logger.warn(`反查频道 ${channelId} 的 guild 失败：${describeDiscordError(error)}`);
    return "";
  }
}

export async function createBridgeMessageRecord(ctx: Context, record: BridgeMessageRecord) {
  const fromGuildId = await resolveGuildId(ctx, record.fromPlatform, record.fromChannelId);
  const toGuildId = await resolveGuildId(ctx, record.toPlatform, record.toChannelId);

  if (!fromGuildId) logger.warn(`Failed to find guild for channel ${record.fromChannelId}`);
  if (!toGuildId) logger.warn(`Failed to find guild for channel ${record.toChannelId}`);

  await ctx.database.create("bridge_message", {
    timestamp: BigInt(Date.now()),
    from_message_id: record.fromMessageId,
    from_platform: record.fromPlatform,
    from_channel_id: record.fromChannelId,
    from_guild_id: fromGuildId,
    from_sender_id: record.fromSenderId,
    from_sender_name: record.fromSenderName,
    to_message_id: record.toMessageId,
    to_platform: record.toPlatform,
    to_channel_id: record.toChannelId,
    to_guild_id: toGuildId,
    onebot_real_message_id: record.onebotRealMessageId,
  });
}

export async function sendQQMessageWithRetry(qqbot: Bot, channelId: string, message: string, maxAttempts = 3): Promise<string[] | null> {
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await qqbot.sendMessage(channelId, message);
    } catch (error) {
      if (attempt >= maxAttempts) {
        logger.error(error);
        return null;
      }

      logger.info(`发送消息失败，正在重试... (${attempt}/${maxAttempts})`);
      await new Promise(resolve => setTimeout(resolve, 1000));
    }
  }

  return null;
}

export function getDiscordAvatarUrl(config: Config, avatarUrl: string | null, fallbackUrl: string): string {
  if (avatarUrl !== null) return fallbackUrl;

  let avatarColor = config.discord_default_avatar_color.toString();
  if (config.discord_default_avatar_color === 99) {
    avatarColor = Math.floor(Math.random() * 5).toString();
  }

  return `https://cdn.discordapp.com/embed/avatars/${avatarColor}.png`;
}

export async function createDiscordAvatarElement(ctx: Context, config: Config, avatar: string): Promise<any> {
  if (!config.show_discord_avatar) return "";
  if (config.file_processor !== "Koishi") return h.image(avatar);

  const [avatarBlob, avatarType, avatarError] = await getBinary(avatar, ctx.http);
  if (avatarError) {
    logger.error(avatarError);
    return null;
  }

  const avatarArrayBuffer = await avatarBlob.arrayBuffer();
  const resizedAvatar = await sharp(avatarArrayBuffer).resize(64, 64).toBuffer();

  return h.image(toDataUrl(resizedAvatar, avatarType));
}

export async function findDiscordToQQBot(ctx: Context, config: Config, fromChannelId: string, toChannelId: string): Promise<Bot | null> {
  for (const constant of config.constant ?? []) {
    if (!constant.enable) continue;

    for (const from of constant.from) {
      if (from.platform !== "discord") continue;

      for (const to of constant.to) {
        if (to.platform === "onebot" && to.channel_id === toChannelId) {
          const dcBot = ctx.bots[`discord:${from.self_id}`];
          let channel;
          try {
            channel = await dcBot.internal.getChannel(fromChannelId);
          } catch (error) {
            logger.error(error);
            continue;
          }
          const channelType = Number(channel.type);
          if (channelType === 12) continue;
          if (from.channel_id === fromChannelId) return ctx.bots[`${to.platform}:${to.self_id}`];
          if ([10, 11].includes(channelType) && channel.parent_id === from.channel_id) {
            return ctx.bots[`${to.platform}:${to.self_id}`];
          }
        }
      }
    }
  }

  return null;
}
/* ------------------------------------------------------------------ */
/* Discord 侧取消息的韧性：限流重试 + 引用失败降级                      */
/* ------------------------------------------------------------------ */

/**
 * 两条规则，都来自线上观测（2026-09-17 核查）：
 *
 * 1) 429 要重试。适配器的 HTTP 层不重试限流，_getMessage 一撞 429 就直接抛。
 *    网关断线重连后会把积压的 MESSAGE_UPDATE 一次性补发：实测 06:36:25 一秒内
 *    20 条一起进来、全部撞同一个频道的限流桶 → 全部作废（编辑同步就此丢失）。
 *    这里按 Discord 给的 retry_after 退避重试，最多 3 次、单次不超过 3s。
 *
 * 2) 引用取不到，不能连累整条消息。适配器 decodeMessage 只要看到
 *    message_reference 就会去取被引用消息（bot.getMessage(channel, id, false)），
 *    取不到（403 Missing Access / 已删除 / 被限流）会**抛出**，
 *    于是整条 MESSAGE_CREATE 会话一起作废 —— 那条消息在 QQ 侧彻底消失。
 *    这条路径确实在响：bot 对 citizen-announce / log 两个频道没有
 *    Read Message History 权限，任何人回复这两个频道里的消息都会打出一条 403。
 *    桥的引用另有 bridge_message 表兜底，所以这里降级成「无引用」继续投递。
 */
const MESSAGE_FETCH_MARK = Symbol.for("bridge-qq-discord.message-fetch-resilience");
const RATE_LIMIT_RE = /\[429\][\s\S]*?"retry_after"\s*:\s*([0-9.]+)/;
const MAX_RATE_LIMIT_ATTEMPTS = 3;

/** 从适配器抛出的 [429] 错误里取 retry_after（毫秒）；不是限流就返回 null */
export function retryAfterMs(error: any): number | null {
  const text = String(error?.message ?? error ?? "");
  if (!text.includes("[429]")) return null;

  const matched = RATE_LIMIT_RE.exec(text);
  const seconds = matched ? Number(matched[1]) : 1;
  if (!Number.isFinite(seconds) || seconds < 0) return null;

  // 留 120ms 余量；封顶 3s —— 宁可丢一次编辑同步，也不要让事件队列越堆越长
  return Math.min(Math.max(Math.ceil(seconds * 1000) + 120, 200), 3000);
}

/** 日志只留一行，不留整段堆栈 */
export function describeDiscordError(error: any): string {
  const first = String(error?.message ?? error ?? "").split("\n")[0];
  return first.length > 140 ? first.slice(0, 140) + "..." : first;
}

/**
 * 给一个 discord bot 装上上面两条规则。幂等：同一个 bot 只包一层。
 * 返回是否【本次装了】（已装过或不是 discord bot 都返回 false）。
 */
export function hardenDiscordMessageFetch(bot: any): boolean {
  if (!bot) return false;
  if (!String(bot.platform ?? "").startsWith("discord")) return false;
  if (bot[MESSAGE_FETCH_MARK]) return false;

  // 底层取消息：只对 429 重试。别的错误原样抛给调用方 ——
  // 尤其 403，那不是「等一下就好」，重试纯属浪费。
  const originalGetMessageById = typeof bot._getMessage === "function" ? bot._getMessage.bind(bot) : null;
  if (originalGetMessageById) {
    bot._getMessage = async (channelId: string, messageId: string) => {
      for (let attempt = 1; ; attempt++) {
        try {
          return await originalGetMessageById(channelId, messageId);
        } catch (error) {
          const wait = retryAfterMs(error);
          if (wait === null || attempt >= MAX_RATE_LIMIT_ATTEMPTS) throw error;

          logger.warn(
            `Discord 限流 [429]，${wait}ms 后重试取消息（第 ${attempt} 次）：${channelId}/${messageId}`,
          );
          await new Promise((resolve) => setTimeout(resolve, wait));
        }
      }
    };
  }

  // getMessage 是适配器解析引用时走的入口（它内部会再调 _getMessage，因此也吃上面的重试）。
  // 只有 recursive === false 这一种调用是适配器在解析「被引用消息」—— 那种调用失败要降级；
  // 本插件自己取被引用消息时走的是默认 recursive = true，失败仍按失败处理。
  const originalGetMessage = typeof bot.getMessage === "function" ? bot.getMessage.bind(bot) : null;
  if (originalGetMessage) {
    bot.getMessage = async (channelId: string, messageId: string, recursive = true) => {
      try {
        return await originalGetMessage(channelId, messageId, recursive);
      } catch (error) {
        if (recursive !== false) throw error;

        logger.warn(
          `被引用消息取不到，降级为无引用继续投递：${channelId}/${messageId} (${describeDiscordError(error)})`,
        );
        return null;
      }
    };
  }

  if (!originalGetMessageById && !originalGetMessage) return false;
  bot[MESSAGE_FETCH_MARK] = true;
  return true;
}

/** 装配入口：ready 时补装；机器人上线时再补一次（断开重连会重建 bot 实例） */
export function installDiscordMessageResilience(ctx: Context): void {
  const install = (bot: any) => {
    if (!hardenDiscordMessageFetch(bot)) return;
    // 留一条启动日志：这套包装是「看不见的」，出问题时得能确认它到底装上了没有
    logger.info(`Discord 取消息韧性层已装载：${bot.platform}:${bot.selfId ?? "(未上线)"}`);
  };

  ctx.on("ready", () => {
    for (const bot of listBots(ctx)) install(bot);
  });
  ctx.on("bot-status-updated", (bot: any) => {
    install(bot);
  });
}

