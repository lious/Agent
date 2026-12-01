#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env.sh
source "$SCRIPT_DIR/env.sh"
LOG_DIR="${STUDIO_EMU_LOG_DIR:-/tmp/android-emu}"
if [[ -f "$LOG_DIR/emulator.pid" ]]; then
  pid="$(cat "$LOG_DIR/emulator.pid")"
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null || true
    sleep 2
    kill -9 "$pid" 2>/dev/null || true
    echo "stopped $pid"
  fi
  rm -f "$LOG_DIR/emulator.pid"
fi
# Only the studio_api34 instance we launch.
pkill -f "$ANDROID_SDK_ROOT/emulator/qemu/.*/qemu-system-x86_64.*-avd ${STUDIO_AVD_NAME}" 2>/dev/null || true
exit 0
