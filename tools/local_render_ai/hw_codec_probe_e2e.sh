#!/usr/bin/env bash
# Probe the host FFmpeg encoder inventory, plan an adaptive encoder, render a
# real 2s 1080p MP4, and fall back through failedEncoders when hardware init
# fails (common in GPU-less containers that still advertise NVENC/VAAPI).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P11_HW_CODEC_E2E_DIR:-/tmp/studio_p11_hw_codec_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3 uname; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

ffmpeg -hide_banner -encoders > "${WORKDIR}/encoders.txt" 2>&1 || true
ffmpeg -hide_banner -hwaccels > "${WORKDIR}/hwaccels.txt" 2>&1 || true

if ! grep -q 'libx264' "${WORKDIR}/encoders.txt"; then
  echo "E2E FAIL: host ffmpeg does not advertise libx264, cannot prove a software fallback" >&2
  exit 1
fi

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

HOST_UNAME="$(uname -s)"
case "${HOST_UNAME}" in
  Darwin) HOST_PLATFORM="macOS" ;;
  Linux) HOST_PLATFORM="linux" ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT) HOST_PLATFORM="windows" ;;
  *)
    echo "E2E FAIL: unsupported uname ${HOST_UNAME}" >&2
    exit 1
    ;;
esac
echo "Host platform=${HOST_PLATFORM}"

cat > "${WORKDIR}/plan.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: plan.dart <request.json>');
    exit(2);
  }
  final raw = jsonDecode(File(args[0]).readAsStringSync());
  if (raw is! Map) {
    stderr.writeln('request JSON must be an object');
    exit(2);
  }
  final payload = <String, Object?>{
    for (final entry in raw.entries) entry.key.toString(): entry.value,
  };
  final encodersText = payload['encodersText'];
  final hwaccelsText = payload['hwaccelsText'];
  if (encodersText is! String || hwaccelsText is! String) {
    stderr.writeln('encodersText and hwaccelsText must be strings');
    exit(2);
  }
  final requestRaw = payload['request'];
  if (requestRaw is! Map) {
    stderr.writeln('request must be an object');
    exit(2);
  }
  final request = AdaptiveEncoderRequest.fromJson({
    for (final entry in requestRaw.entries) entry.key.toString(): entry.value,
  });
  try {
    final plan = const AdaptiveEncoderPlanner().planFromProbeTexts(
      encodersText: encodersText,
      hwaccelsText: hwaccelsText,
      request: request,
    );
    stdout.write(jsonEncode(plan.toJson()));
  } on HardwareCodecPlannerException catch (error) {
    stderr.writeln('planner error: $error');
    exit(1);
  }
}
DART

python3 - "${WORKDIR}" "${HOST_PLATFORM}" << 'PY'
import json
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
platform = sys.argv[2]
payload = {
    "encodersText": (workdir / "encoders.txt").read_text(encoding="utf-8", errors="replace"),
    "hwaccelsText": (workdir / "hwaccels.txt").read_text(encoding="utf-8", errors="replace"),
    "request": {
        "targetCodec": "h264",
        "platform": platform,
        "quality": "balanced",
        "require10Bit": False,
        "requireAlpha": False,
        "failedEncoders": [],
    },
}
(workdir / "request.json").write_text(
    json.dumps(payload, ensure_ascii=False, indent=2),
    encoding="utf-8",
)
PY

echo "Planning encoder with AdaptiveEncoderPlanner"
FAILED_ENCODERS=()
SELECTED=""
USED_FALLBACK="false"
ATTEMPTED=()
MAX_ATTEMPTS=8

for _ in $(seq 1 "${MAX_ATTEMPTS}"); do
  python3 - "${WORKDIR}/request.json" "${FAILED_ENCODERS[@]+${FAILED_ENCODERS[@]}}" << 'PY'
import json
import sys
from pathlib import Path

request_path = Path(sys.argv[1])
failed = sys.argv[2:]
payload = json.loads(request_path.read_text(encoding="utf-8"))
payload["request"]["failedEncoders"] = failed
request_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
PY

  dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/plan.dart" "${WORKDIR}/request.json" \
    > "${WORKDIR}/plan.json"

  python3 - "${WORKDIR}/plan.json" "${WORKDIR}/ffmpeg.encode.args" << 'PY'
import json
import sys
from pathlib import Path

plan_path = Path(sys.argv[1])
args_path = Path(sys.argv[2])
plan = json.loads(plan_path.read_text(encoding="utf-8"))
args = plan.get("ffmpegArgs")
encoder = plan.get("encoder")
if not isinstance(args, list) or not args or args[0] != "-c:v":
    print("E2E FAIL: planner returned no usable ffmpegArgs", file=sys.stderr)
    sys.exit(1)
if not encoder:
    print("E2E FAIL: planner returned no encoder", file=sys.stderr)
    sys.exit(1)
args_path.write_text("\n".join(str(item) for item in args) + "\n", encoding="utf-8")
print(
    "Planned encoder={encoder} backend={backend} usedFallback={used} "
    "pixelFormat={pix} args={args} reasonZh={zh} reasonEn={en}".format(
        encoder=encoder,
        backend=plan.get("backend"),
        used=plan.get("usedFallback"),
        pix=plan.get("pixelFormat"),
        args=" ".join(str(item) for item in args),
        zh=plan.get("fallbackReasonZh") or "",
        en=plan.get("fallbackReasonEn") or "",
    )
)
PY

  SELECTED="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1],encoding="utf-8"))["encoder"])' "${WORKDIR}/plan.json")"
  USED_FALLBACK="$(python3 -c 'import json,sys; print(str(json.load(open(sys.argv[1],encoding="utf-8"))["usedFallback"]).lower())' "${WORKDIR}/plan.json")"
  ATTEMPTED+=("${SELECTED}")

  mapfile -t ENCODE_ARGS < "${WORKDIR}/ffmpeg.encode.args"
  echo "Rendering 2s 1080p MP4 with ${SELECTED}"
  set +e
  ffmpeg -y -hide_banner -nostdin \
    -f lavfi -i "testsrc=size=1920x1080:rate=30:duration=2" \
    "${ENCODE_ARGS[@]}" \
    -an -t 2 -movflags +faststart \
    "${WORKDIR}/out.mp4" \
    >"${WORKDIR}/ffmpeg.out" 2>"${WORKDIR}/ffmpeg.err"
  FFMPEG_STATUS=$?
  set -e

  if [[ "${FFMPEG_STATUS}" -eq 0 && -s "${WORKDIR}/out.mp4" ]]; then
    echo "Encode succeeded with ${SELECTED}"
    break
  fi

  echo "Encode with ${SELECTED} failed (exit ${FFMPEG_STATUS})"
  sed -n '1,80p' "${WORKDIR}/ffmpeg.err" || true

  if [[ "${USED_FALLBACK}" == "true" ]] || [[ "${SELECTED}" == libx264 ]] || [[ "${SELECTED}" == libx265 ]] || [[ "${SELECTED}" == libvpx-vp9 ]] || [[ "${SELECTED}" == prores_ks ]]; then
    echo "E2E FAIL: software / fallback encoder ${SELECTED} failed to render" >&2
    cat "${WORKDIR}/ffmpeg.err" >&2
    exit 1
  fi

  FAILED_ENCODERS+=("${SELECTED}")
  echo "Retrying AdaptiveEncoderPlanner with failedEncoders=${FAILED_ENCODERS[*]}"
  rm -f "${WORKDIR}/out.mp4"
  SELECTED=""
done

if [[ ! -s "${WORKDIR}/out.mp4" ]]; then
  echo "E2E FAIL: output MP4 missing or empty after encoder attempts: ${ATTEMPTED[*]}" >&2
  exit 1
fi

ffprobe -v error -show_streams -show_format -of json "${WORKDIR}/out.mp4" \
  > "${WORKDIR}/probe.json"

python3 - "${WORKDIR}/probe.json" "${WORKDIR}/plan.json" "${ATTEMPTED[*]}" "${FAILED_ENCODERS[*]}" << 'PY'
import json
import sys
from pathlib import Path

probe = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
plan = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
attempted = sys.argv[3].split() if sys.argv[3:] and sys.argv[3] else []
failed = sys.argv[4].split() if len(sys.argv) > 4 and sys.argv[4] else []

family = plan.get("family")
encoder = plan.get("encoder")
streams = probe.get("streams") or []
video = next((s for s in streams if s.get("codec_type") == "video"), None)
errors = []

if video is None:
    errors.append("output has no video stream")
else:
    width = int(video.get("width") or 0)
    height = int(video.get("height") or 0)
    if width != 1920 or height != 1080:
        errors.append(f"resolution is {width}x{height}, expected 1920x1080")
    codec_name = video.get("codec_name")
    if codec_name != family:
        errors.append(
            f"video codec is {codec_name}, expected {family} for encoder {encoder}"
        )

duration = probe.get("format", {}).get("duration")
try:
    duration_f = float(duration)
except (TypeError, ValueError):
    duration_f = None
    errors.append(f"duration is not a number: {duration!r}")
else:
    if duration_f < 1.5 or duration_f > 2.5:
        errors.append(f"duration is {duration_f:.3f}s, expected ~2.0s")

if errors:
    print("E2E FAIL:", file=sys.stderr)
    for item in errors:
        print(f"  - {item}", file=sys.stderr)
    print(json.dumps(probe, ensure_ascii=False, indent=2), file=sys.stderr)
    sys.exit(1)

print(
    "E2E measured "
    f"resolution={video.get('width')}x{video.get('height')} "
    f"videoCodec={video.get('codec_name')} "
    f"encoder={encoder} "
    f"backend={plan.get('backend')} "
    f"usedFallback={plan.get('usedFallback')} "
    f"attempts={','.join(attempted)} "
    f"failedEncoders={','.join(failed) if failed else '-'} "
    f"durationSec={duration_f:.3f}"
)
if failed:
    print(
        "E2E fallback "
        f"from={','.join(failed)} to={encoder} "
        f"reasonZh={plan.get('fallbackReasonZh') or ''} "
        f"reasonEn={plan.get('fallbackReasonEn') or ''}"
    )
PY

echo "E2E OK"
