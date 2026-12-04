#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 uniform-gray board (RGB 64)
# with an opaque 40x24 red logo at (20,20). Run the Increment 31.02
# DeliveryDelogoPlanner, apply planned `delogo` graphs with real
# FFmpeg 7.1.5, and verify:
#   - after delogo, the applied-rectangle interior is no longer the
#     logo color and is inpainted toward the background
#   - pixels outside the applied rectangle match the source
#     (max RGB Δ = 0)
#   - duration stays 2.000 s, frame count stays 48, size stays
#     320x180
#   - delogo_padded_2 / delogo_padded_4 emit larger rectangles
#     (expansion then clamp)
#   - report_only / empty / invalid specs never render a "delogo'd"
#     master; report_only and empty/invalid pixel SHA equal source
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_delogo_e2e.XXXXXX)"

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
BG_R=64
BG_G=64
BG_B=64
LOGO_R=255
LOGO_G=0
LOGO_B=0
LOGO_X=20
LOGO_Y=20
LOGO_W=40
LOGO_H=24

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} ${FPS} fps ${DURATION_S}s gray board with red logo ==="
# lavfi color+overlay, then lossless ffv1, then raw yuv420p / rgb24.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x404040:s=${WIDTH}x${HEIGHT}:r=${FPS}:d=${DURATION_S}" \
  -f lavfi -i "color=c=0xFF0000:s=${LOGO_W}x${LOGO_H}:r=${FPS}:d=${DURATION_S}" \
  -filter_complex "[0:v][1:v]overlay=${LOGO_X}:${LOGO_Y},format=yuv420p" \
  -frames:v "${FRAMES}" -c:v ffv1 -an "${WORKDIR}/src.mkv"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src.mkv" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p "${WORKDIR}/src.yuv"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src.mkv" \
  -frames:v 1 -f rawvideo -pix_fmt rgb24 "${WORKDIR}/src.rgb"

if [[ ! -s "${WORKDIR}/src.mkv" || ! -s "${WORKDIR}/src.yuv" || ! -s "${WORKDIR}/src.rgb" ]]; then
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

python3 - "${WORKDIR}/src.rgb" "${WIDTH}" "${HEIGHT}" \
  "${LOGO_X}" "${LOGO_Y}" "${LOGO_W}" "${LOGO_H}" \
  "${BG_R}" "${BG_G}" "${BG_B}" "${LOGO_R}" "${LOGO_G}" "${LOGO_B}" << 'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
w, h = int(sys.argv[2]), int(sys.argv[3])
x, y, rw, rh = map(int, sys.argv[4:8])
bg = tuple(int(v) for v in sys.argv[8:11])
logo = tuple(int(v) for v in sys.argv[11:14])
data = path.read_bytes()
if len(data) != w * h * 3:
    print(f"E2E FAIL: unexpected source rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)

def pix(px, py):
    i = (py * w + px) * 3
    return data[i], data[i + 1], data[i + 2]

# After yuv420p, lavfi red 0xFF0000 typically lands at (253,0,0)
# rather than (255,0,0). Accept a uniform red-like logo and a
# uniform background near the declared gray.
interior = []
exterior = []
for py in range(h):
    for px in range(w):
        rgb = pix(px, py)
        inside = x <= px < x + rw and y <= py < y + rh
        (interior if inside else exterior).append(rgb)
if len(set(interior)) != 1:
    print(f"E2E FAIL: source logo interior is not uniform: {set(interior)}", file=sys.stderr)
    sys.exit(1)
if len(set(exterior)) != 1:
    print(f"E2E FAIL: source exterior is not uniform: {set(exterior)}", file=sys.stderr)
    sys.exit(1)
actual_logo = interior[0]
actual_bg = exterior[0]
if actual_logo[0] < 240 or actual_logo[1] > 2 or actual_logo[2] > 2:
    print(f"E2E FAIL: source logo {actual_logo} is not an opaque red block", file=sys.stderr)
    sys.exit(1)
if max(abs(actual_bg[i] - bg[i]) for i in range(3)) > 2:
    print(f"E2E FAIL: source background {actual_bg} is not near {bg}", file=sys.stderr)
    sys.exit(1)
print("source_logo_present=1")
print(f"source_logo_rect={x},{y},{rw},{rh}")
print(f"source_bg_rgb={actual_bg[0]},{actual_bg[1]},{actual_bg[2]}")
print(f"source_logo_rgb={actual_logo[0]},{actual_logo[1]},{actual_logo[2]}")
print(f"source_declared_logo_rgb={logo[0]},{logo[1]},{logo[2]}")
PY

echo
echo "=== Compile delivery delogo plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_delogo.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_delogo.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryDelogoPlanner();

  void writePlan(String name, DeliveryDelogoPlan plan) {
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
                'x': applied.x,
                'y': applied.y,
                'w': applied.w,
                'h': applied.h,
                'sourceX': applied.sourceRect.x,
                'sourceY': applied.sourceRect.y,
                'sourceW': applied.sourceRect.w,
                'sourceH': applied.sourceRect.h,
                'padPx': applied.padPx,
                'padded': applied.padded,
                'clamped': applied.clamped,
                'fromPresetDefaults': applied.fromPresetDefaults,
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'delogoFilter': applied.delogoFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'rect=${applied == null ? "none" : "${applied.x},${applied.y},${applied.w},${applied.h}"}',
    );
  }

  DeliveryDelogoRequest req({
    required String presetId,
    int? x = 20,
    int? y = 20,
    int? w = 40,
    int? h = 24,
  }) {
    return DeliveryDelogoRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      x: x,
      y: y,
      w: w,
      h: h,
    );
  }

  writePlan('delogo_exact', planner.plan(req(presetId: 'delogo_exact')));
  writePlan('delogo_padded_2', planner.plan(req(presetId: 'delogo_padded_2')));
  writePlan('delogo_padded_4', planner.plan(req(presetId: 'delogo_padded_4')));
  writePlan('report_only', planner.plan(req(presetId: 'report_only')));

  final empty = planner.plan(
    req(presetId: 'report_only', x: null, y: null, w: null, h: null),
  );
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing delogo spec must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientDelogoIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientDelogoSpec',
    );
    exit(1);
  }

  final invalid = planner.plan(req(presetId: 'delogo_exact', x: -1));
  writePlan('invalid_spec', invalid);
  if (invalid.ok || invalid.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: invalid delogo spec must not produce an OK graph',
    );
    exit(1);
  }
  if (invalid.insufficientDelogoIssue == null) {
    stderr.writeln(
      'E2E FAIL: invalid spec must return insufficientDelogoSpec',
    );
    exit(1);
  }
  if (invalid.filterGraph.contains('x=-1') ||
      invalid.filterGraph.contains('delogo')) {
    stderr.writeln(
      'E2E FAIL: invalid spec must not hand FFmpeg x=-1 or delogo',
    );
    exit(1);
  }

  // Fixture-default exact graph must match the explicit fixture rect.
  final fixture = planner.plan(
    req(presetId: 'delogo_exact', x: null, y: null, w: null, h: null),
  );
  writePlan('delogo_exact_fixture', fixture);

  const expected = <String, String>{
    'delogo_exact':
        '[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]',
    'delogo_padded_2':
        '[0:v]delogo=x=18:y=18:w=44:h=28,format=yuv420p[vout]',
    'delogo_padded_4':
        '[0:v]delogo=x=16:y=16:w=48:h=32,format=yuv420p[vout]',
    'delogo_exact_fixture':
        '[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]',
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
      'show=1',
      'enable=',
      'cover_rect',
      'boxblur',
      'geq=',
      'drawbox',
      'fillborders',
      'privacyblur',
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
  "${WORKDIR}/compile_delivery_delogo.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in delogo_exact delogo_padded_2 delogo_padded_4; do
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
  echo "E2E FAIL: report_only plan must be OK (rectangle echo)" >&2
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

echo
echo "=== Padded graphs expand the applied rectangle ==="
python3 - \
  "${WORKDIR}/delogo_exact.applied.json" \
  "${WORKDIR}/delogo_padded_2.applied.json" \
  "${WORKDIR}/delogo_padded_4.applied.json" << 'PY'
import json
import sys

exact, p2, p4 = (json.loads(open(p, encoding="utf-8").read())["applied"] for p in sys.argv[1:])
print(f"exact_applied={exact['x']},{exact['y']},{exact['w']},{exact['h']}")
print(f"padded_2_applied={p2['x']},{p2['y']},{p2['w']},{p2['h']}")
print(f"padded_4_applied={p4['x']},{p4['y']},{p4['w']},{p4['h']}")
assert exact["w"] == 40 and exact["h"] == 24 and exact["x"] == 20
assert p2["x"] == 18 and p2["y"] == 18 and p2["w"] == 44 and p2["h"] == 28
assert p4["x"] == 16 and p4["y"] == 16 and p4["w"] == 48 and p4["h"] == 32
assert p2["w"] > exact["w"] and p2["h"] > exact["h"]
assert p4["w"] > p2["w"] and p4["h"] > p2["h"]
print("padded_expansion_order=exact<padded_2<padded_4")
print("padded_expansion_pass=1")
PY

apply_and_measure() {
  local name="$1"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  echo
  echo "=== Apply ${name} ==="
  echo "filter_graph=${graph}"
  if [[ -z "${graph}" ]]; then
    # report_only / empty / invalid: never render a "delogo'd" master.
    cp "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv"
    cp "${WORKDIR}/src.mkv" "${WORKDIR}/${name}.mkv"
    cp "${WORKDIR}/src.rgb" "${WORKDIR}/${name}.rgb"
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
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/${name}.yuv" -frames:v 1 \
      -f rawvideo -pix_fmt rgb24 "${WORKDIR}/${name}.rgb"
    echo "${name}_render_mode=delogo"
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
    "${WORKDIR}/src.rgb" "${WORKDIR}/${name}.rgb" \
    "${WORKDIR}/${name}.applied.json" \
    "${SOURCE_HASH}" "${SOURCE_DURATION}" "${duration}" \
    "${DURATION_S}" "${FRAMES}" "${WIDTH}" "${HEIGHT}" \
    "${out_w}" "${out_h}" \
    "${LOGO_R}" "${LOGO_G}" "${LOGO_B}" \
    "${BG_R}" "${BG_G}" "${BG_B}" \
    "${LOGO_X}" "${LOGO_Y}" "${LOGO_W}" "${LOGO_H}" << 'PY'
from pathlib import Path
import hashlib
import json
import sys

(name, src_yuv, out_yuv, src_rgb, out_rgb, applied_path,
 source_hash, source_duration, duration, expect_duration, expect_frames,
 width, height, out_w, out_h, logo_r, logo_g, logo_b, bg_r, bg_g, bg_b,
 logo_x, logo_y, logo_w, logo_h) = sys.argv[1:]

width, height = int(width), int(height)
out_w, out_h = int(out_w), int(out_h)
expect_frames = int(expect_frames)
duration = float(duration)
expect_duration = float(expect_duration)
source_duration = float(source_duration)
declared_logo = (int(logo_r), int(logo_g), int(logo_b))
declared_bg = (int(bg_r), int(bg_g), int(bg_b))
logo_rect = tuple(int(v) for v in (logo_x, logo_y, logo_w, logo_h))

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
print(f"{name}_yuv_sha256_value={digest}")

expect(out_w == width and out_h == height,
       f"{name} size {out_w}x{out_h} != {width}x{height}")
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
    print(f"{name}_logo_color_remains=1")
else:
    applied = json.loads(Path(applied_path).read_text(encoding="utf-8"))["applied"]
    ax, ay, aw, ah = applied["x"], applied["y"], applied["w"], applied["h"]
    rgb = Path(out_rgb).read_bytes()
    src = Path(src_rgb).read_bytes()
    expect(len(rgb) == width * height * 3, f"{name} unexpected rgb size {len(rgb)}")

    def pix(buf, px, py):
        i = (py * width + px) * 3
        return buf[i], buf[i + 1], buf[i + 2]

    lx, ly, lw, lh = logo_rect
    logo = pix(src, lx + lw // 2, ly + lh // 2)
    bg = pix(src, 0, 0)
    print(f"{name}_source_logo_rgb={logo[0]},{logo[1]},{logo[2]}")
    print(f"{name}_source_bg_rgb={bg[0]},{bg[1]},{bg[2]}")
    print(f"{name}_declared_logo_rgb={declared_logo[0]},{declared_logo[1]},{declared_logo[2]}")
    print(f"{name}_declared_bg_rgb={declared_bg[0]},{declared_bg[1]},{declared_bg[2]}")

    interior = []
    logo_remain = 0
    max_ext = 0
    ext_changed = 0
    for py in range(height):
        for px in range(width):
            outp = pix(rgb, px, py)
            srcp = pix(src, px, py)
            inside = ax <= px < ax + aw and ay <= py < ay + ah
            if inside:
                interior.append(outp)
                if outp == logo:
                    logo_remain += 1
            else:
                delta = max(abs(outp[i] - srcp[i]) for i in range(3))
                if delta > max_ext:
                    max_ext = delta
                if delta != 0:
                    ext_changed += 1

    n = len(interior)
    mean = tuple(sum(p[i] for p in interior) / n for i in range(3)) if n else (0, 0, 0)
    print(f"{name}_applied_rect={ax},{ay},{aw},{ah}")
    print(f"{name}_interior_pixels={n}")
    print(f"{name}_interior_mean_rgb={mean[0]:.4f},{mean[1]:.4f},{mean[2]:.4f}")
    print(f"{name}_interior_logo_pixels_remaining={logo_remain}")
    print(f"{name}_exterior_max_delta={max_ext}")
    print(f"{name}_exterior_changed_pixels={ext_changed}")

    expect(digest != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(logo_remain == 0,
           f"{name} logo color remains in {logo_remain} interior pixels")
    expect(max_ext == 0,
           f"{name} exterior pixels changed: max Δ={max_ext} count={ext_changed}")
    # Inpaint should move the interior toward the gray background, not stay red.
    expect(abs(mean[0] - bg[0]) <= 8 and abs(mean[1] - bg[1]) <= 8 and abs(mean[2] - bg[2]) <= 8,
           f"{name} interior mean {mean} not near background {bg}")
    expect(mean[0] < 128 and mean[1] > 32 and mean[2] > 32,
           f"{name} interior mean {mean} still looks like a red logo")
    # Logo-rect interior (even for padded presets) must be cleaned.
    lx, ly, lw, lh = logo_rect
    logo_remain_src = 0
    logo_pts = []
    for py in range(ly, ly + lh):
        for px in range(lx, lx + lw):
            outp = pix(rgb, px, py)
            logo_pts.append(outp)
            if outp == logo:
                logo_remain_src += 1
    logo_mean = tuple(sum(p[i] for p in logo_pts) / len(logo_pts) for i in range(3))
    print(f"{name}_logo_rect_mean_rgb={logo_mean[0]:.4f},{logo_mean[1]:.4f},{logo_mean[2]:.4f}")
    print(f"{name}_logo_rect_logo_pixels_remaining={logo_remain_src}")
    expect(logo_remain_src == 0, f"{name} original logo rect still has logo color")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_logo_color_remains=0")
    print(f"{name}_exterior_max_delta_is_zero={int(max_ext == 0)}")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure delogo_exact
apply_and_measure delogo_padded_2
apply_and_measure delogo_padded_4
apply_and_measure report_only
apply_and_measure empty_spec
apply_and_measure invalid_spec

echo
echo "=== report_only / empty_spec / invalid_spec must not look like a delogo ==="
echo "report_only_filter_graph_empty=1"
echo "empty_spec_filter_graph_empty=1"
echo "invalid_spec_filter_graph_empty=1"
echo "report_only_sha_equals_source=1"
echo "empty_spec_sha_equals_source=1"
echo "invalid_spec_sha_equals_source=1"

echo
echo "E2E OK"
