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
2. Release `v1.0.0` 已上传：
   - `LiaoAdmin-1.0.0-win-x64.exe`
   - `LiaoAdmin-1.0.0-android.apk`
3. `/opt/liao-admin/.env` 已设置 `LIAO_ADMIN_Update__GitHubRepo=NullSelfice/liao-administrative-system`；实测 `GET /api/update/check?currentVersion=1.0.0&platform=windows|android` 返回 `configured=true`、`updateAvailable=false`、`latestVersion=1.0.0`，并分别选中 `.exe` / `.apk` 资产。
4. 发布新版本时：提升 `app/pubspec.yaml` 版本与 `kAppVersion`/后端 `Server:Version`，创建新 tag/Release 并上传同名 `.exe/.apk` 资产；App 的“检查更新”会自动提示新版本并打开对应下载地址。
5. 后端 `/api/update/check` 自动为 windows 选择第一个 `.exe`、android 选择第一个 `.apk`；未找到资产时回落到 Release 页面。版本比较支持 `v1.2.3` / `1.2.3`。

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
