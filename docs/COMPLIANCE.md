# 合同逐条对照（《合同书.md》）

> 状态：截至 2026-12-31 23:35 CST。v1.0.1 已实现并部署：非管理员会话清理、启动自动检查更新与强制/可选弹窗、十月四个细分开关及两份名单编辑。v1.0.0 的真实 Windows OAuth 登录验收仍有效；v1.0.1 后端 30 项单测、Flutter 15 项测试、十月专项服务器探测与 44 项完整集成探测已通过。Android 真机安装验收仍未完成（本机无 Android 设备）。

## 第一条 项目标的与核心业务流

| 要求 | 实现 | 验证 |
|---|---|---|
| 面向特定 Discord 群管理的单文件 EXE 和安卓软件 | `releases/LiaoAdmin-1.0.1-win-x64.exe`（13,038,080 字节，自解压单文件启动器，内嵌 Flutter Release，文件版本 1.0.1.0）；`releases/LiaoAdmin-1.0.1-android.apk`（55,235,606 字节 / 52.7MB，versionCode 2 / versionName 1.0.1，release 证书 v2 签名） | Windows 构建成功；单文件 exe 解压并拉起 `liao_admin.exe`，进程 Responding；APK `apksigner verify` v2 通过、`aapt2 dump badging` 版本正确 |
| 核心角色：Discord 管理员 | 所有页面登录后才可访问；role 校验 | 后端单元测试 + 服务器集成探测 |
| 流程 A：Discord 登录 → 检查指定群/指定身份组 → 无权限拒绝 | OAuth2 + PKCE + state；bot token 查 `GET /guilds/1502703258089820340/members/{id}`；role `1549195678855725158`；denied 先清本地 token 再显示页面，3 秒后关闭，下次启动不自动登录；`UserDto.isAdmin` 显式返回 | 后端 `AuthServiceTests` 覆盖 authorized / MISSING_ROLE / NOT_IN_GUILD / state 复用并断言 `isAdmin`；**Windows EXE 真实 OAuth 登录已验证**（callback 200 → 用户/会话落库 → 进入首页）；Flutter `AppState` 测试覆盖非管理员已存会话被删除并进入 denied、管理员正常恢复、旧 OAuth 起始时清理旧 token |
| 流程 B：登录 → 开关功能 → 生效/显示失败 | 翻译 6 语言对、翻译方案、QQ-Discord、Discord 频道互通均由后端写 SQLite + runtime.json，Koishi 插件逐消息读取；操作有成功/失败 SnackBar | 服务器 `integration_probe.py` 实际 PATCH 并检查 runtime.json 值；插件 `admin-runtime.test.js` 验证门控与方案切换 |

## 第二条 技术栈强制规范

| 要求 | 实现 |
|---|---|
| 前端 Flutter、JSON-i18n | Flutter 3.50.4；`lib/l10n/app_{en,zh,ja,ko,de,ru}.arb`（JSON 格式），`flutter gen-l10n` 生成；`flutter analyze` 0 问题 |
| 后端 C# | ASP.NET Core 8（C#），API + 控制器双模式，`Microsoft.Data.Sqlite` / EF Core 8 |
| 数据库与 ORM 遵从现有服务器配置 | 服务器现有 Koishi 使用 SQLite；本后端同样使用 SQLite（`/opt/liao-admin/data/liao-admin.db`），EF Core 迁移 `InitialCreate`；MySQL 8 容器已停用未使用 |

## 第三条 交付标准与代码红线

| 要求 | 实现 | 验证 |
|---|---|---|
| 禁止 `// TODO`、省略等占位符 | 已清理交付源码中所有真实 TODO/占位；`grep` 扫描仅剩英文 “placeholder” 类 CSS/测试描述（非占位实现） | 全项目扫描 |
| 后端严格入参校验 + 统一错误码拦截器 | DataAnnotations（平台枚举、日期正则、金额范围等）+ 服务层二次校验（真实日历日期、非负金额、合法 pair/provider）；`ErrorHandlingMiddleware` 统一错误体；`InvalidModelStateResponseFactory` 统一 `VALIDATION_FAILED` | 单测 + `integration_probe` 的 400/403 用例 |
| 前端 Loading / Empty / Error / Toast | 各数据页 `_loading` → `LoadingView`，空态 `EmptyView`，`ErrorView` 带重试，操作结果 `AppSnack`/`SnackBar`；登录页 waiting/error/denied 状态 | Flutter 分析/测试；代码审查 |
| 无硬编码密钥/连接串；`.env.example` 规范 | 后端密钥全部来自环境变量或服务器既有 `.secrets` 文件；`deploy/.env.example` 完整声明；Android key.properties/keystore 不入库；koishi 使用 `translate_llm_key_file` 而非明文 key | 代码扫描；`.env.example` 存在 |

## 第四条 功能

1. **界面现代化、动效漂亮、磨砂玻璃方片无圆角、扁平、瑞士排版**：深色动态渐变背景、`BackdropFilter` 玻璃卡片、全部 0 圆角、Inter 字体、网格/编号排版、页面转场动画、卡片悬停缩放/描边、状态灯发光 — 已实现。
2. **无身份组 →「很抱歉，您暂无权限」3 秒关闭，且下次启动不自动登录**：中文 ARB 精确文案；`DeniedScreen` 3 秒 Timer 后 `PlatformBridge.exitApp()`（Windows exit / Android SystemNavigator.pop）；`AppState` 在 denied/非管理员时清除并持久化删除 token — 已实现，文案与 AppState 测试覆盖。
3. **有身份组 → 首页**：authorized poll 签发 token 后进入 `HomeScreen` — 已实现。
4. **首页第一行大字「欢迎你<群昵称>！」**：OAuth 时保存 guild `nick`（为空回落 global_name/username），`homeWelcome` 本地化模板 — 已实现。
5. **第二行副标题「当前时间为<当前设备时间，精确到分>」**：`Timer` 每分钟刷新，`DateFormat.yMMMd + Hm` 按系统 locale/时区格式 — 已实现。
8（原文序号）. **APP 服务器在线状态指示灯 + 服务器开关；只有特定人物可关闭，其他人只能尝试开启**：常驻 controller + LED + owner 关闭（确认框）/ 非 owner 仅“尝试开启” — 已实现并实测启停、权限（API 关闭时 controller 仍可启动）。
7. **四个按钮：翻译功能、互通功能、十月（Shiyue）、设置**：首页 4 个玻璃导航方块 — 已实现。
8. **翻译功能：每对两个状态灯（服务可用/是否开启），6 对独立开关，与互通解耦，底部选择翻译方案**：6 pair × (serviceAvailable, enabled) LED + 方形开关；方案 auto / Google 词典 / Google gtx / MyMemory / LLM（DeepSeek）；插件侧按语言脚本检测门控并保持原文转发 — 已实现并测试。
9. **互通功能：NapCat 服务状态、Linux QQ 在线、QQ-Discord 互通状态、Discord 语言频道互通状态；NapCat 尝试开启（无关闭）、Linux QQ 登录尝试（无退出）、扫码页按钮、各互通开关**：全部实现；扫码登录路径已实机验证（2026-12-29 23:37 CST 用户成功扫码，`isLogin:true/online:true`）；双向转发已实测（23:38:49 Discord→QQ 群里出现 `[辽DC] NullSelfice | Urumqi: 咕咕嘎嘎！`；23:39 QQ 群「冰阅」消息转发到 4 个 Discord 频道）；NapCat WebUI 改为 Singleton + 退避，二维码由 QRCoder 渲染登录链接生成；**QQ 扫码页仅特定账户可用**：非 owner 创建扫码会话/打开页面/查询状态全部 403，服务端二次校验票据创建者，页面不输出二维码。
10. **十月页面：可用状态 + 开关（仅特定人物）**：v1.0.1 细化总开关、每日城镇监视（可编辑名单）、每日报告（可编辑国家名单）、应答服务四个开关；全部写接口 owner-only；每日报告/应答分别控制 systemd timer/service，城镇监视由 `towns_watch.json.enabled` 门控，AI-admin `watch_towns.py` 关闭时在 API/Discord 调用前返回 paused — 已实现，非 owner 403、名单增删恢复、门控暂停执行均已服务器实测；当前线上四项状态均为启用，升级与测试没有为验证而停掉线上应答服务。
11. **设置：本地化语言（默认系统，en/zh/ja/ko/de/ru）、关于、版本、检查更新/下载更新（GitHub）**：ARB 6 语言 + 跟随系统；关于卡片；`GET /api/update/check` 读取 GitHub latest release 并选择 `.exe/.apk` 资产，App 打开下载；v1.0.1 登录进入首页后每个进程自动检查一次并弹窗，支持强制/可选两类 — 已实现；GitHub 公开仓库与 v1.0.1 Release 已创建并实测检查更新。
12. **设置显示服务器到期日期（按系统时区/语言常见格式）+ 倒计时天数、续费金额（人民币/美元）、是否缴清；仅特定人物可改；存服务器**：`renewal.*` 设置，SQLite 持久化；`DateFormat.yMMMd(locale)` + 本地日历日数差；owner-only `PUT` 校验 — 已实现，初始为空并实测非 owner 403、非法日期 400。
13. **首页底部随机句子，JSON 列表**：`assets/data/quotes.json` 142 条；中文条目 5 语言译文；非中文所有语言保持原文；首页随机显示 + “换一句” — 已实现，测试校验 142 条与不变量。

### v1.0.1 追加需求（2026-12-31）

14. **登录后的账号不是管理员：自动关闭，且下次启动不自动登录**：服务端只在群成员+身份组通过后签发会话并返回 `isAdmin=true`；OAuth denied 或 `isAdmin=false` 时客户端删除本地 token（保留语言设置），无权限页 3 秒后退出。`startLogin` 开始新 OAuth 前也清旧会话，杜绝旧 token 让下一次启动再次自动进入退出循环 — 已实现；Flutter `AppState` 4 项测试覆盖非管理员已存 token 清理、管理员恢复、启动更新去重/失败静默。
15. **打开软件自动检查一次更新；非必要更新取消只关弹窗；强制更新取消关闭软件**：首页进入后调用一次 `/api/update/check`，每进程一次、失败静默；统一弹窗按 `forceUpdate` 分支。强制弹窗 `barrierDismissible:false` + `PopScope(canPop:false)`，取消调用 `PlatformBridge.exitApp()`；可选取消仅 `Navigator.pop`。后端从 Release body 的 `Force-Update: true` 或 HTML 注释解析并移除标记 — 已实现；后端 `UpdateReleaseNotesTests`/`UpdateServiceTests` 与 Flutter 弹窗/模型/本地化测试覆盖；v1.0.1 发布为可选更新，后续 Release 加标记即强制。
16. **十月细化开关与名单编辑**：见第 10 条实现说明与本文件末尾专项验证；后端 `OctoberServiceTests` 覆盖四个开关、每日/应答 systemctl 参数、空/过长名单拒绝、原子写回保留 `dm`/`daily_threads`/`note`；服务器专项探测覆盖真实 API 与门控脚本。

## 第五条 常量

| 常量 | 值 | 使用位置 |
|---|---|---|
| 指定群组 | 1502703258089820340 | `Discord:GuildId`、前后端常量 |
| 指定身份组 | 1549195678855725158 | `Discord:RequiredRoleId` |
| 特定人物 | 924819012037263471 | `Discord:OwnerUserId`（API/controller/前端判断） |
| 随机句子 | `mimi.txt` | `tools/build_quotes.py` → `app/assets/data/quotes.json` |

## 第六条 交付产物

- EXE 单文件程序：`releases/LiaoAdmin-1.0.1-win-x64.exe`
- APK 安装包：`releases/LiaoAdmin-1.0.1-android.apk`
- 源代码、相关文件、经验：本目录（`E:\总文件\工程\liao-admin-system`），含 `README.md`、`docs/`、`deploy/`、`tools/`、`releases/`

## 最终验收

1. **Windows 真实 Discord 登录：已完成**（2026-12-29 22:14 CST）。服务器访问日志记录 `POST /auth/start → poll → GET /auth/callback → poll → /control/power/status`；`users` 表出现 `924819012037263471 / 181cm / Selfice / NullSelfice | Urumqi`，`sessions` 有 1 条 active；本机 `%APPDATA%\LiaoAdministrativeSystem\local.json` 已写入 token，用户确认进入首页。
2. **Android 真机安装**：APK 已 release 签名（v2 校验通过），但未在真机/模拟器安装运行；请安装后验证浏览器授权回跳、状态灯与开关。
3. GitHub Release 已包含 v1.0.1 的 Windows EXE 与 Android APK，检查更新已实测通过（Windows/Android 资产选择正确，v1.0.0 能看到 v1.0.1 可选更新，v1.0.1 为最新版）。
4. **v1.0.1 十月专项探测**：真实 owner 临时会话读到四个开关与两份名单；非 owner 对 6 个写接口全部 403 `OWNER_ONLY`；空名单 400 `OCTOBER_LIST_INVALID` 且文件不变；通过 API 临时增删城镇/国家后恢复，检查 `dm`、`daily_threads`、`note` 保留；关闭城镇监视后 `watch_towns.py` 返回 `paused`/`dm:false` 且不触发抓取，再恢复开启；探测结束还原两份 JSON 原始字节并清理临时会话/用户/审计。未停掉线上 `ai-admin-citizen.service` 做应答服务开关实测；该路径由单测 + 现有 active/enabled 状态探测覆盖。
5. **完整集成探测 `tools/integration_probe.py`：44 项全通过**（2026-12-31 CST）。其中 v1.0.1 相关覆盖：`/me` 的 `isAdmin`、`/api/october` 细分字段与名单、非 owner 对总开关及 5 个十月写接口全部 403、GitHub 最新版 v1.0.1 且 `forceUpdate=false`、旧版 v1.0.0 能看到 v1.0.1 可选更新并选中 Windows EXE、Android APK 资产选择，以及服务器停启/权限/运行时恢复。
