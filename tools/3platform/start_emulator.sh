#!/usr/bin/env bash
# Start the studio_api34 AVD headless. Tries KVM first; optional --accel=off.
# Nested KVM on this box may hit a host kernel BUG at kvm_arch_vcpu_create.
# This script fail-closes rather than claiming a running guest.
# Emulator boot ≠ official 真机 acceptance.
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

# box is often in group pulse-access (ACL on /dev/kvm) while the login
# session still lacks that supplementary group. Prefer sg when available.
EMU_WRAP=()
if [[ "$ACCEL" == "on" ]]; then
  if [[ ! -e /dev/kvm ]]; then
    echo "KVM_MISSING: /dev/kvm does not exist" | tee "$LOG_DIR/status.txt"
    exit 2
  fi
  if ! python3 -c 'import os; os.close(os.open("/dev/kvm", os.O_RDWR))' 2>/dev/null; then
    if getent group pulse-access | grep -qE "(^|,)$(id -un)(,|$)"; then
      if command -v sg >/dev/null 2>&1; then
        echo "KVM_SG_PULSE_ACCESS: elevating effective group via sg pulse-access" | tee "$LOG_DIR/kvm-access.txt"
        EMU_WRAP=(sg pulse-access -c)
      else
        echo "KVM_PERMISSION: /dev/kvm not RW for pid; user in pulse-access but sg missing" | tee "$LOG_DIR/status.txt"
        exit 2
      fi
    else
      echo "KVM_PERMISSION: /dev/kvm is not read/write for $(id -un)" | tee "$LOG_DIR/status.txt"
      exit 2
    fi
  fi
fi

run_emu_check() {
  if [[ ${#EMU_WRAP[@]} -gt 0 ]]; then
    sg pulse-access -c "$ANDROID_SDK_ROOT/emulator/emulator -accel-check" > "$LOG_DIR/accel-check.txt" 2>&1 || true
  else
    "$ANDROID_SDK_ROOT/emulator/emulator" -accel-check > "$LOG_DIR/accel-check.txt" 2>&1 || true
  fi
}
run_emu_check

EMU_PID_FILE="$LOG_DIR/emulator.pid"
if [[ "$ACCEL" == "off" ]]; then
  # Official emulator 37 refuses -accel off unless this is set.
  export ANDROID_I_WANT_MY_TCG=yes
fi

start_emulator_proc() {
  local cmd
  cmd="$ANDROID_SDK_ROOT/emulator/emulator \
    -avd $STUDIO_AVD_NAME \
    -no-window \
    -no-audio \
    -no-boot-anim \
    -gpu swiftshader_indirect \
    -accel $ACCEL \
    -no-snapshot-save \
    -no-snapshot-load \
    -camera-back none \
    -camera-front none \
    -netdelay none \
    -netspeed full \
    -no-metrics \
    -show-kernel"
  if [[ ${#EMU_WRAP[@]} -gt 0 ]]; then
    # shellcheck disable=SC2086
    nohup sg pulse-access -c "$cmd > $LOG_DIR/emulator.log 2>&1" &
    echo $! > "$EMU_PID_FILE"
  else
    # shellcheck disable=SC2086
    nohup $cmd > "$LOG_DIR/emulator.log" 2>&1 &
    echo $! > "$EMU_PID_FILE"
  fi
}

if [[ -f "$EMU_PID_FILE" ]] && kill -0 "$(cat "$EMU_PID_FILE")" 2>/dev/null; then
  echo "already running pid=$(cat "$EMU_PID_FILE")"
else
  start_emulator_proc
  echo "started pid=$(cat "$EMU_PID_FILE") accel=$ACCEL wrap=${EMU_WRAP[*]:-none}"
fi

adb start-server >/dev/null
deadline=$((SECONDS + TIMEOUT))
while (( SECONDS < deadline )); do
  if ! kill -0 "$(cat "$EMU_PID_FILE")" 2>/dev/null; then
    echo "EMULATOR_DIED accel=$ACCEL" | tee "$LOG_DIR/status.txt"
    tail -n 40 "$LOG_DIR/emulator.log" || true
    exit 1
  fi
  # Nested KVM host BUG: qemu may sit idle with adb offline forever.
  if dmesg 2>/dev/null | tail -n 80 | grep -q 'kvm_spurious_fault\|kernel BUG at arch/x86/kvm'; then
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
