#!/usr/bin/env bash
# Install the official Linux LaMa big CPU runtime outside the git
# work tree. Does not re-download official big-lama.zip. Does not
# rename best.ckpt to last.ckpt. Does not invent a CUDA, CoreML, or
# mobile success. Official ONNX/CoreML conversion is not this run path.
set -euo pipefail

LAMA_SHA="786f5936b27fb3dacd2b1ad799e4de968ea697e7"
ZIP="${STUDIO_LAMA_ZIP:-/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip}"
PINNED_ZIP_SHA="f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6"
SRC="${LAMA_SRC:-/workspace/toolchains/lama-src}"
PREFIX="${PREFIX:-/workspace/toolchains/lama-runtime}"
PY310="${PY310:-/workspace/toolchains/uv-python/cpython-3.10-linux-x86_64-gnu/bin/python3.10}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

if [ ! -f "$ZIP" ]; then
  echo "MODEL_NOT_INSTALLED: official lama zip missing at $ZIP" >&2
  exit 2
fi
HAVE_SHA="$(sha256sum "$ZIP" | awk '{print $1}')"
if [ "$HAVE_SHA" != "$PINNED_ZIP_SHA" ]; then
  echo "MODEL_PACK_BAD_SIGNATURE: official lama zip digest mismatch" >&2
  exit 2
fi

if [ ! -x "$PY310" ]; then
  echo "MODEL_ABI_UNVERIFIED: official CPython 3.10 is missing at $PY310" >&2
  exit 2
fi
if [ ! -d "$SRC/.git" ]; then
  git clone https://github.com/advimman/lama.git "$SRC"
fi
git -C "$SRC" fetch --all --tags
git -C "$SRC" checkout --detach "$LAMA_SHA"
if [ "$(git -C "$SRC" rev-parse HEAD)" != "$LAMA_SHA" ]; then
  echo "LaMa HEAD does not match $LAMA_SHA" >&2
  exit 1
fi

if [ ! -x "$PREFIX/bin/python" ]; then
  "$PY310" -m venv "$PREFIX"
fi
"$PREFIX/bin/python" -m pip install -U pip
"$PREFIX/bin/pip" install \
  'torch==2.5.1+cpu' 'torchvision==0.20.1+cpu' \
  --index-url https://download.pytorch.org/whl/cpu
# Official saicinpainting.utils imports pytorch_lightning.seed_everything
# at module level; official spatial_transform imports kornia.geometry.
# Official training pins (Lightning 1.2.9 / kornia 0.5.0 / Python 3.6)
# are not used. This CPU inference runtime uses torch 2.5.1+cpu with
# compatible kornia and pytorch-lightning import support, without
# changing official FFCResNetGenerator source. Official best.ckpt is
# a Lightning checkpoint and is loaded with weights_only=False after
# digest verify.
"$PREFIX/bin/pip" install \
  'numpy<2' 'pillow==10.4.0' 'opencv-python-headless' 'pyyaml' \
  'kornia' 'pytorch-lightning' 'omegaconf'

mkdir -p "$PREFIX/bin"
WRAPPER="$PREFIX/bin/studio-lama-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_LAMA_PYTHON:-$PREFIX/bin/python}"
SCRIPT="\${STUDIO_LAMA_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/lama/studio_lama_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official lama runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_lama_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER"
echo "official LaMa CPU runner installed at $WRAPPER"
