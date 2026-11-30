#!/usr/bin/env bash
# Install the official Linux RealESRGAN_x4plus conversion and ncnn CPU
# runtime outside the git work tree. Does not re-download official
# RealESRGAN_x4plus.pth. Does not invent a Vulkan pass.
set -euo pipefail

REALESRGAN_SHA="fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea"
REALESRGAN_TAG="v0.3.0"
NCNN_SHA="7e36d25cb153092ba87a60530455c7376fedf452"
NCNN_TAG="20261020"
BASICSR_SHA="651835a1b9d38dbbdaf45750f56906be2364f01a"
BASICSR_TAG="v1.4.2"
PTH="${STUDIO_REALESRGAN_PTH:-/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/versions/1.0.0/RealESRGAN_x4plus.pth}"
PINNED_PTH_SHA="4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1"

REALE_SRC="${REALE_SRC:-/workspace/toolchains/realesrgan-src}"
NCNN_SRC="${NCNN_SRC:-/workspace/toolchains/ncnn-src}"
BASICSR_SRC="${BASICSR_SRC:-/workspace/toolchains/basicsr-src}"
PREFIX="${PREFIX:-/workspace/toolchains/realesrgan-runtime}"
NCNN_BUILD="${NCNN_BUILD:-/workspace/toolchains/ncnn-build}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

if [ ! -f "$PTH" ]; then
  echo "MODEL_NOT_INSTALLED: official pth missing at $PTH" >&2
  exit 2
fi
HAVE_PTH_SHA="$(sha256sum "$PTH" | awk '{print $1}')"
if [ "$HAVE_PTH_SHA" != "$PINNED_PTH_SHA" ]; then
  echo "MODEL_PACK_BAD_SIGNATURE: official pth digest mismatch" >&2
  exit 2
fi

if [ ! -d "$REALE_SRC/.git" ]; then
  git clone --branch "$REALESRGAN_TAG" https://github.com/xinntao/Real-ESRGAN.git "$REALE_SRC"
fi
git -C "$REALE_SRC" checkout "$REALESRGAN_SHA"
if [ "$(git -C "$REALE_SRC" rev-parse HEAD)" != "$REALESRGAN_SHA" ]; then
  echo "Real-ESRGAN HEAD does not match $REALESRGAN_SHA" >&2
  exit 1
fi

if [ ! -d "$NCNN_SRC/.git" ]; then
  git clone --branch "$NCNN_TAG" https://github.com/Tencent/ncnn.git "$NCNN_SRC"
fi
git -C "$NCNN_SRC" checkout "$NCNN_SHA"
if [ "$(git -C "$NCNN_SRC" rev-parse HEAD)" != "$NCNN_SHA" ]; then
  echo "ncnn HEAD does not match $NCNN_SHA" >&2
  exit 1
fi

if [ ! -d "$BASICSR_SRC/.git" ]; then
  git clone --branch "$BASICSR_TAG" https://github.com/XPixelGroup/BasicSR.git "$BASICSR_SRC"
fi
git -C "$BASICSR_SRC" checkout "$BASICSR_SHA"

mkdir -p "$NCNN_BUILD" "$PREFIX/bin" "$PREFIX/models"
if [ ! -f "$PREFIX/lib/libncnn.a" ]; then
  cmake -S "$NCNN_SRC" -B "$NCNN_BUILD" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DNCNN_VULKAN=OFF \
    -DNCNN_BUILD_TOOLS=ON \
    -DNCNN_BUILD_EXAMPLES=OFF \
    -DNCNN_BUILD_BENCHMARK=OFF \
    -DNCNN_PYTHON=OFF \
    -DNCNN_SHARED_LIB=OFF
  cmake --build "$NCNN_BUILD" -j"$(nproc)"
  cmake --install "$NCNN_BUILD"
fi

if [ ! -x "$PREFIX/bin/onnx2ncnn" ]; then
  # Official ncnn 20261020 leaves onnx2ncnn in tree but does not build
  # it by default (PR #6324). Build the official sources anyway, as
  # named by Real-ESRGAN docs/ncnn_conversion.md.
  ONNX_BUILD="${ONNX_BUILD:-/workspace/toolchains/ncnn-onnx2ncnn-build}"
  mkdir -p "$ONNX_BUILD"
  cp "$NCNN_SRC/tools/onnx/onnx.proto" "$NCNN_SRC/tools/onnx/onnx2ncnn.cpp" "$ONNX_BUILD/"
  ( cd "$ONNX_BUILD" && protoc --proto_path=. --cpp_out=. onnx.proto && \
    c++ -O2 -std=c++17 -I. onnx2ncnn.cpp onnx.pb.cc -lprotobuf -pthread -o "$PREFIX/bin/onnx2ncnn" )
fi

if [ ! -x "$PREFIX/venv/bin/python" ]; then
  python3 -m venv "$PREFIX/venv"
  "$PREFIX/venv/bin/python" -m pip install --upgrade pip setuptools wheel
  "$PREFIX/venv/bin/pip" install --index-url https://download.pytorch.org/whl/cpu 'torch==2.15.0+cpu'
  "$PREFIX/venv/bin/pip" install 'onnx==1.19.1' 'numpy==2.5.5'
fi

if [ ! -f "$PREFIX/models/conversion-report.json" ]; then
  "$PREFIX/venv/bin/python" "$REPO_ROOT/tools/spikes/realesrgan/convert_official.py" \
    --pth "$PTH" --out-dir "$PREFIX/models" \
    --realesrgan-src "$REALE_SRC" --basicsr-src "$BASICSR_SRC" \
    --tools-dir "$PREFIX/bin"
fi

c++ -O2 -std=c++17 -fopenmp -I"$PREFIX/include" \
  "$REPO_ROOT/tools/spikes/realesrgan/studio_realesrgan_infer.cpp" \
  "$PREFIX/lib/libncnn.a" -fopenmp -lpthread -ldl \
  -o "$PREFIX/bin/studio-realesrgan-infer"

WRAPPER="$PREFIX/bin/studio-realesrgan-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_REALESRGAN_PYTHON:-$PREFIX/venv/bin/python}"
SCRIPT="\${STUDIO_REALESRGAN_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/realesrgan/studio_realesrgan_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official realesrgan runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_realesrgan_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER" "$REPO_ROOT/tools/spikes/realesrgan/studio-realesrgan-run"
echo "installed $WRAPPER"
