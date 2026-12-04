#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 640x360 plate with an asymmetric red L-mark,
# a blue upper-left square, a green upper-right square, an orange
# patch at the documented mild bottom-left inset, and a moving top
# tick so the first and last frames differ. Run the Phase 31.01
# KeystonePerspectivePlanner, apply the planned FFmpeg perspective
# graphs with real FFmpeg 7.1.5, then verify:
#   - keystone_mild / keystone_medium / keystone_strong keep 640x360
#   - documented 640x360 corners:
#       mild   (0,0) (640,0) (16,360) (624,360)
#       medium (0,0) (640,0) (40,360) (600,360)
#       strong (16,0) (624,0) (64,360) (576,360)
#   - output duration equals the source duration (error 0)
#   - applied keystone_* graphs change pixels vs the source and use
#     sense=source (an orange inset marker moves toward x=0; a
#     destination pre-warp followed by the planned source graph
#     recovers the original plate, mean interior MAD <= 0.50)
#   - report_only and an empty / missing-corner spec keep a
#     pixel-identical SHA, stay 640x360, and are never rendered as a
#     "corrected" film
#   - an explicit identity quad uses width/height literals (640/360,
#     not 639/359) and stays pixel-identical to the source
#   - a W-1/H-1 identity graph is visibly not identity, so that
#     spelling cannot be mistaken for a pass
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_keystone_perspective_e2e.XXXXXX)"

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

WIDTH=640
HEIGHT=360
FPS=30
DURATION=2
SOURCE_FRAMES=60
# Interior (16 px border) mean per-channel MAD allowed when a
# destination pre-warp is undone by the planned sense=source graph.
RECOVERY_MAD_TOL=0.50

echo
echo "=== Compile keystone-perspective plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_keystone_perspective.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_keystone_perspective.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = KeystonePerspectivePlanner();
  const width = 640;
  const height = 360;
  const frameRate = 30.0;
  const durationSeconds = 2.0;
  final callerCorners = KeystonePerspectivePreset(
    id: 'custom_caller_corners',
    nameEn: 'Custom Caller Corners',
    nameZh: '调用方角点',
    requireCallerCorners: true,
  );

  final cases = <String, KeystonePerspectiveRequest>{
    'keystone_mild': KeystonePerspectiveRequest(
      preset: KeystonePerspectivePreset.keystoneMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'keystone_medium': KeystonePerspectiveRequest(
      preset: KeystonePerspectivePreset.keystoneMedium,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'keystone_strong': KeystonePerspectiveRequest(
      preset: KeystonePerspectivePreset.keystoneStrong,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': KeystonePerspectiveRequest(
      preset: KeystonePerspectivePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'empty_spec': KeystonePerspectiveRequest(
      preset: callerCorners,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'identity_explicit': KeystonePerspectiveRequest(
      preset: KeystonePerspectivePreset.keystoneMild,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      corners: KeystoneQuad.identity(width: width, height: height),
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.core').writeAsStringSync('${plan.coreFilter}\n');
    File('$outDir/${entry.key}.filter').writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json').writeAsStringSync('${plan.toCanonicalJson()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('coreFilter=${plan.coreFilter}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln('cornerSummary=${plan.cornerSummary}');
    stdout.writeln('interpolation=${plan.interpolation.id}');
    stdout.writeln('sense=${plan.sense}');
    stdout.writeln('eval=${plan.eval}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode?.name ?? ""}');
    stdout.writeln('sourceDurationSeconds=${plan.sourceDurationSeconds}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('sourceSize=${plan.sourceWidth}x${plan.sourceHeight}');
    stdout.writeln('outputSize=${plan.outputWidth}x${plan.outputHeight}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_keystone_perspective.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

expected_core() {
  local name="$1"
  case "${name}" in
    keystone_mild)
      echo "perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:interpolation=linear:sense=source:eval=init"
      ;;
    keystone_medium)
      echo "perspective=x0=0:y0=0:x1=640:y1=0:x2=40:y2=360:x3=600:y3=360:interpolation=linear:sense=source:eval=init"
      ;;
    keystone_strong)
      echo "perspective=x0=16:y0=0:x1=624:y1=0:x2=64:y2=360:x3=576:y3=360:interpolation=linear:sense=source:eval=init"
      ;;
    identity_explicit)
      echo "perspective=x0=0:y0=0:x1=640:y1=0:x2=0:y2=360:x3=640:y3=360:interpolation=linear:sense=source:eval=init"
      ;;
    report_only|empty_spec)
      echo ""
      ;;
    *)
      echo "E2E FAIL: unknown expected core for ${name}" >&2
      exit 1
      ;;
  esac
}

for name in keystone_mild keystone_medium keystone_strong report_only empty_spec identity_explicit; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing compiled plan for ${name}" >&2
    exit 1
  fi
  got="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  want="$(expected_core "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} core mismatch" >&2
    echo "  got:  ${got}" >&2
    echo "  want: ${want}" >&2
    exit 1
  fi
  if grep -Eiq 'rotate|transpose|deskew|lenscorrection|perspectiveDepth|(^|[,\[\]])pad=|(^|[,\[\]])crop=|W-1|H-1|(=|:)[WH](:|,|$)' "${WORKDIR}/${name}.core"; then
    echo "E2E FAIL: ${name} core contains a forbidden filter or W/H expression" >&2
    cat "${WORKDIR}/${name}.core" >&2
    exit 1
  fi
  if [[ "${name}" == "identity_explicit" ]]; then
    if grep -Eq '639|359' "${WORKDIR}/${name}.core"; then
      echo "E2E FAIL: identity_explicit used width-1/height-1 literals" >&2
      exit 1
    fi
  fi
  graph="$(tr -d ' \n' < "${WORKDIR}/${name}.filter")"
  if [[ "${name}" == "report_only" || "${name}" == "empty_spec" ]]; then
    if [[ -n "${graph}" ]]; then
      echo "E2E FAIL: ${name} must be an empty graph, got: ${graph}" >&2
      exit 1
    fi
  else
    if [[ "${graph}" != "${want},format=yuv420p" ]]; then
      echo "E2E FAIL: ${name} export graph mismatch: ${graph}" >&2
      exit 1
    fi
  fi
done

python3 - << PY
import json
from pathlib import Path
work = Path("${WORKDIR}")
empty = json.loads((work / "empty_spec.json").read_text())
if empty.get("ok") is not False or empty.get("errorCode") != "insufficientKeystoneSpec":
    raise SystemExit(f"E2E FAIL: empty_spec plan is not insufficientKeystoneSpec: {empty.get('ok')} {empty.get('errorCode')}")
if empty.get("filterGraph"):
    raise SystemExit("E2E FAIL: empty_spec plan has a filter graph")
report = json.loads((work / "report_only.json").read_text())
if report.get("ok") is not True or report.get("filterGraph"):
    raise SystemExit("E2E FAIL: report_only plan must be ok with an empty graph")
print("empty_spec_errorCode=insufficientKeystoneSpec")
print("report_only_empty_graph=1")
PY

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} asymmetric L + markers plate (animated tick) ==="
python3 - "${WORKDIR}/plate.rgb" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" << 'ENDPY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
w, h, frames = map(int, sys.argv[2:5])
# Mid-gray background, red L in the lower-left, blue square upper-left,
# green square upper-right, orange 8x8 patch centered near the documented
# mild bottom-left inset (16, 360) so sense=source can be measured.
# A moving white tick on the top edge makes the first and last frames differ.
base = bytearray(w * h * 3)
for y in range(h):
    row = y * w * 3
    for x in range(w):
        i = row + x * 3
        base[i] = 128
        base[i + 1] = 128
        base[i + 2] = 128

def fill(buf, x0, y0, x1, y1, r, g, b):
    for y in range(y0, y1):
        row = y * w * 3
        for x in range(x0, x1):
            i = row + x * 3
            buf[i] = r
            buf[i + 1] = g
            buf[i + 2] = b

# Vertical arm of the L (left) and horizontal arm (bottom).
fill(base, 80, 40, 120, 320, 220, 32, 32)
fill(base, 80, 280, 280, 320, 220, 32, 32)
# Blue 16x16 upper-left, green 16x16 upper-right (asymmetric).
fill(base, 80, 60, 96, 76, 32, 48, 220)
fill(base, 520, 60, 536, 76, 32, 220, 48)
# Orange 8x8 at (12,348)-(20,356), around the mild bottom-left inset x=16.
fill(base, 12, 348, 20, 356, 255, 160, 0)
# Distinct 4x4 corner marks so the plate is not a solid with identical corners.
fill(base, 0, 0, 4, 4, 0, 255, 255)
fill(base, w - 4, 0, w, 4, 255, 0, 255)
fill(base, 0, h - 4, 4, h, 255, 255, 0)
fill(base, w - 4, h - 4, w, h, 255, 255, 255)

payload = bytearray()
for n in range(frames):
    frame = bytearray(base)
    tick_x = 40 + n
    fill(frame, tick_x, 8, tick_x + 8, 16, 240, 240, 240)
    payload.extend(frame)

path.write_bytes(bytes(payload))
print(f"plate_bytes={path.stat().st_size}")
print("plate_mark=L_red+blue_ul+green_ur+orange_mild_bl+moving_tick")
print("documented_corners_640x360=mild:(0,0)/(640,0)/(16,360)/(624,360);medium:(0,0)/(640,0)/(40,360)/(600,360);strong:(16,0)/(624,0)/(64,360)/(576,360)")
ENDPY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/plate.rgb" \
  -c:v ffv1 -pix_fmt rgb24 -an \
  "${WORKDIR}/plate.mkv"

if [[ ! -s "${WORKDIR}/plate.mkv" ]]; then
  echo "E2E FAIL: plate.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/plate.mkv" | tee "${WORKDIR}/source_probe.txt"

SOURCE_DURATION="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
SOURCE_WIDTH="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
SOURCE_HEIGHT="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
echo "source_duration=${SOURCE_DURATION}"
echo "source_size_probe=${SOURCE_WIDTH}x${SOURCE_HEIGHT}"

if [[ "${SOURCE_WIDTH}" != "${WIDTH}" || "${SOURCE_HEIGHT}" != "${HEIGHT}" ]]; then
  echo "E2E FAIL: unexpected source size ${SOURCE_WIDTH}x${SOURCE_HEIGHT}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mkv" \
  -frames:v "${SOURCE_FRAMES}" -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/source.rgb"

SOURCE_HASH="$(sha256sum "${WORKDIR}/source.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"
echo "source_frames=${SOURCE_FRAMES}"

python3 - "${WORKDIR}/source.rgb" "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" << 'ENDPY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
w, h, frames = map(int, sys.argv[2:5])
data = path.read_bytes()
frame_len = w * h * 3
first = data[0:frame_len]
last = data[(frames - 1) * frame_len:frames * frame_len]
corners = [
    tuple(first[0:3]),
    tuple(first[(w - 1) * 3:(w - 1) * 3 + 3]),
    tuple(first[(h - 1) * w * 3:(h - 1) * w * 3 + 3]),
    tuple(first[((h - 1) * w + (w - 1)) * 3:((h - 1) * w + (w - 1)) * 3 + 3]),
]
print(f"source_first_sha256={hashlib.sha256(first).hexdigest()}")
print(f"source_last_sha256={hashlib.sha256(last).hexdigest()}")
print(f"source_first_last_differ={int(first != last)}")
print(f"source_corner_colors={corners}")
if first == last:
    print("E2E FAIL: first and last source frames are identical", file=sys.stderr)
    sys.exit(1)
if len(set(corners)) == 1:
    print("E2E FAIL: the four source corners are the same color", file=sys.stderr)
    sys.exit(1)
ENDPY

apply_graph() {
  local name="$1"
  local core="$2"
  echo
  echo "=== Apply ${name} ==="
  echo "core=${core}"

  if [[ -z "${core}" ]]; then
    # Empty graph: never render a "corrected" film. Copy the source.
    cp "${WORKDIR}/source.rgb" "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/source.rgb" \
      -c:v ffv1 -pix_fmt rgb24 -frames:v "${SOURCE_FRAMES}" -an \
      "${WORKDIR}/${name}.mkv"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/plate.mkv" \
      -vf "${core},format=rgb24" \
      -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/plate.mkv" \
      -vf "${core}" \
      -c:v ffv1 -an \
      "${WORKDIR}/${name}.mkv"
  fi

  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  if [[ ! -s "${WORKDIR}/${name}.mkv" ]]; then
    echo "E2E FAIL: ${name}.mkv is missing or empty" >&2
    exit 1
  fi

  local out_w out_h out_dur
  out_w="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  out_h="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  out_dur="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  echo "${name}_size=${out_w}x${out_h}"
  echo "${name}_duration=${out_dur}"

  python3 - "${name}" "${WORKDIR}/${name}.rgb" "${WORKDIR}/source.rgb" \
    "${WIDTH}" "${HEIGHT}" "${SOURCE_FRAMES}" \
    "${SOURCE_DURATION}" "${out_w}" "${out_h}" "${out_dur}" \
    "${core:+1}" << 'ENDPY'
from pathlib import Path
import hashlib
import sys

name = sys.argv[1]
out_path = Path(sys.argv[2])
source_path = Path(sys.argv[3])
src_w, src_h, frames = map(int, sys.argv[4:7])
source_duration = float(sys.argv[7])
out_w, out_h = int(sys.argv[8]), int(sys.argv[9])
out_duration = float(sys.argv[10])
applied = sys.argv[11] == "1"

if out_w != src_w or out_h != src_h:
    print(
        f"E2E FAIL: {name} size {out_w}x{out_h} != source {src_w}x{src_h}",
        file=sys.stderr,
    )
    sys.exit(1)

dur_err = abs(out_duration - 2.0)
print(f"{name}_duration_expected=2.000000")
print(f"{name}_duration_error={dur_err:.6f}")
print(f"{name}_source_duration={source_duration:.6f}")
if dur_err > 0.000500:
    print(
        f"E2E FAIL: {name} duration error {dur_err:.6f} is not 0",
        file=sys.stderr,
    )
    sys.exit(1)

data = out_path.read_bytes()
source = source_path.read_bytes()
digest = hashlib.sha256(data).hexdigest()
print(f"{name}_sha256={digest}")
print(f"{name}_pixels_unchanged={int(data == source)}")
if not applied:
    if data != source:
        print(f"E2E FAIL: {name} pixels changed despite an empty graph", file=sys.stderr)
        sys.exit(1)
else:
    if name == "identity_explicit":
        if data != source:
            print(
                "E2E FAIL: identity with width/height literals must stay "
                "pixel-identical to the source (W-1/H-1 is not identity)",
                file=sys.stderr,
            )
            sys.exit(1)
    elif data == source:
        print(f"E2E FAIL: {name} pixels did not change versus the source", file=sys.stderr)
        sys.exit(1)
ENDPY
}

for name in keystone_mild keystone_medium keystone_strong report_only empty_spec identity_explicit; do
  apply_graph "${name}" "$(tr -d '\n' < "${WORKDIR}/${name}.core")"
done

echo
echo "=== sense=source: inset marker moves toward the output corner ==="
python3 - "${WORKDIR}/source.rgb" "${WORKDIR}/keystone_mild.rgb" "${WIDTH}" "${HEIGHT}" << 'ENDPY'
from pathlib import Path
import sys

src = Path(sys.argv[1]).read_bytes()
out = Path(sys.argv[2]).read_bytes()
w, h = int(sys.argv[3]), int(sys.argv[4])
frame = w * h * 3
src_f = src[0:frame]
out_f = out[0:frame]

def centroid(data, r, g, b, tol=40):
    xs, ys = [], []
    for y in range(h):
        row = y * w * 3
        for x in range(w):
            i = row + x * 3
            if abs(data[i] - r) <= tol and abs(data[i + 1] - g) <= tol and abs(data[i + 2] - b) <= tol:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return (sum(xs) / len(xs), sum(ys) / len(ys), len(xs))

src_c = centroid(src_f, 255, 160, 0)
out_c = centroid(out_f, 255, 160, 0)
print(f"mild_orange_source_centroid={src_c}")
print(f"mild_orange_output_centroid={out_c}")
if src_c is None or out_c is None:
    print("E2E FAIL: orange inset marker was not found", file=sys.stderr)
    sys.exit(1)
# sense=source sends source (16, 360) to dest (0, 360), so x decreases.
if out_c[0] >= src_c[0] - 8 or out_c[0] > 6:
    print(
        f"E2E FAIL: orange marker did not move toward x=0 under sense=source "
        f"(source x={src_c[0]:.3f}, output x={out_c[0]:.3f})",
        file=sys.stderr,
    )
    sys.exit(1)
print("sense_source_marker_direction_ok=1")
ENDPY

echo
echo "=== sense=source: destination pre-warp then planned correction recovers the plate ==="
MILD_CORE="$(tr -d '\n' < "${WORKDIR}/keystone_mild.core")"
PREWARP="perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:interpolation=linear:sense=destination:eval=init"
WRONG_PREWARP="perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:interpolation=linear:sense=source:eval=init"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mkv" \
  -vf "${PREWARP}" \
  -c:v ffv1 -an \
  "${WORKDIR}/prewarp.mkv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/prewarp.mkv" \
  -vf "${MILD_CORE},format=rgb24" \
  -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/recovered.rgb"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mkv" \
  -vf "${WRONG_PREWARP}" \
  -c:v ffv1 -an \
  "${WORKDIR}/wrong_prewarp.mkv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/wrong_prewarp.mkv" \
  -vf "${MILD_CORE},format=rgb24" \
  -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/wrong_recovered.rgb"

python3 - "${WORKDIR}/source.rgb" "${WORKDIR}/recovered.rgb" \
  "${WORKDIR}/wrong_recovered.rgb" "${WORKDIR}/keystone_mild.rgb" \
  "${WIDTH}" "${HEIGHT}" "${RECOVERY_MAD_TOL}" << 'ENDPY'
from pathlib import Path
import sys

src = Path(sys.argv[1]).read_bytes()
rec = Path(sys.argv[2]).read_bytes()
wrong = Path(sys.argv[3]).read_bytes()
mild = Path(sys.argv[4]).read_bytes()
w, h = int(sys.argv[5]), int(sys.argv[6])
tol = float(sys.argv[7])
border = 16

def mad(a, b, use_border):
    total = 0
    count = 0
    peak = 0
    frame = w * h * 3
    y0 = use_border
    y1 = h - use_border
    x0 = use_border
    x1 = w - use_border
    for y in range(y0, y1):
        for x in range(x0, x1):
            i = (y * w + x) * 3
            for c in range(3):
                d = abs(a[i + c] - b[i + c])
                total += d
                count += 1
                if d > peak:
                    peak = d
    return total / count, peak

rec_mean, rec_peak = mad(src, rec, border)
wrong_mean, wrong_peak = mad(src, wrong, border)
mild_mean, mild_peak = mad(src, mild, border)
print(f"recovery_interior_mad={rec_mean:.6f}")
print(f"recovery_interior_max_delta={rec_peak}")
print(f"wrong_sense_interior_mad={wrong_mean:.6f}")
print(f"wrong_sense_interior_max_delta={wrong_peak}")
print(f"mild_on_clean_interior_mad={mild_mean:.6f}")
print(f"recovery_mad_tolerance={tol:.2f}")
if rec_mean > tol:
    print(
        f"E2E FAIL: recovered interior MAD {rec_mean:.6f} exceeds {tol:.2f}",
        file=sys.stderr,
    )
    sys.exit(1)
if rec_mean >= wrong_mean * 0.5:
    print(
        f"E2E FAIL: recovered MAD {rec_mean:.6f} is not clearly better than "
        f"the wrong-sense path {wrong_mean:.6f}; sense=source may be inverted",
        file=sys.stderr,
    )
    sys.exit(1)
print("prewarp_recovery_ok=1")
ENDPY

echo
echo "=== W-1/H-1 identity is not a pass (guard against the last-pixel pitfall) ==="
W1_CORE="perspective=x0=0:y0=0:x1=639:y1=0:x2=0:y2=359:x3=639:y3=359:interpolation=linear:sense=source:eval=init"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mkv" \
  -vf "${W1_CORE},format=rgb24" \
  -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/identity_wminus1.rgb"

python3 - "${WORKDIR}/source.rgb" "${WORKDIR}/identity_wminus1.rgb" \
  "${WORKDIR}/identity_explicit.rgb" "${WIDTH}" "${HEIGHT}" << 'ENDPY'
from pathlib import Path
import hashlib
import sys

src = Path(sys.argv[1]).read_bytes()
w1 = Path(sys.argv[2]).read_bytes()
ident = Path(sys.argv[3]).read_bytes()
w, h = int(sys.argv[4]), int(sys.argv[5])
frame = w * h * 3

def mad(a, b):
    total = 0
    count = 0
    peak = 0
    for i in range(0, frame):
        d = abs(a[i] - b[i])
        total += d
        count += 1
        if d > peak:
            peak = d
    return total / count, peak

mean, peak = mad(src[0:frame], w1[0:frame])
print(f"wminus1_identity_sha256={hashlib.sha256(w1).hexdigest()}")
print(f"wminus1_identity_equal_source={int(w1 == src)}")
print(f"wminus1_identity_mean_delta={mean:.6f}")
print(f"wminus1_identity_max_delta={peak}")
print(f"width_height_identity_equal_source={int(ident == src)}")
if w1 == src:
    print(
        "E2E FAIL: W-1/H-1 identity unexpectedly matched the source; "
        "the guard itself would be a false pass",
        file=sys.stderr,
    )
    sys.exit(1)
if peak < 8:
    print(
        f"E2E FAIL: W-1/H-1 identity max delta {peak} is too small to "
        "treat as a visible distortion guard",
        file=sys.stderr,
    )
    sys.exit(1)
if ident != src:
    print("E2E FAIL: width/height identity should match the source SHA", file=sys.stderr)
    sys.exit(1)
print("wminus1_identity_rejected=1")
print("width_height_identity_accepted=1")
ENDPY

echo
echo "=== Cross-check report_only and empty_spec SHA ==="
REPORT_HASH="$(sha256sum "${WORKDIR}/report_only.rgb" | awk '{print $1}')"
EMPTY_HASH="$(sha256sum "${WORKDIR}/empty_spec.rgb" | awk '{print $1}')"
echo "report_only_sha256_value=${REPORT_HASH}"
echo "empty_spec_sha256_value=${EMPTY_HASH}"
echo "source_rgb_sha256_value=${SOURCE_HASH}"
if [[ "${REPORT_HASH}" != "${SOURCE_HASH}" ]]; then
  echo "E2E FAIL: report_only pixel SHA differs from source" >&2
  exit 1
fi
if [[ "${EMPTY_HASH}" != "${SOURCE_HASH}" ]]; then
  echo "E2E FAIL: empty_spec pixel SHA differs from source" >&2
  exit 1
fi
echo "report_only_pixel_sha_match=1"
echo "empty_spec_pixel_sha_match=1"
echo "report_only_and_empty_spec_not_rendered=1"

echo "documented_corners_640x360_mild=0,0 640,0 16,360 624,360"
echo "documented_corners_640x360_medium=0,0 640,0 40,360 600,360"
echo "documented_corners_640x360_strong=16,0 624,0 64,360 576,360"
echo "locked_sense=source"
echo "locked_eval=init"
echo "default_interpolation=linear"
echo "identity_literals=width/height (not width-1/height-1)"
echo "recovery_mad_tolerance=${RECOVERY_MAD_TOL}"
echo "duration_error=0"
echo "E2E OK"
