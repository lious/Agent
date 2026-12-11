#!/usr/bin/env bash
# Build the SAME studio_media.cpp program-compose path for wasm (sm_preview).
# Does NOT invent a simplified compositor. Does NOT use WebCodecs or ffmpeg.wasm
# as a substitute. Pulse stays off. Export (libx264) is out of this slice.
#
# Prerequisites (cloud box paths; do not install onto the user's Mac):
#   /workspace/toolchains/emsdk          — emsdk with `emcc` (source emsdk_env.sh)
#   /workspace/toolchains/ffmpeg-wasm-7.1.1 — FFmpeg 7.1.1 static libs for wasm
#   /workspace/toolchains/llama-cpp-src/vendor/nlohmann/json.hpp
#
# Optional fair native compare (same FFmpeg 7.1.1 source, no system SIMD .so):
#   /workspace/toolchains/ffmpeg-host-7.1.1
#
# Usage:
#   native/studio_media/tool/build_wasm_preview.sh
#   node native/studio_media/build-wasm/sm_preview_wasm.js <abs.mp4> 0/1 out.rgba
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SRC="$ROOT/native/studio_media"
OUT="${STUDIO_MEDIA_WASM_OUT:-$SRC/build-wasm}"
EMSDK="${EMSDK_ROOT:-/workspace/toolchains/emsdk}"
FF="${FFMPEG_WASM_PREFIX:-/workspace/toolchains/ffmpeg-wasm-7.1.1}"
NLOHMANN="${NLOHMANN_VENDOR:-/workspace/toolchains/llama-cpp-src/vendor}"
FFSRC="$SRC/third_party/ffmpeg-7.1.1"

if [[ ! -f "$EMSDK/emsdk_env.sh" ]]; then
  echo "missing emsdk at $EMSDK — install under /workspace/toolchains/emsdk" >&2
  exit 1
fi
# shellcheck disable=SC1091
source "$EMSDK/emsdk_env.sh"
if ! command -v emcc >/dev/null; then
  echo "emcc not on PATH after sourcing emsdk_env.sh" >&2
  exit 1
fi
if [[ ! -f "$FF/lib/libavcodec.a" ]]; then
  echo "missing FFmpeg wasm libs at $FF — see tool/build_ffmpeg_wasm.sh notes in plan docs" >&2
  exit 1
fi
if [[ ! -f "$NLOHMANN/nlohmann/json.hpp" ]]; then
  echo "missing nlohmann/json.hpp under $NLOHMANN" >&2
  exit 1
fi

mkdir -p "$OUT"
echo "emcc: $(emcc -v 2>&1 | head -1)"

# h2645_sei references aom film-grain helpers that are only in the HEVC object
# list; compile the helper once and link it (same C as FFmpeg tree).
# config.h from the wasm FFmpeg build (also copied into $FF/include by build_ffmpeg_wasm.sh)
emcc -O2 -I"$FF/include" -I"$FFSRC" \
  -D_ISOC11_SOURCE -std=c17 -fomit-frame-pointer \
  -c "$FFSRC/libavcodec/aom_film_grain.c" -o "$OUT/aom_film_grain.o"

em++ -std=c++20 -O2 -fPIC -fexceptions \
  -I"$SRC/include" -I"$FF/include" -I"$NLOHMANN" \
  -c "$SRC/src/studio_media.cpp" -o "$OUT/studio_media.o"

em++ -std=c++20 -O2 -fexceptions \
  -I"$SRC/include" -I"$FF/include" -I"$NLOHMANN" \
  -c "$SRC/tool/sm_preview_wasm_main.cpp" -o "$OUT/sm_preview_main.o"

em++ -O2 -fexceptions \
  "$OUT/sm_preview_main.o" "$OUT/studio_media.o" "$OUT/aom_film_grain.o" \
  "$FF/lib/libavformat.a" \
  "$FF/lib/libavcodec.a" \
  "$FF/lib/libswscale.a" \
  "$FF/lib/libswresample.a" \
  "$FF/lib/libavutil.a" \
  -sUSE_ZLIB=1 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sINITIAL_MEMORY=67108864 \
  -sNODERAWFS=1 \
  -sEXIT_RUNTIME=1 \
  -o "$OUT/sm_preview_wasm.js"

echo "wrote $OUT/sm_preview_wasm.js and $OUT/sm_preview_wasm.wasm"
