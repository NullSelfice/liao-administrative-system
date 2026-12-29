import * as fs from "fs";
import { logger } from "./utils";

/**
 * Runtime state written by the C# Liao Administrative System backend.
 * Kept outside Koishi's config so the admin app can change settings without
 * restarting Koishi (a restart drops the NapCat reverse WebSocket for ~30s).
 */
export interface AdminRuntimeState {
  version: number;
  updatedAt: string;
  translation: {
    pairs: Record<string, boolean>;
    provider: string;
  };
  interop: {
    qqDiscordEnabled: boolean;
    discordInterconnectEnabled: boolean;
  };
}

export const PAIR_KEYS = ["en-zh", "en-ja", "en-ko", "zh-ja", "zh-ko", "ja-ko"] as const;
export const PROVIDER_IDS = ["auto", "google-dict", "google-gtx", "mymemory", "llm"] as const;

const DEFAULT_PROVIDER = "auto";

export function getRuntimePath(): string {
  return (process.env.LIAO_ADMIN_RUNTIME_FILE || "/koishi/data/liao-admin/runtime.json").trim();
}

function defaultState(): AdminRuntimeState {
  const pairs: Record<string, boolean> = {};
  for (const key of PAIR_KEYS) pairs[key] = true;
  return {
    version: 1,
    updatedAt: "",
    translation: { pairs, provider: DEFAULT_PROVIDER },
    interop: { qqDiscordEnabled: true, discordInterconnectEnabled: true },
  };
}

function normalize(input: any): AdminRuntimeState {
  const base = defaultState();
  if (!input || typeof input !== "object") return base;
  const t = input.translation && typeof input.translation === "object" ? input.translation : {};
  const pairs = t.pairs && typeof t.pairs === "object" ? t.pairs : {};
  for (const key of PAIR_KEYS) {
    base.translation.pairs[key] = typeof pairs[key] === "boolean" ? pairs[key] : true;
  }
  const provider = String(t.provider ?? DEFAULT_PROVIDER).trim().toLowerCase();
  base.translation.provider = (PROVIDER_IDS as readonly string[]).includes(provider) ? provider : DEFAULT_PROVIDER;
  const i = input.interop && typeof input.interop === "object" ? input.interop : {};
  base.interop.qqDiscordEnabled = typeof i.qqDiscordEnabled === "boolean" ? i.qqDiscordEnabled : true;
  base.interop.discordInterconnectEnabled = typeof i.discordInterconnectEnabled === "boolean" ? i.discordInterconnectEnabled : true;
  base.version = typeof input.version === "number" ? input.version : 1;
  base.updatedAt = typeof input.updatedAt === "string" ? input.updatedAt : "";
  return base;
}

let cachedPath = "";
let cachedMtimeMs = -1;
let cachedState: AdminRuntimeState = defaultState();
let lastWarnAt = 0;

export function __resetRuntimeStateCacheForTest(): void {
  cachedPath = "";
  cachedMtimeMs = -1;
  cachedState = defaultState();
  lastWarnAt = 0;
}

export function getAdminRuntimeState(): AdminRuntimeState {
  const path = getRuntimePath();
  if (!path) return defaultState();
  try {
    const stat = fs.statSync(path);
    if (cachedPath === path && cachedMtimeMs === stat.mtimeMs) return cachedState;
    const raw = fs.readFileSync(path, "utf8");
    const parsed = JSON.parse(raw);
    cachedPath = path;
    cachedMtimeMs = stat.mtimeMs;
    cachedState = normalize(parsed);
    return cachedState;
  } catch (error: any) {
    if (cachedPath === path && cachedMtimeMs >= 0) {
      // Keep the last known-good state if the file is momentarily unreadable
      // mid-write; the backend writes atomically, so this is only a safety net.
      return cachedState;
    }
    const now = Date.now();
    if (now - lastWarnAt > 60_000) {
      lastWarnAt = now;
      logger.debug(`管理员运行时状态不可用（${path}），使用默认值：${error?.code || error?.message || error}`);
    }
    return defaultState();
  }
}

export function getSelectedTranslationProvider(): string {
  return getAdminRuntimeState().translation.provider || DEFAULT_PROVIDER;
}

/** Map a target/source code to the four languages supported by the pair switches. */
export function languageBase(code: string): "en" | "zh" | "ja" | "ko" | null {
  const value = String(code ?? "").trim().toLowerCase();
  if (value.startsWith("zh")) return "zh";
  if (value.startsWith("en")) return "en";
  if (value.startsWith("ja")) return "ja";
  if (value.startsWith("ko")) return "ko";
  return null;
}

/**
 * Lightweight script-based language detection.
 * en/zh/ja/ko are intentionally all this feature needs; mixed-script messages
 * prefer the script with the strongest signal (hangul > kana > han > latin).
 */
export function detectLanguage(text: string): "en" | "zh" | "ja" | "ko" | null {
  const value = String(text ?? "");
  if (!value) return null;
  if (/[\uAC00-\uD7AF\u1100-\u11FF\u3130-\u318F]/.test(value)) return "ko";
  if (/[\u3040-\u309F\u30A0-\u30FF]/.test(value)) return "ja";
  if (/[\u4E00-\u9FFF\u3400-\u4DBF]/.test(value)) return "zh";
  if (/[A-Za-z]/.test(value)) return "en";
  return null;
}

export function pairKeyFor(source: string, target: string): string | null {
  const a = languageBase(source);
  const b = languageBase(target);
  if (!a || !b || a === b) return null;
  const order = ["en", "zh", "ja", "ko"];
  const [first, second] = [a, b].sort((x, y) => order.indexOf(x) - order.indexOf(y));
  return `${first}-${second}`;
}

export function isTranslationPairEnabled(source: string, target: string): boolean {
  const key = pairKeyFor(source, target);
  if (!key) return false;
  return getAdminRuntimeState().translation.pairs[key] !== false;
}

export function isTranslationAllowed(text: string, target: string): boolean {
  const source = detectLanguage(text);
  if (!source) return false;
  const targetBase = languageBase(target);
  if (!targetBase) return false;
  if (source === targetBase) return false;
  return isTranslationPairEnabled(source, targetBase);
}

export function isInteropAllowed(fromPlatform: string, toPlatform: string): boolean {
  const state = getAdminRuntimeState();
  if (fromPlatform === "discord" && toPlatform === "discord") {
    return state.interop.discordInterconnectEnabled !== false;
  }
  if (fromPlatform === "onebot" || toPlatform === "onebot") {
    return state.interop.qqDiscordEnabled !== false;
  }
  return true;
}
