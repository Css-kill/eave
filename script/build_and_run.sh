#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="Eave"
BUILD_EXECUTABLE_NAME="NotchCommandCenter"
EXECUTABLE_NAME="Eave"
OLD_EXECUTABLE_NAME="NotchCommandCenter"
# The previous name; its process and staged bundle are cleared on rebuild.
PREVIOUS_EXECUTABLE_NAME="NotchHub"
PREVIOUS_APP_NAME="Notch Hub"
BUNDLE_ID="com.scorpio.NotchCommandCenter"
MIN_SYSTEM_VERSION="14.0"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_HELPERS="$APP_CONTENTS/Helpers"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$EXECUTABLE_NAME"
ADAPTER_NAME="libNotchMediaRemoteAdapter.dylib"
ADAPTER_BINARY="$APP_HELPERS/$ADAPTER_NAME"
APP_ICON_SOURCE="$ROOT_DIR/assets/eave-app-icon-1024.png"
# Without the live activity inside the notch, for the 16 and 32 pt sizes.
APP_ICON_SMALL_SOURCE="$ROOT_DIR/assets/eave-app-icon-small-1024.png"
APP_ICON_NAME="Eave.icns"
APP_ICON_PATH="$APP_RESOURCES/$APP_ICON_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"

pkill -x "$EXECUTABLE_NAME" >/dev/null 2>&1 || true
pkill -x "$OLD_EXECUTABLE_NAME" >/dev/null 2>&1 || true
pkill -x "$PREVIOUS_EXECUTABLE_NAME" >/dev/null 2>&1 || true
pkill -f "$ADAPTER_BINARY" >/dev/null 2>&1 || true

swift build
BUILD_BIN_DIR="$(swift build --show-bin-path)"
BUILD_BINARY="$BUILD_BIN_DIR/$BUILD_EXECUTABLE_NAME"
BUILD_ADAPTER_BINARY="$BUILD_BIN_DIR/$ADAPTER_NAME"

rm -rf "$APP_BUNDLE" "$DIST_DIR/$OLD_EXECUTABLE_NAME.app" "$DIST_DIR/$PREVIOUS_APP_NAME.app"
mkdir -p "$APP_MACOS"
mkdir -p "$APP_HELPERS"
mkdir -p "$APP_RESOURCES"
cp "$BUILD_BINARY" "$APP_BINARY"
cp "$BUILD_ADAPTER_BINARY" "$ADAPTER_BINARY"
chmod +x "$APP_BINARY"
chmod +x "$ADAPTER_BINARY"

generate_app_icon() {
  if [[ ! -f "$APP_ICON_SOURCE" ]]; then
    echo "missing app icon source: $APP_ICON_SOURCE" >&2
    exit 1
  fi

  local iconset="$DIST_DIR/Eave.iconset"
  rm -rf "$iconset"
  mkdir -p "$iconset"

  local small_source="$APP_ICON_SOURCE"
  [[ -f "$APP_ICON_SMALL_SOURCE" ]] && small_source="$APP_ICON_SMALL_SOURCE"
  /usr/bin/sips -z 16 16 "$small_source" --out "$iconset/icon_16x16.png" >/dev/null
  /usr/bin/sips -z 32 32 "$small_source" --out "$iconset/icon_16x16@2x.png" >/dev/null
  /usr/bin/sips -z 32 32 "$small_source" --out "$iconset/icon_32x32.png" >/dev/null
  /usr/bin/sips -z 64 64 "$APP_ICON_SOURCE" --out "$iconset/icon_32x32@2x.png" >/dev/null
  /usr/bin/sips -z 128 128 "$APP_ICON_SOURCE" --out "$iconset/icon_128x128.png" >/dev/null
  /usr/bin/sips -z 256 256 "$APP_ICON_SOURCE" --out "$iconset/icon_128x128@2x.png" >/dev/null
  /usr/bin/sips -z 256 256 "$APP_ICON_SOURCE" --out "$iconset/icon_256x256.png" >/dev/null
  /usr/bin/sips -z 512 512 "$APP_ICON_SOURCE" --out "$iconset/icon_256x256@2x.png" >/dev/null
  /usr/bin/sips -z 512 512 "$APP_ICON_SOURCE" --out "$iconset/icon_512x512.png" >/dev/null
  /usr/bin/sips -z 1024 1024 "$APP_ICON_SOURCE" --out "$iconset/icon_512x512@2x.png" >/dev/null
  /usr/bin/iconutil -c icns "$iconset" -o "$APP_ICON_PATH"
  rm -rf "$iconset"
}

generate_app_icon

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$EXECUTABLE_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleIconFile</key>
  <string>$APP_ICON_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>$BUILD_NUMBER</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSAppleEventsUsageDescription</key>
  <string>Eave controls supported media apps and browsers only when the media module is used.</string>
  <key>NSBluetoothAlwaysUsageDescription</key>
  <string>Eave shows a compact HUD when Bluetooth audio devices connect or disconnect.</string>
  <key>NSLocationUsageDescription</key>
  <string>Eave uses your approximate location only when the Today module is enabled.</string>
  <key>NSLocationWhenInUseUsageDescription</key>
  <string>Eave uses your approximate location only when the Today module is enabled.</string>
  <key>NSCalendarsUsageDescription</key>
  <string>Eave shows upcoming events only when the Today module is enabled.</string>
  <key>NSCalendarsFullAccessUsageDescription</key>
  <string>Eave reads event titles and times for the Today panel.</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

sign_bundle_if_possible() {
  local identity="${SIGN_IDENTITY:-}"
  if [[ -z "$identity" ]] && security find-identity -v -p codesigning 2>/dev/null | grep -Fq "Notch Hub Dev"; then
    identity="Notch Hub Dev"
  fi

  if [[ -z "$identity" ]]; then
    echo "warning: Ad-hoc signed: TCC permissions will reset on every build" >&2
    codesign --force --sign - "$ADAPTER_BINARY" >/dev/null 2>&1 || true
    codesign --force --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
    return
  fi

  codesign --force --options runtime --sign "$identity" "$ADAPTER_BINARY"
  codesign --force --options runtime --entitlements "$ROOT_DIR/entitlements/release.entitlements" --sign "$identity" "$APP_BUNDLE"
}

sign_bundle_if_possible

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
  --build-only|build-only)
    ;;
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$EXECUTABLE_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    sleep 1
    pgrep -x "$EXECUTABLE_NAME" >/dev/null
    ;;
  *)
    echo "usage: $0 [run|--build-only|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac
