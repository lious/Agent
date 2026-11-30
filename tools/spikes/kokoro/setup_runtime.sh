#!/usr/bin/env bash
# Install the official hexgrad/kokoro 0.9.4 Linux runtime (source revision
# dfb907a02bba8152ca444717ca5d78747ccb4bec) and official hexgrad/misaki
# 0.9.4 G2P (source revision fba1236595f2d2bf21d414ba6e57d25256afada3)
# outside the git work tree. Does not download kokoro-v1_0.pth (the
# already-installed official pack). Official pretrained voice tensors
# and config.json come from hexgrad/Kokoro-82M and are runtime assets,
# not a second Studio pack id. espeak-ng is the system Debian package
# (GPL-3); this script does not copy espeak-ng-data into the Studio
# pack or the git work tree and does not relicense it as Apache-2.0.
set -euo pipefail

KOKORO_SHA="dfb907a02bba8152ca444717ca5d78747ccb4bec"
MISAKI_SHA="fba1236595f2d2bf21d414ba6e57d25256afada3"
KOKORO_SRC="${KOKORO_SRC:-/workspace/toolchains/kokoro-src}"
MISAKI_SRC="${MISAKI_SRC:-/workspace/toolchains/misaki-src}"
KOKORO_VENV="${KOKORO_VENV:-/workspace/toolchains/kokoro-runtime}"
ASSETS="${KOKORO_ASSETS:-$KOKORO_VENV/assets}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

CONFIG_URL="https://huggingface.co/hexgrad/Kokoro-82M/raw/main/config.json"
CONFIG_SHA="5abb01e2403b072bf03d04fde160443e209d7a0dad49a423be15196b9b43c17f"
CONFIG_SIZE=2351

# Official pretrained voice tensors (hexgrad/Kokoro-82M voices/*.pt).
# Digests are the official Hugging Face LFS / X-Linked-ETag SHA-256
# values, which match the VOICES.md prefixes.
AF_HEART_URL="https://huggingface.co/hexgrad/Kokoro-82M/resolve/main/voices/af_heart.pt"
AF_HEART_SHA="0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff"
AF_HEART_SIZE=523425
ZF_XIAOXIAO_URL="https://huggingface.co/hexgrad/Kokoro-82M/resolve/main/voices/zf_xiaoxiao.pt"
ZF_XIAOXIAO_SHA="cfaf6f2ded1ee56f1ff94fcd2b0e6cdf32e5b794bdc05b44e7439d44aef5887c"
ZF_XIAOXIAO_SIZE=523440

sha256_file() {
  python3 -c 'import hashlib,sys; p=sys.argv[1]; h=hashlib.sha256();
f=open(p,"rb");
[h.update(c) for c in iter(lambda:f.read(1024*1024), b"")];
print(h.hexdigest())' "$1"
}

fetch_pin() {
  local url="$1" dest="$2" expect_sha="$3" expect_size="$4"
  if [ -f "$dest" ]; then
    local have_size have_sha
    have_size="$(wc -c < "$dest" | tr -d ' ')"
    have_sha="$(sha256_file "$dest")"
    if [ "$have_size" = "$expect_size" ] && [ "$have_sha" = "$expect_sha" ]; then
      echo "already present $dest"
      return 0
    fi
    echo "replacing mismatched $dest (size=$have_size sha=$have_sha)" >&2
    rm -f "$dest"
  fi
  curl -sSL --fail -o "$dest" "$url"
  local got_size got_sha
  got_size="$(wc -c < "$dest" | tr -d ' ')"
  got_sha="$(sha256_file "$dest")"
  if [ "$got_size" != "$expect_size" ] || [ "$got_sha" != "$expect_sha" ]; then
    echo "pin mismatch for $dest: size=$got_size expected=$expect_size sha=$got_sha expected=$expect_sha" >&2
    exit 1
  fi
  echo "fetched $dest"
}

python3 -m venv "$KOKORO_VENV"
"$KOKORO_VENV/bin/python" -m pip install --upgrade pip setuptools wheel
"$KOKORO_VENV/bin/pip" install --index-url https://download.pytorch.org/whl/cpu \
  'torch==2.15.0+cpu'

# Official frontend / inference dependencies. espeakng-loader is a
# toolchain Python helper; this run path still points the official
# Misaki EspeakFallback at the system Debian espeak-ng library and
# data (GPL-3) instead of copying espeak-ng-data into the Studio pack.
"$KOKORO_VENV/bin/pip" install \
  'numpy==2.5.5' 'loguru' 'huggingface_hub' 'transformers' \
  'addict' 'regex' 'num2words' 'spacy' 'phonemizer-fork' 'espeakng-loader' \
  'jieba' 'ordered-set' 'pypinyin' 'cn2an' 'pypinyin-dict'

if [ ! -d "$MISAKI_SRC/.git" ]; then
  git clone https://github.com/hexgrad/misaki.git "$MISAKI_SRC"
fi
git -C "$MISAKI_SRC" fetch --all
git -C "$MISAKI_SRC" checkout "$MISAKI_SHA"
HAVE_MISAKI="$(git -C "$MISAKI_SRC" rev-parse HEAD)"
if [ "$HAVE_MISAKI" != "$MISAKI_SHA" ]; then
  echo "misaki HEAD $HAVE_MISAKI does not match pinned $MISAKI_SHA" >&2
  exit 1
fi
"$KOKORO_VENV/bin/pip" install --no-deps "$MISAKI_SRC"

if [ ! -d "$KOKORO_SRC/.git" ]; then
  git clone https://github.com/hexgrad/kokoro.git "$KOKORO_SRC"
fi
git -C "$KOKORO_SRC" fetch --all
git -C "$KOKORO_SRC" checkout "$KOKORO_SHA"
HAVE_KOKORO="$(git -C "$KOKORO_SRC" rev-parse HEAD)"
if [ "$HAVE_KOKORO" != "$KOKORO_SHA" ]; then
  echo "kokoro HEAD $HAVE_KOKORO does not match pinned $KOKORO_SHA" >&2
  exit 1
fi
"$KOKORO_VENV/bin/pip" install --no-deps "$KOKORO_SRC"

# Official spaCy English tokenizer/tagger used by misaki en.G2P when
# trf=False. Download happens only at setup, never during inference.
"$KOKORO_VENV/bin/python" -m spacy download en_core_web_sm

mkdir -p "$ASSETS/voices"
fetch_pin "$CONFIG_URL" "$ASSETS/config.json" "$CONFIG_SHA" "$CONFIG_SIZE"
fetch_pin "$AF_HEART_URL" "$ASSETS/voices/af_heart.pt" "$AF_HEART_SHA" "$AF_HEART_SIZE"
fetch_pin "$ZF_XIAOXIAO_URL" "$ASSETS/voices/zf_xiaoxiao.pt" "$ZF_XIAOXIAO_SHA" "$ZF_XIAOXIAO_SIZE"

WRAPPER="$KOKORO_VENV/bin/studio-kokoro-run"
cat > "$WRAPPER" << WRAP
#!/usr/bin/env bash
set -euo pipefail
PYTHON="\${STUDIO_KOKORO_PYTHON:-$KOKORO_VENV/bin/python}"
SCRIPT="\${STUDIO_KOKORO_RUN_SCRIPT:-$REPO_ROOT/tools/spikes/kokoro/studio_kokoro_run.py}"
if [ ! -x "\$PYTHON" ]; then
  echo "MODEL_ABI_UNVERIFIED: official kokoro runtime python is missing at \$PYTHON" >&2
  exit 2
fi
if [ ! -f "\$SCRIPT" ]; then
  echo "MODEL_ABI_UNVERIFIED: official studio_kokoro_run.py is missing at \$SCRIPT" >&2
  exit 2
fi
exec "\$PYTHON" "\$SCRIPT" "\$@"
WRAP
chmod +x "$WRAPPER" "$REPO_ROOT/tools/spikes/kokoro/studio-kokoro-run"
echo "installed $WRAPPER"
