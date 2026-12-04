#!/usr/bin/env bash
# Synthesize a reproducible SMPTE-bars plate (320x180 / 24 fps /
# 2.000 s / 48 frames, lavfi smptebars) as raw yuv420p, run the
# Increment 33.03 chromashift planner, apply the planned
# `chromashift` filter with real FFmpeg 7.1.5, and measure *planes*
# on the raw YUV (not decoder-expanded RGB).
#
# chroma_shift_mild / chroma_shift_strong must keep the luma SHA
# (local Y SHA
# 500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4,
# Y MAD=0) and measurably move UV (local UV MAD 4.6235 / 18.4939).
# The source full-frame SHA is
# 8266b2ee18599cac8ada2fb97da3bd7e2815c774a533e9e7557303c4e6a45e80.
# report_only, an empty spec, an all-zero vector and an out-of-range
# shift must copy the source. rgbashift / hqdn3d are contrast only
# (hqdn3d also changes luma) and must not be used as the
# implementation. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_chromashift_e2e.XXXXXX)"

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
EXPECTED_SRC_SHA='8266b2ee18599cac8ada2fb97da3bd7e2815c774a533e9e7557303c4e6a45e80'
EXPECTED_Y_SHA='500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4'
EXPECTED_MILD_SHA='6815f3858adf6b45139769db7b7f985efd0870b7708e6cff2efea9031c89b049'
EXPECTED_STRONG_SHA='1bde48bfb4785f9e09ca9ab75d144ebc2e01db5d87c471de16fbaedf3f4b8b23'
LOCKED_MILD='[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]'
LOCKED_STRONG='[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]'
echo "plate=smptebars_320x180_24fps_2s_yuv420p"
echo "measure=raw_yuv420p_planes"
echo "expected_src_sha256=${EXPECTED_SRC_SHA}"
echo "expected_y_sha256=${EXPECTED_Y_SHA}"
echo "expected_mild_sha256=${EXPECTED_MILD_SHA}"
echo "expected_strong_sha256=${EXPECTED_STRONG_SHA}"
echo "yuv_frame_bytes=${YUV_FRAME_BYTES}"

echo
echo "=== Compile chromashift plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_chromashift.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_chromashift.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ChromashiftPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, ChromashiftRequest>{
    'chroma_shift_mild': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'chroma_shift_mild',
    ),
    'chroma_shift_strong': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'chroma_shift_strong',
    ),
    'report_only': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
    'empty_spec': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'all_zero': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      cbh: 0,
      cbv: 0,
      crh: 0,
      crv: 0,
      edge: 'smear',
    ),
    'out_of_range': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      cbh: 256,
    ),
    'caller_wrap': ChromashiftRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      cbh: 2,
      cbv: 0,
      crh: -2,
      crv: 0,
      edge: 'wrap',
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.filter').writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json').writeAsStringSync(
      '${plan.toCanonicalJsonString()}\n',
    );
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode}');
    stdout.writeln('cbh=${plan.cbh}');
    stdout.writeln('cbv=${plan.cbv}');
    stdout.writeln('crh=${plan.crh}');
    stdout.writeln('crv=${plan.crv}');
    stdout.writeln('edge=${plan.edge}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('frameCount=${plan.frameCount}');
    stdout.writeln('width=${plan.width}');
    stdout.writeln('height=${plan.height}');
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
  "${WORKDIR}/compile_chromashift.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in chroma_shift_mild chroma_shift_strong report_only empty_spec all_zero out_of_range caller_wrap; do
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
expect_empty empty_spec
expect_empty all_zero
expect_empty out_of_range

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

expect_code empty_spec insufficientChromashiftSpec
expect_code all_zero insufficientChromashiftSpec
expect_code out_of_range invalidChromashiftSpec

expect_graph() {
  local name="$1"
  local expected="$2"
  local got
  got="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ "${got}" != "${expected}" ]]; then
    echo "E2E FAIL: ${name} graph mismatch: got ${got}, expected ${expected}" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'rgbashift|lenscorrection|eq=|hue=|chromanr|hqdn3d|enable=|format=yuv420p'; then
    echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${got}" >&2
    exit 1
  fi
  if [[ "${got}" == "chromashift" ]]; then
    echo "E2E FAIL: ${name} emitted a bare chromashift" >&2
    exit 1
  fi
  echo "${name}_filter_ok=1"
}

expect_graph chroma_shift_mild "${LOCKED_MILD}"
expect_graph chroma_shift_strong "${LOCKED_STRONG}"
expect_graph caller_wrap '[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=wrap[vout]'

apply_graph() {
  local src="$1"
  local graph="$2"
  local dest="$3"
  if [[ -z "${graph}" ]]; then
    cp "${src}" "${dest}"
    return
  fi
  if echo "${graph}" | grep -Eq 'rgbashift|lenscorrection|eq=|hue=|chromanr|hqdn3d|enable='; then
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

apply_vf() {
  local src="$1"
  local vf="$2"
  local dest="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -f rawvideo -pix_fmt yuv420p -s ${WIDTH}x${HEIGHT} -r ${FPS} \
    -i "${src}" \
    -vf "${vf}" \
    -frames:v ${FRAMES} -pix_fmt yuv420p -f rawvideo \
    "${dest}"
}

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

SRC_SHA="$(sha256sum "${WORKDIR}/source.yuv" | awk '{print $1}')"
echo "source_full_sha256=${SRC_SHA}"
if [[ "${SRC_SHA}" != "${EXPECTED_SRC_SHA}" ]]; then
  echo "E2E FAIL: source SHA ${SRC_SHA} != ${EXPECTED_SRC_SHA}" >&2
  exit 1
fi

apply_named() {
  local name="$1"
  local graph
  graph="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "filterGraph=${graph}"
  apply_graph "${WORKDIR}/source.yuv" "${graph}" "${WORKDIR}/${name}.yuv"
}

# Contrast paths only — never used as the implementation under test.
echo
echo "=== Contrast hqdn3d=4:3:6:4.5 on the same plate (not the implementation) ==="
apply_vf "${WORKDIR}/source.yuv" "hqdn3d=4:3:6:4.5" "${WORKDIR}/hqdn3d.yuv"

echo
echo "=== Contrast rgbashift=rh=-2:bh=2 (not the implementation) ==="
# rgbashift operates on RGBA; convert around it so the contrast is a
# real pixel change on the same raw yuv420p canvas, not a planner path.
apply_vf "${WORKDIR}/source.yuv" \
  "format=rgba,rgbashift=rh=-2:bh=2,format=yuv420p" \
  "${WORKDIR}/rgbashift.yuv"

apply_named chroma_shift_mild
apply_named chroma_shift_strong
apply_named report_only
apply_named empty_spec
apply_named all_zero
apply_named out_of_range
apply_named caller_wrap

echo
echo "=== Accept luma / chroma metrics ==="
python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${EXPECTED_SRC_SHA}" "${EXPECTED_Y_SHA}" \
  "${EXPECTED_MILD_SHA}" "${EXPECTED_STRONG_SHA}" << 'APY'
from pathlib import Path
import hashlib
import sys

work = Path(sys.argv[1])
width, height, frames = map(int, sys.argv[2:5])
expected_src_sha, expected_y_sha, expected_mild_sha, expected_strong_sha = sys.argv[5:9]
y_size = width * height
uv_size = (width // 2) * (height // 2)
frame_bytes = y_size + 2 * uv_size
expected_bytes = frame_bytes * frames


def load(name):
    data = (work / f"{name}.yuv").read_bytes()
    if len(data) != expected_bytes:
        print(f"E2E FAIL: {name} size {len(data)} != {expected_bytes}", file=sys.stderr)
        sys.exit(1)
    return data


def planes(data):
    ys, us, vs = [], [], []
    for i in range(frames):
        base = i * frame_bytes
        ys.append(data[base:base + y_size])
        us.append(data[base + y_size:base + y_size + uv_size])
        vs.append(data[base + y_size + uv_size:base + frame_bytes])
    return b"".join(ys), b"".join(us), b"".join(vs)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def mad(a, b):
    return sum(abs(x - y) for x, y in zip(a, b)) / len(a)


source = load("source")
Sy, Su, Sv = planes(source)
Suv = Su + Sv
src_full = sha(source)
src_y = sha(Sy)

print(f"source_full_sha256={src_full}")
print(f"source_y_sha256={src_y}")
print(f"source_width={width}")
print(f"source_height={height}")
print(f"source_frames={frames}")
print(f"source_duration_s={frames / 24.0:.3f}")

failed = False


def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True


expect(src_full == expected_src_sha, f"source SHA {src_full} != {expected_src_sha}")
expect(src_y == expected_y_sha, f"source Y SHA {src_y} != {expected_y_sha}")

# copy_source cases must be bit-identical to the source plate.
for name in ("report_only", "empty_spec", "all_zero", "out_of_range"):
    data = load(name)
    Y, U, V = planes(data)
    print(f"{name}_full_sha256={sha(data)}")
    print(f"{name}_y_sha256={sha(Y)}")
    print(f"{name}_y_mad={mad(Sy, Y):.6f}")
    print(f"{name}_uv_mad={mad(Suv, U + V):.4f}")
    expect(data == source, f"{name} pixels differ from the source plate")
    expect(sha(data) == expected_src_sha, f"{name} SHA {sha(data)} != source")
    expect(Y == Sy, f"{name} changed luma")
    print(f"{name}_copy_source=1")

# Applied presets: luma bit-identical, UV moved, locked full SHA.
anchors = {
    "chroma_shift_mild": (expected_mild_sha, 5.5283, 3.7186, 4.6235),
    "chroma_shift_strong": (expected_strong_sha, 22.1133, 14.8744, 18.4939),
}
stats = {}
for name, (expected_full, u_anchor, v_anchor, uv_anchor) in anchors.items():
    data = load(name)
    Y, U, V = planes(data)
    y_mad = mad(Sy, Y)
    u_mad = mad(Su, U)
    v_mad = mad(Sv, V)
    uv_mad = mad(Suv, U + V)
    full = sha(data)
    y_sha = sha(Y)
    stats[name] = (y_mad, u_mad, v_mad, uv_mad, y_sha, full)
    print(f"{name}_width={width}")
    print(f"{name}_height={height}")
    print(f"{name}_frames={frames}")
    print(f"{name}_duration_s={frames / 24.0:.3f}")
    print(f"{name}_y_sha256={y_sha}")
    print(f"{name}_y_mad={y_mad:.6f}")
    print(f"{name}_u_mad={u_mad:.4f}")
    print(f"{name}_v_mad={v_mad:.4f}")
    print(f"{name}_uv_mad={uv_mad:.4f}")
    print(f"{name}_full_sha256={full}")
    expect(Y == Sy, f"{name} changed luma")
    expect(y_sha == expected_y_sha, f"{name} luma SHA {y_sha} != {expected_y_sha}")
    expect(y_mad == 0.0, f"{name} Y MAD was {y_mad}, expected 0")
    expect(full == expected_full, f"{name} full SHA {full} != {expected_full}")
    expect(abs(u_mad - u_anchor) < 0.00015, f"{name} U MAD {u_mad} != {u_anchor}")
    expect(abs(v_mad - v_anchor) < 0.00015, f"{name} V MAD {v_mad} != {v_anchor}")
    expect(abs(uv_mad - uv_anchor) < 0.00015, f"{name} UV MAD {uv_mad} != {uv_anchor}")
    expect(data != source, f"{name} left the plate bit-identical to the source")

mild_uv = stats["chroma_shift_mild"][3]
strong_uv = stats["chroma_shift_strong"][3]
print(f"strong_uv_mad_over_mild={strong_uv / mild_uv:.4f}")
expect(
    abs((strong_uv / mild_uv) - 4.0) < 0.05,
    f"strong UV MAD {strong_uv} is not ~4x mild {mild_uv}",
)
print("chroma_shift_mild_luma_kept=1")
print("chroma_shift_strong_luma_kept=1")
print("strength_order_strong_about_4x_mild=1")

# wrap contrast: same shifts as mild, different edge, different SHA.
wrap = load("caller_wrap")
Wy, Wu, Wv = planes(wrap)
wrap_uv = mad(Suv, Wu + Wv)
wrap_full = sha(wrap)
print(f"caller_wrap_full_sha256={wrap_full}")
print(f"caller_wrap_y_sha256={sha(Wy)}")
print(f"caller_wrap_y_mad={mad(Sy, Wy):.6f}")
print(f"caller_wrap_uv_mad={wrap_uv:.4f}")
expect(Wy == Sy, "wrap contrast changed luma")
expect(wrap_full != expected_mild_sha, "wrap contrast unexpectedly matched mild smear SHA")
expect(abs(wrap_uv - 5.1764) < 0.00015, f"wrap UV MAD {wrap_uv} != 5.1764")
print("wrap_differs_from_smear=1")

# hqdn3d contrast: must move luma — proving the path cannot be faked.
hq = load("hqdn3d")
Hy, Hu, Hv = planes(hq)
hq_y_sha = sha(Hy)
hq_uv_mad = mad(Suv, Hu + Hv)
hq_y_mad = mad(Sy, Hy)
print(f"hqdn3d_y_sha256={hq_y_sha}")
print(f"hqdn3d_y_changed={int(Hy != Sy)}")
print(f"hqdn3d_y_mad={hq_y_mad:.6f}")
print(f"hqdn3d_uv_mad={hq_uv_mad:.4f}")
print(f"hqdn3d_full_sha256={sha(hq)}")
expect(Hy != Sy, "hqdn3d contrast unexpectedly left luma unchanged")
expect(hq_y_sha != expected_y_sha, "hqdn3d contrast unexpectedly kept the luma SHA")
expect(sha(hq) != expected_mild_sha, "hqdn3d contrast unexpectedly matched mild SHA")
expect(sha(hq) != expected_strong_sha, "hqdn3d contrast unexpectedly matched strong SHA")
print("hqdn3d_contrast_moves_luma=1")

# rgbashift contrast: must not match the locked chromashift SHAs.
rb = load("rgbashift")
Ry, Ru, Rv = planes(rb)
print(f"rgbashift_full_sha256={sha(rb)}")
print(f"rgbashift_y_sha256={sha(Ry)}")
print(f"rgbashift_y_mad={mad(Sy, Ry):.6f}")
print(f"rgbashift_uv_mad={mad(Suv, Ru + Rv):.4f}")
expect(sha(rb) != expected_mild_sha, "rgbashift contrast unexpectedly matched mild SHA")
expect(sha(rb) != expected_strong_sha, "rgbashift contrast unexpectedly matched strong SHA")
expect(rb != load("chroma_shift_mild"), "rgbashift contrast matched the mild chromashift output")
print("rgbashift_contrast_does_not_match_chromashift=1")
print("implementation_is_chromashift_not_rgbashift_or_hqdn3d=1")

print(f"frame_size_kept={width}x{height}")
print(f"duration_kept_s={frames / 24.0:.3f}")
print(f"frames_kept={frames}")

if failed:
    sys.exit(1)
print("metrics_pass=1")
APY

echo
echo "frame_size_kept=320x180"
echo "duration_kept_s=2.000"
echo "frames_kept=48"
echo "report_only_sha_matches_source=1"
echo "luma_sha_kept_on_applied_presets=1"

echo
echo "E2E OK"
