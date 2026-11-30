#!/usr/bin/env bash
# Install the official Linux BiRefNet general CPU runtime outside the
# git work tree. Does not re-download official model.safetensors.
# Does not invent a CUDA, CoreML, or mobile success. Does not use
# trust_remote_code or transformers from_pretrained. Official ONNX
# conversions are not this run path.
set -euo pipefail

BIREFNET_SHA="847fd9c325820b8b1649306d9f5afe0daf937f39"
WEIGHT="${STUDIO_BIREFNET_WEIGHT:-/workspace/studio-model-packs/birefnet-general@1.0.0/versions/1.0.0/model.safetensors}"
PINNED_WEIGHT_SHA="9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154"
SRC="${BIREFNET_SRC:-/workspace/toolchains/birefnet-src}"
PREFIX="${PREFIX:-/workspace/toolchains/birefnet-runtime}"
PY310="${PY310:-/workspace/toolchains/uv-python/cpython-3.10-linux-x86_64-gnu/bin/python3.10}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

if [ ! -f "$WEIGHT" ]; then
  echo "MODEL_NOT_INSTALLED: official safetensors missing at $WEIGHT" >&2
  exit 2
fi
HAVE_SHA="$(sha256sum "$WEIGHT" | awk '{print $1}')"
if [ "$HAVE_SHA" != "$PINNED_WEIGHT_SHA" ]; then
  echo "MODEL_PACK_BAD_SIGNATURE: official safetensors digest mismatch" >&2
  exit 2
fi

if [ ! -x "$PY310" ]; then
  echo "MODEL_ABI_UNVERIFIED: official CPython 3.10 is missing at $PY310" >&2
  exit 2
fi
if [ ! -d "$SRC/.git" ]; then
  git clone https://github.com/ZhengPeng7/BiRefNet.git "$SRC"
fi
git -C "$SRC" fetch --all --tags
git -C "$SRC" checkout "$BIREFNET_SHA"
if [ "$(git -C "$SRC" rev-parse HEAD)" != "$BIREFNET_SHA" ]; then
  echo "BiRefNet HEAD does not match $BIREFNET_SHA" >&2
  exit 1
fi

if [ ! -x "$PREFIX/bin/python" ]; then
  "$PY310" -m venv "$PREFIX"
fi
"$PREFIX/bin/python" -m pip install -U pip
"$PREFIX/bin/pip" install \
  'torch==2.5.1+cpu' 'torchvision==0.20.1+cpu' \
  --index-url https://download.pytorch.org/whl/cpu
"$PREFIX/bin/pip" install \
  'numpy<2' 'pillow==10.4.0' 'opencv-python-headless' \
  'timm' 'kornia' 'einops' 'safetensors' 'scipy' 'scikit-image'

mkdir -p "$PREFIX/bin"
WRAPPER="$PREFIX/bin/studio-birefnet-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_BIREFNET_PYTHON:-$PREFIX/bin/python}"
SCRIPT="\${STUDIO_BIREFNET_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/birefnet/studio_birefnet_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official birefnet runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_birefnet_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER"
echo "official BiRefNet CPU runner installed at $WRAPPER"
