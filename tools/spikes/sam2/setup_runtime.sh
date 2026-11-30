#!/usr/bin/env bash
# Install the official Linux SAM 2.1 Hiera Tiny CPU runtime outside the
# git work tree. Does not re-download official sam2.1_hiera_tiny.pt.
# Does not invent a CUDA, CoreML, or mobile success. Does not pin or
# load SAM 2.0 sam2_hiera_tiny.pt, mix 2.0/2.1, or invent a SAM 3 pack.
# Official CUDA kernels are not built (SAM2_BUILD_CUDA=0). This is not
# an ONNX/CoreML conversion route; the delivered path is official
# PyTorch CPU video memory propagation.
set -euo pipefail

SAM2_SHA="2b90b9f5ceec907a1c18123530e92e794ad901a4"
PTH="${STUDIO_SAM21_PTH:-/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt}"
PINNED_PTH_SHA="7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69"
SRC="${SAM2_SRC:-/workspace/toolchains/sam2-src}"
PREFIX="${PREFIX:-/workspace/toolchains/sam2-runtime}"
PY310="${PY310:-/workspace/toolchains/uv-python/cpython-3.10-linux-x86_64-gnu/bin/python3.10}"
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

if [ ! -x "$PY310" ]; then
  echo "MODEL_ABI_UNVERIFIED: official CPython 3.10 is missing at $PY310" >&2
  exit 2
fi
if [ ! -d "$SRC/.git" ]; then
  git clone https://github.com/facebookresearch/sam2.git "$SRC"
fi
git -C "$SRC" fetch --all --tags
git -C "$SRC" checkout "$SAM2_SHA"
if [ "$(git -C "$SRC" rev-parse HEAD)" != "$SAM2_SHA" ]; then
  echo "facebookresearch/sam2 HEAD does not match $SAM2_SHA" >&2
  exit 1
fi

if [ ! -x "$PREFIX/bin/python" ]; then
  "$PY310" -m venv "$PREFIX"
fi
"$PREFIX/bin/python" -m pip install -U pip
"$PREFIX/bin/pip" install \
  'torch==2.5.1+cpu' 'torchvision==0.20.1+cpu' \
  --index-url https://download.pytorch.org/whl/cpu
# Official minimum from s6b / setup.py. Do not build CUDA extensions
# on this CPU host.
export SAM2_BUILD_CUDA=0
export SAM2_BUILD_ALLOW_ERRORS=1
"$PREFIX/bin/pip" install -e "$SRC"

mkdir -p "$PREFIX/bin"
WRAPPER="$PREFIX/bin/studio-sam21-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_SAM21_PYTHON:-$PREFIX/bin/python}"
SCRIPT="\${STUDIO_SAM21_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/sam2/studio_sam21_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official sam2 runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_sam21_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER"
echo "official SAM 2.1 Hiera Tiny CPU runner installed at $WRAPPER"
