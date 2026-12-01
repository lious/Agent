#!/usr/bin/env bash
# Install the official multimodal-art-projection/YuE Linux CPU runtime
# (source revision 1116bea76032bee5668e5f097294d082fa0b84f0, official
# yue2-infer 0.1.6 / official main observed at Increment 4.68/4.69)
# outside the git work tree. Does not download yue2-3b@1.0.0 weights
# (the already-installed official pack). Official CPU torch 2.10.0+cpu
# is used; CUDA wheels are not installed. Official YuE2 AR/NAR dtype
# is bfloat16 and official VAE dtype is float32. This is not a V-018
# pass and does not invent a listening median or a generic cover API.
set -euo pipefail

YUE2_SHA="1116bea76032bee5668e5f097294d082fa0b84f0"
YUE2_SRC="${YUE2_SRC:-/workspace/toolchains/yue2-src}"
YUE2_VENV="${YUE2_VENV:-/workspace/toolchains/yue2-runtime}"
PYTHON312="${PYTHON312:-/workspace/toolchains/uv-python/cpython-3.12.16-linux-x86_64-gnu/bin/python3.12}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

if [ ! -x "$PYTHON312" ]; then
  echo "MODEL_ABI_UNVERIFIED: official CPython 3.12 is missing at $PYTHON312" >&2
  exit 2
fi

if [ ! -d "$YUE2_SRC/.git" ]; then
  git clone https://github.com/multimodal-art-projection/YuE.git "$YUE2_SRC"
fi
git -C "$YUE2_SRC" fetch --all
git -C "$YUE2_SRC" checkout "$YUE2_SHA"
HAVE="$(git -C "$YUE2_SRC" rev-parse HEAD)"
if [ "$HAVE" != "$YUE2_SHA" ]; then
  echo "YuE HEAD $HAVE does not match pinned $YUE2_SHA" >&2
  exit 1
fi

export UV_LINK_MODE=copy
if [ ! -x "$YUE2_VENV/bin/python" ]; then
  uv venv "$YUE2_VENV" --python "$PYTHON312"
fi
uv pip install --python "$YUE2_VENV/bin/python" --index-url https://download.pytorch.org/whl/cpu \
  'torch==2.10.0+cpu'
uv pip install --python "$YUE2_VENV/bin/python" \
  'transformers==4.57.6' 'huggingface-hub==0.36.2' 'safetensors==0.7.0' \
  'tiktoken==0.12.0' 'numpy==2.2.6' 'soundfile==0.13.1' 'accelerate==1.13.0'
uv pip install --python "$YUE2_VENV/bin/python" --no-deps -e "$YUE2_SRC"

WRAPPER="$YUE2_VENV/bin/studio-yue2-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_YUE2_PYTHON:-$YUE2_VENV/bin/python}"
SCRIPT="\${STUDIO_YUE2_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/yue2/studio_yue2_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official yue2 runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_yue2_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER" "$REPO_ROOT/tools/spikes/yue2/studio-yue2-run"
echo "installed $WRAPPER"
