#!/bin/bash
# Install/update Liao Administrative System backend on SVM server.
# Assumes:
#   /opt/liao-admin/deploy/{liao-admin-api.service,liao-admin-controller.service,nginx-las-api.conf,generate_env.sh}
#   /tmp/liao-admin-backend.tgz (extracted into /opt/liao-admin/bin)
set -euo pipefail
TS=$(date +%Y%m%d-%H%M%S)
mkdir -p /opt/liao-admin/bin /opt/liao-admin/data /opt/liao-admin/deploy
mkdir -p /opt/qqdiscord/koishi/data/liao-admin

if [ -d /opt/liao-admin/bin ] && [ -n "$(ls -A /opt/liao-admin/bin 2>/dev/null || true)" ]; then
  cp -a /opt/liao-admin/bin "/opt/liao-admin/bin.bak-$TS"
fi
if [ -f /tmp/liao-admin-backend.tgz ]; then
  # Never overwrite a running single-file .NET executable in place: its mapped
  # pages change underneath the process and the kernel raises SIGBUS (status 7).
  systemctl stop liao-admin-controller.service liao-admin-api.service 2>/dev/null || true
  tar xzf /tmp/liao-admin-backend.tgz -C /opt/liao-admin/bin
  chmod +x /opt/liao-admin/bin/LiaoAdmin.Api
fi

bash /opt/liao-admin/deploy/generate_env.sh

install -m 644 /opt/liao-admin/deploy/liao-admin-api.service /etc/systemd/system/liao-admin-api.service
install -m 644 /opt/liao-admin/deploy/liao-admin-controller.service /etc/systemd/system/liao-admin-controller.service

NGINX_TARGET=/opt/1panel/www/sites/www.selfice.pw/redirect/las-api.conf
if [ -f "$NGINX_TARGET" ]; then
  cp -a "$NGINX_TARGET" "/opt/1panel/www/sites/www.selfice.pw/redirect/las-api.conf.bak-$TS"
fi
install -m 644 /opt/liao-admin/deploy/nginx-las-api.conf "$NGINX_TARGET"
docker exec 1Panel-openresty-Y4jR nginx -t
docker exec 1Panel-openresty-Y4jR nginx -s reload

systemctl daemon-reload
systemctl enable liao-admin-controller.service liao-admin-api.service
systemctl restart liao-admin-controller.service
sleep 1
systemctl restart liao-admin-api.service
sleep 3

echo "=== service status ==="
systemctl is-active liao-admin-controller.service || true
systemctl is-active liao-admin-api.service || true
echo "=== controller health ==="
curl -s -m 5 http://127.0.0.1:5181/health || true
echo
echo "=== api health ==="
curl -s -m 5 http://127.0.0.1:5180/health || true
echo
echo "=== public health ==="
curl -s -m 10 https://www.selfice.pw/las-api/health || true
echo
echo "=== controller public health ==="
curl -s -m 10 https://www.selfice.pw/las-api/control/health || true
echo
echo "=== recent api log ==="
journalctl -u liao-admin-api.service -n 20 --no-pager -o cat || true
echo "=== recent controller log ==="
journalctl -u liao-admin-controller.service -n 20 --no-pager -o cat || true
