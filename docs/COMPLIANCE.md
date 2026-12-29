# 合同逐条对照（《合同书.md》）

> 状态：截至 2026-12-29 22:14 CST。Discord Redirect URL 已添加，真实 Discord OAuth 登录已在 Windows EXE 上完成端到端验证（22:14 CST 收到 `/auth/callback` 与 `/auth/poll`，owner `181cm / Selfice` 通过群成员+身份组校验，用户/会话已落库，本机 token 文件已生成并进入首页）；GitHub 公开仓库与 v1.0.0 Release 已创建并实测更新检查。仅 Android 真机安装验收待做。

## 第一条 项目标的与核心业务流

| 要求 | 实现 | 验证 |
|---|---|---|
| 面向特定 Discord 群管理的单文件 EXE 和安卓软件 | `releases/LiaoAdmin-1.0.0-win-x64.exe`（自解压单文件启动器，内嵌 Flutter Release）；`releases/LiaoAdmin-1.0.0-android.apk`（52.6MB，release 证书 v2 签名） | Windows 构建成功；单文件 exe 首次运行解压并成功拉起 `liao_admin.exe`；APK `apksigner verify` 通过 |
| 核心角色：Discord 管理员 | 所有页面登录后才可访问；role 校验 | 后端单元测试 + 服务器集成探测 |
| 流程 A：Discord 登录 → 检查指定群/指定身份组 → 无权限拒绝 | OAuth2 + PKCE + state；bot token 查 `GET /guilds/1502703258089820340/members/{id}`；role `1549195678855725158`；denied 页面 3 秒关闭 | 后端 `AuthServiceTests` 覆盖 authorized / MISSING_ROLE / NOT_IN_GUILD / state 复用；Redirect URL 已添加并查询确认；**Windows EXE 真实 OAuth 登录已验证**（callback 200 → 用户/会话落库 → 进入首页）；PKCE 公共客户端 token 端点已探测接受；无权限 UI 3 秒关闭由实现与文案单测保证 |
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
2. **无身份组 →「很抱歉，您暂无权限」3 秒关闭**：中文 ARB 精确文案；`DeniedScreen` 3 秒 Timer 后 `PlatformBridge.exitApp()`（Windows exit / Android SystemNavigator.pop） — 已实现，单测断言文案。
3. **有身份组 → 首页**：authorized poll 签发 token 后进入 `HomeScreen` — 已实现。
4. **首页第一行大字「欢迎你<群昵称>！」**：OAuth 时保存 guild `nick`（为空回落 global_name/username），`homeWelcome` 本地化模板 — 已实现。
5. **第二行副标题「当前时间为<当前设备时间，精确到分>」**：`Timer` 每分钟刷新，`DateFormat.yMMMd + Hm` 按系统 locale/时区格式 — 已实现。
8（原文序号）. **APP 服务器在线状态指示灯 + 服务器开关；只有特定人物可关闭，其他人只能尝试开启**：常驻 controller + LED + owner 关闭（确认框）/ 非 owner 仅“尝试开启” — 已实现并实测启停、权限（API 关闭时 controller 仍可启动）。
7. **四个按钮：翻译功能、互通功能、十月（Shiyue）、设置**：首页 4 个玻璃导航方块 — 已实现。
8. **翻译功能：每对两个状态灯（服务可用/是否开启），6 对独立开关，与互通解耦，底部选择翻译方案**：6 pair × (serviceAvailable, enabled) LED + 方形开关；方案 auto / Google 词典 / Google gtx / MyMemory / LLM（DeepSeek）；插件侧按语言脚本检测门控并保持原文转发 — 已实现并测试。
9. **互通功能：NapCat 服务状态、Linux QQ 在线、QQ-Discord 互通状态、Discord 语言频道互通状态；NapCat 尝试开启（无关闭）、Linux QQ 登录尝试（无退出）、扫码页按钮、各互通开关**：全部实现；扫码登录路径已实机验证（2026-12-29 23:37 CST 用户成功扫码，`isLogin:true/online:true`）；双向转发已实测（23:38:49 Discord→QQ 群里出现 `[辽DC] NullSelfice | Urumqi: 咕咕嘎嘎！`；23:39 QQ 群「冰阅」消息转发到 4 个 Discord 频道）；NapCat WebUI 改为 Singleton + 退避，二维码由 QRCoder 渲染登录链接生成；**QQ 扫码页仅特定账户可用**：非 owner 创建扫码会话/打开页面/查询状态全部 403，服务端二次校验票据创建者，页面不输出二维码。
10. **十月页面：可用状态 + 开关（仅特定人物）**：GET 状态、POST owner-only、`systemctl enable --now` / `stop+disable`；当前十月处于用户要求的暂停状态，未擅自启用 — 已实现，非 owner 403 实测；owner 实际切换未做（避免启用用户明确暂停且资金不足的服务）。
11. **设置：本地化语言（默认系统，en/zh/ja/ko/de/ru）、关于、版本、检查更新/下载更新（GitHub）**：ARB 6 语言 + 跟随系统；关于卡片；`GET /api/update/check` 读取 GitHub latest release 并选择 `.exe/.apk` 资产，App 打开下载 — 已实现；GitHub 公开仓库与 v1.0.0 Release 已创建并实测检查更新。
12. **设置显示服务器到期日期（按系统时区/语言常见格式）+ 倒计时天数、续费金额（人民币/美元）、是否缴清；仅特定人物可改；存服务器**：`renewal.*` 设置，SQLite 持久化；`DateFormat.yMMMd(locale)` + 本地日历日数差；owner-only `PUT` 校验 — 已实现，初始为空并实测非 owner 403、非法日期 400。
13. **首页底部随机句子，JSON 列表**：`assets/data/quotes.json` 142 条；中文条目 5 语言译文；非中文所有语言保持原文；首页随机显示 + “换一句” — 已实现，测试校验 142 条与不变量。

## 第五条 常量

| 常量 | 值 | 使用位置 |
|---|---|---|
| 指定群组 | 1502703258089820340 | `Discord:GuildId`、前后端常量 |
| 指定身份组 | 1549195678855725158 | `Discord:RequiredRoleId` |
| 特定人物 | 924819012037263471 | `Discord:OwnerUserId`（API/controller/前端判断） |
| 随机句子 | `mimi.txt` | `tools/build_quotes.py` → `app/assets/data/quotes.json` |

## 第六条 交付产物

- EXE 单文件程序：`releases/LiaoAdmin-1.0.0-win-x64.exe`
- APK 安装包：`releases/LiaoAdmin-1.0.0-android.apk`
- 源代码、相关文件、经验：本目录（`E:\总文件\工程\liao-admin-system`），含 `README.md`、`docs/`、`deploy/`、`tools/`、`releases/`

## 最终验收

1. **Windows 真实 Discord 登录：已完成**（2026-12-29 22:14 CST）。服务器访问日志记录 `POST /auth/start → poll → GET /auth/callback → poll → /control/power/status`；`users` 表出现 `924819012037263471 / 181cm / Selfice / NullSelfice | Urumqi`，`sessions` 有 1 条 active；本机 `%APPDATA%\LiaoAdministrativeSystem\local.json` 已写入 token，用户确认进入首页。
2. **Android 真机安装**：APK 已 release 签名（v2 校验通过），但未在真机/模拟器安装运行；请安装后验证浏览器授权回跳、状态灯与开关。
3. GitHub Release 已包含 v1.0.0 的 Windows EXE 与 Android APK，检查更新已实测通过（Windows/Android 资产选择正确）。
