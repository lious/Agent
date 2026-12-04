#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 uniform-gray board (RGB 64,
# local Y=71) with an opaque 8 px red border on all four sides.
# Run the Increment 32.02 DeliveryFillbordersPlanner, apply planned
# `fillborders` graphs with real FFmpeg 7.1.5, and verify:
#   - after fill_smear / fill_mirror, frame size and duration hold,
#     interior (8,8)–(312,172) Y stays 71, and the red borders are
#     filled to interior gray (local top-edge Y 81→71)
#   - after fill_fixed_black, interior Y stays 71 and borders are
#     black (local top-edge Y=16)
#   - report_only / empty / illegal overflow specs never render a
#     "filled" master; their pixel SHA equals the source
# The dirty 8 px red border is fully covered by the fill width of
# 8 px so smear/mirror cannot resample the dirty edge.
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit. This script does not crop the frame to make the test
# pass.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_fillborders_e2e.XXXXXX)"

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
echo "ffprobe_bin=${FFPROBE_BIN}"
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
FRAMES=48
DURATION_S="2.000"
DURATION_MS=2000
BORDER=8
BG_R=64
BG_G=64
BG_B=64
EXPECT_INTERIOR_Y=71
EXPECT_SOURCE_EDGE_Y=81
EXPECT_SMEAR_EDGE_Y=71
EXPECT_FIXED_EDGE_Y=16

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} ${FPS} fps ${DURATION_S}s gray board with ${BORDER}px red borders ==="
# Uniform gray plus four opaque red border bars, then lossless ffv1
# and raw yuv420p. drawbox is used only to build the fixture, never
# as a stand-in for the planned fillborders path.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x404040:s=${WIDTH}x${HEIGHT}:r=${FPS}:d=${DURATION_S}" \
  -filter_complex "[0:v]drawbox=x=0:y=0:w=${WIDTH}:h=${BORDER}:color=0xFF0000:t=fill,drawbox=x=0:y=$((HEIGHT-BORDER)):w=${WIDTH}:h=${BORDER}:color=0xFF0000:t=fill,drawbox=x=0:y=0:w=${BORDER}:h=${HEIGHT}:color=0xFF0000:t=fill,drawbox=x=$((WIDTH-BORDER)):y=0:w=${BORDER}:h=${HEIGHT}:color=0xFF0000:t=fill,format=yuv420p" \
  -frames:v "${FRAMES}" -c:v ffv1 -an "${WORKDIR}/src.mkv"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src.mkv" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p "${WORKDIR}/src.yuv"

if [[ ! -s "${WORKDIR}/src.mkv" || ! -s "${WORKDIR}/src.yuv" ]]; then
  echo "E2E FAIL: source media is missing or empty" >&2
  exit 1
fi

probe_media() {
  local path="$1"
  local name="$2"
  "${FFPROBE_BIN}" -v error \
    -select_streams v:0 \
    -show_entries stream=width,height,r_frame_rate,nb_frames,codec_name,pix_fmt \
    -show_entries format=duration \
    -of default=nw=1 "${path}" | tee "${WORKDIR}/${name}.probe.txt"
}

echo
echo "=== Source container probe (lossless ffv1) ==="
probe_media "${WORKDIR}/src.mkv" "source"
SOURCE_DURATION="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nk=1:nw=1 "${WORKDIR}/src.mkv")"
SOURCE_WIDTH="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nk=1:nw=1 "${WORKDIR}/src.mkv")"
SOURCE_HEIGHT="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nk=1:nw=1 "${WORKDIR}/src.mkv")"
echo "source_duration=${SOURCE_DURATION}"
echo "source_expected_duration=${DURATION_S}"
echo "source_size=${SOURCE_WIDTH}x${SOURCE_HEIGHT}"

python3 - "${SOURCE_DURATION}" "${DURATION_S}" "${SOURCE_WIDTH}" "${SOURCE_HEIGHT}" "${WIDTH}" "${HEIGHT}" << 'PY'
import sys
got, expect = float(sys.argv[1]), float(sys.argv[2])
sw, sh, ew, eh = map(int, sys.argv[3:])
if sw != ew or sh != eh:
    print(f"E2E FAIL: source size {sw}x{sh} != {ew}x{eh}", file=sys.stderr)
    sys.exit(1)
if abs(got - expect) > 0.15:
    print(f"E2E FAIL: source duration {got} not within 0.15 of {expect}", file=sys.stderr)
    sys.exit(1)
if abs(got - expect) > 0.0005:
    print(f"E2E FAIL: source duration {got} is not {expect} (aim 0.000 s slop)", file=sys.stderr)
    sys.exit(1)
print("source_duration_ok=1")
print("source_size_ok=1")
PY

SOURCE_HASH="$(sha256sum "${WORKDIR}/src.yuv" | awk '{print $1}')"
echo "source_yuv_sha256=${SOURCE_HASH}"

python3 - "${WORKDIR}/src.yuv" "${WIDTH}" "${HEIGHT}" "${FRAMES}" "${BORDER}" \
  "${EXPECT_INTERIOR_Y}" "${EXPECT_SOURCE_EDGE_Y}" << 'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
w, h, frames, border = map(int, sys.argv[2:6])
expect_interior, expect_edge = int(sys.argv[6]), int(sys.argv[7])
data = path.read_bytes()
frame_size = w * h + 2 * ((w // 2) * (h // 2))
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected source yuv size {len(data)}", file=sys.stderr)
    sys.exit(1)

def y_at(frame, x, y):
    return data[frame * frame_size + y * w + x]

interior = []
edges = []
for y in range(h):
    for x in range(w):
        val = y_at(0, x, y)
        if border <= x < (w - border) and border <= y < (h - border):
            interior.append(val)
        else:
            edges.append(val)

if len(set(interior)) != 1:
    print(f"E2E FAIL: source interior Y is not uniform: {set(interior)}", file=sys.stderr)
    sys.exit(1)
if len(set(edges)) != 1:
    print(f"E2E FAIL: source border Y is not uniform: {set(edges)}", file=sys.stderr)
    sys.exit(1)
interior_y = interior[0]
edge_y = edges[0]
top_edge_y = y_at(0, w // 2, 0)
if interior_y != expect_interior:
    print(f"E2E FAIL: source interior Y {interior_y} != {expect_interior}", file=sys.stderr)
    sys.exit(1)
if edge_y != expect_edge or top_edge_y != expect_edge:
    print(f"E2E FAIL: source edge Y {edge_y}/{top_edge_y} != {expect_edge}", file=sys.stderr)
    sys.exit(1)
print("source_red_border_present=1")
print(f"source_interior_y={interior_y}")
print(f"source_top_edge_y={top_edge_y}")
print(f"source_border_y={edge_y}")
print(f"source_interior_range=({border},{border})–({w - border},{h - border})")
print(f"source_frames={frames}")
PY

echo
echo "=== Compile delivery fillborders plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_fillborders.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_fillborders.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryFillbordersPlanner();

  void writePlan(String name, DeliveryFillbordersPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt')
        .writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json')
        .writeAsStringSync(plan.toCanonicalJsonString());
    final applied = plan.applied;
    File('${outDir.path}/$name.applied.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'ok': plan.ok,
        'preset': plan.preset.id,
        'filterNames': plan.filterNames,
        'issueCodes': [for (final issue in plan.issues) issue.code.id],
        'applied': applied == null
            ? null
            : {
                'left': applied.left,
                'right': applied.right,
                'top': applied.top,
                'bottom': applied.bottom,
                'mode': applied.mode?.id,
                'color': applied.color,
                'fromPresetDefaults': applied.fromPresetDefaults,
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'fillbordersFilter': applied.fillbordersFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'sides=${applied == null ? "none" : "${applied.left},${applied.right},${applied.top},${applied.bottom}"}',
    );
  }

  DeliveryFillbordersRequest req({
    required String presetId,
    int? left = 8,
    int? right = 8,
    int? top = 8,
    int? bottom = 8,
  }) {
    return DeliveryFillbordersRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      left: left,
      right: right,
      top: top,
      bottom: bottom,
    );
  }

  writePlan('fill_smear', planner.plan(req(presetId: 'fill_smear')));
  writePlan('fill_mirror', planner.plan(req(presetId: 'fill_mirror')));
  writePlan('fill_fixed_black', planner.plan(req(presetId: 'fill_fixed_black')));
  writePlan('report_only', planner.plan(req(presetId: 'report_only')));

  final empty = planner.plan(
    req(presetId: 'report_only', left: null, right: null, top: null, bottom: null),
  );
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing fillborders spec must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientFillbordersIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientFillbordersSpec',
    );
    exit(1);
  }

  final invalid = planner.plan(
    req(presetId: 'fill_smear', left: 160, right: 160, top: 8, bottom: 8),
  );
  writePlan('invalid_spec', invalid);
  if (invalid.ok || invalid.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: overflow fillborders spec must not produce an OK graph',
    );
    exit(1);
  }
  if (invalid.invalidFillbordersIssue == null) {
    stderr.writeln(
      'E2E FAIL: overflow spec must return invalidFillbordersSpec',
    );
    exit(1);
  }
  if (invalid.filterGraph.contains('fillborders')) {
    stderr.writeln(
      'E2E FAIL: overflow spec must not emit fillborders',
    );
    exit(1);
  }

  final fixture = planner.plan(
    req(presetId: 'fill_smear', left: null, right: null, top: null, bottom: null),
  );
  writePlan('fill_smear_fixture', fixture);

  const expected = <String, String>{
    'fill_smear':
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,format=yuv420p[vout]',
    'fill_mirror':
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=mirror,format=yuv420p[vout]',
    'fill_fixed_black':
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=fixed:color=black,format=yuv420p[vout]',
    'fill_smear_fixture':
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,format=yuv420p[vout]',
    'report_only': '',
    'empty_spec': '',
    'invalid_spec': '',
  };
  for (final entry in expected.entries) {
    final graph =
        File('${outDir.path}/${entry.key}.graph.txt').readAsStringSync();
    if (graph != entry.value) {
      stderr.writeln(
        'E2E FAIL: ${entry.key} graph mismatch: got "$graph" '
        'expected "${entry.value}"',
      );
      exit(1);
    }
    final lower = graph.toLowerCase();
    for (final banned in [
      'enable=',
      'crop=',
      'letterbox_crop',
      'delogo',
      'pad=',
      'boxblur',
      'geq=',
      'drawbox',
      'cover_rect',
      'privacyblur',
      'mode=wrap',
      'mode=fade',
      'mode=reflect',
      'mode=margins',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_fillborders.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in fill_smear fill_mirror fill_fixed_black; do
  if [[ ! -s "${WORKDIR}/${name}.graph.txt" ]]; then
    echo "E2E FAIL: missing graph for ${name}" >&2
    exit 1
  fi
  if [[ "$(cat "${WORKDIR}/${name}.ok.txt")" != "true" ]]; then
    echo "E2E FAIL: expected ${name} plan to be OK" >&2
    exit 1
  fi
done

if [[ "$(cat "${WORKDIR}/report_only.ok.txt")" != "true" ]]; then
  echo "E2E FAIL: report_only plan must be OK (border echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only filterGraph must be empty" >&2
  cat "${WORKDIR}/report_only.graph.txt" >&2
  exit 1
fi
if [[ "$(cat "${WORKDIR}/empty_spec.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_spec plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_spec.graph.txt" ]]; then
  echo "E2E FAIL: empty_spec filterGraph must be empty" >&2
  exit 1
fi
if [[ "$(cat "${WORKDIR}/invalid_spec.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: invalid_spec plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/invalid_spec.graph.txt" ]]; then
  echo "E2E FAIL: invalid_spec filterGraph must be empty" >&2
  exit 1
fi

apply_and_measure() {
  local name="$1"
  local expect_edge_y="$2"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  echo
  echo "=== Apply ${name} ==="
  echo "filter_graph=${graph}"
  if [[ -z "${graph}" ]]; then
    # report_only / empty / invalid: never render a "filled" master.
    cp "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv"
    cp "${WORKDIR}/src.mkv" "${WORKDIR}/${name}.mkv"
    echo "${name}_render_mode=copy_source"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/src.yuv" \
      -filter_complex "${graph}" -map "[vout]" \
      -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
      "${WORKDIR}/${name}.yuv"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/${name}.yuv" \
      -c:v ffv1 -an "${WORKDIR}/${name}.mkv"
    echo "${name}_render_mode=fillborders"
  fi
  if [[ ! -s "${WORKDIR}/${name}.yuv" ]]; then
    echo "E2E FAIL: ${name}.yuv is missing or empty" >&2
    exit 1
  fi

  probe_media "${WORKDIR}/${name}.mkv" "${name}"
  local duration out_w out_h
  duration="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  out_w="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  out_h="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  echo "${name}_duration=${duration}"
  echo "${name}_size=${out_w}x${out_h}"

  local yuv_size
  yuv_size="$(wc -c < "${WORKDIR}/${name}.yuv")"
  echo "${name}_yuv_bytes=${yuv_size}"

  python3 - "${name}" \
    "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv" \
    "${SOURCE_HASH}" "${SOURCE_DURATION}" "${duration}" \
    "${DURATION_S}" "${FRAMES}" "${WIDTH}" "${HEIGHT}" \
    "${out_w}" "${out_h}" "${BORDER}" \
    "${EXPECT_INTERIOR_Y}" "${EXPECT_SOURCE_EDGE_Y}" "${expect_edge_y}" << 'PY'
from pathlib import Path
import hashlib
import sys

(name, src_yuv, out_yuv, source_hash, source_duration, duration,
 expect_duration, expect_frames, width, height, out_w, out_h, border,
 expect_interior_y, source_edge_y, expect_edge_y) = sys.argv[1:]

width, height = int(width), int(height)
out_w, out_h = int(out_w), int(out_h)
expect_frames = int(expect_frames)
border = int(border)
expect_interior_y = int(expect_interior_y)
source_edge_y = int(source_edge_y)
expect_edge_y = int(expect_edge_y)
duration = float(duration)
expect_duration = float(expect_duration)

failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

out_bytes = Path(out_yuv).read_bytes()
src_bytes = Path(src_yuv).read_bytes()
digest = hashlib.sha256(out_bytes).hexdigest()
frame_size = width * height + 2 * ((width // 2) * (height // 2))
frame_count = len(out_bytes) // frame_size if frame_size else 0
print(f"{name}_frames={frame_count}")
print(f"{name}_yuv_sha256={digest}")

expect(out_w == width and out_h == height,
       f"{name} size {out_w}x{out_h} != {width}x{height} (crop is not allowed)")
expect(frame_count == expect_frames,
       f"{name} frame count {frame_count} != {expect_frames}")
expect(abs(duration - expect_duration) <= 0.15,
       f"{name} duration {duration} not within 0.15 of {expect_duration}")
expect(abs(duration - expect_duration) <= 0.0005,
       f"{name} duration {duration} is not {expect_duration} (aim 0.000 s slop)")

copy_names = {"report_only", "empty_spec", "invalid_spec"}
if name in copy_names:
    expect(digest == source_hash,
           f"{name} changed pixels: {digest} != {source_hash}")
    expect(out_bytes == src_bytes, f"{name} yuv bytes differ from source")
    print(f"{name}_pixels_unchanged=1")
    print(f"{name}_sha_equals_source=1")
    print(f"{name}_red_remains_on_edges=1")
else:
    def y_at(buf, frame, x, y):
        return buf[frame * frame_size + y * width + x]

    interior = []
    edges = []
    red_remain = 0
    for y in range(height):
        for x in range(width):
            val = y_at(out_bytes, 0, x, y)
            inside = border <= x < (width - border) and border <= y < (height - border)
            if inside:
                interior.append(val)
            else:
                edges.append(val)
                if val == source_edge_y:
                    red_remain += 1

    interior_min = min(interior)
    interior_max = max(interior)
    interior_mean = sum(interior) / len(interior)
    edge_min = min(edges)
    edge_max = max(edges)
    edge_mean = sum(edges) / len(edges)
    top_edge_y = y_at(out_bytes, 0, width // 2, 0)
    left_edge_y = y_at(out_bytes, 0, 0, height // 2)
    right_edge_y = y_at(out_bytes, 0, width - 1, height // 2)
    bottom_edge_y = y_at(out_bytes, 0, width // 2, height - 1)
    interior_sample_y = y_at(out_bytes, 0, width // 2, height // 2)

    print(f"{name}_interior_range=({border},{border})–({width - border},{height - border})")
    print(f"{name}_interior_y={interior_sample_y}")
    print(f"{name}_interior_y_min={interior_min}")
    print(f"{name}_interior_y_max={interior_max}")
    print(f"{name}_interior_y_mean={interior_mean:.4f}")
    print(f"{name}_top_edge_y={top_edge_y}")
    print(f"{name}_left_edge_y={left_edge_y}")
    print(f"{name}_right_edge_y={right_edge_y}")
    print(f"{name}_bottom_edge_y={bottom_edge_y}")
    print(f"{name}_edge_y_min={edge_min}")
    print(f"{name}_edge_y_max={edge_max}")
    print(f"{name}_edge_y_mean={edge_mean:.4f}")
    print(f"{name}_source_top_edge_y={source_edge_y}")
    print(f"{name}_red_edge_pixels_remaining={red_remain}")

    expect(digest != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(interior_min == expect_interior_y and interior_max == expect_interior_y,
           f"{name} interior Y {interior_min}..{interior_max} != {expect_interior_y}")
    expect(top_edge_y == expect_edge_y,
           f"{name} top-edge Y {top_edge_y} != {expect_edge_y} (source was {source_edge_y})")
    expect(left_edge_y == expect_edge_y and right_edge_y == expect_edge_y
           and bottom_edge_y == expect_edge_y,
           f"{name} side/bottom edge Y not {expect_edge_y}")
    expect(red_remain == 0,
           f"{name} red remains on {red_remain} edge pixels")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_red_remains_on_edges=0")
    print(f"{name}_top_edge_y_was={source_edge_y}")
    print(f"{name}_top_edge_y_now={top_edge_y}")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure fill_smear "${EXPECT_SMEAR_EDGE_Y}"
apply_and_measure fill_mirror "${EXPECT_SMEAR_EDGE_Y}"
apply_and_measure fill_fixed_black "${EXPECT_FIXED_EDGE_Y}"
apply_and_measure report_only "${EXPECT_SOURCE_EDGE_Y}"
apply_and_measure empty_spec "${EXPECT_SOURCE_EDGE_Y}"
apply_and_measure invalid_spec "${EXPECT_SOURCE_EDGE_Y}"

echo
echo "=== report_only / empty_spec / invalid_spec must not look like a fill ==="
echo "report_only_filter_graph_empty=1"
echo "empty_spec_filter_graph_empty=1"
echo "invalid_spec_filter_graph_empty=1"
echo "report_only_sha_equals_source=1"
echo "empty_spec_sha_equals_source=1"
echo "invalid_spec_sha_equals_source=1"

echo
echo "E2E OK"
