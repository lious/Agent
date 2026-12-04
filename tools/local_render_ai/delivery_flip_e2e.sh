#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 640x360 plate with an asymmetric L-shaped
# marker (red horizontal arm + green vertical arm in the top-left).
# Run the Increment 29.02 DeliveryFlipPlanner, apply planned hflip /
# vflip graphs with real FFmpeg 7.1.5, and verify:
#   - hflip swaps left/right markers, size stays 640x360, and the
#     result is not a 180° rotation
#   - vflip swaps top/bottom markers, size stays 640x360, and the
#     result is not a 180° rotation
#   - mirror_both (locked hflip,vflip) places the marker on the
#     opposite diagonal, size stays 640x360; the graph is a flip
#     chain, not transpose clock,clock
#   - report_only / empty flip never render a "flipped" master
# Does NOT invent selfie-mirror detection or feed EXIF / host
# autorotate results into the planner. Temporary files are cleaned
# up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_flip_e2e.XXXXXX)"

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

echo
echo "=== Synthesize L-marker 640x360 source (NO EXIF / auto-orient) ==="
# Background #203050 with a top-left L:
#   red 160x40 arm at (0,0), green 40x160 arm at (0,0).
# Arms are length- and color-asymmetric so a pure mirror can be
# distinguished from a 180° rotation.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x203050:s=640x360:r=30:d=8" \
  -f lavfi -i "color=c=0xE02020:s=160x40:r=30:d=8" \
  -f lavfi -i "color=c=0x20E040:s=40x160:r=30:d=8" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=8" \
  -filter_complex "[0:v][2:v]overlay=0:0[tmp];[tmp][1:v]overlay=0:0,format=yuv420p[v]" \
  -map "[v]" -map 3:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  -movflags +faststart \
  "${WORKDIR}/src_l_marker.mp4"

# Explicitly do not copy or invent rotation / mirror metadata.
"${FFPROBE_BIN}" -v error -show_entries format_tags:stream_tags \
  -of default=nw=1 "${WORKDIR}/src_l_marker.mp4" \
  > "${WORKDIR}/src_tags.txt" || true
if grep -qiE 'rotate|orientation|mirror' "${WORKDIR}/src_tags.txt"; then
  echo "E2E FAIL: source unexpectedly carries rotation/orientation/mirror tags" >&2
  cat "${WORKDIR}/src_tags.txt" >&2
  exit 1
fi

if [[ ! -s "${WORKDIR}/src_l_marker.mp4" ]]; then
  echo "E2E FAIL: src_l_marker.mp4 is missing or empty" >&2
  exit 1
fi

echo
echo "=== Compile delivery flip plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_flip.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_flip.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryFlipPlanner();

  void writePlan(String name, DeliveryFlipPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt')
        .writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json')
        .writeAsStringSync(plan.toCanonicalJsonString());
    final applied = plan.appliedFlip;
    File('${outDir.path}/$name.applied.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'ok': plan.ok,
        'preset': plan.preset.id,
        'filterNames': plan.filterNames,
        'issueCodes': [for (final issue in plan.issues) issue.code.id],
        'applied': applied == null
            ? null
            : {
                'kind': applied.kind.id,
                'hflip': applied.hflip,
                'vflip': applied.vflip,
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'swapsDimensions': applied.swapsDimensions,
                'flipFilter': applied.flipFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'size=${applied == null ? "none" : "${applied.outputWidth}x${applied.outputHeight}"}',
    );
  }

  writePlan(
    'mirror_horizontal',
    planner.plan(
      DeliveryFlipRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'mirror_horizontal',
      ),
    ),
  );

  writePlan(
    'mirror_vertical',
    planner.plan(
      DeliveryFlipRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'mirror_vertical',
      ),
    ),
  );

  writePlan(
    'mirror_both',
    planner.plan(
      DeliveryFlipRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'mirror_both',
      ),
    ),
  );

  writePlan(
    'report_only',
    planner.plan(
      DeliveryFlipRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'report_only',
        flipId: 'horizontal',
      ),
    ),
  );

  final empty = planner.plan(
    DeliveryFlipRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: 'report_only',
    ),
  );
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing flip must not produce an OK flip graph',
    );
    exit(1);
  }
  if (empty.insufficientFlipIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientFlipSpec',
    );
    exit(1);
  }

  for (final name in [
    'mirror_horizontal',
    'mirror_vertical',
    'mirror_both',
    'report_only',
    'empty_spec',
  ]) {
    final graph = File('${outDir.path}/$name.graph.txt').readAsStringSync();
    final lower = graph.toLowerCase();
    for (final banned in [
      'transpose',
      'rotate=',
      'crop=',
      'cropdetect',
      'scale=',
      'pad=',
      'exif',
      'enable=',
      'passthrough',
      'social_fit',
      'letterbox_crop',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan $name filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
  }

  final bothGraph =
      File('${outDir.path}/mirror_both.graph.txt').readAsStringSync();
  if (bothGraph != '[0:v]hflip,vflip,format=yuv420p[vout]') {
    stderr.writeln(
      'E2E FAIL: mirror_both must lock hflip,vflip,format=yuv420p, '
      'got: $bothGraph',
    );
    exit(1);
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_flip.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in mirror_horizontal mirror_vertical mirror_both; do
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
  echo "E2E FAIL: report_only plan must be OK (flip echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only must not emit a filter graph" >&2
  exit 1
fi
echo "report_only OK with empty filter graph (summary echoed, not rendered as flipped)"

if [[ "$(cat "${WORKDIR}/empty_spec.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_spec plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_spec.graph.txt" ]]; then
  echo "E2E FAIL: empty_spec must not emit a filter graph" >&2
  exit 1
fi
echo "empty_spec rejected with insufficientFlipSpec (no pass-through graph)"

echo
echo "=== Render planned flip graphs with real FFmpeg ==="
render_plan() {
  local name="$1"
  local src="$2"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${src}" \
    -filter_complex "${graph}" \
    -map "[vout]" -map 0:a \
    -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
    -c:a copy \
    "${WORKDIR}/out_${name}.mp4"
  if [[ ! -s "${WORKDIR}/out_${name}.mp4" ]]; then
    echo "E2E FAIL: out_${name}.mp4 is missing or empty" >&2
    exit 1
  fi
  echo "rendered out_${name}.mp4 from $(basename "${src}")"
}

render_plan "mirror_horizontal" "${WORKDIR}/src_l_marker.mp4"
render_plan "mirror_vertical" "${WORKDIR}/src_l_marker.mp4"
render_plan "mirror_both" "${WORKDIR}/src_l_marker.mp4"

# Reference 180° rotation (transpose clock,clock) to prove hflip / vflip
# are mirrors, not this 180° substitute. Not produced by the planner.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_l_marker.mp4" \
  -filter_complex "[0:v]transpose=dir=clock,transpose=dir=clock,format=yuv420p[vout]" \
  -map "[vout]" -map 0:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a copy \
  "${WORKDIR}/ref_rotate_180.mp4"
if [[ ! -s "${WORKDIR}/ref_rotate_180.mp4" ]]; then
  echo "E2E FAIL: ref_rotate_180.mp4 is missing or empty" >&2
  exit 1
fi
echo "rendered reference 180° (transpose clock,clock) for contrast only"

echo "report_only was not rendered as a flipped deliverable (empty graph)"
echo "empty_spec was not rendered (rejected plan has no graph)"

extract_frame() {
  local input="$1"
  local ts="$2"
  local output="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${input}" -ss "${ts}" -frames:v 1 -an -c:v png \
    "${output}"
  if [[ ! -s "${output}" ]]; then
    echo "E2E FAIL: missing frame ${output}" >&2
    exit 1
  fi
}

echo
echo "=== Extract frames for marker-azimuth checks ==="
mkdir -p "${WORKDIR}/frames"
extract_frame "${WORKDIR}/src_l_marker.mp4" 4.00 \
  "${WORKDIR}/frames/src_t4.png"
extract_frame "${WORKDIR}/out_mirror_horizontal.mp4" 4.00 \
  "${WORKDIR}/frames/out_hflip_t4.png"
extract_frame "${WORKDIR}/out_mirror_vertical.mp4" 4.00 \
  "${WORKDIR}/frames/out_vflip_t4.png"
extract_frame "${WORKDIR}/out_mirror_both.mp4" 4.00 \
  "${WORKDIR}/frames/out_both_t4.png"
extract_frame "${WORKDIR}/ref_rotate_180.mp4" 4.00 \
  "${WORKDIR}/frames/ref_180_t4.png"

echo
echo "=== Measure size, duration, frames, A/V offset, and marker azimuth ==="
export E2E_WORKDIR="${WORKDIR}"
export E2E_FFPROBE="${FFPROBE_BIN}"
python3 << 'PY'
import json
import os
import subprocess
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    raise SystemExit("E2E FAIL: Python PIL (Pillow) is required")

work = Path(os.environ["E2E_WORKDIR"])
ffprobe = os.environ["E2E_FFPROBE"]
limit = 0.15


def load(path: Path) -> Image.Image:
    if not path.is_file() or path.stat().st_size <= 0:
        raise SystemExit(f"E2E FAIL: missing image {path}")
    return Image.open(path).convert("RGB")


def mean_rgb(im: Image.Image, x: int, y: int, size: int = 10) -> tuple[float, float, float]:
    box = (x, y, x + size, y + size)
    if box[0] < 0 or box[1] < 0 or box[2] > im.size[0] or box[3] > im.size[1]:
        raise SystemExit(f"E2E FAIL: ROI {box} outside {im.size}")
    pixels = list(im.crop(box).getdata())
    n = len(pixels)
    r = sum(p[0] for p in pixels) / n
    g = sum(p[1] for p in pixels) / n
    b = sum(p[2] for p in pixels) / n
    return (r, g, b)


def is_red(rgb, label: str) -> None:
    r, g, b = rgb
    if not (r > 160 and r > g + 40 and r > b + 40):
        raise SystemExit(f"E2E FAIL: {label} not red: RGB=({r:.1f},{g:.1f},{b:.1f})")


def is_green(rgb, label: str) -> None:
    r, g, b = rgb
    if not (g > 160 and g > r + 40 and g > b + 40):
        raise SystemExit(f"E2E FAIL: {label} not green: RGB=({r:.1f},{g:.1f},{b:.1f})")


def is_bg(rgb, label: str) -> None:
    r, g, b = rgb
    # Source background is #203050 (dark blue-ish). After yuv420 it
    # stays dark and not dominated by the marker red/green.
    if r > 80 or g > 100 or (r > g + 20 and r > b):
        raise SystemExit(
            f"E2E FAIL: {label} does not look like the plate background: "
            f"RGB=({r:.1f},{g:.1f},{b:.1f})"
        )


def probe(path: Path) -> dict:
    cmd = [
        ffprobe,
        "-v",
        "error",
        "-show_entries",
        "stream=codec_type,width,height,nb_frames,duration,start_time:format=duration",
        "-of",
        "json",
        str(path),
    ]
    raw = subprocess.check_output(cmd, text=True)
    data = json.loads(raw)
    streams = data.get("streams", [])
    v = next(s for s in streams if s.get("codec_type") == "video")
    a = next((s for s in streams if s.get("codec_type") == "audio"), None)
    fmt = data.get("format", {})
    v_dur = float(v.get("duration") or fmt.get("duration") or 0)
    a_dur = float((a or {}).get("duration") or fmt.get("duration") or v_dur)
    v_start = float(v.get("start_time") or 0)
    a_start = float((a or {}).get("start_time") or 0)
    nb = v.get("nb_frames")
    frames = int(nb) if nb not in (None, "N/A") else None
    return {
        "width": int(v["width"]),
        "height": int(v["height"]),
        "v_duration": v_dur,
        "a_duration": a_dur,
        "frames": frames,
        "av_offset": abs(a_start - v_start),
        "duration_slop": abs(v_dur - 8.0),
    }


def check_size(name: str, path: Path, w: int, h: int) -> dict:
    info = probe(path)
    if info["width"] != w or info["height"] != h:
        raise SystemExit(
            f"E2E FAIL: {name} size {info['width']}x{info['height']} "
            f"!= expected {w}x{h}"
        )
    if info["duration_slop"] > limit:
        raise SystemExit(
            f"E2E FAIL: {name} duration {info['v_duration']} off by "
            f"{info['duration_slop']} > {limit}"
        )
    if info["frames"] not in (None, 240):
        raise SystemExit(
            f"E2E FAIL: {name} frames {info['frames']} != 240"
        )
    if info["av_offset"] > limit:
        raise SystemExit(
            f"E2E FAIL: {name} A/V offset {info['av_offset']} > {limit}"
        )
    print(
        f"{name}: {info['width']}x{info['height']} "
        f"dur={info['v_duration']:.3f}s frames={info['frames']} "
        f"av_offset={info['av_offset']:.3f}s "
        f"duration_slop={info['duration_slop']:.3f}s"
    )
    return info


src_info = check_size("src_l_marker", work / "src_l_marker.mp4", 640, 360)
hflip = check_size(
    "out_mirror_horizontal",
    work / "out_mirror_horizontal.mp4",
    640,
    360,
)
vflip = check_size(
    "out_mirror_vertical",
    work / "out_mirror_vertical.mp4",
    640,
    360,
)
both = check_size(
    "out_mirror_both",
    work / "out_mirror_both.mp4",
    640,
    360,
)
ref180 = check_size(
    "ref_rotate_180",
    work / "ref_rotate_180.mp4",
    640,
    360,
)
print("sizes OK (all flips keep 640x360; no width/height swap)")

src = load(work / "frames/src_t4.png")
if src.size != (640, 360):
    raise SystemExit(f"E2E FAIL: source frame size {src.size}")

# Non-overlap sample points on the source L.
# red-only (80, 20); green-only (20, 80); background (320, 180).
src_red = mean_rgb(src, 80, 20)
src_green = mean_rgb(src, 20, 80)
src_bg = mean_rgb(src, 320, 180)
print(f"source red(80,20) RGB=({src_red[0]:.1f},{src_red[1]:.1f},{src_red[2]:.1f})")
print(f"source green(20,80) RGB=({src_green[0]:.1f},{src_green[1]:.1f},{src_green[2]:.1f})")
print(f"source bg(320,180) RGB=({src_bg[0]:.1f},{src_bg[1]:.1f},{src_bg[2]:.1f})")
is_red(src_red, "source red arm")
is_green(src_green, "source green arm")
is_bg(src_bg, "source background")

# 180° reference: (x,y) -> (w-1-x, h-1-y)
# red (80,20) -> (559,339); green (20,80) -> (619,279)
out_180 = load(work / "frames/ref_180_t4.png")
if out_180.size != (640, 360):
    raise SystemExit(f"E2E FAIL: 180 reference frame size {out_180.size}")
rot_red = mean_rgb(out_180, 559, 339)
rot_green = mean_rgb(out_180, 619, 279)
rot_bg = mean_rgb(out_180, 319, 179)
print(
    f"180 ref red@(559,339) RGB=({rot_red[0]:.1f},{rot_red[1]:.1f},{rot_red[2]:.1f})"
)
print(
    f"180 ref green@(619,279) RGB=({rot_green[0]:.1f},{rot_green[1]:.1f},{rot_green[2]:.1f})"
)
is_red(rot_red, "180° reference red arm")
is_green(rot_green, "180° reference green arm")
is_bg(rot_bg, "180° reference background")

# hflip: (x,y) -> (w-1-x, y), size stays 640x360
# red (80,20) -> (559,20); green (20,80) -> (619,80)
# These are NOT the 180° locations (559,339) / (619,279).
out_h = load(work / "frames/out_hflip_t4.png")
if out_h.size != (640, 360):
    raise SystemExit(f"E2E FAIL: hflip frame size {out_h.size}")
h_red = mean_rgb(out_h, 559, 20)
h_green = mean_rgb(out_h, 619, 80)
h_bg = mean_rgb(out_h, 319, 179)
h_at_180_red = mean_rgb(out_h, 559, 339)
h_at_180_green = mean_rgb(out_h, 619, 279)
print(
    f"hflip red@(559,20) RGB=({h_red[0]:.1f},{h_red[1]:.1f},{h_red[2]:.1f})"
)
print(
    f"hflip green@(619,80) RGB=({h_green[0]:.1f},{h_green[1]:.1f},{h_green[2]:.1f})"
)
print(
    f"hflip at 180-red@(559,339) RGB=({h_at_180_red[0]:.1f},{h_at_180_red[1]:.1f},{h_at_180_red[2]:.1f})"
)
print(
    f"hflip at 180-green@(619,279) RGB=({h_at_180_green[0]:.1f},{h_at_180_green[1]:.1f},{h_at_180_green[2]:.1f})"
)
is_red(h_red, "hflip red arm")
is_green(h_green, "hflip green arm")
is_bg(h_bg, "hflip background")
is_bg(h_at_180_red, "hflip at 180° red location (must stay background)")
is_bg(h_at_180_green, "hflip at 180° green location (must stay background)")
print("hflip marker azimuth OK (left/right swapped, not 180° rotation, size unchanged)")

# vflip: (x,y) -> (x, h-1-y), size stays 640x360
# red (80,20) -> (80,339); green (20,80) -> (20,279)
out_v = load(work / "frames/out_vflip_t4.png")
if out_v.size != (640, 360):
    raise SystemExit(f"E2E FAIL: vflip frame size {out_v.size}")
v_red = mean_rgb(out_v, 80, 339)
v_green = mean_rgb(out_v, 20, 279)
v_bg = mean_rgb(out_v, 319, 179)
v_at_180_red = mean_rgb(out_v, 559, 339)
v_at_180_green = mean_rgb(out_v, 619, 279)
print(
    f"vflip red@(80,339) RGB=({v_red[0]:.1f},{v_red[1]:.1f},{v_red[2]:.1f})"
)
print(
    f"vflip green@(20,279) RGB=({v_green[0]:.1f},{v_green[1]:.1f},{v_green[2]:.1f})"
)
print(
    f"vflip at 180-red@(559,339) RGB=({v_at_180_red[0]:.1f},{v_at_180_red[1]:.1f},{v_at_180_red[2]:.1f})"
)
print(
    f"vflip at 180-green@(619,279) RGB=({v_at_180_green[0]:.1f},{v_at_180_green[1]:.1f},{v_at_180_green[2]:.1f})"
)
is_red(v_red, "vflip red arm")
is_green(v_green, "vflip green arm")
is_bg(v_bg, "vflip background")
is_bg(v_at_180_red, "vflip at 180° red location (must stay background)")
is_bg(v_at_180_green, "vflip at 180° green location (must stay background)")
print("vflip marker azimuth OK (top/bottom swapped, not 180° rotation, size unchanged)")

# both (hflip then vflip): (x,y) -> (w-1-x, h-1-y), size stays 640x360
# Point mapping coincides with 180° rotation; the proof that this is
# still a flip (not a transpose 180) is the locked hflip,vflip graph
# plus the single-axis cases above, which a 180° substitute cannot
# satisfy. Also confirm the L lands on the opposite diagonal.
out_b = load(work / "frames/out_both_t4.png")
if out_b.size != (640, 360):
    raise SystemExit(f"E2E FAIL: both frame size {out_b.size}")
b_red = mean_rgb(out_b, 559, 339)
b_green = mean_rgb(out_b, 619, 279)
b_bg = mean_rgb(out_b, 319, 179)
# Single-axis locations must NOT hold the marker after both-axes flip.
b_at_h_red = mean_rgb(out_b, 559, 20)
b_at_v_red = mean_rgb(out_b, 80, 339)
print(
    f"both red@(559,339) RGB=({b_red[0]:.1f},{b_red[1]:.1f},{b_red[2]:.1f})"
)
print(
    f"both green@(619,279) RGB=({b_green[0]:.1f},{b_green[1]:.1f},{b_green[2]:.1f})"
)
print(
    f"both at hflip-red@(559,20) RGB=({b_at_h_red[0]:.1f},{b_at_h_red[1]:.1f},{b_at_h_red[2]:.1f})"
)
print(
    f"both at vflip-red@(80,339) RGB=({b_at_v_red[0]:.1f},{b_at_v_red[1]:.1f},{b_at_v_red[2]:.1f})"
)
is_red(b_red, "mirror_both red arm")
is_green(b_green, "mirror_both green arm")
is_bg(b_bg, "mirror_both background")
is_bg(b_at_h_red, "mirror_both at hflip-only red location")
is_bg(b_at_v_red, "mirror_both at vflip-only red location")
print("mirror_both marker azimuth OK (opposite diagonal, size unchanged)")

# Confirm hflip / vflip frames differ from the 180° reference at the
# asymmetric L sample points (length/color asymmetry).
if out_h.size != out_180.size or out_v.size != out_180.size:
    raise SystemExit("E2E FAIL: flip/180 size mismatch unexpected")

def pixels_differ(a: Image.Image, b: Image.Image, label: str) -> None:
    pa = list(a.getdata())
    pb = list(b.getdata())
    changed = sum(1 for x, y in zip(pa, pb) if x != y)
    if changed == 0:
        raise SystemExit(f"E2E FAIL: {label} is identical to the 180° reference")
    print(f"{label} differs from 180° reference at {changed} pixels")

pixels_differ(out_h, out_180, "hflip")
pixels_differ(out_v, out_180, "vflip")
print("asymmetric L proves hflip/vflip are mirrors, not 180° rotation")

report = json.loads((work / "report_only.applied.json").read_text())
if report["filterGraph"]:
    raise SystemExit("E2E FAIL: report_only filterGraph not empty")
if not report["ok"]:
    raise SystemExit("E2E FAIL: report_only should be ok")
applied = report["applied"]
if applied["outputWidth"] != 640 or applied["outputHeight"] != 360:
    raise SystemExit(f"E2E FAIL: report_only geometry {applied}")
if applied["swapsDimensions"]:
    raise SystemExit("E2E FAIL: report_only must not swap dimensions")
if applied["kind"] != "horizontal":
    raise SystemExit(f"E2E FAIL: report_only kind {applied['kind']}")
print(
    "report_only echoed flip "
    f"{applied['kind']} {applied['outputWidth']}x{applied['outputHeight']} "
    "with empty filter graph"
)

empty = json.loads((work / "empty_spec.applied.json").read_text())
if empty["ok"] or empty["filterGraph"]:
    raise SystemExit("E2E FAIL: empty_spec must be rejected with empty graph")
if "insufficientFlipSpec" not in empty["issueCodes"]:
    raise SystemExit(
        f"E2E FAIL: missing insufficientFlipSpec in {empty['issueCodes']}"
    )
print("empty_spec issueCodes=" + ",".join(empty["issueCodes"]))

print(
    "SUMMARY hflip={w}x{h}@{f}f vflip={vw}x{vh}@{vf}f "
    "both={bw}x{bh}@{bf}f dur_hflip={d:.3f}s av_hflip={av:.3f}s".format(
        w=hflip["width"],
        h=hflip["height"],
        f=hflip["frames"],
        vw=vflip["width"],
        vh=vflip["height"],
        vf=vflip["frames"],
        bw=both["width"],
        bh=both["height"],
        bf=both["frames"],
        d=hflip["v_duration"],
        av=hflip["av_offset"],
    )
)
PY

echo
echo "E2E OK"
