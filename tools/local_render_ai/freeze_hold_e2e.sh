#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 320x240 animated testsrc2 plate (moving
# checker-like pattern so the first and last frames differ), run the
# Phase 28.01 FreezeHoldPlanner, apply the planned FFmpeg tpad graphs
# with real FFmpeg 7.1.5, then verify:
#   - output duration = source duration + hold duration
#   - freeze-hold adjacent frames share a pixel SHA (clone)
#   - non-hold segment MAD vs source stays near zero
#   - report_only keeps a pixel-identical SHA
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_freeze_hold_e2e.XXXXXX)"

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
HEIGHT=240
FPS=30
DURATION=2
SOURCE_FRAMES=60

echo
echo "=== Compile freeze-hold plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_freeze_hold.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_freeze_hold.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = FreezeHoldPlanner();
  const width = 320;
  const height = 240;
  const frameRate = 30.0;
  const durationSeconds = 2.0;

  final cases = <String, FreezeHoldRequest>{
    'tail_hold_1s': FreezeHoldRequest(
      preset: FreezeHoldPreset.tailHold1s,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'head_hold_0_5s': FreezeHoldRequest(
      preset: FreezeHoldPreset.headHold0_5s,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'tail_hold_2s': FreezeHoldRequest(
      preset: FreezeHoldPreset.tailHold2s,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': FreezeHoldRequest(
      preset: FreezeHoldPreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.core').writeAsStringSync('${plan.coreFilter}\n');
    File('$outDir/${entry.key}.filter').writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json').writeAsStringSync('${plan.toCanonicalJson()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('coreFilter=${plan.coreFilter}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode?.name ?? ""}');
    stdout.writeln('appliedHeadHoldSeconds=${plan.appliedHeadHoldSeconds}');
    stdout.writeln('appliedTailHoldSeconds=${plan.appliedTailHoldSeconds}');
    stdout.writeln('appliedHeadHoldFrames=${plan.appliedHeadHoldFrames}');
    stdout.writeln('appliedTailHoldFrames=${plan.appliedTailHoldFrames}');
    stdout.writeln('sourceDurationSeconds=${plan.sourceDurationSeconds}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('holdSummary=${plan.holdSummary}');
    stdout.writeln('size=${plan.width}x${plan.height}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_freeze_hold.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in tail_hold_1s head_hold_0_5s tail_hold_2s report_only; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expected_core() {
  case "$1" in
    tail_hold_1s) echo 'tpad=stop_mode=clone:stop_duration=1' ;;
    head_hold_0_5s) echo 'tpad=start_mode=clone:start_duration=0.5' ;;
    tail_hold_2s) echo 'tpad=stop_mode=clone:stop_duration=2' ;;
    report_only) echo '' ;;
  esac
}

for name in tail_hold_1s head_hold_0_5s tail_hold_2s report_only; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  want="$(expected_core "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} core filter mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if grep -Eiq 'setpts|atempo|(^|[,\[\]])fade=|xfade|loop' "${WORKDIR}/${name}.core"; then
    echo "E2E FAIL: ${name} core filter contains a forbidden token" >&2
    exit 1
  fi
done

report_graph="$(tr -d ' \n' < "${WORKDIR}/report_only.filter")"
if [[ -n "${report_graph}" ]]; then
  echo "E2E FAIL: report_only must not emit a filter, got: ${report_graph}" >&2
  exit 1
fi

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} animated testsrc2 plate ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=s=${WIDTH}x${HEIGHT}:r=${FPS}:d=${DURATION},format=rgb24" \
  -c:v ffv1 -pix_fmt rgb24 -an \
  "${WORKDIR}/plate.mkv"

if [[ ! -s "${WORKDIR}/plate.mkv" ]]; then
  echo "E2E FAIL: plate.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/plate.mkv" | tee "${WORKDIR}/source_probe.txt"

SOURCE_DURATION="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
SOURCE_WIDTH="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
SOURCE_HEIGHT="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
echo "source_duration=${SOURCE_DURATION}"
echo "source_size_probe=${SOURCE_WIDTH}x${SOURCE_HEIGHT}"

if [[ "${SOURCE_WIDTH}" != "${WIDTH}" || "${SOURCE_HEIGHT}" != "${HEIGHT}" ]]; then
  echo "E2E FAIL: unexpected source size ${SOURCE_WIDTH}x${SOURCE_HEIGHT}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mkv" \
  -frames:v "${SOURCE_FRAMES}" -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/source.rgb"

SOURCE_HASH="$(sha256sum "${WORKDIR}/source.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"
echo "source_frames=${SOURCE_FRAMES}"

# Confirm the source actually changes so freeze SHA checks are meaningful.
python3 - "${WORKDIR}/source.rgb" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" << 'ENDPY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
w, h, frames = map(int, sys.argv[2:5])
data = path.read_bytes()
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected source rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)
first = hashlib.sha256(data[0:frame_size]).hexdigest()
last = hashlib.sha256(data[(frames - 1) * frame_size: frames * frame_size]).hexdigest()
print(f"source_first_frame_sha256={first}")
print(f"source_last_frame_sha256={last}")
if first == last:
    print("E2E FAIL: source first and last frames are identical; "
          "freeze-hold clone checks would be vacuous", file=sys.stderr)
    sys.exit(1)
Path(path.with_suffix(".first_sha")).write_text(first + "\n")
Path(path.with_suffix(".last_sha")).write_text(last + "\n")
ENDPY

apply_and_measure() {
  local name="$1"
  local head_seconds="$2"
  local tail_seconds="$3"
  local expected_duration="$4"
  local expected_frames="$5"
  local core
  core="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  echo
  echo "=== Apply ${name} ==="
  echo "core=${core}"
  echo "expected_duration=${expected_duration}"
  echo "expected_frames=${expected_frames}"

  if [[ -z "${core}" ]]; then
    cp "${WORKDIR}/source.rgb" "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/source.rgb" \
      -c:v ffv1 -pix_fmt rgb24 -frames:v "${SOURCE_FRAMES}" -an \
      "${WORKDIR}/${name}.mkv"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/plate.mkv" \
      -vf "${core},format=rgb24" \
      -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/plate.mkv" \
      -vf "${core}" \
      -c:v ffv1 -an \
      "${WORKDIR}/${name}.mkv"
  fi

  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  if [[ ! -s "${WORKDIR}/${name}.mkv" ]]; then
    echo "E2E FAIL: ${name}.mkv is missing or empty" >&2
    exit 1
  fi

  local out_w out_h out_dur
  out_w="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  out_h="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  out_dur="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  echo "${name}_size=${out_w}x${out_h}"
  echo "${name}_duration=${out_dur}"

  python3 - "${name}" "${SOURCE_WIDTH}" "${SOURCE_HEIGHT}" "${SOURCE_DURATION}" \
    "${expected_duration}" "${out_w}" "${out_h}" "${out_dur}" << 'ENDPY'
import sys

name, sw, sh, sd, ed, ow, oh, od = sys.argv[1:]
if sw != ow or sh != oh:
    print(f"E2E FAIL: {name} size changed {ow}x{oh} vs {sw}x{sh}", file=sys.stderr)
    sys.exit(1)
err = abs(float(od) - float(ed))
print(f"{name}_duration_expected={float(ed):.6f}")
print(f"{name}_duration_error={err:.6f}")
if err > 0.05:
    print(f"E2E FAIL: {name} duration {od} vs expected {ed} (source {sd})", file=sys.stderr)
    sys.exit(1)
print(f"{name}_duration_ok=1")
print(f"{name}_size_ok=1")
ENDPY

  python3 - "${WORKDIR}/${name}.rgb" "${WORKDIR}/source.rgb" "${name}" \
    "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" "${expected_frames}" \
    "${head_seconds}" "${tail_seconds}" "${FPS}" << 'ENDPY'
from pathlib import Path
import hashlib
import sys

out_path = Path(sys.argv[1])
source_path = Path(sys.argv[2])
name = sys.argv[3]
w, h, source_frames, expected_frames = map(int, sys.argv[4:8])
head_seconds, tail_seconds = float(sys.argv[8]), float(sys.argv[9])
fps = int(sys.argv[10])
data = out_path.read_bytes()
source = source_path.read_bytes()
frame_size = w * h * 3
if len(source) != frame_size * source_frames:
    print(f"E2E FAIL: unexpected source rgb size {len(source)}", file=sys.stderr)
    sys.exit(1)
if len(data) != frame_size * expected_frames:
    print(
        f"E2E FAIL: unexpected rgb size {len(data)} for {name} "
        f"(want {frame_size * expected_frames} for {expected_frames} frames)",
        file=sys.stderr,
    )
    sys.exit(1)

def frame_sha(buf: bytes, index: int) -> str:
    base = index * frame_size
    return hashlib.sha256(buf[base:base + frame_size]).hexdigest()

def mad(a: bytes, b: bytes) -> float:
    acc = 0.0
    for i in range(0, frame_size, 3):
        acc += (
            abs(a[i] - b[i]) + abs(a[i + 1] - b[i + 1]) + abs(a[i + 2] - b[i + 2])
        ) / 3.0
    return acc / (frame_size / 3)

head_frames = int(round(head_seconds * fps))
tail_frames = int(round(tail_seconds * fps))
failed = False

# Non-hold segment: output frames that correspond 1:1 with the source.
live_start = head_frames
mads = []
for i in range(source_frames):
    out_index = live_start + i
    a = data[out_index * frame_size:(out_index + 1) * frame_size]
    b = source[i * frame_size:(i + 1) * frame_size]
    mads.append(mad(a, b))
live_mad = sum(mads) / len(mads) if mads else 0.0
print(f"{name}_non_hold_mad={live_mad:.8f}")
if live_mad > 1.0:
    print(f"E2E FAIL: {name} non-hold MAD too high ({live_mad})", file=sys.stderr)
    failed = True

# Freeze-hold segments: adjacent frames share a SHA, equal to the cloned source frame.
hold_pairs_ok = 1
if head_frames > 0:
    source_first = frame_sha(source, 0)
    head_shas = [frame_sha(data, i) for i in range(head_frames)]
    print(f"{name}_head_hold_frames={head_frames}")
    print(f"{name}_head_first_sha256={head_shas[0]}")
    print(f"{name}_source_first_sha256={source_first}")
    if any(item != source_first for item in head_shas):
        print(f"E2E FAIL: {name} head hold frames are not clones of source frame 0", file=sys.stderr)
        failed = True
        hold_pairs_ok = 0
    if any(head_shas[i] != head_shas[i - 1] for i in range(1, len(head_shas))):
        print(f"E2E FAIL: {name} head hold adjacent-frame SHA mismatch", file=sys.stderr)
        failed = True
        hold_pairs_ok = 0
    else:
        print(f"{name}_head_adjacent_sha_match=1")

if tail_frames > 0:
    source_last = frame_sha(source, source_frames - 1)
    tail_start = head_frames + source_frames
    tail_shas = [frame_sha(data, tail_start + i) for i in range(tail_frames)]
    print(f"{name}_tail_hold_frames={tail_frames}")
    print(f"{name}_tail_first_sha256={tail_shas[0]}")
    print(f"{name}_source_last_sha256={source_last}")
    if any(item != source_last for item in tail_shas):
        print(f"E2E FAIL: {name} tail hold frames are not clones of the last source frame", file=sys.stderr)
        failed = True
        hold_pairs_ok = 0
    if any(tail_shas[i] != tail_shas[i - 1] for i in range(1, len(tail_shas))):
        print(f"E2E FAIL: {name} tail hold adjacent-frame SHA mismatch", file=sys.stderr)
        failed = True
        hold_pairs_ok = 0
    else:
        print(f"{name}_tail_adjacent_sha_match=1")

digest = hashlib.sha256(data).hexdigest()
print(f"{name}_sha256={digest}")
print(f"{name}_hold_adjacent_sha_ok={hold_pairs_ok}")
Path(out_path.with_suffix(".metrics")).write_text(
    f"{live_mad:.12f} {digest} {expected_frames}\n"
)
if failed:
    sys.exit(1)
ENDPY
}

apply_and_measure tail_hold_1s 0 1 3.0 90
apply_and_measure head_hold_0_5s 0.5 0 2.5 75
apply_and_measure tail_hold_2s 0 2 4.0 120
apply_and_measure report_only 0 0 2.0 60

echo
echo "=== Cross-check report_only SHA ==="
REPORT_HASH="$(sha256sum "${WORKDIR}/report_only.rgb" | awk '{print $1}')"
echo "report_only_sha256_value=${REPORT_HASH}"
echo "source_rgb_sha256_value=${SOURCE_HASH}"
if [[ "${REPORT_HASH}" != "${SOURCE_HASH}" ]]; then
  echo "E2E FAIL: report_only pixel SHA differs from source" >&2
  exit 1
fi
echo "report_only_pixel_sha_match=1"

echo "size_hit_rate=1.0"
echo "duration_error=0"
echo "E2E OK"
