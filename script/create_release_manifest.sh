#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${VERSION:-0.1.0}"
DOWNLOAD_URL="${DOWNLOAD_URL:-https://example.com/Eave.dmg}"
RELEASE_NOTES="${RELEASE_NOTES:-Eave release $VERSION}"
SHA256="${SHA256:-}"
OUTPUT="$ROOT_DIR/dist/release.json"

mkdir -p "$ROOT_DIR/dist"

if [[ -z "$SHA256" && -f "$ROOT_DIR/dist/Eave.dmg" ]]; then
  SHA256="$(/usr/bin/shasum -a 256 "$ROOT_DIR/dist/Eave.dmg" | awk '{print $1}')"
fi

if [[ -z "$SHA256" ]]; then
  echo "error: SHA256 is required. Build the DMG first or pass SHA256=<digest>." >&2
  exit 2
fi

cat >"$OUTPUT" <<JSON
{
  "version": "$VERSION",
  "downloadURL": "$DOWNLOAD_URL",
  "releaseNotes": "$RELEASE_NOTES",
  "sha256": "$SHA256"
}
JSON

echo "$OUTPUT"
