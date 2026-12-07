#!/usr/bin/env bash
# Synthesize a reproducible testsrc2 plate (320x180 / 24 fps /
# 2.000 s / 48 frames) as raw yuv420p, run the Increment 36.03
# color finisher-bake planner, apply the planned graphs with real
# FFmpeg 7.1.5, and measure *planes* on the raw YUV (not
# decoder-expanded RGB).
#
# Locked apply graphs keep 320x180 / 48 frames / 2.000 s. Source
# full-frame SHA is
# 0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f.
# Single-segment colorhold_red must match
# 747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1.
# Dual exposure→colorhold must differ from either single-segment
# SHA. report_only / all-skip / insufficient paths copy the source.
# Temporary files are cleaned up on exit.
# Honor STUDIO_P36_COLOR_BAKE_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P36_COLOR_BAKE_E2E_DIR:-$(mktemp -d /tmp/studio_p36_color_bake_e2e.XXXXXX)}"
mkdir -p "${WORKDIR}"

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

WIDTH=320
HEIGHT=180
FPS=24
DURATION=2
FRAMES=48
YUV_FRAME_BYTES=$((WIDTH * HEIGHT + 2 * (WIDTH / 2) * (HEIGHT / 2)))
EXPECTED_SRC_SHA='0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f'
EXPECTED_RED_SHA='747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1'
EXPECTED_BLUE_SHA='8ac844d6e3555545f92c4b5927cc1f9b6fc51f6d761be3d461388252c62ac5c3'
EXPECTED_HALF_SHA='254cb3a2565fad9f34f4e81668d2f164c600e5069c30bba975b69471a641590f'
EXPECTED_PLUS1_SHA='51c89b23179cde67317e8155d74a05dce18d2db76e17f83dbed40dcc672ab351'

LOCKED_RED='[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]'
LOCKED_BLUE='[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]'
LOCKED_HALF='[0:v]exposure=exposure=0.5:black=0[vout]'
LOCKED_PLUS1='[0:v]exposure=exposure=1:black=0[vout]'
LOCKED_DUAL='[0:v]exposure=exposure=0.5:black=0[cf0];[cf0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]'

echo "plate=testsrc2_320x180_24fps_2s_yuv420p"
echo "measure=raw_yuv420p_planes"
echo "expected_src_sha256=${EXPECTED_SRC_SHA}"
echo "expected_colorhold_red_sha256=${EXPECTED_RED_SHA}"
echo "yuv_frame_bytes=${YUV_FRAME_BYTES}"

echo
echo "=== Compile color finisher-bake plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_color_finisher_bake.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_color_finisher_bake.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ColorFinisherBakePlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, ColorFinisherBakeRequest>{
    'colorhold_red': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['colorhold_red'],
    ),
    'colorhold_blue': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['colorhold_blue'],
    ),
    'exposure_plus_half': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['exposure_plus_half'],
    ),
    'exposure_plus_1': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['exposure_plus_1'],
    ),
    'exposure_half_then_colorhold_red': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['exposure_plus_half', 'colorhold_red'],
    ),
    'report_only': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
    'all_skip': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['report_only', 'report_only'],
    ),
    'empty_segments': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const [],
    ),
    'invalid_order': ColorFinisherBakeRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['colorhold_red', 'exposure_plus_half'],
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.filter')
        .writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json')
        .writeAsStringSync('${plan.toCanonicalJsonString()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('frameCount=${plan.frameCount}');
    stdout.writeln('width=${plan.width}');
    stdout.writeln('height=${plan.height}');
    stdout.writeln(
      'appliedSegments=${plan.appliedSegmentPresetIds.join(",")}',
    );
    stdout.writeln(
      'skippedSegments=${plan.skippedSegmentPresetIds.join(",")}',
    );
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
  "${WORKDIR}/compile_color_finisher_bake.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in colorhold_red colorhold_blue exposure_plus_half exposure_plus_1 \
  exposure_half_then_colorhold_red report_only all_skip empty_segments invalid_order; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expect_empty() {
  local name="$1"
  local graph
  graph="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ -n "${graph}" ]]; then
    echo "E2E FAIL: ${name} must not emit a filter, got: ${graph}" >&2
    exit 1
  fi
  echo "${name}_empty_graph=1"
}

expect_empty report_only
expect_empty all_skip
expect_empty empty_segments
expect_empty invalid_order

expect_code() {
  local name="$1"
  local expected="$2"
  local got
  got="$(awk -v name="${name}" '
    $0 == "case=" name {p=1; next}
    p && /^errorCode=/ {print substr($0, 11); exit}
  ' "${WORKDIR}/compile.log")"
  if [[ "${got}" != "${expected}" ]]; then
    echo "E2E FAIL: ${name} errorCode=${got}, expected ${expected}" >&2
    exit 1
  fi
  echo "${name}_errorCode=${got}"
}

expect_code all_skip insufficientBakeSpec
expect_code empty_segments insufficientBakeSpec
expect_code invalid_order invalidBakeSpec

expect_graph() {
  local name="$1"
  local expected="$2"
  local got
  got="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  if [[ "${got}" != "${expected}" ]]; then
    echo "E2E FAIL: ${name} graph mismatch: got ${got}, expected ${expected}" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'selectivecolor|eq=|vibrance|hue=|chromashift|enable='; then
    echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${got}" >&2
    exit 1
  fi
  echo "${name}_filter_ok=1"
}

expect_graph colorhold_red "${LOCKED_RED}"
expect_graph colorhold_blue "${LOCKED_BLUE}"
expect_graph exposure_plus_half "${LOCKED_HALF}"
expect_graph exposure_plus_1 "${LOCKED_PLUS1}"
expect_graph exposure_half_then_colorhold_red "${LOCKED_DUAL}"

# Dual must keep colorhold sandwich and intermediate pad.
DUAL_GRAPH="$(tr -d '\n' < "${WORKDIR}/exposure_half_then_colorhold_red.filter")"
if ! echo "${DUAL_GRAPH}" | grep -q 'format=gbrp'; then
  echo "E2E FAIL: dual omitted format=gbrp: ${DUAL_GRAPH}" >&2
  exit 1
fi
if ! echo "${DUAL_GRAPH}" | grep -q 'format=yuv420p'; then
  echo "E2E FAIL: dual omitted format=yuv420p: ${DUAL_GRAPH}" >&2
  exit 1
fi
if ! echo "${DUAL_GRAPH}" | grep -q '\[cf0\]'; then
  echo "E2E FAIL: dual missing cf0 pad: ${DUAL_GRAPH}" >&2
  exit 1
fi
if ! echo "${DUAL_GRAPH}" | grep -q '\[vout\]$'; then
  echo "E2E FAIL: dual does not end at [vout]: ${DUAL_GRAPH}" >&2
  exit 1
fi
echo "dual_sandwich_and_pad_ok=1"

apply_graph() {
  local src="$1"
  local graph="$2"
  local dest="$3"
  if [[ -z "${graph}" ]]; then
    cp "${src}" "${dest}"
    return
  fi
  if echo "${graph}" | grep -Eq 'selectivecolor|eq=|vibrance|hue=|chromashift|enable='; then
    echo "E2E FAIL: graph impersonates a forbidden filter: ${graph}" >&2
    exit 1
  fi
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -f rawvideo -pix_fmt yuv420p -s ${WIDTH}x${HEIGHT} -r ${FPS} \
    -i "${src}" \
    -filter_complex "${graph}" -map '[vout]' \
    -frames:v ${FRAMES} -pix_fmt yuv420p -f rawvideo \
    "${dest}"
}

echo
echo "=== Synthesize 320x180 / 24 fps / 2 s testsrc2 as raw yuv420p ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION},format=yuv420p" \
  -frames:v ${FRAMES} -pix_fmt yuv420p -f rawvideo \
  "${WORKDIR}/source.yuv"

if [[ ! -s "${WORKDIR}/source.yuv" ]]; then
  echo "E2E FAIL: source.yuv is missing or empty" >&2
  exit 1
fi

SRC_SHA="$(sha256sum "${WORKDIR}/source.yuv" | awk '{print $1}')"
SRC_BYTES="$(wc -c < "${WORKDIR}/source.yuv")"
echo "source_full_sha256=${SRC_SHA}"
echo "source_bytes=${SRC_BYTES}"
if [[ "${SRC_SHA}" != "${EXPECTED_SRC_SHA}" ]]; then
  echo "E2E FAIL: source SHA ${SRC_SHA} != ${EXPECTED_SRC_SHA}" >&2
  exit 1
fi
if [[ "${SRC_BYTES}" -ne $((YUV_FRAME_BYTES * FRAMES)) ]]; then
  echo "E2E FAIL: source size ${SRC_BYTES} != $((YUV_FRAME_BYTES * FRAMES))" >&2
  exit 1
fi
echo "source_duration_s=2.000"
echo "source_frames=${FRAMES}"
echo "source_size=${WIDTH}x${HEIGHT}"

apply_named() {
  local name="$1"
  local graph
  graph="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "filterGraph=${graph}"
  apply_graph "${WORKDIR}/source.yuv" "${graph}" "${WORKDIR}/${name}.yuv"
}

# Contrast: yuv-direct colorhold (no gbrp) must differ from sandwich.
echo
echo "=== Contrast yuv-direct colorhold_red (no format=gbrp) ==="
apply_graph "${WORKDIR}/source.yuv" \
  '[0:v]colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]' \
  "${WORKDIR}/yuv_direct_red.yuv"

apply_named colorhold_red
apply_named colorhold_blue
apply_named exposure_plus_half
apply_named exposure_plus_1
apply_named exposure_half_then_colorhold_red
apply_named report_only
apply_named all_skip
apply_named empty_segments
apply_named invalid_order

echo
echo "=== Accept luma / chroma metrics ==="
python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${EXPECTED_SRC_SHA}" "${EXPECTED_RED_SHA}" \
  "${EXPECTED_BLUE_SHA}" "${EXPECTED_HALF_SHA}" "${EXPECTED_PLUS1_SHA}" << 'APY'
import hashlib
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
width = int(sys.argv[2])
height = int(sys.argv[3])
frames = int(sys.argv[4])
expected_src = sys.argv[5]
expected_red = sys.argv[6]
expected_blue = sys.argv[7]
expected_half = sys.argv[8]
expected_plus1 = sys.argv[9]

y_size = width * height
uv_w = width // 2
uv_h = height // 2
u_size = uv_w * uv_h
v_size = u_size
frame_bytes = y_size + u_size + v_size


def load(name: str) -> bytes:
    path = workdir / f"{name}.yuv"
    data = path.read_bytes()
    if len(data) != frame_bytes * frames:
        raise SystemExit(
            f"E2E FAIL: {name} size {len(data)} != {frame_bytes * frames}"
        )
    return data


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def planes(data: bytes):
    Y = bytearray()
    U = bytearray()
    V = bytearray()
    for i in range(frames):
        base = i * frame_bytes
        Y.extend(data[base : base + y_size])
        U.extend(data[base + y_size : base + y_size + u_size])
        V.extend(data[base + y_size + u_size : base + frame_bytes])
    return bytes(Y), bytes(U), bytes(V)


def mad(a: bytes, b: bytes) -> float:
    if len(a) != len(b):
        raise SystemExit("E2E FAIL: MAD length mismatch")
    total = 0
    for x, y in zip(a, b):
        total += abs(x - y)
    return total / len(a)


def mean(buf: bytes) -> float:
    return sum(buf) / len(buf)


failed = False


def expect(cond: bool, message: str) -> None:
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True


source = load("source")
Sy, Su, Sv = planes(source)
src_full = sha(source)
print(f"source_full_sha256={src_full}")
expect(src_full == expected_src, f"source SHA {src_full} != {expected_src}")

for name in ("report_only", "all_skip", "empty_segments", "invalid_order"):
    data = load(name)
    full = sha(data)
    Y, U, V = planes(data)
    y_mad = mad(Y, Sy)
    print(f"{name}_full_sha256={full}")
    print(f"{name}_y_mad={y_mad:.6f}")
    expect(data == source, f"{name} pixels differ from the source plate")
    expect(full == expected_src, f"{name} SHA {full} != source")
    expect(y_mad == 0.0, f"{name} Y MAD was {y_mad}, expected 0")
    print(f"{name}_copy_source=1")

anchors = {
    "colorhold_red": expected_red,
    "colorhold_blue": expected_blue,
    "exposure_plus_half": expected_half,
    "exposure_plus_1": expected_plus1,
}
metrics = {}
for name, expected_full in anchors.items():
    data = load(name)
    Y, U, V = planes(data)
    full = sha(data)
    y_mad = mad(Y, Sy)
    u_mad = mad(U, Su)
    v_mad = mad(V, Sv)
    y_mean = mean(Y)
    u_mean = mean(U)
    v_mean = mean(V)
    metrics[name] = (full, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean)
    print(f"{name}_full_sha256={full}")
    print(f"{name}_y_mad={y_mad:.6f}")
    print(f"{name}_u_mad={u_mad:.6f}")
    print(f"{name}_v_mad={v_mad:.6f}")
    print(f"{name}_y_mean={y_mean:.6f}")
    print(f"{name}_u_mean={u_mean:.6f}")
    print(f"{name}_v_mean={v_mean:.6f}")
    expect(full == expected_full, f"{name} full SHA {full} != {expected_full}")
    expect(data != source, f"{name} left the plate bit-identical to the source")

# Dual-segment exposure→colorhold.
dual = load("exposure_half_then_colorhold_red")
dY, dU, dV = planes(dual)
dual_full = sha(dual)
dual_y_mad = mad(dY, Sy)
dual_u_mad = mad(dU, Su)
dual_v_mad = mad(dV, Sv)
dual_y_mean = mean(dY)
dual_u_mean = mean(dU)
dual_v_mean = mean(dV)
print(f"exposure_half_then_colorhold_red_full_sha256={dual_full}")
print(f"exposure_half_then_colorhold_red_y_mad={dual_y_mad:.6f}")
print(f"exposure_half_then_colorhold_red_u_mad={dual_u_mad:.6f}")
print(f"exposure_half_then_colorhold_red_v_mad={dual_v_mad:.6f}")
print(f"exposure_half_then_colorhold_red_y_mean={dual_y_mean:.6f}")
print(f"exposure_half_then_colorhold_red_u_mean={dual_u_mean:.6f}")
print(f"exposure_half_then_colorhold_red_v_mean={dual_v_mean:.6f}")
expect(dual != source, "dual left the plate bit-identical to the source")
expect(
    dual_full != expected_red,
    f"dual SHA unexpectedly matched colorhold_red {expected_red}",
)
expect(
    dual_full != expected_half,
    f"dual SHA unexpectedly matched exposure_plus_half {expected_half}",
)
expect(
    dual_full != expected_blue,
    f"dual SHA unexpectedly matched colorhold_blue {expected_blue}",
)
expect(
    dual_full != expected_plus1,
    f"dual SHA unexpectedly matched exposure_plus_1 {expected_plus1}",
)
print("dual_sha_differs_from_single_segments=1")

# gbrp sandwich must differ from yuv-direct.
yuv_direct = load("yuv_direct_red")
yuv_full = sha(yuv_direct)
print(f"yuv_direct_red_full_sha256={yuv_full}")
expect(
    yuv_full != expected_red,
    "yuv-direct colorhold unexpectedly matched gbrp sandwich SHA",
)
expect(yuv_direct != load("colorhold_red"), "yuv-direct matched sandwich pixels")
print("gbrp_sandwich_differs_from_yuv_direct=1")

if failed:
    raise SystemExit(1)
print("metrics_ok=1")
APY

echo
echo "E2E OK"
