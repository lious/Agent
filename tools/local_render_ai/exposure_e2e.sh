#!/usr/bin/env bash
# Synthesize a reproducible testsrc2 plate (320x180 / 24 fps /
# 2.000 s / 48 frames) as raw yuv420p, run the Increment 34.03
# exposure planner, apply the planned `exposure` filter with real
# FFmpeg 7.1.5, and measure *planes* on the raw YUV (not
# decoder-expanded RGB).
#
# Locked apply graphs keep 320x180 / 48 frames / 2.000 s. Source
# full-frame SHA is
# 0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f.
# report_only, an empty spec and a double-zero (exposure=0 and
# black=0) must copy the source. A bare `exposure` and
# `exposure=0:black=0` are *not* identity on this plate and are
# contrast only. eq=brightness=0.5 and vibrance must not match the
# locked exposure SHAs and are never used as the implementation.
# Temporary files are cleaned up on exit.
# Honor STUDIO_P34_EXPOSURE_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P34_EXPOSURE_E2E_DIR:-$(mktemp -d /tmp/studio_p34_exposure_e2e.XXXXXX)}"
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
EXPECTED_HALF_SHA='254cb3a2565fad9f34f4e81668d2f164c600e5069c30bba975b69471a641590f'
EXPECTED_PLUS1_SHA='51c89b23179cde67317e8155d74a05dce18d2db76e17f83dbed40dcc672ab351'
EXPECTED_MINUS1_SHA='7106a8df4a1634a93ba730b4d6c897fe57e6ff04b2c355ccce745c82c6c20aa7'
EXPECTED_BLACK005_SHA='15b5e3a75d7bf384ae8833b1e53727d1bc4420841edbc61ada9e9eda8f1c980a'
EXPECTED_BARE_SHA='a1c1f81182288973a8764130a3a4d86abe6d75c8a258d4e852ee71d71820c376'
EXPECTED_EQ_SHA='c7f316dc78c2e2a6dbbfe4c4cd19188508846b0171b4818c76a1069b5dd6447e'
LOCKED_HALF='[0:v]exposure=exposure=0.5:black=0[vout]'
LOCKED_PLUS1='[0:v]exposure=exposure=1:black=0[vout]'
LOCKED_MINUS1='[0:v]exposure=exposure=-1:black=0[vout]'
LOCKED_BLACK005='[0:v]exposure=exposure=1:black=0.05[vout]'
echo "plate=testsrc2_320x180_24fps_2s_yuv420p"
echo "measure=raw_yuv420p_planes"
echo "expected_src_sha256=${EXPECTED_SRC_SHA}"
echo "expected_plus_half_sha256=${EXPECTED_HALF_SHA}"
echo "expected_plus_1_sha256=${EXPECTED_PLUS1_SHA}"
echo "expected_minus_1_sha256=${EXPECTED_MINUS1_SHA}"
echo "expected_black_0.05_sha256=${EXPECTED_BLACK005_SHA}"
echo "yuv_frame_bytes=${YUV_FRAME_BYTES}"

echo
echo "=== Compile exposure plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_exposure.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_exposure.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ExposurePlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, ExposureRequest>{
    'exposure_plus_half': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'exposure_plus_half',
    ),
    'exposure_plus_1': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'exposure_plus_1',
    ),
    'exposure_minus_1': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'exposure_minus_1',
    ),
    'report_only': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
    'empty_spec': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'double_zero': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      exposure: 0,
      black: 0,
    ),
    'out_of_range': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      exposure: 3.1,
    ),
    'caller_black_005': ExposureRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      exposure: 1,
      black: 0.05,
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
    stdout.writeln('exposure=${plan.exposure}');
    stdout.writeln('black=${plan.black}');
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
  "${WORKDIR}/compile_exposure.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in exposure_plus_half exposure_plus_1 exposure_minus_1 report_only empty_spec double_zero out_of_range caller_black_005; do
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
expect_empty double_zero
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

expect_code empty_spec insufficientExposureSpec
expect_code double_zero insufficientExposureSpec
expect_code out_of_range invalidExposureSpec

expect_graph() {
  local name="$1"
  local expected="$2"
  local got
  got="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ "${got}" != "${expected}" ]]; then
    echo "E2E FAIL: ${name} graph mismatch: got ${got}, expected ${expected}" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'eq=|vibrance|curves|hue=|colorbalance|enable=|format=yuv420p'; then
    echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${got}" >&2
    exit 1
  fi
  if [[ "${got}" == "exposure" ]]; then
    echo "E2E FAIL: ${name} emitted a bare exposure" >&2
    exit 1
  fi
  echo "${name}_filter_ok=1"
}

expect_graph exposure_plus_half "${LOCKED_HALF}"
expect_graph exposure_plus_1 "${LOCKED_PLUS1}"
expect_graph exposure_minus_1 "${LOCKED_MINUS1}"
expect_graph caller_black_005 "${LOCKED_BLACK005}"

apply_graph() {
  local src="$1"
  local graph="$2"
  local dest="$3"
  if [[ -z "${graph}" ]]; then
    cp "${src}" "${dest}"
    return
  fi
  if echo "${graph}" | grep -Eq 'eq=|vibrance|curves|hue=|colorbalance|enable='; then
    echo "E2E FAIL: graph impersonates a forbidden filter: ${graph}" >&2
    exit 1
  fi
  if [[ "${graph}" == "exposure" ]]; then
    echo "E2E FAIL: refusing to apply a bare exposure as the implementation" >&2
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

# Duration is taken from the 48-frame raw plate (48/24 = 2.000 s),
# not from a nut/ffv1 container timestamp that can read 1.958333 s.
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
echo "=== Contrast bare exposure (not the implementation; not identity) ==="
apply_vf "${WORKDIR}/source.yuv" "exposure" "${WORKDIR}/bare_exposure.yuv"

echo
echo "=== Contrast exposure=0:black=0 (not the implementation; not identity) ==="
apply_vf "${WORKDIR}/source.yuv" "exposure=0:black=0" "${WORKDIR}/zero_zero_applied.yuv"

echo
echo "=== Contrast eq=brightness=0.5 (not the implementation) ==="
apply_vf "${WORKDIR}/source.yuv" "eq=brightness=0.5" "${WORKDIR}/eq_brightness.yuv"

echo
echo "=== Contrast vibrance (default; not the implementation) ==="
apply_vf "${WORKDIR}/source.yuv" "vibrance" "${WORKDIR}/vibrance.yuv"

echo
echo "=== Contrast vibrance=intensity=0 (not the implementation) ==="
apply_vf "${WORKDIR}/source.yuv" "vibrance=intensity=0" "${WORKDIR}/vibrance_zero.yuv"

apply_named exposure_plus_half
apply_named exposure_plus_1
apply_named exposure_minus_1
apply_named report_only
apply_named empty_spec
apply_named double_zero
apply_named out_of_range
apply_named caller_black_005

echo
echo "=== Accept luma / chroma metrics ==="
python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${EXPECTED_SRC_SHA}" "${EXPECTED_HALF_SHA}" \
  "${EXPECTED_PLUS1_SHA}" "${EXPECTED_MINUS1_SHA}" \
  "${EXPECTED_BLACK005_SHA}" "${EXPECTED_BARE_SHA}" \
  "${EXPECTED_EQ_SHA}" << 'APY'
from pathlib import Path
import hashlib
import sys

work = Path(sys.argv[1])
width, height, frames = map(int, sys.argv[2:5])
(
    expected_src_sha,
    expected_half_sha,
    expected_plus1_sha,
    expected_minus1_sha,
    expected_black005_sha,
    expected_bare_sha,
    expected_eq_sha,
) = sys.argv[5:12]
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


def changed_frac(a, b):
    return sum(1 for x, y in zip(a, b) if x != y) / len(a)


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
src_u_mean = mean(Su)
src_v_mean = mean(Sv)

print(f"source_full_sha256={src_full}")
print(f"source_y_sha256={sha(Sy)}")
print(f"source_u_sha256={sha(Su)}")
print(f"source_v_sha256={sha(Sv)}")
print(f"source_y_mean={src_y_mean:.3f}")
print(f"source_u_mean={src_u_mean:.3f}")
print(f"source_v_mean={src_v_mean:.3f}")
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
expect(abs(src_y_mean - 121.598) < 0.0015, f"source Y mean {src_y_mean} != 121.598")

# copy_source cases must be bit-identical to the source plate.
for name in ("report_only", "empty_spec", "double_zero", "out_of_range"):
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    expect(data == source, f"{name} pixels differ from the source plate")
    expect(full == expected_src_sha, f"{name} SHA {full} != source")
    expect(Y == Sy, f"{name} changed luma")
    expect(y_mad == 0.0, f"{name} Y MAD was {y_mad}, expected 0")
    print(f"{name}_copy_source=1")

# Applied presets: locked full SHA, declared Y mean / MAD, size kept.
anchors = {
    "exposure_plus_half": (expected_half_sha, None, None),
    "exposure_plus_1": (expected_plus1_sha, 130.604, 9.01),
    "exposure_minus_1": (expected_minus1_sha, 69.044, 52.55),
}
stats = {}
for name, (expected_full, y_mean_anchor, y_mad_anchor) in anchors.items():
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    stats[name] = (y_mad, y_mean, full)
    expect(full == expected_full, f"{name} full SHA {full} != {expected_full}")
    expect(data != source, f"{name} left the plate bit-identical to the source")
    if y_mean_anchor is not None:
        expect(
            abs(y_mean - y_mean_anchor) < 0.0015,
            f"{name} Y mean {y_mean} != {y_mean_anchor}",
        )
    if y_mad_anchor is not None:
        expect(
            abs(y_mad - y_mad_anchor) < 0.01,
            f"{name} Y MAD {y_mad} != {y_mad_anchor}",
        )

print("exposure_plus_half_size_kept=1")
print("exposure_plus_1_size_kept=1")
print("exposure_minus_1_size_kept=1")

# Optional black=0.05 contrast: must differ from exposure=1:black=0.
black005 = load("caller_black_005")
bY, bU, bV, by_mad, bu_mad, bv_mad, by_mean, bu_mean, bv_mean, bfull = report_planes(
    "caller_black_005", black005, Sy, Su, Sv
)
print(f"caller_black_005_differs_from_plus_1={int(bfull != expected_plus1_sha)}")
expect(bfull == expected_black005_sha, f"black=0.05 SHA {bfull} != {expected_black005_sha}")
expect(bfull != expected_plus1_sha, "black=0.05 unexpectedly matched exposure=1:black=0")
expect(black005 != load("exposure_plus_1"), "black=0.05 matched plus_1 pixels")

# Bare exposure / explicit zero-zero are not identity. They justify
# the empty-graph path and must not be used as the implementation.
for name, label in (
    ("bare_exposure", "bare exposure"),
    ("zero_zero_applied", "exposure=0:black=0"),
):
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    frac = changed_frac(Sy, Y)
    print(f"{name}_y_changed_frac={frac:.4f}")
    expect(data != source, f"{label} unexpectedly matched the source plate")
    expect(full == expected_bare_sha, f"{label} SHA {full} != {expected_bare_sha}")
    expect(abs(y_mad - 0.275) < 0.01, f"{label} Y MAD {y_mad} != ~0.275")
    expect(abs(frac - 0.113) < 0.01, f"{label} Y changed frac {frac} != ~0.113")
    expect(full != expected_src_sha, f"{label} unexpectedly matched the source SHA")

print("bare_exposure_is_not_identity=1")
print("zero_zero_applied_is_not_identity=1")

# eq=brightness=0.5 must not equal exposure=0.5.
eq = load("eq_brightness")
eY, eU, eV, ey_mad, eu_mad, ev_mad, ey_mean, eu_mean, ev_mean, efull = report_planes(
    "eq_brightness", eq, Sy, Su, Sv
)
expect(efull == expected_eq_sha, f"eq=brightness=0.5 SHA {efull} != {expected_eq_sha}")
expect(efull != expected_half_sha, "eq=brightness=0.5 unexpectedly matched exposure=0.5")
expect(eq != load("exposure_plus_half"), "eq=brightness=0.5 matched plus_half pixels")
print("eq_brightness_does_not_match_exposure=1")

# vibrance (default or intensity=0) must not satisfy locked SHAs.
for name in ("vibrance", "vibrance_zero"):
    data = load(name)
    Y, U, V, y_mad, u_mad, v_mad, y_mean, u_mean, v_mean, full = report_planes(
        name, data, Sy, Su, Sv
    )
    expect(full != expected_half_sha, f"{name} unexpectedly matched plus_half SHA")
    expect(full != expected_plus1_sha, f"{name} unexpectedly matched plus_1 SHA")
    expect(full != expected_minus1_sha, f"{name} unexpectedly matched minus_1 SHA")
    expect(full != expected_src_sha, f"{name} unexpectedly matched the source SHA")
print("vibrance_does_not_match_exposure=1")
print("implementation_is_exposure_not_eq_or_vibrance=1")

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
