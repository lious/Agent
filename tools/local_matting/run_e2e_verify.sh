#!/usr/bin/env bash
# Synthetic portrait + short video -> local ONNX matting runner -> Dart contract.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH:-}"
PY="${STUDIO_P8_MATTING_PYTHON:-}"
if [[ -z "${PY}" ]]; then
  if [[ -x /workspace/venv-vision/bin/python ]]; then
    PY=/workspace/venv-vision/bin/python
  else
    PY=python3
  fi
fi
exec "${PY}" "${ROOT}/tools/local_matting/test_local_matting_e2e.py" "$@"
