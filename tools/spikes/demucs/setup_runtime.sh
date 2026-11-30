#!/usr/bin/env bash
# Install the official facebookresearch/demucs v4.0.1 Linux runtime
# (source revision ef66d254cd6d558e207eeff2c4b8d053db2e77dd) and CPU
# torch outside the git work tree. Does not download model weights.
set -euo pipefail
PINNED_SHA="ef66d254cd6d558e207eeff2c4b8d053db2e77dd"
PINNED_TAG="v4.0.1"
DEMUCS_SRC="${DEMUCS_SRC:-/workspace/toolchains/demucs-src}"
DEMUCS_VENV="${DEMUCS_VENV:-/workspace/toolchains/demucs-runtime}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

python3 -m venv "$DEMUCS_VENV"
"$DEMUCS_VENV/bin/python" -m pip install --upgrade pip setuptools wheel
"$DEMUCS_VENV/bin/pip" install --index-url https://download.pytorch.org/whl/cpu \
  'torch==2.15.0+cpu' 'torchaudio==2.11.1+cpu'
"$DEMUCS_VENV/bin/pip" install \
  'numpy==2.5.5' 'einops==0.8.2' 'julius>=0.2.3' 'pyyaml' 'tqdm' \
  'omegaconf' 'dora-search>=0.1.12' 'openunmix'
if [ ! -d "$DEMUCS_SRC/.git" ]; then
  git clone --branch "$PINNED_TAG" https://github.com/facebookresearch/demucs.git "$DEMUCS_SRC"
fi
git -C "$DEMUCS_SRC" checkout "$PINNED_SHA"
HAVE_SHA="$(git -C "$DEMUCS_SRC" rev-parse HEAD)"
if [ "$HAVE_SHA" != "$PINNED_SHA" ]; then
  echo "demucs HEAD $HAVE_SHA does not match pinned $PINNED_SHA" >&2
  exit 1
fi
# lameenc is only used by official demucs.audio MP3 output, which this
# run path does not import. Install the official tree without that extra.
"$DEMUCS_VENV/bin/pip" install --no-deps "$DEMUCS_SRC"

WRAPPER="$DEMUCS_VENV/bin/studio-demucs-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_DEMUCS_PYTHON:-$DEMUCS_VENV/bin/python}"
SCRIPT="\${STUDIO_DEMUCS_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/demucs/studio_demucs_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official demucs runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_demucs_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER" "$REPO_ROOT/tools/spikes/demucs/studio-demucs-run"
echo "installed $WRAPPER"
