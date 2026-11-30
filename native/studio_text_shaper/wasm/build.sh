#!/bin/sh
set -eu

# I-010 C.6: compile the existing studio_ot_shape contract plus a
# pinned FreeType / HarfBuzz / FriBidi stack to wasm32-unknown-emscripten.
# Does not vendor those sources into git and does not modify LICENSE.core.

cd "$(dirname "$0")"
WASM_DIR=$(pwd)
REPO_ROOT=$(CDPATH= cd "$WASM_DIR/../../.." && pwd)
DEPS=${STUDIO_WASM_DEPS:-"$WASM_DIR/deps"}
PREFIX="$DEPS/prefix-wasm32"
OUT="$WASM_DIR/build"
PINNED="$WASM_DIR/pinned-sources.txt"
NPROC=$(nproc 2>/dev/null || echo 2)

if ! command -v emcc >/dev/null 2>&1; then
  echo "emcc not found; install emscripten (verified with 3.1.69)" >&2
  exit 1
fi
if ! command -v cmake >/dev/null 2>&1; then
  echo "cmake not found" >&2
  exit 1
fi
if ! command -v meson >/dev/null 2>&1; then
  echo "meson not found" >&2
  exit 1
fi

mkdir -p "$DEPS" "$OUT"

need() {
  # name archive sha256 url...
  echo "$1"
}

download_one() {
  archive=$1
  sha=$2
  shift 2
  dest="$DEPS/$archive"
  if [ -f "$dest" ]; then
    got=$(sha256sum "$dest" | awk '{print $1}')
    if [ "$got" = "$sha" ]; then
      return 0
    fi
    echo "hash mismatch for $dest, re-downloading" >&2
    rm -f "$dest"
  fi
  tmp="$dest.partial"
  ok=0
  for url in "$@"; do
    echo "GET $url"
    if command -v wget >/dev/null 2>&1; then
      if wget -q -O "$tmp" "$url"; then
        ok=1
        break
      fi
    elif command -v curl >/dev/null 2>&1; then
      if curl -fsSL -o "$tmp" "$url"; then
        ok=1
        break
      fi
    else
      echo "need wget or curl to fetch $archive" >&2
      exit 1
    fi
  done
  if [ "$ok" -ne 1 ] || [ ! -f "$tmp" ]; then
    echo "failed to download $archive" >&2
    exit 1
  fi
  got=$(sha256sum "$tmp" | awk '{print $1}')
  if [ "$got" != "$sha" ]; then
    echo "SHA-256 mismatch for $archive: got $got want $sha" >&2
    exit 1
  fi
  mv "$tmp" "$dest"
}

# Parse pinned-sources.txt
FT_SHA=0550350666d427c74daeb85d5ac7bb353acba5f76956395995311a9c6f063289
HB_SHA=620e3468faec2ea8685d32c46a58469b850ef63040b3565cde05959825b48227
FB_SHA=1b1cde5b235d40479e91be2f0e88a309e3214c8ab470ec8a2744d82a5a9ea05c

download_one freetype-2.13.3.tar.xz "$FT_SHA" \
  "https://download.savannah.gnu.org/releases/freetype/freetype-2.13.3.tar.xz" \
  "https://sourceforge.net/projects/freetype/files/freetype2/2.13.3/freetype-2.13.3.tar.xz/download"

download_one harfbuzz-10.2.0.tar.xz "$HB_SHA" \
  "https://github.com/harfbuzz/harfbuzz/releases/download/10.2.0/harfbuzz-10.2.0.tar.xz"

download_one fribidi-1.0.16.tar.xz "$FB_SHA" \
  "https://github.com/fribidi/fribidi/releases/download/v1.0.16/fribidi-1.0.16.tar.xz"

extract_if_needed() {
  name=$1
  if [ ! -d "$DEPS/$name" ]; then
    tar -xf "$DEPS/$name.tar.xz" -C "$DEPS"
  fi
}

extract_if_needed freetype-2.13.3
extract_if_needed harfbuzz-10.2.0
extract_if_needed fribidi-1.0.16

SRC_FT="$DEPS/freetype-2.13.3"
SRC_HB="$DEPS/harfbuzz-10.2.0"
SRC_FB="$DEPS/fribidi-1.0.16"

if [ ! -f "$PREFIX/lib/libfreetype.a" ]; then
  echo "==> FreeType 2.13.3 (emscripten static)"
  rm -rf "$DEPS/build-freetype"
  mkdir -p "$DEPS/build-freetype"
  cd "$DEPS/build-freetype"
  emcmake cmake "$SRC_FT" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DBUILD_SHARED_LIBS=OFF \
    -DFT_DISABLE_ZLIB=ON \
    -DFT_DISABLE_BZIP2=ON \
    -DFT_DISABLE_PNG=ON \
    -DFT_DISABLE_HARFBUZZ=ON \
    -DFT_DISABLE_BROTLI=ON
  emmake cmake --build . --target install -j"$NPROC"
  cd "$WASM_DIR"
fi

if [ ! -f "$PREFIX/lib/libfribidi.a" ]; then
  echo "==> FriBidi 1.0.16 (emscripten static)"
  rm -rf "$DEPS/build-fribidi"
  cat > "$DEPS/emscripten-cross.ini" << 'CROSS'
[binaries]
c = 'emcc'
cpp = 'em++'
ar = 'emar'
ranlib = 'emranlib'
pkg-config = 'pkg-config'
exe_wrapper = 'node'

[host_machine]
system = 'emscripten'
cpu_family = 'wasm32'
cpu = 'wasm32'
endian = 'little'

[built-in options]
default_library = 'static'
CROSS
  meson setup "$DEPS/build-fribidi" "$SRC_FB" \
    --prefix="$PREFIX" \
    --cross-file="$DEPS/emscripten-cross.ini" \
    --buildtype=release \
    -Ddocs=false \
    -Dtests=false \
    -Dbin=false
  meson compile -C "$DEPS/build-fribidi" -j "$NPROC"
  meson install -C "$DEPS/build-fribidi"
fi

if [ ! -f "$PREFIX/lib/libharfbuzz.a" ]; then
  echo "==> HarfBuzz 10.2.0 unity + hb-ft (emscripten static)"
  rm -rf "$DEPS/build-harfbuzz"
  mkdir -p "$DEPS/build-harfbuzz"
  cd "$DEPS/build-harfbuzz"
  FT_CFLAGS="-I$PREFIX/include/freetype2 -I$PREFIX/include"
  em++ -O2 -std=c++11 -fno-exceptions -fno-rtti \
    -DHAVE_FREETYPE=1 -DHAVE_FT_GET_VAR_BLEND_COORDINATES=1 \
    $FT_CFLAGS -I"$SRC_HB/src" \
    -c "$SRC_HB/src/harfbuzz.cc" -o harfbuzz.o
  em++ -O2 -std=c++11 -fno-exceptions -fno-rtti \
    -DHAVE_FREETYPE=1 -DHAVE_FT_GET_VAR_BLEND_COORDINATES=1 \
    $FT_CFLAGS -I"$SRC_HB/src" \
    -c "$SRC_HB/src/hb-ft.cc" -o hb-ft.o
  emar rcs libharfbuzz.a harfbuzz.o hb-ft.o
  mkdir -p "$PREFIX/lib" "$PREFIX/include/harfbuzz"
  cp libharfbuzz.a "$PREFIX/lib/"
  for h in hb.h hb-blob.h hb-buffer.h hb-common.h hb-deprecated.h \
           hb-draw.h hb-face.h hb-font.h hb-map.h hb-ot.h hb-ot-color.h \
           hb-ot-deprecated.h hb-ot-font.h hb-ot-layout.h hb-ot-math.h \
           hb-ot-meta.h hb-ot-metrics.h hb-ot-name.h hb-ot-shape.h \
           hb-ot-var.h hb-paint.h hb-set.h hb-shape.h hb-shape-plan.h \
           hb-style.h hb-unicode.h hb-version.h hb-ft.h; do
    if [ -f "$SRC_HB/src/$h" ]; then
      cp "$SRC_HB/src/$h" "$PREFIX/include/harfbuzz/"
    fi
  done
  cd "$WASM_DIR"
fi

echo "==> link studio_text_shaper.wasm"
emcc -O2 \
  -I"$REPO_ROOT/native/studio_text_shaper/include" \
  -I"$PREFIX/include" \
  -I"$PREFIX/include/freetype2" \
  -I"$PREFIX/include/harfbuzz" \
  -I"$PREFIX/include/fribidi" \
  "$REPO_ROOT/native/studio_text_shaper/src/studio_ot_shape.c" \
  "$WASM_DIR/studio_ot_wasm_bridge.c" \
  "$PREFIX/lib/libfreetype.a" \
  "$PREFIX/lib/libharfbuzz.a" \
  "$PREFIX/lib/libfribidi.a" \
  -s MODULARIZE=1 \
  -s EXPORT_NAME=StudioTextShaperModule \
  -s EXPORTED_FUNCTIONS='["_studio_ot_shape","_studio_ot_result_free","_studio_ot_shape_json","_studio_ot_string_free","_malloc","_free"]' \
  -s EXPORTED_RUNTIME_METHODS='["ccall","cwrap","UTF8ToString","stringToUTF8","HEAPU8","HEAP32","HEAPU32","getValue","setValue","lengthBytesUTF8"]' \
  -s ALLOW_MEMORY_GROWTH=1 \
  -s ENVIRONMENT=web,node \
  -s FILESYSTEM=0 \
  -o "$OUT/studio_text_shaper.js"

emcc -v >/tmp/studio-ot-wasm-emcc.ver 2>&1 || true
python3 - << PY
import json, pathlib, subprocess, hashlib, os
out = pathlib.Path("$OUT")
wasm = (out / "studio_text_shaper.wasm").read_bytes()
js = (out / "studio_text_shaper.js").read_bytes()
ver = {
  "freetype": "2.13.3",
  "harfbuzz": "10.2.0",
  "fribidi": "1.0.16",
  "engineId": "freetype/2.13.3 harfbuzz/10.2.0 fribidi/1.0.16 wasm32",
  "emscripten": subprocess.check_output(["emcc","-dumpversion"], text=True).strip(),
  "wasmSha256": hashlib.sha256(wasm).hexdigest(),
  "jsSha256": hashlib.sha256(js).hexdigest(),
  "wasmBytes": len(wasm),
  "target": "wasm32-unknown-emscripten",
}
(out / "versions.json").write_text(json.dumps(ver, indent=2) + "\n")
print("built", out / "studio_text_shaper.wasm", "sha256", ver["wasmSha256"])
PY
