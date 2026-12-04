#!/usr/bin/env bash
# Synthesize a warm-cast gray clip with a fixed-position red marker,
# run the Increment 27.03 white-balance planner, apply the planned
# colortemperature filter with real FFmpeg 7.1.5, then measure that
# apply presets move gray chroma toward the target Kelvin direction
# while the marker stays put, and that report_only does not change
# any pixel. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_white_balance_e2e.XXXXXX)"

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

echo
echo "=== Compile white-balance plans (160x90, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_white_balance.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_white_balance.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = WhiteBalancePlanner();
  const width = 160;
  const height = 90;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, WhiteBalanceRequest>{
    'daylight_5600': WhiteBalanceRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'daylight_5600',
    ),
    'tungsten_3200': WhiteBalanceRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'tungsten_3200',
    ),
    'cloudy_6500': WhiteBalanceRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'cloudy_6500',
    ),
    'report_only': WhiteBalanceRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
    'custom_4500': WhiteBalanceRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'daylight_5600',
      temperatureKelvin: 4500,
      mix: 1.0,
      pl: 0.0,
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
    stdout.writeln('temperatureKelvin=${plan.temperatureKelvin}');
    stdout.writeln('mix=${plan.mix}');
    stdout.writeln('pl=${plan.pl}');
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
  "${WORKDIR}/compile_white_balance.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in daylight_5600 tungsten_3200 cloudy_6500 report_only custom_4500; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

# report_only must emit an empty graph.
graph="$(tr -d ' \n' < "${WORKDIR}/report_only.filter")"
if [[ -n "${graph}" ]]; then
  echo "E2E FAIL: report_only must not emit a filter, got: ${graph}" >&2
  exit 1
fi

echo
echo "=== Synthesize 160x90 warm-cast gray clip with a red marker ==="
python3 - "${WORKDIR}/cast.rgb" << 'PY'
from pathlib import Path
import sys

w, h, frames = 160, 90, 48
# Warm cast mid-gray (high R, low B) plus a fixed red marker.
buf = bytearray()
for f in range(frames):
    for y in range(h):
        for x in range(w):
            if 20 <= x < 36 and 20 <= y < 36:
                buf += bytes((255, 0, 0))
            else:
                buf += bytes((176, 128, 80))
Path(sys.argv[1]).write_bytes(buf)
print(f"source_bytes={len(buf)}")
print("source_frames=48")
print("source_size=160x90")
print("source_gray_rgb=176,128,80")
print("source_cast=warm")
print("marker=20,20,36,36")
PY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/cast.rgb" \
  -c:v libx264 -preset veryfast -crf 0 -pix_fmt yuv444p \
  "${WORKDIR}/cast.mkv"

if [[ ! -s "${WORKDIR}/cast.mkv" ]]; then
  echo "E2E FAIL: cast.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -of default=nw=1 "${WORKDIR}/cast.mkv"

SOURCE_HASH="$(sha256sum "${WORKDIR}/cast.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"

measure_rgb() {
  local path="$1"
  local name="$2"
  python3 - "${path}" "${name}" << 'PY'
from pathlib import Path
import hashlib
import math
import sys

path = Path(sys.argv[1])
name = sys.argv[2]
data = path.read_bytes()
w, h, frames = 160, 90, 48
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)

sum_r = sum_g = sum_b = 0.0
count = 0
bboxes = []
for f in range(frames):
    base = f * frame_size
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        row = base + y * w * 3
        for x in range(w):
            i = row + x * 3
            r, g, b = data[i], data[i + 1], data[i + 2]
            if 20 <= x < 36 and 20 <= y < 36:
                if r >= g + 40 and r >= b + 40 and r >= 80:
                    if x < min_x:
                        min_x = x
                    if y < min_y:
                        min_y = y
                    if x > max_x:
                        max_x = x
                    if y > max_y:
                        max_y = y
            else:
                sum_r += r
                sum_g += g
                sum_b += b
                count += 1
    bboxes.append((min_x, min_y, max_x + 1, max_y + 1) if max_x >= 0 else None)

mean_r = sum_r / count
mean_g = sum_g / count
mean_b = sum_b / count
# Warmth proxy: higher (R-B) => warmer / lower Kelvin look.
rb = mean_r - mean_b
# Chroma distance from green-anchored neutral.
chroma = math.sqrt((mean_r - mean_g) ** 2 + (mean_b - mean_g) ** 2)

print(f"{name}_mean_r={mean_r:.8f}")
print(f"{name}_mean_g={mean_g:.8f}")
print(f"{name}_mean_b={mean_b:.8f}")
print(f"{name}_rb_delta={rb:.8f}")
print(f"{name}_chroma={chroma:.8f}")
print(f"{name}_gray_samples={count}")
print(f"{name}_sha256={hashlib.sha256(data).hexdigest()}")

unique_boxes = sorted({b for b in bboxes})
print(f"{name}_marker_bboxes={unique_boxes}")
if any(b is None for b in bboxes):
    print(f"E2E FAIL: {name} lost the red marker on at least one frame", file=sys.stderr)
    sys.exit(1)
if unique_boxes != [(20, 20, 36, 36)]:
    print(f"E2E FAIL: {name} marker moved: {unique_boxes}", file=sys.stderr)
    sys.exit(1)
print(f"{name}_marker_stable=1")

Path(path.with_suffix(".metrics")).write_text(
    f"{mean_r:.12f} {mean_g:.12f} {mean_b:.12f} {rb:.12f} {chroma:.12f} "
    f"{hashlib.sha256(data).hexdigest()}\n"
)
PY
}

echo
echo "=== Source-clip baseline (pre-white-balance) ==="
measure_rgb "${WORKDIR}/cast.rgb" "source"
SOURCE_RB="$(awk '{print $4}' "${WORKDIR}/cast.metrics")"
SOURCE_CHROMA="$(awk '{print $5}' "${WORKDIR}/cast.metrics")"
echo "source_rb_delta_value=${SOURCE_RB}"
echo "source_chroma_value=${SOURCE_CHROMA}"

apply_and_measure() {
  local name="$1"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  if [[ -z "${vf}" ]]; then
    cp "${WORKDIR}/cast.rgb" "${WORKDIR}/${name}.rgb"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/cast.rgb" \
      -vf "${vf}" \
      -frames:v 48 -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
  fi
  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  measure_rgb "${WORKDIR}/${name}.rgb" "${name}"
  local rb chroma hash
  rb="$(awk '{print $4}' "${WORKDIR}/${name}.metrics")"
  chroma="$(awk '{print $5}' "${WORKDIR}/${name}.metrics")"
  hash="$(awk '{print $6}' "${WORKDIR}/${name}.metrics")"
  echo "${name}_rb_delta_value=${rb}"
  echo "${name}_chroma_value=${chroma}"
  echo "${name}_rgb_sha256=${hash}"

  python3 - "${name}" "${SOURCE_HASH}" "${SOURCE_RB}" "${SOURCE_CHROMA}" \
    "${rb}" "${chroma}" "${hash}" << 'PY'
import sys

name, source_hash, source_rb, source_chroma, rb, chroma, hash_ = sys.argv[1:]
source_rb = float(source_rb)
source_chroma = float(source_chroma)
rb = float(rb)
chroma = float(chroma)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

if name == "report_only":
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect(abs(rb - source_rb) < 1e-12, f"{name} rb moved: {rb} vs {source_rb}")
    expect(
        abs(chroma - source_chroma) < 1e-12,
        f"{name} chroma moved: {chroma} vs {source_chroma}",
    )
    print(f"{name}_pixels_unchanged=1")
else:
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(abs(rb - source_rb) > 0.25, f"{name} rb did not move enough: {rb} vs {source_rb}")
    print(f"{name}_rb_shift={rb - source_rb:.8f}")
    print(f"{name}_pixels_changed=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure daylight_5600
apply_and_measure tungsten_3200
apply_and_measure cloudy_6500
apply_and_measure custom_4500
apply_and_measure report_only

echo
echo "=== Kelvin-direction ordering on warm-cast gray ==="
python3 - \
  "$(awk '{print $4}' "${WORKDIR}/tungsten_3200.metrics")" \
  "$(awk '{print $4}' "${WORKDIR}/custom_4500.metrics")" \
  "$(awk '{print $4}' "${WORKDIR}/daylight_5600.metrics")" \
  "$(awk '{print $4}' "${WORKDIR}/cloudy_6500.metrics")" \
  "${SOURCE_RB}" << 'PY'
import sys

tungsten, custom, daylight, cloudy, source = map(float, sys.argv[1:])
print(f"order_rb_tungsten={tungsten:.8f}")
print(f"order_rb_custom_4500={custom:.8f}")
print(f"order_rb_daylight={daylight:.8f}")
print(f"order_rb_cloudy={cloudy:.8f}")
print(f"order_rb_source={source:.8f}")
# Higher Kelvin target should yield a cooler (lower R-B) result on the
# same warm-cast plate, so tungsten > custom > daylight > cloudy.
failed = False
def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

expect(tungsten > custom, f"tungsten rb ({tungsten}) should exceed custom 4500 ({custom})")
expect(custom > daylight, f"custom 4500 rb ({custom}) should exceed daylight ({daylight})")
expect(daylight > cloudy, f"daylight rb ({daylight}) should exceed cloudy ({cloudy})")
# FFmpeg colortemperature applies a target-Kelvin look: lower Kelvin
# yields a warmer (higher R-B) plate than higher Kelvin on the same
# source. All apply presets must also leave the source R-B.
expect(abs(tungsten - source) > 0.25, f"tungsten rb unchanged vs source: {tungsten}")
expect(abs(cloudy - source) > 0.25 or abs(daylight - source) > 0.25,
       f"higher-Kelvin presets left rb unchanged vs source")
# Direction toward target Kelvin: rb monotonically falls as Kelvin rises.
span = tungsten - cloudy
expect(span > 1.0, f"Kelvin rb span too small: {span}")
print(f"kelvin_rb_span={span:.8f}")
if failed:
    sys.exit(1)
print("kelvin_direction_order_ok=1")
PY

echo
echo "E2E OK"
