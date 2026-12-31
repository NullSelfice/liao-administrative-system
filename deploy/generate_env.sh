#!/bin/bash
# Generates /opt/liao-admin/.env on the server without ever printing secrets.
set -euo pipefail
umask 077
mkdir -p /opt/liao-admin/data
python3 - <<'PY'
import re, base64, pathlib, time, shutil, os
koishi = pathlib.Path('/opt/qqdiscord/koishi/koishi.yml').read_text(encoding='utf-8')
m = re.search(r'adapter-discord:las001:\s*\n\s+token:\s*["\']?([^"\'\n]+)', koishi)
if not m:
    raise SystemExit('LAS discord bot token not found in koishi.yml')
token = m.group(1).strip()
first = token.split('.')[0]
appid = base64.urlsafe_b64decode(first + '=' * (-len(first) % 4)).decode()
if appid != '1550819181002235915':
    raise SystemExit(f'unexpected LAS token app id: {appid}')
env_path = pathlib.Path('/opt/liao-admin/.env')
if env_path.exists():
    shutil.copy2(env_path, env_path.with_name('.env.bak-' + time.strftime('%Y%m%d-%H%M%S')))
lines = [
    'LIAO_ADMIN_Listen__ApiUrl=http://127.0.0.1:5180',
    'LIAO_ADMIN_Listen__ControllerUrl=http://127.0.0.1:5181',
    'LIAO_ADMIN_Server__PublicBaseUrl=https://www.selfice.pw/las-api',
    'LIAO_ADMIN_Server__Version=1.0.1',
    'LIAO_ADMIN_Discord__ClientId=1550819181002235915',
    'LIAO_ADMIN_Discord__ClientSecret=',
    f'LIAO_ADMIN_Discord__BotToken={token}',
    'LIAO_ADMIN_Discord__RedirectUri=https://www.selfice.pw/las-api/auth/callback',
    'LIAO_ADMIN_Discord__GuildId=1502703258089820340',
    'LIAO_ADMIN_Discord__RequiredRoleId=1549195678855725158',
    'LIAO_ADMIN_Discord__OwnerUserId=924819012037263471',
    'LIAO_ADMIN_Discord__Scope=identify',
    'LIAO_ADMIN_Paths__DatabasePath=/opt/liao-admin/data/liao-admin.db',
    'LIAO_ADMIN_Paths__KoishiRuntimePath=/opt/qqdiscord/koishi/data/liao-admin/runtime.json',
    'LIAO_ADMIN_Paths__NapCatWebUiTokenFile=/opt/qqdiscord/napcat/config/webui.json',
    'LIAO_ADMIN_Control__ApiServiceName=liao-admin-api.service',
    'LIAO_ADMIN_Control__ControllerServiceName=liao-admin-controller.service',
    'LIAO_ADMIN_Control__ApiHealthUrl=http://127.0.0.1:5180/health',
    'LIAO_ADMIN_Control__ManageApiService=true',
    'LIAO_ADMIN_Control__StartupSync=true',
    'LIAO_ADMIN_Control__RoleRecheckMinutes=5',
    'LIAO_ADMIN_Control__SessionDays=30',
    'LIAO_ADMIN_NapCat__BaseUrl=http://127.0.0.1:6099',
    'LIAO_ADMIN_NapCat__ContainerName=napcat',
    'LIAO_ADMIN_NapCat__Account=1708718284',
    'LIAO_ADMIN_NapCat__LoginTimeoutSeconds=50',
    'LIAO_ADMIN_October__CitizenService=ai-admin-citizen.service',
    'LIAO_ADMIN_October__DailyTimer=ai-admin-daily.timer',
    'LIAO_ADMIN_October__TownWatchFile=/opt/qqdiscord/koishi/ai-admin/towns_watch.json',
    'LIAO_ADMIN_October__NationsFile=/opt/qqdiscord/koishi/ai-admin/nations.json',
    'LIAO_ADMIN_Update__GitHubRepo=',
    'LIAO_ADMIN_Update__GitHubToken=',
    'LIAO_ADMIN_Translation__LlmApiBase=https://api.deepseek.com',
    'LIAO_ADMIN_Translation__LlmModel=deepseek-flash',
    'LIAO_ADMIN_Translation__LlmApiKeyFile=/opt/qqdiscord/koishi/.secrets/deepseek_key',
]
# Preserve a manually configured GitHub repo/token across regenerations.
if env_path.exists():
    old = env_path.read_text(encoding='utf-8')
    for key in ('LIAO_ADMIN_Update__GitHubRepo', 'LIAO_ADMIN_Update__GitHubToken'):
        mm = re.search(r'^' + re.escape(key) + r'=(.*)$', old, re.M)
        if mm and mm.group(1).strip():
            lines = [ln for ln in lines if not ln.startswith(key + '=')] + [f'{key}={mm.group(1).strip()}']
env_path.write_text('\n'.join(lines) + '\n', encoding='utf-8')
os.chmod(env_path, 0o600)
print('wrote', env_path, 'mode 600; LAS token app id', appid)
PY
