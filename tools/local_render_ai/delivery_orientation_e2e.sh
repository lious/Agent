#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 640x360 plate with an asymmetric L-shaped
# marker (red horizontal arm + green vertical arm in the top-left).
# Run the Increment 28.02 DeliveryOrientationPlanner, apply planned
# transpose graphs with real FFmpeg 7.1.5, and verify:
#   - clock / cclock swap width/height and move the marker 90°
#   - the documented 180° clock,clock chain restores 640x360 and
#     places the marker opposite the source
#   - report_only / empty orientation never render a "corrected" master
# Does NOT invent auto landscape/portrait detection or feed EXIF /
# host autorotate results into the planner. Temporary files are
# cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_orientation_e2e.XXXXXX)"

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

# Explicitly do not copy or invent rotation metadata.
"${FFPROBE_BIN}" -v error -show_entries format_tags:stream_tags \
  -of default=nw=1 "${WORKDIR}/src_l_marker.mp4" \
  > "${WORKDIR}/src_tags.txt" || true
if grep -qiE 'rotate|orientation' "${WORKDIR}/src_tags.txt"; then
  echo "E2E FAIL: source unexpectedly carries rotation/orientation tags" >&2
  cat "${WORKDIR}/src_tags.txt" >&2
  exit 1
fi

if [[ ! -s "${WORKDIR}/src_l_marker.mp4" ]]; then
  echo "E2E FAIL: src_l_marker.mp4 is missing or empty" >&2
  exit 1
fi

echo
echo "=== Compile delivery orientation plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_orientation.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_orientation.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryOrientationPlanner();

  void writePlan(String name, DeliveryOrientationPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt')
        .writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json')
        .writeAsStringSync(plan.toCanonicalJsonString());
    final applied = plan.appliedOrientation;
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
                'dirs': [for (final dir in applied.dirs) dir.id],
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'swapsDimensions': applied.swapsDimensions,
                'passthrough': applied.passthrough?.id,
                'passthroughWouldSkip': applied.passthroughWouldSkip,
                'transposeFilter': applied.transposeFilter,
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
    'rotate_clock_90',
    planner.plan(
      DeliveryOrientationRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'rotate_clock_90',
      ),
    ),
  );

  writePlan(
    'rotate_cclock_90',
    planner.plan(
      DeliveryOrientationRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'rotate_cclock_90',
      ),
    ),
  );

  writePlan(
    'rotate_180_via_clock_flip_pair',
    planner.plan(
      DeliveryOrientationRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'rotate_180_via_clock_flip_pair',
      ),
    ),
  );

  writePlan(
    'report_only',
    planner.plan(
      DeliveryOrientationRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'report_only',
        orientationId: 'clock',
      ),
    ),
  );

  final empty = planner.plan(
    DeliveryOrientationRequest(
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
      'E2E FAIL: missing orientation must not produce an OK transpose graph',
    );
    exit(1);
  }
  if (empty.insufficientOrientationIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientOrientationSpec',
    );
    exit(1);
  }

  for (final name in [
    'rotate_clock_90',
    'rotate_cclock_90',
    'rotate_180_via_clock_flip_pair',
    'report_only',
    'empty_spec',
  ]) {
    final graph = File('${outDir.path}/$name.graph.txt').readAsStringSync();
    final lower = graph.toLowerCase();
    for (final banned in [
      'rotate=',
      'crop=',
      'cropdetect',
      'scale=',
      'pad=',
      'exif',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan $name filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_orientation.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in rotate_clock_90 rotate_cclock_90 rotate_180_via_clock_flip_pair; do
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
  echo "E2E FAIL: report_only plan must be OK (orientation echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only must not emit a filter graph" >&2
  exit 1
fi
echo "report_only OK with empty filter graph (summary echoed, not rendered as corrected)"

if [[ "$(cat "${WORKDIR}/empty_spec.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_spec plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_spec.graph.txt" ]]; then
  echo "E2E FAIL: empty_spec must not emit a filter graph" >&2
  exit 1
fi
echo "empty_spec rejected with insufficientOrientationSpec (no pass-through graph)"

echo
echo "=== Render planned transpose graphs with real FFmpeg ==="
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

render_plan "rotate_clock_90" "${WORKDIR}/src_l_marker.mp4"
render_plan "rotate_cclock_90" "${WORKDIR}/src_l_marker.mp4"
render_plan "rotate_180_via_clock_flip_pair" "${WORKDIR}/src_l_marker.mp4"

echo "report_only was not rendered as an orientation-corrected deliverable (empty graph)"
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
extract_frame "${WORKDIR}/out_rotate_clock_90.mp4" 4.00 \
  "${WORKDIR}/frames/out_clock_t4.png"
extract_frame "${WORKDIR}/out_rotate_cclock_90.mp4" 4.00 \
  "${WORKDIR}/frames/out_cclock_t4.png"
extract_frame "${WORKDIR}/out_rotate_180_via_clock_flip_pair.mp4" 4.00 \
  "${WORKDIR}/frames/out_180_t4.png"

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
clock = check_size(
    "out_rotate_clock_90",
    work / "out_rotate_clock_90.mp4",
    360,
    640,
)
cclock = check_size(
    "out_rotate_cclock_90",
    work / "out_rotate_cclock_90.mp4",
    360,
    640,
)
rot180 = check_size(
    "out_rotate_180_via_clock_flip_pair",
    work / "out_rotate_180_via_clock_flip_pair.mp4",
    640,
    360,
)
print("sizes OK (clock/cclock swapped 640x360 -> 360x640; 180 restored 640x360)")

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

# 90° CW: (x,y) -> (h-1-y, x), size 360x640
# red (80,20) -> (339,80); green (20,80) -> (279,20); bg (320,180) -> (179,320)
out_clock = load(work / "frames/out_clock_t4.png")
if out_clock.size != (360, 640):
    raise SystemExit(f"E2E FAIL: clock frame size {out_clock.size}")
# Sample 10x10 with origin near the transformed point, staying in-frame.
# red out x=339: use (329, 80) so the box [329,339)x[80,90) stays inside 360.
clock_red = mean_rgb(out_clock, 329, 80)
clock_green = mean_rgb(out_clock, 269, 20)
clock_bg = mean_rgb(out_clock, 169, 320)
print(
    f"clock red@(329,80) RGB=({clock_red[0]:.1f},{clock_red[1]:.1f},{clock_red[2]:.1f})"
)
print(
    f"clock green@(269,20) RGB=({clock_green[0]:.1f},{clock_green[1]:.1f},{clock_green[2]:.1f})"
)
print(
    f"clock bg@(169,320) RGB=({clock_bg[0]:.1f},{clock_bg[1]:.1f},{clock_bg[2]:.1f})"
)
is_red(clock_red, "clock 90° red arm")
is_green(clock_green, "clock 90° green arm")
is_bg(clock_bg, "clock 90° background")
print("clock marker azimuth OK (90° clockwise, width/height swapped)")

# 90° CCW: (x,y) -> (y, w-1-x), size 360x640
# red (80,20) -> (20,559); green (20,80) -> (80,619)
out_cclock = load(work / "frames/out_cclock_t4.png")
if out_cclock.size != (360, 640):
    raise SystemExit(f"E2E FAIL: cclock frame size {out_cclock.size}")
cclock_red = mean_rgb(out_cclock, 20, 549)
cclock_green = mean_rgb(out_cclock, 80, 609)
cclock_bg = mean_rgb(out_cclock, 180, 319)
print(
    f"cclock red@(20,549) RGB=({cclock_red[0]:.1f},{cclock_red[1]:.1f},{cclock_red[2]:.1f})"
)
print(
    f"cclock green@(80,609) RGB=({cclock_green[0]:.1f},{cclock_green[1]:.1f},{cclock_green[2]:.1f})"
)
print(
    f"cclock bg@(180,319) RGB=({cclock_bg[0]:.1f},{cclock_bg[1]:.1f},{cclock_bg[2]:.1f})"
)
is_red(cclock_red, "cclock 90° red arm")
is_green(cclock_green, "cclock 90° green arm")
is_bg(cclock_bg, "cclock 90° background")
print("cclock marker azimuth OK (90° counter-clockwise, width/height swapped)")

# 180°: (x,y) -> (w-1-x, h-1-y), size 640x360
# red (80,20) -> (559,339); green (20,80) -> (619,279)
out_180 = load(work / "frames/out_180_t4.png")
if out_180.size != (640, 360):
    raise SystemExit(f"E2E FAIL: 180 frame size {out_180.size}")
rot_red = mean_rgb(out_180, 549, 329)
rot_green = mean_rgb(out_180, 609, 269)
rot_bg = mean_rgb(out_180, 319, 179)
print(
    f"180 red@(549,329) RGB=({rot_red[0]:.1f},{rot_red[1]:.1f},{rot_red[2]:.1f})"
)
print(
    f"180 green@(609,269) RGB=({rot_green[0]:.1f},{rot_green[1]:.1f},{rot_green[2]:.1f})"
)
print(
    f"180 bg@(319,179) RGB=({rot_bg[0]:.1f},{rot_bg[1]:.1f},{rot_bg[2]:.1f})"
)
is_red(rot_red, "180° red arm")
is_green(rot_green, "180° green arm")
is_bg(rot_bg, "180° background")
print("180 marker azimuth OK (clock,clock chain; source size restored)")

report = json.loads((work / "report_only.applied.json").read_text())
if report["filterGraph"]:
    raise SystemExit("E2E FAIL: report_only filterGraph not empty")
if not report["ok"]:
    raise SystemExit("E2E FAIL: report_only should be ok")
applied = report["applied"]
if applied["outputWidth"] != 360 or applied["outputHeight"] != 640:
    raise SystemExit(f"E2E FAIL: report_only geometry {applied}")
if applied["kind"] != "clock":
    raise SystemExit(f"E2E FAIL: report_only kind {applied['kind']}")
print(
    "report_only echoed orientation "
    f"{applied['kind']} {applied['outputWidth']}x{applied['outputHeight']} "
    "with empty filter graph"
)

empty = json.loads((work / "empty_spec.applied.json").read_text())
if empty["ok"] or empty["filterGraph"]:
    raise SystemExit("E2E FAIL: empty_spec must be rejected with empty graph")
if "insufficientOrientationSpec" not in empty["issueCodes"]:
    raise SystemExit(
        f"E2E FAIL: missing insufficientOrientationSpec in {empty['issueCodes']}"
    )
print("empty_spec issueCodes=" + ",".join(empty["issueCodes"]))

print(
    "SUMMARY clock={w}x{h}@{f}f cclock={cw}x{ch}@{cf}f "
    "rot180={rw}x{rh}@{rf}f dur_clock={d:.3f}s av_clock={av:.3f}s".format(
        w=clock["width"],
        h=clock["height"],
        f=clock["frames"],
        cw=cclock["width"],
        ch=cclock["height"],
        cf=cclock["frames"],
        rw=rot180["width"],
        rh=rot180["height"],
        rf=rot180["frames"],
        d=clock["v_duration"],
        av=clock["av_offset"],
    )
)
PY

echo
echo "E2E OK"
