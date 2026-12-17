#!/usr/bin/env bash
# Build modular studio_media.wasm (same studio_media.cpp, Pulse off) for web+node.
# Links FFmpeg-wasm with optional libx264 for sm_export.
# MEMFS host: studio_media_wasm_host.js (not NODERAWFS).
set -euo pipefail
WASM_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$WASM_DIR/../../.." && pwd)"
SRC="$ROOT/native/studio_media"
OUT="$WASM_DIR/build"
EMSDK="${EMSDK_ROOT:-/workspace/toolchains/emsdk}"
# Prefer x264-enabled FFmpeg prefix when present.
FF="${FFMPEG_WASM_PREFIX:-}"
if [[ -z "$FF" ]]; then
  if [[ -f /workspace/toolchains/ffmpeg-wasm-7.1.1-x264/lib/libavcodec.a ]]; then
    FF=/workspace/toolchains/ffmpeg-wasm-7.1.1-x264
  else
    FF=/workspace/toolchains/ffmpeg-wasm-7.1.1
  fi
fi
X264="${X264_WASM_PREFIX:-/workspace/toolchains/x264-wasm}"
NLOHMANN="${NLOHMANN_VENDOR:-/workspace/toolchains/llama-cpp-src/vendor}"

# shellcheck disable=SC1091
source "$EMSDK/emsdk_env.sh"
mkdir -p "$OUT"
echo "emcc $(emcc -dumpversion); ffmpeg=$FF"

emcc -O2 -I"$FF/include" -I"$SRC/third_party/ffmpeg-7.1.1" -std=c17 \
  -c "$SRC/third_party/ffmpeg-7.1.1/libavcodec/aom_film_grain.c" \
  -o "$OUT/aom_film_grain.o"

em++ -std=c++20 -O2 -fPIC -fexceptions \
  -I"$SRC/include" -I"$FF/include" -I"$NLOHMANN" \
  -c "$SRC/src/studio_media.cpp" -o "$OUT/studio_media.o"

LINK_X264=()
if [[ -f "$X264/lib/libx264.a" && -f "$FF/lib/libavcodec.a" ]]; then
  # Detect whether this FFmpeg build references libx264
  if /workspace/toolchains/emsdk/upstream/bin/llvm-nm "$FF/lib/libavcodec.a" 2>/dev/null | grep -q x264_encoder_encode; then
    LINK_X264=("$X264/lib/libx264.a")
    echo "linking libx264 (GPL) into wasm module — LICENSE.core untouched"
  fi
fi

em++ -O2 -fexceptions \
  "$OUT/studio_media.o" "$OUT/aom_film_grain.o" \
  "$FF/lib/libavformat.a" \
  "$FF/lib/libavcodec.a" \
  "$FF/lib/libswscale.a" \
  "$FF/lib/libswresample.a" \
  "$FF/lib/libavutil.a" \
  "${LINK_X264[@]}" \
  -sUSE_ZLIB=1 \
  -sMODULARIZE=1 \
  -sEXPORT_NAME=StudioMediaModule \
  -sENVIRONMENT=web,node \
  -sFORCE_FILESYSTEM=1 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sINITIAL_MEMORY=134217728 \
  -sEXPORTED_FUNCTIONS='["_sm_abi_version","_sm_create","_sm_close","_sm_cancel","_sm_cancel_epoch","_sm_capabilities","_sm_probe","_sm_preview","_sm_export","_sm_decode_audio","_sm_playback","_sm_string_free","_sm_live_owned_frames","_sm_rendered_video_frames","_sm_encoded_audio_samples","_malloc","_free"]' \
  -sEXPORTED_RUNTIME_METHODS='["ccall","cwrap","UTF8ToString","stringToUTF8","lengthBytesUTF8","HEAPU8","FS","getValue","setValue"]' \
  -sNO_EXIT_RUNTIME=1 \
  -o "$OUT/studio_media.js"

echo "wrote $OUT/studio_media.js $OUT/studio_media.wasm"
