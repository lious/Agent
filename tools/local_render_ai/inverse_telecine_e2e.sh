#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 progressive testsrc2 plate (48
# frames), telecine it to a 30 fps / 60-frame 2:3 plate, run the
# Phase 32.01 InverseTelecinePlanner, apply the planned FFmpeg
# fieldmatch+decimate graphs with real FFmpeg 7.1.5, then verify:
#   - ivtc_23_tff / ivtc_23_bff restore 320x180 / 24 fps / 48 frames
#   - duration by frame count is 2.000 s
#   - raw yuv420p SHA matches the pre-telecine source
#     (0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f)
#   - report_only and an empty / undeclared spec keep the telecine
#     plate's frame count and pixel SHA and are never rendered as an
#     "already inverse-telecined" film
#   - a bwdif control stays at 60 frames
#   - detelecine is not treated as a pass (non bit-exact)
#   - planned graphs do not append fps=24 (which would drop 48 frames
#     to 47 on this host)
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_inverse_telecine_e2e.XXXXXX)"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_BIN="$(command -v ffmpeg)"
if [[ "${FFMPEG_BIN}" != "/usr/bin/ffmpeg" && -x /usr/bin/ffmpeg ]]; then
  FFMPEG_BIN="/usr/bin/ffmpeg"
fi
FFPROBE_BIN="$(command -v ffprobe)"
if [[ "${FFPROBE_BIN}" != "/usr/bin/ffprobe" && -x /usr/bin/ffprobe ]]; then
  FFPROBE_BIN="/usr/bin/ffprobe"
fi

FFMPEG_VERSION="$("${FFMPEG_BIN}" -version 2>&1 | head -n 1)"
DART_VERSION="$(dart --version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
echo "Using ${DART_VERSION}"
echo "ffmpeg_bin=${FFMPEG_BIN}"
echo "workdir=${WORKDIR}"

if ! echo "${FFMPEG_VERSION}" | grep -q "7.1.5"; then
  echo "E2E FAIL: expected FFmpeg 7.1.5, got: ${FFMPEG_VERSION}" >&2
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

WIDTH=320
HEIGHT=180
SOURCE_FPS=24
PLATE_FPS=30
DURATION=2
SOURCE_FRAMES=48
PLATE_FRAMES=60
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))

echo
echo "=== Compile inverse-telecine plans (${WIDTH}x${HEIGHT}, ${PLATE_FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_inverse_telecine.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_inverse_telecine.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = InverseTelecinePlanner();
  const width = 320;
  const height = 180;
  const frameRate = 30.0;
  const durationSeconds = 2.0;
  final undeclared = InverseTelecinePreset(
    id: 'custom_undeclared',
    nameEn: 'Custom Undeclared',
    nameZh: '未声明规格',
  );

  final cases = <String, InverseTelecineRequest>{
    'ivtc_23_tff': InverseTelecineRequest(
      preset: InverseTelecinePreset.ivtc23Tff,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'ivtc_23_bff': InverseTelecineRequest(
      preset: InverseTelecinePreset.ivtc23Bff,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': InverseTelecineRequest(
      preset: InverseTelecinePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      telecineDeclared: true,
      fieldOrder: InverseTelecineFieldOrder.tff,
    ),
    'empty_spec': InverseTelecineRequest(
      preset: undeclared,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.core')
        .writeAsStringSync('${plan.coreFilter}\n');
    File('$outDir/${entry.key}.filter')
        .writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json')
        .writeAsStringSync('${plan.toCanonicalJson()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode?.name ?? ""}');
    stdout.writeln('coreFilter=${plan.coreFilter}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('fieldOrder=${plan.fieldOrder?.id ?? ""}');
    stdout.writeln('cycle=${plan.cycle}');
    stdout.writeln('sourceFrameRate=${plan.sourceFrameRate}');
    stdout.writeln('outputFrameRate=${plan.outputFrameRate}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('size=${plan.width}x${plan.height}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_inverse_telecine.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in ivtc_23_tff ivtc_23_bff report_only empty_spec; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expect_graph() {
  case "$1" in
    ivtc_23_tff)
      echo '[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]'
      ;;
    ivtc_23_bff)
      echo '[0:v]fieldmatch=order=bff:mode=pc,decimate=cycle=5,format=yuv420p[vout]'
      ;;
    report_only|empty_spec) echo '' ;;
  esac
}

for name in ivtc_23_tff ivtc_23_bff report_only empty_spec; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  want="$(expect_graph "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} filter graph mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'fps=|setpts|minterpolate|bwdif|yadif|detelecine|enable=|order=auto'; then
    echo "E2E FAIL: ${name} graph contains a forbidden token: ${got}" >&2
    exit 1
  fi
done

python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
report = json.loads((workdir / "report_only.json").read_text())
empty = json.loads((workdir / "empty_spec.json").read_text())
tff = json.loads((workdir / "ivtc_23_tff.json").read_text())
if report.get("ok") is not True or report.get("filterGraph"):
    raise SystemExit("E2E FAIL: report_only must be ok with an empty graph")
if report.get("fieldOrder") != "tff" or report.get("cycle") != 5:
    raise SystemExit("E2E FAIL: report_only must echo fieldOrder=tff and cycle=5")
if empty.get("ok") is not False or empty.get("filterGraph"):
    raise SystemExit("E2E FAIL: empty_spec must fail with an empty graph")
if empty.get("errorCode") != "insufficientIvtcSpec":
    raise SystemExit("E2E FAIL: empty_spec errorCode=%s" % empty.get("errorCode"))
if tff.get("outputFrameRate") != 24.0 or tff.get("sourceFrameRate") != 30.0:
    raise SystemExit("E2E FAIL: ivtc_23_tff must plan 30 fps -> 24 fps")
if "fps=" in (tff.get("filterGraph") or ""):
    raise SystemExit("E2E FAIL: planned graph must not contain fps=")
print("compile_json_ok=1")
PY

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} 24 fps progressive source and 2:3 plates ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${SOURCE_FPS}:duration=${DURATION},format=yuv420p" \
  -frames:v "${SOURCE_FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/source.yuv"
SOURCE_HASH="$(sha256sum "${WORKDIR}/source.yuv" | awk '{print $1}')"
SOURCE_BYTES="$(wc -c < "${WORKDIR}/source.yuv")"
echo "source_yuv_sha256=${SOURCE_HASH}"
echo "source_frames=${SOURCE_FRAMES}"
echo "source_bytes=${SOURCE_BYTES}"
if [[ "${SOURCE_HASH}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: unexpected source SHA: ${SOURCE_HASH}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${SOURCE_FPS}:duration=${DURATION},format=yuv420p" \
  -vf "telecine=first_field=top:pattern=23" \
  -an -c:v ffv1 "${WORKDIR}/plate_tff.mkv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${SOURCE_FPS}:duration=${DURATION},format=yuv420p" \
  -vf "telecine=first_field=bottom:pattern=23" \
  -an -c:v ffv1 "${WORKDIR}/plate_bff.mkv"

extract_raw() {
  local input="$1"
  local output="$2"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${input}" \
    -f rawvideo -pix_fmt yuv420p "${output}"
}

extract_raw "${WORKDIR}/plate_tff.mkv" "${WORKDIR}/plate_tff.yuv"
extract_raw "${WORKDIR}/plate_bff.mkv" "${WORKDIR}/plate_bff.yuv"
PLATE_TFF_HASH="$(sha256sum "${WORKDIR}/plate_tff.yuv" | awk '{print $1}')"
PLATE_BFF_HASH="$(sha256sum "${WORKDIR}/plate_bff.yuv" | awk '{print $1}')"
PLATE_TFF_BYTES="$(wc -c < "${WORKDIR}/plate_tff.yuv")"
PLATE_BFF_BYTES="$(wc -c < "${WORKDIR}/plate_bff.yuv")"
PLATE_TFF_FRAMES=$((PLATE_TFF_BYTES / FRAME_BYTES))
PLATE_BFF_FRAMES=$((PLATE_BFF_BYTES / FRAME_BYTES))
echo "plate_tff_sha256=${PLATE_TFF_HASH}"
echo "plate_bff_sha256=${PLATE_BFF_HASH}"
echo "plate_tff_frames=${PLATE_TFF_FRAMES}"
echo "plate_bff_frames=${PLATE_BFF_FRAMES}"
if [[ "${PLATE_TFF_FRAMES}" != "${PLATE_FRAMES}" || "${PLATE_BFF_FRAMES}" != "${PLATE_FRAMES}" ]]; then
  echo "E2E FAIL: telecine plates must be ${PLATE_FRAMES} frames" >&2
  exit 1
fi
if [[ "${PLATE_TFF_HASH}" == "${SOURCE_HASH}" ]]; then
  echo "E2E FAIL: TFF telecine plate must differ from the progressive source" >&2
  exit 1
fi

apply_graph() {
  local input="$1"
  local graph="$2"
  local stem="$3"
  if [[ -z "${graph}" ]]; then
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${input}" \
      -an -c:v ffv1 "${WORKDIR}/${stem}.mkv"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${input}" \
      -filter_complex "${graph}" -map "[vout]" -an -c:v ffv1 \
      "${WORKDIR}/${stem}.mkv"
  fi
  extract_raw "${WORKDIR}/${stem}.mkv" "${WORKDIR}/${stem}.yuv"
  "${FFPROBE_BIN}" -v error -select_streams v:0 \
    -show_entries stream=width,height,r_frame_rate,avg_frame_rate,pix_fmt,codec_name \
    -show_entries format=duration \
    -of default=nw=1 "${WORKDIR}/${stem}.mkv" | tee "${WORKDIR}/${stem}_probe.txt"
}

echo
echo "=== Apply planned IVTC graphs ==="
apply_graph "${WORKDIR}/plate_tff.mkv" "$(tr -d '\n' < "${WORKDIR}/ivtc_23_tff.filter")" "ivtc_23_tff"
apply_graph "${WORKDIR}/plate_bff.mkv" "$(tr -d '\n' < "${WORKDIR}/ivtc_23_bff.filter")" "ivtc_23_bff"
apply_graph "${WORKDIR}/plate_tff.mkv" "$(tr -d '\n' < "${WORKDIR}/report_only.filter")" "report_only"
apply_graph "${WORKDIR}/plate_tff.mkv" "$(tr -d '\n' < "${WORKDIR}/empty_spec.filter")" "empty_spec"

# Controls: bwdif stays at 60 frames; detelecine is not bit-exact.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/plate_tff.mkv" \
  -vf "bwdif=mode=send_frame:parity=tff:deint=all,format=yuv420p" \
  -an -c:v ffv1 "${WORKDIR}/bwdif_control.mkv"
extract_raw "${WORKDIR}/bwdif_control.mkv" "${WORKDIR}/bwdif_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/plate_tff.mkv" \
  -vf "detelecine,format=yuv420p" \
  -an -c:v ffv1 "${WORKDIR}/detelecine_control.mkv"
extract_raw "${WORKDIR}/detelecine_control.mkv" "${WORKDIR}/detelecine_control.yuv"

python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" "${PLATE_FRAMES}" \
  "${SOURCE_HASH}" "${PLATE_TFF_HASH}" "${EXPECTED_SOURCE_SHA}" << 'PY'
import hashlib
import pathlib
import sys

workdir = pathlib.Path(sys.argv[1])
width = int(sys.argv[2])
height = int(sys.argv[3])
source_frames = int(sys.argv[4])
plate_frames = int(sys.argv[5])
source_hash = sys.argv[6]
plate_hash = sys.argv[7]
expected_source_hash = sys.argv[8]
frame_bytes = width * height * 3 // 2

def frames_of(name):
    size = (workdir / (name + ".yuv")).stat().st_size
    if size % frame_bytes != 0:
        raise SystemExit(
            "E2E FAIL: %s.yuv size %s is not a whole number of frames" % (name, size)
        )
    return size // frame_bytes

def sha_of(name):
    return hashlib.sha256((workdir / (name + ".yuv")).read_bytes()).hexdigest()

def probe_of(name):
    text = (workdir / (name + "_probe.txt")).read_text()
    values = {}
    for line in text.splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values[key] = value
    return values.get("width", ""), values.get("height", ""), values.get("r_frame_rate", "")

failed = False

def check(ok, message):
    global failed
    if not ok:
        print("E2E FAIL: " + message, file=sys.stderr)
        failed = True

check(source_hash == expected_source_hash, "source SHA " + source_hash)

for name in ("ivtc_23_tff", "ivtc_23_bff"):
    got_frames = frames_of(name)
    got_hash = sha_of(name)
    width_s, height_s, rate = probe_of(name)
    duration = got_frames / 24.0
    print("%s_frames=%s" % (name, got_frames))
    print("%s_sha256=%s" % (name, got_hash))
    print("%s_size=%sx%s" % (name, width_s, height_s))
    print("%s_r_frame_rate=%s" % (name, rate))
    print("%s_duration_by_frames=%.3f" % (name, duration))
    check(got_frames == source_frames, "%s frames %s != %s" % (name, got_frames, source_frames))
    check(got_hash == source_hash, "%s SHA %s != source %s" % (name, got_hash, source_hash))
    check(width_s == str(width) and height_s == str(height), "%s size %sx%s" % (name, width_s, height_s))
    check(rate in {"24/1", "24"}, "%s rate %s" % (name, rate))
    check(abs(duration - 2.0) < 1e-9, "%s duration %s" % (name, duration))

for name in ("report_only", "empty_spec"):
    got_frames = frames_of(name)
    got_hash = sha_of(name)
    print("%s_frames=%s" % (name, got_frames))
    print("%s_sha256=%s" % (name, got_hash))
    check(got_frames == plate_frames, "%s must keep plate frames, got %s" % (name, got_frames))
    check(got_hash == plate_hash, "%s must keep plate SHA, got %s" % (name, got_hash))
    check(got_hash != source_hash, "%s must not be rendered as already inverse-telecined" % name)

bwdif_frames = frames_of("bwdif_control")
detelecine_frames = frames_of("detelecine_control")
detelecine_hash = sha_of("detelecine_control")
print("bwdif_control_frames=%s" % bwdif_frames)
print("detelecine_control_frames=%s" % detelecine_frames)
print("detelecine_control_sha256=%s" % detelecine_hash)
check(bwdif_frames == plate_frames, "bwdif must stay at %s frames, got %s" % (plate_frames, bwdif_frames))
check(detelecine_hash != source_hash, "detelecine must not be treated as a bit-exact pass")

if failed:
    raise SystemExit(1)
print("metrics_ok=1")
PY

echo
echo "E2E OK"
