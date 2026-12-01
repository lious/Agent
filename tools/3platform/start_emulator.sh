#!/usr/bin/env bash
# Start the studio_api34 AVD headless. Tries KVM first; optional --accel=off.
# Nested KVM on this box may hit a host kernel BUG at kvm_arch_vcpu_create.
# This script fail-closes rather than claiming a running guest.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env.sh
source "$SCRIPT_DIR/env.sh"

ACCEL=on
TIMEOUT=240
LOG_DIR="${STUDIO_EMU_LOG_DIR:-/tmp/android-emu}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --accel=off) ACCEL=off; shift ;;
    --accel) ACCEL="$2"; shift 2 ;;
    --timeout=*) TIMEOUT="${1#*=}"; shift ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 64 ;;
  esac
done

mkdir -p "$LOG_DIR"
if [[ ! -e /dev/kvm ]]; then
  echo "KVM_MISSING: /dev/kvm does not exist" | tee "$LOG_DIR/status.txt"
  [[ "$ACCEL" == "on" ]] && exit 2
fi
if [[ "$ACCEL" == "on" && ! -r /dev/kvm || "$ACCEL" == "on" && ! -w /dev/kvm ]]; then
  echo "KVM_PERMISSION: /dev/kvm is not read/write for $(id -un)" | tee "$LOG_DIR/status.txt"
fi

# Record accel-check (may say usable even when vCPU create later BUG-faults).
"$ANDROID_SDK_ROOT/emulator/emulator" -accel-check > "$LOG_DIR/accel-check.txt" 2>&1 || true

EMU_PID_FILE="$LOG_DIR/emulator.pid"
if [[ "$ACCEL" == "off" ]]; then
  # Official emulator 37 refuses -accel off unless this is set.
  export ANDROID_I_WANT_MY_TCG=yes
fi

if [[ -f "$EMU_PID_FILE" ]] && kill -0 "$(cat "$EMU_PID_FILE")" 2>/dev/null; then
  echo "already running pid=$(cat "$EMU_PID_FILE")"
else
  nohup "$ANDROID_SDK_ROOT/emulator/emulator" \
    -avd "$STUDIO_AVD_NAME" \
    -no-window \
    -no-audio \
    -no-boot-anim \
    -gpu swiftshader_indirect \
    -accel "$ACCEL" \
    -no-snapshot-save \
    -no-snapshot-load \
    -camera-back none \
    -camera-front none \
    -netdelay none \
    -netspeed full \
    -no-metrics \
    -show-kernel \
    > "$LOG_DIR/emulator.log" 2>&1 &
  echo $! > "$EMU_PID_FILE"
  echo "started pid=$(cat "$EMU_PID_FILE") accel=$ACCEL"
fi

adb start-server >/dev/null
deadline=$((SECONDS + TIMEOUT))
while (( SECONDS < deadline )); do
  if ! kill -0 "$(cat "$EMU_PID_FILE")" 2>/dev/null; then
    echo "EMULATOR_DIED accel=$ACCEL" | tee "$LOG_DIR/status.txt"
    tail -n 40 "$LOG_DIR/emulator.log" || true
    exit 1
  fi
  # If the host kernel BUG'd on vCPU create, the process can sit idle with no guest.
  if dmesg -T 2>/dev/null | tail -n 50 | grep -q 'kvm_spurious_fault\|kernel BUG at arch/x86/kvm'; then
    if [[ "$ACCEL" == "on" ]]; then
      echo "KVM_HOST_BUG: host kernel BUG during kvm_arch_vcpu_create (nested KVM); guest vCPU was not created" | tee "$LOG_DIR/status.txt"
      exit 3
    fi
  fi
  state="$(adb get-state 2>/dev/null | tr -d '\r' || true)"
  boot="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
  if [[ "$state" == "device" && "$boot" == "1" ]]; then
    echo "BOOT_COMPLETED accel=$ACCEL" | tee "$LOG_DIR/status.txt"
    adb devices -l
    exit 0
  fi
  sleep 5
done
echo "BOOT_TIMEOUT accel=$ACCEL after ${TIMEOUT}s" | tee "$LOG_DIR/status.txt"
exit 4
