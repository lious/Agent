#!/usr/bin/env bash
# Install the official FunAudioLLM/CosyVoice Linux CPU runtime (source
# revision 074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc) and official
# Matcha-TTS submodule (dd9105b34bf2be2230f4aa1e4769fb586a3c824e)
# outside the git work tree. Does not download CosyVoice2-0.5B weights
# (the already-installed official pack). Does not install CosyVoice-ttsfrd
# and does not treat ttsfrd as covered by CosyVoice Apache-2.0. Official
# default text normalizer is wetext 0.0.4. This is a CPU path; it does
# not invent a CUDA/GPU success.
set -euo pipefail

COSYVOICE_SHA="074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc"
MATCHA_SHA="dd9105b34bf2be2230f4aa1e4769fb586a3c824e"
COSYVOICE_SRC="${COSYVOICE_SRC:-/workspace/toolchains/cosyvoice-src}"
COSYVOICE_VENV="${COSYVOICE_VENV:-/workspace/toolchains/cosyvoice-runtime}"
PYTHON310="${PYTHON310:-/workspace/toolchains/uv-python/cpython-3.10-linux-x86_64-gnu/bin/python3.10}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

if [ ! -x "$PYTHON310" ]; then
  echo "MODEL_ABI_UNVERIFIED: official CPython 3.10 is missing at $PYTHON310" >&2
  exit 2
fi

if [ ! -d "$COSYVOICE_SRC/.git" ]; then
  git clone --recurse-submodules https://github.com/FunAudioLLM/CosyVoice.git "$COSYVOICE_SRC"
fi
git -C "$COSYVOICE_SRC" fetch --all
git -C "$COSYVOICE_SRC" checkout "$COSYVOICE_SHA"
git -C "$COSYVOICE_SRC" submodule update --init --recursive
HAVE="$(git -C "$COSYVOICE_SRC" rev-parse HEAD)"
if [ "$HAVE" != "$COSYVOICE_SHA" ]; then
  echo "CosyVoice HEAD $HAVE does not match pinned $COSYVOICE_SHA" >&2
  exit 1
fi
HAVE_MATCHA="$(git -C "$COSYVOICE_SRC/third_party/Matcha-TTS" rev-parse HEAD)"
if [ "$HAVE_MATCHA" != "$MATCHA_SHA" ]; then
  echo "Matcha-TTS HEAD $HAVE_MATCHA does not match pinned $MATCHA_SHA" >&2
  exit 1
fi

"$PYTHON310" -m venv "$COSYVOICE_VENV"
"$COSYVOICE_VENV/bin/python" -m pip install --upgrade pip wheel
"$COSYVOICE_VENV/bin/pip" install 'setuptools==70.3.0'
"$COSYVOICE_VENV/bin/pip" install --index-url https://download.pytorch.org/whl/cpu \
  'torch==2.3.1+cpu' 'torchaudio==2.3.1+cpu'
"$COSYVOICE_VENV/bin/pip" install \
  'numpy==1.26.4' 'onnxruntime==1.18.0' 'transformers==4.51.3' \
  'wetext==0.0.4' 'inflect==7.3.1' 'librosa==0.10.2' 'soundfile==0.12.1' \
  'omegaconf==2.3.0' 'protobuf==4.25' \
  'tiktoken' 'einops' 'safetensors' 'sentencepiece' \
  'PyYAML' 'tqdm' 'typeguard' 'hydra-core==1.3.2' 'diffusers==0.29.0' \
  'x-transformers==2.11.24' 'conformer==0.3.2' \
  'lightning==2.2.4' 'matplotlib==3.7.5' 'rich==13.7.1' 'gdown==5.1.0' 'wget==3.2'
# Official openai-whisper==20231117 is used only for log_mel_spectrogram.
# Isolated builds pull a setuptools that dropped pkg_resources, so this
# pin is installed without build isolation.
"$COSYVOICE_VENV/bin/pip" install --no-build-isolation 'openai-whisper==20231117'

if "$COSYVOICE_VENV/bin/python" -c 'import ttsfrd' 2>/dev/null; then
  echo "ttsfrd must not be installed on this official path" >&2
  exit 1
fi


# Official wetext 0.0.4 FST assets (pengzhendong/wetext). These are
# runtime assets, not a second Studio pack id, and are not
# CosyVoice-ttsfrd. Inference must use this local pin and must not
# call ModelScope.
WETEXT_SHA="887eec2274a4502b9252185d0e6ee4614687c475"
WETEXT_SRC="${WETEXT_SRC:-$COSYVOICE_VENV/assets/wetext-src}"
WETEXT_ASSETS="${WETEXT_ASSETS:-$COSYVOICE_VENV/assets/wetext}"
GIT_LFS="${GIT_LFS:-/workspace/toolchains/git-lfs/git-lfs}"
if [ ! -x "$GIT_LFS" ]; then
  echo "MODEL_ABI_UNVERIFIED: git-lfs is missing at $GIT_LFS" >&2
  exit 2
fi
if [ ! -d "$WETEXT_SRC/.git" ]; then
  git clone https://www.modelscope.cn/pengzhendong/wetext.git "$WETEXT_SRC"
fi
git -C "$WETEXT_SRC" fetch --all
git -C "$WETEXT_SRC" checkout "$WETEXT_SHA"
HAVE_WETEXT="$(git -C "$WETEXT_SRC" rev-parse HEAD)"
if [ "$HAVE_WETEXT" != "$WETEXT_SHA" ]; then
  echo "wetext HEAD $HAVE_WETEXT does not match pinned $WETEXT_SHA" >&2
  exit 1
fi
export PATH="$(dirname "$GIT_LFS"):$PATH"
git -C "$WETEXT_SRC" lfs install --local
git -C "$WETEXT_SRC" lfs pull -I "en/tn/*.fst,zh/tn/*.fst"
mkdir -p "$WETEXT_ASSETS/en/tn" "$WETEXT_ASSETS/zh/tn"
for rel in en/tn/tagger.fst en/tn/verbalizer.fst zh/tn/tagger.fst zh/tn/verbalizer.fst; do
  cp -a "$WETEXT_SRC/$rel" "$WETEXT_ASSETS/$rel"
done

WRAPPER="$COSYVOICE_VENV/bin/studio-cosyvoice-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_COSYVOICE_PYTHON:-$COSYVOICE_VENV/bin/python}"
SCRIPT="\${STUDIO_COSYVOICE_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/cosyvoice/studio_cosyvoice_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official cosyvoice runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_cosyvoice_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER" "$REPO_ROOT/tools/spikes/cosyvoice/studio-cosyvoice-run"
echo "installed $WRAPPER"
