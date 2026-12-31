# 部署与运维

服务器：`149.104.21.184`（Debian 11，香港 KVM，2 vCPU / 1985MB 无 swap）。
所有命令默认以 root 通过 SSH 执行。本机私钥：`%USERPROFILE%\.ssh\dsh_server`。

## 1. 文件布局

| 路径 | 说明 |
|---|---|
| `/opt/liao-admin/bin/LiaoAdmin.Api` | 自包含单文件 Linux x64 后端（API + controller 复用同一可执行文件） |
| `/opt/liao-admin/bin/appsettings.json` | 非敏感默认配置 |
| `/opt/liao-admin/.env` | 服务器真实环境变量（600），由 `deploy/generate_env.sh` 生成 |
| `/opt/liao-admin/data/liao-admin.db` | SQLite（EF Core 迁移自动创建/升级） |
| `/opt/liao-admin/deploy/` | 部署脚本与单元文件副本 |
| `/etc/systemd/system/liao-admin-api.service` | 业务 API |
| `/etc/systemd/system/liao-admin-controller.service` | 常驻电源控制器 |
| `/opt/1panel/www/sites/www.selfice.pw/redirect/las-api.conf` | nginx drop-in（host 路径） |
| `/opt/qqdiscord/koishi/data/liao-admin/runtime.json` | 桥接运行时开关（Koishi 容器内 `/koishi/data/liao-admin/runtime.json`） |
| `/opt/qqdiscord/koishi/koishi.yml` | 已加 `translate_llm_key_file` 等配置（有备份 `koishi.yml.bak-liao-admin-*`） |
| `/opt/qqdiscord/koishi/local-plugins/bridge-qq-discord/` | 桥接插件源码/编译产物；修改前备份于 `/opt/qqdiscord/_archive/liao-admin-plugin-backup-*` |
| `/opt/qqdiscord/koishi/ai-admin/towns_watch.json` | 十月每日城镇监视名单与 `enabled` 开关（600） |
| `/opt/qqdiscord/koishi/ai-admin/nations.json` | 每日报告关注国家名单（由 `/watchnation` 与管理端共用） |
| `/opt/qqdiscord/koishi/ai-admin/bin/watch_towns.py` | AI-admin 城镇监视步骤；含 `LIAO_ADMIN_TOWNWATCH_GATE` 补丁（原文件有 `.bak-liao-admin-*`） |

## 2. 环境变量（`/opt/liao-admin/.env`）

完整声明见 `deploy/.env.example`。要点：

- `LIAO_ADMIN_Discord__ClientId=1550819181002235915`
- `LIAO_ADMIN_Discord__BotToken=<LAS bot token>`：由 `generate_env.sh` 从 `koishi.yml` 的 `adapter-discord:las001` 读取，并校验 token 第一段 base64 解出的 app id 必须是 `1550819181002235915`。
- `LIAO_ADMIN_Discord__RedirectUri=https://www.selfice.pw/las-api/auth/callback`
- `LIAO_ADMIN_Discord__GuildId=1502703258089820340`
- `LIAO_ADMIN_Discord__RequiredRoleId=1549195678855725158`
- `LIAO_ADMIN_Discord__OwnerUserId=924819012037263471`
- `LIAO_ADMIN_Paths__DatabasePath=/opt/liao-admin/data/liao-admin.db`
- `LIAO_ADMIN_Paths__KoishiRuntimePath=/opt/qqdiscord/koishi/data/liao-admin/runtime.json`
- `LIAO_ADMIN_Paths__NapCatWebUiTokenFile=/opt/qqdiscord/napcat/config/webui.json`
- `LIAO_ADMIN_October__TownWatchFile=/opt/qqdiscord/koishi/ai-admin/towns_watch.json`
- `LIAO_ADMIN_October__NationsFile=/opt/qqdiscord/koishi/ai-admin/nations.json`
- `LIAO_ADMIN_Update__GitHubRepo=NullSelfice/liao-administrative-system`（已配置；public 仓库，无需 token）
- `LIAO_ADMIN_Update__GitHubToken=`（私有仓库才需要）
- `LIAO_ADMIN_Translation__LlmApiKeyFile=/opt/qqdiscord/koishi/.secrets/deepseek_key`
- 可选 `LIAO_ADMIN_Discord__ClientSecret`：当前走 PKCE 公共客户端，未配置；仅当 Discord token 交换拒绝 PKCE 时才需要补 client secret（Discord Developer Portal → OAuth2 → Client Secret，写入 `.env` 后重启 API，不要把 secret 发到聊天/代码）。

`LIAO_ADMIN_` 前缀 + 双下划线映射 ASP.NET Core 配置节（`Discord__ClientId` → `Discord:ClientId`）。

## 3. 首次/更新部署

```bash
# 本机：发布并打包
dotnet publish ... -o releases/backend-linux-x64
tar czf releases/backend-linux-x64.tgz -C releases/backend-linux-x64 LiaoAdmin.Api appsettings.json

# 上传到服务器
scp releases/backend-linux-x64.tgz root@149.104.21.184:/tmp/liao-admin-backend.tgz
scp deploy/* root@149.104.21.184:/opt/liao-admin/deploy/

# 服务器：安装脚本（会先 stop 两个服务再替换二进制！）
bash /opt/liao-admin/deploy/install_server.sh
```

`install_server.sh` 流程：
1. 备份旧 `/opt/liao-admin/bin` 为 `bin.bak-<ts>`；
2. **停止 controller 与 api**，再解压新二进制（不能在更新单文件 .NET 可执行文件时覆盖正在运行的映像，否则内核 SIGBUS，日志 `status=7/BUS`）；
3. 运行 `generate_env.sh`（保留已有 GitHub repo/token，备份旧 `.env`）；
4. 安装 systemd 单元；
5. 备份并安装 nginx drop-in 到 `/opt/1panel/www/sites/www.selfice.pw/redirect/las-api.conf`，在 OpenResty 容器内 `nginx -t && nginx -s reload`；
6. `systemctl daemon-reload && enable && restart controller && restart api`；
7. 输出服务状态、本地/公网健康检查、最近日志。

OpenResty 容器是 `--network host`，所以 nginx 里的 `127.0.0.1:5180/5181` 就是宿主机进程。

### nginx 路由

```
location ^~ /las-api/control/ { proxy_pass http://127.0.0.1:5181/; ... }
location ^~ /las-api/         { proxy_pass http://127.0.0.1:5180/; ... }
```

`^~` 优先于站点现有的 `.html` 重定向正则；现有 `www.selfice.pw` 站点与证书不动。`www.selfice.pw` 根路径当前会 301 到 `/index`，但 `/las-api/...` 直接命中 drop-in。

## 4. Discord OAuth 配置（已配置）

Discord Developer Portal → 应用 **Liao Administrative System**（`1550819181002235915`）→ **OAuth2** → **Redirects** 已添加并保存：

```
https://www.selfice.pw/las-api/auth/callback
```

- 服务器查询确认 `redirect_uris = ['https://www.selfice.pw/las-api/auth/callback']`。
- Scopes：后端只请求 `identify`（角色/群成员校验走服务器端 LAS bot token，不需要用户 token 读成员）。
- 已验证 owner（`924819012037263471`）在指定服务器内且持有身份组 `1549195678855725158`。
- 自检命令：
  ```bash
  curl -s -X POST https://www.selfice.pw/las-api/auth/start -H 'Content-Type: application/json' -d '{"platform":"windows"}'
  ```
  返回 `authUrl` 后，用真实 Discord 账号在浏览器完成一次授权，确认 App 能进入首页 / 无权限页 3 秒关闭（最终用户验收步骤）。

## 4.1 NapCat 登录/扫码运维

- 正常 compose 配置为 `ACCOUNT=1708718284`（启动时 `qq -q` 自动快速登录）。
- 管理端“尝试登录 Linux QQ”调用 NapCat WebUI `QQLogin/SetQuickLogin {uin}`，不重启容器；“尝试开启 NapCat”只做 `docker start`。
- 如果 NapCat 进入“内部有登录态但实际离线”的卡死状态（日志/接口表现：`CheckLoginStatus` 为 `isLogin:false,isOffline:true`，而 `RefreshQRcode`/`GetQQLoginQrcode`/`SetQuickLogin` 报 `QQ Is Logined`），需要维护性切到二维码模式：
  ```bash
  cp -a /opt/qqdiscord/docker-compose.yml /opt/qqdiscord/docker-compose.yml.bak-$(date +%F-%H%M%S)
  # 把 - ACCOUNT=1708718284 临时改成 - ACCOUNT=
  docker compose -f /opt/qqdiscord/docker-compose.yml --project-directory /opt/qqdiscord up -d --force-recreate --no-deps napcat
  # 等 ~20 秒，管理端“打开 QQ 扫码登录页”扫码
  # 登录成功后，把 compose 改回 - ACCOUNT=1708718284（不要立即重建容器）
  ```
- 2026-12-29 23:37 CST 用此流程完成扫码登录，之后双向转发实测正常。当前运行容器是 `ACCOUNT=`（无 `-q`）启动的；compose 文件已恢复，下一次重建/重启才会启用快速登录。
- 手机 QQ 切回自己账号导致 Linux 掉线属于 QQ 手机端“退出手机QQ时同时退出其他设备”类账号设置，需在手机端关闭。

## 4.2 十月（Shiyue）开关与名单运维

- 管理端十月页有四个开关：总开关、每日城镇监视、每日报告、应答服务。全部写接口 owner-only 并记审计；普通管理员只读。
- 每日报告 = `ai-admin-daily.timer`，应答服务 = `ai-admin-citizen.service`。总开关同时 `enable --now` / `disable --now` 两个单元，并同步写 `towns_watch.json.enabled`。
- 每日城镇监视是 `run_daily.py` 的 `townwatch` 子步骤。首次部署/重新拉取 AI-admin 后，在服务器执行一次可重复补丁：
  ```bash
  python3 /opt/liao-admin/deploy/patch_october_townwatch_gate.py
  ```
  补丁给 `bin/watch_towns.py` 增加 `LIAO_ADMIN_TOWNWATCH_GATE`：`towns_watch.json.enabled=false` 时在 EarthMC/Discord 调用前直接返回 `paused`，不抓取、不私聊；同时给 `towns_watch.json` 增加顶层 `enabled:true`。文件权限保持原样，改动前生成 `.bak-liao-admin-*`。脚本本身在仓库 `deploy/patch_october_townwatch_gate.py`。
- 名单读写：`PUT /api/october/town-watch/list`（body `{ "towns": ["..."] }`）和 `PUT /api/october/nations`（body `{ "nations": ["..."] }`）。服务端 trim、忽略空行、去重、校验；写回使用临时文件 + 原子替换并保留原权限。`towns_watch.json` 的 `dm` / `daily_threads` / `note` 与 `nations.json` 的 `note` 等字段会保留。
- 每日城镇监视依赖每日报告流水线：每日报告关闭时 `townWatchActive=false`，界面显示“等待每日报告”。不要把 `towns_watch.json` 的 `enabled` 误当成独立定时器。
- 应急停用某一项：
  ```bash
  systemctl disable --now ai-admin-daily.timer      # 每日报告
  systemctl disable --now ai-admin-citizen.service  # 应答服务
  # 城镇监视：管理端开关，或把 towns_watch.json 顶层 enabled 改为 false
  ```
  恢复用 `systemctl enable --now <unit>`。不要为了测试在有人使用时应答服务时随意停 `ai-admin-citizen.service`。
- 兼容性：旧客户端 v1.0.0 仍能读取原字段并调用总开关；v1.0.1 才显示细分开关与名单编辑。重跑补丁是幂等的；若 AI-admin 上游重写 `bin/watch_towns.py` 导致锚点不存在，补丁会报错并保留原文件，应先人工核对该文件。

## 5. Koishi 桥接插件

- 线上源目录：`/opt/qqdiscord/koishi/local-plugins/bridge-qq-discord`
- 构建（容器内）：`docker exec koishi sh /koishi/local-plugins/bridge-qq-discord/rebuild.sh`
- 运行时测试：`docker exec koishi node /koishi/local-plugins/bridge-qq-discord/tests/admin-runtime.test.js`
- Discord 语言频道互转测试：`docker exec koishi node /koishi/local-plugins/bridge-qq-discord/tests/discord-interconnect.test.js`
- 重启 Koishi 前先确认服务器到 Discord 的外网可用（`curl -s -o /dev/null -m 6 -w '%{http_code}\n' https://discord.com/api/v10/gateway`）；adapter 断线会按 5s/1m 自动重试，无需手动干预。
- 生效需 `docker restart koishi`（NapCat 反向 WS 约 30 秒后重连；重启前确认没人在跟十月对话，且 DM 启动补漏会兜底）。
- 当前 `koishi.yml` 桥接段新增：
  ```yaml
  translate_llm_key_file: /koishi/.secrets/deepseek_key
  translate_llm_model: deepseek-flash
  translate_llm_base: https://api.deepseek.com
  ```
  `translate_llm_key` 仍为空；只有管理员端选择 “LLM（DeepSeek）” 方案时才使用 LLM，`auto` 不会 — 避免给社区消息静默增加 API 费用。
- 修改 `koishi.yml` 前有 `koishi.yml.bak-liao-admin-*` 备份；修改后用容器内 `js-yaml` 校验。

## 6. GitHub 更新源与 Release（已配置）

1. 仓库：<https://github.com/NullSelfice/liao-administrative-system>（public）。
2. Release `v1.0.1` 已上传（`v1.0.0` 保留为历史版本）：
   - `LiaoAdmin-1.0.1-win-x64.exe`（13,038,080 字节，文件版本 1.0.1.0）
   - `LiaoAdmin-1.0.1-android.apk`（55,235,606 字节，versionCode 2，versionName 1.0.1，release v2 签名校验通过）
3. `/opt/liao-admin/.env` 已设置 `LIAO_ADMIN_Update__GitHubRepo=NullSelfice/liao-administrative-system`；实测 `GET /api/update/check` 对 `1.0.1` 返回 `latestVersion=1.0.1`、`updateAvailable=false`、`forceUpdate=false`，对旧版 `1.0.0` 返回 `updateAvailable=true` 并分别选中 `.exe` / `.apk` 资产。
4. 发布新版本时：提升 `app/pubspec.yaml` 版本、`kAppVersion`（`lib/app_info.dart`）、Windows 启动器/资源版本与后端 `Server:Version`，创建新 tag/Release 并上传同名 `.exe/.apk` 资产；App 启动并进入首页后自动检查一次，设置页仍可手动检查。
5. 后端 `/api/update/check` 自动为 windows 选择第一个 `.exe`、android 选择第一个 `.apk`；未找到资产时回落到 Release 页面。版本比较支持 `v1.2.3` / `1.2.3`。
6. 强制更新由 Release body 的显式标记控制（不会展示在弹窗正文里）：
   - 可见行：`Force-Update: true`；
   - 或 GitHub 页面不可见注释：`<!-- liao-admin: force-update=true -->`；
   - 其他值（如 `false`、普通文字提到“强制更新”）不触发强制。只有存在更高版本时 `forceUpdate` 才为 true。
   v1.0.1 发布为可选更新；以后把新 Release 标成强制即可让 v1.0.1 客户端在“取消”时退出。已验证旧版客户端仍会忽略该字段。
7. v1.0.1 自动检查只在登录后的首页发起、每个进程最多一次；检查失败静默，不阻塞使用。强制弹窗不可点外部/返回关闭，点“取消”即退出；可选弹窗点“取消”只关闭。

## 7. 数据库备份/恢复

```bash
# 在线热备份（WAL 安全）
sqlite3 /opt/liao-admin/data/liao-admin.db ".backup '/opt/liao-admin/data/backup-$(date +%F-%H%M).db'"
```
或直接备份 `/opt/liao-admin/data/`（含 `-wal/-shm`）。恢复前停止 `liao-admin-api`（及 controller 以冻结期望状态）。

## 8. 回滚

- 后端：`cp -a /opt/liao-admin/bin.bak-<ts>/* /opt/liao-admin/bin/` 后重启两个服务（先停再复制）。
- 插件：`/opt/qqdiscord/_archive/liao-admin-plugin-backup-20261229-131732/` 中有改动前的 `src/lib/rebuild.sh`；`koishi.yml` 用 `koishi.yml.bak-liao-admin-*` 覆盖。
- nginx：`/opt/1panel/www/sites/www.selfice.pw/redirect/las-api.conf.bak-*` 还原后 reload。

## 9. 验证清单

```bash
systemctl is-active liao-admin-api liao-admin-controller
curl -s http://127.0.0.1:5180/health
curl -s http://127.0.0.1:5181/health
curl -s https://www.selfice.pw/las-api/health
curl -s https://www.selfice.pw/las-api/control/health
docker ps --format '{{.Names}} {{.Status}}'
docker logs koishi --since 5m 2>&1 | grep -E 'bridge|adapter connect|Error' | tail
cat /opt/qqdiscord/koishi/data/liao-admin/runtime.json
```

服务器集成探测（会插入临时本地会话并在结束时清理、恢复默认开关，需在维护窗口运行）：

```bash
python3 /tmp/integration_probe.py   # 来源 tools/integration_probe.py
```
