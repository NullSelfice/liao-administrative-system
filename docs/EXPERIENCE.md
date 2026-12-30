# 经验与踩坑记录

## 1. Windows 下 Flutter 工程路径不能含中文（MSBuild）

现象：`flutter build windows --release` 在 `E:\总文件\工程\...` 下失败：

```
CUSTOMBUILD : error : Unable to read file: E:\锟斤拷锟侥硷拷\...\app.dill
MSB8066 ... flutter_assemble.vcxproj
```

原因：CMake/MSBuild 的自定义规则在中文路径处发生编码错乱，找不到 Flutter 中间产物。

解决：把 `app/` 复制到纯 ASCII 路径（如 `%TEMP%\liao-admin-build\app` 或 `C:\tools\liao-build\app`）后构建，再把产物拷回 `releases/`。`scripts/build_all.ps1` 已固化此流程。Flutter 自己的 Dart 编译/`flutter test` 在中文路径下正常，问题只在 Windows 原生构建的 MSBuild 环节。

## 2. Flutter Windows 插件依赖“开发者模式”符号链接

现象：`flutter pub add url_launcher flutter_secure_storage` 后报：

```
Building with plugins requires symlink support.
Please enable Developer Mode...
```

本机 `IsAdmin=False`、开发者模式未开启，无法创建符号链接。两种方案：让用户在设置里开启开发者模式，或**不使用任何原生插件**。

选择：去掉 `url_launcher` / `flutter_secure_storage` 等全部原生插件依赖：
- 网络：`http`（纯 Dart）
- 本地存储：`dart:io` 写 App 私有目录（Windows `%APPDATA%\LiaoAdministrativeSystem`，Android `filesDir`）
- 打开浏览器/获取存储目录/退出：Android 用 `MainActivity.kt` 里的 `MethodChannel`（`pw.selfice.liao_admin/platform`）；Windows 用 `Process.start('rundll32.exe', 'url.dll,FileProtocolHandler', url)`；关闭用 `exit(0)`。

结果：`flutter build windows` 不再需要开发者模式或管理员权限，两个平台共用一个无插件工程。

## 3. 覆盖运行中的 .NET 单文件可执行文件 → SIGBUS

现象：更新后端时直接 `tar xzf` 覆盖 `/opt/liao-admin/bin/LiaoAdmin.Api`，systemd 日志出现：

```
Main process exited, code=killed, status=7/BUS
```

原因：自包含单文件 .NET 程序运行时会把可执行文件映射进内存；覆盖磁盘上的文件导致映射页失效，内核发 SIGBUS。不是程序崩溃。

解决：`deploy/install_server.sh` 现在在解压前先 `systemctl stop liao-admin-controller liao-admin-api`，替换完再启动；并保留 `bin.bak-<ts>` 备份。任何更新二进制脚本都必须遵守“先停、再换、再起”；不要 `cp` 覆盖正在运行的 ELF/PE 单文件。

## 4. DeepSeek `deepseek-flash` 返回空 content

用默认参数请求 `deepseek-flash`，响应 `choices[0].message.content` 可能为空（思考预算吃掉 token）。dc-modtools 既有经验：请求体加 `"thinking": {"type": "disabled"}`。已同时加到：
- `tools/build_quotes.py`（批量翻译 95 条中文）
- Koishi `translate.ts` 的 `providerLlm`
- 后端 `TranslationHealthService` 的 LLM 健康探测

注意：`max_tokens` 太小而思考未关时，表现为“API 成功但内容空”，不要误判为 key 无效。

## 5. ASP.NET Core 驼峰序列化把 `NapCat` 变成 `napCat`

`JsonSerializerDefaults.Web` 的 camelCase 会把属性 `NapCat` 序列化为 `napCat`，而 Dart 模型按 `napcat` 解析 → 互通页加载失败。修复：DTO 参数加 `[property: JsonPropertyName("napcat")]`，并加单测 `InteropStateUsesExpectedJsonNames` 回归。以后新增首字母缩写属性（QQ/NapCat/URL）都要显式指定 JSON 名称或在测试里断言。

## 6. OAuth 状态机：浏览器取消必须关闭 flow

Discord 回调可能带 `?error=access_denied`（用户取消），不带 `code`。如果后端直接渲染错误页返回，`auth_flows` 仍是 pending，App 会白等 5 分钟。修复：`AuthController.Callback` 在 error 分支也调用 `AuthService.HandleCallbackAsync(null, state)` 把 flow 标记 error，App 下一次 poll 立即显示失败。OAuth state 必须一次性：复用返回 `OAUTH_STATE_USED`，单测覆盖。

## 7. 翻译方案与缓存隔离

- `translate.ts` 原来的缓存键只有 `target + text`。管理员切换方案后若沿用旧缓存会“看起来没生效”。已把当前 provider 纳入缓存键：`provider\0target\0plain`。
- `auto` 只走免费链（Google 词典 → gtx → MyMemory），LLM 只在显式选择 `llm` 时启用，避免管理员切换方案时意外产生 API 费用。
- `TranslationHealthService` 的 `auto` 探测也必须只探测免费链，否则会出现“灯亮但 auto 实际翻不出来”的不一致。
- 语言对门控在 `appendTranslation` 里做，关闭后直接返回原文，不贴“翻译暂不可用”；桥接（转发）逻辑完全不经过翻译开关。

## 8. 互通开关必须覆盖编辑/删除/撤回

主路径 `main()` 加了 `isInteropAllowed(from,to)` 门控后，补查发现 `discord/message-update.ts`、`delete.ts`、`recall.ts` 也会向 QQ/Discord 发送/删除消息，同样需要门控：D→QQ 的编辑/删除检查 `discord→onebot`，QQ 撤回删除 Discord 副本检查 `onebot→discord`。否则“关闭互通”后编辑仍会发到 QQ，违背开关语义。

## 9. 运行时文件 vs 重启 Koishi

Koishi 与 NapCat 走反向 WebSocket，重启 Koishi 会造成约 30 秒断连（NapCat 每 30 秒重连一次）。因此管理端开关不能用“改 yaml + 重启 Koishi”实现。改为 C# 写原子 JSON 文件，插件按 mtime 缓存逐消息读取；只有发布新插件代码/改 yaml 才需要重启一次。

## 10. 服务器开关必须与 API 进程分离

首页“APP 服务器”若指 API 服务，关闭 API 后同一个进程无法再处理“启动”请求。因此拆成两个 systemd 单元：常驻 `liao-admin-controller`（只提供会话校验与启停）和 `liao-admin-api`（业务）。控制器直接读共享 SQLite 会话表；非 owner 只能 start，owner 才可 stop。实测停止 API 后 controller `/health` 与 `/power/status` 仍返回正常，非 owner 可启动、但不能停止。

## 11. 服务器工具链/环境

- OpenResty 容器 `1Panel-openresty-Y4jR` 使用 host 网络，所以 nginx 的 `127.0.0.1:5180/5181` 直接到达宿主机服务；若换桥接网络需改网关地址。
- nginx 站点配置在 `/opt/1panel/www/conf.d/*.conf`；`www.selfice.pw` 伺服块内有 `include /www/sites/www.selfice.pw/redirect/*.conf;`，新的 `las-api.conf` 放在该目录即自动 include，无需改主配置。
- 服务器没有 `dotnet` 运行时，后端需 `--self-contained` 发布单文件；使用 `Microsoft.Data.Sqlite` 时需 `IncludeNativeLibrariesForSelfExtract=true`，首次运行会在 `/tmp` 解压 `e_sqlite3` 等原生库。
- 本机 `flutter doctor` 起初 Android 缺 cmdline-tools/licenses；安装 `commandlinetools-win-13114758_latest.zip` 到 `%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest`，接受 licenses，再装 platform 36 / build-tools 36 / NDK 28.2。
- 本机最初无 GitHub CLI/凭据；下载官方 portable gh 2.108.0 到 `C:\tools\gh\bin\gh.exe`，通过设备登录由用户授权后创建了公开仓库 `NullSelfice/liao-administrative-system` 并发布 v1.0.0。注意设备代码约 15 分钟过期，过期后重新执行 `gh auth login --web` 可获取新代码；`gh auth status` 可确认登录与 scope（需 `repo`）。

## 11.1 2026-12-29 晚间：QQ 状态/二维码事故与修复

- **扫码页卡在“正在获取二维码…”**：两个叠加 bug。
  1. `INapCatService` 注册成 Scoped，每个请求都新建实例重新 `/api/auth/login`；互通页 10s 轮询 + 扫码页 2s 轮询把 `loginRate=10` 打满 → `auth 200 -1 login rate limit`。改为 Singleton，并在鉴权失败时退避 20 秒。
  2. `qrcodeurl` 是**登录链接内容**（`https://txz.qq.com/p?k=...`），不是图片 URL；之前用 HttpClient 下载它并塞进 `<img>`，自然失败。改为 QRCoder 生成 PNG data URL。另：NapCat 生成二维码是异步的（实测约 3 秒），`RefreshQRcode` 后要轮询 `CheckLoginStatus` 数秒，否则每次页面轮询都会重置二维码。
- **“尝试登录”导致半登录卡死**：旧实现每次 `docker restart napcat`；某次重启后 NapCat 进入 `getQQLoginStatus()==true` 但 `core.selfInfo.online==false` 的状态，于是 `CheckLoginStatus` 报离线，而 `RefreshQRcode`/`SetQuickLogin`/`GetQQLoginQrcode` 全回 `QQ Is Logined`——无法扫码、也无法快速登录。改为调用 WebUI `QQLogin/SetQuickLogin {uin}`；卡死态只能维护性处理：compose 临时 `ACCOUNT=` → `docker compose up -d --force-recreate --no-deps napcat`（不带 `-q`，二维码登录模式）→ 用户扫码 → 恢复 compose `ACCOUNT=1708718284`（下次重启生效）。
- **手机切号 Linux 掉线**：用户手机 QQ 登录机器人号时 Linux 在线，切回自己号就离线——根因是手机 QQ 账号的“退出手机QQ时同时退出其他设备”类设置；用户在手机 QQ 里关闭后解决。服务端 23:37 扫码成功后 `isLogin:true/online:true`；23:38:49 Discord→QQ、23:39 QQ→Discord 四条路由均实测恢复。
- **排查入口**：`WebUiDataRuntime` 的 `CheckLoginStatus` 两字段 `isLogin`（需要在线）与“内部是否有登录态”并不一致；WebUI 的 `QQ Is Logined` 来自 `getQQLoginStatus()`，不等同于在线。看到“二维码被拒但状态离线”时，优先考虑这个半登录态。
- **注意**：当前运行中的 napcat 容器是临时以 `ACCOUNT=`（无 `-q`）方式启动的；compose 文件已恢复 `ACCOUNT=1708718284`，下次重建/重启才会走自动快速登录。不要为了“让 compose 生效”立刻重建，否则会重新触发登录流程。
- **二维码“无论刷新多少次都显示已过期”**（23:58 反馈）：QQ 夜间又掉线进入半登录卡死态，NapCat 的 `CheckLoginStatus` 返回 `isLogin:false,isOffline:true`、`qrcodeurl` 仍是旧链接（非空）、`loginError="二维码已过期，请刷新"`；`RefreshQRcode` 报 `QQ Is Logined`。旧后端只在 `qrcodeurl` 为空时才刷新，于是把旧链接渲染成二维码，页面/手机都显示过期。修复：以 `loginError` 为准，含“过期/失效”时丢弃旧 `qrcodeurl` 并调用 `RefreshQRcode` 轮询最多 5 秒；刷新接口返回 `QQ Is Logined` 则显示 `NAPCAT_LOGIN_STATE_STUCK`，不返回任何旧二维码；刷新后仍无新码则显示 `NAPCAT_QR_REFRESH_FAILED`。23:59 再次用 `ACCOUNT=` 无快速登录方式重建 NapCat，用户扫码成功；**2026-12-30 16:56 CST 复查仍在线，QQ→Discord 持续有记录（bridge_message 99660-99671）**，compose 已恢复 `ACCOUNT=1708718284`。
- **扫码页进一步限制为 owner-only**：需求是“登录软件的账号不是特定账户时，QQ 扫码页面拒绝展示二维码”。服务端三层校验：① `POST /api/interop/qq/qr` 用 `RequireOwnerAsync`（其他管理员 403 `OWNER_ONLY`）；② `GET /qr/{ticket}` 校验 `QrTicketEntry.CreatedByDiscordId == Discord:OwnerUserId`，非 owner 返回 403 权限页，不含二维码 JS/占位；③ `GET /qr/{ticket}/status` 同样校验，非 owner 直接 403，不返回 imageDataUrl。票据只存在内存 10 分钟，不落盘。App 端无需改动：非 owner 点按钮收到 403 后按既有 errorText 映射显示“只有特定用户可以执行此操作”。

## 12. 随机句子构建

`mimi.txt` 每行 `- “……”`；先剥离外层连接符/引号，再按脚本特征分类：含假名→日文（非中文、保持原文）；含谚文→韩文；含汉字→中文；其余→其他。特例 `最上川` 仅汉字但是日语俳句，人工归为 `ja`。中文 95 条用 DeepSeek 批量译 5 语言（批大小 6，JSON 解析失败自动折半重试），非中文 47 条所有语言字段写原文。校验：142 条、每语言非空、非中文各语言全等。输出 `app/assets/data/quotes.json`。

## 13. Flutter 3.50 的 `material_ui` 迁移

Flutter 3.50 起 `package:flutter/material.dart` 标记 deprecated，`flutter analyze` 会报 `deprecated_member_use` info。把 App 源码的 import 换成 `package:material_ui/material_ui.dart`（pubspec 已含 `material_ui`）即可 0 issue；`flutter_test`、`flutter/services.dart` 保持原样。

## 14. Discord → Discord 语言频道互转：@ 与图片

现象（2026-12-29）：在日语频道发一条 @ 某人 + 图片的消息，其他语言频道看到的副本是一段 `![](https://cdn.discordapp.com/attachments/...)`，@ 对象消失，只剩一个难看的 CDN 链接。

根因：`handleDiscordToDiscord` 只处理 `text` / `img` 两种元素，`at` 元素直接走 `default` 被丢弃；图片被拼成 `![](url)` 塞进正文。Discord 不在消息正文里渲染这种行内 markdown 图片，于是链接原样显示。

修复（新增 `src/discord/relay-format.ts`）：
- `at` 解析成行内代码 `` `@名字` ``，与 QQ→Discord 的样式一致；用户优先服务器昵称，其次全局显示名/用户名；角色提及解析身份组名，`@everyone` / `@here` 同理；`allowed_mentions.parse=[]` + 行内代码双重保证不触发真实 ping。
- `img` 用 `getBinary` 下载后作为 webhook 附件重新上传（multipart `files[n]` + `payload_json`，保留原文件名），不再是 CDN 链接；最多 10 个、受 `discord_file_limit` 限制；下载/上传失败时贴原消息跳转链接，仍不贴 CDN URL。
- 成员昵称/身份组列表做 5 分钟内存缓存；翻译仍走 `stripMarkup`，行内代码里的 @ 名字不会被机器翻译。

验证：`tests/discord-interconnect.test.js` 覆盖提及显示名解析、角色/全体/here、昵称回退、图片上传为 FormData、失败回退到原消息链接；用真实历史消息（JP 频道 `1587476217437757682`，@227__ | Gobi + image.png 150,535 字节）做只读回放，得到正文 `` `@227__ | Gobi` ``、作者 `[DC] NullSelfice | Urumqi`、`allowed_mentions.parse=[]`、一个 `image.png` 附件。不要再退回到 `![](url)`。

## 15. 测试入口与清理

- 后端测试：`cd backend && dotnet test LiaoAdmin.sln`（20 条）。
- Flutter：`cd app && flutter analyze && flutter test`（7 条，其中 quotes.json 断言 142 条）。
- 插件运行时测试：容器内 `node /koishi/local-plugins/bridge-qq-discord/tests/admin-runtime.test.js`。
- Discord 语言频道互转测试：容器内 `node /koishi/local-plugins/bridge-qq-discord/tests/discord-interconnect.test.js`。
- 服务器集成探测 `tools/integration_probe.py` 会暂时插入本地会话（owner + 非 owner）并切换运行时开关；结束 `finally` **只删除本次插入的会话哈希与本次新建的用户**（已有 owner 账号、其其他会话与历史审计绝不会被删），审计仅清理 `Id > 开始时最大 Id` 的本次记录，并恢复默认开关。曾经写成按 DiscordId 删除 owner 用户/全部会话，会误伤真实登录——已修正。若中途异常退出，请检查 DiscordId `999999999999999901` 的探测用户和 runtime.json。
