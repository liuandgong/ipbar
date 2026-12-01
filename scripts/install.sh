#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_APP="$ROOT_DIR/build/IPBar.app"
DEST_APP="/Applications/IPBar.app"
DEST_APPEX="$DEST_APP/Contents/PlugIns/IPBarWidget.appex"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"

if [[ ! -d "$BUILD_APP" ]]; then
  echo "Build artifact not found at $BUILD_APP. Running build.sh first..."
  "$ROOT_DIR/scripts/build.sh"
fi

echo "==> Stopping existing IPBar instance (if running)"
pkill -x IPBar 2>/dev/null || true
sleep 0.5

echo "==> Installing IPBar.app to /Applications"
rm -rf "$DEST_APP"
ditto "$BUILD_APP" "$DEST_APP"

echo "==> Clearing quarantine attributes"
xattr -cr "$DEST_APP" || true

echo "==> Registering app with LaunchServices"
"$LSREGISTER" -f "$DEST_APP"

echo "==> Registering WidgetKit extension with PlugInKit"
pluginkit -a "$DEST_APPEX"

echo "==> Launching IPBar.app"
open -g "$DEST_APP"

echo "==> Refreshing chronod so desktop widget gallery updates"
killall chronod 2>/dev/null || true
killall NotificationCenter 2>/dev/null || true

echo "==> Registered widget status:"
pluginkit -m -v -i com.liugong.ipbar.widget || true

echo "==> Done! Right-click your Desktop -> Edit Widgets -> search 'IP 核查' or 'IPBar'."
