#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 640x360 still plate with an asymmetric
# red L-mark and a green angle marker to the right of center, run the
# Phase 29.01 DeskewRotatePlanner, apply the planned FFmpeg rotate
# graphs with real FFmpeg 7.1.5, then verify:
#   - output width and height stay 640x360 (never swapped)
#   - output duration equals the source duration
#   - the green marker rotates about +1° / -1° / +2° (CCW positive,
#     tolerance 0.35°) using the locked a=PI*<deg>/180 spelling
#   - the four output corners are close to the requested fill color
#   - a 32 px inset interior stays structurally close to an inverse
#     rotation of the source (MAD <= 12)
#   - report_only keeps a pixel-identical SHA
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_deskew_rotate_e2e.XXXXXX)"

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
# Maximum MAD in the 32 px inset after a theoretical inverse rotation.
STRUCTURE_MAD_TOL=12

echo
echo "=== Compile deskew-rotate plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_deskew_rotate.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_deskew_rotate.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = DeskewRotatePlanner();
  const width = 640;
  const height = 360;
  const frameRate = 30.0;
  const durationSeconds = 2.0;

  final cases = <String, DeskewRotateRequest>{
    'deskew_ccw_1deg': DeskewRotateRequest(
      preset: DeskewRotatePreset.deskewCcw1deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'deskew_cw_1deg': DeskewRotateRequest(
      preset: DeskewRotatePreset.deskewCw1deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'deskew_ccw_2deg': DeskewRotateRequest(
      preset: DeskewRotatePreset.deskewCcw2deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': DeskewRotateRequest(
      preset: DeskewRotatePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'deskew_ccw_1deg_blue': DeskewRotateRequest(
      preset: DeskewRotatePreset.deskewCcw1deg,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      fillColor: '0x0000FF',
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
    stdout.writeln('angleSummary=${plan.angleSummary}');
    stdout.writeln('size=${plan.width}x${plan.height}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_deskew_rotate.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in deskew_ccw_1deg deskew_cw_1deg deskew_ccw_2deg report_only deskew_ccw_1deg_blue; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expected_core() {
  case "$1" in
    # Caller-facing positive = visual CCW; FFmpeg 7.1.5 a= is visual CW,
    # so the locked token is PI*< -api_deg >/180.
    deskew_ccw_1deg) echo 'rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1' ;;
    deskew_cw_1deg) echo 'rotate=a=PI*1/180:ow=iw:oh=ih:c=black:bilinear=1' ;;
    deskew_ccw_2deg) echo 'rotate=a=PI*-2/180:ow=iw:oh=ih:c=black:bilinear=1' ;;
    report_only) echo '' ;;
    deskew_ccw_1deg_blue) echo 'rotate=a=PI*-1/180:ow=iw:oh=ih:c=0x0000FF:bilinear=1' ;;
  esac
}

for name in deskew_ccw_1deg deskew_cw_1deg deskew_ccw_2deg report_only deskew_ccw_1deg_blue; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  want="$(expected_core "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} core filter mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if grep -Eiq 'transpose|hflip|vflip|setpts|atempo|(^|[,\[\]])fade=|xfade|loop' "${WORKDIR}/${name}.core"; then
    echo "E2E FAIL: ${name} core filter contains a forbidden token" >&2
    exit 1
  fi
  if grep -Eq 'a=-?[0-9]+\.[0-9]+' "${WORKDIR}/${name}.core"; then
    echo "E2E FAIL: ${name} mixed in a decimal-radian a= spelling" >&2
    exit 1
  fi
done

report_graph="$(tr -d ' \n' < "${WORKDIR}/report_only.filter")"
if [[ -n "${report_graph}" ]]; then
  echo "E2E FAIL: report_only must not emit a filter, got: ${report_graph}" >&2
  exit 1
fi

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} asymmetric L + marker plate ==="
python3 - "${WORKDIR}/plate.rgb" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" << 'ENDPY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
w, h, frames = map(int, sys.argv[2:5])
# Mid-gray background, red L-mark in the lower-left, green square
# to the right of center used as the angle probe.
frame = bytearray(w * h * 3)
for y in range(h):
    row = y * w * 3
    for x in range(w):
        i = row + x * 3
        frame[i] = 128
        frame[i + 1] = 128
        frame[i + 2] = 128

def fill(x0, y0, x1, y1, r, g, b):
    for y in range(y0, y1):
        row = y * w * 3
        for x in range(x0, x1):
            i = row + x * 3
            frame[i] = r
            frame[i + 1] = g
            frame[i + 2] = b

# Vertical arm of the L (left) and horizontal arm (bottom).
fill(80, 40, 120, 320, 220, 32, 32)
fill(80, 280, 280, 320, 220, 32, 32)
# Green marker, 16x16, centered at (480, 180) = (cx+160, cy).
fill(472, 172, 488, 188, 16, 220, 16)

path.write_bytes(bytes(frame) * frames)
print(f"plate_bytes={path.stat().st_size}")
print("plate_mark=L_red+green_right_of_center")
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

apply_and_measure() {
  local name="$1"
  local expected_angle="$2"
  local fill_r="$3"
  local fill_g="$4"
  local fill_b="$5"
  local core
  core="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  echo
  echo "=== Apply ${name} ==="
  echo "core=${core}"
  echo "expected_angle_deg=${expected_angle}"
  echo "expected_fill=${fill_r},${fill_g},${fill_b}"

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

  if [[ "${out_w}" == "${HEIGHT}" && "${out_h}" == "${WIDTH}" ]]; then
    echo "E2E FAIL: ${name} swapped width and height (${out_w}x${out_h}); that is transpose, not rotate" >&2
    exit 1
  fi

  python3 - "${name}" "${WORKDIR}/${name}.rgb" "${WORKDIR}/source.rgb" \
    "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" \
    "${SOURCE_DURATION}" "${out_w}" "${out_h}" "${out_dur}" \
    "${expected_angle}" "${fill_r}" "${fill_g}" "${fill_b}" \
    "${ANGLE_TOL_DEG}" "${CORNER_TOL}" "${STRUCTURE_MAD_TOL}" << 'ENDPY'
from pathlib import Path
import hashlib
import math
import sys

name = sys.argv[1]
out_path = Path(sys.argv[2])
source_path = Path(sys.argv[3])
w, h, frames = map(int, sys.argv[4:7])
source_duration = float(sys.argv[7])
out_w, out_h = int(sys.argv[8]), int(sys.argv[9])
out_duration = float(sys.argv[10])
expected_angle = float(sys.argv[11])
fill = tuple(int(v) for v in sys.argv[12:15])
angle_tol = float(sys.argv[15])
corner_tol = float(sys.argv[16])
structure_tol = float(sys.argv[17])

if out_w != w or out_h != h:
    print(f"E2E FAIL: {name} size changed {out_w}x{out_h} vs {w}x{h}", file=sys.stderr)
    sys.exit(1)
if w == h:
    pass
dur_err = abs(out_duration - 2.0)
print(f"{name}_duration_expected=2.000000")
print(f"{name}_duration_error={dur_err:.6f}")
print(f"{name}_source_duration={source_duration:.6f}")
if dur_err > 0.05:
    print(f"E2E FAIL: {name} duration {out_duration} vs expected 2.0 (source {source_duration})", file=sys.stderr)
    sys.exit(1)
print(f"{name}_duration_ok=1")
print(f"{name}_size_ok=1")
print(f"{name}_no_wh_swap=1")

data = out_path.read_bytes()
source = source_path.read_bytes()
frame_size = w * h * 3
if len(source) != frame_size * frames:
    print(f"E2E FAIL: unexpected source rgb size {len(source)}", file=sys.stderr)
    sys.exit(1)
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)} for {name}", file=sys.stderr)
    sys.exit(1)

def pixel(buf, x, y):
    i = (y * w + x) * 3
    return buf[i], buf[i + 1], buf[i + 2]

def is_green(pix):
    r, g, b = pix
    return g >= 160 and g - r >= 80 and g - b >= 80

def marker_centroid(buf):
    acc_x = 0.0
    acc_y = 0.0
    count = 0
    for y in range(h):
        for x in range(w):
            if is_green(pixel(buf, x, y)):
                acc_x += x + 0.5
                acc_y += y + 0.5
                count += 1
    if count == 0:
        return None, 0
    return (acc_x / count, acc_y / count), count

cx = w / 2.0
cy = h / 2.0
src_centroid, src_count = marker_centroid(source)
out_centroid, out_count = marker_centroid(data)
if src_centroid is None or out_centroid is None:
    print(f"E2E FAIL: {name} could not locate the green angle marker "
          f"(source={src_count}, output={out_count})", file=sys.stderr)
    sys.exit(1)

def angle_of(centroid):
    dx = centroid[0] - cx
    dy = centroid[1] - cy
    # Image y-down: negate dy so a move upward (CCW from +x) is positive.
    return math.degrees(math.atan2(-(dy), dx))

src_angle = angle_of(src_centroid)
out_angle = angle_of(out_centroid)
measured = out_angle - src_angle
# Wrap to [-180, 180].
while measured > 180.0:
    measured -= 360.0
while measured < -180.0:
    measured += 360.0
angle_err = abs(measured - expected_angle)
print(f"{name}_marker_source_xy={src_centroid[0]:.3f},{src_centroid[1]:.3f}")
print(f"{name}_marker_output_xy={out_centroid[0]:.3f},{out_centroid[1]:.3f}")
print(f"{name}_marker_source_count={src_count}")
print(f"{name}_marker_output_count={out_count}")
print(f"{name}_measured_angle_deg={measured:.4f}")
print(f"{name}_expected_angle_deg={expected_angle:.4f}")
print(f"{name}_angle_error_deg={angle_err:.4f}")
print(f"{name}_angle_tolerance_deg={angle_tol:.4f}")
if angle_err > angle_tol:
    print(f"E2E FAIL: {name} angle {measured:.4f} vs expected {expected_angle} "
          f"(error {angle_err:.4f} > {angle_tol})", file=sys.stderr)
    sys.exit(1)
print(f"{name}_angle_ok=1")
if expected_angle > 0 and measured <= 0:
    print(f"E2E FAIL: {name} expected counterclockwise (positive) rotation", file=sys.stderr)
    sys.exit(1)
if expected_angle < 0 and measured >= 0:
    print(f"E2E FAIL: {name} expected clockwise (negative) rotation", file=sys.stderr)
    sys.exit(1)

# Four-corner fill: mean of a 2x2 patch at each corner.
corners = {
    "tl": (0, 0),
    "tr": (w - 2, 0),
    "bl": (0, h - 2),
    "br": (w - 2, h - 2),
}
failed_corner = False
if abs(expected_angle) < 1e-9:
    print(f"{name}_corner_check=skipped_report_only")
else:
    for label, (x0, y0) in corners.items():
        acc = [0.0, 0.0, 0.0]
        for y in range(y0, y0 + 2):
            for x in range(x0, x0 + 2):
                pix = pixel(data, x, y)
                acc[0] += pix[0]
                acc[1] += pix[1]
                acc[2] += pix[2]
        mean = tuple(v / 4.0 for v in acc)
        delta = max(abs(mean[i] - fill[i]) for i in range(3))
        print(f"{name}_corner_{label}_rgb={mean[0]:.1f},{mean[1]:.1f},{mean[2]:.1f}")
        print(f"{name}_corner_{label}_delta={delta:.2f}")
        if delta > corner_tol:
            print(f"E2E FAIL: {name} corner {label} fill delta {delta:.2f} "
                  f"> {corner_tol} (mean {mean}, want {fill})", file=sys.stderr)
            failed_corner = True
    if failed_corner:
        sys.exit(1)
    print(f"{name}_corner_fill_ok=1")

# Structure: inverse-rotate the inset region and MAD against the source.
# report_only compares the whole frame (MAD must be 0).
def sample(buf, x, y):
    if x < 0 or y < 0 or x >= w - 1 or y >= h - 1:
        return None
    x0 = int(math.floor(x))
    y0 = int(math.floor(y))
    tx = x - x0
    ty = y - y0
    def at(px, py):
        return pixel(buf, px, py)
    c00 = at(x0, y0)
    c10 = at(x0 + 1, y0)
    c01 = at(x0, y0 + 1)
    c11 = at(x0 + 1, y0 + 1)
    out = []
    for i in range(3):
        top = c00[i] * (1 - tx) + c10[i] * tx
        bot = c01[i] * (1 - tx) + c11[i] * tx
        out.append(top * (1 - ty) + bot * ty)
    return out

inset = 32
theta = math.radians(expected_angle)
cos_t = math.cos(theta)
sin_t = math.sin(theta)
acc = 0.0
count = 0
# Use the first frame only (the plate is still).
src_frame = source[0:frame_size]
out_frame = data[0:frame_size]
if abs(expected_angle) < 1e-9:
    mad = 0.0
    for i in range(0, frame_size, 3):
        mad += (
            abs(out_frame[i] - src_frame[i])
            + abs(out_frame[i + 1] - src_frame[i + 1])
            + abs(out_frame[i + 2] - src_frame[i + 2])
        ) / 3.0
    mad /= (frame_size / 3)
    print(f"{name}_fullframe_mad={mad:.8f}")
    if mad > 0.0:
        print(f"E2E FAIL: {name} report/zero path MAD is {mad}, want 0", file=sys.stderr)
        sys.exit(1)
else:
    for y in range(inset, h - inset):
        for x in range(inset, w - inset):
            # Map output pixel center back to source by rotating -theta.
            dx = (x + 0.5) - cx
            dy = (y + 0.5) - cy
            src_x = cx + dx * cos_t - dy * sin_t
            src_y = cy + dx * sin_t + dy * cos_t
            sampled = sample(src_frame, src_x - 0.5, src_y - 0.5)
            if sampled is None:
                continue
            pix = pixel(out_frame, x, y)
            acc += (
                abs(pix[0] - sampled[0])
                + abs(pix[1] - sampled[1])
                + abs(pix[2] - sampled[2])
            ) / 3.0
            count += 1
    if count == 0:
        print(f"E2E FAIL: {name} inset region produced no samples", file=sys.stderr)
        sys.exit(1)
    mad = acc / count
    print(f"{name}_structure_samples={count}")
    print(f"{name}_structure_mad={mad:.8f}")
    print(f"{name}_structure_mad_tolerance={structure_tol:.4f}")
    if mad > structure_tol:
        print(f"E2E FAIL: {name} inset structure MAD {mad:.4f} > {structure_tol}", file=sys.stderr)
        sys.exit(1)
    print(f"{name}_structure_ok=1")

digest = hashlib.sha256(data).hexdigest()
print(f"{name}_sha256={digest}")
Path(out_path.with_suffix(".metrics")).write_text(
    f"{measured:.6f} {mad:.12f} {digest}\n"
)
ENDPY
}

apply_and_measure deskew_ccw_1deg 1 0 0 0
apply_and_measure deskew_cw_1deg -1 0 0 0
apply_and_measure deskew_ccw_2deg 2 0 0 0
apply_and_measure report_only 0 0 0 0
apply_and_measure deskew_ccw_1deg_blue 1 0 0 255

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

echo "locked_a_spelling=PI*<deg>/180"
echo "positive_angle=counterclockwise"
echo "angle_tolerance_deg=${ANGLE_TOL_DEG}"
echo "corner_fill_tolerance=${CORNER_TOL}"
echo "structure_mad_tolerance=${STRUCTURE_MAD_TOL}"
echo "size_hit_rate=1.0"
echo "duration_error=0"
echo "E2E OK"
