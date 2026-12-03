#!/usr/bin/env bash
# ffmpeg 3-scene test video -> local scene-cut runner -> Dart split planner.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH:-}"
PY="${STUDIO_P9_SCENE_PYTHON:-}"
if [[ -z "${PY}" ]]; then
  if [[ -x /workspace/venv-vision/bin/python ]]; then
    PY=/workspace/venv-vision/bin/python
  else
    PY=python3
  fi
fi
exec "${PY}" "${ROOT}/tools/local_scene/test_local_scene_e2e.py" "$@"
