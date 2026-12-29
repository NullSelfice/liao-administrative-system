/*
 * Run inside the koishi container after rebuild.sh:
 *   node /koishi/local-plugins/bridge-qq-discord/tests/admin-runtime.test.js
 */
const assert = require("assert");
const fs = require("fs");
const os = require("os");
const path = require("path");

const tmp = path.join(os.tmpdir(), `liao-admin-runtime-${process.pid}-${Date.now()}.json`);
process.env.LIAO_ADMIN_RUNTIME_FILE = tmp;
try { fs.unlinkSync(tmp); } catch {}

const runtime = require("/koishi/local-plugins/bridge-qq-discord/lib/runtime-state.js");
const translate = require("/koishi/local-plugins/bridge-qq-discord/lib/translate.js");

function writeState(overrides) {
  const state = {
    version: 1,
    updatedAt: new Date().toISOString(),
    translation: {
      pairs: { "en-zh": true, "en-ja": true, "en-ko": true, "zh-ja": true, "zh-ko": true, "ja-ko": true },
      provider: "auto",
      ...(overrides.translation || {}),
    },
    interop: { qqDiscordEnabled: true, discordInterconnectEnabled: true, ...(overrides.interop || {}) },
  };
  fs.writeFileSync(tmp, JSON.stringify(state, null, 2));
  runtime.__resetRuntimeStateCacheForTest();
  translate.__resetTranslateStateForTest();
}

async function main() {
  // 1. Missing file -> all defaults enabled.
  runtime.__resetRuntimeStateCacheForTest();
  let state = runtime.getAdminRuntimeState();
  assert.strictEqual(state.translation.provider, "auto");
  assert.deepStrictEqual(Object.keys(state.translation.pairs).sort(), ["en-ja", "en-ko", "en-zh", "ja-ko", "zh-ja", "zh-ko"]);
  assert.ok(Object.values(state.translation.pairs).every(Boolean));
  assert.strictEqual(state.interop.qqDiscordEnabled, true);
  assert.strictEqual(state.interop.discordInterconnectEnabled, true);

  // 2. Language detection and pair gating.
  assert.strictEqual(runtime.detectLanguage("Hello world"), "en");
  assert.strictEqual(runtime.detectLanguage("你好，世界"), "zh");
  assert.strictEqual(runtime.detectLanguage("こんにちは"), "ja");
  assert.strictEqual(runtime.detectLanguage("안녕하세요"), "ko");
  assert.strictEqual(runtime.detectLanguage("12345 !!!"), null);

  writeState({ translation: { pairs: { "en-zh": false, "en-ja": true, "zh-ja": true, "zh-ko": true } } });
  assert.strictEqual(runtime.isTranslationAllowed("Hello world", "zh-CN"), false);
  assert.strictEqual(runtime.isTranslationAllowed("你好，世界", "en"), false);
  assert.strictEqual(runtime.isTranslationAllowed("你好，世界", "ja"), true);
  assert.strictEqual(runtime.isTranslationAllowed("Hello world", "ja"), true);
  assert.strictEqual(runtime.isTranslationAllowed("Hello world", "en"), false);
  assert.strictEqual(runtime.isTranslationAllowed("안녕하세요", "zh-CN"), true);
  assert.strictEqual(runtime.isTranslationAllowed("안녕하세요", "en"), true);
  assert.strictEqual(runtime.isInteropAllowed("onebot", "discord"), true);
  assert.strictEqual(runtime.isInteropAllowed("discord", "discord"), true);

  // 3. Interop switches.
  writeState({ interop: { qqDiscordEnabled: false, discordInterconnectEnabled: false } });
  assert.strictEqual(runtime.isInteropAllowed("onebot", "discord"), false);
  assert.strictEqual(runtime.isInteropAllowed("discord", "onebot"), false);
  assert.strictEqual(runtime.isInteropAllowed("discord", "discord"), false);

  // 4. Selected provider is used exclusively, and cache is provider-scoped.
  writeState({ translation: { provider: "mymemory", pairs: { "en-zh": true } } });
  const calls = [];
  const http = {
    async get(url) {
      calls.push(url);
      if (url.includes("mymemory.translated.net")) return { responseData: { translatedText: "你好（记忆）" } };
      if (url.includes("clients5.google.com")) return [["你好（词典）", "en"]];
      throw new Error("unexpected provider: " + url);
    },
    async post() { throw new Error("unexpected llm call"); },
  };
  let out = await translate.appendTranslation(http, "Hello world", "zh-CN", "", 500, false, "");
  assert.strictEqual(calls.length, 1);
  assert.ok(calls[0].includes("mymemory.translated.net"));
  assert.ok(out.includes("你好（记忆）"));

  writeState({ translation: { provider: "google-dict", pairs: { "en-zh": true } } });
  out = await translate.appendTranslation(http, "Hello world", "zh-CN", "", 500, false, "");
  assert.strictEqual(calls.length, 2);
  assert.ok(calls[1].includes("clients5.google.com"));
  assert.ok(out.includes("你好（词典）"));

  // 5. Disabled pair does not call any provider and does not alter the message.
  writeState({ translation: { provider: "mymemory", pairs: { "en-zh": false } } });
  const before = calls.length;
  out = await translate.appendTranslation(http, "Hello world", "zh-CN", "", 500, false, "翻译暂不可用");
  assert.strictEqual(calls.length, before);
  assert.strictEqual(out, "Hello world");

  // 6. Malformed runtime file falls back to defaults instead of breaking the bridge.
  fs.writeFileSync(tmp, "{not json");
  runtime.__resetRuntimeStateCacheForTest();
  state = runtime.getAdminRuntimeState();
  assert.strictEqual(state.translation.provider, "auto");
  assert.strictEqual(state.interop.discordInterconnectEnabled, true);

  try { fs.unlinkSync(tmp); } catch {}
  console.log("admin-runtime tests: all passed");
}

main().catch(error => {
  console.error(error);
  try { fs.unlinkSync(tmp); } catch {}
  process.exit(1);
});
