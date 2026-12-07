#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 testsrc2 plate (48 frames,
# raw yuv420p), run the Phase 35.01 SmartblurPlanner, apply the planned
# FFmpeg keep-edge soft blur graphs with real FFmpeg 7.1.5,
# then verify:
#   - smartblur_mild / smartblur_strong keep 320x180 / 24 fps / 48 frames / 2.000 s
#   - smartblur_mild raw SHA
#     a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42
#   - smartblur_strong raw SHA
#     b23613ecfcc4c46532cb8519d95b68163351597555e7558cf9056fe2764a3395
#   - report_only / empty_spec / ls_zero are copy_source: SHA
#     equals the source, empty graph, never rendered as an
#     "already softened" film
#   - a bare smartblur (not emitted by the planner) is bit-identical to
#     writing all default keys lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31 and
#     is not identity; if a copy_source case accidentally emitted a
#     bare smartblur, the SHA would not match the source
#   - gblur / dblur / avgblur controls must not be treated as a pass
# Temporary files are cleaned up on exit. The work directory may be
# placed under STUDIO_P35_SMARTBLUR_E2E_DIR when that variable is set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P35_SMARTBLUR_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P35_SMARTBLUR_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P35_SMARTBLUR_E2E_DIR%/}/studio_p35_smartblur_e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p35_smartblur_e2e.XXXXXX)"
fi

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
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
EXPECTED_MILD_SHA="a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42"
EXPECTED_STRONG_SHA="b23613ecfcc4c46532cb8519d95b68163351597555e7558cf9056fe2764a3395"
EXPECTED_BARE_SHA="14604adc360d21fd3b54945fab175f9db8afbcdcaaefcd85e7fcfcb378daf64a"
EXPECTED_GBLUR_SHA="ebd4d9c4d7d07a3e0bf38cfb5b6c5db8c85d3f42227eff99c71f4eb75d87d7ca"
EXPECTED_DBLUR_SHA="ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987"
EXPECTED_AVGBLUR_SHA="9b0d3fe59d8cc11eb828e8af53514c43d6d99e7e2a2fcd93739e17f9f57657c3"
FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))
EXPECTED_BYTES=$((FRAME_BYTES * FRAMES))

echo
echo "=== Compile keep-edge smartblur plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_smartblur.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_smartblur.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = SmartblurPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;
  final zeroPreset = SmartblurPreset(
    id: 'custom_zero',
    nameEn: 'Custom Zero',
    nameZh: '零强度',
    lumaRadius: 1.5,
    lumaStrength: 0.0,
  );
  final outOfRange = SmartblurPreset(
    id: 'custom_oor',
    nameEn: 'Custom Out Of Range',
    nameZh: '越界半径',
    lumaRadius: 5.1,
    lumaStrength: 0.75,
  );

  final cases = <String, SmartblurRequest>{
    'smartblur_mild': SmartblurRequest(
      preset: SmartblurPreset.smartblurMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'smartblur_strong': SmartblurRequest(
      preset: SmartblurPreset.smartblurStrong,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': SmartblurRequest(
      preset: SmartblurPreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      lumaRadius: 1.5,
      lumaStrength: 0.75,
      lumaThreshold: 0,
      chromaRadius: 0.5,
      chromaStrength: 0.5,
      chromaThreshold: 0,
    ),
    'empty_spec': SmartblurRequest(
      preset: zeroPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'ls_zero': SmartblurRequest(
      preset: SmartblurPreset.smartblurMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      lumaStrength: 0.0,
    ),
    'out_of_range': SmartblurRequest(
      preset: outOfRange,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.core')
        .writeAsStringSync('${plan.coreFilter}\n');
    File('$outDir/${entry.key}.filter')
        .writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json')
        .writeAsStringSync('${plan.toCanonicalJson()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode?.name ?? ""}');
    stdout.writeln('coreFilter=${plan.coreFilter}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('lumaRadius=${plan.lumaRadius}');
    stdout.writeln('lumaStrength=${plan.lumaStrength}');
    stdout.writeln('lumaThreshold=${plan.lumaThreshold}');
    stdout.writeln('chromaRadius=${plan.chromaRadius}');
    stdout.writeln('chromaStrength=${plan.chromaStrength}');
    stdout.writeln('chromaThreshold=${plan.chromaThreshold}');
    stdout.writeln('outputFrameRate=${plan.outputFrameRate}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('size=${plan.width}x${plan.height}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_smartblur.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in smartblur_mild smartblur_strong report_only empty_spec ls_zero out_of_range; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expect_graph() {
  case "$1" in
    smartblur_mild)
      echo '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]'
      ;;
    smartblur_strong)
      echo '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]'
      ;;
    report_only|empty_spec|ls_zero|out_of_range) echo '' ;;
  esac
}

for name in smartblur_mild smartblur_strong report_only empty_spec ls_zero out_of_range; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  want="$(expect_graph "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} filter graph mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'enable=|gblur=|dblur=|boxblur=|hqdn3d=|avgblur=|(^|[,;])smartblur(,|$)'; then
    echo "E2E FAIL: ${name} graph contains a forbidden token: ${got}" >&2
    exit 1
  fi
done

python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
report = json.loads((workdir / "report_only.json").read_text())
empty = json.loads((workdir / "empty_spec.json").read_text())
zero = json.loads((workdir / "ls_zero.json").read_text())
oor = json.loads((workdir / "out_of_range.json").read_text())
mild = json.loads((workdir / "smartblur_mild.json").read_text())
strong = json.loads((workdir / "smartblur_strong.json").read_text())
if report.get("ok") is not True or report.get("filterGraph"):
    raise SystemExit("E2E FAIL: report_only must be ok with an empty graph")
if report.get("lumaRadius") != 1.5 or report.get("lumaStrength") != 0.75:
    raise SystemExit("E2E FAIL: report_only must echo declared lr/ls")
if report.get("chromaRadius") != 0.5 or report.get("chromaStrength") != 0.5:
    raise SystemExit("E2E FAIL: report_only must echo declared cr/cs")
if empty.get("ok") is not False or empty.get("filterGraph"):
    raise SystemExit("E2E FAIL: empty_spec must fail with an empty graph")
if empty.get("errorCode") != "insufficientSmartblurSpec":
    raise SystemExit("E2E FAIL: empty_spec errorCode=%s" % empty.get("errorCode"))
if zero.get("ok") is not False or zero.get("filterGraph"):
    raise SystemExit("E2E FAIL: ls_zero must fail with an empty graph")
if zero.get("errorCode") != "insufficientSmartblurSpec":
    raise SystemExit("E2E FAIL: ls_zero errorCode=%s" % zero.get("errorCode"))
if oor.get("ok") is not False or oor.get("filterGraph"):
    raise SystemExit("E2E FAIL: out_of_range must fail with an empty graph")
if oor.get("errorCode") != "invalidSmartblurSpec":
    raise SystemExit("E2E FAIL: out_of_range errorCode=%s" % oor.get("errorCode"))
if oor.get("lumaRadius") != 5.1:
    raise SystemExit("E2E FAIL: out_of_range must echo unclamped lr=5.1")
if mild.get("outputFrameRate") != 24.0 or mild.get("outputWidth") != 320:
    raise SystemExit("E2E FAIL: smartblur_mild must keep 320x180 @ 24 fps")
if mild.get("filterGraph") != (
    "[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]"
):
    raise SystemExit("E2E FAIL: smartblur_mild graph mismatch")
if strong.get("filterGraph") != (
    "[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]"
):
    raise SystemExit("E2E FAIL: smartblur_strong graph mismatch")
print("compile_json_ok=1")
PY

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} 24 fps ${FRAMES}-frame testsrc2 source ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION},format=yuv420p" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/source.yuv"
SOURCE_HASH="$(sha256sum "${WORKDIR}/source.yuv" | awk '{print $1}')"
SOURCE_BYTES="$(wc -c < "${WORKDIR}/source.yuv" | tr -d ' ')"
echo "source_yuv_sha256=${SOURCE_HASH}"
echo "source_frames=${FRAMES}"
echo "source_bytes=${SOURCE_BYTES}"
if [[ "${SOURCE_HASH}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: unexpected source SHA: ${SOURCE_HASH}" >&2
  exit 1
fi
if [[ "${SOURCE_BYTES}" != "${EXPECTED_BYTES}" ]]; then
  echo "E2E FAIL: unexpected source byte count: ${SOURCE_BYTES}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/source.yuv" -an -c:v ffv1 "${WORKDIR}/source.mkv"

extract_raw() {
  local input="$1"
  local output="$2"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${input}" \
    -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p "${output}"
}

apply_graph() {
  local input="$1"
  local graph="$2"
  local stem="$3"
  local mode="$4"
  if [[ -z "${graph}" ]]; then
    echo "${stem}_render_mode=copy_source"
    cp "${WORKDIR}/source.yuv" "${WORKDIR}/${stem}.yuv"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/source.yuv" -an -c:v ffv1 "${WORKDIR}/${stem}.mkv"
  else
    echo "${stem}_render_mode=${mode}"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${input}" \
      -filter_complex "${graph}" -map "[vout]" -an -c:v ffv1 \
      "${WORKDIR}/${stem}.mkv"
    extract_raw "${WORKDIR}/${stem}.mkv" "${WORKDIR}/${stem}.yuv"
  fi
  "${FFPROBE_BIN}" -v error -select_streams v:0 \
    -count_frames \
    -show_entries stream=width,height,r_frame_rate,avg_frame_rate,pix_fmt,nb_read_frames \
    -show_entries format=duration \
    -of default=nw=1 "${WORKDIR}/${stem}.mkv" | tee "${WORKDIR}/${stem}_probe.txt"
}

echo
echo "=== Apply planned smartblur graphs ==="
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/smartblur_mild.filter")" "smartblur_mild" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/smartblur_strong.filter")" "smartblur_strong" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/report_only.filter")" "report_only" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/empty_spec.filter")" "empty_spec" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/ls_zero.filter")" "ls_zero" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/out_of_range.filter")" "out_of_range" "copy_source"

echo
echo "=== Bare smartblur / explicit-default / ls=0 controls ==="
BARE_SMARTBLUR_GRAPH='[0:v]smartblur,format=yuv420p[vout]'
EXPLICIT_DEFAULT_GRAPH='[0:v]smartblur=lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31,format=yuv420p[vout]'
LS_ZERO_GRAPH='[0:v]smartblur=lr=0.1:ls=0,format=yuv420p[vout]'
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${BARE_SMARTBLUR_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/bare_smartblur_control.mkv"
extract_raw "${WORKDIR}/bare_smartblur_control.mkv" "${WORKDIR}/bare_smartblur_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${EXPLICIT_DEFAULT_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/explicit_default_control.mkv"
extract_raw "${WORKDIR}/explicit_default_control.mkv" "${WORKDIR}/explicit_default_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${LS_ZERO_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/ls_zero_control.mkv"
extract_raw "${WORKDIR}/ls_zero_control.mkv" "${WORKDIR}/ls_zero_control.yuv"

echo
echo "=== gblur / dblur / avgblur controls must not be treated as a pass ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "gblur=sigma=5,format=yuv420p" -an -c:v ffv1 \
  "${WORKDIR}/gblur_control.mkv"
extract_raw "${WORKDIR}/gblur_control.mkv" "${WORKDIR}/gblur_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "dblur=angle=0:radius=5:planes=15,format=yuv420p" -an -c:v ffv1 \
  "${WORKDIR}/dblur_control.mkv"
extract_raw "${WORKDIR}/dblur_control.mkv" "${WORKDIR}/dblur_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "avgblur=sizeX=3,format=yuv420p" -an -c:v ffv1 \
  "${WORKDIR}/avgblur_control.mkv"
extract_raw "${WORKDIR}/avgblur_control.mkv" "${WORKDIR}/avgblur_control.yuv"

python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${SOURCE_HASH}" "${EXPECTED_SOURCE_SHA}" \
  "${EXPECTED_MILD_SHA}" "${EXPECTED_STRONG_SHA}" \
  "${EXPECTED_BARE_SHA}" "${EXPECTED_GBLUR_SHA}" \
  "${EXPECTED_DBLUR_SHA}" "${EXPECTED_BYTES}" << 'PY'
import hashlib
import pathlib
import sys

workdir = pathlib.Path(sys.argv[1])
width = int(sys.argv[2])
height = int(sys.argv[3])
frames = int(sys.argv[4])
source_hash = sys.argv[5]
expected_source = sys.argv[6]
expected_mild = sys.argv[7]
expected_strong = sys.argv[8]
expected_bare = sys.argv[9]
expected_gblur = sys.argv[10]
expected_dblur = sys.argv[11]
expected_bytes = int(sys.argv[12])
frame_bytes = width * height * 3 // 2
y_size = width * height
failed = False


def check(cond, message):
    global failed
    if not cond:
        print("E2E FAIL: %s" % message, file=sys.stderr)
        failed = True


def sha_of(name):
    data = (workdir / ("%s.yuv" % name)).read_bytes()
    return hashlib.sha256(data).hexdigest(), len(data)


def frames_of(name):
    digest, size = sha_of(name)
    if size % frame_bytes != 0:
        check(False, "%s raw size %s is not a whole number of frames" % (name, size))
        return 0
    return size // frame_bytes


def probe_of(name):
    text = (workdir / ("%s_probe.txt" % name)).read_text()
    values = {}
    for line in text.splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values[key] = value
    return values


def y_mad(a_name, b_name):
    a = (workdir / ("%s.yuv" % a_name)).read_bytes()
    b = (workdir / ("%s.yuv" % b_name)).read_bytes()
    total = 0.0
    count = 0
    for frame in range(frames):
        start = frame * frame_bytes
        ya = a[start : start + y_size]
        yb = b[start : start + y_size]
        for i in range(y_size):
            total += abs(ya[i] - yb[i])
            count += 1
    return total / count if count else 0.0


check(source_hash == expected_source, "source SHA %s != %s" % (source_hash, expected_source))

applied_hashes = {}
for name, expected in (
    ("smartblur_mild", expected_mild),
    ("smartblur_strong", expected_strong),
):
    digest, size = sha_of(name)
    applied_hashes[name] = digest
    print("%s_sha256=%s" % (name, digest))
    print("%s_frames=%s" % (name, frames_of(name)))
    probe = probe_of(name)
    print("%s_width=%s" % (name, probe.get("width")))
    print("%s_height=%s" % (name, probe.get("height")))
    print("%s_duration=%s" % (name, probe.get("duration")))
    check(digest == expected, "%s SHA %s != %s" % (name, digest, expected))
    check(size == expected_bytes, "%s bytes %s != %s" % (name, size, expected_bytes))
    check(frames_of(name) == frames, "%s must keep %s frames" % (name, frames))
    check(probe.get("width") == str(width), "%s width mismatch" % name)
    check(probe.get("height") == str(height), "%s height mismatch" % name)
    check(probe.get("duration", "").startswith("2.0"), "%s duration mismatch: %s" % (name, probe.get("duration")))
    check(digest != expected_source, "%s must change pixels vs source" % name)

bare_hash, _ = sha_of("bare_smartblur_control")
explicit_hash, _ = sha_of("explicit_default_control")
zero_ctrl_hash, _ = sha_of("ls_zero_control")
print("bare_smartblur_control_sha256=%s" % bare_hash)
print("explicit_default_control_sha256=%s" % explicit_hash)
print("ls_zero_control_sha256=%s" % zero_ctrl_hash)
check(bare_hash == expected_bare, "bare smartblur SHA %s != %s" % (bare_hash, expected_bare))
check(explicit_hash == expected_bare, "explicit default SHA %s != bare %s" % (explicit_hash, expected_bare))
check(bare_hash == explicit_hash, "bare smartblur must equal explicit default keys")
check(bare_hash != expected_source, "bare smartblur must change pixels")
b_mad = y_mad("bare_smartblur_control", "source")
print("bare_smartblur_y0_mad=%.6f" % b_mad)
# Documented host fact: Y MAD is approximately 2.07.
check(1.5 <= b_mad <= 2.6, "bare smartblur Y MAD %.6f is not around 2.07" % b_mad)
check(zero_ctrl_hash == expected_source, "ls=0 control SHA %s must equal source (identity)" % zero_ctrl_hash)

for name in ("report_only", "empty_spec", "ls_zero", "out_of_range"):
    digest, size = sha_of(name)
    print("%s_sha256=%s" % (name, digest))
    print("%s_frames=%s" % (name, frames_of(name)))
    print("%s_render_mode=copy_source" % name)
    check(digest == expected_source, "%s SHA must equal source, got %s" % (name, digest))
    check(digest != expected_bare, "%s SHA equals bare smartblur; planner emitted a non-identity no-op" % name)
    check(digest != expected_mild, "%s must not be rendered as already softened (mild)" % name)
    check(digest != expected_strong, "%s must not be rendered as already softened (strong)" % name)
    check(frames_of(name) == frames, "%s must keep %s frames" % (name, frames))

g_hash, _ = sha_of("gblur_control")
d_hash, _ = sha_of("dblur_control")
a_hash, _ = sha_of("avgblur_control")
print("gblur_control_sha256=%s" % g_hash)
print("dblur_control_sha256=%s" % d_hash)
print("avgblur_control_sha256=%s" % a_hash)
check(g_hash == expected_gblur, "gblur control SHA %s != %s" % (g_hash, expected_gblur))
check(d_hash == expected_dblur, "dblur control SHA %s != %s" % (d_hash, expected_dblur))
check(a_hash == "9b0d3fe59d8cc11eb828e8af53514c43d6d99e7e2a2fcd93739e17f9f57657c3", "avgblur control SHA %s mismatch" % a_hash)
for name, digest in applied_hashes.items():
    check(g_hash != digest, "gblur must not be treated as a %s pass" % name)
    check(d_hash != digest, "dblur must not be treated as a %s pass" % name)
    check(a_hash != digest, "avgblur must not be treated as a %s pass" % name)
    check(bare_hash != digest, "bare smartblur must not equal applied %s" % name)

if failed:
    raise SystemExit(1)
print("metrics_ok=1")
PY

echo
echo "E2E OK"
