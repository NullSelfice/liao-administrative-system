import { Schema } from 'koishi';

export interface Constant {
  enable: boolean,
  note: string,
  from: Array<BasicType>,
  to: Array<BasicType>
}

export interface BasicType {
  platform: string,
  channel_id: string,
  self_id: string
}

export interface Config {
  words_blacklist: Array<string>,
  /** 白名单短语：屏蔽词若被这些短语完整包住，则视为无害、不予拦截 */
  words_whitelist: Array<string>,
  /** 词表文件路径（每行一个词，# 为注释）。适合放几百上千条的大词表 */
  words_blacklist_file: string,
  /** 屏蔽词是否作用于 Discord -> QQ（保护 QQ 账号，默认开） */
  blacklist_to_qq: boolean,
  /** 屏蔽词是否作用于 QQ -> Discord（默认关：Discord 不会因此封号，过滤是纯亏损） */
  blacklist_to_discord: boolean,
  debug: boolean,
  file_processor: "Koishi" | "QQBot",
  show_discord_avatar: boolean,
  sync_edit_delete: boolean,
  /** QQ 侧撤回时，删除 Discord 上已转发的副本（本 fork 新增，默认开） */
  sync_qq_recall: boolean,
  /** QQ 的 @全体成员 在 Discord 里显示成什么纯文本（默认不 ping） */
  qq_mention_all_text: string,
  /** QQ 的 @全体成员 是否在 Discord 触发 @everyone（默认关：要能只在 QQ 喊全员） */
  qq_mention_all_ping: boolean,
  show_discord_channel_name: boolean,
  discord_default_avatar_color: 99 | 0 | 1 | 2 | 3 | 4,
  download_threads: number,
  qq_file_limit: number,
  discord_file_limit: number,
  // —— 以下为本 fork 新增 ——
  /** 翻译总开关 */
  translate_enable: boolean,
  /** QQ -> Discord 时追加英文译文 */
  translate_to_discord: boolean,
  /** Discord -> QQ 时追加中文译文 */
  translate_to_qq: boolean,
  /** 译文行的前缀 */
  translate_prefix: string,
  /** 超过该长度的消息不翻译（避免浪费配额与拖慢发送） */
  translate_max_length: number,
  /** QQ -> Discord 双语时，把原文改为小字斜体灰色（Discord 子文本） */
  dim_original: boolean,
  /** Discord -> QQ 命中屏蔽词时，用来替代正文的提示文案 */
  blocked_notice: string,
  /** 所有翻译源都失败时，在消息后追加的提示文案（Discord 侧渲染为小字斜体；留空则不提示） */
  translate_fail_notice: string,
  /** OpenAI 兼容 LLM 的 API Key。留空则不用该源（退回内置免费抓取源） */
  translate_llm_key: string,
  /** 从容器内文件读取 LLM Key（与 translate_llm_key 二选一；都配置时 key 字段优先） */
  translate_llm_key_file: string,
  /** LLM 模型编码 */
  translate_llm_model: string,
  /** LLM 接口基址，不要带 /chat/completions */
  translate_llm_base: string,
  /** Discord 自定义表情（face）不同步到 QQ；贴纸/未知类型本来就会被忽略 */
  drop_discord_emoji: boolean,
  /** 指令前缀：以此开头的消息视为给机器人自身的指令，不转发（留空关闭） */
  /** 允许「机器人自己发的消息」被转发的 Discord 频道（十月的发言就在这些频道里，要转给 QQ 与语言频道） */
  allow_self_channels: string[],
  command_prefix: string,
  /** 按 Discord 频道指定 QQ -> Discord 的翻译目标语言（键=频道ID，值=语言代码）。缺省 en */
  translate_lang_by_channel: Record<string, string>,
  /** 按 Discord 频道指定转发到 QQ 时使用的前缀（键=频道ID）。缺省 [辽DC] */
  qq_prefix_by_channel: Record<string, string>,
  constant?: Array<Constant>
};

declare module "koishi" {
  interface Tables {
    bridge_message: BridgeMessage
  }
}

export interface BridgeMessage {
  id: number,
  timestamp: bigint,
  from_message_id: string,
  from_platform: string,
  from_channel_id: string,
  from_guild_id: string,
  from_sender_id: string,
  from_sender_name: string,
  to_message_id: string,
  to_platform: string,
  to_channel_id: string,
  to_guild_id: string,
  onebot_real_message_id: string
}

export const Config: Schema<Config> = Schema.object({
  words_blacklist: Schema.array(String).description("屏蔽词（子串匹配；英文自动加词边界）"),
  blacklist_to_qq: Schema.boolean()
    .description("屏蔽词作用于 Discord → QQ（保护 QQ 账号）。默认开启")
    .default(true),
  blacklist_to_discord: Schema.boolean()
    .description("屏蔽词作用于 QQ → Discord。默认关闭 —— Discord 不会因这类内容封号，而上游行为是整条丢弃消息，等于白白丢失信息")
    .default(false),
  words_blacklist_file: Schema.string()
    .description("词表文件路径（每行一个词，# 开头为注释）。内容与「屏蔽词」合并生效；改动后无需重启")
    .default(""),
  words_whitelist: Schema.array(String)
    .description("白名单短语：屏蔽词若被这些短语完整包住则放过。用于消除中文误触发，例如把人中共有一类无害搭配加进来")
    .default([]),
  debug: Schema.boolean().description("开启 Debug 模式").default(false),

  allow_self_channels: Schema.array(String)
    .description("这些频道里「机器人自己发的消息」照常转发（十月的发言就在这些频道）。留空则完全沿用旧行为：机器人自己的消息一律不转。")
    .default(["1549196041318965258"]),

  command_prefix: Schema.string()
    .default("!")
    .description(
      "指令前缀。以此开头的消息会被视为给机器人自身的指令，不转发到对面（由 dc-modtools 插件处理）。留空则关闭该过滤。",
    ),

  file_processor: Schema.union([
    Schema.const("Koishi"),
    Schema.const("QQBot")
  ]).default("Koishi").description("将由哪个平台处理文件（对于 Discord -> QQ 来说，建议使用可以访问 Discord 的平台处理，通常为 Koishi）"),

  show_discord_avatar: Schema.boolean().description("显示 Discord 头像").default(true),
  sync_edit_delete: Schema.boolean().description("同步消息的编辑和删除").default(false),
  sync_qq_recall: Schema.boolean().description("QQ 侧撤回消息时，删除 Discord 上已转发的副本（纯删除，不留提示）").default(true),
  qq_mention_all_text: Schema.string().description("QQ 的 @全体成员 在 Discord 里显示成的纯文本（不会 ping 任何人）").default("[QQ @全体成员]"),
  qq_mention_all_ping: Schema.boolean().description("QQ 的 @全体成员 是否在 Discord 触发 @everyone。默认关 —— 这样 QQ 全员可以单独喊").default(false),
  show_discord_channel_name: Schema.boolean().description("转发消息到 QQ 时显示 Discord 的频道名称").default(false),

  discord_default_avatar_color: Schema.union([
    Schema.const(99).description("随机颜色"),
    Schema.const(0).description("蓝色"),
    Schema.const(1).description("灰色"),
    Schema.const(2).description("绿色"),
    Schema.const(3).description("橙色"),
    Schema.const(4).description("红色"),
  ]).default(0).description("Discord 默认头像颜色"),

  download_threads: Schema.number().description("下载文件时的默认线程数").default(4),
  qq_file_limit: Schema.number().description("QQ 文件上传大小上限，单位为字节").default(20971520),
  discord_file_limit: Schema.number().description("Discord 文件上传大小上限，单位为字节（该选项不宜设置太高，避免超过 Discord 本身的限制）").default(10485760),

  // —— 以下为本 fork 新增 ——
  translate_enable: Schema.boolean().description("启用双向翻译（在对方平台额外换行显示一句译文）").default(true),
  translate_to_discord: Schema.boolean().description("QQ → Discord 时追加英文译文").default(true),
  translate_to_qq: Schema.boolean().description("Discord → QQ 时追加中文译文").default(true),
  translate_prefix: Schema.string().description("译文行前缀").default("🌐 "),
  translate_max_length: Schema.number().description("超过该长度的消息不翻译（字符数）").default(500),
  translate_lang_by_channel: Schema.dict(String)
    .description("\u6309 Discord \u9891\u9053\u6307\u5b9a QQ \u2192 Discord \u7684\u7ffb\u8bd1\u76ee\u6807\u8bed\u8a00\uff08\u952e=\u9891\u9053ID\uff0c\u503c=\u8bed\u8a00\u4ee3\u7801\u5982 ja\uff09\u3002\u672a\u914d\u7f6e\u7684\u9891\u9053\u4ecd\u7ffb\u82f1\u6587")
    .default({}),
  qq_prefix_by_channel: Schema.dict(String)
    .description("\u6309 Discord \u9891\u9053\u6307\u5b9a\u8f6c\u53d1\u5230 QQ \u65f6\u7684\u524d\u7f00\uff08\u952e=\u9891\u9053ID\uff0c\u503c=\u524d\u7f00\u6587\u672c\uff09\u3002\u672a\u914d\u7f6e\u7684\u9891\u9053\u7528 [\u8fBDDC]")
    .default({}),
  dim_original: Schema.boolean()
    .description("QQ → Discord 遇到双语消息时，把原文改为小字、斜体、灰色（Discord 子文本语法），让译文成为视觉主体")
    .default(true),
  blocked_notice: Schema.string()
    .description("Discord → QQ 命中屏蔽词时，用来替代正文的提示文案（屏蔽词列表见上方「屏蔽词」）")
    .default("*请前往DC端查看内容*"),
  translate_fail_notice: Schema.string()
    .description("所有翻译源都失败时，在消息后追加一行提示（Discord 侧渲染为小字斜体，QQ 侧用【】包裹；留空则不提示）")
    .default("翻译暂不可用"),
  translate_llm_key: Schema.string()
    .description("OpenAI 兼容 LLM 的 API Key。配置密钥文件时也可留空；管理员端选择“LLM”方案时使用。注意：消息正文会发送给该服务商")
    .default(""),
  translate_llm_key_file: Schema.string()
    .description("从文件读取 LLM API Key 的路径（如 /koishi/.secrets/deepseek_key），避免把密钥写进配置文件；translate_llm_key 非空时优先")
    .default(""),
  translate_llm_model: Schema.string()
    .description("LLM 模型编码。z.ai 免费的有 glm-4.7-flash / glm-4.5-flash；智谱中国大陆站是 glm-4-flash-250414")
    .default("glm-4.7-flash"),
  translate_llm_base: Schema.string()
    .description("LLM 接口基址（不要带 /chat/completions）。z.ai 国际站 https://api.z.ai/api/paas/v4 ；智谱中国大陆站 https://open.bigmodel.cn/api/paas/v4")
    .default("https://api.z.ai/api/paas/v4"),
  drop_discord_emoji: Schema.boolean().description("Discord 的自定义表情不同步到 QQ（贴纸与未知类型本来就会被忽略）").default(true),

  constant: Schema.array(Schema.object({
    enable: Schema.boolean().description("启用").default(true),
    note: Schema.string().description("备注"),
    from: Schema.array(Schema.object({
      platform: Schema.string().description("来源平台"),
      channel_id: Schema.string().description("频道ID"),
      self_id: Schema.string().description("自身ID")
    })),
    to: Schema.array(Schema.object({
      platform: Schema.string().description("目标平台"),
      channel_id: Schema.string().description("频道ID"),
      self_id: Schema.string().description("自身ID")
    }))
  }))
});
