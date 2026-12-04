#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 640x360 plate with an asymmetric red L-mark,
# a green angle marker to the right of center, and a moving top tick so
# the first and last frames differ, run the Phase 30.01
# ExpandRotatePlanner, apply the planned FFmpeg rotate graphs with real
# FFmpeg 7.1.5, then verify:
#   - expand_ccw_30deg / expand_cw_30deg output 736x632
#   - expand_ccw_45deg output 708x708
#   - output duration equals the source duration (error 0)
#   - the green marker stays inside the expanded frame and rotates
#     about +30° / -30° / +45° (API positive = visual CCW,
#     tolerance 0.35°) using the locked a=PI*<ffmpeg_deg>/180 spelling
#   - the four output corners are close to the requested fill color
#   - report_only keeps a pixel-identical SHA and 640x360 size
#   - a 0° request and a 90° request emit empty graphs and are never
#     rendered as a rotated film
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_expand_rotate_e2e.XXXXXX)"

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

WIDTH=640
HEIGHT=360
FPS=30
DURATION=2
SOURCE_FRAMES=60
# Angle error tolerance, in degrees, for the green-marker measurement.
ANGLE_TOL_DEG=0.35
# Maximum mean per-channel delta at a 2x2 corner patch vs the fill color.
CORNER_TOL=16

echo
echo "=== Compile expand-rotate plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_expand_rotate.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_expand_rotate.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ExpandRotatePlanner();
  const width = 640;
  const height = 360;
  const frameRate = 30.0;
  const durationSeconds = 2.0;

  final cases = <String, ExpandRotateRequest>{
    'expand_ccw_30deg': ExpandRotateRequest(
      preset: ExpandRotatePreset.expandCcw30deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'expand_cw_30deg': ExpandRotateRequest(
      preset: ExpandRotatePreset.expandCw30deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'expand_ccw_45deg': ExpandRotateRequest(
      preset: ExpandRotatePreset.expandCcw45deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': ExpandRotateRequest(
      preset: ExpandRotatePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'zero_deg': ExpandRotateRequest(
      preset: ExpandRotatePreset.expandCcw30deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      angleDegrees: 0.0,
    ),
    'right_angle_90': ExpandRotateRequest(
      preset: ExpandRotatePreset.expandCcw30deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      angleDegrees: 90.0,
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
    stdout.writeln('angleExpression=${plan.angleExpression}');
    stdout.writeln('appliedAngleDegrees=${plan.appliedAngleDegrees}');
    stdout.writeln('direction=${plan.direction.id}');
    stdout.writeln('fillColor=${plan.fillColor}');
    stdout.writeln('bilinear=${plan.bilinear}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode?.name ?? ""}');
    stdout.writeln('sourceDurationSeconds=${plan.sourceDurationSeconds}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('sourceSize=${plan.sourceWidth}x${plan.sourceHeight}');
    stdout.writeln('outputSize=${plan.outputWidth}x${plan.outputHeight}');
    stdout.writeln('angleSummary=${plan.angleSummary}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_expand_rotate.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in expand_ccw_30deg expand_cw_30deg expand_ccw_45deg report_only zero_deg right_angle_90; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expected_core() {
  case "$1" in
    # Caller-facing positive = visual CCW; FFmpeg 7.1.5 a= is visual CW,
    # so the locked token is PI*< -api_deg >/180. ow/oh are even literals.
    expand_ccw_30deg) echo 'rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1' ;;
    expand_cw_30deg) echo 'rotate=a=PI*30/180:ow=736:oh=632:c=black:bilinear=1' ;;
    expand_ccw_45deg) echo 'rotate=a=PI*-45/180:ow=708:oh=708:c=black:bilinear=1' ;;
    report_only) echo '' ;;
    zero_deg) echo '' ;;
    right_angle_90) echo '' ;;
  esac
}

for name in expand_ccw_30deg expand_cw_30deg expand_ccw_45deg report_only zero_deg right_angle_90; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  want="$(expected_core "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} core filter mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if grep -Eiq 'transpose|hflip|vflip|setpts|atempo|(^|[,\[\]])fade=|xfade|loop|rotw|roth|hypot|ow=iw|oh=ih' "${WORKDIR}/${name}.core"; then
    echo "E2E FAIL: ${name} core filter contains a forbidden token" >&2
    exit 1
  fi
  if grep -Eq 'a=-?[0-9]+\.[0-9]+' "${WORKDIR}/${name}.core"; then
    echo "E2E FAIL: ${name} mixed in a decimal-radian a= spelling" >&2
    exit 1
  fi
done

for name in report_only zero_deg right_angle_90; do
  graph="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ -n "${graph}" ]]; then
    echo "E2E FAIL: ${name} must not emit a filter, got: ${graph}" >&2
    exit 1
  fi
done

zero_ok="$(python3 - << PY
import json
from pathlib import Path
p = json.loads(Path("${WORKDIR}/zero_deg.json").read_text())
err = p['errorCode'] or ""
warns = ",".join(w["code"] for w in p["warnings"])
print(f"{p['ok']}|{err}|{warns}")
PY
)"
echo "zero_deg_plan=${zero_ok}"
if [[ "${zero_ok}" != "True||zero_angle_empty" ]]; then
  echo "E2E FAIL: 0 degree plan must be ok with zero_angle_empty, got ${zero_ok}" >&2
  exit 1
fi

right_ok="$(python3 - << PY
import json
from pathlib import Path
p = json.loads(Path("${WORKDIR}/right_angle_90.json").read_text())
err = p['errorCode'] or ""
print(f"{p['ok']}|{err}|{p['outputWidth']}x{p['outputHeight']}")
PY
)"
echo "right_angle_90_plan=${right_ok}"
if [[ "${right_ok}" != "False|rightAngleUseOrientationOrFlip|640x360" ]]; then
  echo "E2E FAIL: 90 degree plan must fail with rightAngleUseOrientationOrFlip and keep 640x360, got ${right_ok}" >&2
  exit 1
fi

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} asymmetric L + marker plate (animated tick) ==="
python3 - "${WORKDIR}/plate.rgb" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" << 'ENDPY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
w, h, frames = map(int, sys.argv[2:5])
# Mid-gray background, red L-mark in the lower-left, green square
# to the right of center used as the angle probe. A moving white tick
# on the top edge makes the first and last frames differ.
base = bytearray(w * h * 3)
for y in range(h):
    row = y * w * 3
    for x in range(w):
        i = row + x * 3
        base[i] = 128
        base[i + 1] = 128
        base[i + 2] = 128

def fill(buf, x0, y0, x1, y1, r, g, b):
    for y in range(y0, y1):
        row = y * w * 3
        for x in range(x0, x1):
            i = row + x * 3
            buf[i] = r
            buf[i + 1] = g
            buf[i + 2] = b

# Vertical arm of the L (left) and horizontal arm (bottom).
fill(base, 80, 40, 120, 320, 220, 32, 32)
fill(base, 80, 280, 280, 320, 220, 32, 32)
# Green marker, 16x16, centered at (480, 180) = (cx+160, cy).
fill(base, 472, 172, 488, 188, 16, 220, 16)

payload = bytearray()
for n in range(frames):
    frame = bytearray(base)
    tick_x = 40 + n
    fill(frame, tick_x, 8, tick_x + 8, 16, 240, 240, 240)
    payload.extend(frame)

path.write_bytes(bytes(payload))
print(f"plate_bytes={path.stat().st_size}")
print("plate_mark=L_red+green_right_of_center+moving_tick")
ENDPY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/plate.rgb" \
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

# Confirm first and last source frames differ (not a solid still).
python3 - "${WORKDIR}/source.rgb" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" << 'ENDPY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
w, h, frames = map(int, sys.argv[2:5])
data = path.read_bytes()
frame_len = w * h * 3
first = data[0:frame_len]
last = data[(frames - 1) * frame_len:frames * frame_len]
# Four corners of the first frame must not all be the same color
# (the brief forbids a solid plate with identical corners).
corners = [
    tuple(first[0:3]),
    tuple(first[(w - 1) * 3:(w - 1) * 3 + 3]),
    tuple(first[(h - 1) * w * 3:(h - 1) * w * 3 + 3]),
    tuple(first[((h - 1) * w + (w - 1)) * 3:((h - 1) * w + (w - 1)) * 3 + 3]),
]
print(f"source_first_sha256={hashlib.sha256(first).hexdigest()}")
print(f"source_last_sha256={hashlib.sha256(last).hexdigest()}")
print(f"source_first_last_differ={int(first != last)}")
print(f"source_corner_colors={corners}")
if first == last:
    print("E2E FAIL: first and last source frames are identical", file=sys.stderr)
    sys.exit(1)
ENDPY

apply_and_measure() {
  local name="$1"
  local expected_angle="$2"
  local expected_w="$3"
  local expected_h="$4"
  local fill_r="$5"
  local fill_g="$6"
  local fill_b="$7"
  local core
  core="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  echo
  echo "=== Apply ${name} ==="
  echo "core=${core}"
  echo "expected_angle_deg=${expected_angle}"
  echo "expected_size=${expected_w}x${expected_h}"
  echo "expected_fill=${fill_r},${fill_g},${fill_b}"

  if [[ -z "${core}" ]]; then
    # Empty graph: never render a "rotated" film. Copy the source.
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

  if [[ "${out_w}" == "${HEIGHT}" && "${out_h}" == "${WIDTH}" ]]; then
    echo "E2E FAIL: ${name} swapped width and height (${out_w}x${out_h}); that is transpose, not expand-rotate" >&2
    exit 1
  fi

  python3 - "${name}" "${WORKDIR}/${name}.rgb" "${WORKDIR}/source.rgb" \
    "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" \
    "${SOURCE_DURATION}" "${out_w}" "${out_h}" "${out_dur}" \
    "${expected_w}" "${expected_h}" \
    "${expected_angle}" "${fill_r}" "${fill_g}" "${fill_b}" \
    "${ANGLE_TOL_DEG}" "${CORNER_TOL}" << 'ENDPY'
from pathlib import Path
import hashlib
import math
import sys

name = sys.argv[1]
out_path = Path(sys.argv[2])
source_path = Path(sys.argv[3])
src_w, src_h, frames = map(int, sys.argv[4:7])
source_duration = float(sys.argv[7])
out_w, out_h = int(sys.argv[8]), int(sys.argv[9])
out_duration = float(sys.argv[10])
expected_w, expected_h = int(sys.argv[11]), int(sys.argv[12])
expected_angle = float(sys.argv[13])
fill = tuple(int(v) for v in sys.argv[14:17])
angle_tol = float(sys.argv[17])
corner_tol = float(sys.argv[18])

if out_w != expected_w or out_h != expected_h:
    print(
        f"E2E FAIL: {name} size {out_w}x{out_h} != expected {expected_w}x{expected_h}",
        file=sys.stderr,
    )
    sys.exit(1)

dur_err = abs(out_duration - 2.0)
print(f"{name}_duration_expected=2.000000")
print(f"{name}_duration_error={dur_err:.6f}")
print(f"{name}_source_duration={source_duration:.6f}")
if dur_err > 0.000500:
    print(
        f"E2E FAIL: {name} duration error {dur_err:.6f} is not 0",
        file=sys.stderr,
    )
    sys.exit(1)

data = out_path.read_bytes()
frame_len = out_w * out_h * 3
if len(data) < frame_len:
    print(f"E2E FAIL: {name} rgb is shorter than one frame", file=sys.stderr)
    sys.exit(1)
# Measure the first frame (the green marker is static).
frame = data[0:frame_len]

def px(buf, w, x, y):
    i = (y * w + x) * 3
    return buf[i], buf[i + 1], buf[i + 2]

digest = hashlib.sha256(data).hexdigest()
print(f"{name}_sha256={digest}")

# report_only / empty-graph path: no rotation, no expanded canvas.
if expected_angle == 0.0 and expected_w == src_w and expected_h == src_h:
    source = source_path.read_bytes()
    print(f"{name}_pixels_unchanged={int(data == source)}")
    if data != source:
        print(f"E2E FAIL: {name} pixels changed despite an empty graph", file=sys.stderr)
        sys.exit(1)
    Path(out_path.with_suffix(".metrics")).write_text(f"0.000000 0 {digest}\n")
    return_code = 0
    print(f"{name}_angle_measured=0.000000")
    print(f"{name}_angle_error=0.000000")
    print(f"{name}_marker_in_frame=1")
    print(f"{name}_corner_ok=1")
    sys.exit(0)

# Four corners must be close to the fill color (expanded canvas).
corner_coords = [
    (0, 0),
    (out_w - 2, 0),
    (0, out_h - 2),
    (out_w - 2, out_h - 2),
]
corner_deltas = []
for cx, cy in corner_coords:
    acc = 0.0
    n = 0
    for yy in range(cy, cy + 2):
        for xx in range(cx, cx + 2):
            sample = px(frame, out_w, xx, yy)
            acc += (
                abs(sample[0] - fill[0])
                + abs(sample[1] - fill[1])
                + abs(sample[2] - fill[2])
            ) / 3.0
            n += 1
    corner_deltas.append(acc / n)
max_corner = max(corner_deltas)
print(f"{name}_corner_deltas={','.join(f'{d:.4f}' for d in corner_deltas)}")
print(f"{name}_corner_max_delta={max_corner:.4f}")
print(f"{name}_corner_tolerance={corner_tol:.4f}")
if max_corner > corner_tol:
    print(
        f"E2E FAIL: {name} corner fill delta {max_corner:.4f} > {corner_tol}",
        file=sys.stderr,
    )
    sys.exit(1)
print(f"{name}_corner_ok=1")

# Locate the green marker centroid in the first output frame.
# Source marker is 16x16 green at (472,172)-(488,188), center (480, 180).
best = []
for y in range(out_h):
    row = y * out_w * 3
    for x in range(out_w):
        i = row + x * 3
        r, g, b = frame[i], frame[i + 1], frame[i + 2]
        if g >= 160 and g > r + 60 and g > b + 60:
            best.append((x, y))
if not best:
    print(f"E2E FAIL: {name} green marker was not found in the output", file=sys.stderr)
    sys.exit(1)
mx = sum(p[0] for p in best) / len(best)
my = sum(p[1] for p in best) / len(best)
print(f"{name}_marker_centroid={mx:.3f},{my:.3f}")
print(f"{name}_marker_samples={len(best)}")
if not (0 <= mx < out_w and 0 <= my < out_h):
    print(f"E2E FAIL: {name} marker centroid is outside the frame", file=sys.stderr)
    sys.exit(1)
print(f"{name}_marker_in_frame=1")

out_cx = (out_w - 1) / 2.0
out_cy = (out_h - 1) / 2.0
dx = mx - out_cx
dy = my - out_cy
# Visual counterclockwise angle from +x, in a y-down image.
measured = math.degrees(math.atan2(-dy, dx))
# Wrap to [-180, 180]
if measured > 180:
    measured -= 360
if measured <= -180:
    measured += 360
error = measured - expected_angle
# Wrap error too
if error > 180:
    error -= 360
if error <= -180:
    error += 360
print(f"{name}_angle_measured={measured:.6f}")
print(f"{name}_angle_expected={expected_angle:.6f}")
print(f"{name}_angle_error={error:.6f}")
print(f"{name}_angle_tolerance={angle_tol:.4f}")
if abs(error) > angle_tol:
    print(
        f"E2E FAIL: {name} angle error {error:.4f}° exceeds {angle_tol}° "
        f"(measured {measured:.4f}°, expected {expected_angle:.4f}°)",
        file=sys.stderr,
    )
    sys.exit(1)
print(f"{name}_direction_ok=1")

Path(out_path.with_suffix(".metrics")).write_text(
    f"{measured:.6f} {max_corner:.12f} {digest}\n"
)
ENDPY
}

# Rotated presets: apply and measure.
apply_and_measure expand_ccw_30deg 30 736 632 0 0 0
apply_and_measure expand_cw_30deg -30 736 632 0 0 0
apply_and_measure expand_ccw_45deg 45 708 708 0 0 0
apply_and_measure report_only 0 640 360 0 0 0

echo
echo "=== 0° and 90° requests are not rendered as a rotated film ==="
for name in zero_deg right_angle_90; do
  core="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  if [[ -n "${core}" ]]; then
    echo "E2E FAIL: ${name} unexpectedly has a core filter: ${core}" >&2
    exit 1
  fi
  echo "${name}_rotated_film_rendered=0"
  echo "${name}_empty_graph=1"
done
# Sanity: do not invoke FFmpeg rotate for those requests.
echo "zero_and_right_angle_not_rendered=1"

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

echo "locked_a_spelling=PI*<ffmpeg_deg>/180"
echo "positive_angle=counterclockwise"
echo "ffmpeg_deg=-api_deg"
echo "expand_ccw_30deg_box=736x632"
echo "expand_cw_30deg_box=736x632"
echo "expand_ccw_45deg_box=708x708"
echo "angle_tolerance_deg=${ANGLE_TOL_DEG}"
echo "corner_fill_tolerance=${CORNER_TOL}"
echo "duration_error=0"
echo "E2E OK"
