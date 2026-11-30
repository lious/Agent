#!/usr/bin/env bash
# Build the official whisper.cpp v1.9.6 tree (outside git) and the
# Linux studio-whisper-run path that loads an already-installed pack.
# Does not download model weights.
set -euo pipefail
PINNED_TAG="v1.9.6"
PINNED_SHA="96ec4d9823e9d0211944172da35f9f29134af990"
WHISPER_ROOT="${WHISPER_ROOT:-/workspace/toolchains/whisper.cpp}"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"

mkdir -p "$(dirname "$WHISPER_ROOT")"
if [ ! -d "$WHISPER_ROOT/.git" ]; then
  git clone --branch "$PINNED_TAG" --depth 1 https://github.com/ggml-org/whisper.cpp.git "$WHISPER_ROOT"
fi
cd "$WHISPER_ROOT"
HAVE_SHA="$(git rev-parse HEAD)"
if [ "$HAVE_SHA" != "$PINNED_SHA" ]; then
  echo "whisper.cpp HEAD $HAVE_SHA does not match pinned $PINNED_SHA" >&2
  exit 1
fi
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j"$(nproc)" --target whisper-cli

cmake -S "$REPO_ROOT/tools/spikes/asr" -B "$REPO_ROOT/tools/spikes/asr/build"   -DWHISPER_ROOT="$WHISPER_ROOT" -DWHISPER_BUILD="$WHISPER_ROOT/build"
cmake --build "$REPO_ROOT/tools/spikes/asr/build" -j"$(nproc)"
# Also install a copy next to the official libs for a stable default path.
cp -f "$REPO_ROOT/tools/spikes/asr/build/studio-whisper-run" "$WHISPER_ROOT/build/bin/studio-whisper-run"
echo "built $WHISPER_ROOT/build/bin/studio-whisper-run"
