import { Buffer } from "buffer";
import { Logger, HTTP } from "koishi";
import { MessageBody } from "./types";

export const logger = new Logger("bridge");
export function convertMsTimestampToISO8601(msTimestamp: number): string {
  // 创建一个 Date 对象，传入毫秒级的时间戳
  const date = new Date(msTimestamp);

  // 使用 .toISOString() 方法转换为 ISO 8601 格式
  // 注意：此方法返回的是 UTC 时间
  return date.toISOString();
}

export function generateMessageBody(): MessageBody {
  return {
    text: "",
    form: new FormData(),
    n: 0,
    embed: [],
    validElement: false,
    hasFile: false,
    mentionEveryone: false
  };
}

export function toDataUrl(data: ArrayBuffer | Uint8Array, type?: string | null): string {
  const bytes = data instanceof Uint8Array ? data : new Uint8Array(data);
  return `data:${type ?? ""};base64,${Buffer.from(bytes).toString("base64")}`;
}

export function getDate() {
  const now = new Date();
  const year = now.getFullYear();
  const month = String(now.getMonth() + 1).padStart(2, '0');
  const day = String(now.getDate()).padStart(2, '0');
  const hours = String(now.getHours()).padStart(2, '0');
  const minutes = String(now.getMinutes()).padStart(2, '0');
  const seconds = String(now.getSeconds()).padStart(2, '0');

  return `${year}-${month}-${day} ${hours}:${minutes}:${seconds}`;
}

export async function getBinary(url: string, http: HTTP): Promise<[Blob, string, string]> {
  try {
    const headers = {
      "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    }

    // const response = await fetch(url, {
    //   method: "GET",
    //   headers,
    // });

    const response = await http(url, {
      method: "GET",
      headers,
    });
    if (response.status !== 200) {
      throw new Error(`Request Error! URL: ${url} | Status: ${response.status} | Response: ${response.data}`);
    }
    const blob = new Blob([response.data], { type: response.headers.get("Content-Type") });
    return [blob, response.headers.get("Content-Type"), null];
  } catch (error) {
    return [null, null, error];
  }
}

import * as fs from "node:fs";

const wordFileCache = new Map<string, { mtimeMs: number; words: string[] }>();

/**
 * 从纯文本词表文件按行载入屏蔽词（# 开头为注释，空行忽略）。
 *
 * 带 mtime 缓存 —— 该函数会在每条消息上被调用，绝不能每次都读盘。
 * 文件缺失/读失败时返回空数组并记一条 warn：**词表问题永远不该影响转发本身**。
 * 返回空数组等于「这条防线暂时失效」，但消息照常送达，不会因为配置失误把桥弄断。
 */
export function loadWordsFromFile(file?: string): string[] {
  if (!file) return [];
  try {
    const st = fs.statSync(file);
    const hit = wordFileCache.get(file);
    if (hit && hit.mtimeMs === st.mtimeMs) return hit.words;
    const words = fs
      .readFileSync(file, "utf-8")
      .split(/\r?\n/)
      .map((s) => s.trim())
      .filter((s) => s && !s.startsWith("#"));
    wordFileCache.set(file, { mtimeMs: st.mtimeMs, words });
    logger.info(`[\u5C4F\u853D\u8BCD] \u8BCD\u8868\u6587\u4EF6 ${file} \u8F7D\u5165 ${words.length} \u6761`);
    return words;
  } catch (e) {
    logger.warn(`[\u5C4F\u853D\u8BCD] \u8BCD\u8868\u6587\u4EF6\u8BFB\u53D6\u5931\u8D25\uFF08${file}\uFF09\uFF1A${e instanceof Error ? e.message : String(e)}`);
    return [];
  }
}

export class BlacklistDetector {
  private blacklist: string[];
  private whitelist: string[];

  constructor(blacklist: string[], whitelist: string[] = [], wordFile?: string) {
    // 文件里的词与配置里的词合并 —— 大词表放文件、临时补充放配置，两者都生效
    this.blacklist = [...(blacklist ?? []), ...loadWordsFromFile(wordFile)].filter((w) => !!w);
    this.whitelist = (whitelist ?? []).filter((w) => !!w);
  }

  /** 纯 ASCII（英文/数字）判定 —— 决定用词边界还是子串匹配 */
  private static isAscii(s: string): boolean {
    return /^[\x00-\x7F]+$/.test(s);
  }

  /**
   * 找出 term 在 input 中的所有出现位置。
   *
   * · 纯 ASCII 词用 **词边界**匹配，避免 china 命中 chinatown、free 命中 freedom。
   * · 含 CJK 的词没有词边界可用，只能逐位置子串匹配 —— 所以中文的误触发必须
   *   靠白名单短语来消除（见 coveredByWhitelist）。
   */
  private occurrences(input: string, term: string): number[] {
    const out: number[] = [];
    const hay = input.toLowerCase();
    const needle = term.toLowerCase();
    if (!needle) return out;

    if (BlacklistDetector.isAscii(needle)) {
      const esc = needle.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      const left = /^[a-z0-9_]/.test(needle) ? "\\b" : "";
      const right = /[a-z0-9_]$/.test(needle) ? "\\b" : "";
      const re = new RegExp(left + esc + right, "gi");
      let m: RegExpExecArray | null;
      while ((m = re.exec(hay)) !== null) {
        out.push(m.index);
        if (m.index === re.lastIndex) re.lastIndex++;
      }
      return out;
    }

    let from = 0;
    for (;;) {
      const at = hay.indexOf(needle, from);
      if (at === -1) break;
      out.push(at);
      from = at + 1;
    }
    return out;
  }

  /**
   * 命中区间 [at, at+len) 是否被某个白名单短语**完整包住**。
   *
   * 这是中文误触发的主要解法。例：屏蔽词「中共」，白名单短语「人中共有」，
   * 句子「十个人中共有五人获胜」里那处命中落在白名单短语内部 → 放过。
   * 而单独出现的「中共」没有短语包住它 → 照常命中。
   */
  private coveredByWhitelist(input: string, at: number, len: number): boolean {
    if (this.whitelist.length === 0) return false;
    const hay = input.toLowerCase();
    const end = at + len;
    for (const phrase of this.whitelist) {
      const p = phrase.toLowerCase();
      if (!p) continue;
      let from = 0;
      for (;;) {
        const s = hay.indexOf(p, from);
        if (s === -1) break;
        if (s <= at && s + p.length >= end) return true;
        from = s + 1;
      }
    }
    return false;
  }

  /** 返回命中的那个屏蔽词；未命中返回 null（便于日志说明是什么触发的） */
  public match(input: string): string | null {
    if (!input) return null;
    for (const word of this.blacklist) {
      for (const at of this.occurrences(input, word)) {
        if (this.coveredByWhitelist(input, at, word.length)) continue;
        return word;
      }
    }
    return null;
  }

  public check(input: string): boolean {
    return this.match(input) !== null;
  }
}
