#!/usr/bin/env bash
# Synthesize a clip whose luma alternates every two frames (plus a fixed-position red
# marker), run the Increment 25.03 deflicker planner, apply the
# planned filter with real FFmpeg 7.1.5, then measure that repair
# presets drop frame-to-frame luma variance while the marker stays
# put, and that report_only does not change any pixel. Temporary
# files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_deflicker_e2e.XXXXXX)"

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
echo "=== Compile deflicker plans (160x90, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_deflicker.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

List<double> alternating({int frames = 48, double lo = 0.25, double hi = 0.75}) {
  // Two-frame square wave (64/192 after 8-bit quantization). A 1-frame
  // Nyquist flip is a worst case for short windows; this still clearly
  // alternates and is damped by size=3/5/25 arithmetic-mean deflicker.
  return [for (var i = 0; i < frames; i++) (i ~/ 2).isEven ? lo : hi];
}

List<double> weak({int frames = 48, double center = 0.5}) {
  return [
    for (var i = 0; i < frames; i++) center + (i.isEven ? 0.0005 : -0.0005),
  ];
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_deflicker.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = DeflickerPlanner();
  const width = 160;
  const height = 90;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, DeflickerRequest>{
    'interview_lights': DeflickerRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'interview_lights',
      frameLuma: alternating(),
    ),
    'timelapse_smooth': DeflickerRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'timelapse_smooth',
      frameLuma: alternating(),
    ),
    'archival_gentle': DeflickerRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'archival_gentle',
      frameLuma: alternating(),
    ),
    'report_only': DeflickerRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
      frameLuma: alternating(),
    ),
    'interview_lights_weak': DeflickerRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'interview_lights',
      frameLuma: weak(),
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
    stdout.writeln('size=${plan.size}');
    stdout.writeln('mode=${plan.mode.id}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('frameCount=${plan.frameCount}');
    stdout.writeln('flickerScore=${plan.flickerScore}');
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
  "${WORKDIR}/compile_deflicker.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in interview_lights timelapse_smooth archival_gentle report_only interview_lights_weak; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

# report_only and weak-flicker plans must emit an empty graph.
for name in report_only interview_lights_weak; do
  graph="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ -n "${graph}" ]]; then
    echo "E2E FAIL: ${name} must not emit a filter, got: ${graph}" >&2
    exit 1
  fi
done

echo
echo "=== Synthesize 160x90 alternating-luma clip with a red marker ==="
python3 - "${WORKDIR}/flicker.rgb" << 'PY'
from pathlib import Path
import sys

w, h, frames = 160, 90, 48
buf = bytearray()
for i in range(frames):
    level = 64 if ((i // 2) % 2 == 0) else 192
    for y in range(h):
        for x in range(w):
            if 20 <= x < 36 and 20 <= y < 36:
                buf += bytes((255, 0, 0))
            else:
                buf += bytes((level, level, level))
Path(sys.argv[1]).write_bytes(buf)
print(f"source_bytes={len(buf)}")
print("source_frames=48")
print("source_size=160x90")
print("source_lo=64")
print("source_hi=192")
print("marker=20,20,36,36")
PY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/flicker.rgb" \
  -c:v libx264 -preset veryfast -crf 0 -pix_fmt yuv444p \
  "${WORKDIR}/flicker.mkv"

if [[ ! -s "${WORKDIR}/flicker.mkv" ]]; then
  echo "E2E FAIL: flicker.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -of default=nw=1 "${WORKDIR}/flicker.mkv"

# Lossless raw source for pixel-identical report_only comparison.
SOURCE_HASH="$(sha256sum "${WORKDIR}/flicker.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"

measure_rgb() {
  local path="$1"
  local name="$2"
  python3 - "${path}" "${name}" << 'PY'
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

def rec709(r, g, b):
    return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0

lumas = []
bboxes = []
for f in range(frames):
    base = f * frame_size
    acc = 0.0
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        row = base + y * w * 3
        for x in range(w):
            i = row + x * 3
            r, g, b = data[i], data[i + 1], data[i + 2]
            acc += rec709(r, g, b)
            if r >= g + 40 and r >= b + 40 and r >= 80:
                if x < min_x:
                    min_x = x
                if y < min_y:
                    min_y = y
                if x > max_x:
                    max_x = x
                if y > max_y:
                    max_y = y
    lumas.append(acc / (w * h))
    bboxes.append((min_x, min_y, max_x + 1, max_y + 1) if max_x >= 0 else None)

mean = sum(lumas) / frames
var = sum((y - mean) ** 2 for y in lumas) / frames
deltas = [abs(lumas[i] - lumas[i - 1]) for i in range(1, frames)]
mean_abs = sum(deltas) / len(deltas)
dmean = sum(deltas) / len(deltas)
dvar = sum((d - dmean) ** 2 for d in deltas) / len(deltas)

print(f"{name}_mean_luma={mean:.8f}")
print(f"{name}_luma_variance={var:.8f}")
print(f"{name}_mean_abs_delta={mean_abs:.8f}")
print(f"{name}_delta_variance={dvar:.8f}")
print(f"{name}_luma_min={min(lumas):.8f}")
print(f"{name}_luma_max={max(lumas):.8f}")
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

# Persist metrics for later comparison.
Path(path.with_suffix(".metrics")).write_text(
    f"{var:.12f} {mean_abs:.12f} {hashlib.sha256(data).hexdigest()}\n"
)
PY
}

echo
echo "=== Source-clip baseline (pre-deflicker) ==="
measure_rgb "${WORKDIR}/flicker.rgb" "source"
SOURCE_VAR="$(awk '{print $1}' "${WORKDIR}/flicker.metrics")"
SOURCE_MAD="$(awk '{print $2}' "${WORKDIR}/flicker.metrics")"
echo "source_luma_variance_value=${SOURCE_VAR}"
echo "source_mean_abs_delta_value=${SOURCE_MAD}"

apply_and_measure() {
  local name="$1"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  if [[ -z "${vf}" ]]; then
    # report_only / weak-flicker: no filter, copy raw frames.
    cp "${WORKDIR}/flicker.rgb" "${WORKDIR}/${name}.rgb"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s 160x90 -r 24 -i "${WORKDIR}/flicker.rgb" \
      -vf "${vf}" \
      -frames:v 48 -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
  fi
  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  measure_rgb "${WORKDIR}/${name}.rgb" "${name}"
  local var mad hash
  var="$(awk '{print $1}' "${WORKDIR}/${name}.metrics")"
  mad="$(awk '{print $2}' "${WORKDIR}/${name}.metrics")"
  hash="$(awk '{print $3}' "${WORKDIR}/${name}.metrics")"
  echo "${name}_luma_variance_value=${var}"
  echo "${name}_mean_abs_delta_value=${mad}"
  echo "${name}_rgb_sha256=${hash}"

  python3 - "${name}" "${SOURCE_VAR}" "${SOURCE_MAD}" "${SOURCE_HASH}" "${var}" "${mad}" "${hash}" << 'PY'
import sys

name, source_var, source_mad, source_hash, var, mad, hash_ = sys.argv[1:]
source_var = float(source_var)
source_mad = float(source_mad)
var = float(var)
mad = float(mad)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

if name in ("report_only", "interview_lights_weak"):
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect(abs(var - source_var) < 1e-12, f"{name} luma variance moved: {var} vs {source_var}")
    expect(abs(mad - source_mad) < 1e-12, f"{name} mean abs delta moved: {mad} vs {source_mad}")
    print(f"{name}_pixels_unchanged=1")
else:
    expect(var < source_var * 0.5, f"{name} luma variance did not drop enough: {var} vs {source_var}")
    expect(mad < source_mad * 0.5, f"{name} mean abs delta did not drop enough: {mad} vs {source_mad}")
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    print(f"{name}_variance_ratio={var / source_var:.8f}")
    print(f"{name}_mean_abs_delta_ratio={mad / source_mad:.8f}")
    print(f"{name}_pixels_changed=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure interview_lights
apply_and_measure timelapse_smooth
apply_and_measure archival_gentle
apply_and_measure report_only
apply_and_measure interview_lights_weak

echo
echo "E2E OK"
