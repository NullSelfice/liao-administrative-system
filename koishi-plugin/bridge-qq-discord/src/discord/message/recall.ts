// @ts-nocheck
import { Context } from "koishi";
import type { Session } from "koishi";
import { describeDiscordError, findDiscordBot } from "../../bridge";
import { Config } from "../../config";
import { logger } from "../../utils";
import { isInteropAllowed } from "../../runtime-state";

/**
 * QQ 侧撤回 → 删除 Discord 上已转发的副本（纯删除，不留提示）。
 *
 * 事件形状（koishi-plugin-adapter-onebot/lib/index.js 459-464 行）：
 *   OneBot notice/group_recall →  session.type    = "message-deleted"
 *                                 session.subtype = "group"
 *                                 session.messageId = 被撤回的消息 id
 *                                 session.guildId / channelId = 群号
 *                                 session.userId = 原发送者，session.operatorId = 操作者
 *
 * ★ 事件名用标准名 "message-deleted"，**不要**学上游插件那样写 "discord/message-delete"：
 *   @satorijs/core 的 Bot.dispatch 是 `for (const event of events) this.context.emit(session, event, session)`，
 *   而 events 就是 [session.type] —— 即事件名等于 session.type 本身；
 *   全库 grep 也搜不到任何地方会发射带横线的那个名字（上游那两个监听器因此很可能从未生效，见 README 改动 15）。
 *
 * 删除对象是【webhook 发出的副本】，所以需要 bot 在该频道有 MANAGE_MESSAGES。
 * 实测三个桥接频道都有（raw perms 326954511360，含 MANAGE_MESSAGES）。
 *
 * 三个桥接频道各有一条副本记录，全部删掉；删成功后顺手清掉对应的 bridge_message 行 ——
 * 留着它会让「回复被撤回的那条 QQ 消息」时去取一个已不存在的 Discord 消息（取不到会抛，见改动 14.2）。
 */
export default async function onQQMessageRecalled(ctx: Context, config: Config, session: Session) {
  if (config.sync_qq_recall === false) return;
  if (!isInteropAllowed("onebot", "discord")) return;
  if (session.platform !== "onebot") return;
  if (session.subtype !== "group") return;

  const groupId = String(session.guildId ?? session.channelId ?? "");
  const messageId = String(session.messageId ?? "");
  if (!groupId || !messageId) return;

  const records = await ctx.database.get("bridge_message", {
    from_platform: "onebot",
    from_channel_id: groupId,
    from_message_id: messageId,
  });

  if (records.length === 0) {
    // 撤回的东西没被转发过（比如黑名单拦下的、机器人自己的消息、别的群的），没什么可做的。
    // 这条属于排查用的诊断信息，走 debug —— 否则群里每次撤回都会刷一行。
    logger.debug(`[撤回同步] 群 ${groupId} 撤回消息 ${messageId}，无桥接记录，忽略`);
    return;
  }

  const dcBot = findDiscordBot(ctx);
  if (!dcBot) {
    logger.warn(`[撤回同步] 消息 ${messageId} 有 ${records.length} 条桥接记录，但没有可用的 Discord bot，跳过`);
    return;
  }

  let deleted = 0;
  let alreadyGone = 0;
  let failed = 0;

  for (const record of records) {
    if (record.to_platform !== "discord" || !record.to_message_id || !record.to_channel_id) continue;

    let gone = false;
    try {
      await dcBot.deleteMessage(record.to_channel_id, record.to_message_id);
      gone = true;
      deleted++;
    } catch (error) {
      const text = String(error?.message ?? error ?? "");
      // 10008 Unknown Message = 副本已经不在了（之前被手动删过），按「已删除」处理
      if (text.includes("10008") || /Unknown Message/i.test(text)) {
        gone = true;
        alreadyGone++;
      } else {
        failed++;
        logger.warn(
          `[撤回同步] 删除 Discord 副本失败 ${record.to_channel_id}/${record.to_message_id}：${describeDiscordError(error)}`,
        );
      }
    }

    // 只有副本确实不在了才清映射行 —— 删失败还留着，说明那条副本还在 Discord 上
    if (gone) {
      try {
        await ctx.database.remove("bridge_message", { id: record.id });
      } catch (error) {
        logger.warn(`[撤回同步] 清理桥接记录 ${record.id} 失败：${describeDiscordError(error)}`);
      }
    }
  }

  logger.info(
    `[撤回同步] QQ 消息 ${messageId} 撤回 → Discord 副本：删除 ${deleted} 条` +
      (alreadyGone ? `，本就不存在 ${alreadyGone} 条` : "") +
      (failed ? `，失败 ${failed} 条` : ""),
  );
}
