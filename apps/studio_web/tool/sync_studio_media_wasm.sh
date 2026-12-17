#!/usr/bin/env bash
# Copy built studio_media wasm module into Flutter web static dir.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SRC="$ROOT/native/studio_media/wasm"
DEST="$ROOT/apps/studio_web/web/studio_media_wasm"
mkdir -p "$DEST/fixtures"
if [[ ! -f "$SRC/build/studio_media.wasm" ]]; then
  echo "missing $SRC/build/studio_media.wasm — run native/studio_media/wasm/build.sh" >&2
  exit 1
fi
cp "$SRC/build/studio_media.js" "$SRC/build/studio_media.wasm" "$DEST/"
cp "$SRC/studio_media_wasm_host_browser.js" "$DEST/"
cp "$SRC/studio_media_wasm_host.js" "$DEST/" 2>/dev/null || true
if [[ -f "$ROOT/artifacts/local-video/input.mp4" ]]; then
  cp "$ROOT/artifacts/local-video/input.mp4" "$DEST/fixtures/input.mp4"
fi
echo "synced -> $DEST"
