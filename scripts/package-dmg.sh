#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="1.1.0"
DIST_DIR="$ROOT_DIR/dist"
DMG_PATH="$DIST_DIR/IPBar-${VERSION}-universal.dmg"
STAGE_DIR="$ROOT_DIR/build/dmg-stage"

if [[ "${1:-}" != "--skip-build" ]]; then
  echo "==> Building Universal (arm64 + x86_64) IPBar.app"
  "$ROOT_DIR/scripts/build.sh" --universal
fi

echo "==> Preparing DMG staging folder"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR" "$DIST_DIR"

ditto "$ROOT_DIR/build/IPBar.app" "$STAGE_DIR/IPBar.app"
ln -s /Applications "$STAGE_DIR/Applications"

cat <<'EOF' > "$STAGE_DIR/首次安装说明.txt"
IPBar（IP 核查 — macOS 桌面小组件 + 菜单栏双路监控）
====================================================

系统要求：macOS 14.0 (Sonoma) 及以上（支持 Apple Silicon 与 Intel 芯片）。

【安装步骤】
1. 将「IPBar.app」拖入右侧的「Applications（应用程序）」文件夹。
2. 由于本工具未经过 Apple 付费公证，首次从网盘/聊天软件下载打开时，
   如果系统提示「无法验证开发者」或「已损坏，无法打开」：
   请打开「终端（Terminal）」，粘贴运行以下一行命令后回车：

   xattr -cr /Applications/IPBar.app && open /Applications/IPBar.app

   （若仅提示未验证开发者，也可到 系统设置 -> 隐私与安全性 中点击「仍要打开」。）
3. 首次运行后，顶部菜单栏会出现状态图标。

【添加桌面小组件】
1. 在桌面空白处右键 -> 选择「编辑小组件...」。
2. 在搜索框搜索「IP 核查」或「IPBar」。
3. 选择小号或中号样式，拖到桌面即可。

若系统未立即刷新出小组件列表，可在终端运行：
pluginkit -a /Applications/IPBar.app/Contents/PlugIns/IPBarWidget.appex && killall chronod
EOF

echo "==> Creating DMG at $DMG_PATH"
rm -f "$DMG_PATH"
hdiutil create \
  -volname "IPBar" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

echo "==> Verifying DMG"
hdiutil verify "$DMG_PATH"

rm -rf "$STAGE_DIR"
ls -lh "$DMG_PATH"
