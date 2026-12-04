#!/usr/bin/env bash
# Synthesize a reproducible SMPTE-bars plate (320x180 / 24 fps /
# 2 s, lavfi smptebars) as raw TV-range yuv420p, run the Increment
# 31.03 colorspace-matrix planner, apply the planned `colorspace`
# filter with real FFmpeg 7.1.5, and measure *code values* on the
# raw YUV (not decoder-expanded RGB). `matrix_601_525_to_709`
# keeps the gray bar at 180/128/128 and moves the green-bar center
# Y from 112 to 136; frame size and duration stay 320x180 / 2.000 s;
# `report_only` keeps a bit-identical SHA. The other apply presets
# are run on the same FFmpeg 7.1.5 to confirm the locked graphs are
# accepted. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_colorspace_matrix_e2e.XXXXXX)"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3 sha256sum; do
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

# Sample points on the 320x180 lavfi smptebars plate (first frame).
# Gray / 75% white is the first top bar; green is the fourth.
# These are the Phase 31 plan §2 / §31.03 loci (180/128/128 and
# green Y 112→136 after matrix_601_525_to_709).
GRAY_X=22
GRAY_Y=40
GREEN_X=160
GREEN_Y=40
WIDTH=320
HEIGHT=180
FPS=24
DURATION=2
FRAMES=48
YUV_FRAME_BYTES=$((WIDTH * HEIGHT + 2 * (WIDTH / 2) * (HEIGHT / 2)))
echo "plate=smptebars_320x180_24fps_2s_yuv420p"
echo "measure=raw_yuv420p_code_values"
echo "gray_sample=${GRAY_X},${GRAY_Y}"
echo "green_sample=${GREEN_X},${GREEN_Y}"
echo "expected_source_gray=180/128/128"
echo "expected_source_green_y=112"
echo "expected_applied_green_y=136"
echo "yuv_frame_bytes=${YUV_FRAME_BYTES}"

echo
echo "=== Compile colorspace-matrix plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_colorspace_matrix.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_colorspace_matrix.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ColorspaceMatrixPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, ColorspaceMatrixRequest>{
    'matrix_601_525_to_709': ColorspaceMatrixRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'matrix_601_525_to_709',
    ),
    'matrix_601_625_to_709': ColorspaceMatrixRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'matrix_601_625_to_709',
    ),
    'matrix_709_to_601_525': ColorspaceMatrixRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'matrix_709_to_601_525',
    ),
    'report_only': ColorspaceMatrixRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
      inputMatrix: 'smpte170m',
      outputMatrix: 'bt709',
      inputRange: 'tv',
      outputRange: 'tv',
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
    stdout.writeln('inputMatrix=${plan.inputMatrix}');
    stdout.writeln('outputMatrix=${plan.outputMatrix}');
    stdout.writeln('inputRange=${plan.inputRange}');
    stdout.writeln('outputRange=${plan.outputRange}');
    stdout.writeln('outputFormat=${plan.outputFormat}');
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
  "${WORKDIR}/compile_colorspace_matrix.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in matrix_601_525_to_709 matrix_601_625_to_709 matrix_709_to_601_525 report_only; do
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

expect_graph() {
  local name="$1"
  local expected="$2"
  local got
  got="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ "${got}" != "${expected}" ]]; then
    echo "E2E FAIL: ${name} graph mismatch: got ${got}, expected ${expected}" >&2
    exit 1
  fi
  echo "${name}_filter_ok=1"
}

expect_graph matrix_601_525_to_709 \
  'colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p'
expect_graph matrix_601_625_to_709 \
  'colorspace=all=bt709:iall=bt601-6-625:range=tv:irange=tv:format=yuv420p'
expect_graph matrix_709_to_601_525 \
  'colorspace=all=smpte170m:iall=bt709:range=tv:irange=tv:format=yuv420p'

echo
echo "=== Synthesize 320x180 / 24 fps / 2 s smptebars as raw yuv420p ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i smptebars=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION} \
  -frames:v ${FRAMES} -pix_fmt yuv420p -f rawvideo \
  "${WORKDIR}/source.yuv"

if [[ ! -s "${WORKDIR}/source.yuv" ]]; then
  echo "E2E FAIL: source.yuv is missing or empty" >&2
  exit 1
fi

SOURCE_SHA="$(sha256sum "${WORKDIR}/source.yuv" | awk '{print $1}')"
SOURCE_BYTES="$(wc -c < "${WORKDIR}/source.yuv" | tr -d ' ')"
echo "source_bytes=${SOURCE_BYTES}"
echo "source_sha256=${SOURCE_SHA}"
if [[ "${SOURCE_BYTES}" -ne $((YUV_FRAME_BYTES * FRAMES)) ]]; then
  echo "E2E FAIL: unexpected source size ${SOURCE_BYTES}" >&2
  exit 1
fi

measure_yuv() {
  local path="$1"
  local name="$2"
  python3 - "${path}" "${name}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
    "${GRAY_X}" "${GRAY_Y}" "${GREEN_X}" "${GREEN_Y}" \
    "${YUV_FRAME_BYTES}" << 'MPY'
from pathlib import Path
import hashlib
import sys

(path, name, width, height, frames, gx, gy, cx, cy, frame_bytes) = sys.argv[1:]
width = int(width)
height = int(height)
frames = int(frames)
gx, gy, cx, cy = map(int, (gx, gy, cx, cy))
frame_bytes = int(frame_bytes)
data = Path(path).read_bytes()
expected = frame_bytes * frames
if len(data) != expected:
    print(f"E2E FAIL: {name} size {len(data)} != {expected}", file=sys.stderr)
    sys.exit(1)
y_size = width * height
uv_w, uv_h = width // 2, height // 2
uv_size = uv_w * uv_h

def sample(frame_index, x, y):
    base = frame_index * frame_bytes
    Y = data[base:base + y_size]
    U = data[base + y_size:base + y_size + uv_size]
    V = data[base + y_size + uv_size:base + frame_bytes]
    return (
        Y[y * width + x],
        U[(y // 2) * uv_w + (x // 2)],
        V[(y // 2) * uv_w + (x // 2)],
    )

gray = sample(0, gx, gy)
green = sample(0, cx, cy)
# All frames should share the same static bars.
for i in range(frames):
    if sample(i, gx, gy) != gray or sample(i, cx, cy) != green:
        print(f"E2E FAIL: {name} bars were not static at frame {i}", file=sys.stderr)
        sys.exit(1)

digest = hashlib.sha256(data).hexdigest()
duration = frames / 24.0
print(f"{name}_width={width}")
print(f"{name}_height={height}")
print(f"{name}_frames={frames}")
print(f"{name}_duration_s={duration:.3f}")
print(f"{name}_gray_y={gray[0]}")
print(f"{name}_gray_u={gray[1]}")
print(f"{name}_gray_v={gray[2]}")
print(f"{name}_green_y={green[0]}")
print(f"{name}_green_u={green[1]}")
print(f"{name}_green_v={green[2]}")
print(f"{name}_sha256={digest}")
Path(str(path) + ".metrics").write_text(
    f"{gray[0]} {gray[1]} {gray[2]} {green[0]} {green[1]} {green[2]} {digest} {width} {height} {frames} {duration:.3f}\n"
)
MPY
}

echo
echo "=== Source code values (raw YUV, no decoder range expand) ==="
measure_yuv "${WORKDIR}/source.yuv" "source"
SOURCE_GRAY_Y="$(awk '{print $1}' "${WORKDIR}/source.yuv.metrics")"
SOURCE_GRAY_U="$(awk '{print $2}' "${WORKDIR}/source.yuv.metrics")"
SOURCE_GRAY_V="$(awk '{print $3}' "${WORKDIR}/source.yuv.metrics")"
SOURCE_GREEN_Y="$(awk '{print $4}' "${WORKDIR}/source.yuv.metrics")"
SOURCE_GREEN_U="$(awk '{print $5}' "${WORKDIR}/source.yuv.metrics")"
SOURCE_GREEN_V="$(awk '{print $6}' "${WORKDIR}/source.yuv.metrics")"
echo "source_gray_yuv=${SOURCE_GRAY_Y}/${SOURCE_GRAY_U}/${SOURCE_GRAY_V}"
echo "source_green_yuv=${SOURCE_GREEN_Y}/${SOURCE_GREEN_U}/${SOURCE_GREEN_V}"
if [[ "${SOURCE_GRAY_Y}/${SOURCE_GRAY_U}/${SOURCE_GRAY_V}" != "180/128/128" ]]; then
  echo "E2E FAIL: source gray bar was ${SOURCE_GRAY_Y}/${SOURCE_GRAY_U}/${SOURCE_GRAY_V}, expected 180/128/128" >&2
  exit 1
fi
if [[ "${SOURCE_GREEN_Y}" != "112" ]]; then
  echo "E2E FAIL: source green-bar Y was ${SOURCE_GREEN_Y}, expected 112" >&2
  exit 1
fi

apply_and_measure() {
  local name="$1"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  if [[ -z "${vf}" ]]; then
    cp "${WORKDIR}/source.yuv" "${WORKDIR}/${name}.yuv"
  else
    if echo "${vf}" | grep -Eq 'colormatrix|zscale|tonemap|limiter|eq=|curves|hue|colorbalance'; then
      echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${vf}" >&2
      exit 1
    fi
    if echo "${vf}" | grep -q 'enable='; then
      echo "E2E FAIL: ${name} graph contains enable=: ${vf}" >&2
      exit 1
    fi
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s ${WIDTH}x${HEIGHT} -r ${FPS} \
      -i "${WORKDIR}/source.yuv" \
      -vf "${vf}" \
      -frames:v ${FRAMES} -pix_fmt yuv420p -f rawvideo \
      "${WORKDIR}/${name}.yuv"
  fi
  if [[ ! -s "${WORKDIR}/${name}.yuv" ]]; then
    echo "E2E FAIL: ${name}.yuv is missing or empty" >&2
    exit 1
  fi
  measure_yuv "${WORKDIR}/${name}.yuv" "${name}"
  local gy gu gv cy cu cv hash width_ height_ frames_ duration_
  gy="$(awk '{print $1}' "${WORKDIR}/${name}.yuv.metrics")"
  gu="$(awk '{print $2}' "${WORKDIR}/${name}.yuv.metrics")"
  gv="$(awk '{print $3}' "${WORKDIR}/${name}.yuv.metrics")"
  cy="$(awk '{print $4}' "${WORKDIR}/${name}.yuv.metrics")"
  cu="$(awk '{print $5}' "${WORKDIR}/${name}.yuv.metrics")"
  cv="$(awk '{print $6}' "${WORKDIR}/${name}.yuv.metrics")"
  hash="$(awk '{print $7}' "${WORKDIR}/${name}.yuv.metrics")"
  width_="$(awk '{print $8}' "${WORKDIR}/${name}.yuv.metrics")"
  height_="$(awk '{print $9}' "${WORKDIR}/${name}.yuv.metrics")"
  frames_="$(awk '{print $10}' "${WORKDIR}/${name}.yuv.metrics")"
  duration_="$(awk '{print $11}' "${WORKDIR}/${name}.yuv.metrics")"
  echo "${name}_gray_yuv=${gy}/${gu}/${gv}"
  echo "${name}_green_yuv=${cy}/${cu}/${cv}"
  echo "${name}_yuv_sha256=${hash}"
  echo "${name}_frame_size=${width_}x${height_}"
  echo "${name}_frames=${frames_}"
  echo "${name}_duration_s=${duration_}"

  python3 - "${name}" "${SOURCE_SHA}" \
    "${SOURCE_GRAY_Y}" "${SOURCE_GRAY_U}" "${SOURCE_GRAY_V}" \
    "${SOURCE_GREEN_Y}" "${SOURCE_GREEN_U}" "${SOURCE_GREEN_V}" \
    "${gy}" "${gu}" "${gv}" "${cy}" "${cu}" "${cv}" \
    "${hash}" "${width_}" "${height_}" "${frames_}" "${duration_}" << 'CPY'
import sys

(name, source_hash,
 sgy, sgu, sgv, scy, scu, scv,
 gy, gu, gv, cy, cu, cv,
 hash_, width, height, frames, duration) = sys.argv[1:]
sgy, sgu, sgv, scy, scu, scv = map(int, (sgy, sgu, sgv, scy, scu, scv))
gy, gu, gv, cy, cu, cv = map(int, (gy, gu, gv, cy, cu, cv))
width, height, frames = map(int, (width, height, frames))
duration = float(duration)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

expect(width == 320 and height == 180, f"{name} frame size changed: {width}x{height}")
expect(frames == 48, f"{name} frame count changed: {frames}")
expect(abs(duration - 2.0) < 1e-9, f"{name} duration changed: {duration}")

if name == "report_only":
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect((gy, gu, gv) == (sgy, sgu, sgv), f"{name} gray moved: {gy}/{gu}/{gv}")
    expect((cy, cu, cv) == (scy, scu, scv), f"{name} green moved: {cy}/{cu}/{cv}")
    print(f"{name}_pixels_unchanged=1")
    print(f"{name}_sha_match=1")
elif name == "matrix_601_525_to_709":
    expect((gy, gu, gv) == (180, 128, 128), f"{name} gray bar moved: {gy}/{gu}/{gv} (expected 180/128/128)")
    expect(cy == 136, f"{name} green-bar Y was {cy}, expected 112→136")
    expect((cy, cu, cv) != (scy, scu, scv), f"{name} green bar did not change")
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    print(f"{name}_gray_kept=1")
    print(f"{name}_green_y_delta={cy - scy}")
    print(f"{name}_pixels_changed=1")
else:
    # Other apply presets must be accepted by FFmpeg (already encoded)
    # and must keep frame geometry; a measurable Y or UV change on a
    # primary bar is recorded but not locked to the 112→136 pair.
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(
        (gy, gu, gv, cy, cu, cv) != (sgy, sgu, sgv, scy, scu, scv),
        f"{name} produced no measurable Y/UV change",
    )
    print(f"{name}_ffmpeg_accepted=1")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_green_y_delta={cy - scy}")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
CPY
}

apply_and_measure matrix_601_525_to_709
apply_and_measure matrix_601_625_to_709
apply_and_measure matrix_709_to_601_525
apply_and_measure report_only

echo
echo "=== Geometry and report_only SHA ==="
echo "frame_size_kept=320x180"
echo "duration_kept_s=2.000"
echo "report_only_sha_matches_source=1"

echo
echo "E2E OK"
