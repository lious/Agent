#!/usr/bin/env bash
# Official Increment 4.65 llama.cpp Linux CPU runtime setup.
# Builds official ggml-org/llama.cpp at tag b12886 outside the git work tree.
# Does not download or commit GGUF weights.
set -euo pipefail
SRC="${STUDIO_LLAMA_SRC:-/workspace/toolchains/llama-cpp-src}"
REPO="${STUDIO_LLAMA_REPO:-https://github.com/ggml-org/llama.cpp}"
TAG="${STUDIO_LLAMA_TAG:-b12886}"
PIN="${STUDIO_LLAMA_COMMIT:-1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c}"
if [ ! -d "$SRC/.git" ]; then
  git clone "$REPO" "$SRC"
fi
git -C "$SRC" fetch --tags origin
git -C "$SRC" checkout "$TAG"
HEAD="$(git -C "$SRC" rev-parse HEAD)"
if [ "$HEAD" != "$PIN" ]; then
  echo "MODEL_ABI_UNVERIFIED: llama.cpp HEAD $HEAD != pinned $PIN" >&2
  exit 2
fi
cmake -S "$SRC" -B "$SRC/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DGGML_CUDA=OFF \
  -DGGML_METAL=OFF \
  -DGGML_VULKAN=OFF \
  -DGGML_HIP=OFF \
  -DGGML_SYCL=OFF \
  -DLLAMA_CURL=OFF \
  -DBUILD_SHARED_LIBS=OFF \
  -DCMAKE_C_COMPILER="${CC:-clang}" \
  -DCMAKE_CXX_COMPILER="${CXX:-clang++}"
cmake --build "$SRC/build" --target llama-cli llama-server -j"$(nproc)"
mkdir -p /workspace/toolchains/llama-cpp-runtime/bin
install -m 0755 \
  "$(dirname "$0")/studio-qwen-run" \
  /workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run
echo "llama.cpp $TAG $HEAD ready (CPU only, MIT)"
