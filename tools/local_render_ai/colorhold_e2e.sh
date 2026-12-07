#!/usr/bin/env bash
# Synthesize a reproducible testsrc2 plate (320x180 / 24 fps /
# 2.000 s / 48 frames) as raw yuv420p, run the Increment 35.03
# colorhold planner, apply the planned `colorhold` sandwich with
# real FFmpeg 7.1.5, and measure *planes* on the raw YUV (not
# decoder-expanded RGB).
#
# Locked apply graphs keep 320x180 / 48 frames / 2.000 s. Source
# full-frame SHA is
# 0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f.
# report_only and an empty spec must copy the source. A bare
# `colorhold` and `color=black:similarity=1:blend=1` are *not*
# identity on this plate and are contrast only. The gbrp sandwich
# must differ from the same params applied directly on yuv420p.
# selectivecolor / eq / hue / vibrance / colorbalance / chromashift
# must not match the locked colorhold SHAs and are never used as
# the implementation. Temporary files are cleaned up on exit.
# Honor STUDIO_P35_COLORHOLD_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P35_COLORHOLD_E2E_DIR:-$(mktemp -d /tmp/studio_p35_colorhold_e2e.XXXXXX)}"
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
EXPECTED_YUV_PASSTHROUGH_SHA='036b97370c46373c92b947a0168742da6455a86c476cf0891be7933a0c0ba05c'
LOCKED_RED='[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]'
LOCKED_BLUE='[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]'
LOCKED_HEX='[0:v]format=gbrp,colorhold=color=0xFF0000:similarity=0.3:blend=0.0,format=yuv420p[vout]'
echo "plate=testsrc2_320x180_24fps_2s_yuv420p"
echo "measure=raw_yuv420p_planes"
echo "expected_src_sha256=${EXPECTED_SRC_SHA}"
echo "expected_colorhold_red_sha256=${EXPECTED_RED_SHA}"
echo "expected_colorhold_blue_sha256=${EXPECTED_BLUE_SHA}"
echo "expected_yuv_passthrough_sha256=${EXPECTED_YUV_PASSTHROUGH_SHA}"
echo "yuv_frame_bytes=${YUV_FRAME_BYTES}"

echo
echo "=== Compile colorhold plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_colorhold.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_colorhold.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ColorholdPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, ColorholdRequest>{
    'colorhold_red': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'colorhold_red',
    ),
    'colorhold_blue': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'colorhold_blue',
    ),
    'report_only': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
    'empty_spec': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'out_of_range': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      color: 'red',
      similarity: 0,
    ),
    'caller_hex': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      color: '0xFF0000',
      similarity: 0.3,
      blend: 0.0,
    ),
    'caller_black_1_1': ColorholdRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      color: 'black',
      similarity: 1,
      blend: 1,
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
    stdout.writeln('color=${plan.color}');
    stdout.writeln('similarity=${plan.similarity}');
    stdout.writeln('blend=${plan.blend}');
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
  "${WORKDIR}/compile_colorhold.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in colorhold_red colorhold_blue report_only empty_spec out_of_range caller_hex caller_black_1_1; do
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

expect_code empty_spec insufficientColorholdSpec
expect_code out_of_range invalidColorholdSpec

expect_graph() {
  local name="$1"
  local expected="$2"
  local got
  got="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ "${got}" != "${expected}" ]]; then
    echo "E2E FAIL: ${name} graph mismatch: got ${got}, expected ${expected}" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'selectivecolor|eq=|vibrance|hue=|colorbalance|chromashift|enable='; then
    echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${got}" >&2
    exit 1
  fi
  if [[ "${got}" == "colorhold" ]]; then
    echo "E2E FAIL: ${name} emitted a bare colorhold" >&2
    exit 1
  fi
  if ! echo "${got}" | grep -q 'format=gbrp'; then
    echo "E2E FAIL: ${name} omitted format=gbrp: ${got}" >&2
    exit 1
  fi
  if ! echo "${got}" | grep -q 'format=yuv420p'; then
    echo "E2E FAIL: ${name} omitted format=yuv420p: ${got}" >&2
    exit 1
  fi
  echo "${name}_filter_ok=1"
}

expect_graph colorhold_red "${LOCKED_RED}"
expect_graph colorhold_blue "${LOCKED_BLUE}"
expect_graph caller_hex "${LOCKED_HEX}"

apply_graph() {
  local src="$1"
  local graph="$2"
  local dest="$3"
  if [[ -z "${graph}" ]]; then
    cp "${src}" "${dest}"
    return
  fi
  if echo "${graph}" | grep -Eq 'selectivecolor|eq=|vibrance|hue=|colorbalance|chromashift|enable='; then
    echo "E2E FAIL: graph impersonates a forbidden filter: ${graph}" >&2
    exit 1
  fi
  if [[ "${graph}" == "colorhold" ]]; then
    echo "E2E FAIL: refusing to apply a bare colorhold as the implementation" >&2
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

# Contrast paths only — never used as the implementation under test.
echo
echo "=== Contrast bare colorhold (not the implementation; not identity) ==="
apply_vf "${WORKDIR}/source.yuv" "colorhold" "${WORKDIR}/bare_colorhold.yuv"

echo
echo "=== Contrast black/1/1 sandwich (not identity; not report_only) ==="
apply_graph "${WORKDIR}/source.yuv" \
  '[0:v]format=gbrp,colorhold=color=black:similarity=1.0:blend=1.0,format=yuv420p[vout]' \
  "${WORKDIR}/black_1_1.yuv"

echo
echo "=== Contrast yuv passthrough (no format=gbrp; not the implementation) ==="
apply_graph "${WORKDIR}/source.yuv" \
  '[0:v]colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]' \
  "${WORKDIR}/yuv_passthrough.yuv"

echo
echo "=== Contrast selectivecolor (not the implementation) ==="
apply_vf "${WORKDIR}/source.yuv" "selectivecolor=reds=1 0 0 0" "${WORKDIR}/selectivecolor.yuv" || \
  apply_vf "${WORKDIR}/source.yuv" "selectivecolor" "${WORKDIR}/selectivecolor.yuv"

echo
echo "=== Contrast eq / hue / vibrance / colorbalance / chromashift ==="
apply_vf "${WORKDIR}/source.yuv" "eq=saturation=0" "${WORKDIR}/eq_sat.yuv"
apply_vf "${WORKDIR}/source.yuv" "hue=s=0" "${WORKDIR}/hue_s0.yuv"
apply_vf "${WORKDIR}/source.yuv" "vibrance" "${WORKDIR}/vibrance.yuv"
apply_vf "${WORKDIR}/source.yuv" "colorbalance=rs=0.1" "${WORKDIR}/colorbalance.yuv"
apply_vf "${WORKDIR}/source.yuv" "chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear" "${WORKDIR}/chromashift.yuv"

apply_named colorhold_red
apply_named colorhold_blue
apply_named report_only
apply_named empty_spec
apply_named out_of_range
apply_named caller_hex
apply_named caller_black_1_1

echo
echo "=== Accept luma / chroma metrics ==="
python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${EXPECTED_SRC_SHA}" "${EXPECTED_RED_SHA}" \
  "${EXPECTED_BLUE_SHA}" "${EXPECTED_YUV_PASSTHROUGH_SHA}" << 'APY'
from pathlib import Path
import hashlib
import sys

work = Path(sys.argv[1])
width, height, frames = map(int, sys.argv[2:5])
(
    expected_src_sha,
    expected_red_sha,
    expected_blue_sha,
    expected_yuv_passthrough_sha,
) = sys.argv[5:9]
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


def mean(a):
    return sum(a) / len(a)


def report_planes(name, data, Sy, Su, Sv):
    Y, U, V = planes(data)
    y_mad = mad(Sy, Y)
    u_mad = mad(Su, U)
    v_mad = mad(Sv, V)
    y_mean = mean(Y)
    u_mean = mean(U)
    v_mean = mean(V)
    full = sha(data)
    print(f"{name}_width={width}")
    print(f"{name}_height={height}")
    print(f"{name}_frames={frames}")
    print(f"{name}_duration_s={frames / 24.0:.3f}")
    print(f"{name}_full_sha256={full}")
    print(f"{name}_y_sha256={sha(Y)}")
    print(f"{name}_u_sha256={sha(U)}")
    print(f"{name}_v_sha256={sha(V)}")
    print(f"{name}_y_mean={y_mean:.3f}")
    print(f"{name}_u_mean={u_mean:.3f}")
    print(f"{name}_v_mean={v_mean:.3f}")
    print(f"{name}_y_mad={y_mad:.6f}")
    print(f"{name}_u_mad={u_mad:.6f}")
    print(f"{name}_v_mad={v_mad:.6f}")
    return Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full


source = load("source")
Sy, Su, Sv = planes(source)
src_full = sha(source)
src_y_mean = mean(Sy)

print(f"source_full_sha256={src_full}")
print(f"source_y_sha256={sha(Sy)}")
print(f"source_u_sha256={sha(Su)}")
print(f"source_v_sha256={sha(Sv)}")
print(f"source_y_mean={src_y_mean:.3f}")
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

# copy_source cases must be bit-identical to the source plate.
for name in ("report_only", "empty_spec", "out_of_range"):
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    expect(data == source, f"{name} pixels differ from the source plate")
    expect(full == expected_src_sha, f"{name} SHA {full} != source")
    expect(Y == Sy, f"{name} changed luma")
    expect(y_mad == 0.0, f"{name} Y MAD was {y_mad}, expected 0")
    print(f"{name}_copy_source=1")

# Applied presets: locked full SHA, size kept.
anchors = {
    "colorhold_red": expected_red_sha,
    "colorhold_blue": expected_blue_sha,
}
for name, expected_full in anchors.items():
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    expect(full == expected_full, f"{name} full SHA {full} != {expected_full}")
    expect(data != source, f"{name} left the plate bit-identical to the source")

print("colorhold_red_size_kept=1")
print("colorhold_blue_size_kept=1")

# color=red and color=0xFF0000 must be bit-identical on the locked red graph.
hex_data = load("caller_hex")
red_data = load("colorhold_red")
hY, hU, hV, hy_mad, hu_mad, hv_mad, hy_mean, hu_mean, hv_mean, hfull = report_planes(
    "caller_hex", hex_data, Sy, Su, Sv
)
expect(hex_data == red_data, "color=0xFF0000 differed from color=red")
expect(hfull == expected_red_sha, f"0xFF0000 SHA {hfull} != red locked SHA")
print("color_red_equals_0xFF0000=1")

# gbrp sandwich must differ from yuv passthrough.
yuv = load("yuv_passthrough")
yY, yU, yV, yy_mad, yu_mad, yv_mad, yy_mean, yu_mean, yv_mean, yfull = report_planes(
    "yuv_passthrough", yuv, Sy, Su, Sv
)
expect(
    yfull == expected_yuv_passthrough_sha,
    f"yuv passthrough SHA {yfull} != {expected_yuv_passthrough_sha}",
)
expect(yfull != expected_red_sha, "yuv passthrough unexpectedly matched gbrp sandwich")
expect(yuv != red_data, "yuv passthrough matched sandwich pixels")
print("gbrp_sandwich_differs_from_yuv_passthrough=1")

# Bare colorhold is not identity / not report_only.
bare = load("bare_colorhold")
bY, bU, bV, by_mad, bu_mad, bv_mad, by_mean, bu_mean, bv_mean, bfull = report_planes(
    "bare_colorhold", bare, Sy, Su, Sv
)
expect(bare != source, "bare colorhold unexpectedly matched the source plate")
expect(bfull != expected_src_sha, "bare colorhold matched source SHA")
expect(bfull != expected_red_sha, "bare colorhold matched locked red SHA")
print("bare_colorhold_is_not_identity=1")

# black/1/1 is not identity (Y MAD ~0.42).
black11 = load("black_1_1")
kY, kU, kV, ky_mad, ku_mad, kv_mad, ky_mean, ku_mean, kv_mean, kfull = report_planes(
    "black_1_1", black11, Sy, Su, Sv
)
expect(black11 != source, "black/1/1 unexpectedly matched the source plate")
expect(abs(ky_mad - 0.42) < 0.05, f"black/1/1 Y MAD {ky_mad} != ~0.42")
expect(kfull != expected_src_sha, "black/1/1 matched source SHA")
print("black_1_1_is_not_identity=1")

# Planner-emitted black/1/1 sandwich matches the contrast path.
caller_black = load("caller_black_1_1")
expect(caller_black == black11, "planner black/1/1 differed from contrast sandwich")
print("caller_black_1_1_emits_sandwich=1")

# Impersonators must not satisfy locked SHAs.
for name in (
    "selectivecolor",
    "eq_sat",
    "hue_s0",
    "vibrance",
    "colorbalance",
    "chromashift",
):
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    expect(full != expected_red_sha, f"{name} unexpectedly matched red SHA")
    expect(full != expected_blue_sha, f"{name} unexpectedly matched blue SHA")
print("impersonators_do_not_match_colorhold=1")
print("implementation_is_colorhold_sandwich=1")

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

echo
echo "E2E OK"
