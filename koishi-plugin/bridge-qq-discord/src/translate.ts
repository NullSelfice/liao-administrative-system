import { HTTP } from "koishi";
import { getSelectedTranslationProvider, isTranslationAllowed } from "./runtime-state";
import { logger } from "./utils";

/**
 * 免费翻译模块（多 provider 自动回退 + 缓存 + 健康标记）
 *
 * 设计原则：翻译是「锦上添花」，绝不能因为它失败而让消息转发失败。
 * 因此这里所有异常一律吞掉、返回 null，由调用方原样发送消息。
 *
 * provider 顺序（实测结果，2026-09）：
 *   1. clients5.google.com / dict-chrome-ex  —— 实测可用，质量最好
 *   2. translate.googleapis.com / gtx        —— 同一网络下部分时段返回 429
 *   3. api.mymemory.translated.net           —— 实测稳定，免费无密钥，有每日配额
 *
 * 失败的 provider 会被冷却 10 分钟，避免每条消息都去撞一个已挂掉的服务，
 * 否则每条消息都要白等一个超时。
 */

const UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36";

const CACHE_LIMIT = 3000;
const COOLDOWN_MS = 10 * 60 * 1000;
const PROVIDER_TIMEOUT = 6000;
/** LLM 比抓取接口慢得多，给它单独的（更宽的）超时 */
const LLM_TIMEOUT = 9000;
/** 连续失败到几次才冷却。单次抖动不该把首选源焊死 10 分钟 */
const FAIL_THRESHOLD = 3;

const cache = new Map<string, string>();
const downUntil = new Map<string, number>();
/** 各源连续失败次数（成功即清零） */
const failStreak = new Map<string, number>();

/**
 * LLM 源配置。由插件 apply() 通过 setTranslateLlm() 注入；
 * 不注入（key 为空）时该源完全不参与，行为与本改动之前一致。
 */
let llmConfig = {
  key: "",
  model: "glm-4.7-flash",
  base: "https://api.z.ai/api/paas/v4",
};

/** 注入 LLM 配置。只记录模型名与基址 —— 绝不打日志输出 Key。 */
export function setTranslateLlm(cfg: { key?: string; model?: string; base?: string }): void {
  llmConfig = {
    key: (cfg.key ?? "").trim(),
    model: (cfg.model ?? "").trim() || "glm-4.7-flash",
    base: ((cfg.base ?? "").trim() || "https://api.z.ai/api/paas/v4").replace(/\/+$/, ""),
  };
  if (llmConfig.key) {
    logger.info(`翻译已启用 LLM 源：${llmConfig.model} @ ${llmConfig.base}`);
  } else {
    logger.info("翻译未配置 LLM 源，使用内置免费抓取源");
  }
}

/**
 * 仅供测试：重置缓存与各源的冷却 / 连续失败计数。
 *
 * 这些状态是模块级的，同进程里跑多条用例会互相污染 ——
 * 例如一条用例让 llm 源 401 冷却后，后续用例就根本不会去请求它，
 * 断言于是在"什么都没发生"的情况下通过（假通过）。生产代码不调用它。
 */
export function __resetTranslateStateForTest(): void {
  cache.clear();
  downUntil.clear();
  failStreak.clear();
}

/**
 * 任何要进日志的文本都先过这里。
 * 供应商在报错里回显 Authorization 头并不罕见（axios 的 error.config 尤其爱带），
 * 一旦漏进日志就等于把 Key 写进了长期日志文件。
 */
function scrubKey(s: unknown): string {
  const out = String(s ?? "");
  if (!llmConfig.key) return out;
  return out.split(llmConfig.key).join("***");
}

/* ------------------------------------------------------------------ */
/* 工具                                                                */
/* ------------------------------------------------------------------ */

/** 剥离 Koishi 元素标签（<image .../> <quote .../> 等）与代码块，只留可翻译的纯文本 */
export function stripMarkup(text: string): string {
  if (!text) return "";
  return text
    .replace(/```[\s\S]*?```/g, " ")
    .replace(/`[^`]*`/g, " ")
    .replace(/<[a-zA-Z][^>]*\/?>/g, " ")
    .replace(/https?:\/\/\S+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

/** 规范化用于「是否与原文相同」的比较 */
function normalize(s: string): string {
  return (s || "")
    .toLowerCase()
    .replace(/[\s\u3000]+/g, "")
    .replace(/[.,!?;:'"。，！？；：、“”‘’（）()【】\[\]]/g, "");
}

function cacheGet(key: string): string | undefined {
  return cache.get(key);
}

function cacheSet(key: string, value: string): void {
  if (cache.size >= CACHE_LIMIT) {
    // 简单淘汰：清掉最早插入的一批
    let i = 0;
    for (const k of cache.keys()) {
      cache.delete(k);
      if (++i >= CACHE_LIMIT / 4) break;
    }
  }
  cache.set(key, value);
}

function isDown(name: string): boolean {
  return (downUntil.get(name) ?? 0) > Date.now();
}

function noteDown(name: string, reason: string): void {
  downUntil.set(name, Date.now() + COOLDOWN_MS);
  failStreak.set(name, 0);
  logger.warn(`翻译源 ${name} 失败，冷却 10 分钟：${scrubKey(reason).slice(0, 120)}`);
}

/**
 * 判断这次失败是否该把这个源冷却掉。
 *
 * 分两类：
 *   · 确定性故障（鉴权 / 配额 / 欠费 / 4xx / 响应非 JSON）—— 立刻冷却；
 *   · 弱证据故障（超时 / 网络抖动 / 5xx）—— 连续失败到 FAIL_THRESHOLD 次才冷却。
 *
 * 为什么要分：本改动加了 LLM 源，而 LLM 偶尔单次超时是正常的，
 * 沿用「一次超时就冷却 10 分钟」会让首选源被一次抖动焊死、形同虚设。
 * 但「响应非 JSON」不同 —— 那是接口被拦截/限流的典型表现，会持续，
 * 重试只是让每条消息都白等一个超时，必须一次就冷却。
 */
function shouldCooldown(name: string, msg: string): boolean {
  // 确定性故障 —— 重试一定还是失败，立刻冷却：
  //   · 鉴权 / 配额 / 欠费 / 4xx      —— 配置或额度问题
  //   · 响应非 JSON（JSON 关键字）    —— 该接口已被拦截或限流，会持续一阵
  if (/40[134]|429|quota|配额|欠费|余额|unauthor|invalid.*key|令牌|鉴权|JSON/i.test(msg)) {
    return true;
  }
  // 其余是弱证据（超时 / 网络抖动 / 5xx），连续到 FAIL_THRESHOLD 次才冷却。
  // 这条区分很要紧：把"返回 HTML 被拦截"和"单次超时"一视同仁，
  // 要么让 LLM 源被一次抖动焊死，要么让被拦截的源白撞三次。两者都错。
  const n = (failStreak.get(name) ?? 0) + 1;
  failStreak.set(name, n);
  if (n >= FAIL_THRESHOLD) {
    logger.warn(`翻译源 ${name} 已连续失败 ${n} 次，本次原因：${scrubKey(msg).slice(0, 100)}`);
    return true;
  }
  return false;
}

/**
 * 节流告警。
 *
 * 所有翻译源都失败时，以前只写 logger.debug —— 默认 INFO 级别下完全不可见，
 * 于是「翻译功能整体失效」这种事可以安静地持续很久（真实踩过：两个方向
 * 都没译文，日志里却一片正常）。
 *
 * 翻译失败必须有人知道，但又不能每条消息刷屏，所以按主题节流。
 */
const warnedAt = new Map<string, number>();
const WARN_INTERVAL_MS = 5 * 60 * 1000;

function warnThrottled(key: string, message: string): void {
  const now = Date.now();
  if ((warnedAt.get(key) ?? 0) > now - WARN_INTERVAL_MS) return;
  warnedAt.set(key, now);
  logger.warn(message);
}

/* ------------------------------------------------------------------ */
/* provider 实现                                                       */
/* ------------------------------------------------------------------ */

/** 语言代码形态，例如 en / zh-CN / pt-BR。用于剔除接口附带的「检测到的源语言」。 */
const LANG_CODE_RE = /^[a-z]{2,3}(-[A-Za-z]{2,4})?$/;

/**
 * 剥掉尾部被接口附带的语言代码。
 *
 * 各接口都会把「检测到的源语言」混在结果里，形态各异，实测样例：
 *   clients5  dict-chrome-ex : [["译文", "zh-CN"]]          外层还套一层
 *   translate_a/single(gtx)  : [[["译文","源文",null,null,10]], null, "zh-CN"]
 *   扁平形态                  : ["译文"] 或 ["译文", "zh-CN"]
 * 若不剥，译文尾部会多出一个语言代码（曾实测到 "…for a walk.zh-CN"）。
 */
export function stripTrailingLang(parts: string[]): string {
  while (parts.length > 1) {
    const last = parts[parts.length - 1].trim();
    if (last && LANG_CODE_RE.test(last)) parts.pop();
    else break;
  }
  return parts.join("");
}

/**
 * 从各种嵌套数组形态里把译文抠出来。
 *
 * 做法是先把任意嵌套摊平成「字符串数组」，最后统一剥掉尾部语言代码，
 * 而不是为每种结构各写一条分支——因为分支判断一旦与实际响应结构不符，
 * 修复就会落在错误的分支上而静默失效。
 */
export function pickText(data: any): string {
  if (typeof data === "string") return data;

  if (data && typeof data === "object" && !Array.isArray(data)) {
    if (Array.isArray(data.sentences)) {
      return stripTrailingLang((data.sentences as any[]).map(s => String(s?.trans ?? "")));
    }
    if (typeof data.translatedText === "string") return data.translatedText;
    // MyMemory 的嵌套形态（providerMyMemory 自己直接取该字段，此处保证 pickText 自身完备）
    if (typeof data.responseData?.translatedText === "string") return data.responseData.translatedText;
    return "";
  }

  if (!Array.isArray(data)) return "";

  const parts: string[] = [];

  const walk = (node: any, depth: number) => {
    if (depth > 4 || node === null || node === undefined) return;

    if (typeof node === "string") {
      parts.push(node);
      return;
    }

    if (!Array.isArray(node)) return; // 数字/布尔等元数据，忽略

    // 段落数组：每个元素本身又是数组，且首元素是译文
    // （translate_a/single 的 [[译文,源文,...],...] 与 clients5 的 [[译文,源语言]] 都落在这里）
    if (node.length > 0 && node.every((x: any) => Array.isArray(x))) {
      for (const seg of node) parts.push(String((seg as any[])[0] ?? ""));
      return;
    }

    for (const item of node) walk(item, depth + 1);
  };

  walk(data, 0);
  return stripTrailingLang(parts);
}

/**
 * 统一解析响应体。
 *
 * 实测（2026-09，Koishi 4.18.11）：ctx.http.get() 走 axios 语义，
 * 直接把 response.data 交出来，**没有** .data 包裹：
 *
 *     await ctx.http.get('https://clients5.google.com/...')
 *     → [["Hello World","zh-CN"]]        // 数组本体，res.data === undefined
 *
 * 这里曾经写成 `return res?.data`，于是真实响应恒为 undefined →
 * pickText 拿到空串 → 抛「空结果」→ 该消息不匹配冷却正则 → 只进 logger.debug
 * → 两个方向的翻译都静默失效、且日志里什么都看不到。
 *
 * 所以现在按形态分派，而不是假定某一种：
 *   - 数组 / 非对象        : 就是数据本体
 *   - 对象且像响应包装      : 取 .data（字符串则 JSON.parse）
 *   - 其它对象             : 当作数据本体（MyMemory 这类直接就是数据）
 *
 * 被限流/拦截时拿到的是一段 HTML，JSON.parse 会抛「Unexpected token '<'」
 * 这种对排查毫无帮助的信息，所以换成可读描述；描述里带「JSON」，
 * 会被 translateText 的冷却判断捕获。
 */
function parseBody(res: any): any {
  if (res === null || res === undefined) return res;

  if (typeof res !== "object") {
    if (typeof res === "string") {
      try {
        return JSON.parse(res);
      } catch {
        throw new Error("响应非 JSON（可能被限流或拦截）");
      }
    }
    return res;
  }

  if (Array.isArray(res)) return res;

  // 只有明确像「HTTP 响应包装」时才拆 .data，避免把恰好带 data 字段的
  // 业务响应（MyMemory 之流）误拆。
  const looksWrapped =
    "data" in res && ("status" in res || "headers" in res || typeof res.data === "string");
  if (looksWrapped) {
    if (typeof res.data === "string") {
      try {
        return JSON.parse(res.data);
      } catch {
        throw new Error("响应非 JSON（可能被限流或拦截）");
      }
    }
    return res.data;
  }

  return res;
}

/** 1. Google Chrome 扩展词典接口 —— 实测最好用 */
async function providerGoogleDict(http: HTTP, text: string, target: string): Promise<string> {
  const url =
    "https://clients5.google.com/translate_a/t?client=dict-chrome-ex" +
    `&sl=auto&tl=${encodeURIComponent(target)}&q=${encodeURIComponent(text)}`;
  const res = await http.get(url, {
    timeout: PROVIDER_TIMEOUT,
    headers: { "User-Agent": UA, Accept: "application/json" },
  });
  const out = pickText(parseBody(res));
  if (!out) throw new Error("空结果");
  return out;
}

/** 2. Google gtx 通用接口 */
async function providerGoogleGtx(http: HTTP, text: string, target: string): Promise<string> {
  const url =
    "https://translate.googleapis.com/translate_a/single?client=gtx" +
    `&sl=auto&tl=${encodeURIComponent(target)}&dt=t&q=${encodeURIComponent(text)}`;
  const res = await http.get(url, {
    timeout: PROVIDER_TIMEOUT,
    headers: { "User-Agent": UA, Accept: "application/json" },
  });
  const out = pickText(parseBody(res));
  if (!out) throw new Error("空结果");
  return out;
}

/** 3. MyMemory —— 免费无密钥，中文质量不错，有每日配额 */
async function providerMyMemory(http: HTTP, text: string, target: string): Promise<string> {
  // MyMemory 必须显式给出来源语言，而它只认这一组固定方向会让我们吃亏：
  // 目标语言是 ja 时，旧写法会落到 "zh-CN|en" 分支 —— **静默翻成英文而不是日文**。
  // 改成按目标语言推导来源：目标是中文则来源英文，其余一律来源中文
  // （本桥内容绝大多数是 QQ 侧的中文），这样 ja/ko 之类的新目标才真的生效。
  const pair = target.toLowerCase().startsWith("zh") ? "en|zh-CN" : `zh-CN|${target}`;
  const url =
    "https://api.mymemory.translated.net/get" +
    `?q=${encodeURIComponent(text.slice(0, 480))}&langpair=${encodeURIComponent(pair)}` +
    `&de=${encodeURIComponent("bridge@selfice.pw")}`;
  const res = await http.get(url, {
    timeout: PROVIDER_TIMEOUT,
    headers: { "User-Agent": UA, Accept: "application/json" },
  });
  const data = parseBody(res);
  if (data?.quotaFinished) throw new Error("配额用尽");
  const out = data?.responseData?.translatedText;
  if (!out || typeof out !== "string") throw new Error("空结果");
  // MyMemory 偶尔会返回自己的错误文案
  if (/MYMEMORY WARNING|QUERY LENGTH LIMIT/i.test(out)) throw new Error(out.slice(0, 80));
  return out;
}

/* ------------------------------------------------------------------ */
/* LLM 源（OpenAI 兼容）                                               */
/* ------------------------------------------------------------------ */

const LANG_NAME: Record<string, string> = {
  en: "English",
  ja: "Japanese",
  ko: "Korean",
  zh: "Simplified Chinese",
  cn: "Simplified Chinese",
};

/** 把语言代码翻成提示词里好读的名字 */
function langName(target: string): string {
  const t = (target || "").toLowerCase();
  return LANG_NAME[t] ?? LANG_NAME[t.split("-")[0]] ?? target;
}

/**
 * 洗掉 LLM 常见的「包装」。
 *
 * 提示词已严令「只输出译文」，但实测模型仍可能带前缀（译文：/Translation:）、
 * 成对引号，或把结果塞进代码块。
 * 这里只做保守清理 —— 宁可把残留留给读者看见，也不去猜着改动内容本身。
 */
export function cleanLlmOutput(raw: string): string {
  let s = (raw || "").trim();
  if (!s) return "";

  const fence = s.match(/^```[a-zA-Z]*\s*\n?([\s\S]*?)\n?```$/);
  if (fence) s = fence[1].trim();

  s = s.replace(
    /^(译文|翻译|韩语|日语|英语|中文|翻译结果|translation|korean|japanese|english|chinese)\s*[:：]\s*/i,
    "",
  );

  const pairs: Array<[string, string]> = [
    ['"', '"'],
    ["'", "'"],
    ["\u201c", "\u201d"],
    ["\u300c", "\u300d"],
    ["\u300e", "\u300f"],
  ];
  for (const [open, close] of pairs) {
    if (s.length >= 2 && s.startsWith(open) && s.endsWith(close)) {
      s = s.slice(open.length, s.length - close.length).trim();
      break;
    }
  }
  return s.trim();
}

/**
 * 0. OpenAI 兼容 LLM（智谱 GLM-4-Flash / z.ai 等）
 *
 * 放在链首：质量明显优于抓取式接口，而且额度独立于 Google / MyMemory，
 * 等于给翻译多加一条腿。抓取源保留在链尾回退 —— 免费政策说变就变。
 *
 * 隐私：消息正文会发送给该服务商。抓取源同样会把正文发给 Google，
 * 但如果你不接受交给第三方 LLM，把 translate_llm_key 留空即可。
 */
async function providerLlm(http: HTTP, text: string, target: string): Promise<string> {
  if (!llmConfig.key) throw new Error("未配置 LLM Key");

  const lang = langName(target);
  const res = await http.post(
    `${llmConfig.base}/chat/completions`,
    {
      model: llmConfig.model,
      messages: [
        {
          role: "system",
          content:
            `You are a translation engine. Translate the user's message into ${lang}. ` +
            `Output ONLY the translation itself — no quotes, no explanation, no notes, no labels. ` +
            `Preserve the original tone and line breaks, and keep @mentions and URLs verbatim. ` +
            `If the text is already in ${lang}, output it unchanged.`,
        },
        { role: "user", content: text },
      ],
      // 翻译要的是稳定复现，不是创造性；关思考避免 flash 模型把输出预算花在 reasoning 上
      temperature: 0.2,
      stream: false,
      thinking: { type: "disabled" },
    },
    {
      timeout: LLM_TIMEOUT,
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${llmConfig.key}`,
      },
    },
  );

  const data = parseBody(res);
  // 有的封装把 HTTP 错误也当成功返回，所以显式识别一次
  if (data?.error) {
    const code = data.error.code ?? data.error.type ?? "?";
    throw new Error(`HTTP ${code}：${String(data.error.message ?? "").slice(0, 100)}`);
  }

  const out = data?.choices?.[0]?.message?.content;
  if (typeof out !== "string") throw new Error("响应里没有 choices[0].message.content");
  const cleaned = cleanLlmOutput(out);
  if (!cleaned) throw new Error("空结果");
  return cleaned;
}

const PROVIDERS: Array<[string, (http: HTTP, text: string, target: string) => Promise<string>]> = [
  ["google-dict", providerGoogleDict],
  ["google-gtx", providerGoogleGtx],
  ["mymemory", providerMyMemory],
];

/** Admin-selected provider. "auto" preserves the historical fallback chain. */
function activeProviders(): Array<[string, (http: HTTP, text: string, target: string) => Promise<string>]> {
  const selected = getSelectedTranslationProvider();
  if (selected !== "auto") {
    if (selected === "llm") return llmConfig.key ? [["llm", providerLlm]] : [];
    const match = PROVIDERS.find(([name]) => name === selected);
    return match ? [match] : [];
  }
  // "auto" keeps the historical free-provider chain. LLM is opt-in: it can
  // cost money / sends message bodies to the provider, so selecting "llm"
  // explicitly is required instead of silently taking over auto mode.
  return [...PROVIDERS];
}

/* ------------------------------------------------------------------ */
/* 对外接口                                                            */
/* ------------------------------------------------------------------ */

/**
 * 翻译一段文本。任何失败都返回 null，绝不抛异常。
 * @param target 'en' | 'zh-CN'
 */
export async function translateText(http: HTTP, text: string, target: string): Promise<string | null> {
  const plain = stripMarkup(text);
  if (!plain) return null;

  // Include the selected provider in the cache key so switching translation
  // schemes takes effect immediately instead of reusing another provider's result.
  const key = `${getSelectedTranslationProvider()}\u0000${target}\u0000${plain}`;
  const hit = cacheGet(key);
  if (hit !== undefined) return hit;

  const failures: string[] = [];
  let attempted = 0;

  for (const [name, run] of activeProviders()) {
    if (isDown(name)) continue;
    attempted++;
    try {
      const out = await run(http, plain, target);
      const cleaned = String(out).trim();
      if (!cleaned) continue;
      failStreak.set(name, 0);
      cacheSet(key, cleaned);
      return cleaned;
    } catch (error) {
      // 先洗 Key，再进任何日志路径
      const msg = scrubKey(error instanceof Error ? error.message : String(error));
      failures.push(`${name}: ${msg}`);
      // 单条消息的偶发失败不值得冷却整个 provider；仅对明确的限流/服务异常冷却。
      // 注意要包含 JSON —— 响应非 JSON 说明该接口在本机被限流或拦截（例如 gtx 返回 Sorry 页），
      // 属于 provider 级问题，不冷却会导致每条消息都白跑一次。
      if (shouldCooldown(name, msg)) {
        noteDown(name, msg);
      } else {
        logger.debug(`翻译源 ${name} 单次失败（未达冷却阈值）：${msg.slice(0, 120)}`);
      }
    }
  }

  // 全部失败要留痕。区分两种情形：真的试过而失败 vs 全都在冷却中。
  if (attempted === 0) {
    warnThrottled("all-down", "所有翻译源都在冷却期，暂时无法翻译（消息按原文发送）");
  } else {
    warnThrottled(
      "all-failed",
      `翻译失败，消息按原文发送。各源结果：${scrubKey(failures.join("；")).slice(0, 300) || "无输出"}`,
    );
  }

  return null;
}

/**
 * 粗判文本是否已经是目标语言。
 *
 * 只服务于一件事：翻译源全挂时，不要给「本来就不需要翻译」的消息也贴上
 * 「翻译暂不可用」。翻译正常时可以用「译文 == 原文」判断同语言，但源全挂时
 * 这条路走不通，只能靠脚本特征粗略排除 —— 目的是少误报，不是精确识别。
 *
 * 语言用脚本区分：韩文谚文 / 日文假名 / 汉字（日语也用汉字，必须靠假名排除）/ 拉丁。
 */
export function looksLikeTarget(text: string, target: string): boolean {
  if (!text) return false;
  const t = (target || "").toLowerCase();
  const hasHangul = /[\uAC00-\uD7AF\u1100-\u11FF\u3130-\u318F]/.test(text);
  const hasKana = /[\u3040-\u309F\u30A0-\u30FF]/.test(text);
  const hasHan = /[\u4E00-\u9FFF\u3400-\u4DBF]/.test(text);

  if (t.startsWith("ko")) return hasHangul;
  if (t.startsWith("ja")) return hasKana;
  if (t.startsWith("zh")) return hasHan && !hasKana;
  if (t.startsWith("en")) return /^[\x00-\x7F\s]*$/.test(text) && /[A-Za-z]/.test(text);
  return false;
}

/**
 * 生成「翻译失败」提示行。
 *
 * Discord 侧用小字斜体（子文本语法），QQ 侧用【】包裹 —— QQ 不认 markdown，
 * 贴 `-# *…*` 只会把字面星号漏出来。
 */
export function failNoticeFor(discord: boolean, text: string): string {
  const t = (text || "").trim();
  if (!t) return "";
  return discord ? toDiscordSubtext(t) : `【${t}】`;
}

/** 翻译失败时决定是否贴提示。已经像目标语言的就不贴。 */
function withFailNotice(original: string, notice: string, plain: string, target: string): string {
  if (!notice || !plain || looksLikeTarget(plain, target)) return original;
  return `${original}\n${notice}`;
}

/**
 * 在原文后追加一行译文。失败或译文与原文相同则原样返回。
 *
 * 之所以把译文追加到「完整原文」（含元素标签）而不是替换，
 * 是因为 message_body.text 里混着 <image .../> <quote .../> 等标记，
 * 直接替换会把这些元素弄丢。
 */
/**
 * 把原文转成 Discord 的「子文本」形式：字号更小、颜色更灰，并加斜体。
 *
 * Discord 用 `-# ` 表示子文本（subtext），且**只对该行生效**，所以逐行加。
 * 行内的 \ * _ ~ ` | 先转义，否则原文里落单的 * 会把斜体外壳吃掉、
 * 反而把字面星号漏出来。
 */
export function toDiscordSubtext(text: string): string {
  if (text === "") return "";
  return text
    .split("\n")
    .map((line) => {
      if (line.trim() === "") return "-#";
      const safe = line.replace(/([\\*_~`|])/g, "\\$1");
      return `-# *${safe}*`;
    })
    .join("\n");
}

export async function appendTranslation(
  http: HTTP,
  original: string,
  target: string,
  prefix: string,
  maxLength: number,
  dimOriginal = false,
  failureNotice = "",
): Promise<string> {
  // 提到 try 外面：catch 分支也要用它，且它是纯字符串正则，不会抛。
  const plain = stripMarkup(original);
  try {
    // 这两条是「无需翻译」，不是「翻译失败」—— 绝不能贴失败提示
    if (!plain || plain.length < 2) return original;
    if (plain.length > maxLength) return original;
    // Admin feature switches: only translate enabled language pairs. Relay is
    // completely unaffected — the original message is returned untouched.
    if (!isTranslationAllowed(plain, target)) return original;

    const translated = await translateText(http, plain, target);
    // 走到这里才是「本该翻译但所有源都失败了」：
    // 空文本与超长已在上面返回，同语言的情况交给 withFailNotice 用脚本特征排除。
    if (!translated) return withFailNotice(original, failureNotice, plain, target);

    // 译出来和原文一样（说明本来就是目标语言），不再重复贴一行
    if (normalize(translated) === normalize(plain)) return original;

    // 双语时，QQ → Discord 方向的原文改为小字斜体灰色，让译文成为视觉主体。
    // 注意失败分支【不】做 dim —— 那时原文是唯一内容，压灰反而更难读。
    const shown = dimOriginal ? toDiscordSubtext(original) : original;
    return `${shown}\n${prefix}${translated}`;
  } catch (error) {
    // 这里本不该被走到（translateText 已自行吞掉所有异常），走到就说明有
    // 意料之外的错误，必须留痕而不是 debug 掉。
    warnThrottled(
      "append-throw",
      `追加译文时发生意外错误，消息按原文发送：${
        error instanceof Error ? error.message : String(error)
      }`,
    );
    return withFailNotice(original, failureNotice, plain, target);
  }
}
