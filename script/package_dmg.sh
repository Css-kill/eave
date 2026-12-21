#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Eave"
BUNDLE_ID="com.scorpio.NotchCommandCenter"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/dist/$APP_NAME.app"
DMG_ROOT="$ROOT_DIR/dist/dmg-root"
DMG_PATH="$ROOT_DIR/dist/$APP_NAME.dmg"
ENTITLEMENTS="$ROOT_DIR/entitlements/release.entitlements"
LOCK_DIR="$ROOT_DIR/dist/.package.lock"

mkdir -p "$ROOT_DIR/dist"
while ! mkdir "$LOCK_DIR" 2>/dev/null; do
  sleep 0.2
done
trap 'rm -rf "$LOCK_DIR"' EXIT

"$ROOT_DIR/script/build_and_run.sh" --build-only

if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  # Nested code must carry hardened runtime and a secure timestamp or
  # notarization rejects the bundle.
  while IFS= read -r -d '' nested; do
    /usr/bin/codesign \
      --force \
      --options runtime \
      --timestamp \
      --sign "$SIGN_IDENTITY" \
      "$nested"
  done < <(find "$APP_BUNDLE/Contents/Helpers" -type f -perm +111 -print0 2>/dev/null)

  /usr/bin/codesign \
    --force \
    --options runtime \
    --timestamp \
    --entitlements "$ENTITLEMENTS" \
    --sign "$SIGN_IDENTITY" \
    "$APP_BUNDLE"
else
  /usr/bin/codesign \
    --force \
    --options runtime \
    --entitlements "$ENTITLEMENTS" \
    --sign - \
    "$APP_BUNDLE"
fi

rm -rf "$DMG_ROOT" "$DMG_PATH"
mkdir -p "$DMG_ROOT"
cp -R "$APP_BUNDLE" "$DMG_ROOT/"
ln -s /Applications "$DMG_ROOT/Applications"

/usr/bin/hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$DMG_ROOT" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  /usr/bin/codesign \
    --force \
    --timestamp \
    --sign "$SIGN_IDENTITY" \
    "$DMG_PATH"
fi

if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  /usr/bin/xcrun notarytool submit "$DMG_PATH" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait
  /usr/bin/xcrun stapler staple "$DMG_PATH"
fi

echo "$DMG_PATH"
