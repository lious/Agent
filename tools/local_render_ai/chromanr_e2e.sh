#!/usr/bin/env bash
# Synthesize a reproducible SMPTE-bars plate (320x180 / 24 fps /
# 2.000 s / 48 frames, lavfi smptebars) as raw yuv420p, add
# chroma-only noise (noise=c0s=0:c1s=30:c2s=30 with independent
# c1_seed=1 / c2_seed=2), run the Increment 32.03 chromanr planner,
# apply the planned `chromanr` filter with real FFmpeg 7.1.5, and
# measure *planes* on the raw YUV (not decoder-expanded RGB).
#
# chromanr_medium must keep the luma SHA of both the clean and
# noised plates (local Y SHA
# 500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4,
# Y MAD=0) and measurably reduce UV vs the noised source (local UV
# MAD≈4.49, U stddev 50.72→49.33). report_only must be bit-identical
# to the noised plate. A clean plate plus chromanr may be identity,
# so acceptance uses the UV-noised plate. hqdn3d on the same noised
# plate is a contrast only (it changes luma SHA and barely moves UV)
# and must not be used as the implementation. Temporary files are
# cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_chromanr_e2e.XXXXXX)"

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
# Independent U/V seeds as required by Phase 32 §32.03. On this
# machine's FFmpeg 7.1.5 the UV-noised plate SHA is deterministic
# and matches the unseeded `noise=c0s=0:c1s=30:c2s=30` path; the
# seeds are still written explicitly so the recipe cannot silently
# become time-based if a later FFmpeg changes the default of -1.
NOISE_FILTER='noise=c0s=0:c1s=30:c2s=30:c1_seed=1:c2_seed=2'
EXPECTED_Y_SHA='500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4'
echo "plate=smptebars_320x180_24fps_2s_yuv420p"
echo "measure=raw_yuv420p_planes"
echo "noise_filter=${NOISE_FILTER}"
echo "expected_y_sha256=${EXPECTED_Y_SHA}"
echo "yuv_frame_bytes=${YUV_FRAME_BYTES}"

echo
echo "=== Compile chromanr plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_chromanr.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_chromanr.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ChromanrPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, ChromanrRequest>{
    'chromanr_mild': ChromanrRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'chromanr_mild',
    ),
    'chromanr_medium': ChromanrRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'chromanr_medium',
    ),
    'chromanr_strong': ChromanrRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'chromanr_strong',
    ),
    'report_only': ChromanrRequest(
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
    stdout.writeln('thres=${plan.thres}');
    stdout.writeln('sizew=${plan.sizew}');
    stdout.writeln('sizeh=${plan.sizeh}');
    stdout.writeln('distance=${plan.distance}');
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
  "${WORKDIR}/compile_chromanr.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in chromanr_mild chromanr_medium chromanr_strong report_only; do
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
  if echo "${got}" | grep -Eq 'hqdn3d|nlmeans|atadenoise|fftdnoiz|dctdnoiz|vaguedenoiser|removegrain|median|cas|fspp|gradfun|deband|deblock|unsharp|eq=|enable='; then
    echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${got}" >&2
    exit 1
  fi
  echo "${name}_filter_ok=1"
}

expect_graph chromanr_mild \
  'chromanr=thres=20:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan'
expect_graph chromanr_medium \
  'chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan'
expect_graph chromanr_strong \
  'chromanr=thres=50:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan'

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
  "${WORKDIR}/clean.yuv"

if [[ ! -s "${WORKDIR}/clean.yuv" ]]; then
  echo "E2E FAIL: clean.yuv is missing or empty" >&2
  exit 1
fi

echo
echo "=== Add UV-only noise (${NOISE_FILTER}) ==="
apply_vf "${WORKDIR}/clean.yuv" "${NOISE_FILTER}" "${WORKDIR}/noisy.yuv"

echo
echo "=== Plane metrics (raw YUV, no decoder range expand) ==="
python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${EXPECTED_Y_SHA}" << 'MPY'
from pathlib import Path
import hashlib
import math
import sys

work = Path(sys.argv[1])
width, height, frames = map(int, sys.argv[2:5])
expected_y_sha = sys.argv[5]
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


def stdev(buf):
    n = len(buf)
    mean = sum(buf) / n
    acc = 0.0
    for x in buf:
        d = x - mean
        acc += d * d
    return math.sqrt(acc / n)


def max_abs(a, b):
    return max(abs(x - y) for x, y in zip(a, b))


clean = load("clean")
noisy = load("noisy")
Cy, Cu, Cv = planes(clean)
Ny, Nu, Nv = planes(noisy)

clean_y_sha = sha(Cy)
noisy_y_sha = sha(Ny)
clean_full = sha(clean)
noisy_full = sha(noisy)

print(f"clean_full_sha256={clean_full}")
print(f"noisy_full_sha256={noisy_full}")
print(f"clean_y_sha256={clean_y_sha}")
print(f"noisy_y_sha256={noisy_y_sha}")
print(f"clean_width={width}")
print(f"clean_height={height}")
print(f"clean_frames={frames}")
print(f"clean_duration_s={frames / 24.0:.3f}")
print(f"noisy_u_stddev={stdev(Nu):.4f}")
print(f"noisy_v_stddev={stdev(Nv):.4f}")

failed = False


def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True


expect(clean_y_sha == expected_y_sha, f"clean Y SHA {clean_y_sha} != {expected_y_sha}")
expect(noisy_y_sha == expected_y_sha, f"noisy Y SHA {noisy_y_sha} != {expected_y_sha}")
expect(Ny == Cy, "noise unexpectedly changed luma")
expect(mad(Cy, Ny) == 0.0, f"noisy Y MAD was {mad(Cy, Ny)}, expected 0")
expect(noisy_full != clean_full, "UV noise left the plate bit-identical to the clean source")
expect((Nu + Nv) != (Cu + Cv), "UV planes were unchanged by the noise recipe")

# Apply catalog graphs (empty report_only copies the noised source).
results = {}
for name, vf_file in (
    ("chromanr_mild", "chromanr_mild.filter"),
    ("chromanr_medium", "chromanr_medium.filter"),
    ("chromanr_strong", "chromanr_strong.filter"),
    ("report_only", "report_only.filter"),
):
    vf = (work / vf_file).read_text().strip()
    dest = work / f"{name}.yuv"
    if not vf:
        dest.write_bytes(noisy)
    else:
        # Applied by the shell helper; we only measure here if already present.
        if not dest.exists():
            results[name] = ("pending", vf)
            continue
    results[name] = ("ready", vf)

if failed:
    sys.exit(1)

# Persist measured source facts for the shell apply step.
(work / "source_metrics.txt").write_text(
    f"{clean_y_sha} {noisy_y_sha} {clean_full} {noisy_full} "
    f"{stdev(Nu):.10f} {stdev(Nv):.10f}\n"
)
print("source_metrics_ok=1")
MPY

# Apply filters from the shell so ffmpeg invocations stay identical
# to the sibling E2E style.
apply_named() {
  local name="$1"
  local src="$2"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  if [[ -z "${vf}" ]]; then
    cp "${src}" "${WORKDIR}/${name}.yuv"
  else
    if echo "${vf}" | grep -Eq 'hqdn3d|nlmeans|atadenoise|fftdnoiz|dctdnoiz|vaguedenoiser|removegrain|median|cas|fspp|gradfun|deband|deblock|unsharp|eq=|enable='; then
      echo "E2E FAIL: ${name} graph impersonates a forbidden filter: ${vf}" >&2
      exit 1
    fi
    apply_vf "${src}" "${vf}" "${WORKDIR}/${name}.yuv"
  fi
}

# Contrast path only — never used as the implementation under test.
echo
echo "=== Contrast hqdn3d=4:3:6:4.5 on the same noised plate (not the implementation) ==="
apply_vf "${WORKDIR}/noisy.yuv" "hqdn3d=4:3:6:4.5" "${WORKDIR}/hqdn3d.yuv"

# Clean-plate identity check (informational + asserted).
echo
echo "=== Apply chromanr_medium to the clean plate (may be identity) ==="
CLEAN_VF="$(tr -d '\n' < "${WORKDIR}/chromanr_medium.filter")"
apply_vf "${WORKDIR}/clean.yuv" "${CLEAN_VF}" "${WORKDIR}/clean_applied.yuv"

apply_named chromanr_mild "${WORKDIR}/noisy.yuv"
apply_named chromanr_medium "${WORKDIR}/noisy.yuv"
apply_named chromanr_strong "${WORKDIR}/noisy.yuv"
apply_named report_only "${WORKDIR}/noisy.yuv"

echo
echo "=== Accept luma / chroma metrics ==="
python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${EXPECTED_Y_SHA}" << 'APY'
from pathlib import Path
import hashlib
import math
import sys

work = Path(sys.argv[1])
width, height, frames = map(int, sys.argv[2:5])
expected_y_sha = sys.argv[5]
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


def stdev(buf):
    n = len(buf)
    mean = sum(buf) / n
    acc = 0.0
    for x in buf:
        d = x - mean
        acc += d * d
    return math.sqrt(acc / n)


def max_abs(a, b):
    return max(abs(x - y) for x, y in zip(a, b))


clean, noisy = load("clean"), load("noisy")
Cy, Cu, Cv = planes(clean)
Ny, Nu, Nv = planes(noisy)
Nuv = Nu + Nv

failed = False


def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True


# Clean-plate identity (documented: chromanr may be a no-op here).
clean_applied = load("clean_applied")
print(f"clean_applied_full_sha256={sha(clean_applied)}")
print(f"clean_applied_identity={int(clean_applied == clean)}")
expect(clean_applied == clean, "chromanr_medium on the clean plate was not bit-identical")

# report_only must match the *noised* source, not the clean plate.
report = load("report_only")
print(f"report_only_full_sha256={sha(report)}")
print(f"noisy_full_sha256={sha(noisy)}")
expect(report == noisy, "report_only pixels differ from the noised source")
expect(report != clean, "report_only unexpectedly matched the clean plate instead of the noised source")
print("report_only_sha_matches_noisy=1")

# Strength order on the noised plate.
prev_drop = -1.0
prev_mad = -1.0
stats = {}
for name in ("chromanr_mild", "chromanr_medium", "chromanr_strong"):
    data = load(name)
    Y, U, V = planes(data)
    y_mad = mad(Ny, Y)
    uv_mad = mad(Nuv, U + V)
    u_in, u_out = stdev(Nu), stdev(U)
    v_in, v_out = stdev(Nv), stdev(V)
    u_drop = u_in - u_out
    stats[name] = (y_mad, uv_mad, u_in, u_out, u_drop, v_in, v_out, sha(Y), sha(data))
    print(f"{name}_width={width}")
    print(f"{name}_height={height}")
    print(f"{name}_frames={frames}")
    print(f"{name}_duration_s={frames / 24.0:.3f}")
    print(f"{name}_y_sha256={sha(Y)}")
    print(f"{name}_y_mad={y_mad:.6f}")
    print(f"{name}_uv_mad={uv_mad:.4f}")
    print(f"{name}_uv_max={max_abs(Nuv, U + V)}")
    print(f"{name}_u_stddev_in={u_in:.4f}")
    print(f"{name}_u_stddev_out={u_out:.4f}")
    print(f"{name}_u_stddev_drop={u_drop:.4f}")
    print(f"{name}_v_stddev_in={v_in:.4f}")
    print(f"{name}_v_stddev_out={v_out:.4f}")
    print(f"{name}_full_sha256={sha(data)}")
    expect(Y == Ny == Cy, f"{name} changed luma")
    expect(sha(Y) == expected_y_sha, f"{name} luma SHA {sha(Y)} != {expected_y_sha}")
    expect(y_mad == 0.0, f"{name} Y MAD was {y_mad}, expected 0")
    expect(uv_mad > 0.5, f"{name} UV MAD {uv_mad} is not a measurable drop")
    expect(u_drop > 0.2, f"{name} U stddev did not drop ({u_in} -> {u_out})")
    expect(uv_mad > prev_mad, f"{name} UV MAD {uv_mad} is not stronger than previous {prev_mad}")
    expect(u_drop > prev_drop, f"{name} U drop {u_drop} is not stronger than previous {prev_drop}")
    prev_mad = uv_mad
    prev_drop = u_drop

# Medium local anchors from Phase 32 §2 / §32.03.
y_mad, uv_mad, u_in, u_out, u_drop, v_in, v_out, y_sha, full_sha = stats["chromanr_medium"]
print(f"medium_uv_mad_vs_plan={uv_mad:.2f}_vs_4.49")
print(f"medium_u_stddev_vs_plan={u_in:.2f}->{u_out:.2f}_vs_50.72->49.33")
expect(abs(uv_mad - 4.49) < 0.05, f"medium UV MAD {uv_mad} is far from local 4.49")
expect(abs(u_in - 50.72) < 0.02, f"medium U stddev in {u_in} is far from local 50.72")
expect(abs(u_out - 49.33) < 0.02, f"medium U stddev out {u_out} is far from local 49.33")
print("chromanr_medium_luma_kept=1")
print("chromanr_medium_uv_reduced=1")
print("strength_order_mild_lt_medium_lt_strong=1")

# hqdn3d contrast: must move luma and barely move UV — proving the
# path cannot be faked with hqdn3d. This is not the implementation.
hq = load("hqdn3d")
Hy, Hu, Hv = planes(hq)
hq_y_sha = sha(Hy)
hq_uv_mad = mad(Nuv, Hu + Hv)
hq_y_mad = mad(Ny, Hy)
print(f"hqdn3d_y_sha256={hq_y_sha}")
print(f"hqdn3d_y_changed={int(Hy != Ny)}")
print(f"hqdn3d_y_mad={hq_y_mad:.6f}")
print(f"hqdn3d_uv_mad={hq_uv_mad:.4f}")
print(f"hqdn3d_u_stddev_in={stdev(Nu):.4f}")
print(f"hqdn3d_u_stddev_out={stdev(Hu):.4f}")
expect(Hy != Ny, "hqdn3d contrast unexpectedly left luma unchanged")
expect(hq_y_sha != expected_y_sha, "hqdn3d contrast unexpectedly kept the luma SHA")
expect(hq_uv_mad < 0.2, f"hqdn3d contrast UV MAD {hq_uv_mad} is not the documented near-no-op (~0.08)")
print("hqdn3d_contrast_moves_luma_not_uv=1")
print("implementation_is_chromanr_not_hqdn3d=1")

# Geometry.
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
echo "report_only_sha_matches_noisy_source=1"
echo "luma_sha_matches_clean_and_noisy=1"

echo
echo "E2E OK"
