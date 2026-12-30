# Liao Administrative System（管理员端）

面向 Liao Discord 社区管理员的跨平台管理端：**Flutter（Windows / Android）+ C# 后端 + 现有 QQ-Discord 桥接/翻译/十月服务的真实控制**。

- 生产后端：<https://www.selfice.pw/las-api>（Windows 服务 `liao-admin-api.service` + 常驻电源控制器 `liao-admin-controller.service`）
- 服务器：`149.104.21.184`（`/opt/liao-admin/`）
- 交付物：`releases/LiaoAdmin-1.0.0-win-x64.exe`、`releases/LiaoAdmin-1.0.0-android.apk`

## 目录

| 路径 | 内容 |
|---|---|
| `app/` | Flutter 前端（Windows + Android），JSON/ARB-i18n（6 语言） |
| `backend/` | C# ASP.NET Core 8 后端（API + 控制器双模式）、EF Core SQLite、20 个单元测试 |
| `koishi-plugin/bridge-qq-discord/` | 改造后的 Koishi 桥接插件源码（运行时开关、语言对、翻译方案） |
| `deploy/` | systemd 单元、nginx 反向代理 drop-in、`.env.example`、服务器安装/环境生成脚本 |
| `windows-launcher/` | 单文件 EXE 启动器（内嵌 Flutter 构建产物，首次运行解压到 `%LOCALAPPDATA%`） |
| `tools/` | `build_quotes.py`（mimi.txt → quotes.json）、`integration_probe.py`（服务器侧 39 项集成探测） |
| `scripts/build_all.ps1` | 一键构建 Windows + Android + 单文件 EXE（自动用 ASCII 暂存路径规避 MSBuild 中文路径问题） |
| `releases/` | 最终产物（Windows EXE、Android APK、Linux 后端压缩包） |
| `docs/` | 架构、部署、合同逐条合规、踩坑经验 |

## 已实现的核心业务闭环

1. **Discord 登录**：App 打开浏览器 → 后端发起 OAuth2（PKCE + state）→ Discord 回调 → 后端用 **LAS bot token** 查指定服务器成员并校验身份组 `1549195678855725158`。
   - 无权限：App 显示「**很抱歉，您暂无权限**」，3 秒后自动关闭（Windows `exit(0)` / Android `SystemNavigator.pop()`）。
   - 有权限：签发 30 天不透明会话 token（数据库只存 SHA-256），进入首页；会话每 5 分钟复验身份组，角色被移除会自动失效。
2. **功能开关**：所有开关由后端写入 SQLite 并原子生成 `/opt/qqdiscord/koishi/data/liao-admin/runtime.json`，Koishi 插件**逐条消息读取**（按 mtime 缓存），**无需重启 Koishi**：
   - 翻译：6 个语言对独立开关（英中/英日/英韩/中日/中韩/日韩），翻译方案可选 自动 / Google 词典 / Google gtx / MyMemory / LLM（DeepSeek）。
   - 互通：QQ-Discord 转发、Discord 语言频道互转两个总开关；编辑、删除、QQ 撤回同步也遵守开关。Discord 语言频道互转会保留 @ 提及对象（显示为 `@服务器昵称` 行内代码，不触发真实 @），图片/附件会重新上传为 Discord 附件，不再把 CDN 链接贴进正文。
   - 翻译与互通解耦：关闭翻译只去掉译文，原消息照常转发；关闭互通不影响翻译服务本身的状态探测。
3. **服务管理**：
   - NapCat：状态灯、尝试开启按钮（不提供关闭）；Linux QQ：在线灯、尝试登录按钮（已在线时不重启）、浏览器扫码登录页。
   - 十月：应答服务/每日流水线状态；仅特定用户可开关（服务端 403 + 审计日志）。
   - 首页 APP 服务器开关：仅特定用户可关闭；任何已登录管理员都可尝试开启；关闭后控制器仍在线，App 还能重新启动 API。
4. **设置**：6 语言 + 跟随系统；续费日期/人民币/美元/是否缴清（初始未设置，仅特定用户可改）；关于、版本、GitHub 检查更新/下载更新。
5. **随机句子**：`app/assets/data/quotes.json`，来自 `mimi.txt` 的 142 条；95 条中文已翻译成 en/ja/ko/de/ru，47 条非中文在所有语言中保持原文。

## 本地构建

需要 Flutter 3.50.4（Dart 3.14.4）、.NET SDK 8、Android SDK（platform 36 / build-tools 36 / NDK 28.2）、JDK 21、VS Build Tools 2022 C++。

```powershell
# 一键构建（使用 ASCII 暂存路径，产物写到 releases/）
powershell -ExecutionPolicy Bypass -File scripts\build_all.ps1

# 后端测试 + 发布
cd backend
dotnet test LiaoAdmin.sln
dotnet publish src/LiaoAdmin.Api/LiaoAdmin.Api.csproj -c Release -r linux-x64 --self-contained true `
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true
```

## 测试与验证

- 后端单元测试：**20/20 通过**（版本比较、设置持久化与运行时文件、OAuth 授权/拒绝/复用、更新源解析、JSON 别名回归、QR 票据归属/过期）。
- Flutter：`flutter analyze` 0 问题；`flutter test` 7/7 通过。
- Koishi：`node tests/admin-runtime.test.js` 全通过（默认值、语言对门控、互通门控、翻译方案独占与缓存隔离、配置损坏回退）；`node tests/discord-interconnect.test.js` 全通过（@ 显示名、角色/全体提及、图片附件上传、失败回退到原消息链接）。
- **2026-12-29 修复 Discord 语言频道互转丢失 @ 信息、图片变成 CDN 链接**：用真实历史消息（日语频道，@227__ | Gobi + image.png 150,535 字节）做只读回放，输出正文为 `` `@227__ | Gobi` ``、`allowed_mentions.parse=[]`，图片作为 `image.png` 附件进入待发送表单；正文不再出现 CDN 链接。真实发送待用户在频道内再发一条消息确认。
- 服务器端集成探测 `tools/integration_probe.py`：**39 项全通过**（真实 API/控制器/systemd/Docker/NapCat/运行时文件/权限/停启切换/续费校验/GitHub 更新检查）。
- Windows 单文件 EXE：首次运行解压成功并拉起 `liao_admin.exe`。

## 已接入的外部服务

- **Discord OAuth**：应用的 Redirects 已添加 `https://www.selfice.pw/las-api/auth/callback`；owner 账号已确认在指定服务器并持有指定身份组。真实 Discord 登录验收方法见 `docs/COMPLIANCE.md`。
- **GitHub 仓库**：<https://github.com/NullSelfice/liao-administrative-system>（public）。Release `v1.0.0` 已上传 Windows EXE 与 Android APK；服务器 `.env` 的 `LIAO_ADMIN_Update__GitHubRepo=NullSelfice/liao-administrative-system` 已配置，检查更新已实测返回正确的平台资产。

## 2026-12-29 晚间互通修复

- NapCat WebUI 鉴权 `INapCatService` 改 Singleton + 20 秒失败退避，解决轮询触发 `loginRate=10` 导致扫码页卡在“正在获取二维码…”。
- `qrcodeurl` 按**登录链接内容**用 QRCoder 渲染成二维码 PNG（原先误当图片 URL 下载）。
- “尝试登录 Linux QQ”改用 NapCat `QQLogin/SetQuickLogin`，不再每次 `docker restart napcat`。
- 已实测扫码恢复 `isLogin:true/online:true`，并验证双向转发恢复（23:38:49 Discord→QQ；23:39 QQ→Discord 四个频道）。
- 手机 QQ 切回自己账号导致 Linux 掉线是手机 QQ 的“退出手机QQ时同时退出其他设备”类设置，用户已关闭；详见 `docs/EXPERIENCE.md` §11.1。
- **QQ 扫码页仅特定账户可用（服务端强制）**：`POST /api/interop/qq/qr` 需要 owner 会话（非 owner 返回 403 `OWNER_ONLY`）；`GET /qr/{ticket}` 对非 owner 票据返回 403 权限页且不输出二维码，`GET /qr/{ticket}/status` 也返回 403。已用 20 条后端单测（含 QR 票据/页面权限）和服务器端非 owner 403、owner 200 探测验证。
- **过期二维码强制刷新**：NapCat 会缓存旧 `qrcodeurl` 并附 `loginError="二维码已过期，请刷新"`。后端现在只要 `loginError` 含“过期/失效”就丢弃旧链接并调用 `RefreshQRcode` 轮询新码（最多 10×500ms）；若 NapCat 处于半登录卡死态返回 `NAPCAT_LOGIN_STATE_STUCK`，不再展示旧二维码。2026-12-30 经一夜运行 QQ 保持在线，互通记录持续。

## 最终验收

1. **Windows EXE 真实登录已验证**（2026-12-29 22:14 CST）：`/auth/callback` 与 `/auth/poll` 均 200，用户/会话落库，本机 token 文件生成，用户确认进入首页。
2. 可在首页进一步验证四个入口、服务器开关（owner 可关闭，其他管理员只能尝试开启）、翻译开关与方案、互通开关与 NapCat/QQ 状态、设置中的语言/续费/更新；服务端这些路径已由 39 项集成探测覆盖。
3. 在 Android 真机/模拟器安装 `LiaoAdmin-1.0.0-android.apk` 做同样验证（APK 已 release 签名并校验，本机仅完成构建与签名校验，未在设备上安装）。

## 安全

- 源码不包含密钥：Discord bot token、DeepSeek key 路径、LLM key 等全部从服务器 `/opt/liao-admin/.env`（600）或现有 `.secrets` 文件读取。
- Android release keystore 与 `key.properties` 在本地生成、已加入 `.gitignore`，不要提交到公开仓库。
- 详细安全与权限模型见 `docs/ARCHITECTURE.md`。
