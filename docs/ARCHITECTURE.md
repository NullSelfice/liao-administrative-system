# 架构说明

## 组件拓扑

```
Flutter App (Windows / Android)
        │ HTTPS  https://www.selfice.pw/las-api/...
        ▼
OpenResty (1Panel-openresty-Y4jR, host network)
  ├─ /las-api/control/*  → 127.0.0.1:5181  LiaoAdmin.Api --mode controller (常驻)
  └─ /las-api/*          → 127.0.0.1:5180  LiaoAdmin.Api --mode api
                                │
              ┌─────────────────┼─────────────────────┐
              ▼                 ▼                     ▼
   SQLite /opt/liao-admin/   docker / systemctl    Discord API (OAuth + Bot REST)
   data/liao-admin.db         (napcat, October)    
              │
              ▼
   /opt/qqdiscord/koishi/data/liao-admin/runtime.json
              │  (bind mount → /koishi/data/liao-admin/runtime.json)
              ▼
   Koishi bridge-qq-discord 插件（逐条消息读取 mtime 缓存）
              ▼
   Discord 频道 / QQ 群 / 翻译源
```

## 双进程：API 与常驻控制器

- **API**（`--mode api`）：业务接口、OAuth 回调、数据库迁移、运行时文件写入。systemd 单元 `liao-admin-api.service`，`Restart=on-failure`。
- **控制器**（`--mode controller`）：始终在线，提供 `/me`、`/power/status`、`/power/start`、`/power/stop`。它直接读同一 SQLite 的会话表验证 token，因此 **API 被关闭时仍然可用**。
  - 只有 owner（Discord ID `924819012037263471`）可以 `stop`；任何有效管理员会话都可以 `start`。
  - 启动/关闭通过 `systemctl start|stop liao-admin-api.service`；`/power/status` 同时检查 systemd 与 `GET /health`。
  - 启动时读取 `server.desiredOnline` 设置并同步实际服务状态（`StartupSync`）。
  - `systemctl stop` 是正常停止，不触发 `Restart=on-failure`；重启机器后按 `server.desiredOnline` 恢复。
- 两个进程共享 SQLite（WAL 模式 + busy_timeout 10s），使用不同的监听端口（API 5180，控制器 5181，仅绑定 127.0.0.1）。

## 登录与权限（流程 A）

1. App `POST /las-api/auth/start`（platform=windows/android）→ 后端生成随机 flowId、state、PKCE `code_verifier`/`S256 challenge`，保存 10 分钟有效的 `auth_flows` 行，返回 Discord 授权 URL。App 用系统浏览器打开。
2. 用户在 Discord 同意后回调 `GET /las-api/auth/callback?code&state`。后端：
   - 校验 state 属于未使用、未过期的 flow；
   - `POST /oauth2/token`（PKCE；如配置了 `Discord:ClientSecret` 则一并携带）；
   - `GET /users/@me` 取用户资料；
   - 用 **LAS bot token** 调 `GET /guilds/{guild}/members/{user}` 校验是否在群内、roles 是否包含指定身份组；
   - 结果写入 flow（authorized / denied / error），回调页返回中文提示，**关闭该 flow，避免 App 继续轮询**。
3. App 轮询 `POST /las-api/auth/poll {flowId}`（1.5s 间隔、最多 5 分钟）：
   - pending：继续；
   - denied：App 先清除本地 token，再切到无权限页，显示「很抱歉，您暂无权限」并在 3 秒后退出；下次启动不会自动登录；
   - authorized：后端此时才创建用户记录、30 天会话、一次性返回不透明 token（DB 仅存 SHA-256），App 存本地私有文件；用户 DTO 带 `isAdmin=true`；
   - error/expired：显示登录失败/过期，可重试。
4. 之后请求带 `Authorization: Bearer <token>`。`SessionService.ValidateAsync` 校验哈希、过期、撤销状态；每 5 分钟用 bot token 复验群成员身份与身份组，失去权限立即撤销会话。
5. 权限矩阵：

| 操作 | 普通管理员（有角色） | 特定用户（924819012037263471） |
|---|---|---|
| 登录、查看首页/翻译/互通/设置 | ✅ | ✅ |
| 翻译语言对/方案开关 | ✅ | ✅ |
| 互通两个总开关、NapCat 开启尝试、QQ 登录尝试 | ✅ | ✅ |
| QQ 扫码登录（创建会话 / 扫码页 / 状态接口） | ❌ 403 | ✅ |
| 关闭/开启 APP 服务器 | 仅能尝试开启 | ✅ 可关闭/开启 |
| 十月总开关 / 每日城镇监视 / 每日报告 / 应答服务开关 | ❌ 403 | ✅ |
| 编辑城镇监视名单、每日报告国家名单 | ❌ 403 | ✅ |
| 修改续费信息 | ❌ 403 | ✅ |

所有写操作记录到 `audit_logs`（操作者 Discord ID、动作、结果、IP、时间）。

## 运行时状态文件

后端每次设置变更后原子写入（临时文件 + rename）：

```json
{
  "version": 1,
  "updatedAtUtc": "2026-12-29T13:19:46Z",
  "translation": {
    "pairs": { "en-zh": true, "en-ja": true, "en-ko": true, "zh-ja": true, "zh-ko": true, "ja-ko": true },
    "provider": "auto"
  },
  "interop": { "qqDiscordEnabled": true, "discordInterconnectEnabled": true }
}
```

Koishi 插件 `src/runtime-state.ts`：
- 文件缺失/损坏：默认全部开启、`auto`，桥接不受影响；
- 以绝对路径 + mtime 缓存，后端原子写入后下一条消息生效；
- `provider` 允许值：`auto | google-dict | google-gtx | mymemory | llm`（未知值回退 auto）；
- 互通门控：`from/to` 只要有一方是 `onebot` → 受 `qqDiscordEnabled` 控制；双方都是 `discord` → 受 `discordInterconnectEnabled` 控制；编辑/删除/撤回同步也检查相应方向。
- Discord 语言频道互转（`handleDiscordToDiscord` + `src/discord/relay-format.ts`）：`at` 元素解析成 `@服务器昵称` 行内代码（角色/`@everyone`/`@here` 也支持，优先成员昵称，失败逐级回退；`allowed_mentions.parse=[]` 不会真实 ping）；`img` 元素下载后作为 webhook 附件重新上传（最多 10 个、受 `discord_file_limit` 限制），图片下载/上传失败时给原消息跳转链接而不是 CDN 链接。
- 翻译门控：`appendTranslation` 先按脚本特征检测语言（韩文 > 假名 > 汉字 > 拉丁），映射到六对开关之一；未检测出或语言对关闭时直接返回原文，不产生「翻译失败」提示；`auto` 只走 Google 词典 → gtx → MyMemory，**不会悄悄用付费 LLM**；显式选择 `llm` 时才使用 DeepSeek（`thinking:{type:"disabled"}`）。
- 翻译缓存键包含 `provider + target + plain text`，切换方案立即生效。
- LLM key 从容器内 `/koishi/.secrets/deepseek_key` 读取（`translate_llm_key_file`），不写入 `koishi.yml`。

## API 一览（nginx 去掉 `/las-api` 前缀后）

| 方法 | 路径 | 认证 | 说明 |
|---|---|---|---|
| GET | `/health` | 公开 | API 健康检查 |
| POST | `/auth/start` | 公开（限流 40/min/IP） | 创建 OAuth flow |
| GET | `/auth/callback` | 公开 | Discord 回调（HTML） |
| POST | `/auth/poll` | 公开 | 轮询 flow 状态/取 token |
| POST | `/auth/logout` | Bearer | 撤销当前会话 |
| GET | `/me` | Bearer | 当前用户 |
| GET | `/api/translation` | Bearer | 6 对开关 + 方案 + 服务健康 |
| PATCH | `/api/translation/pairs/{pair}` | Bearer | 独立开关 |
| PATCH | `/api/translation/provider` | Bearer | 切换方案 |
| GET | `/api/interop` | Bearer | NapCat/QQ/互通开关状态 |
| POST | `/api/interop/napcat/start` | Bearer | `docker start napcat`（已运行则不变） |
| POST | `/api/interop/qq/login` | Bearer | 已在线直接成功；离线调用 NapCat WebUI `QQLogin/SetQuickLogin {uin:1708718284}` 并轮询，不再重启容器；若 NapCat 处于“已登录但离线”卡死态会返回失败，需要维护性重启 |
| POST | `/api/interop/qq/qr` | **owner** | 生成 10 分钟一次性浏览器扫码链接（非 owner → 403 `OWNER_ONLY`）；扫码页状态接口会先 `CheckLoginStatus`，无二维码时调用 `RefreshQRcode` 并轮询约 4 秒，再用 `GetQQLoginQrcode` 兜底；`qrcodeurl` 是**待编码的登录链接**，由后端 QRCoder 渲染成 PNG data URL |
| PATCH | `/api/interop/qq-discord` | Bearer | 开关 |
| PATCH | `/api/interop/discord-interconnect` | Bearer | 开关 |
| GET | `/api/october` | Bearer | 应答服务、每日报告、城镇监视的状态与开关，以及两份名单 |
| POST | `/api/october/toggle` | **owner** | 总开关：同时 `enable --now` / `disable --now` 每日报告定时器与应答服务，并同步 `towns_watch.json.enabled` |
| POST | `/api/october/town-watch/toggle` | **owner** | 独立切换每日城镇监视（写 `towns_watch.json.enabled`，不抓取/不私聊；名单保留） |
| POST | `/api/october/report/toggle` | **owner** | 独立启用/停用每日报告（`ai-admin-daily.timer`） |
| POST | `/api/october/responder/toggle` | **owner** | 独立启用/停用应答服务（`ai-admin-citizen.service`） |
| PUT | `/api/october/town-watch/list` | **owner** | 编辑城镇监视名单；原子写回并保留 `dm`、`daily_threads`、`note` 等字段 |
| PUT | `/api/october/nations` | **owner** | 编辑每日报告国家名单（`nations.json`），保留其他字段 |
| GET | `/api/settings` | Bearer | 续费信息 + API 版本 |
| PUT | `/api/settings/renewal` | **owner** | 到期日 `yyyy-MM-dd`、金额（>=0）、paid |
| GET | `/api/update/check?currentVersion=&platform=` | Bearer | GitHub latest release 检查、资产选择与 `forceUpdate`（发布说明中的显式标记） |
| GET | `/qr/{ticket}`、`/qr/{ticket}/status` | 一次性 ticket **且票据创建者必须是 owner** | 浏览器扫码页 + 轮询 NapCat `CheckLoginStatus`（图片转为 data URL）；非 owner 票据：页面 403“很抱歉，您暂无权限”、状态接口 403，均不返回二维码 |
| GET | `/control/me` | Bearer | 控制器验证会话（API 关闭时可用） |
| GET | `/control/power/status` | Bearer | 服务器在线/服务状态/期望状态 |
| POST | `/control/power/start` | Bearer（任何管理员） | 启动 API |
| POST | `/control/power/stop` | **owner** | 关闭 API |

统一错误体：

```json
{ "error": { "code": "OWNER_ONLY", "message": "...", "details": null, "traceId": "..." } }
```

`ErrorHandlingMiddleware` 统一捕获业务异常与未知异常；`[ApiController]` 的模型校验错误也转换为同一结构（`VALIDATION_FAILED`）。

## 数据库（EF Core SQLite，迁移 `InitialCreate`）

- `users`：DiscordId（唯一）、用户名、全局名、服务器昵称、头像哈希、登录时间等。
- `sessions`：UserId、TokenHash（唯一）、过期、最近使用、最近角色复验、撤销时间、IP。
- `auth_flows`：Flow Id、state（唯一）、PKCE verifier、平台、状态、授权用户资料、错误码、过期/完成/消费时间。
- `settings`：Key/Value（翻译对、方案、互通开关、续费四项、`server.desiredOnline`）。
- `audit_logs`：操作审计。

## APP 服务器开关的语义

用户选择的是“管理后端服务”：常驻的控制器进程不受开关影响；关闭只停 `liao-admin-api.service`。因此：

- 关闭后，`/las-api/control/*` 仍然可用（App 可显示离线并启动）；
- 首页状态灯来自控制器对 API 的 `systemd` + `/health` 检查；
- 非 owner 的按钮始终是“尝试开启”，在线时返回 `already_online`；owner 在线时可看到“关闭服务器”并需确认。

## NapCat WebUI 适配要点（2026-12-29 晚间修复）

- `INapCatService` 必须是 **Singleton**。曾误注册为 Scoped，导致每个 HTTP 请求都重新 `POST /api/auth/login`；互通页 10 秒轮询 + 扫码页 2 秒轮询迅速触发 NapCat `loginRate=10`，表现为扫码页一直“正在获取二维码…”、状态灯抖动。现在凭据缓存 20 分钟跨请求复用，鉴权失败后有 20 秒退避。
- `CheckLoginStatus` 返回的 `qrcodeurl` 是腾讯登录链接（`https://txz.qq.com/p?k=...`），不是图片地址。后端用 QRCoder 把它渲染为 PNG，再以 `data:image/png;base64,...` 返回给扫码页。
- 正常冷启动且未登录时，NapCat 的 `qrcodeurl` 可能为空；需要调用 `QQLogin/RefreshQRcode`，腾讯侧异步生成约需 2–3 秒，因此后端会轮询 `CheckLoginStatus`（最多 10×500ms）。`qrcodeurl` 非空但不代表可用：NapCat 会保留已过期旧链接并返回 `loginError="二维码已过期，请刷新"`；后端只要检测到 `loginError` 含“过期/失效”就丢弃旧链接、强制 `RefreshQRcode` 并等待新的链接，若刷新接口返回 `QQ Is Logined` 则报 `NAPCAT_LOGIN_STATE_STUCK`，绝不继续展示旧二维码。
- NapCat 有一种**半登录卡死态**：`WebUiDataRuntime.getQQLoginStatus()==true`（所以 `RefreshQRcode`/`SetQuickLogin`/`GetQQLoginQrcode` 都报 `QQ Is Logined`），但 `core.selfInfo.online==false`，于是 `CheckLoginStatus` 报 `isLogin:false,isOffline:true`，二维码接口被拒绝。恢复方法：暂时把 compose 的 `ACCOUNT` 置空并 `docker compose up -d --force-recreate --no-deps napcat`，让它以不带 `-q` 的方式启动（日志显示“将使用二维码登录方式”），然后扫码；登录成功后再把 `ACCOUNT=1708718284` 写回 compose（不必再重建，下一次重启生效）。扫码页对这种状态返回 `NAPCAT_LOGIN_STATE_STUCK` 并显示中文提示。
- 手机 QQ 登录机器人账号后切回自己账号导致 Linux 掉线，是 QQ 手机端“退出手机QQ时同时退出其他设备”类设置造成的，不是服务端代码；用户已关闭该设置。若再次出现，优先检查手机 QQ 账号安全/登录设备设置。
- **扫码页权限（owner-only）**：`POST /api/interop/qq/qr` 使用 `RequireOwnerAsync`；`QrController` 在渲染页面和返回状态前都重新比对 `QrTicketEntry.CreatedByDiscordId` 与 `Discord:OwnerUserId`（纵深防御，旧的/被伪造的非 owner 票据也永远不会展示二维码）。非 owner 页面返回 HTTP 403 + “很抱歉，您暂无权限”，状态接口抛 403 `OWNER_ONLY`。App 端非 owner 点击扫码按钮会收到 403 并显示“只有特定用户可以执行此操作”。

## 十月（Shiyue）开关与名单（v1.0.1）

- 四个开关：总开关、每日城镇监视、每日报告、应答服务，全部由服务端强制 owner-only，写入审计日志。总开关启停 `ai-admin-daily.timer` 与 `ai-admin-citizen.service` 并同步城镇监视门；子开关可独立操作。
- `GET /api/october` 返回：`available`（总开关显示值，每日报告与应答均启用时 true）、`dailyTimerActive/Enabled`、`citizenActive/Enabled`、`townWatchEnabled/Active`、`reportEnabled/Active`、`responderEnabled/Active`、`townWatchList`、`nations`。
- 每日城镇监视是 `run_daily.py` 中的 `townwatch` 步骤。AI-admin 的 `bin/watch_towns.py` 增加门控：`towns_watch.json.enabled == false` 时在 API/Discord 调用前直接返回 `paused`，保留名单、`dm`、`daily_threads`、`note` 等字段。可重复执行的部署补丁：`deploy/patch_october_townwatch_gate.py`。
- 每日报告开关对应 `ai-admin-daily.timer`；应答服务开关对应 `ai-admin-citizen.service`。每日城镇监视开关仅写文件门控；若每日报告定时器关闭，城镇监视不会执行，所以 `townWatchActive = townWatchEnabled && reportEnabled`，界面显示“等待每日报告”。
- 名单编辑：`towns_watch.json` 的 `towns` 与 `nations.json` 的 `nations`。请求会 trim、忽略空行、按大小写不敏感去重，拒绝空名单、超过 200 项、单项超过 64 字符或含控制字符；返回 `OCTOBER_LIST_INVALID`。采用临时文件 + 原子替换写回，并保留原文件权限（`towns_watch.json` 为 600），同时更新 `updated_at` / `updated_by`（Asia/Shanghai +08:00）。
- 注意：`nations.json` 也由 Discord `/watchnation` 命令维护；两者都读取后再改，避免并发编辑时覆盖。

## 自动更新检查与强制更新（v1.0.1）

- 登录进入首页后，App 自动调用一次 `GET /api/update/check`（每个进程仅一次，失败静默）；发现新版本使用统一弹窗。
- 非强制：点“取消”/外部点击/返回只关闭弹窗；强制：弹窗不可点外部/返回关闭，`PopScope(canPop:false)`；点“取消”调用 `PlatformBridge.exitApp()`（Windows `exit(0)` / Android `SystemNavigator.pop()`）。
- 强制标记写在 GitHub Release body 中（由后端解析，并会从展示的更新说明中移除）：
  - `Force-Update: true`（可见行），或
  - `<!-- liao-admin: force-update=true -->`（GitHub 页面不可见的注释）。
  - 仅当确实有更高版本时 `forceUpdate` 才为 true；v1.0.1 发布为可选更新。
- 旧客户端（v1.0.0）不认识 `forceUpdate`，仍可正常检查；强制语义从 v1.0.1 客户端开始生效。

## 前端的特殊实现说明

- 为避免 Flutter Windows 原生插件需要“开发者模式”符号链接，客户端**不依赖任何原生插件**：HTTP 用 `http`，存储用 `dart:io` 的私有文件，打开浏览器/取存储目录通过 Android `MainActivity.kt` 的一小段 `MethodChannel`；Windows 用 `rundll32` 打开默认浏览器。
- 主题：深色石墨背景 + 动态渐变光斑、`BackdropFilter` 磨砂玻璃、全部 `BorderRadius.zero`、Inter 字体 + CJK 系统回退、瑞士网格排版、页面滑动/淡入转场、悬停缩放/边框高亮。
- 所有异步页面具备 Loading / Empty / Error(重试) 三态；操作反馈用方形 SnackBar。
- 本地化：`lib/l10n/app_*.arb` 六种语言，由 `flutter gen-l10n` 生成。
- 版本常量在 `lib/app_info.dart`（`kAppVersion`）；非管理员会话清理逻辑在 `AppState`：新 OAuth 开始前清旧 token，denied/非管理员 DTO 时清除本地 token 并持久化（只保留语言偏好），再由 `DeniedScreen` 3 秒后退出。
- 更新弹窗 `lib/widgets/update_dialog.dart` 被首页启动检查与设置页手动检查共用；启动检查只在 `AppState.checkUpdateOnLaunch` 中按进程去重，避免页面重建造成重复弹窗。
