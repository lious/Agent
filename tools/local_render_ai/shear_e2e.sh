#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 testsrc2 plate (48 frames,
# raw yuv420p), run the Phase 33.01 ShearPlanner, apply the planned
# FFmpeg keep-size shear graphs with real FFmpeg 7.1.5, then verify:
#   - shear_horizontal / shear_vertical keep 320x180 / 24 fps / 48
#     frames / 2.000 s
#   - shear_horizontal raw SHA
#     6b762ec65928ce11d35a8644403eeba5e1a729f860569f5a0497cad6df43ca48
#     Y MAD=14.720523, left-4-column near-black (Y<=20) ratio 0.4528
#     (source is 0), left column contains Y=16 (fillcolor=black)
#   - shear_vertical raw SHA
#     19ba973f30f491b799bda630d6326d14b6c785ee3655c8c90b9b4499f87a9d1a
#   - report_only / empty_spec / zero_factor / out_of_range are
#     copy_source: SHA equals the source, empty graph, never rendered
#     as an "already sheared" film
#   - a zero-factor shear graph (not emitted by the planner) has SHA
#     5e17834cd3a62b4b483cc688b615c969a94d09828a685f9c817448949f574faf
#     and Y MAD=1.073095, so it is not identity; if a copy_source case
#     accidentally emitted that graph, the SHA would not match the
#     source and the case would fail
#   - perspective / rotate controls must not be treated as a pass
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_shear_e2e.XXXXXX)"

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
EXPECTED_HORIZONTAL_SHA="6b762ec65928ce11d35a8644403eeba5e1a729f860569f5a0497cad6df43ca48"
EXPECTED_VERTICAL_SHA="19ba973f30f491b799bda630d6326d14b6c785ee3655c8c90b9b4499f87a9d1a"
EXPECTED_ZERO_FACTOR_SHA="5e17834cd3a62b4b483cc688b615c969a94d09828a685f9c817448949f574faf"
EXPECTED_HORIZONTAL_Y_MAD="14.720523"
EXPECTED_ZERO_FACTOR_Y_MAD="1.073095"
EXPECTED_LEFT4_RATIO="0.4528"
FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))
EXPECTED_BYTES=$((FRAME_BYTES * FRAMES))

echo
echo "=== Compile keep-size shear plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_shear.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_shear.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ShearPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;
  final zeroPreset = ShearPreset(
    id: 'custom_zero',
    nameEn: 'Custom Zero',
    nameZh: '零因子',
    shx: 0.0,
    shy: 0.0,
  );
  final outOfRange = ShearPreset(
    id: 'custom_oor',
    nameEn: 'Custom Out Of Range',
    nameZh: '越界因子',
    shx: 2.1,
    shy: 0.0,
  );

  final cases = <String, ShearRequest>{
    'shear_horizontal': ShearRequest(
      preset: ShearPreset.shearHorizontal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'shear_vertical': ShearRequest(
      preset: ShearPreset.shearVertical,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': ShearRequest(
      preset: ShearPreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      shx: 0.15,
      shy: 0.10,
    ),
    'empty_spec': ShearRequest(
      preset: zeroPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'zero_factor': ShearRequest(
      preset: ShearPreset.shearHorizontal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      shx: 0.0,
      shy: 0.0,
    ),
    'out_of_range': ShearRequest(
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
    stdout.writeln('shx=${plan.shx}');
    stdout.writeln('shy=${plan.shy}');
    stdout.writeln('fillColor=${plan.fillColor}');
    stdout.writeln('interpolation=${plan.interpolationToken}');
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
  "${WORKDIR}/compile_shear.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in shear_horizontal shear_vertical report_only empty_spec zero_factor out_of_range; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expect_graph() {
  case "$1" in
    shear_horizontal)
      echo '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]'
      ;;
    shear_vertical)
      echo '[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]'
      ;;
    report_only|empty_spec|zero_factor|out_of_range) echo '' ;;
  esac
}

for name in shear_horizontal shear_vertical report_only empty_spec zero_factor out_of_range; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  want="$(expect_graph "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} filter graph mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'enable=|rotate=|perspective=|[,[]pad=|[,[]crop=|setsar=|(^|[,;])shear(,|$)'; then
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
zero = json.loads((workdir / "zero_factor.json").read_text())
oor = json.loads((workdir / "out_of_range.json").read_text())
horiz = json.loads((workdir / "shear_horizontal.json").read_text())
vert = json.loads((workdir / "shear_vertical.json").read_text())
if report.get("ok") is not True or report.get("filterGraph"):
    raise SystemExit("E2E FAIL: report_only must be ok with an empty graph")
if report.get("shx") != 0.15 or report.get("shy") != 0.10:
    raise SystemExit("E2E FAIL: report_only must echo declared shx/shy")
if empty.get("ok") is not False or empty.get("filterGraph"):
    raise SystemExit("E2E FAIL: empty_spec must fail with an empty graph")
if empty.get("errorCode") != "insufficientShearSpec":
    raise SystemExit("E2E FAIL: empty_spec errorCode=%s" % empty.get("errorCode"))
if zero.get("ok") is not False or zero.get("filterGraph"):
    raise SystemExit("E2E FAIL: zero_factor must fail with an empty graph")
if zero.get("errorCode") != "insufficientShearSpec":
    raise SystemExit("E2E FAIL: zero_factor errorCode=%s" % zero.get("errorCode"))
if oor.get("ok") is not False or oor.get("filterGraph"):
    raise SystemExit("E2E FAIL: out_of_range must fail with an empty graph")
if oor.get("errorCode") != "invalidShearSpec":
    raise SystemExit("E2E FAIL: out_of_range errorCode=%s" % oor.get("errorCode"))
if oor.get("shx") != 2.1:
    raise SystemExit("E2E FAIL: out_of_range must echo unclamped shx=2.1")
if horiz.get("outputFrameRate") != 24.0 or horiz.get("outputWidth") != 320:
    raise SystemExit("E2E FAIL: shear_horizontal must keep 320x180 @ 24 fps")
if vert.get("filterGraph") != (
    "[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]"
):
    raise SystemExit("E2E FAIL: shear_vertical graph mismatch")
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

# Wrap the raw source as lossless ffv1 so applied graphs can be probed.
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
echo "=== Apply planned shear graphs ==="
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/shear_horizontal.filter")" "shear_horizontal" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/shear_vertical.filter")" "shear_vertical" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/report_only.filter")" "report_only" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/empty_spec.filter")" "empty_spec" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/zero_factor.filter")" "zero_factor" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/out_of_range.filter")" "out_of_range" "copy_source"

echo
echo "=== Zero-factor shear control (must not be identity; planner must not emit it) ==="
ZERO_FACTOR_GRAPH='[0:v]shear=shx=0:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]'
BARE_SHEAR_GRAPH='[0:v]shear,format=yuv420p[vout]'
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${ZERO_FACTOR_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/zero_factor_control.mkv"
extract_raw "${WORKDIR}/zero_factor_control.mkv" "${WORKDIR}/zero_factor_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${BARE_SHEAR_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/bare_shear_control.mkv"
extract_raw "${WORKDIR}/bare_shear_control.mkv" "${WORKDIR}/bare_shear_control.yuv"

echo
echo "=== perspective / rotate controls must not be treated as a pass ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "perspective=x0=0:y0=0:x1=W-1:y1=0:x2=0:y2=H-1:x3=W-1:y3=H-1:sense=source,format=yuv420p" \
  -an -c:v ffv1 "${WORKDIR}/perspective_control.mkv"
extract_raw "${WORKDIR}/perspective_control.mkv" "${WORKDIR}/perspective_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "rotate=0:fillcolor=black:ow=iw:oh=ih,format=yuv420p" \
  -an -c:v ffv1 "${WORKDIR}/rotate_control.mkv"
extract_raw "${WORKDIR}/rotate_control.mkv" "${WORKDIR}/rotate_control.yuv"

python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${SOURCE_HASH}" "${EXPECTED_SOURCE_SHA}" \
  "${EXPECTED_HORIZONTAL_SHA}" "${EXPECTED_VERTICAL_SHA}" \
  "${EXPECTED_ZERO_FACTOR_SHA}" \
  "${EXPECTED_HORIZONTAL_Y_MAD}" "${EXPECTED_ZERO_FACTOR_Y_MAD}" \
  "${EXPECTED_LEFT4_RATIO}" "${EXPECTED_BYTES}" << 'PY'
import hashlib
import pathlib
import sys

workdir = pathlib.Path(sys.argv[1])
width = int(sys.argv[2])
height = int(sys.argv[3])
frames = int(sys.argv[4])
source_hash = sys.argv[5]
expected_source = sys.argv[6]
expected_horizontal = sys.argv[7]
expected_vertical = sys.argv[8]
expected_zero = sys.argv[9]
expected_h_mad = float(sys.argv[10])
expected_z_mad = float(sys.argv[11])
expected_left4 = float(sys.argv[12])
expected_bytes = int(sys.argv[13])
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


def y_plane(data, frame):
    start = frame * frame_bytes
    return data[start : start + y_size]


def y_mad(src, dst):
    acc = 0
    count = 0
    peak = 0
    for frame in range(frames):
        a = y_plane(src, frame)
        b = y_plane(dst, frame)
        for i in range(y_size):
            d = abs(a[i] - b[i])
            acc += d
            if d > peak:
                peak = d
            count += 1
    return acc / count, peak


def left_stats(data, cols=4, thresh=20):
    total = 0
    near = 0
    saw16 = False
    source_is_control = False
    for frame in range(frames):
        y = y_plane(data, frame)
        for row in range(height):
            for x in range(cols):
                v = y[row * width + x]
                total += 1
                if v <= thresh:
                    near += 1
            v0 = y[row * width]
            if v0 == 16:
                saw16 = True
    return (near / total) if total else 0.0, saw16, total


src = (workdir / "source.yuv").read_bytes()
check(len(src) == expected_bytes, "source bytes %s != %s" % (len(src), expected_bytes))
check(source_hash == expected_source, "passed source SHA %s != %s" % (source_hash, expected_source))

h_hash, h_size = sha_of("shear_horizontal")
v_hash, v_size = sha_of("shear_vertical")
print("shear_horizontal_sha256=%s" % h_hash)
print("shear_vertical_sha256=%s" % v_hash)
print("shear_horizontal_bytes=%s" % h_size)
print("shear_vertical_bytes=%s" % v_size)
check(h_hash == expected_horizontal, "shear_horizontal SHA %s != %s" % (h_hash, expected_horizontal))
check(v_hash == expected_vertical, "shear_vertical SHA %s != %s" % (v_hash, expected_vertical))
check(h_size == expected_bytes, "shear_horizontal bytes %s" % h_size)
check(v_size == expected_bytes, "shear_vertical bytes %s" % v_size)
check(frames_of("shear_horizontal") == frames, "shear_horizontal frames")
check(frames_of("shear_vertical") == frames, "shear_vertical frames")

horiz = (workdir / "shear_horizontal.yuv").read_bytes()
vert = (workdir / "shear_vertical.yuv").read_bytes()
h_mad, h_peak = y_mad(src, horiz)
v_mad, v_peak = y_mad(src, vert)
print("shear_horizontal_y_mad=%.6f" % h_mad)
print("shear_horizontal_y_mad_peak=%s" % h_peak)
print("shear_vertical_y_mad=%.6f" % v_mad)
check(round(h_mad, 6) == expected_h_mad, "shear_horizontal Y MAD %.6f != %.6f" % (h_mad, expected_h_mad))

src_left, src_saw16, _ = left_stats(src)
h_left, h_saw16, left_total = left_stats(horiz)
print("source_left4_y_le20_ratio=%.4f" % src_left)
print("shear_horizontal_left4_y_le20_ratio=%.4f" % h_left)
print("shear_horizontal_left_col_has_y16=%s" % int(h_saw16))
print("source_left_col_has_y16=%s" % int(src_saw16))
check(round(src_left, 4) == 0.0, "source left-4 near-black ratio must be 0, got %.4f" % src_left)
check(round(h_left, 4) == expected_left4, "left-4 near-black ratio %.4f != %.4f" % (h_left, expected_left4))
check(h_saw16, "shear_horizontal left column must contain Y=16 (fillcolor=black)")
check(not src_saw16, "source left column should not already be filled with Y=16")

for name, want_rate in (
    ("shear_horizontal", "24/1"),
    ("shear_vertical", "24/1"),
    ("report_only", "24/1"),
):
    probe = probe_of(name)
    print("%s_width=%s" % (name, probe.get("width")))
    print("%s_height=%s" % (name, probe.get("height")))
    print("%s_r_frame_rate=%s" % (name, probe.get("r_frame_rate")))
    print("%s_nb_read_frames=%s" % (name, probe.get("nb_read_frames")))
    print("%s_duration=%s" % (name, probe.get("duration")))
    check(probe.get("width") == str(width), "%s width" % name)
    check(probe.get("height") == str(height), "%s height" % name)
    check(probe.get("r_frame_rate") in {want_rate, "24"}, "%s r_frame_rate %s" % (name, probe.get("r_frame_rate")))
    check(probe.get("nb_read_frames") == str(frames), "%s nb_read_frames %s" % (name, probe.get("nb_read_frames")))
    # Duration by frame count is authoritative (2.000 s).
    duration_by_frames = frames_of(name) / 24.0
    print("%s_duration_by_frames=%.3f" % (name, duration_by_frames))
    check(abs(duration_by_frames - 2.0) < 1e-9, "%s duration_by_frames" % name)

# copy_source cases must match the source SHA and must not match the
# zero-factor control SHA. That is the host-level proof that the
# planner did not silently emit a zero-factor graph.
z_hash, z_size = sha_of("zero_factor_control")
b_hash, _ = sha_of("bare_shear_control")
print("zero_factor_control_sha256=%s" % z_hash)
print("bare_shear_control_sha256=%s" % b_hash)
check(z_hash == expected_zero, "zero-factor control SHA %s != %s" % (z_hash, expected_zero))
check(b_hash == expected_zero, "bare shear SHA %s != zero-factor SHA %s" % (b_hash, expected_zero))
check(z_hash != expected_source, "zero-factor shear must not be identity")
z_data = (workdir / "zero_factor_control.yuv").read_bytes()
z_mad, z_peak = y_mad(src, z_data)
print("zero_factor_control_y_mad=%.6f" % z_mad)
print("zero_factor_control_y_mad_peak=%s" % z_peak)
check(round(z_mad, 6) == expected_z_mad, "zero-factor Y MAD %.6f != %.6f" % (z_mad, expected_z_mad))

for name in ("report_only", "empty_spec", "zero_factor", "out_of_range"):
    digest, size = sha_of(name)
    print("%s_sha256=%s" % (name, digest))
    print("%s_frames=%s" % (name, frames_of(name)))
    print("%s_render_mode=copy_source" % name)
    check(digest == expected_source, "%s SHA must equal source, got %s" % (name, digest))
    check(digest != expected_zero, "%s SHA equals the zero-factor graph; planner emitted a non-identity no-op" % name)
    check(digest != expected_horizontal, "%s must not be rendered as already sheared (horizontal)" % name)
    check(digest != expected_vertical, "%s must not be rendered as already sheared (vertical)" % name)
    check(frames_of(name) == frames, "%s must keep %s frames" % (name, frames))

p_hash, _ = sha_of("perspective_control")
r_hash, _ = sha_of("rotate_control")
print("perspective_control_sha256=%s" % p_hash)
print("rotate_control_sha256=%s" % r_hash)
check(p_hash != expected_horizontal, "perspective must not be treated as a shear_horizontal pass")
check(p_hash != expected_vertical, "perspective must not be treated as a shear_vertical pass")
check(r_hash != expected_horizontal, "rotate must not be treated as a shear_horizontal pass")
check(r_hash != expected_vertical, "rotate must not be treated as a shear_vertical pass")

if failed:
    raise SystemExit(1)
print("metrics_ok=1")
PY

echo
echo "E2E OK"
