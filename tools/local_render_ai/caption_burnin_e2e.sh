#!/usr/bin/env bash
# Synthesize a dark 360x640 9:16 plate, compile a tiktok_center karaoke
# ASS document with the caption burn-in planner, burn it in with real
# FFmpeg / libass, then extract mid-word frames and check that the
# highlight colour lands in the planned word box and never leaves the
# preset safe rectangle.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_caption_burnin_e2e.XXXXXX)"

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

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
DART_VERSION="$(dart --version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
echo "Using ${DART_VERSION}"
echo "workdir=${WORKDIR}"

FONTDIR="/usr/share/fonts/truetype/dejavu"
if [[ ! -d "${FONTDIR}" ]]; then
  echo "E2E FAIL: DejaVu font directory not found at ${FONTDIR}" >&2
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
echo "=== Compile tiktok_center karaoke plan (360x640, 3 words) ==="
cat > "${WORKDIR}/compile_caption_burnin.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_caption_burnin.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = CaptionBurninPlanner();
  final plan = planner.plan(
    CaptionBurninRequest(
      frame: CaptionFrameSize(width: 360, height: 640),
      presetId: 'tiktok_center',
      words: [
        CaptionWordCue(text: 'HELLO', startMs: 0, endMs: 800, lineId: 'hook'),
        CaptionWordCue(text: 'WORLD', startMs: 800, endMs: 1600, lineId: 'hook'),
        CaptionWordCue(text: 'CREW', startMs: 1600, endMs: 2400, lineId: 'hook'),
      ],
    ),
  );
  File('$outDir/captions.ass').writeAsStringSync(plan.ass);
  File('$outDir/plan.json').writeAsStringSync('${plan.canonicalJson}\n');
  stdout.writeln('presetId=${plan.presetId}');
  stdout.writeln('frame=${plan.frame.width}x${plan.frame.height}');
  stdout.writeln(
    'safeRectPx=${plan.safeRectPx.x},${plan.safeRectPx.y},'
    '${plan.safeRectPx.width},${plan.safeRectPx.height}',
  );
  stdout.writeln('canonicalHash=${plan.canonicalHash}');
  stdout.writeln('ffmpegFilter=${plan.ffmpegFilter}');
  stdout.writeln('fontSizePx=${plan.typography.fontSizePx}');
  stdout.writeln('highlightColor=${plan.typography.highlightColor.toHex()}');
  for (final word in plan.words) {
    stdout.writeln(
      'word[${word.index}]=${word.text} '
      't=${word.startMs}-${word.endMs} '
      'box=${word.box.x},${word.box.y},${word.box.width},${word.box.height} '
      'pos=${word.posX},${word.posY}',
    );
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_caption_burnin.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

if [[ ! -s "${WORKDIR}/captions.ass" || ! -s "${WORKDIR}/plan.json" ]]; then
  echo "E2E FAIL: planner did not write captions.ass / plan.json" >&2
  exit 1
fi

echo
echo "=== Synthesize 2.4s 30fps 360x640 dark-blue plate ==="
# Solid #102038 background (RGB 16,32,56) so yellow / white / grey
# caption pixels stay easy to classify after yuv420p round-trip.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x102038:s=360x640:r=30:d=2.4" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -movflags +faststart \
  "${WORKDIR}/plate.mp4"

if [[ ! -s "${WORKDIR}/plate.mp4" ]]; then
  echo "E2E FAIL: plate.mp4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=width,height,codec_name,avg_frame_rate,duration \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/plate.mp4"

echo
echo "=== Burn ASS with FFmpeg libass ==="
# fontsdir pins DejaVu Sans, matching the planner's Fontname.
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mp4" \
  -vf "ass=${WORKDIR}/captions.ass:fontsdir=${FONTDIR}" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -an \
  "${WORKDIR}/burned.mp4"

if [[ ! -s "${WORKDIR}/burned.mp4" ]]; then
  echo "E2E FAIL: burned.mp4 is missing or empty" >&2
  exit 1
fi

PROBE_SIZE="$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "${WORKDIR}/burned.mp4")"
echo "burned.mp4 size=${PROBE_SIZE}"
if [[ "${PROBE_SIZE}" != "360,640" ]]; then
  echo "E2E FAIL: expected 360x640 burned video, got ${PROBE_SIZE}" >&2
  exit 1
fi

echo
echo "=== Extract mid-word RGB frames ==="
# Seek after input for frame-accurate cut-points at 0.400 / 1.200 / 2.000 s.
for spec in hello:0.400 world:1.200 crew:2.000; do
  name="${spec%%:*}"
  ts="${spec##*:}"
  ffmpeg -y -hide_banner -loglevel error \
    -i "${WORKDIR}/burned.mp4" \
    -ss "${ts}" \
    -frames:v 1 \
    -pix_fmt rgb24 \
    "${WORKDIR}/frame_${name}.png"
  if [[ ! -s "${WORKDIR}/frame_${name}.png" ]]; then
    echo "E2E FAIL: missing frame_${name}.png" >&2
    exit 1
  fi
  echo "wrote frame_${name}.png at t=${ts}s"
done

echo
echo "=== Score highlight centroids and safe-zone overflow ==="
python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

work = Path(sys.argv[1])
plan = json.loads((work / "plan.json").read_text())
safe = plan["safeRectPx"]
sx, sy, sw, sh = safe["x"], safe["y"], safe["width"], safe["height"]
s_right, s_bottom = sx + sw, sy + sh

try:
    from PIL import Image
except ImportError:
    import subprocess
    subprocess.check_call([sys.executable, "-m", "pip", "install", "pillow", "-q"])
    from PIL import Image

# Planned highlight #ffd400; after yuv420p a generous yellow gate is needed.
def is_highlight(r, g, b):
    return r >= 180 and g >= 140 and b <= 90 and (r + g) - 2 * b >= 180

# Caption ink: highlight yellow, unread grey-blue, read near-white.
# Background is #102038 (~16,32,56); keep a wide berth from that.
def is_caption(r, g, b):
    if is_highlight(r, g, b):
        return True
    if r >= 200 and g >= 200 and b >= 200:
        return True  # read (white)
    # unread #8b93a1 and close neighbours
    if 90 <= r <= 200 and 90 <= g <= 200 and 90 <= b <= 210 and max(r, g, b) - min(r, g, b) <= 50:
        return True
    return False

frames = [
    ("HELLO", "frame_hello.png", 0),
    ("WORLD", "frame_world.png", 1),
    ("CREW", "frame_crew.png", 2),
]

metrics = []
overflow_total = 0
failed = False

for name, filename, index in frames:
    img = Image.open(work / filename).convert("RGB")
    w, h = img.size
    if (w, h) != (360, 640):
        print(f"E2E FAIL: {filename} is {w}x{h}, expected 360x640", file=sys.stderr)
        sys.exit(1)
    word = plan["words"][index]
    box = word["box"]
    bx, by, bw, bh = box["x"], box["y"], box["width"], box["height"]
    # Generous search pad: libass hinting / kerning can shift glyphs a few px
    # relative to the planner's advance table, but the word must still sit
    # in the planned neighbourhood and inside the safe rectangle.
    pad = max(8, plan["typography"]["fontSizePx"])
    search = (
        max(0, bx - pad),
        max(0, by - pad),
        min(w, bx + bw + pad),
        min(h, by + bh + pad),
    )
    pixels = img.load()
    highlight = []
    overflow = 0
    caption_in_search = 0
    for y in range(h):
        for x in range(w):
            r, g, b = pixels[x, y]
            if is_caption(r, g, b) and not (sx <= x < s_right and sy <= y < s_bottom):
                overflow += 1
            if is_highlight(r, g, b):
                highlight.append((x, y))
                if search[0] <= x < search[2] and search[1] <= y < search[3]:
                    caption_in_search += 1
    overflow_total += overflow
    if not highlight:
        print(f"E2E FAIL: no highlight pixels in {filename} for {name}", file=sys.stderr)
        failed = True
        continue
    cx = sum(p[0] for p in highlight) / len(highlight)
    cy = sum(p[1] for p in highlight) / len(highlight)
    in_box = bx <= cx < bx + bw and by <= cy < by + bh
    in_pad = search[0] <= cx < search[2] and search[1] <= cy < search[3]
    in_safe = sx <= cx < s_right and sy <= cy < s_bottom
    metrics.append(
        {
            "word": name,
            "frame": filename,
            "highlight_px": len(highlight),
            "centroid_x": round(cx, 3),
            "centroid_y": round(cy, 3),
            "planned_box": f"{bx},{by},{bw},{bh}",
            "planned_pos": f"{word['posX']},{word['posY']}",
            "centroid_in_planned_box": in_box,
            "centroid_in_padded_box": in_pad,
            "centroid_in_safe_rect": in_safe,
            "overflow_px": overflow,
        }
    )
    print(
        f"frame={filename} word={name} highlight_px={len(highlight)} "
        f"centroid_px={cx:.3f},{cy:.3f} planned_box={bx},{by},{bw},{bh} "
        f"planned_pos={word['posX']},{word['posY']} "
        f"centroid_in_planned_box={str(in_box).lower()} "
        f"centroid_in_padded_box={str(in_pad).lower()} "
        f"safe_rect={sx},{sy},{sw},{sh} overflow_px={overflow}"
    )
    if not in_pad or not in_safe:
        print(
            f"E2E FAIL: highlight centroid for {name} is outside the "
            f"planned neighbourhood or the safe rectangle",
            file=sys.stderr,
        )
        failed = True
    if overflow:
        print(
            f"E2E FAIL: {overflow} caption pixels escaped the safe rectangle in {filename}",
            file=sys.stderr,
        )
        failed = True

# Centroids must advance left-to-right: HELLO < WORLD < CREW.
if len(metrics) == 3:
    xs = [m["centroid_x"] for m in metrics]
    print(
        f"highlight_centroid_x_order={xs[0]:.3f}<{xs[1]:.3f}<{xs[2]:.3f}"
    )
    if not (xs[0] < xs[1] < xs[2]):
        print("E2E FAIL: highlight centroids are not left-to-right", file=sys.stderr)
        failed = True

print(f"video_size_px=360x640")
print(f"safe_rect_px={sx},{sy},{sw},{sh}")
print(f"safe_zone_overflow_px={overflow_total}")
print(f"highlight_color={plan['typography']['highlightColor']}")
print(f"canonical_hash={plan['canonicalHash']}")

if failed or overflow_total != 0:
    sys.exit(1)
PY

echo
echo "E2E OK"
echo "video_size_px=360x640"
echo "safe_zone_overflow_px=0"
echo "frames=frame_hello.png@0.400s,frame_world.png@1.200s,frame_crew.png@2.000s"
