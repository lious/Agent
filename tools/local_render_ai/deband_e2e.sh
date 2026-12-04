#!/usr/bin/env bash
# Synthesize a reproducible banding plate (smooth horizontal luma
# gradient, then 8-DN posterize) with a hard flat step and a fixed
# red color chip, run the Increment 29.03 deband planner, apply the
# planned deband filter with real FFmpeg 7.1.5, then measure that
# apply presets lower the documented banding-concentration metric
# (mean(dY^2) / mean(|dY|) of horizontal first differences in the
# gradient ROI) without smearing the far flat step or moving the
# color chip, and that report_only does not change any pixel.
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_deband_e2e.XXXXXX)"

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

# Far-plateau peak-to-peak must stay at or below this 8-bit luma
# threshold (the plateaus sit >= 35 px from the hard step, outside
# even the strong_deband range of 32).
FLAT_STEP_PTP_MAX=1
# Hard-edge luma delta (x=271 vs x=269) must stay at or above this
# value so the 40|200 step is not smeared into a blur.
HARD_EDGE_MIN=159
# Minimum measurable banding-concentration span (subtle - strong).
CONC_SPAN_MIN=0.10
echo "flat_step_ptp_max=${FLAT_STEP_PTP_MAX}"
echo "hard_edge_min=${HARD_EDGE_MIN}"
echo "conc_span_min=${CONC_SPAN_MIN}"

echo
echo "=== Compile deband plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_deband.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_deband.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = DebandPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, DebandRequest>{
    'subtle_deband': DebandRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'subtle_deband',
    ),
    'medium_deband': DebandRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'medium_deband',
    ),
    'strong_deband': DebandRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'strong_deband',
    ),
    'report_only': DebandRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    if (!plan.ok) {
      stderr.writeln('planner failed for ${entry.key}: ${plan.errorCode}');
      exit(1);
    }
    File('$outDir/${entry.key}.filter').writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json').writeAsStringSync(
      '${plan.toCanonicalJsonString()}\n',
    );
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('planeThr1=${plan.planeThr1}');
    stdout.writeln('planeThr2=${plan.planeThr2}');
    stdout.writeln('planeThr3=${plan.planeThr3}');
    stdout.writeln('planeThr4=${plan.planeThr4}');
    stdout.writeln('range=${plan.range}');
    stdout.writeln('blur=${plan.blur}');
    stdout.writeln('coupling=${plan.coupling}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('frameCount=${plan.frameCount}');
    stdout.writeln('canonicalHash=${plan.canonicalHash}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln(
      'diagnostics=${plan.diagnostics.map((item) => item.code).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_deband.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in subtle_deband medium_deband strong_deband report_only; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

graph="$(tr -d ' \n' < "${WORKDIR}/report_only.filter")"
if [[ -n "${graph}" ]]; then
  echo "E2E FAIL: report_only must not emit a filter, got: ${graph}" >&2
  exit 1
fi

echo
echo "=== Synthesize 320x180 posterized gradient with a hard step and red chip ==="
python3 - "${WORKDIR}/source.rgb" << 'SPY'
from pathlib import Path
import sys

w, h, frames = 320, 180, 48
step = 8
frame = bytearray()
for y in range(h):
    for x in range(w):
        if 8 <= x < 24 and 8 <= y < 24:
            frame += bytes((255, 0, 0))
        elif x >= 220:
            v = 40 if x < 270 else 200
            frame += bytes((v, v, v))
        else:
            t = x / 219
            smooth = 16 + t * (240 - 16)
            q = int(round(smooth / step) * step)
            q = max(0, min(255, q))
            frame += bytes((q, q, q))
Path(sys.argv[1]).write_bytes(bytes(frame) * frames)
print("source_bytes={}".format(len(frame) * frames))
print("source_frames=48")
print("source_size=320x180")
print("source_posterize_step=8")
print("source_gradient=x0_219_luma_16_to_240")
print("source_hard_step=x270_luma_40_200")
print("marker=8,8,24,24")
print("banding_roi=30,40,200,160")
print("flat_left_roi=220,40,236,160")
print("flat_right_roi=305,40,320,160")
SPY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 320x180 -r 24 -i "${WORKDIR}/source.rgb" \
  -c:v libx264 -preset veryfast -crf 0 -pix_fmt yuv444p \
  "${WORKDIR}/source.mkv"

if [[ ! -s "${WORKDIR}/source.mkv" ]]; then
  echo "E2E FAIL: source.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -of default=nw=1 "${WORKDIR}/source.mkv"

SOURCE_HASH="$(sha256sum "${WORKDIR}/source.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"

measure_rgb() {
  local path="$1"
  local name="$2"
  python3 - "${path}" "${name}" << 'MPY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
name = sys.argv[2]
data = path.read_bytes()
w, h, frames = 320, 180, 48
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)

def luma(r, g, b):
    return 0.299 * r + 0.587 * g + 0.114 * b

# Mid-frame (frame 24) is representative; all frames are identical.
base = 24 * frame_size

def sample(x, y):
    i = base + y * w * 3 + x * 3
    return luma(data[i], data[i + 1], data[i + 2])

# Banding concentration in the posterized-gradient ROI (away from the
# red chip and the hard step): mean(dY^2) / mean(|dY|). A banded
# ramp concentrates variation in a few large jumps, so the score
# falls as deband fills in intermediate levels.
diffs = []
unique = set()
for y in range(40, 160):
    prev = sample(30, y)
    unique.add(int(round(prev)))
    for x in range(31, 200):
        value = sample(x, y)
        unique.add(int(round(value)))
        diffs.append(value - prev)
        prev = value
n = len(diffs)
tv = sum(abs(d) for d in diffs) / n
l2 = sum(d * d for d in diffs) / n
conc = l2 / (tv + 1e-12)
unique_levels = len(unique)

def roi_ptp(x0, y0, x1, y1):
    vals = [sample(x, y) for y in range(y0, y1) for x in range(x0, x1)]
    return max(vals) - min(vals)

flat_left_ptp = roi_ptp(220, 40, 236, 160)
flat_right_ptp = roi_ptp(305, 40, 320, 160)
flat_ptp = max(flat_left_ptp, flat_right_ptp)

# Intermediate pixels in the hard-step neighborhood, plus the
# two-pixel edge delta, must show the 40|200 step is not smeared.
inter = 0
edges = []
for y in range(40, 160):
    for x in range(266, 275):
        value = sample(x, y)
        if 50 < value < 190:
            inter += 1
    edges.append(abs(sample(271, y) - sample(269, y)))
edge_delta = sum(edges) / len(edges)

# Marker bbox: red pixels in the expected patch across every frame.
bboxes = []
for fi in range(frames):
    fbase = fi * frame_size
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        row = fbase + y * w * 3
        for x in range(w):
            i = row + x * 3
            r, g, b = data[i], data[i + 1], data[i + 2]
            if 8 <= x < 24 and 8 <= y < 24:
                if r >= g + 40 and r >= b + 40 and r >= 80:
                    if x < min_x:
                        min_x = x
                    if y < min_y:
                        min_y = y
                    if x > max_x:
                        max_x = x
                    if y > max_y:
                        max_y = y
    bboxes.append((min_x, min_y, max_x + 1, max_y + 1) if max_x >= 0 else None)

digest = hashlib.sha256(data).hexdigest()
print(f"{name}_banding_conc={conc:.8f}")
print(f"{name}_unique_levels={unique_levels}")
print(f"{name}_flat_left_ptp={flat_left_ptp:.8f}")
print(f"{name}_flat_right_ptp={flat_right_ptp:.8f}")
print(f"{name}_flat_step_ptp={flat_ptp:.8f}")
print(f"{name}_hard_edge_delta={edge_delta:.8f}")
print(f"{name}_hard_inter_pixels={inter}")
print(f"{name}_sha256={digest}")

unique_boxes = sorted({b for b in bboxes})
print(f"{name}_marker_bboxes={unique_boxes}")
if any(b is None for b in bboxes):
    print(f"E2E FAIL: {name} lost the red marker on at least one frame", file=sys.stderr)
    sys.exit(1)
if unique_boxes != [(8, 8, 24, 24)]:
    print(f"E2E FAIL: {name} marker moved: {unique_boxes}", file=sys.stderr)
    sys.exit(1)
print(f"{name}_marker_stable=1")

Path(path.with_suffix(".metrics")).write_text(
    f"{conc:.12f} {unique_levels} {flat_ptp:.12f} {edge_delta:.12f} {inter} {digest}\n"
)
MPY
}

echo
echo "=== Source-clip baseline (pre-deband) ==="
measure_rgb "${WORKDIR}/source.rgb" "source"
SOURCE_CONC="$(awk '{print $1}' "${WORKDIR}/source.metrics")"
SOURCE_UNIQUE="$(awk '{print $2}' "${WORKDIR}/source.metrics")"
SOURCE_FLAT="$(awk '{print $3}' "${WORKDIR}/source.metrics")"
SOURCE_EDGE="$(awk '{print $4}' "${WORKDIR}/source.metrics")"
SOURCE_INTER="$(awk '{print $5}' "${WORKDIR}/source.metrics")"
echo "source_banding_conc_value=${SOURCE_CONC}"
echo "source_unique_levels_value=${SOURCE_UNIQUE}"
echo "source_flat_step_ptp_value=${SOURCE_FLAT}"
echo "source_hard_edge_delta_value=${SOURCE_EDGE}"

apply_and_measure() {
  local name="$1"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  if [[ -z "${vf}" ]]; then
    cp "${WORKDIR}/source.rgb" "${WORKDIR}/${name}.rgb"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s 320x180 -r 24 -i "${WORKDIR}/source.rgb" \
      -vf "${vf}" \
      -frames:v 48 -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
  fi
  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  measure_rgb "${WORKDIR}/${name}.rgb" "${name}"
  local conc unique flat edge inter hash
  conc="$(awk '{print $1}' "${WORKDIR}/${name}.metrics")"
  unique="$(awk '{print $2}' "${WORKDIR}/${name}.metrics")"
  flat="$(awk '{print $3}' "${WORKDIR}/${name}.metrics")"
  edge="$(awk '{print $4}' "${WORKDIR}/${name}.metrics")"
  inter="$(awk '{print $5}' "${WORKDIR}/${name}.metrics")"
  hash="$(awk '{print $6}' "${WORKDIR}/${name}.metrics")"
  echo "${name}_banding_conc_value=${conc}"
  echo "${name}_unique_levels_value=${unique}"
  echo "${name}_flat_step_ptp_value=${flat}"
  echo "${name}_hard_edge_delta_value=${edge}"
  echo "${name}_rgb_sha256=${hash}"

  python3 - "${name}" "${SOURCE_HASH}" "${SOURCE_CONC}" "${SOURCE_UNIQUE}" \
    "${SOURCE_FLAT}" "${SOURCE_EDGE}" "${SOURCE_INTER}" \
    "${conc}" "${unique}" "${flat}" "${edge}" "${inter}" "${hash}" \
    "${FLAT_STEP_PTP_MAX}" "${HARD_EDGE_MIN}" << 'CPY'
import sys

(name, source_hash, source_conc, source_unique, source_flat, source_edge,
 source_inter, conc, unique, flat, edge, inter, hash_, flat_max,
 edge_min) = sys.argv[1:]
source_conc = float(source_conc)
source_unique = int(source_unique)
source_flat = float(source_flat)
source_edge = float(source_edge)
source_inter = int(source_inter)
conc = float(conc)
unique = int(unique)
flat = float(flat)
edge = float(edge)
inter = int(inter)
flat_max = float(flat_max)
edge_min = float(edge_min)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

if name == "report_only":
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect(abs(conc - source_conc) < 1e-12, f"{name} banding conc moved: {conc} vs {source_conc}")
    expect(unique == source_unique, f"{name} unique levels moved: {unique} vs {source_unique}")
    expect(abs(flat - source_flat) < 1e-12, f"{name} flat ptp moved: {flat} vs {source_flat}")
    expect(abs(edge - source_edge) < 1e-12, f"{name} hard edge moved: {edge} vs {source_edge}")
    print(f"{name}_pixels_unchanged=1")
else:
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(conc < source_conc, f"{name} banding conc did not fall: {conc} vs {source_conc}")
    expect(unique > source_unique, f"{name} unique gradient levels did not rise: {unique} vs {source_unique}")
    expect(flat <= flat_max, f"{name} flat-step smear {flat} exceeded threshold {flat_max}")
    expect(edge >= edge_min, f"{name} hard-edge delta {edge} fell below {edge_min}")
    expect(inter == 0, f"{name} smeared the hard step with {inter} intermediate pixels")
    print(f"{name}_banding_conc_delta={conc - source_conc:.8f}")
    print(f"{name}_unique_levels_delta={unique - source_unique}")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_flat_step_ok=1")
    print(f"{name}_hard_edge_ok=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
CPY
}

apply_and_measure subtle_deband
apply_and_measure medium_deband
apply_and_measure strong_deband
apply_and_measure report_only

echo
echo "=== Intensity order on the posterized gradient ==="
python3 - \
  "$(awk '{print $1}' "${WORKDIR}/subtle_deband.metrics")" \
  "$(awk '{print $1}' "${WORKDIR}/medium_deband.metrics")" \
  "$(awk '{print $1}' "${WORKDIR}/strong_deband.metrics")" \
  "${SOURCE_CONC}" \
  "${CONC_SPAN_MIN}" << 'OPY'
import sys

subtle, medium, strong, source, span_min = map(float, sys.argv[1:])
print(f"order_banding_conc_source={source:.8f}")
print(f"order_banding_conc_subtle={subtle:.8f}")
print(f"order_banding_conc_medium={medium:.8f}")
print(f"order_banding_conc_strong={strong:.8f}")
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

expect(subtle < source, f"subtle conc ({subtle}) should be below source ({source})")
expect(medium < subtle, f"medium conc ({medium}) should be below subtle ({subtle})")
expect(strong < medium, f"strong conc ({strong}) should be below medium ({medium})")
span = subtle - strong
expect(span > span_min, f"subtle-to-strong banding-conc span too small: {span}")
print(f"banding_conc_span_subtle_to_strong={span:.8f}")
if failed:
    sys.exit(1)
print("deband_intensity_order_ok=1")
OPY

echo
echo "E2E OK"
