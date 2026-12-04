#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 testsrc2 plate (48 frames,
# raw yuv420p), run the Phase 34.01 DblurPlanner, apply the planned
# FFmpeg keep-size directional blur graphs with real FFmpeg 7.1.5,
# then verify:
#   - dblur_horizontal / dblur_diagonal / dblur_vertical /
#     dblur_strong keep 320x180 / 24 fps / 48 frames / 2.000 s
#   - dblur_horizontal raw SHA
#     ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987
#   - dblur_diagonal raw SHA
#     43d11f6911ff1f5ed277e1ab04f96f2d94dcd6cea0267d6d57373ef481d996e0
#   - dblur_vertical raw SHA
#     6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30
#   - dblur_strong raw SHA
#     6451d8b2263e05e31fcfa74ef407b90221af8709e40a76594739ad7a110aab2c
#   - report_only / empty_spec / radius_zero are copy_source: SHA
#     equals the source, empty graph, never rendered as an
#     "already blurred" film
#   - a bare dblur (not emitted by the planner) is bit-identical to
#     the diagonal graph and is not identity (Y MAD ~ 7.81); if a
#     copy_source case accidentally emitted a bare dblur, the SHA
#     would not match the source and the case would fail
#   - gblur=sigma=5 and tmix=frames=5 controls must not be treated
#     as a pass
# Temporary files are cleaned up on exit. The work directory may be
# placed under STUDIO_P34_DBLUR_E2E_DIR when that variable is set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P34_DBLUR_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P34_DBLUR_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P34_DBLUR_E2E_DIR%/}/studio_p34_dblur_e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p34_dblur_e2e.XXXXXX)"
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
EXPECTED_HORIZONTAL_SHA="ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987"
EXPECTED_DIAGONAL_SHA="43d11f6911ff1f5ed277e1ab04f96f2d94dcd6cea0267d6d57373ef481d996e0"
EXPECTED_VERTICAL_SHA="6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30"
EXPECTED_STRONG_SHA="6451d8b2263e05e31fcfa74ef407b90221af8709e40a76594739ad7a110aab2c"
EXPECTED_GBLUR_SHA="ebd4d9c4d7d07a3e0bf38cfb5b6c5db8c85d3f42227eff99c71f4eb75d87d7ca"
EXPECTED_TMIX_SHA="f297ce64b96b018e9dddfffcba2ae341a41045c0c277046a0914aa2f04192954"
FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))
EXPECTED_BYTES=$((FRAME_BYTES * FRAMES))

echo
echo "=== Compile keep-size dblur plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_dblur.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_dblur.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = DblurPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;
  final zeroPreset = DblurPreset(
    id: 'custom_zero',
    nameEn: 'Custom Zero',
    nameZh: '零半径',
    angle: 45.0,
    radius: 0.0,
  );
  final outOfRange = DblurPreset(
    id: 'custom_oor',
    nameEn: 'Custom Out Of Range',
    nameZh: '越界半径',
    angle: 45.0,
    radius: 8192.1,
  );

  final cases = <String, DblurRequest>{
    'dblur_horizontal': DblurRequest(
      preset: DblurPreset.dblurHorizontal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'dblur_diagonal': DblurRequest(
      preset: DblurPreset.dblurDiagonal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'dblur_vertical': DblurRequest(
      preset: DblurPreset.dblurVertical,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'dblur_strong': DblurRequest(
      preset: DblurPreset.dblurStrong,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': DblurRequest(
      preset: DblurPreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      angle: 45.0,
      radius: 5.0,
    ),
    'empty_spec': DblurRequest(
      preset: zeroPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'radius_zero': DblurRequest(
      preset: DblurPreset.dblurHorizontal,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      radius: 0.0,
    ),
    'out_of_range': DblurRequest(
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
    stdout.writeln('angle=${plan.angle}');
    stdout.writeln('radius=${plan.radius}');
    stdout.writeln('planes=${plan.planes}');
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
  "${WORKDIR}/compile_dblur.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in dblur_horizontal dblur_diagonal dblur_vertical dblur_strong \
  report_only empty_spec radius_zero out_of_range; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expect_graph() {
  case "$1" in
    dblur_horizontal)
      echo '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]'
      ;;
    dblur_diagonal)
      echo '[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]'
      ;;
    dblur_vertical)
      echo '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]'
      ;;
    dblur_strong)
      echo '[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]'
      ;;
    report_only|empty_spec|radius_zero|out_of_range) echo '' ;;
  esac
}

for name in dblur_horizontal dblur_diagonal dblur_vertical dblur_strong \
  report_only empty_spec radius_zero out_of_range; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  want="$(expect_graph "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} filter graph mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
  if echo "${got}" | grep -Eq 'enable=|gblur=|avgblur=|boxblur=|tmix=|mpdecimate=|(^|[,;])dblur(,|$)'; then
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
zero = json.loads((workdir / "radius_zero.json").read_text())
oor = json.loads((workdir / "out_of_range.json").read_text())
horiz = json.loads((workdir / "dblur_horizontal.json").read_text())
diag = json.loads((workdir / "dblur_diagonal.json").read_text())
vert = json.loads((workdir / "dblur_vertical.json").read_text())
strong = json.loads((workdir / "dblur_strong.json").read_text())
if report.get("ok") is not True or report.get("filterGraph"):
    raise SystemExit("E2E FAIL: report_only must be ok with an empty graph")
if report.get("angle") != 45.0 or report.get("radius") != 5.0:
    raise SystemExit("E2E FAIL: report_only must echo declared angle/radius")
if report.get("planes") != 15:
    raise SystemExit("E2E FAIL: report_only must echo planes=15")
if empty.get("ok") is not False or empty.get("filterGraph"):
    raise SystemExit("E2E FAIL: empty_spec must fail with an empty graph")
if empty.get("errorCode") != "insufficientDblurSpec":
    raise SystemExit("E2E FAIL: empty_spec errorCode=%s" % empty.get("errorCode"))
if zero.get("ok") is not False or zero.get("filterGraph"):
    raise SystemExit("E2E FAIL: radius_zero must fail with an empty graph")
if zero.get("errorCode") != "insufficientDblurSpec":
    raise SystemExit("E2E FAIL: radius_zero errorCode=%s" % zero.get("errorCode"))
if oor.get("ok") is not False or oor.get("filterGraph"):
    raise SystemExit("E2E FAIL: out_of_range must fail with an empty graph")
if oor.get("errorCode") != "invalidDblurSpec":
    raise SystemExit("E2E FAIL: out_of_range errorCode=%s" % oor.get("errorCode"))
if oor.get("radius") != 8192.1:
    raise SystemExit("E2E FAIL: out_of_range must echo unclamped radius=8192.1")
if horiz.get("outputFrameRate") != 24.0 or horiz.get("outputWidth") != 320:
    raise SystemExit("E2E FAIL: dblur_horizontal must keep 320x180 @ 24 fps")
if diag.get("filterGraph") != (
    "[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]"
):
    raise SystemExit("E2E FAIL: dblur_diagonal graph mismatch")
if vert.get("filterGraph") != (
    "[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]"
):
    raise SystemExit("E2E FAIL: dblur_vertical graph mismatch")
if strong.get("filterGraph") != (
    "[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]"
):
    raise SystemExit("E2E FAIL: dblur_strong graph mismatch")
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
echo "=== Apply planned dblur graphs ==="
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/dblur_horizontal.filter")" "dblur_horizontal" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/dblur_diagonal.filter")" "dblur_diagonal" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/dblur_vertical.filter")" "dblur_vertical" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/dblur_strong.filter")" "dblur_strong" "filter"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/report_only.filter")" "report_only" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/empty_spec.filter")" "empty_spec" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/radius_zero.filter")" "radius_zero" "copy_source"
apply_graph "${WORKDIR}/source.mkv" "$(tr -d '\n' < "${WORKDIR}/out_of_range.filter")" "out_of_range" "copy_source"

echo
echo "=== Bare dblur control (must equal diagonal; must not be identity) ==="
BARE_DBLUR_GRAPH='[0:v]dblur,format=yuv420p[vout]'
RADIUS_ZERO_GRAPH='[0:v]dblur=angle=45:radius=0:planes=15,format=yuv420p[vout]'
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${BARE_DBLUR_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/bare_dblur_control.mkv"
extract_raw "${WORKDIR}/bare_dblur_control.mkv" "${WORKDIR}/bare_dblur_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -filter_complex "${RADIUS_ZERO_GRAPH}" -map "[vout]" -an -c:v ffv1 \
  "${WORKDIR}/radius_zero_control.mkv"
extract_raw "${WORKDIR}/radius_zero_control.mkv" "${WORKDIR}/radius_zero_control.yuv"

echo
echo "=== gblur / tmix controls must not be treated as a pass ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "gblur=sigma=5,format=yuv420p" -an -c:v ffv1 \
  "${WORKDIR}/gblur_control.mkv"
extract_raw "${WORKDIR}/gblur_control.mkv" "${WORKDIR}/gblur_control.yuv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error -i "${WORKDIR}/source.mkv" \
  -vf "tmix=frames=5,format=yuv420p" -an -c:v ffv1 \
  "${WORKDIR}/tmix_control.mkv"
extract_raw "${WORKDIR}/tmix_control.mkv" "${WORKDIR}/tmix_control.yuv"

python3 - "${WORKDIR}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" \
  "${SOURCE_HASH}" "${EXPECTED_SOURCE_SHA}" \
  "${EXPECTED_HORIZONTAL_SHA}" "${EXPECTED_DIAGONAL_SHA}" \
  "${EXPECTED_VERTICAL_SHA}" "${EXPECTED_STRONG_SHA}" \
  "${EXPECTED_GBLUR_SHA}" "${EXPECTED_TMIX_SHA}" \
  "${EXPECTED_BYTES}" << 'PY'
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
expected_diagonal = sys.argv[8]
expected_vertical = sys.argv[9]
expected_strong = sys.argv[10]
expected_gblur = sys.argv[11]
expected_tmix = sys.argv[12]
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


src = (workdir / "source.yuv").read_bytes()
check(len(src) == expected_bytes, "source bytes %s != %s" % (len(src), expected_bytes))
check(source_hash == expected_source, "passed source SHA %s != %s" % (source_hash, expected_source))

applied = (
    ("dblur_horizontal", expected_horizontal),
    ("dblur_diagonal", expected_diagonal),
    ("dblur_vertical", expected_vertical),
    ("dblur_strong", expected_strong),
)
applied_hashes = {}
for name, expected in applied:
    digest, size = sha_of(name)
    applied_hashes[name] = digest
    print("%s_sha256=%s" % (name, digest))
    print("%s_bytes=%s" % (name, size))
    print("%s_frames=%s" % (name, frames_of(name)))
    check(digest == expected, "%s SHA %s != %s" % (name, digest, expected))
    check(size == expected_bytes, "%s bytes %s" % (name, size))
    check(frames_of(name) == frames, "%s frames" % name)
    check(digest != expected_source, "%s must change pixels" % name)

# Distinct locked graphs must not collide with each other.
for left, right in (
    ("dblur_horizontal", "dblur_diagonal"),
    ("dblur_horizontal", "dblur_vertical"),
    ("dblur_horizontal", "dblur_strong"),
    ("dblur_diagonal", "dblur_vertical"),
    ("dblur_diagonal", "dblur_strong"),
    ("dblur_vertical", "dblur_strong"),
):
    check(
        applied_hashes[left] != applied_hashes[right],
        "%s SHA must differ from %s" % (left, right),
    )

diag = (workdir / "dblur_diagonal.yuv").read_bytes()
d_mad, d_peak = y_mad(src, diag)
print("dblur_diagonal_y_mad=%.6f" % d_mad)
print("dblur_diagonal_y_mad_peak=%s" % d_peak)

for name in (
    "dblur_horizontal",
    "dblur_diagonal",
    "dblur_vertical",
    "dblur_strong",
    "report_only",
):
    probe = probe_of(name)
    print("%s_width=%s" % (name, probe.get("width")))
    print("%s_height=%s" % (name, probe.get("height")))
    print("%s_r_frame_rate=%s" % (name, probe.get("r_frame_rate")))
    print("%s_nb_read_frames=%s" % (name, probe.get("nb_read_frames")))
    print("%s_duration=%s" % (name, probe.get("duration")))
    check(probe.get("width") == str(width), "%s width" % name)
    check(probe.get("height") == str(height), "%s height" % name)
    check(
        probe.get("r_frame_rate") in {"24/1", "24"},
        "%s r_frame_rate %s" % (name, probe.get("r_frame_rate")),
    )
    check(
        probe.get("nb_read_frames") == str(frames),
        "%s nb_read_frames %s" % (name, probe.get("nb_read_frames")),
    )
    # Duration by frame count is authoritative (2.000 s).
    duration_by_frames = frames_of(name) / 24.0
    print("%s_duration_by_frames=%.3f" % (name, duration_by_frames))
    check(abs(duration_by_frames - 2.0) < 1e-9, "%s duration_by_frames" % name)

# Bare dblur must be bit-identical to the locked diagonal graph and
# must not be identity. That is the host-level proof that report_only
# cannot silently emit a bare filter.
bare_hash, _ = sha_of("bare_dblur_control")
zero_ctrl_hash, _ = sha_of("radius_zero_control")
print("bare_dblur_control_sha256=%s" % bare_hash)
print("radius_zero_control_sha256=%s" % zero_ctrl_hash)
check(bare_hash == expected_diagonal, "bare dblur SHA %s != diagonal SHA %s" % (bare_hash, expected_diagonal))
check(bare_hash != expected_source, "bare dblur must not be identity")
bare = (workdir / "bare_dblur_control.yuv").read_bytes()
b_mad, b_peak = y_mad(src, bare)
print("bare_dblur_control_y_mad=%.6f" % b_mad)
print("bare_dblur_control_y_mad_peak=%s" % b_peak)
check(abs(b_mad - d_mad) < 1e-12, "bare dblur Y MAD must equal diagonal Y MAD")
# Documented host fact: Y MAD is approximately 7.81.
check(7.0 <= b_mad <= 8.5, "bare/diagonal Y MAD %.6f is not around 7.81" % b_mad)
check(zero_ctrl_hash == expected_source, "radius=0 control SHA %s must equal source (identity)" % zero_ctrl_hash)

for name in ("report_only", "empty_spec", "radius_zero", "out_of_range"):
    digest, size = sha_of(name)
    print("%s_sha256=%s" % (name, digest))
    print("%s_frames=%s" % (name, frames_of(name)))
    print("%s_render_mode=copy_source" % name)
    check(digest == expected_source, "%s SHA must equal source, got %s" % (name, digest))
    check(digest != expected_diagonal, "%s SHA equals bare/diagonal dblur; planner emitted a non-identity no-op" % name)
    check(digest != expected_horizontal, "%s must not be rendered as already blurred (horizontal)" % name)
    check(digest != expected_vertical, "%s must not be rendered as already blurred (vertical)" % name)
    check(digest != expected_strong, "%s must not be rendered as already blurred (strong)" % name)
    check(frames_of(name) == frames, "%s must keep %s frames" % (name, frames))

g_hash, _ = sha_of("gblur_control")
t_hash, _ = sha_of("tmix_control")
print("gblur_control_sha256=%s" % g_hash)
print("tmix_control_sha256=%s" % t_hash)
check(g_hash == expected_gblur, "gblur control SHA %s != %s" % (g_hash, expected_gblur))
check(t_hash == expected_tmix, "tmix control SHA %s != %s" % (t_hash, expected_tmix))
for name, digest in applied_hashes.items():
    check(g_hash != digest, "gblur must not be treated as a %s pass" % name)
    check(t_hash != digest, "tmix must not be treated as a %s pass" % name)

if failed:
    raise SystemExit(1)
print("metrics_ok=1")
PY

echo
echo "E2E OK"
