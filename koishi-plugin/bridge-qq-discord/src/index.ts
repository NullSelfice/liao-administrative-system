// @ts-nocheck
import * as fs from "fs";
import { Context, h, Session } from "koishi";
import { } from "koishi-plugin-adapter-onebot";
import { Config, BasicType } from "./config";

export * from "./config";
import { MessageBody } from "./types";
import { createBridgeMessageRecord, createDiscordAvatarElement, findBridgeRoutes, getDiscordAvatarUrl, installDiscordMessageResilience, isBridgeableDiscordChannelMessage, resolveDiscordRouteChannel, sendQQMessageWithRetry } from "./bridge";
import { convertMsTimestampToISO8601, logger, BlacklistDetector, generateMessageBody } from "./utils";
import { appendTranslation, failNoticeFor, setTranslateLlm } from "./translate";
import ProcessorQQ from "./qq";
import { getWebhook } from "./discord/webhook";
import ProcessorDiscord from "./discord";
import { isInteropAllowed } from "./runtime-state";
import onDiscordMessageDeleted from "./discord/message/delete";
import onQQMessageRecalled from "./discord/message/recall";
import onDiscordMessageUpdated from "./discord/message/update";
import { appendDiscordRelayImages, collectDiscordRelayParts, imageRelayFallbackNotice } from "./discord/relay-format";

export const name = "bridge-qq-discord";

export const inject = ["database"];

export function getInitialNickname(session: Session, sender) {
  if (sender.isBot) return sender.name;

  // 私聊（DM）会话里 session.event 有 member 这个键，但值是 undefined ——
  // 老写法 "member" in session.event ? session.event.member.nick : sender.name
  // 会因为 "member" in ... 为真而直接取 .nick，每条私聊都抛
  // TypeError: Cannot read properties of undefined (reading 'nick')（2026-09-19 实测，
  // 日志里 10 分钟内 4 条，全是最高领袖私聊十月时冒出来的）。
  // 改成「成员对象存在才取服务器昵称」，其余回落显示名；昵称为 null 时下游本来就会回落，保持原样。
  const member: any = (session.event as any)?.member;
  if (member) return member.nick;
  return sender.name;
}

/** 主频道里机器人自己发的消息 = 十月的发言 —— 默认要能转出去 */
const DEFAULT_ALLOW_SELF_CHANNELS = ["1549196041318965258"];

export function shouldIgnoreMessage(session: Session, sender, config?: Config) {
  if (!sender) return true;
  if (sender.id === session.bot.selfId) {
    // ★ 2026-09-19：领袖发现「十月在主频道讲的话不会转发到语言频道和 QQ」。
    //   根因就是这里 —— 她的消息由本机器人账号发出，命中「自己发的就丢」。
    //   例外只给主频道（allow_self_channels，默认 #citizen-chat）；
    //   回环防护不动：转发出去的副本仍带 [DC]/[QQ:…] 标记，下面那条正则照样拦。
    // 显式写了 allow_self_channels（哪怕是空数组）就听它的；没写才用默认值。
    // 不带 Array.isArray 判断的话，空数组会因为 .length=0 回落到默认值 —— 那样「关掉」就关不掉。
    const configured = Array.isArray((config as any)?.allow_self_channels)
      ? (config as any).allow_self_channels
      : null;
    const allow = (configured ?? DEFAULT_ALLOW_SELF_CHANNELS).map((x: any) => String(x));
    const ch = String((session as any).channelId ?? (session.event as any)?.channel?.id ?? "");
    if (!allow.includes(ch)) return true;
  }

  // 带指令前缀的消息（例如 !say 你好）是给机器人自身的指令，不该转发到对面。
  // 前缀由 dc-modtools 插件使用，这里通过配置对齐；留空表示不启用该过滤。
  const prefix = config?.command_prefix;
  if (prefix) {
    const content =
      session.content ?? (session.event as any)?.message?.content ?? "";
    if (typeof content === "string" && content.trimStart().startsWith(prefix)) return true;
  }

  // 回环防护 —— 这是整个桥最要紧的一处机制，别改动它的语义。
  //
  // QQ -> Discord 用 webhook 投递时，用户名写成 "[QQ:数字] 昵称"；这条消息
  // 若再次进入本处理器，就会被这个正则拦下。Discord -> Discord 的转发副本
  // 同理使用 "[DC] 昵称" 标记，一并拦下。
  //
  // 少了任何一个标记都会出事：
  //   · 少了 QQ 标记 —— QQ 消息在 Discard 侧来回弹，无限循环；
  //   · 少了 DC 标记 —— 主频道的消息既走「→QQ」又走「→日语频道→QQ」，
  //     而且主频道 ↔ 日语频道 会互相转发形成死循环。
  const pattern = /\[(QQ:\d+|DC)\]/;
  return pattern.test(sender.name ?? "[QQ:10000]");
}

async function appendQQQuoteEmbed(
  ctx: Context,
  dcBot,
  messageBody: MessageBody,
  messageData,
  elements: h[],
  channelId: string,
  selfId: string,
  dcTargetChannelId: string,
  blacklist: BlacklistDetector,
) {
  // 用真值判断，不要用 "quote" in messageData —— 适配器解析引用失败时会把
  // quote 显式设成 null（见 bridge.ts 的韧性层），那时属性仍然「在」，`in` 会骗人。
  if (!messageData.quote) return true;

  // 不同平台之间回复 & 同平台之间回复
  const diffPlatformQuoteMessage = await ctx.database.get("bridge_message", {
    to_message_id: messageData.quote.id,
    to_channel_id: channelId,
  });
  const samePlatformQuoteMessage = await ctx.database.get("bridge_message", {
    from_message_id: messageData.quote.id,
    from_channel_id: channelId,
  });

  const quoteMessage = {
    type: diffPlatformQuoteMessage.length !== 0 ? "diff" : "same",
    data: diffPlatformQuoteMessage.length !== 0 ? diffPlatformQuoteMessage : samePlatformQuoteMessage,
  };

  if (quoteMessage.data.length === 0) return true;

  // 同一条源消息可能被投递到多个目标频道（主频道 + 日语频道），于是这里会查出多条
  // 记录。必须挑【本次投递的目标频道】那一条，否则引用会指向另一个频道的副本。
  //
  // 实际事故：在 QQ 里回复一条消息后，Discord 上显示的是指向【日语频道】副本的链接，
  // 而不是主频道副本 —— 因为日语频道那条记录先入库、排在前面，而原代码取 data[0]。
  //
  // · diff 情形（被引用的 QQ 消息本身源自 Discord）：目标是 QQ，查询时已按 channelId 钉死
  // · same 情形（被引用的 QQ 消息是 QQ 原生消息）：目标才是本次要投递的 Discord 频道
  const quoteDestChannel = quoteMessage.type === "diff" ? channelId : dcTargetChannelId;
  const quoteRow = quoteMessage.data.find((r) => r.to_channel_id === quoteDestChannel)
    ?? quoteMessage.data[0];

  let message = "";
  let image = {};
  let source = "";

  switch (quoteMessage.type) {
    case "same": {
      source = "to";
      break;
    }
    case "diff": {
      source = "from";
      // 删除 QQ 回复时自动带上的 @
      if (elements[0]?.type === "at" && elements[0].attrs.id === selfId) {
        elements.shift();
      }
      break;
    }
    default: {
      break;
    }
  }
  if (source === "") return false;

  const dcMessage = await dcBot.getMessage(quoteRow[`${source}_channel_id`], quoteRow[`${source}_message_id`]);
  if (!dcMessage) {
    // 被引用消息取不到（多半是 403 / 已删除 / 被限流）：放弃这一层引用增强，
    // 但**不要**连累本条消息 —— 桥的价值在于消息本身能过去。
    logger.warn(`引用增强跳过：取不到被引用消息 ${quoteRow[`${source}_channel_id`]}/${quoteRow[`${source}_message_id`]}`);
    return true;
  }
  if (source === "from") {
    messageBody.text += `<@${dcMessage.user.id}>`;
    messageBody.validElement = true;
  }

  for (const element of dcMessage.elements) {
    switch (element.type) {
      case "text": {
        message += element.attrs.content;
        break;
      }
      case "img": {
        image = {
          url: element.attrs.src,
        };
        break;
      }
      case "face": {
        // 本 fork 改动：被引用的 Discord 消息里的自定义表情同样不往下传
        if (config.drop_discord_emoji !== false) break;

        message += h.image(element.children[0].attrs.src);
        break;
      }
      default: {
        break;
      }
    }
  }
  if (blacklist.check(message)) return false;

  messageBody.embed = [{
    author: {
      name: dcMessage.user.nick === null ? dcMessage.user.name : dcMessage.user.nick,
      icon_url: dcMessage.user.avatar,
    },
    timestamp: convertMsTimestampToISO8601(Number(quoteRow.timestamp)),
    description: `${message}\n\n[[ ↑ ]](https://discord.com/channels/${quoteRow[`${source}_guild_id`]}/${quoteRow[`${source}_channel_id`]}/${dcMessage.id})`,
    color: 2605017,
    image,
  }];

  return true;
}

async function handleQQToDiscord(
  ctx: Context,
  config: Config,
  session: Session,
  from: BasicType,
  to: BasicType,
  messageData,
  elements: h[],
  sender,
  nickname: string,
  platform: string,
  channelId: string,
  selfId: string,
  blacklist: BlacklistDetector,
) {
  if (nickname === null) nickname = sender.name;

  const dcBot = ctx.bots[`discord:${to.self_id}`];
  const messageBody = generateMessageBody();
  const quoteReady = await appendQQQuoteEmbed(ctx, dcBot, messageBody, messageData, elements, channelId, selfId, to.channel_id, blacklist);
  if (!quoteReady) return false;

  const [stop] = await ProcessorQQ.process(elements, session, config, [from, to], ctx, messageBody, blacklist);
  if (stop || !messageBody.validElement) return false;

  if (nickname === null || nickname === "") nickname = sender.name;

  const [webhookUrl, webhookId, hasWebhook] = await getWebhook(dcBot, to.self_id, to.channel_id);

  // 本 fork 新增：QQ → Discord 在原文后追加一行英文译文。
  // 追加而非替换，因为 messageBody.text 里混着 <image .../> 等元素标记，替换会弄丢图片。
  let discordContent = messageBody.text;
  if (config.translate_enable !== false && config.translate_to_discord !== false) {
    discordContent = await appendTranslation(
      ctx.http,
      messageBody.text,
      // 按频道覆盖目标语言：日语频道翻日语，其余仍是英文
      (config.translate_lang_by_channel ?? {})[to.channel_id] || "en",
      config.translate_prefix ?? "🌐 ",
      config.translate_max_length ?? 500,
      config.dim_original !== false,
      failNoticeFor(true, config.translate_fail_notice ?? "翻译暂不可用"),
    );
  }

  const payloadJson = JSON.stringify({
    content: discordContent,
    username: `[QQ:${sender.id}] ${nickname}`,
    avatar_url: sender.avatar,
    embeds: messageBody.embed,
    // https://github.com/Cola-Ace/koishi-plugin-bridge-discord-qq/issues/8
    allowed_mentions: {
      parse: messageBody.mentionEveryone ? ["everyone"] : [],
    },
  });
  messageBody.form.append("payload_json", payloadJson);

  try {
    const res = await ctx.http.post(`${webhookUrl}?wait=true`, messageBody.form);

    // 消息发送成功后才记录
    try {
      await createBridgeMessageRecord(ctx, {
        fromMessageId: messageData.id,
        fromPlatform: platform,
        fromChannelId: channelId,
        fromSenderId: sender.id,
        fromSenderName: nickname,
        toMessageId: res.id,
        toPlatform: "discord",
        toChannelId: to.channel_id,
        onebotRealMessageId: messageData.id,
      });
    } catch (error) {
      logger.error(error);
    }
  } catch (error) {
    logger.error(error);

    // 确保文件传输失败时能发送通知
    if (messageBody.hasFile) {
      for (let i = 0; i < messageBody.n; i++) {
        messageBody.form.delete(`files[${i}]`);
      }

      await ctx.http.post(`${webhookUrl}?wait=true`, messageBody.form);
    }
  }

  if (!hasWebhook) {
    await dcBot.internal.deleteWebhook(webhookId);
  }

  return true;
}

async function resolveDiscordQuotePrefix(ctx: Context, config: Config, dcBot, messageData, elements: h[], channelId: string, qqTargetChannelId: string) {
  let message = "";
  let quotedMessageId = null;

  if (messageData.quote && messageData.content === "") {
    // 处理转发消息事件和标注消息事件
    const data = await dcBot.internal.getChannelMessage(channelId, messageData.id);

    if (data.type === 6) return null;

    const guildId = await dcBot.internal.getChannel(messageData.quote.channel.id);
    const quotedNick = messageData.quote.user.nick === null ? messageData.quote.user.name : messageData.quote.user.nick;

    message += `===== 转发消息 =====\nhttps://discord.com/channels/${guildId.guild_id}/${messageData.quote.channel.id}/${messageData.quote.id}\n===== 以下为转发内容 =====\n${config.show_discord_avatar ? h.image(`${messageData.quote.user.avatar}?size=64`) : ""}${quotedNick.indexOf("[QQ:") !== -1 ? "" : "[辽DC] "}${quotedNick}:\n`;
  }

  if (messageData.quote && elements.length !== 0) {
    // 不同平台之间回复 & 同平台之间回复
    const diffPlatformQuoteMessage = await ctx.database.get("bridge_message", {
      to_message_id: messageData.quote.id,
      to_channel_id: messageData.quote.channel.id,
    });
    const samePlatformQuoteMessage = await ctx.database.get("bridge_message", {
      from_message_id: messageData.quote.id,
      from_channel_id: messageData.quote.channel.id,
    });

    const quoteMessage = diffPlatformQuoteMessage.length !== 0 ? diffPlatformQuoteMessage : samePlatformQuoteMessage;

    if (quoteMessage.length !== 0) {
      // 同一条 Discord 消息现在会有两条记录（→QQ 与 →日语频道），必须挑投递到
      // **QQ 群**的那条 —— 只有它带真实的 QQ 消息 id。取错的话 h.quote() 会引用
      // 一个不存在的 QQ 消息（甚至拿 Discord 的 id 去引用）。
      const qqRow = quoteMessage.find((r) => r.to_channel_id === qqTargetChannelId) ?? quoteMessage[0];
      // Discord -> Discord 的记录没有 QQ 侧消息 id，此时不作为引用依据
      if (qqRow.onebot_real_message_id) quotedMessageId = qqRow.onebot_real_message_id;
    }
  }

  return { message, quotedMessageId };
}

/**
 * Discord -> Discord 转发（本 fork 新增）。
 *
 * 用途：主频道与日语频道互为镜像 —— 主频道的消息译成日语进日语频道，
 * 日语频道的消息译成英语进主频道。这是「日语频道」这个需求里 QQ 之外的另一半。
 *
 * 【为什么必须用 webhook + [DC] 标记】
 * 见 shouldIgnoreMessage 的注释：副本必须带着标记，才能被回环防护识别。
 * 否则目标频道会把这些副本当成真人发言，再转发一次，结果是
 * QQ 群收到重复消息 + 两个频道互相刷屏死循环。
 *
 * 【屏蔽词】
 * 本方向不经过 QQ，而屏蔽词的目的是保护 QQ 账号，故这里不做过滤。
 *
 * 【提及与图片】
 * @ 提及会解析成「频道里看到的名字」并以行内代码 `@名字` 呈现（不会真的 ping），
 * 与 QQ → Discord 的 @ 表现一致；图片会重新上传为附件，不再把 CDN 链接拼进正文。
 * 引用消息（Discord reply 的引用块）与自定义表情仍按既有策略不跨频道搬运。
 */
export async function handleDiscordToDiscord(
  ctx: Context,
  config: Config,
  session: Session,
  from: BasicType,
  to: BasicType,
  messageData,
  elements: h[],
  sender,
  nickname: string,
  platform: string,
  channelId: string,
) {
  // 自转发保护：配置写错时不要自己喂自己
  if (from.channel_id === to.channel_id) return true;

  const dcBot = ctx.bots[`discord:${from.self_id}`];
  if (!dcBot) return true;

  // 1. 解析正文（含非 ping 的 @ 显示名）与待上传图片
  const guildId = String((session as any).guildId ?? (session.event as any)?.guild?.id ?? "");
  const { text, images } = await collectDiscordRelayParts(dcBot, guildId, elements);
  if (!text.trim() && images.length === 0) return true;

  // 2. 目标语言按【目标频道】查表 —— 与 QQ -> Discord 共用 translate_lang_by_channel。
  //    主频道 -> 日语频道 时查日语频道得 ja；日语频道 -> 主频道 时主频道未配置，回落到 en。
  const targetLang = (config.translate_lang_by_channel ?? {})[to.channel_id] || "en";

  // 3. 翻译（复用与 QQ -> Discord 完全相同的格式：原文小字斜体 + 译文）。
  //    @ 提及以行内代码呈现，stripMarkup 会把它排除在翻译文本之外 ——
  //    名字不会被机器翻译，也不会被当成真正的 mention。
  let content = text;
  if (text.trim() && config.translate_enable !== false) {
    content = await appendTranslation(
      ctx.http,
      text,
      targetLang,
      config.translate_prefix ?? "",
      config.translate_max_length ?? 500,
      config.dim_original !== false,
      failNoticeFor(true, config.translate_fail_notice ?? "翻译暂不可用"),
    );
  }

  // 4. 图片重新上传为 webhook 附件。以前是 `![](cdn-url)`，Discord 不认这种
  //    行内图片语法，只会把 CDN 链接原样留在正文里 —— 既看不到图又像乱码。
  const form = new FormData();
  const { uploaded, skipped } = images.length > 0
    ? await appendDiscordRelayImages(form, images, ctx.http, config.discord_file_limit)
    : { uploaded: 0, skipped: 0 };
  if (skipped > 0) {
    const jumpUrl = guildId ? `https://discord.com/channels/${guildId}/${channelId}/${messageData.id}` : "";
    const notice = imageRelayFallbackNotice(targetLang, skipped, jumpUrl);
    content = content ? `${content}\n${notice}` : notice;
  }

  // 5. 经 webhook 投递，用户名带 [DC] 标记（回环防护依赖它，别去掉）
  try {
    const [webhookUrl, webhookId, hasWebhook] = await getWebhook(dcBot, to.self_id, to.channel_id);

    const payload: any = {
      content,
      username: `[DC] ${nickname || sender.nick || sender.name || ""}`,
      allowed_mentions: { parse: [] },
    };
    if (sender.avatar) {
      payload.avatar_url = getDiscordAvatarUrl(config, sender.avatar, `${sender.avatar}?size=64`);
    }

    let res;
    if (uploaded > 0) {
      form.append("payload_json", JSON.stringify(payload));
      res = await ctx.http.post(`${webhookUrl}?wait=true`, form);
    } else {
      res = await ctx.http.post(`${webhookUrl}?wait=true`, payload);
    }

    try {
      await createBridgeMessageRecord(ctx, {
        fromMessageId: messageData.id,
        fromPlatform: platform,
        fromChannelId: channelId,
        fromSenderId: sender.id,
        fromSenderName: nickname,
        toMessageId: res.id,
        toPlatform: "discord",
        toChannelId: to.channel_id,
        // Discord -> Discord 方向没有 QQ 侧消息，这里必须留空。
        // 若填 Discord 的 id，一旦被引用解析取到，h.quote() 就会拿 Discord id 去引用 QQ 消息。
        onebotRealMessageId: "",
      });
    } catch (error) {
      logger.error(error);
    }

    if (!hasWebhook) {
      await dcBot.internal.deleteWebhook(webhookId);
    }

    logger.info(`[DC→DC] ${channelId} -> ${to.channel_id}（${targetLang}）`);
  } catch (error) {
    logger.error(`[DC→DC] 转发失败（${channelId} -> ${to.channel_id}）：${error}`);
  }

  return true;
}

async function handleDiscordToQQ(
  ctx: Context,
  config: Config,
  session: Session,
  from: BasicType,
  to: BasicType,
  messageData,
  elements: h[],
  sender,
  nickname: string,
  platform: string,
  channelId: string,
  thread,
  blacklist: BlacklistDetector,
) {
  const qqbot = ctx.bots[`${to.platform}:${to.self_id}`];
  const dcBot = ctx.bots[`discord:${from.self_id}`];
  const quotePrefix = await resolveDiscordQuotePrefix(ctx, config, dcBot, messageData, elements, channelId, to.channel_id);
  if (quotePrefix === null) return false;

  let { message, quotedMessageId } = quotePrefix;

  // 本 fork 新增：Discord → QQ 屏蔽词过滤。
  // 必须在 ProcessorDiscord.process() **之前**取原文 —— 那一步会把命中屏蔽词的
  // 文本元素直接丢掉（discord/index.ts 里 `if (Blacklist.check(...)) return ""`），
  // 之后再查就永远查不到了。
  // 方向：Discord -> QQ（本函数即 handleDiscordToQQ），所以用 blacklistToQQ。
  const blockedSource = [
    typeof (messageData as any).content === "string" ? (messageData as any).content : "",
    message,
  ].join("\n");
  const blockedWord = blacklist.match(blockedSource);
  const blocked = blockedWord !== null;

  // 处理消息元素
  message = await ProcessorDiscord.process(elements, config, [from, to], ctx, message, messageData, dcBot, qqbot, blacklist);

  // https://github.com/Cola-Ace/koishi-plugin-bridge-discord-qq/issues/6
  if (!sender.isBot) {
    const member = await dcBot.internal.getGuildMember(session.guildId, sender.id);
    nickname = member.nick === null ? member.user.global_name : member.nick;
  }

  const avatar = getDiscordAvatarUrl(config, sender.avatar, `${sender.avatar}?size=64`);
  const avatarElement = await createDiscordAvatarElement(ctx, config, avatar);
  if (avatarElement === null) return false;

  let channelInfo = null;
  if (config.show_discord_channel_name) {
    try {
      channelInfo = await dcBot.internal.getChannel(channelId);
    } catch (e) {
      logger.error(`Failed to get channel info: ${e}`);
    }
  }

  // 按频道覆盖 QQ 侧前缀（日语频道用 [辽DC-日语]）。
  // 显式配了频道前缀时**优先**，不再被下面的线程/频道名逻辑覆盖 ——
  // 否则 show_discord_channel_name 一开，日语频道就退化成 [Discord from xxx]。
  const prefixMap: Record<string, string> = config.qq_prefix_by_channel ?? {};
  const customPrefix = prefixMap[channelId];
  const hasCustomPrefix = typeof customPrefix === "string" && customPrefix.length > 0;
  let prefix: string = hasCustomPrefix ? customPrefix : "[辽DC]";
  if (hasCustomPrefix) {
    // 频道专属前缀，保持不动
  } else if (thread) {
    prefix = config.show_discord_channel_name && thread.parentName
      ? `[Discord from ${thread.parentName} -> thread ${thread.name}]`
      : `[Discord from thread ${thread.name}]`;
  } else if (config.show_discord_channel_name && channelInfo !== null) {
    prefix = `[Discord from ${channelInfo.name ?? ""}]`;
  }

  // 本 fork 新增：Discord → QQ 在正文后追加一行中文译文
  let qqMessage = message;
  if (blocked) {
    // 命中屏蔽词：**不丢弃整条消息**（那样 QQ 侧完全看不到有人说过话），
    // 而是保留 `[辽DC] 昵称:` 头部、把正文换成提示文案，并跳过翻译。
    qqMessage = (config.blocked_notice ?? "").trim() || "*请前往DC端查看内容*";
    // QQ 的回复引用会带出被引用消息的摘要，同样可能泄露，一并去掉
    quotedMessageId = null;
    logger.info(`[屏蔽词] 命中「${blockedWord}」，正文已替换为提示文案（原消息 ${blockedSource.length} 字符）`);
  } else if (config.translate_enable !== false && config.translate_to_qq !== false) {
    qqMessage = await appendTranslation(
      ctx.http,
      message,
      "zh-CN",
      config.translate_prefix ?? "🌐 ",
      config.translate_max_length ?? 500,
      false,
      failNoticeFor(false, config.translate_fail_notice ?? "翻译暂不可用"),
    );
  }

  const messageContent = `${quotedMessageId === null ? "" : h.quote(quotedMessageId)}${avatarElement}${prefix} ${nickname}:\n${qqMessage}`;
  const messageId = await sendQQMessageWithRetry(qqbot, to.channel_id, messageContent);
  if (messageId === null) return true;

  // Record the message mapping in the database after the message is sent successfully
  try {
    await createBridgeMessageRecord(ctx, {
      fromMessageId: messageData.id,
      fromPlatform: platform,
      fromChannelId: channelId,
      fromSenderId: sender.id,
      fromSenderName: nickname,
      toMessageId: messageId[0],
      toPlatform: "onebot",
      toChannelId: to.channel_id,
      onebotRealMessageId: messageId[0],
    });
  } catch (error) {
    logger.error(error);
  }

  return true;
}

const main = async (ctx: Context, config: Config, session: Session) => {
  const sender = session.event.user;
  if (shouldIgnoreMessage(session, sender, config)) return;

  const platform = session.event.platform;
  const selfId = session.event.selfId;
  const channelId = session.event.channel.id;
  const messageData = session.event.message;
  // 本 fork 改动：屏蔽词的作用是**保护 QQ 账号**，所以默认只作用于 Discord -> QQ 方向。
  //
  // QQ -> Discord 方向不做过滤，理由有两条：
  //   1. 没有收益 —— Discord 不会因为中文政治内容封号，过滤拦下的东西不构成风险；
  //   2. 有代价 —— 上游在 QQ -> Discord 命中时是【整条消息丢弃】
  //      （qq/index.ts 的 ProcessorQQ.text 返回 [true, ...]、index.ts:126 返回 false），
  //      结果是 Discord 这边完全看不到那条消息，信息无声丢失。
  // 两者相加是纯亏损，故默认关闭；想开把 blacklist_to_discord 设成 true 即可。
  //
  // 实现方式：不去改那 5 处 check 站点，而是按方向传入不同的 detector
  // —— 空词表的 detector 永不命中，等于让那些检查全部放行。
  const blacklistReal = new BlacklistDetector(config.words_blacklist, config.words_whitelist, config.words_blacklist_file);
  const blacklistNoop = new BlacklistDetector([], [], undefined);
  const blacklistToQQ = config.blacklist_to_qq !== false ? blacklistReal : blacklistNoop;
  const blacklistToDiscord = config.blacklist_to_discord === true ? blacklistReal : blacklistNoop;

  // 测试用
  if (config.debug) {
    logger.info("-------Message-------");
    logger.info(messageData);
    logger.info("-------Sender-------");
    logger.info(sender);
    logger.info("-------End--------");
  }

  // 如果 message_data 不包含 id 字段，则代表该消息为 QQ 文件的占位符消息，直接跳过
  if (!(messageData && "id" in messageData)) return;
  if (platform === "discord" && !await isBridgeableDiscordChannelMessage(ctx, selfId, channelId, messageData)) return;

  let nickname = getInitialNickname(session, sender);
  const elements = messageData.elements ?? [];

  // 同样用真值判断：解析引用失败时 quote 是 null，
  // 而 Object.keys(...).includes("quote") 在那种情况下仍然为真。
  if (elements.length <= 0 && !messageData.quote) return;

  const routeChannel = await resolveDiscordRouteChannel(ctx, config, platform, selfId, channelId);

  for (const { from, to } of findBridgeRoutes(config, platform, selfId, routeChannel.routeChannelId)) {
    // Admin feature switches: QQ<->Discord relay and Discord<->Discord language
    // channel interconnect can be disabled independently, without a restart.
    if (!isInteropAllowed(from.platform, to.platform)) continue;
    try {
      // 三个方向。原先只有二分（目标是 Discord 就按 QQ 源处理），
      // 隐含假设「目标是 Discord 那源一定是 QQ」—— 所以 Discord -> Discord 根本走不到。
      // 现在按【源 + 目标】双平台判定：
      //   QQ -> Discord       handleQQToDiscord
      //   Discord -> Discord  handleDiscordToDiscord（本 fork 新增，主频道 <-> 日语频道）
      //   Discord -> QQ       handleDiscordToQQ
      const shouldContinue = to.platform === "discord"
        ? (from.platform === "discord"
          ? await handleDiscordToDiscord(ctx, config, session, from, to, messageData, elements, sender, nickname, platform, channelId)
          : await handleQQToDiscord(ctx, config, session, from, to, messageData, elements, sender, nickname, platform, channelId, selfId, blacklistToDiscord))
        : await handleDiscordToQQ(ctx, config, session, from, to, messageData, elements, sender, nickname, platform, channelId, routeChannel.thread, blacklistToQQ);

      if (!shouldContinue) return;
    } catch (error) {
      logger.error(error);
    }
  }
};

export function apply(ctx: Context, config: Config) {
  // 先把 LLM 源配置注入进去，再注册任何监听器 ——
  // 否则第一条消息可能在配置注入之前就进来了。
  let llmKey = (config.translate_llm_key ?? "").trim();
  const llmKeyFile = (config.translate_llm_key_file ?? "").trim();
  if (!llmKey && llmKeyFile) {
    try {
      llmKey = fs.readFileSync(llmKeyFile, "utf8").trim();
    } catch (error: any) {
      logger.warn(`无法读取翻译 LLM Key 文件（${llmKeyFile}）：${error?.code || error?.message || error}`);
    }
  }
  setTranslateLlm({
    key: llmKey,
    model: config.translate_llm_model,
    base: config.translate_llm_base,
  });

  // 同样要赶在第一条消息之前装好：给 discord bot 包一层「限流重试 + 引用失败降级」。
  // 见 bridge.ts installDiscordMessageResilience() 的注释（含线上一秒 20 条 429 的实测）。
  installDiscordMessageResilience(ctx);

  ctx.model.extend("bridge_message", {
    id: "unsigned",
    timestamp: "bigint",
    from_message_id: "string",
    from_platform: "string",
    from_channel_id: "string",
    from_guild_id: "string",
    from_sender_id: "string",
    from_sender_name: "string",
    to_message_id: "string",
    to_platform: "string",
    to_channel_id: "string",
    to_guild_id: "string",
    onebot_real_message_id: "string",
  }, {
    primary: "id",
    autoInc: true,
  });

  ctx.on("message", async session => await main(ctx, config, session));

  // for Discord
  ctx.on("discord/message-update", async session => await onDiscordMessageUpdated(ctx, config, session));
  ctx.on("discord/message-delete", async session => await onDiscordMessageDeleted(ctx, config, session));

  // QQ 侧撤回（OneBot notice/group_recall）→ 删除 Discord 上已转发的副本。
  // 用【标准事件名】：适配器把 group_recall 映射成 session.type = "message-deleted"，
  // 而 @satorijs/core 的 dispatch 就是把 session.type 当事件名发出去的。
  // 上面那两行 discord/message-* 是上游留下的旧式写法，全库搜不到发射点（见 README 改动 15）。
  ctx.on("message-deleted", async session => await onQQMessageRecalled(ctx, config, session));
}
