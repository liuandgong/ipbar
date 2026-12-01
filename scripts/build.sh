#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/IPBar.app"
APPEX_BUNDLE="$APP_BUNDLE/Contents/PlugIns/IPBarWidget.appex"
UNIVERSAL=false

if [[ "${1:-}" == "--universal" ]]; then
  UNIVERSAL=true
fi

SDK_PATH="$(xcrun --show-sdk-path)"

SHARED_SOURCES=(
  "$ROOT_DIR/Sources/Shared/Models.swift"
  "$ROOT_DIR/Sources/Shared/ClaudeRegionPolicy.swift"
  "$ROOT_DIR/Sources/Shared/IPChecker.swift"
)
APP_SOURCES=("${SHARED_SOURCES[@]}" "$ROOT_DIR/Sources/App/IPBarApp.swift")
WIDGET_SOURCES=("${SHARED_SOURCES[@]}" "$ROOT_DIR/Sources/Widget/IPBarWidget.swift")

echo "==> Validating Info.plist files"
plutil -lint "$ROOT_DIR/Resources/AppInfo.plist"
plutil -lint "$ROOT_DIR/Resources/WidgetInfo.plist"
plutil -lint "$ROOT_DIR/Resources/WidgetEntitlements.plist"

echo "==> Preparing bundle layout in $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"
mkdir -p "$APPEX_BUNDLE/Contents/MacOS"
mkdir -p "$APPEX_BUNDLE/Contents/Resources"
mkdir -p "$BUILD_DIR/ModuleCache"
export CLANG_MODULE_CACHE_PATH="$BUILD_DIR/ModuleCache"
export SWIFT_MODULE_CACHE_PATH="$BUILD_DIR/ModuleCache"

cp "$ROOT_DIR/Resources/AppInfo.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/WidgetInfo.plist" "$APPEX_BUNDLE/Contents/Info.plist"

compile_widget() {
  local arch="$1"
  local out="$2"
  echo "==> Compiling IPBarWidget extension (${arch}-apple-macos14.0)"
  swiftc \
    -O \
    -swift-version 5 \
    -parse-as-library \
    -application-extension \
    -Xlinker -e -Xlinker _NSExtensionMain \
    -module-cache-path "$BUILD_DIR/ModuleCache" \
    -target "${arch}-apple-macos14.0" \
    -sdk "$SDK_PATH" \
    -framework Foundation \
    -framework CFNetwork \
    -framework SwiftUI \
    -framework WidgetKit \
    -o "$out" \
    "${WIDGET_SOURCES[@]}"
}

compile_app() {
  local arch="$1"
  local out="$2"
  echo "==> Compiling IPBar host app (${arch}-apple-macos14.0)"
  swiftc \
    -O \
    -swift-version 5 \
    -parse-as-library \
    -module-cache-path "$BUILD_DIR/ModuleCache" \
    -target "${arch}-apple-macos14.0" \
    -sdk "$SDK_PATH" \
    -framework Foundation \
    -framework CFNetwork \
    -framework AppKit \
    -framework SwiftUI \
    -framework WidgetKit \
    -framework Network \
    -o "$out" \
    "${APP_SOURCES[@]}"
}

if [[ "$UNIVERSAL" == true ]]; then
  TMP_ARCH_DIR="$BUILD_DIR/arch-slices"
  rm -rf "$TMP_ARCH_DIR"
  mkdir -p "$TMP_ARCH_DIR"

  compile_widget "arm64" "$TMP_ARCH_DIR/IPBarWidget-arm64"
  compile_widget "x86_64" "$TMP_ARCH_DIR/IPBarWidget-x86_64"
  lipo -create \
    "$TMP_ARCH_DIR/IPBarWidget-arm64" \
    "$TMP_ARCH_DIR/IPBarWidget-x86_64" \
    -output "$APPEX_BUNDLE/Contents/MacOS/IPBarWidget"

  compile_app "arm64" "$TMP_ARCH_DIR/IPBar-arm64"
  compile_app "x86_64" "$TMP_ARCH_DIR/IPBar-x86_64"
  lipo -create \
    "$TMP_ARCH_DIR/IPBar-arm64" \
    "$TMP_ARCH_DIR/IPBar-x86_64" \
    -output "$APP_BUNDLE/Contents/MacOS/IPBar"

  rm -rf "$TMP_ARCH_DIR"
else
  ARCH="$(uname -m)"
  if [[ "$ARCH" != "arm64" && "$ARCH" != "x86_64" ]]; then
    echo "Unsupported architecture: $ARCH" >&2
    exit 1
  fi
  compile_widget "$ARCH" "$APPEX_BUNDLE/Contents/MacOS/IPBarWidget"
  compile_app "$ARCH" "$APP_BUNDLE/Contents/MacOS/IPBar"
fi

echo "==> Code signing bundles inside-out (ad-hoc)"
codesign --force --sign - --entitlements "$ROOT_DIR/Resources/WidgetEntitlements.plist" \
  "$APPEX_BUNDLE/Contents/MacOS/IPBarWidget"
codesign --force --sign - --entitlements "$ROOT_DIR/Resources/WidgetEntitlements.plist" \
  "$APPEX_BUNDLE"
codesign --force --sign - "$APP_BUNDLE/Contents/MacOS/IPBar"
codesign --force --sign - "$APP_BUNDLE"

echo "==> Verifying code signature"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo "==> Binary architectures:"
lipo -info "$APP_BUNDLE/Contents/MacOS/IPBar"
lipo -info "$APPEX_BUNDLE/Contents/MacOS/IPBarWidget"

echo "==> Build succeeded: $APP_BUNDLE"
