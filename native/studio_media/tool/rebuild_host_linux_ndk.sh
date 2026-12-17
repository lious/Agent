#!/usr/bin/env bash
# Rebuild libstudio_media.so for this worktree only (host Linux via Android NDK clang++).
# Does NOT overwrite /workspace/agent-media-native-peer/libstudio_media.so.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SRC="$ROOT/native/studio_media"
BUILD="$SRC/build"
NDK="${NDK:-/workspace/toolchains/android-sdk/ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64}"
FF="${FF:-$SRC/third_party/ffmpeg-7.1.1}"
PA="${PA:-$SRC/third_party/pulseaudio-17.0/src}"
NLOHMANN="${NLOHMANN:-/workspace/toolchains/llama-cpp-src/vendor}"
LIB=/usr/lib/x86_64-linux-gnu
NDKLIB="$NDK/lib/x86_64-unknown-linux-gnu"
CFG="$BUILD/cxx_config_override"
mkdir -p "$BUILD" "$CFG"
# Host libc++.so uses ABI namespace __1; NDK Android headers default to __ndk1.
sed 's/#define _LIBCPP_ABI_NAMESPACE __ndk1/#define _LIBCPP_ABI_NAMESPACE __1/' \
  "$NDK/sysroot/usr/include/c++/v1/__config_site" > "$CFG/__config_site"
export LD_LIBRARY_PATH="$NDKLIB:${LD_LIBRARY_PATH:-}"
"$NDK/bin/clang++" --target=x86_64-unknown-linux-gnu -std=c++20 -stdlib=libc++ -fPIC -shared -O2 \
  -Wall -Wextra -Wno-unused-parameter \
  -DSTUDIO_ENABLE_PULSE=1 \
  -I"$CFG" -I"$SRC/include" -I"$FF" -I"$PA" -I"$NLOHMANN" \
  -nostdinc++ -I"$NDK/sysroot/usr/include/c++/v1" \
  -L"$NDKLIB" \
  "$SRC/src/studio_media.cpp" \
  -o "$BUILD/libstudio_media.so" \
  -Wl,--version-script="$SRC/studio_media.map" \
  -Wl,-rpath,"$NDKLIB" -Wl,-rpath,/usr/lib/x86_64-linux-gnu \
  "$LIB/libavformat.so.61" "$LIB/libavcodec.so.61" "$LIB/libavutil.so.59" \
  "$LIB/libswscale.so.8" "$LIB/libswresample.so.5" "$LIB/libpulse.so.0" \
  -lc++ -lpthread -lm
echo "wrote $BUILD/libstudio_media.so"
