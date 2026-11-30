#!/usr/bin/env bash
# Install the official Linux MobileSAM vit_t CPU runtime outside the
# git work tree. Does not re-download official mobile_sam.pt. Does not
# invent a CUDA, CoreML, or mobile success. Official ONNX export is
# documented as prompt-encoder + mask-decoder only; the image encoder
# is not treated as already exported, and this setup does not install
# that incomplete ONNX graph as the delivered run path.
set -euo pipefail

MOBILESAM_SHA="f706ad9c4eb7f219c00d9050e46328518ffb65d2"
PTH="${STUDIO_MOBILESAM_PTH:-/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt}"
PINNED_PTH_SHA="6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f"
SRC="${MOBILESAM_SRC:-/workspace/toolchains/mobilesam-src}"
PREFIX="${PREFIX:-/workspace/toolchains/mobilesam-runtime}"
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
  git clone https://github.com/ChaoningZhang/MobileSAM.git "$SRC"
fi
git -C "$SRC" fetch --all --tags
git -C "$SRC" checkout "$MOBILESAM_SHA"
if [ "$(git -C "$SRC" rev-parse HEAD)" != "$MOBILESAM_SHA" ]; then
  echo "MobileSAM HEAD does not match $MOBILESAM_SHA" >&2
  exit 1
fi

if [ ! -x "$PREFIX/bin/python" ]; then
  "$PY310" -m venv "$PREFIX"
fi
"$PREFIX/bin/python" -m pip install -U pip
"$PREFIX/bin/pip" install \
  'torch==2.3.1+cpu' 'torchvision==0.18.1+cpu' \
  --index-url https://download.pytorch.org/whl/cpu
"$PREFIX/bin/pip" install 'numpy==1.26.4' 'pillow==10.4.0' 'timm==0.9.16'

mkdir -p "$PREFIX/bin"
WRAPPER="$PREFIX/bin/studio-mobilesam-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_MOBILESAM_PYTHON:-$PREFIX/bin/python}"
SCRIPT="\${STUDIO_MOBILESAM_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/mobilesam/studio_mobilesam_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official mobilesam runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_mobilesam_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER"
echo "official MobileSAM CPU runner installed at $WRAPPER"
