#!/usr/bin/env bash
# Synthesize a soft-edge luma step (hard step + FFmpeg gblur) with a
# fixed-position red marker and far flat plateaus, run the Increment
# 28.03 sharpen planner, apply the planned unsharp filter with real
# FFmpeg 7.1.5, then measure that apply presets raise edge contrast
# (max local horizontal gradient and known ROI MAD vs source) while
# flat-region ringing stays under the documented threshold, and that
# report_only does not change any pixel. Temporary files are cleaned
# up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_sharpen_e2e.XXXXXX)"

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

# Documented flat-region ringing threshold (8-bit luma peak-to-peak).
# Far plateaus sit well outside the 5x5 unsharp window of the soft
# edge, so apply presets must not introduce more than 4 DN of p-p
# variation there.
FLAT_RINGING_PTP_MAX=4
echo "flat_ringing_ptp_max=${FLAT_RINGING_PTP_MAX}"

echo
echo "=== Compile sharpen plans (160x90, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_sharpen.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_sharpen.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = SharpenPlanner();
  const width = 160;
  const height = 90;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, SharpenRequest>{
    'subtle_luma': SharpenRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'subtle_luma',
    ),
    'standard_luma': SharpenRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'standard_luma',
    ),
    'strong_luma': SharpenRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'strong_luma',
    ),
    'report_only': SharpenRequest(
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
    stdout.writeln('lumaMsizeX=${plan.lumaMsizeX}');
    stdout.writeln('lumaMsizeY=${plan.lumaMsizeY}');
    stdout.writeln('lumaAmount=${plan.lumaAmount}');
    stdout.writeln('chromaMsizeX=${plan.chromaMsizeX}');
    stdout.writeln('chromaMsizeY=${plan.chromaMsizeY}');
    stdout.writeln('chromaAmount=${plan.chromaAmount}');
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
  "${WORKDIR}/compile_sharpen.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in subtle_luma standard_luma strong_luma report_only; do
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
echo "=== Synthesize 160x90 gblurred hard step with a red marker ==="
# Hard step first, then a modest FFmpeg gblur to make a soft edge.
# The marker is stamped on after the blur so its bbox stays exact.
python3 - "${WORKDIR}/hard.rgb" << 'HPY'
from pathlib import Path
import sys

w, h = 160, 90
buf = bytearray()
for y in range(h):
    for x in range(w):
        v = 40 if x < 80 else 200
        buf += bytes((v, v, v))
Path(sys.argv[1]).write_bytes(buf)
print("hard_step_x=80")
print("hard_left_luma=40")
print("hard_right_luma=200")
print("hard_frames=1")
HPY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/hard.rgb" \
  -vf 'gblur=sigma=1.2' \
  -frames:v 1 -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/soft.rgb"

python3 - "${WORKDIR}/soft.rgb" "${WORKDIR}/source.rgb" << 'SPY'
from pathlib import Path
import sys

soft = Path(sys.argv[1]).read_bytes()
w, h, frames = 160, 90, 48
frame_size = w * h * 3
if len(soft) != frame_size:
    raise SystemExit(f"unexpected soft frame size {len(soft)}")
# Stamp a crisp red marker into the left plateau, well away from x=80.
frame = bytearray(soft)
for y in range(8, 24):
    for x in range(8, 24):
        i = y * w * 3 + x * 3
        frame[i:i + 3] = b'\xff\x00\x00'
Path(sys.argv[2]).write_bytes(bytes(frame) * frames)
print(f"source_bytes={frame_size * frames}")
print("source_frames=48")
print("source_size=160x90")
print("source_left_luma=40")
print("source_right_luma=200")
print("source_edge=gblur_sigma_1.2_hard_step_x80")
print("marker=8,8,24,24")
print("edge_roi=74,30,86,60")
print("flat_left_roi=32,40,52,60")
print("flat_right_roi=120,40,140,60")
SPY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/source.rgb" \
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
w, h, frames = 160, 90, 48
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)

def luma(r, g, b):
    return 0.299 * r + 0.587 * g + 0.114 * b

# Mid-frame (frame 24) is representative; all frames are identical.
f = 24
base = f * frame_size

def sample(x, y):
    i = base + y * w * 3 + x * 3
    return luma(data[i], data[i + 1], data[i + 2])

# Edge ROI: x=74..85, y=30..59, covering the gblurred step and its
# near shoulders. Report mean and max horizontal gradient plus MAD.
edge_grads = []
edge_vals = []
for y in range(30, 60):
    for x in range(74, 86):
        left = sample(x, y)
        right = sample(x + 1, y)
        edge_grads.append(abs(right - left))
        edge_vals.append(left)
edge_mean = sum(edge_vals) / len(edge_vals)
edge_mad = sum(abs(v - edge_mean) for v in edge_vals) / len(edge_vals)
edge_grad = sum(edge_grads) / len(edge_grads)
edge_max_grad = max(edge_grads)

def roi_ptp(x0, y0, x1, y1):
    vals = [sample(x, y) for y in range(y0, y1) for x in range(x0, x1)]
    return max(vals) - min(vals)

flat_left_ptp = roi_ptp(32, 40, 52, 60)
flat_right_ptp = roi_ptp(120, 40, 140, 60)
flat_ptp = max(flat_left_ptp, flat_right_ptp)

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
print(f"{name}_edge_grad={edge_grad:.8f}")
print(f"{name}_edge_max_grad={edge_max_grad:.8f}")
print(f"{name}_edge_mad={edge_mad:.8f}")
print(f"{name}_flat_left_ptp={flat_left_ptp:.8f}")
print(f"{name}_flat_right_ptp={flat_right_ptp:.8f}")
print(f"{name}_flat_ringing_ptp={flat_ptp:.8f}")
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
    f"{edge_grad:.12f} {edge_max_grad:.12f} {edge_mad:.12f} {flat_ptp:.12f} {digest}\n"
)
MPY
}

echo
echo "=== Source-clip baseline (pre-sharpen) ==="
measure_rgb "${WORKDIR}/source.rgb" "source"
SOURCE_GRAD="$(awk '{print $1}' "${WORKDIR}/source.metrics")"
SOURCE_MAX_GRAD="$(awk '{print $2}' "${WORKDIR}/source.metrics")"
SOURCE_MAD="$(awk '{print $3}' "${WORKDIR}/source.metrics")"
SOURCE_FLAT="$(awk '{print $4}' "${WORKDIR}/source.metrics")"
echo "source_edge_grad_value=${SOURCE_GRAD}"
echo "source_edge_max_grad_value=${SOURCE_MAX_GRAD}"
echo "source_edge_mad_value=${SOURCE_MAD}"
echo "source_flat_ringing_ptp_value=${SOURCE_FLAT}"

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
      -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/source.rgb" \
      -vf "${vf}" \
      -frames:v 48 -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
  fi
  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  measure_rgb "${WORKDIR}/${name}.rgb" "${name}"
  local grad maxg mad flat hash
  grad="$(awk '{print $1}' "${WORKDIR}/${name}.metrics")"
  maxg="$(awk '{print $2}' "${WORKDIR}/${name}.metrics")"
  mad="$(awk '{print $3}' "${WORKDIR}/${name}.metrics")"
  flat="$(awk '{print $4}' "${WORKDIR}/${name}.metrics")"
  hash="$(awk '{print $5}' "${WORKDIR}/${name}.metrics")"
  echo "${name}_edge_grad_value=${grad}"
  echo "${name}_edge_max_grad_value=${maxg}"
  echo "${name}_edge_mad_value=${mad}"
  echo "${name}_flat_ringing_ptp_value=${flat}"
  echo "${name}_rgb_sha256=${hash}"

  python3 - "${name}" "${SOURCE_HASH}" "${SOURCE_GRAD}" "${SOURCE_MAX_GRAD}" \
    "${SOURCE_MAD}" "${SOURCE_FLAT}" "${grad}" "${maxg}" "${mad}" "${flat}" \
    "${hash}" "${FLAT_RINGING_PTP_MAX}" << 'CPY'
import sys

(name, source_hash, source_grad, source_max_grad, source_mad, source_flat,
 grad, maxg, mad, flat, hash_, flat_max) = sys.argv[1:]
source_grad = float(source_grad)
source_max_grad = float(source_max_grad)
source_mad = float(source_mad)
source_flat = float(source_flat)
grad = float(grad)
maxg = float(maxg)
mad = float(mad)
flat = float(flat)
flat_max = float(flat_max)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

if name == "report_only":
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect(abs(grad - source_grad) < 1e-12, f"{name} edge grad moved: {grad} vs {source_grad}")
    expect(abs(maxg - source_max_grad) < 1e-12, f"{name} max grad moved: {maxg} vs {source_max_grad}")
    expect(abs(mad - source_mad) < 1e-12, f"{name} edge MAD moved: {mad} vs {source_mad}")
    expect(abs(flat - source_flat) < 1e-12, f"{name} flat ptp moved: {flat} vs {source_flat}")
    print(f"{name}_pixels_unchanged=1")
else:
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(maxg > source_max_grad + 1.0, f"{name} max edge grad did not rise: {maxg} vs {source_max_grad}")
    expect(mad > source_mad + 0.5, f"{name} edge MAD did not rise: {mad} vs {source_mad}")
    expect(flat <= flat_max, f"{name} flat ringing {flat} exceeded threshold {flat_max}")
    print(f"{name}_edge_grad_delta={grad - source_grad:.8f}")
    print(f"{name}_edge_max_grad_delta={maxg - source_max_grad:.8f}")
    print(f"{name}_edge_mad_delta={mad - source_mad:.8f}")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_flat_ringing_ok=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
CPY
}

apply_and_measure subtle_luma
apply_and_measure standard_luma
apply_and_measure strong_luma
apply_and_measure report_only

echo
echo "=== Amount ordering on the soft edge ==="
python3 - \
  "$(awk '{print $2}' "${WORKDIR}/subtle_luma.metrics")" \
  "$(awk '{print $2}' "${WORKDIR}/standard_luma.metrics")" \
  "$(awk '{print $2}' "${WORKDIR}/strong_luma.metrics")" \
  "$(awk '{print $3}' "${WORKDIR}/subtle_luma.metrics")" \
  "$(awk '{print $3}' "${WORKDIR}/standard_luma.metrics")" \
  "$(awk '{print $3}' "${WORKDIR}/strong_luma.metrics")" \
  "${SOURCE_MAX_GRAD}" \
  "${SOURCE_MAD}" << 'OPY'
import sys

(subtle_g, standard_g, strong_g,
 subtle_m, standard_m, strong_m,
 source_g, source_m) = map(float, sys.argv[1:])
print(f"order_edge_max_grad_subtle={subtle_g:.8f}")
print(f"order_edge_max_grad_standard={standard_g:.8f}")
print(f"order_edge_max_grad_strong={strong_g:.8f}")
print(f"order_edge_max_grad_source={source_g:.8f}")
print(f"order_edge_mad_subtle={subtle_m:.8f}")
print(f"order_edge_mad_standard={standard_m:.8f}")
print(f"order_edge_mad_strong={strong_m:.8f}")
print(f"order_edge_mad_source={source_m:.8f}")
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

expect(subtle_g > source_g, f"subtle max grad ({subtle_g}) should exceed source ({source_g})")
expect(standard_g > subtle_g, f"standard max grad ({standard_g}) should exceed subtle ({subtle_g})")
expect(strong_g > standard_g, f"strong max grad ({strong_g}) should exceed standard ({standard_g})")
expect(subtle_m > source_m, f"subtle MAD ({subtle_m}) should exceed source ({source_m})")
expect(standard_m > subtle_m, f"standard MAD ({standard_m}) should exceed subtle ({subtle_m})")
expect(strong_m > standard_m, f"strong MAD ({strong_m}) should exceed standard ({standard_m})")
span_g = strong_g - subtle_g
span_m = strong_m - subtle_m
expect(span_g > 1.0, f"luma-amount max-grad span too small: {span_g}")
expect(span_m > 0.5, f"luma-amount MAD span too small: {span_m}")
print(f"luma_amount_max_grad_span={span_g:.8f}")
print(f"luma_amount_mad_span={span_m:.8f}")
if failed:
    sys.exit(1)
print("luma_amount_order_ok=1")
OPY

echo
echo "E2E OK"
