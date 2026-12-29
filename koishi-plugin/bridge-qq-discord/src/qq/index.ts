import { Bot, Context, Dict, h, Session, HTTP } from "koishi";
import { getBinary, logger, getDate, BlacklistDetector, generateMessageBody } from "../utils";
import { Config, BasicType } from "../config";
import { MessageBody } from "../types";
import { appendTranslation, failNoticeFor } from "../translate";
import { normaliseForwardMessages, resolveForwardContents } from "../bridge";
import { v4 as uuidv4 } from "uuid";

// return stop = false 相当于 break

export default class ProcessorQQ {
	// return [stop, reason]
	static async process(
		elements: h[],
		session: Session,
		config: Config,
		[from, to]: [BasicType, BasicType],
		ctx: Context,
		message_body: MessageBody,
		Blacklist: BlacklistDetector
	): Promise<[boolean, string]> {
		const http = ctx.http;
		const dc_bot = ctx.bots[`discord:${to.self_id}`];

		for (const element of elements) {
			switch (element.type) {
				case "at": {
					// https://github.com/Cola-Ace/koishi-plugin-bridge-discord-qq/issues/4
					if (element.attrs.type === "all") {
						// ★ 2026-09-19 领袖：QQ 的 @全体成员**不要**在 Discord 变成 @everyone ——
						//   需要一个「只在 QQ 喊全员、不打扰 Discord」的方式。
						//   这里只落一段**纯文本**标记（Discord 不会因为纯文本而 ping），并且显式把
						//   mentionEveryone 压成 false —— index.ts 用它决定 webhook 的
						//   allowed_mentions.parse，false 等于「谁都不许被解析成 mention」。
						//   想恢复旧行为（QQ @全体 → Discord @everyone）：配置里把
						//   qq_mention_all_ping 打开即可。
						const pingAll = config.qq_mention_all_ping === true;
						const marker = config.qq_mention_all_text || "[QQ @全体成员]";
						message_body.text += pingAll ? "@everyone" : marker;
						message_body.validElement = true;
						message_body.mentionEveryone = pingAll;
						break;
					}

					const [stop, reason] = await this.at(element.attrs.id, from.channel_id, session, message_body);
					if (stop) return [true, reason];

					break;
				}

				case "face": {
					const [stop, reason] = await this.face(element.children[0].attrs.src, message_body, http);
					if (stop) return [true, reason];

					break;
				}
				case "mface": {
					const [stop, reason] = await this.face(element.attrs.url, message_body, http);
					if (stop) return [true, reason];

					break;
				}
				case "file": {
					const [stop, reason] = await this.file(element.attrs, config.discord_file_limit, session, message_body, from.channel_id, http);
					if (stop) return [true, reason];

					break;
				}
				case "forward": {
					// 改动 19：新版适配器不给 attrs.content，要用 get_forward_msg 拉（见 bridge.ts 的说明）。
					// 取不到内容时**退化成一条纯文本提示**，而不是让整条消息报错消失。
					const resolved = await resolveForwardContents(session, element);
					if (!resolved.contents.length) {
						logger.warn(`合并转发：取不到子消息内容（${resolved.source}）——${resolved.reason ?? "原因未知"}，退化为提示`);
						message_body.text += "【检测到合并转发消息，但这次没能取到内容，请前往 QQ 查看】";
						message_body.validElement = true;
						break;
					}
					logger.info(`合并转发：解析到 ${resolved.contents.length} 条子消息（来源 ${resolved.source}）`);
					await this.forward(Blacklist, to.channel_id, resolved.contents, dc_bot, [from, to], ctx, config);
					return [true, "done"];
				}
				case "img": {
					const [stop, reason] = await this.image(element.attrs.src, message_body, http, config.discord_file_limit);
					if (stop) return [true, reason];

					break;
				}
				case "json": {
					const [stop, reason] = this.json(element.attrs.data, message_body);
					if (stop) return [true, reason];

					break;
				}
				case "text": {
					const [stop, reason] = this.text(Blacklist, element.attrs.content, message_body);
					if (stop) return [true, reason];

					break;
				}
				case "video": {
					const [stop, reason] = await this.video(element.attrs, config.discord_file_limit, message_body, http, session);
					if (stop) return [true, reason];

					break;
				}
				default: {
					break;
				}
			}
		}

		return [false, ""];
	}

	static async at(uid: string, group_id: string, session: Session, message_body: MessageBody): Promise<[boolean, string]> {
		const member = await session.onebot.getGroupMemberInfo(group_id, uid, true);

		// https://github.com/Cola-Ace/koishi-plugin-bridge-discord-qq/issues/6
		const name = member.card === "" ? member.nickname : member.card;
		message_body.text += `\`@${name}\``;
		message_body.validElement = true;

		return [false, ""];
	}

	static async face(url: string, message_body: MessageBody, http: HTTP): Promise<[boolean, string]> {
		if (url === "") return [false, ""];

		// 同一个坑：表情图下载失败时以前会因 null.split 抛错，整条消息消失
		return this.appendImage(url, message_body, http);
	}

	/**
	 * 「超限提醒」只允许每条 QQ 消息说一次。
	 *
	 * ★ 2026-11-01：一条 QQ 消息会按**路由**被处理多次（现在 QQ 群 ↔ 4 个 Discord 频道 = 4 次），
	 *   而回发到 QQ 的提醒写在 file()/video() 里，于是群友发一个大视频，群里会被刷 4 遍同样的话。
	 *   这里按 平台:频道:消息id 记一个短时窗口，只有第一条路由真正发提醒。
	 */
	private static noticeSentAt = new Map<string, number>();
	private static NOTICE_TTL = 10 * 60 * 1000;

	private static shouldNotifyOnce(key: string): boolean {
		const now = Date.now();
		if (this.noticeSentAt.size > 200) {
			for (const [k, t] of this.noticeSentAt) if (now - t > this.NOTICE_TTL) this.noticeSentAt.delete(k);
		}
		const last = this.noticeSentAt.get(key) || 0;
		if (now - last < this.NOTICE_TTL) return false;
		this.noticeSentAt.set(key, now);

		return true;
	}

	private static noticeKey(session: Session): string {
		return `${session.platform}:${session.channelId}:${session.messageId}`;
	}

	static async file(attrs: Dict, discord_file_limit: number, session: Session, message_body: MessageBody, group_id: string, http: HTTP): Promise<[boolean, string]> {
		try {
			const url = await session.onebot.getGroupFileUrl(group_id, attrs.fileId, 102);
			const filename = attrs.file;
			const download_url = `${url}${filename.replace(/ /g, "%20")}`;
			if (parseInt(attrs.fileSize) > discord_file_limit) {
				message_body.text += `【检测到大小大于设置上限的文件，请自行下载】\n下载链接：${download_url}\n文件名：${filename}`;
				message_body.validElement = true;

				const key = this.noticeKey(session);
				if (this.shouldNotifyOnce(key)) {
					await session.send(`${h.quote(session.messageId)}【该条消息中的文件大小超出限制，已发送文件直链到 Discord 以供下载】`);
				} else {
					logger.debug(`超限提醒已发过，跳过重复（${key}）`);
				}

				return [false, ""];
			}

			const [file, _, error] = await getBinary(download_url, http);
			if (error !== null) {
				message_body.text += "【文件传输失败，请联系管理员】";
				message_body.validElement = true;

				return [false, ""];
			}

			message_body.form.append(`files[${message_body.n}]`, file, filename);
			message_body.n++;
			message_body.validElement = true;
			message_body.hasFile = true;
			message_body.text += "【检测到文件，若没有收到请前往q群查看】";
		} catch (error) {
			logger.info(error);
			message_body.text += "【文件传输失败，请联系管理员】";
			message_body.validElement = true;
		}

		return [false, ""];
	}

	static async forward(blacklist: BlacklistDetector, channel_id: string, contents: Array<object>, dc_bot: Bot, [from, to]: [BasicType, BasicType], ctx: Context, config: Config): Promise<void> {
		// 改动 19：先挡住空/非法内容 —— 以前 `for (const content of undefined)` 会抛
		// `TypeError: contents is not iterable`，整条合并转发消失，还会白建一个 Discord thread。
		const list = normaliseForwardMessages(contents);
		if (!list.length) {
			logger.warn("合并转发：内容为空或形状不认识，跳过（不建 thread）");
			return;
		}
		contents = list;

		const thread = await dc_bot.internal.startThreadWithoutMessage(channel_id, { name: `转发消息 ${getDate()}`, type: 11 });
		await dc_bot.internal.modifyChannel(thread.id, { locked: true });

		for (const content of contents) {
			// 单条消息
			const message_body: MessageBody = generateMessageBody();
			let bridge_message = false;
			let avatar = "";
			let nickname = "";
			if (content["sender"]["user_id"] === from.self_id) bridge_message = true;

			for (const element of content["message"]) {
				switch (element.type) {
					// face 和 mface 在转发消息中都为表情名称 (text)
					case "forward": {
						message_body.text += "【检测到嵌套合并转发消息，请前往 QQ 查看】";
						message_body.validElement = true;

						break;
					}
					case "image": {
						if (bridge_message && avatar === "") {
							avatar = element["data"]["url"];

							break;
						}
						await this.image(element["data"]["url"], message_body, ctx.http, config.discord_file_limit);

						break;
					}
					case "json": {
						this.json(element["data"]["data"], message_body);

						break;
					}
					case "text": {
						this.text(blacklist, element["data"]["text"], message_body);

						break;
					}
					default: {
						break;
					}
				}
			}

			if (!message_body.validElement) continue;

			// 实现发送消息功能
			let webhook_url = "";
			let webhook_id = "";
			let has_webhook = false;
			const webhooks_list = await dc_bot.internal.getChannelWebhooks(channel_id);

			for (const webhook of webhooks_list) {
				if (webhook["user"]["id"] === to.self_id && "url" in webhook) {
					webhook_url = webhook["url"];
					webhook_id = webhook["id"];
					has_webhook = true;
				}
			}

			if (!has_webhook) {
				const webhook = await dc_bot.internal.createWebhook(channel_id, { name: "Bridge" });
				webhook_url = webhook["url"];
				webhook_id = webhook["id"];
			}

			// 本 fork 新增：合并转发里的每一条也追加英文译文。
			// 这条路径原本有自己独立的发送逻辑，不经过 handleQQToDiscord，
			// 因此漏掉了翻译——QQ 群里合并转发很常见，必须一并处理。
			let discord_content = message_body.text;
			if (config.translate_enable !== false && config.translate_to_discord !== false) {
				discord_content = await appendTranslation(
					ctx.http,
					message_body.text,
					// 按频道覆盖目标语言（与主路径一致）
					(config.translate_lang_by_channel ?? {})[channel_id] || "en",
					config.translate_prefix ?? "🌐 ",
					config.translate_max_length ?? 500,
					config.dim_original !== false,
					failNoticeFor(true, config.translate_fail_notice ?? "翻译暂不可用"),
				);
			}

			const payload_json = JSON.stringify({
				content: discord_content,
				username: nickname === "" ? `[QQ:${content["sender"]["user_id"]}] ${content["sender"]["nickname"]}` : nickname,
				avatar_url: avatar === "" ? `https://q.qlogo.cn/headimg_dl?dst_uin=${content["sender"]["user_id"]}&spec=640` : avatar,
				embeds: message_body.embed,
			});
			message_body.form.append("payload_json", payload_json);

			try {
				await ctx.http.post(`${webhook_url}?wait=true&thread_id=${thread.id}`, message_body.form);
			} catch (error) {
				logger.error(error);
			}

			if (!has_webhook) {
				await dc_bot.internal.deleteWebhook(webhook_id);
			}
		}
	}

	/**
	 * 把一张 QQ 图下载下来塞进 Discord 的表单。
	 *
	 * ★ 2026-11-01：以前这里直接 `type.split("/")` —— 一旦图片下载失败（getBinary 返回 null），
	 *   就会抛 TypeError，整条消息连同文字一起消失（7 天里 585 次）。现在：
	 *   · 下载失败 → 记一条 warn（带 URL 和状态码）+ 在正文里留一句提示，消息照常发；
	 *   · 超过 Discord 上传上限 → 不硬传，改成把直链贴进正文。
	 */
	static async appendImage(url: string, message_body: MessageBody, http: HTTP, limit?: number): Promise<[boolean, string]> {
		if (!url) return [false, ""];
		// 先试一次；失败再来一次（QQ 图床偶尔抽风，重试一次能救回大部分「有时候丢图」）
		let [blob, type, error] = await getBinary(url, http);
		if (!blob || !type) {
			await new Promise((resolve) => setTimeout(resolve, 500));
			[blob, type, error] = await getBinary(url, http);
		}
		if (!blob || !type) {
			logger.warn(`图片下载失败（跳过，消息照发）：${error ?? "未知原因"} | ${String(url).slice(0, 140)}`);
			message_body.text += "【一张图片没能取到，请前往 QQ 查看】";
			message_body.validElement = true;

			return [false, ""];
		}
		const size = Number((blob as any).size ?? 0);
		if (limit && size > limit) {
			logger.warn(`图片超过 Discord 上限（${size} > ${limit}），改为贴直链：${String(url).slice(0, 140)}`);
			message_body.text += `【一张图片超过上传上限（${(size / 1048576).toFixed(1)}MB），直链：${url}】`;
			message_body.validElement = true;

			return [false, ""];
		}
		const ext = (String(type).split("/")[1] || "jpg").replace(/[^a-zA-Z0-9]/g, "") || "jpg";
		message_body.form.append(`files[${message_body.n}]`, blob, `${uuidv4()}.${ext}`);
		message_body.n++;
		message_body.validElement = true;

		return [false, ""];
	}

	static async image(url: string, message_body: MessageBody, http: HTTP, limit?: number): Promise<[boolean, string]> {
		return this.appendImage(url, message_body, http, limit);
	}

	static json(raw: string, message_body: MessageBody): [boolean, string] {
		const data = JSON.parse(raw);
		switch (data["app"]) {
			case "com.tencent.structmsg": {
				let image = {};

				if ("preview" in data["meta"]["news"]) image = { url: data["meta"]["news"]["preview"] };

				message_body.embed = [
					{
						author: {
							name: data["meta"]["news"]["title"],
						},
						description: `${data["meta"]["news"]["desc"]}\n\n[点我跳转](${data["meta"]["news"]["jumpUrl"]})`,
						footer: {
							text: data["meta"]["news"]["tag"],
							icon_url: data["meta"]["news"]["source_icon"],
						},
						color: 2605017,
						image,
					},
				];
				message_body.validElement = true;

				break;
			}
			case "com.tencent.miniapp_01": {
				const image = {
					url: `https://${data["meta"]["detail_1"]["preview"]}`,
				};

				message_body.embed = [
					{
						description: `${data["meta"]["detail_1"]["desc"]}\n\n[点我跳转](${data["meta"]["detail_1"]["qqdocurl"]})`,
						author: {
							name: data["meta"]["detail_1"]["title"],
							icon_url: data["meta"]["detail_1"]["icon"],
						},
						color: 2605017,
						image,
					},
				];
				message_body.validElement = true;

				break;
			}
			case "com.tencent.forum": {
				const detail = data["meta"]["detail"];
				const feed = detail["feed"];

				const image = {
					url: feed["images"][0]["pic_url"],
				};

				message_body.embed = [
					{
						description: `${feed["title"]["contents"][0]["text_content"]["text"]}\n\n*浏览 ${feed["view_count"]} | 赞 ${feed["prefer_count"]}*\n\n[点我跳转](${detail["jump_url"]})`,
						author: {
							name: detail["channel_info"]["guild_name"],
							icon_url: detail["channel_info"]["guild_icon"],
						},
						footer: {
							text: "腾讯频道",
						},
						color: 2605017,
						image,
					},
				];
				message_body.validElement = true;

				break;
			}
			default: {
				break;
			}
		}
		return [false, ""];
	}

	static text(blacklist: BlacklistDetector, message_content: string, message_body: MessageBody): [boolean, string] {
		// for (let word of blacklist) {
		//   if (message_content.toLowerCase().indexOf(word.toLowerCase()) != -1) return [true, "found blacklist words"];
		// }
		if (blacklist.check(message_content)) return [true, "found blacklist words"];

		message_body.text += message_content;
		message_body.validElement = true;

		return [false, ""];
	}

	static async video(attrs: Dict, discord_file_limit: number, message_body: MessageBody, http: HTTP, session: Session): Promise<[boolean, string]> {
		if (parseInt(attrs.fileSize) > discord_file_limit) {
			message_body.text += `【检测到大小大于设置上限的视频，请自行下载】\n下载链接：${attrs.src || attrs.url}\n文件名：${attrs.file}`;
			message_body.validElement = true;

			const key = this.noticeKey(session);
			if (this.shouldNotifyOnce(key)) {
				await session.send(`${h.quote(session.messageId)}【该条消息中的视频大小超出限制，已发送视频直链到 Discord 以供下载】`);
			} else {
				logger.debug(`超限提醒已发过，跳过重复（${key}）`);
			}

			return [false, ""];
		}

		const [file, _] = await getBinary(attrs.src || attrs.url, http);
		message_body.form.append(`files[${message_body.n}]`, file, attrs.file);
		message_body.n++;
		message_body.validElement = true;
		message_body.hasFile = true;
		message_body.text += "【检测到视频，若没有收到请前往 QQ 查看】";

		return [false, ""];
	}
}
