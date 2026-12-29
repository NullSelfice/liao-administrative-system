#!/bin/bash
# 重新编译并覆盖到 Koishi 的 node_modules
# 用途：yarn install 会把 lib/ 覆盖回官方版本，跑这个脚本即可恢复魔改
set -e
PKG=/koishi/local-plugins/bridge-qq-discord
cd "$PKG"
./node_modules/.bin/esbuild \
  src/index.ts src/bridge.ts src/utils.ts src/config.ts src/types.ts src/translate.ts src/runtime-state.ts \
  src/qq/index.ts src/discord/index.ts src/discord/webhook.ts src/discord/relay-format.ts \
  src/discord/message/delete.ts src/discord/message/update.ts src/discord/message/recall.ts \
  --outdir=lib --outbase=src --format=cjs --platform=node --target=node18 --packages=external
cp -a lib/. /koishi/node_modules/koishi-plugin-bridge-qq-discord/lib/
echo "魔改版已重新编译并覆盖。重启 Koishi 生效：docker restart koishi"
