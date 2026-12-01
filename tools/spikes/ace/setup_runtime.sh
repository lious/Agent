#!/usr/bin/env bash
# Install the official ACE-Music/ACE-Step-1.5 Linux CPU runtime (source
# revision ca1e85fe9430179831e6bc6be790c332190a3866, current official
# main at the time of Increment 4.67) outside the git work tree.
# 910a4dd82aa663925451d0b161a32d21d92ac297 is the recorded LICENSE
# update commit; this run path pins current official main because it
# contains the ACE-Step 1.5 turbo / 5Hz LM inference used here.
# Does not download acestep-1.5@1.0.0 weights (the already-installed
# official pack). Official CPU torch is used; CUDA wheels are not
# installed. This does not invent advertised GPU speed as an SLA.
set -euo pipefail

ACESTEP_SHA="ca1e85fe9430179831e6bc6be790c332190a3866"
ACESTEP_SRC="${ACESTEP_SRC:-/workspace/toolchains/acestep-src}"
ACESTEP_VENV="${ACESTEP_VENV:-/workspace/toolchains/acestep-runtime}"
PYTHON312="${PYTHON312:-/workspace/toolchains/uv-python/cpython-3.12.16-linux-x86_64-gnu/bin/python3.12}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

if [ ! -x "$PYTHON312" ]; then
  echo "MODEL_ABI_UNVERIFIED: official CPython 3.12 is missing at $PYTHON312" >&2
  exit 2
fi

if [ ! -d "$ACESTEP_SRC/.git" ]; then
  git clone https://github.com/ACE-Music/ACE-Step-1.5.git "$ACESTEP_SRC"
fi
git -C "$ACESTEP_SRC" fetch --all
git -C "$ACESTEP_SRC" checkout "$ACESTEP_SHA"
HAVE="$(git -C "$ACESTEP_SRC" rev-parse HEAD)"
if [ "$HAVE" != "$ACESTEP_SHA" ]; then
  echo "ACE-Step-1.5 HEAD $HAVE does not match pinned $ACESTEP_SHA" >&2
  exit 1
fi

export UV_LINK_MODE=copy
if [ ! -x "$ACESTEP_VENV/bin/python" ]; then
  uv venv "$ACESTEP_VENV" --python "$PYTHON312"
fi
uv pip install --python "$ACESTEP_VENV/bin/python" --index-url https://download.pytorch.org/whl/cpu \
  'torch==2.9.1+cpu' 'torchaudio==2.9.1+cpu'
uv pip install --python "$ACESTEP_VENV/bin/python" \
  'numpy' 'transformers==4.57.1' 'diffusers>=0.37.0' 'soundfile>=0.13.1' \
  'loguru>=0.7.3' 'einops>=0.8.1' 'accelerate>=1.12.0' 'scipy>=1.10.1' \
  'toml' 'safetensors' 'sentencepiece' 'protobuf' 'tqdm' 'pyyaml' \
  'huggingface_hub' 'tokenizers' 'vector-quantize-pytorch>=1.27.15' \
  'pywavelets>=1.9.0' 'pytorch-wavelets>=1.3.0' 'peft>=0.18.0' \
  'diskcache' 'python-dotenv' 'packaging'
uv pip install --python "$ACESTEP_VENV/bin/python" --no-deps -e "$ACESTEP_SRC"

WRAPPER="$ACESTEP_VENV/bin/studio-acestep-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_ACESTEP_PYTHON:-$ACESTEP_VENV/bin/python}"
SCRIPT="\${STUDIO_ACESTEP_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/ace/studio_acestep_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official acestep runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_acestep_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER" "$REPO_ROOT/tools/spikes/ace/studio-acestep-run"
echo "installed $WRAPPER"
