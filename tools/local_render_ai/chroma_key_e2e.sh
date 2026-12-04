#!/usr/bin/env bash
# Synthesize a 1.0 s 30 fps 320x240 green-screen plate with a skin-tone
# subject and a green-spill band, run the Phase 22.04 ChromaKeyPlanner,
# composite with the planner's FFmpeg chromakey/despill graph (solid
# color and second-input backgrounds), and verify keyed regions plus
# spill reduction on extracted frames.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_chroma_key_e2e.XXXXXX)"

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
FFPROBE_BIN="$(command -v ffprobe)"
FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
DART_VERSION="$(dart --version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_BIN} (${FFMPEG_VERSION})"
echo "Using ${FFPROBE_BIN}"
echo "Using ${DART_VERSION}"
echo "workdir=${WORKDIR}"

echo
echo "=== Synthesize 1.0s green-screen plate and magenta background ==="
# Green field + skin-tone subject (80,40 160x160) + spill band (160,40 60x160).
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x00FF00:s=320x240:r=30:d=1" \
  -f lavfi -i "color=c=0xC87860:s=160x160:r=30:d=1" \
  -f lavfi -i "color=c=0xC8A060:s=60x160:r=30:d=1" \
  -filter_complex "[0:v][1:v]overlay=80:40[tmp];[tmp][2:v]overlay=160:40,format=yuv420p[v]" \
  -map "[v]" -c:v libx264 -preset ultrafast -pix_fmt yuv420p -an \
  "${WORKDIR}/src_green.mp4"

# Second-input plate at a different resolution so the planner's scale is exercised.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xFF00FF:s=640x360:r=30:d=1" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p -an \
  "${WORKDIR}/bg_magenta.mp4"

for name in src_green.mp4 bg_magenta.mp4; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: ${name} is missing or empty" >&2
    exit 1
  fi
done

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/src_green.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_chroma_key.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_chroma_key.dart <output-dir>');
    exit(2);
  }
  final outDir = Directory(args[0]);
  const planner = ChromaKeyPlanner();

  final solid = planner.plan(
    ChromaKeyRequest(
      preset: ChromaKeyPreset.studioGreen,
      background: ChromaKeyBackground.solid(ChromaKeyRgb.defaultReplacement),
      width: 320,
      height: 240,
      frameRate: 30,
      intent: ChromaKeyOutputIntent.export,
      generatePreviewFrame: true,
      previewFrameIndex: 0,
    ),
  );
  final second = planner.plan(
    ChromaKeyRequest(
      preset: ChromaKeyPreset.studioGreen,
      background: ChromaKeyBackground.secondInput('bg_magenta'),
      width: 320,
      height: 240,
      frameRate: 30,
      intent: ChromaKeyOutputIntent.export,
    ),
  );
  final preview = planner.plan(
    ChromaKeyRequest(
      preset: ChromaKeyPreset.studioGreen,
      background: ChromaKeyBackground.solid(ChromaKeyRgb.defaultReplacement),
      width: 320,
      height: 240,
      frameRate: 30,
      intent: ChromaKeyOutputIntent.preview,
      generatePreviewFrame: true,
      previewFrameIndex: 0,
    ),
  );

  void requireContains(String graph, String token, String label) {
    if (!graph.contains(token)) {
      stderr.writeln('E2E FAIL: $label graph is missing "$token"');
      exit(1);
    }
  }

  requireContains(solid.exportFilterGraph, 'chromakey=', 'solid export');
  requireContains(solid.exportFilterGraph, 'despill=type=green', 'solid export');
  requireContains(solid.previewFilterGraph, 'colorkey=', 'solid preview');
  requireContains(second.exportFilterGraph, '[1:v]scale=320:240', 'second export');
  if (solid.exportFilterGraph != planner.plan(solid.request).exportFilterGraph) {
    stderr.writeln('E2E FAIL: solid export graph was not deterministic');
    exit(1);
  }

  File('${outDir.path}/export_filter_graph.txt')
      .writeAsStringSync(solid.exportFilterGraph);
  File('${outDir.path}/preview_filter_graph.txt')
      .writeAsStringSync(preview.filterGraph);
  File('${outDir.path}/second_filter_graph.txt')
      .writeAsStringSync(second.exportFilterGraph);
  File('${outDir.path}/plan.json').writeAsStringSync(solid.toCanonicalJson());
  File('${outDir.path}/plan.md').writeAsStringSync(solid.toMarkdown());

  stdout.writeln('solid_export=${solid.exportFilterGraph}');
  stdout.writeln('input_count_solid=${solid.inputCount}');
  stdout.writeln('input_count_second=${second.inputCount}');
  stdout.writeln('edge_shrink_px=${solid.edgeShrinkPixels}');
}
DART

echo
echo "=== Run ChromaKeyPlanner ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_chroma_key.dart" \
  "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in export_filter_graph.txt preview_filter_graph.txt second_filter_graph.txt plan.json plan.md; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: planner did not write ${name}" >&2
    exit 1
  fi
done

SOLID_GRAPH="$(cat "${WORKDIR}/export_filter_graph.txt")"
PREVIEW_GRAPH="$(cat "${WORKDIR}/preview_filter_graph.txt")"
SECOND_GRAPH="$(cat "${WORKDIR}/second_filter_graph.txt")"

echo
echo "=== Composite solid-background export ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_green.mp4" \
  -filter_complex "${SOLID_GRAPH}" \
  -map "[vout]" -c:v libx264 -preset ultrafast -pix_fmt yuv420p -an \
  "${WORKDIR}/out_solid.mp4"

echo "=== Composite second-input export ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_green.mp4" \
  -i "${WORKDIR}/bg_magenta.mp4" \
  -filter_complex "${SECOND_GRAPH}" \
  -map "[vout]" -c:v libx264 -preset ultrafast -pix_fmt yuv420p -an \
  "${WORKDIR}/out_second.mp4"

echo "=== Composite preview still ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_green.mp4" \
  -filter_complex "${PREVIEW_GRAPH}" \
  -map "[vout]" -frames:v 1 -c:v png \
  "${WORKDIR}/out_preview.png"

mkdir -p "${WORKDIR}/frames_src" "${WORKDIR}/frames_solid" "${WORKDIR}/frames_second"

# Extract three reproducible frames (first, mid, last of the 1s / 30 fps clip).
for label in src:src_green.mp4 solid:out_solid.mp4 second:out_second.mp4; do
  side="${label%%:*}"
  file="${label##*:}"
  for stamp in 0.00 0.50 0.96; do
    ffmpeg -y -hide_banner -loglevel error \
      -ss "${stamp}" -i "${WORKDIR}/${file}" \
      -frames:v 1 -c:v png \
      "${WORKDIR}/frames_${side}/t${stamp}.png"
  done
done

ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_green.mp4" -frames:v 1 -c:v png \
  "${WORKDIR}/src_frame0.png"

echo
echo "=== Probe output ==="
ffprobe -v error \
  -show_entries stream=width,height,nb_frames,avg_frame_rate,codec_name \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/out_solid.mp4"

echo
echo "=== Measure keyed regions and spill residual ==="
python3 - "${WORKDIR}" << 'PY'
import sys
from pathlib import Path

from PIL import Image

work = Path(sys.argv[1])

CORNER_BOXES = [(2, 2, 22, 22), (298, 2, 318, 22), (2, 218, 22, 238), (298, 218, 318, 238)]
FG_BOX = (100, 80, 140, 140)
SPILL_BOX = (170, 80, 210, 140)
SOLID_BG = (32, 64, 192)
SECOND_BG = (255, 0, 255)

def load(path):
    return Image.open(path).convert("RGB")

def pixels(im, box):
    cropped = im.crop(box)
    data = getattr(cropped, "get_flattened_data", None)
    if callable(data):
        return list(data())
    return list(cropped.getdata())

def avg(im, box):
    pix = pixels(im, box)
    n = len(pix)
    return tuple(sum(c[i] for c in pix) / n for i in range(3))

def dist(a, b):
    return (sum((a[i] - b[i]) ** 2 for i in range(3))) ** 0.5

def green_excess(rgb):
    r, g, b = rgb
    return g - (r + b) / 2.0

def within(rgb, target, tolerance):
    return dist(rgb, target) <= tolerance

def region_hit_rate(im, boxes, target, tolerance):
    box_list = boxes
    if isinstance(boxes, tuple) and len(boxes) == 4 and all(isinstance(v, int) for v in boxes):
        box_list = [boxes]
    total = 0
    hits = 0
    for box in box_list:
        for pix in pixels(im, box):
            total += 1
            if within(pix, target, tolerance):
                hits += 1
    return hits / total if total else 0.0

src_frames = sorted((work / "frames_src").glob("t*.png"))
solid_frames = sorted((work / "frames_solid").glob("t*.png"))
second_frames = sorted((work / "frames_second").glob("t*.png"))
if not (len(src_frames) == len(solid_frames) == len(second_frames) == 3):
    sys.stderr.write(
        "E2E FAIL: expected 3 frames per side, got "
        f"{len(src_frames)}/{len(solid_frames)}/{len(second_frames)}\n"
    )
    sys.exit(1)

bg_rates = []
fg_rates = []
spill_reductions = []
src_excesses = []
out_excesses = []
second_bg_rates = []
frame_size = None

for src_path, solid_path, second_path in zip(src_frames, solid_frames, second_frames):
    src = load(src_path)
    solid = load(solid_path)
    second = load(second_path)
    if src.size != (320, 240) or solid.size != (320, 240) or second.size != (320, 240):
        sys.stderr.write(
            f"E2E FAIL: unexpected frame size src={src.size} "
            f"solid={solid.size} second={second.size}\n"
        )
        sys.exit(1)
    frame_size = src.size
    fg_src = avg(src, FG_BOX)
    bg_rates.append(region_hit_rate(solid, CORNER_BOXES, SOLID_BG, 18.0))
    fg_rates.append(region_hit_rate(solid, FG_BOX, fg_src, 28.0))
    src_ex = green_excess(avg(src, SPILL_BOX))
    out_ex = green_excess(avg(solid, SPILL_BOX))
    src_excesses.append(src_ex)
    out_excesses.append(out_ex)
    denom = src_ex if abs(src_ex) > 1e-6 else 1e-6
    spill_reductions.append((src_ex - out_ex) / denom)
    second_bg_rates.append(region_hit_rate(second, CORNER_BOXES, SECOND_BG, 18.0))

bg_rate = sum(bg_rates) / len(bg_rates)
fg_rate = sum(fg_rates) / len(fg_rates)
spill_reduction = sum(spill_reductions) / len(spill_reductions)
src_excess = sum(src_excesses) / len(src_excesses)
out_excess = sum(out_excesses) / len(out_excesses)
second_bg_rate = sum(second_bg_rates) / len(second_bg_rates)

preview = load(work / "out_preview.png")
preview_ok = preview.size == (320, 240)
preview_bg = region_hit_rate(preview, CORNER_BOXES, SOLID_BG, 18.0) if preview_ok else 0.0

print(f"frame_size={frame_size[0]}x{frame_size[1]}")
print(f"frame_count={len(solid_frames)}")
print(f"background_removal_rate={bg_rate:.6f}")
print(f"foreground_retention_rate={fg_rate:.6f}")
print(f"spill_green_excess_src={src_excess:.6f}")
print(f"spill_green_excess_out={out_excess:.6f}")
print(f"spill_green_excess_reduction={spill_reduction:.6f}")
print(f"second_input_background_rate={second_bg_rate:.6f}")
print(f"preview_frame_size={preview.size[0]}x{preview.size[1]}")
print(f"preview_background_removal_rate={preview_bg:.6f}")

failures = []
if bg_rate < 0.95:
    failures.append(f"background removal {bg_rate:.6f} < 0.95")
if fg_rate < 0.90:
    failures.append(f"foreground retention {fg_rate:.6f} < 0.90")
if spill_reduction < 0.20:
    failures.append(f"spill reduction {spill_reduction:.6f} < 0.20")
if second_bg_rate < 0.95:
    failures.append(f"second-input background {second_bg_rate:.6f} < 0.95")
if not preview_ok or preview_bg < 0.95:
    failures.append(f"preview background {preview_bg:.6f} < 0.95")
if failures:
    sys.stderr.write("E2E FAIL: " + "; ".join(failures) + "\n")
    sys.exit(1)

print("E2E OK")
print(
    "metrics "
    f"background_removal_rate={bg_rate:.6f} "
    f"foreground_retention_rate={fg_rate:.6f} "
    f"spill_green_excess_reduction={spill_reduction:.6f} "
    f"second_input_background_rate={second_bg_rate:.6f} "
    f"preview_background_removal_rate={preview_bg:.6f} "
    f"frame_size={frame_size[0]}x{frame_size[1]} "
    f"frame_count={len(solid_frames)}"
)
PY
