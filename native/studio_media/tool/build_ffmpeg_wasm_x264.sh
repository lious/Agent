#!/usr/bin/env bash
# FFmpeg 7.1.1 for wasm WITH libx264 (GPL). Does not modify LICENSE.core.
# Requires /workspace/toolchains/x264-wasm from a prior x264 emscripten build.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SRC="$ROOT/native/studio_media/third_party/ffmpeg-7.1.1"
EMSDK="${EMSDK_ROOT:-/workspace/toolchains/emsdk}"
PREFIX="${FFMPEG_WASM_PREFIX:-/workspace/toolchains/ffmpeg-wasm-7.1.1-x264}"
BUILD="${FFMPEG_WASM_BUILD:-/workspace/rgba128-delete-work/studio-media-wasm/ffmpeg-x264-build}"
X264="${X264_WASM_PREFIX:-/workspace/toolchains/x264-wasm}"
# shellcheck disable=SC1091
source "$EMSDK/emsdk_env.sh"
WRAPPER="${BUILD}/../pkg-config-x264.sh"
mkdir -p "$BUILD" "$PREFIX" "$(dirname "$WRAPPER")"
cat > "$WRAPPER" <<EOF
#!/bin/sh
export PKG_CONFIG_PATH="$X264/lib/pkgconfig\${PKG_CONFIG_PATH:+:\$PKG_CONFIG_PATH}"
exec pkg-config "\$@"
EOF
chmod +x "$WRAPPER"
cd "$BUILD"
if [[ ! -f config.mak ]]; then
  emconfigure "$SRC/configure" \
    --prefix="$PREFIX" \
    --target-os=none --arch=x86_32 --cpu=generic --enable-cross-compile \
    --pkg-config="$WRAPPER" \
    --disable-x86asm --disable-inline-asm --disable-stripping \
    --disable-programs --disable-doc --disable-debug \
    --disable-runtime-cpudetect --disable-autodetect --disable-network \
    --disable-pthreads --disable-w32threads --disable-os2threads \
    --disable-everything --enable-gpl --enable-libx264 \
    --enable-avcodec --enable-avformat --enable-avutil --enable-swscale --enable-swresample \
    --enable-demuxer=mov,mp4,m4a,image2 --enable-muxer=mp4,null \
    --enable-decoder=h264,aac,pcm_f32le,pcm_s16le,rawvideo,mjpeg \
    --enable-encoder=libx264,aac,rawvideo --enable-parser=h264,aac \
    --enable-protocol=file --enable-bsf=h264_mp4toannexb,aac_adtstoasc \
    --enable-filter=aresample,aformat,anull,null,scale,format \
    --extra-cflags="-O2 -sUSE_ZLIB=1 -I$X264/include" \
    --extra-ldflags="-sUSE_ZLIB=1 -L$X264/lib" \
    --nm=emnm --ar=emar --ranlib=emranlib --cc=emcc --cxx=em++
fi
emmake make -j"$(nproc)"
emmake make install
cp config.h config_components.h "$PREFIX/include/"
echo "installed $PREFIX (GPL/libx264; LICENSE.core unchanged)"
