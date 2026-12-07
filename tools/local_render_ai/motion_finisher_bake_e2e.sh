#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 testsrc2 plate (48 frames,
# raw yuv420p), run the Phase 36.01 MotionFinisherBakePlanner, apply the
# planned FFmpeg bake graphs with real FFmpeg 7.1.5, then verify:
#   - motion_bake_smartblur_mild keeps 320x180 / 24 fps / 48 frames / 2.000 s
#     and matches Phase 35.01 mild raw SHA
#     a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42
#   - motion_bake_smartblur_strong matches Phase 35.01 strong SHA
#     b23613ecfcc4c46532cb8519d95b68163351597555e7558cf9056fe2764a3395
#   - motion_bake_dblur_horizontal matches Phase 34.01 horizontal SHA
#     ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987
#   - motion_bake_dblur_vertical matches Phase 34.01 vertical SHA
#     6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30
#   - multi-segment mild_then_horizontal keeps 48 frames / 320x180 and
#     differs from source and from either single segment
#   - report_only / all_skipped are copy_source (source SHA)
#   - gblur / avgblur / boxblur controls must not be treated as a pass
# Temporary files are cleaned up on exit. The work directory may be
# placed under STUDIO_P36_MOTION_BAKE_E2E_DIR when that variable is set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P36_MOTION_BAKE_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P36_MOTION_BAKE_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P36_MOTION_BAKE_E2E_DIR%/}/studio_p36_motion_bake_e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p36_motion_bake_e2e.XXXXXX)"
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
EXPECTED_HORIZONTAL_SHA="ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987"
EXPECTED_VERTICAL_SHA="6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30"
FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))
EXPECTED_BYTES=$((FRAME_BYTES * FRAMES))

echo
echo "=== Compile motion finisher bake plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_motion_bake.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_motion_bake.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = MotionFinisherBakePlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, MotionFinisherBakeRequest>{
    'motion_bake_smartblur_mild': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.smartblurMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'motion_bake_smartblur_strong': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.smartblurStrong,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'motion_bake_dblur_horizontal': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.dblurHorizontal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'motion_bake_dblur_vertical': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.dblurVertical,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'motion_bake_mild_then_horizontal': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.mildThenHorizontal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'all_skipped': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.smartblurMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['report_only', 'report_only'],
    ),
    'invalid_social_fit': MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.smartblurMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      segmentPresetIds: const ['social_fit'],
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
    stdout.writeln('outputFrameRate=${plan.outputFrameRate}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('size=${plan.width}x${plan.height}');
    stdout.writeln(
      'appliedSegments=${plan.appliedSegments.map((s) => s.segmentPresetId).join(",")}',
    );
    stdout.writeln('skipped=${plan.skippedSegmentIds.join(",")}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_motion_bake.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in \
  motion_bake_smartblur_mild \
  motion_bake_smartblur_strong \
  motion_bake_dblur_horizontal \
  motion_bake_dblur_vertical \
  motion_bake_mild_then_horizontal \
  report_only \
  all_skipped \
  invalid_social_fit
do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expect_graph() {
  case "$1" in
    motion_bake_smartblur_mild)
      echo '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]'
      ;;
    motion_bake_smartblur_strong)
      echo '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]'
      ;;
    motion_bake_dblur_horizontal)
      echo '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]'
      ;;
    motion_bake_dblur_vertical)
      echo '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]'
      ;;
    motion_bake_mild_then_horizontal)
      echo '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[mf0];[mf0]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]'
      ;;
    report_only|all_skipped|invalid_social_fit) echo '' ;;
  esac
}

for name in \
  motion_bake_smartblur_mild \
  motion_bake_smartblur_strong \
  motion_bake_dblur_horizontal \
  motion_bake_dblur_vertical \
  motion_bake_mild_then_horizontal \
  report_only \
  all_skipped \
  invalid_social_fit
do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  want="$(expect_graph "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} filter graph mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'enable=|gblur=|avgblur=|boxblur=|hqdn3d='; then
    echo "E2E FAIL: ${name} graph contains a forbidden token: ${got}" >&2
    exit 1
  fi
done

python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
mild = json.loads((workdir / "motion_bake_smartblur_mild.json").read_text())
strong = json.loads((workdir / "motion_bake_smartblur_strong.json").read_text())
horizontal = json.loads((workdir / "motion_bake_dblur_horizontal.json").read_text())
vertical = json.loads((workdir / "motion_bake_dblur_vertical.json").read_text())
multi = json.loads((workdir / "motion_bake_mild_then_horizontal.json").read_text())
report = json.loads((workdir / "report_only.json").read_text())
skipped = json.loads((workdir / "all_skipped.json").read_text())
invalid = json.loads((workdir / "invalid_social_fit.json").read_text())

if mild.get("ok") is not True or mild.get("filterGraph") != \
    "[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]":
    raise SystemExit("E2E FAIL: mild bake graph/ok mismatch")
if strong.get("ok") is not True:
    raise SystemExit("E2E FAIL: strong bake must be ok")
if horizontal.get("ok") is not True or vertical.get("ok") is not True:
    raise SystemExit("E2E FAIL: dblur bake cases must be ok")
if multi.get("ok") is not True or "[mf0]" not in multi.get("filterGraph", ""):
    raise SystemExit("E2E FAIL: multi bake must rewrite mf0")
if report.get("ok") is not True or report.get("filterGraph"):
    raise SystemExit("E2E FAIL: report_only must be ok with empty graph")
if skipped.get("ok") is not False or skipped.get("errorCode") != "insufficientBakeSpec":
    raise SystemExit("E2E FAIL: all_skipped must be insufficientBakeSpec")
if invalid.get("ok") is not False or invalid.get("errorCode") != "invalidBakeSpec":
    raise SystemExit("E2E FAIL: social_fit must be invalidBakeSpec")
if mild.get("outputWidth") != 320 or mild.get("outputHeight") != 180:
    raise SystemExit("E2E FAIL: mild must keep 320x180")
if mild.get("outputFrameRate") != 24.0 or mild.get("outputDurationSeconds") != 2.0:
    raise SystemExit("E2E FAIL: mild must keep 24 fps / 2.0 s")
print("json_ok=1")
PY

echo
echo "=== Synthesize source plate ==="
SOURCE_YUV="${WORKDIR}/source.yuv"
"${FFMPEG_BIN}" -hide_banner -loglevel error -y \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}" \
  -frames:v "${FRAMES}" -pix_fmt yuv420p -f rawvideo "${SOURCE_YUV}"

SOURCE_SHA="$(sha256sum "${SOURCE_YUV}" | awk '{print $1}')"
echo "source_sha256=${SOURCE_SHA}"
if [[ "${SOURCE_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: source SHA ${SOURCE_SHA} != ${EXPECTED_SOURCE_SHA}" >&2
  exit 1
fi
SOURCE_BYTES="$(wc -c < "${SOURCE_YUV}" | tr -d ' ')"
if [[ "${SOURCE_BYTES}" != "${EXPECTED_BYTES}" ]]; then
  echo "E2E FAIL: source bytes ${SOURCE_BYTES} != ${EXPECTED_BYTES}" >&2
  exit 1
fi

render_case() {
  local name="$1"
  local mode="$2"
  local graph
  graph="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  local out="${WORKDIR}/${name}.yuv"
  if [[ "${mode}" == "copy_source" ]]; then
    cp "${SOURCE_YUV}" "${out}"
    return
  fi
  if [[ -z "${graph}" ]]; then
    echo "E2E FAIL: ${name} expected a non-empty graph for render" >&2
    exit 1
  fi
  "${FFMPEG_BIN}" -hide_banner -loglevel error -y \
    -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
    -i "${SOURCE_YUV}" \
    -filter_complex "${graph}" \
    -map '[vout]' -frames:v "${FRAMES}" -pix_fmt yuv420p -f rawvideo "${out}"
}

echo
echo "=== Render bake cases ==="
render_case "motion_bake_smartblur_mild" "filter"
render_case "motion_bake_smartblur_strong" "filter"
render_case "motion_bake_dblur_horizontal" "filter"
render_case "motion_bake_dblur_vertical" "filter"
render_case "motion_bake_mild_then_horizontal" "filter"
render_case "report_only" "copy_source"
render_case "all_skipped" "copy_source"
render_case "invalid_social_fit" "copy_source"

# Controls that must not be treated as a pass for motion bake.
"${FFMPEG_BIN}" -hide_banner -loglevel error -y \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${SOURCE_YUV}" \
  -vf "gblur=sigma=1.5" -frames:v "${FRAMES}" -pix_fmt yuv420p -f rawvideo \
  "${WORKDIR}/gblur_control.yuv"
"${FFMPEG_BIN}" -hide_banner -loglevel error -y \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${SOURCE_YUV}" \
  -vf "avgblur=sizeX=3" -frames:v "${FRAMES}" -pix_fmt yuv420p -f rawvideo \
  "${WORKDIR}/avgblur_control.yuv"
"${FFMPEG_BIN}" -hide_banner -loglevel error -y \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${SOURCE_YUV}" \
  -vf "boxblur=2:1" -frames:v "${FRAMES}" -pix_fmt yuv420p -f rawvideo \
  "${WORKDIR}/boxblur_control.yuv"

python3 - "${WORKDIR}" \
  "${EXPECTED_SOURCE_SHA}" \
  "${EXPECTED_MILD_SHA}" \
  "${EXPECTED_STRONG_SHA}" \
  "${EXPECTED_HORIZONTAL_SHA}" \
  "${EXPECTED_VERTICAL_SHA}" \
  "${FRAMES}" \
  "${EXPECTED_BYTES}" << 'PY'
import hashlib
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
expected_source = sys.argv[2]
expected_mild = sys.argv[3]
expected_strong = sys.argv[4]
expected_horizontal = sys.argv[5]
expected_vertical = sys.argv[6]
frames = int(sys.argv[7])
expected_bytes = int(sys.argv[8])
failed = False

def check(cond, msg):
    global failed
    if not cond:
        print("E2E FAIL:", msg)
        failed = True

def sha_of(name):
    data = (workdir / f"{name}.yuv").read_bytes()
    return hashlib.sha256(data).hexdigest(), len(data)

def frames_of(name):
    size = (workdir / f"{name}.yuv").stat().st_size
    return size // (320 * 180 * 3 // 2)

applied = {
    "motion_bake_smartblur_mild": expected_mild,
    "motion_bake_smartblur_strong": expected_strong,
    "motion_bake_dblur_horizontal": expected_horizontal,
    "motion_bake_dblur_vertical": expected_vertical,
}
applied_hashes = {}
for name, expected in applied.items():
    digest, size = sha_of(name)
    applied_hashes[name] = digest
    print("%s_sha256=%s" % (name, digest))
    print("%s_frames=%s" % (name, frames_of(name)))
    check(digest == expected, "%s SHA %s != %s" % (name, digest, expected))
    check(size == expected_bytes, "%s bytes %s != %s" % (name, size, expected_bytes))
    check(frames_of(name) == frames, "%s must keep %s frames" % (name, frames))
    check(digest != expected_source, "%s must change pixels vs source" % name)

multi_hash, multi_size = sha_of("motion_bake_mild_then_horizontal")
print("motion_bake_mild_then_horizontal_sha256=%s" % multi_hash)
print("motion_bake_mild_then_horizontal_frames=%s" % frames_of("motion_bake_mild_then_horizontal"))
check(multi_size == expected_bytes, "multi bytes mismatch")
check(frames_of("motion_bake_mild_then_horizontal") == frames, "multi must keep frames")
check(multi_hash != expected_source, "multi must change pixels")
check(multi_hash != expected_mild, "multi must differ from mild-only")
check(multi_hash != expected_horizontal, "multi must differ from horizontal-only")
check(multi_hash != expected_strong, "multi must differ from strong-only")
check(multi_hash != expected_vertical, "multi must differ from vertical-only")

for name in ("report_only", "all_skipped", "invalid_social_fit"):
    digest, size = sha_of(name)
    print("%s_sha256=%s" % (name, digest))
    print("%s_frames=%s" % (name, frames_of(name)))
    print("%s_render_mode=copy_source" % name)
    check(digest == expected_source, "%s SHA must equal source, got %s" % (name, digest))
    check(frames_of(name) == frames, "%s must keep %s frames" % (name, frames))
    for applied_name, applied_digest in applied_hashes.items():
        check(digest != applied_digest, "%s must not equal applied %s" % (name, applied_name))

g_hash, _ = sha_of("gblur_control")
a_hash, _ = sha_of("avgblur_control")
b_hash, _ = sha_of("boxblur_control")
print("gblur_control_sha256=%s" % g_hash)
print("avgblur_control_sha256=%s" % a_hash)
print("boxblur_control_sha256=%s" % b_hash)
for name, digest in list(applied_hashes.items()) + [("motion_bake_mild_then_horizontal", multi_hash)]:
    check(g_hash != digest, "gblur must not be treated as a %s pass" % name)
    check(a_hash != digest, "avgblur must not be treated as a %s pass" % name)
    check(b_hash != digest, "boxblur must not be treated as a %s pass" % name)

if failed:
    raise SystemExit(1)
print("metrics_ok=1")
PY

echo
echo "E2E OK"
