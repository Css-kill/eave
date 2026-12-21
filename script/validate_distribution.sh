#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Eave"
EXECUTABLE_NAME="Eave"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/dist/$APP_NAME.app"
DMG_PATH="$ROOT_DIR/dist/$APP_NAME.dmg"
LOCK_DIR="$ROOT_DIR/dist/.package.lock"

while [[ -d "$LOCK_DIR" ]]; do
  sleep 0.2
done

if [[ ! -d "$APP_BUNDLE" || ! -f "$DMG_PATH" ]]; then
  "$ROOT_DIR/script/package_dmg.sh" >/dev/null
fi

echo "== Bundle structure =="
test -f "$APP_BUNDLE/Contents/Info.plist"
test -x "$APP_BUNDLE/Contents/MacOS/$EXECUTABLE_NAME"
ICON_FILE="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIconFile" "$APP_BUNDLE/Contents/Info.plist")"
test -f "$APP_BUNDLE/Contents/Resources/$ICON_FILE"
/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Print :CFBundleIconFile" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Print :CFBundleDisplayName" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Print :CFBundleName" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_BUNDLE/Contents/Info.plist"

echo "== Code signature =="
/usr/bin/codesign --verify --strict --deep --verbose=2 "$APP_BUNDLE"
/usr/bin/codesign -dvvv --entitlements :- "$APP_BUNDLE"

echo "== Gatekeeper assessment =="
APP_ASSESSMENT="$({ /usr/sbin/spctl -a -vv "$APP_BUNDLE"; } 2>&1 || true)"
echo "$APP_ASSESSMENT"
if [[ "$APP_ASSESSMENT" == *"override=security disabled"* || "$APP_ASSESSMENT" == *"Signature=adhoc"* ]]; then
  echo "Warning: app assessment is not proof of external distribution readiness." >&2
fi

echo "== DMG =="
/usr/bin/hdiutil verify "$DMG_PATH"
DMG_ASSESSMENT="$({ /usr/sbin/spctl -a -t open --context context:primary-signature -vv "$DMG_PATH"; } 2>&1 || true)"
echo "$DMG_ASSESSMENT"
if [[ "$DMG_ASSESSMENT" == *"override=security disabled"* || "$DMG_ASSESSMENT" == *"no usable signature"* ]]; then
  echo "Warning: DMG assessment is not proof of external distribution readiness." >&2
fi

echo "== Result =="
echo "Distribution artifact validation completed for $DMG_PATH"
