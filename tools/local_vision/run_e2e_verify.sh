#!/usr/bin/env bash
# ffmpeg test video -> local open-source vision runner -> AutoReframePlanner.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH:-}"
PY="${STUDIO_P7_VISION_PYTHON:-}"
if [[ -z "${PY}" ]]; then
  if [[ -x /workspace/venv-vision/bin/python ]]; then
    PY=/workspace/venv-vision/bin/python
  else
    PY=python3
  fi
fi
exec "${PY}" "${ROOT}/tools/local_vision/test_local_vision_e2e.py" "$@"
