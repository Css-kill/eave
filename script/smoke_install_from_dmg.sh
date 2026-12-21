#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Eave"
EXECUTABLE_NAME="Eave"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DMG_PATH="$ROOT_DIR/dist/$APP_NAME.dmg"
MOUNT_POINT="$(mktemp -d "/tmp/${APP_NAME}.mount.XXXXXX")"
INSTALL_ROOT="$(mktemp -d "/tmp/${APP_NAME}.install.XXXXXX")"
INSTALLED_APP="$INSTALL_ROOT/$APP_NAME.app"

cleanup() {
  /usr/bin/hdiutil detach "$MOUNT_POINT" >/dev/null 2>&1 || true
  rm -rf "$MOUNT_POINT" "$INSTALL_ROOT"
}
trap cleanup EXIT

if [[ ! -f "$DMG_PATH" ]]; then
  "$ROOT_DIR/script/package_dmg.sh" >/dev/null
fi

pkill -x "$EXECUTABLE_NAME" >/dev/null 2>&1 || true

/usr/bin/hdiutil attach "$DMG_PATH" -nobrowse -mountpoint "$MOUNT_POINT" >/dev/null
test -d "$MOUNT_POINT/$APP_NAME.app"
cp -R "$MOUNT_POINT/$APP_NAME.app" "$INSTALLED_APP"

/usr/bin/codesign --verify --strict --deep --verbose=2 "$INSTALLED_APP"
/usr/bin/open -n "$INSTALLED_APP"
sleep 2
pgrep -x "$EXECUTABLE_NAME" >/dev/null
pkill -x "$EXECUTABLE_NAME" >/dev/null 2>&1 || true

echo "DMG install smoke test passed: $INSTALLED_APP"
