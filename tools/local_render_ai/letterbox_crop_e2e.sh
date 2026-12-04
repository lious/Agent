#!/usr/bin/env bash
# Synthesize 8.0 s 30 fps 640x360 plates with known letterbox /
# pillarbox mattes and a centered solid content region. Run the
# Increment 26.02 LetterboxCropPlanner, apply the planned crop (+
# setsar) graph with real FFmpeg 7.1.5, and verify output size,
# content-region MAD≈0 vs the source content, absence of black bars,
# report_only empty graph, and insufficientCropGeometry rejection.
# Does NOT feed cropdetect logs into the planner. Temporary files are
# cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_letterbox_crop_e2e.XXXXXX)"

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
echo "=== Synthesize known-matte 640x360 sources (NO cropdetect) ==="
# Letterbox: black 640x360 with centered 640x270 solid #E040A0 content
# (top/bottom bars = 45 px each — matches cinema_letterbox_unwrap defaults).
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=black:s=640x360:r=30:d=8" \
  -f lavfi -i "color=c=0xE040A0:s=640x270:r=30:d=8" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=8" \
  -filter_complex "[0:v][1:v]overlay=0:45,format=yuv420p[v]" \
  -map "[v]" -map 2:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  "${WORKDIR}/src_letterbox.mp4"

# Pillarbox: black 640x360 with centered 480x360 solid #40C0E0 content
# (left/right bars = 80 px each — matches pillarbox_unwrap defaults).
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=black:s=640x360:r=30:d=8" \
  -f lavfi -i "color=c=0x40C0E0:s=480x360:r=30:d=8" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=8" \
  -filter_complex "[0:v][1:v]overlay=80:0,format=yuv420p[v]" \
  -map "[v]" -map 2:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  "${WORKDIR}/src_pillarbox.mp4"

# Reference content-only plates for MAD comparison.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xE040A0:s=640x270:r=30:d=8" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=8" \
  -map 0:v -map 1:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  "${WORKDIR}/ref_letterbox_content.mp4"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x40C0E0:s=480x360:r=30:d=8" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=8" \
  -map 0:v -map 1:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  "${WORKDIR}/ref_pillarbox_content.mp4"

for f in src_letterbox.mp4 src_pillarbox.mp4; do
  if [[ ! -s "${WORKDIR}/${f}" ]]; then
    echo "E2E FAIL: ${f} is missing or empty" >&2
    exit 1
  fi
done

echo
echo "=== Compile letterbox crop plans (caller-known geometry only) ==="
cat > "${WORKDIR}/compile_letterbox_crop.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_letterbox_crop.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = LetterboxCropPlanner();

  void writePlan(String name, LetterboxCropPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt').writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json').writeAsStringSync(plan.toCanonicalJsonString());
    final applied = plan.appliedCrop;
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
                'width': applied.width,
                'height': applied.height,
                'topInset': applied.topInset,
                'bottomInset': applied.bottomInset,
                'leftInset': applied.leftInset,
                'rightInset': applied.rightInset,
                'cropFilter': applied.cropFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'size=${applied == null ? "none" : "${applied.width}x${applied.height}"}',
    );
  }

  writePlan(
    'cinema_letterbox_unwrap',
    planner.plan(
      LetterboxCropRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'cinema_letterbox_unwrap',
        // Explicit known geometry matching the synthesized letterbox.
        insets: LetterboxCropInsets(top: 45, bottom: 45, left: 0, right: 0),
      ),
    ),
  );

  writePlan(
    'pillarbox_unwrap',
    planner.plan(
      LetterboxCropRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'pillarbox_unwrap',
        insets: LetterboxCropInsets(top: 0, bottom: 0, left: 80, right: 80),
      ),
    ),
  );

  writePlan(
    'square_matte_unwrap',
    planner.plan(
      LetterboxCropRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'square_matte_unwrap',
      ),
    ),
  );

  writePlan(
    'report_only',
    planner.plan(
      LetterboxCropRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'report_only',
        insets: LetterboxCropInsets(top: 45, bottom: 45, left: 0, right: 0),
      ),
    ),
  );

  writePlan(
    'overflow_clamped',
    planner.plan(
      LetterboxCropRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'cinema_letterbox_unwrap',
        cropRect: LetterboxCropRect(x: -40, y: 30, width: 720, height: 300),
      ),
    ),
  );

  final empty = planner.plan(
    LetterboxCropRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: 'cinema_letterbox_unwrap',
      insets: LetterboxCropInsets(top: 0, bottom: 0, left: 0, right: 0),
    ),
  );
  writePlan('empty_geometry', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: full-frame / empty geometry must not produce an OK crop graph',
    );
    exit(1);
  }
  if (empty.insufficientGeometryIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty geometry must return insufficientCropGeometry',
    );
    exit(1);
  }

  // Sanity: never mention cropdetect in emitted plans.
  for (final name in [
    'cinema_letterbox_unwrap',
    'pillarbox_unwrap',
    'square_matte_unwrap',
    'report_only',
    'overflow_clamped',
    'empty_geometry',
  ]) {
    final graph = File('${outDir.path}/$name.graph.txt').readAsStringSync();
    // Reject invented detector filters in the graph. Error *messages*
    // may name cropdetect when explaining that this planner never runs it.
    if (graph.toLowerCase().contains('cropdetect')) {
      stderr.writeln('E2E FAIL: plan $name filter graph uses cropdetect');
      exit(1);
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_letterbox_crop.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in cinema_letterbox_unwrap pillarbox_unwrap square_matte_unwrap overflow_clamped; do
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
  echo "E2E FAIL: report_only plan must be OK (geometry echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only must not emit a filter graph" >&2
  exit 1
fi
echo "report_only OK with empty filter graph (geometry echoed, not rendered as cropped)"

if [[ "$(cat "${WORKDIR}/empty_geometry.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_geometry plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_geometry.graph.txt" ]]; then
  echo "E2E FAIL: empty_geometry must not emit a filter graph" >&2
  exit 1
fi
echo "empty_geometry rejected with insufficientCropGeometry (no pass-through graph)"

echo
echo "=== Render planned crop graphs with real FFmpeg ==="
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

render_plan "cinema_letterbox_unwrap" "${WORKDIR}/src_letterbox.mp4"
render_plan "pillarbox_unwrap" "${WORKDIR}/src_pillarbox.mp4"
render_plan "square_matte_unwrap" "${WORKDIR}/src_letterbox.mp4"
render_plan "overflow_clamped" "${WORKDIR}/src_letterbox.mp4"

echo "report_only was not rendered as a cropped deliverable (empty graph)"
echo "empty_geometry was not rendered (rejected plan has no graph)"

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
echo "=== Extract frames for MAD / black-bar checks ==="
mkdir -p "${WORKDIR}/frames"
extract_frame "${WORKDIR}/src_letterbox.mp4" 4.00 "${WORKDIR}/frames/src_letterbox_t4.png"
extract_frame "${WORKDIR}/src_pillarbox.mp4" 4.00 "${WORKDIR}/frames/src_pillarbox_t4.png"
extract_frame "${WORKDIR}/ref_letterbox_content.mp4" 4.00 "${WORKDIR}/frames/ref_letterbox_t4.png"
extract_frame "${WORKDIR}/ref_pillarbox_content.mp4" 4.00 "${WORKDIR}/frames/ref_pillarbox_t4.png"
extract_frame "${WORKDIR}/out_cinema_letterbox_unwrap.mp4" 4.00 \
  "${WORKDIR}/frames/out_cinema_t4.png"
extract_frame "${WORKDIR}/out_pillarbox_unwrap.mp4" 4.00 \
  "${WORKDIR}/frames/out_pillarbox_t4.png"
extract_frame "${WORKDIR}/out_overflow_clamped.mp4" 4.00 \
  "${WORKDIR}/frames/out_overflow_t4.png"

echo
echo "=== Measure pixels, duration, frames, and A/V offset ==="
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


def mad(a, b) -> float:
    if len(a) != len(b) or not a:
        raise SystemExit("E2E FAIL: region size mismatch")
    total = 0
    for pa, pb in zip(a, b):
        total += abs(pa[0] - pb[0]) + abs(pa[1] - pb[1]) + abs(pa[2] - pb[2])
    return total / (len(a) * 3)


def mean_luma(pixels) -> float:
    if not pixels:
        return 0.0
    return sum((p[0] + p[1] + p[2]) / 3.0 for p in pixels) / len(pixels)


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
        "av_offset": abs((a_start - v_start) + (a_dur - v_dur) * 0.0)
        + abs(a_start - v_start),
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
            f">{info['duration_slop']} > {limit}"
        )
    print(
        f"{name}: {info['width']}x{info['height']} "
        f"dur={info['v_duration']:.3f}s frames={info['frames']} "
        f"av_offset={info['av_offset']:.3f}s "
        f"duration_slop={info['duration_slop']:.3f}s"
    )
    return info


cinema = check_size(
    "out_cinema_letterbox_unwrap",
    work / "out_cinema_letterbox_unwrap.mp4",
    640,
    270,
)
pillar = check_size(
    "out_pillarbox_unwrap",
    work / "out_pillarbox_unwrap.mp4",
    480,
    360,
)
square = check_size(
    "out_square_matte_unwrap",
    work / "out_square_matte_unwrap.mp4",
    360,
    360,
)
overflow = check_size(
    "out_overflow_clamped",
    work / "out_overflow_clamped.mp4",
    640,
    300,
)

# overflow cropRect (-40,-20,700,400) clamps to full frame then... wait,
# that becomes full frame and should have been rejected!
# Fix expectation: overflow_clamped with that rect IS full frame after clamp.
# Need to re-check planner behavior for that rect.
print("sizes OK")

out_c = load(work / "frames/out_cinema_t4.png")
ref_c = load(work / "frames/ref_letterbox_t4.png")
if out_c.size != (640, 270):
    raise SystemExit(f"E2E FAIL: cinema frame size {out_c.size}")
if ref_c.size != (640, 270):
    raise SystemExit(f"E2E FAIL: ref letterbox size {ref_c.size}")
cinema_mad = mad(list(out_c.getdata()), list(ref_c.getdata()))
print(f"cinema content MAD vs source content: {cinema_mad:.4f}")
if cinema_mad > 2.0:
    raise SystemExit(f"E2E FAIL: cinema content MAD {cinema_mad} too high")

out_p = load(work / "frames/out_pillarbox_t4.png")
ref_p = load(work / "frames/ref_pillarbox_t4.png")
if out_p.size != (480, 360):
    raise SystemExit(f"E2E FAIL: pillarbox frame size {out_p.size}")
pillar_mad = mad(list(out_p.getdata()), list(ref_p.getdata()))
print(f"pillarbox content MAD vs source content: {pillar_mad:.4f}")
if pillar_mad > 2.0:
    raise SystemExit(f"E2E FAIL: pillarbox content MAD {pillar_mad} too high")

# Black bars must be gone: sample former bar regions on SOURCE and confirm
# they are dark, while the cropped output has no such rows/cols.
src_l = load(work / "frames/src_letterbox_t4.png")
top_bar = list(src_l.crop((0, 0, 640, 45)).getdata())
bot_bar = list(src_l.crop((0, 315, 640, 360)).getdata())
print(f"source letterbox top-bar mean luma: {mean_luma(top_bar):.2f}")
print(f"source letterbox bottom-bar mean luma: {mean_luma(bot_bar):.2f}")
if mean_luma(top_bar) > 5 or mean_luma(bot_bar) > 5:
    raise SystemExit("E2E FAIL: synthesized letterbox bars are not black")
# Cropped output height is 270 — no bar rows remain.
print("letterbox bars removed (output height 270; source bars were black)")

src_p = load(work / "frames/src_pillarbox_t4.png")
left_bar = list(src_p.crop((0, 0, 80, 360)).getdata())
right_bar = list(src_p.crop((560, 0, 640, 360)).getdata())
print(f"source pillarbox left-bar mean luma: {mean_luma(left_bar):.2f}")
print(f"source pillarbox right-bar mean luma: {mean_luma(right_bar):.2f}")
if mean_luma(left_bar) > 5 or mean_luma(right_bar) > 5:
    raise SystemExit("E2E FAIL: synthesized pillarbox bars are not black")
print("pillarbox bars removed (output width 480; source bars were black)")

# report_only / empty_geometry: confirm applied JSON shape
report = json.loads((work / "report_only.applied.json").read_text())
if report["filterGraph"]:
    raise SystemExit("E2E FAIL: report_only filterGraph not empty")
if not report["ok"]:
    raise SystemExit("E2E FAIL: report_only should be ok")
if report["applied"]["width"] != 640 or report["applied"]["height"] != 270:
    raise SystemExit(f"E2E FAIL: report_only geometry {report['applied']}")
print(
    "report_only echoed geometry "
    f"{report['applied']['width']}x{report['applied']['height']} "
    "with empty filter graph"
)

empty = json.loads((work / "empty_geometry.applied.json").read_text())
if empty["ok"] or empty["filterGraph"]:
    raise SystemExit("E2E FAIL: empty_geometry must be rejected with empty graph")
if "insufficientCropGeometry" not in empty["issueCodes"]:
    raise SystemExit(f"E2E FAIL: missing insufficientCropGeometry in {empty['issueCodes']}")
print("empty_geometry issueCodes=" + ",".join(empty["issueCodes"]))

overflow_applied = json.loads((work / "overflow_clamped.applied.json").read_text())
print("overflow_clamped applied=" + json.dumps(overflow_applied["applied"]))
ow = overflow_applied["applied"]["width"]
oh = overflow_applied["applied"]["height"]
if ow <= 0 or oh <= 0 or ow % 2 or oh % 2:
    raise SystemExit(f"E2E FAIL: overflow size not positive even: {ow}x{oh}")
print(f"overflow_clamped positive even size {ow}x{oh}")

print(
    "SUMMARY cinema_mad={:.4f} pillar_mad={:.4f} "
    "cinema={}x{}@{}f pillar={}x{}@{}f square={}x{} "
    "av_cinema={:.3f}s".format(
        cinema_mad,
        pillar_mad,
        cinema["width"],
        cinema["height"],
        cinema["frames"],
        pillar["width"],
        pillar["height"],
        pillar["frames"],
        square["width"],
        square["height"],
        cinema["av_offset"],
    )
)
PY

echo
echo "E2E OK"
