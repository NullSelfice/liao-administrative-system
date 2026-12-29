/*
 * Discord → Discord 语言频道互通的回归测试。
 * Run inside the koishi container after rebuild.sh:
 *   node /koishi/local-plugins/bridge-qq-discord/tests/discord-interconnect.test.js
 */
const assert = require("assert");

const PLUGIN = "/koishi/local-plugins/bridge-qq-discord";
const relay = require(PLUGIN + "/lib/discord/relay-format.js");
const { handleDiscordToDiscord } = require(PLUGIN + "/lib/index.js");

const MEMBER_WITH_NICK = "1552477619658952790";

function makeBot() {
  return {
    platform: "discord",
    selfId: "bot1",
    internal: {
      getGuildMember: async (guildId, userId) => {
        if (userId === MEMBER_WITH_NICK) {
          return { nick: "227__ | Gobi", user: { global_name: "Syu-K", username: "syu_k_" } };
        }
        if (userId === "global-only") {
          return { nick: null, user: { global_name: "Global Name", username: "global_user" } };
        }
        throw new Error("Unknown Member");
      },
      getUser: async (userId) => {
        if (userId === "left-user") return { global_name: "Left User", username: "left_user" };
        throw new Error("Unknown User");
      },
      getChannelWebhooks: async () => [
        { id: "wh1", url: "https://discord.com/api/webhooks/1/token", user: { id: "bot1" } },
      ],
      createWebhook: async () => {
        throw new Error("unexpected createWebhook");
      },
    },
    getGuildRoleList: async () => ({ data: [{ id: "role1", name: "Moderators" }] }),
  };
}

async function testParts() {
  relay.__resetDiscordRelayCacheForTest();
  const bot = makeBot();

  assert.strictEqual(relay.formatMentionCode("a`b\nc"), "`@a'b c`");
  assert.strictEqual(relay.formatMentionCode("   "), "");

  const parts = await relay.collectDiscordRelayParts(bot, "guild1", [
    { type: "text", attrs: { content: "Hello " } },
    { type: "at", attrs: { id: MEMBER_WITH_NICK, name: "syu_k_" } },
    { type: "text", attrs: { content: " and " } },
    { type: "at", attrs: { role: "role1" } },
    { type: "text", attrs: { content: " " } },
    { type: "at", attrs: { type: "all" } },
    { type: "at", attrs: { type: "here" } },
    { type: "at", attrs: { id: "global-only", name: "global_user" } },
    { type: "at", attrs: { id: "left-user", name: "left_user" } },
    { type: "at", attrs: { id: "unknown", name: "fallback_name" } },
    {
      type: "img",
      attrs: {
        src: "https://cdn.discordapp.com/attachments/1/2/image.png?ex=1&is=2&hm=3",
        file: "image.png",
      },
    },
  ]);

  assert.strictEqual(
    parts.text,
    "Hello `@227__ | Gobi` and `@Moderators` `@everyone``@here``@Global Name``@Left User``@fallback_name`",
  );
  assert.strictEqual(parts.images.length, 1);
  assert.strictEqual(parts.images[0].file, "image.png");
  console.log("PASS Discord relay parts: mention labels, role/all/here, fallbacks, image collection");
}

async function runHandler({ failDownload = false } = {}) {
  const posted = [];
  const http = async () => {
    if (failDownload) {
      return { status: 500, data: Buffer.from("nope"), headers: { get: () => null } };
    }
    return {
      status: 200,
      data: Buffer.from([137, 80, 78, 71]),
      headers: { get: (name) => (name.toLowerCase() === "content-type" ? "image/png" : null) },
    };
  };
  http.post = async (url, body) => {
    posted.push({ url, body });
    return { id: "forwarded-1" };
  };

  const bot = makeBot();
  const ctx = {
    http,
    bots: { "discord:bot1": bot },
    database: {
      get: async (table, query) => [{ id: query.id, platform: "discord", guildId: "guild1" }],
      create: async (table, row) => row,
      upsert: async () => {},
    },
  };
  const config = {
    translate_enable: false,
    discord_file_limit: 10485760,
    translate_lang_by_channel: { target: "en" },
  };
  const session = { guildId: "guild1", event: { guild: { id: "guild1" } } };
  const elements = [
    { type: "at", attrs: { id: MEMBER_WITH_NICK, name: "syu_k_" } },
    {
      type: "img",
      attrs: {
        src: "https://cdn.discordapp.com/attachments/1/2/image.png?ex=1&is=2&hm=3",
        file: "image.png",
      },
    },
  ];
  const messageData = { id: "msg1", elements };
  const from = { platform: "discord", self_id: "bot1", channel_id: "source" };
  const to = { platform: "discord", self_id: "bot1", channel_id: "target" };
  const sender = { id: "author1", name: "181cm", nick: "NullSelfice | Urumqi", avatar: null, isBot: false };

  const ok = await handleDiscordToDiscord(
    ctx,
    config,
    session,
    from,
    to,
    messageData,
    elements,
    sender,
    "NullSelfice | Urumqi",
    "discord",
    "source",
  );
  return { ok, posted };
}

async function testHandlerUploadsImage() {
  const { ok, posted } = await runHandler();
  assert.strictEqual(ok, true);
  assert.strictEqual(posted.length, 1);

  const body = posted[0].body;
  assert.strictEqual(typeof body.get, "function", "image must be uploaded as multipart form data");
  const payload = JSON.parse(body.get("payload_json"));
  assert.strictEqual(payload.username, "[DC] NullSelfice | Urumqi");
  assert.strictEqual(payload.content, "`@227__ | Gobi`");
  assert.ok(!payload.content.includes("cdn.discordapp.com"), "CDN URL must not appear in message content");
  assert.ok(!payload.content.includes("![]"), "markdown image syntax must be gone");
  assert.deepStrictEqual(payload.allowed_mentions, { parse: [] });

  const fileKeys = [...body.keys()].filter((key) => key.startsWith("files["));
  assert.strictEqual(fileKeys.length, 1, "one uploaded attachment expected");
  const file = body.get(fileKeys[0]);
  assert.strictEqual(file.name, "image.png");
  assert.strictEqual(file.size, 4);
  console.log("PASS Discord relay handler: mention preserved as non-ping code, image uploaded as attachment");
}

async function testHandlerFallback() {
  const { ok, posted } = await runHandler({ failDownload: true });
  assert.strictEqual(ok, true);
  assert.strictEqual(posted.length, 1);
  const payload = posted[0].body;
  assert.ok(payload && typeof payload === "object" && !(payload instanceof FormData));
  assert.ok(payload.content.startsWith("`@227__ | Gobi`\n"));
  assert.ok(!payload.content.includes("cdn.discordapp.com"), "CDN URL must not be dumped on failure either");
  assert.ok(payload.content.includes("https://discord.com/channels/guild1/source/msg1"));
  assert.deepStrictEqual(payload.allowed_mentions, { parse: [] });
  console.log("PASS Discord relay handler: failed image upload shows original-message link instead of CDN URL");
}

async function main() {
  await testParts();
  await testHandlerUploadsImage();
  await testHandlerFallback();
  console.log("discord-interconnect tests: all passed");
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
