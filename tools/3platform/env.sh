# Shared toolchain environment for the Linux + Web + Android harness.
# Source from any cwd. Defaults point at the persistent box toolchains.
# This does not claim physical-device E2E or XD-010.

: "${STUDIO_TOOLCHAINS:=/workspace/toolchains}"
export JAVA_HOME="${JAVA_HOME:-$STUDIO_TOOLCHAINS/jdk-17}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$STUDIO_TOOLCHAINS/android-sdk}"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export ANDROID_AVD_HOME="${ANDROID_AVD_HOME:-$STUDIO_TOOLCHAINS/android-avd}"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$STUDIO_TOOLCHAINS/gradle-home}"
export FLUTTER_ROOT="${FLUTTER_ROOT:-$STUDIO_TOOLCHAINS/flutter}"
export CHROME_EXECUTABLE="${CHROME_EXECUTABLE:-$STUDIO_TOOLCHAINS/browser/chrome-test}"
export ANDROID_EMU_ENABLE_CRASH_REPORTING="${ANDROID_EMU_ENABLE_CRASH_REPORTING:-0}"
export STUDIO_AVD_NAME="${STUDIO_AVD_NAME:-studio_api34}"
export STUDIO_LOOPBACK_COMPUTE_PORT="${STUDIO_LOOPBACK_COMPUTE_PORT:-18765}"
SQLITE_LIB="${STUDIO_SQLITE_LIB:-$STUDIO_TOOLCHAINS/sqlite-3.54.1}"
if [ -d "$SQLITE_LIB" ]; then
  export LD_LIBRARY_PATH="$SQLITE_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi

mkdir -p "$ANDROID_AVD_HOME" "$GRADLE_USER_HOME"

PATH="$JAVA_HOME/bin:$FLUTTER_ROOT/bin:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$ANDROID_SDK_ROOT/emulator:$PATH"
export PATH
