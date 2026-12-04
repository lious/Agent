#!/usr/bin/env bash
# Synthesize a 12.0 s 30 fps 320x240 mid-gray plate, run the Phase 23.04
# DeliveryBumperPlanner, composite the planner's FFmpeg drawbox/drawtext
# graph, and verify open-bumper / lower-third / end-card timing, safe-area
# containment and Brand Kit color hits on extracted frames.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_bumpers_e2e.XXXXXX)"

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

FONT_FILE="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
if [[ ! -f "${FONT_FILE}" ]]; then
  echo "E2E FAIL: expected system font not found: ${FONT_FILE}" >&2
  exit 1
fi
echo "Using system font ${FONT_FILE} (planner receives the family name only)"

echo
echo "=== Synthesize 12.0s mid-gray plate 320x240 @ 30 fps ==="
# Neutral plate far from the Brand Kit colors (primary 0xE63946,
# accent 0x457B9D, background 0x1D3557, text 0xF1FAEE).
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x3C3C3C:s=320x240:r=30:d=12" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p -an \
  "${WORKDIR}/src_plate.mp4"

if [[ ! -s "${WORKDIR}/src_plate.mp4" ]]; then
  echo "E2E FAIL: src_plate.mp4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/src_plate.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_delivery_bumpers.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_bumpers.dart <output-dir>');
    exit(2);
  }
  final outDir = Directory(args[0]);
  const planner = DeliveryBumperPlanner();
  final request = DeliveryBumperRequest(
    preset: DeliveryBumperPreset.youtubeStandard,
    title: 'Studio Daily',
    version: 'v1.2',
    date: '2026-12-04',
    speakers: [
      DeliveryBumperSpeaker(
        speakerId: 'ada',
        speakerName: 'Ada Lovelace',
        speakerTitle: 'Mathematician',
        appearanceStartMs: 4000,
        appearanceEndMs: 8000,
      ),
    ],
    brandKit: DeliveryBumperBrandKit.defaults,
    width: 320,
    height: 240,
    programDurationMs: 12000,
    safeInsets: DeliveryBumperSafeInsets.even10,
    frameRate: 30,
    intent: DeliveryBumperOutputIntent.export,
  );
  final plan = planner.plan(request);
  final preview = planner.plan(
    DeliveryBumperRequest(
      preset: request.preset,
      title: request.title,
      version: request.version,
      date: request.date,
      speakers: request.speakers,
      brandKit: request.brandKit,
      width: request.width,
      height: request.height,
      programDurationMs: request.programDurationMs,
      safeInsets: request.safeInsets,
      frameRate: request.frameRate,
      intent: DeliveryBumperOutputIntent.preview,
      generatePreviewFrame: true,
      previewFrameIndex: 30,
      includeSafeZoneGuide: true,
    ),
  );

  if (!plan.exportFilterGraph.contains('drawbox=') ||
      !plan.exportFilterGraph.contains('drawtext=') ||
      !plan.exportFilterGraph.contains('[vout]')) {
    stderr.writeln('E2E FAIL: export graph is missing drawbox/drawtext/[vout]');
    exit(1);
  }
  if (plan.exportFilterGraph != planner.plan(plan.request).exportFilterGraph) {
    stderr.writeln('E2E FAIL: export graph was not deterministic');
    exit(1);
  }
  if (plan.openBumper.startMs != 0 || plan.endCard.endMs != 12000) {
    stderr.writeln('E2E FAIL: unexpected bumper timing');
    exit(1);
  }

  File('${outDir.path}/export_filter_graph.txt')
      .writeAsStringSync(plan.exportFilterGraph);
  File('${outDir.path}/preview_filter_graph.txt')
      .writeAsStringSync(preview.filterGraph);
  File('${outDir.path}/plan.json').writeAsStringSync(plan.toCanonicalJson());
  File('${outDir.path}/plan.md').writeAsStringSync(plan.toMarkdown());
  File('${outDir.path}/plan.ass').writeAsStringSync(plan.assDocument);
  File('${outDir.path}/safe_zone.txt').writeAsStringSync(
    '${plan.safeZone.x} ${plan.safeZone.y} '
    '${plan.safeZone.width} ${plan.safeZone.height}',
  );
  File('${outDir.path}/open_plate.txt').writeAsStringSync(
    '${plan.openBumper.plate.x} ${plan.openBumper.plate.y} '
    '${plan.openBumper.plate.width} ${plan.openBumper.plate.height}',
  );
  final lower = plan.lowerThirds.single;
  File('${outDir.path}/lower_plate.txt').writeAsStringSync(
    '${lower.plate.x} ${lower.plate.y} '
    '${lower.plate.width} ${lower.plate.height}',
  );

  stdout.writeln('export_graph=${plan.exportFilterGraph}');
  stdout.writeln('open=${plan.openBumper.startMs}-${plan.openBumper.endMs}');
  stdout.writeln(
    'lower=${lower.visibleStartMs}-${lower.visibleEndMs}',
  );
  stdout.writeln('end=${plan.endCard.startMs}-${plan.endCard.endMs}');
  stdout.writeln(
    'safe_zone=${plan.safeZone.x},${plan.safeZone.y} '
    '${plan.safeZone.width}x${plan.safeZone.height}',
  );
}
DART

echo
echo "=== Run DeliveryBumperPlanner ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_bumpers.dart" \
  "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in export_filter_graph.txt preview_filter_graph.txt plan.json plan.md plan.ass safe_zone.txt lower_plate.txt; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: planner did not write ${name}" >&2
    exit 1
  fi
done

EXPORT_GRAPH="$(cat "${WORKDIR}/export_filter_graph.txt")"
PREVIEW_GRAPH="$(cat "${WORKDIR}/preview_filter_graph.txt")"

echo
echo "=== Composite export (12s, yuv420p) ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_plate.mp4" \
  -filter_complex "${EXPORT_GRAPH}" \
  -map "[vout]" -c:v libx264 -preset ultrafast -pix_fmt yuv420p -an \
  "${WORKDIR}/out_export.mp4"

echo "=== Composite preview still (frame 30 = 1.000s) ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_plate.mp4" \
  -filter_complex "${PREVIEW_GRAPH}" \
  -map "[vout]" -frames:v 1 -c:v png \
  "${WORKDIR}/out_preview.png"

mkdir -p "${WORKDIR}/frames"

# Input-seek after decode so timestamps match the enable windows.
# 1.00s = open bumper, 3.50s = clean body, 5.00s = lower third, 10.00s = end card.
for stamp in 1.00 3.50 5.00 10.00; do
  ffmpeg -y -hide_banner -loglevel error \
    -i "${WORKDIR}/out_export.mp4" \
    -ss "${stamp}" \
    -frames:v 1 -c:v png \
    "${WORKDIR}/frames/t${stamp}.png"
done

echo
echo "=== Probe output ==="
ffprobe -v error \
  -show_entries stream=width,height,nb_frames,avg_frame_rate,codec_name \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/out_export.mp4"

echo
echo "=== Measure timing, safe zone and brand-color hits ==="
python3 - "${WORKDIR}" << 'PY'
import sys
from pathlib import Path

from PIL import Image

work = Path(sys.argv[1])

PLATE = (60, 60, 60)          # 0x3C3C3C source
BRAND_BG = (29, 53, 87)       # 0x1D3557
BRAND_PRIMARY = (230, 57, 70) # 0xE63946
BRAND_ACCENT = (69, 123, 157) # 0x457B9D
BRAND_TEXT = (241, 250, 238)  # 0xF1FAEE
BRAND_COLORS = (BRAND_BG, BRAND_PRIMARY, BRAND_ACCENT, BRAND_TEXT)

def load(path):
    return Image.open(path).convert("RGB")

def parse_box(path):
    x, y, w, h = (int(v) for v in Path(path).read_text().split())
    return x, y, x + w, y + h

def pixels(im, box):
    cropped = im.crop(box)
    data = getattr(cropped, "get_flattened_data", None)
    if callable(data):
        return list(data())
    return list(cropped.getdata())

def dist(a, b):
    return (sum((a[i] - b[i]) ** 2 for i in range(3))) ** 0.5

def closest_brand(pix):
    return min(dist(pix, c) for c in BRAND_COLORS)

def hit_rate(im, box, target, tolerance):
    pix = pixels(im, box)
    if not pix:
        return 0.0
    return sum(1 for p in pix if dist(p, target) <= tolerance) / len(pix)

def outside_violation_rate(im, safe):
    w, h = im.size
    sx0, sy0, sx1, sy1 = safe
    total = 0
    bad = 0
    # Sample every pixel outside the safe rect (320x240 is small).
    flatten = getattr(im, "get_flattened_data", None)
    data = list(flatten()) if callable(flatten) else list(im.getdata())
    for y in range(h):
        for x in range(w):
            if sx0 <= x < sx1 and sy0 <= y < sy1:
                continue
            total += 1
            pix = data[y * w + x]
            # Overlay leaked outside the safe area if it is no longer plate gray
            # and is close to a Brand Kit color.
            if dist(pix, PLATE) > 18.0 and closest_brand(pix) <= 28.0:
                bad += 1
    return bad, total, (bad / total if total else 0.0)

def shrink(box, margin):
    x0, y0, x1, y1 = box
    return (x0 + margin, y0 + margin, x1 - margin, y1 - margin)

safe = parse_box(work / "safe_zone.txt")
open_plate = parse_box(work / "open_plate.txt")
lower_plate = parse_box(work / "lower_plate.txt")

frames = {
    "1.00": load(work / "frames/t1.00.png"),
    "3.50": load(work / "frames/t3.50.png"),
    "5.00": load(work / "frames/t5.00.png"),
    "10.00": load(work / "frames/t10.00.png"),
}

for stamp, im in frames.items():
    if im.size != (320, 240):
        sys.stderr.write(f"E2E FAIL: unexpected frame size at t={stamp}: {im.size}\n")
        sys.exit(1)

# Interior of the open/end plate, away from the accent bar and type.
open_sample = shrink(open_plate, 28)
# Interior of the lower-third plate, to the right of the accent bar.
lx0, ly0, lx1, ly1 = lower_plate
lower_sample = (lx0 + 20, ly0 + 4, lx1 - 8, ly1 - 4)

open_bg_rate = hit_rate(frames["1.00"], open_sample, BRAND_BG, 22.0)
clean_plate_rate = hit_rate(frames["3.50"], (0, 0, 320, 240), PLATE, 16.0)
clean_brand_rate = 1.0 - clean_plate_rate
lower_primary_rate = hit_rate(frames["5.00"], lower_sample, BRAND_PRIMARY, 28.0)
# Mid-body above the lower third should still be the source plate.
above_lower = (safe[0] + 8, safe[1] + 8, safe[2] - 8, lower_plate[1] - 8)
lower_off_body_rate = hit_rate(frames["5.00"], above_lower, PLATE, 16.0)
end_bg_rate = hit_rate(frames["10.00"], open_sample, BRAND_BG, 22.0)

# Timing negatives: the open plate must not be present mid-body or during the
# lower third (except the lower-third region itself), and the lower third
# must not be present during the open bumper or end card.
open_at_clean = hit_rate(frames["3.50"], open_sample, BRAND_BG, 22.0)
lower_at_open = hit_rate(frames["1.00"], lower_sample, BRAND_PRIMARY, 28.0)
lower_at_end = hit_rate(frames["10.00"], lower_sample, BRAND_PRIMARY, 28.0)
open_at_end_not_bg = 1.0 - hit_rate(frames["10.00"], open_sample, BRAND_BG, 22.0)

violations = {}
total_outside = 0
bad_outside = 0
for stamp, im in frames.items():
    bad, total, rate = outside_violation_rate(im, safe)
    violations[stamp] = (bad, total, rate)
    bad_outside += bad
    total_outside += total
safe_violation_rate = bad_outside / total_outside if total_outside else 0.0

preview = load(work / "out_preview.png")
preview_ok = preview.size == (320, 240)
preview_bg = hit_rate(preview, open_sample, BRAND_BG, 22.0) if preview_ok else 0.0

# Window presence as boolean metrics used in the summary line.
open_window_hit = 1.0 if open_bg_rate >= 0.85 else 0.0
clean_window_hit = 1.0 if clean_plate_rate >= 0.97 and open_at_clean < 0.05 else 0.0
lower_window_hit = 1.0 if lower_primary_rate >= 0.70 and lower_off_body_rate >= 0.90 else 0.0
end_window_hit = 1.0 if end_bg_rate >= 0.85 and lower_at_end < 0.15 else 0.0
timing_hit_rate = (open_window_hit + clean_window_hit + lower_window_hit + end_window_hit) / 4.0

print(f"frame_size=320x240")
print(f"frame_count={len(frames)}")
print(f"safe_zone={safe[0]},{safe[1]} {safe[2]-safe[0]}x{safe[3]-safe[1]}")
print(f"open_brand_bg_hit_rate={open_bg_rate:.6f}")
print(f"clean_plate_hit_rate={clean_plate_rate:.6f}")
print(f"clean_brand_leak_rate={clean_brand_rate:.6f}")
print(f"lower_third_primary_hit_rate={lower_primary_rate:.6f}")
print(f"lower_third_body_plate_hit_rate={lower_off_body_rate:.6f}")
print(f"end_brand_bg_hit_rate={end_bg_rate:.6f}")
print(f"open_present_at_clean={open_at_clean:.6f}")
print(f"lower_present_at_open={lower_at_open:.6f}")
print(f"lower_present_at_end={lower_at_end:.6f}")
print(f"safe_zone_outside_brand_pixels={bad_outside}")
print(f"safe_zone_outside_pixel_count={total_outside}")
print(f"safe_zone_violation_rate={safe_violation_rate:.6f}")
print(f"timing_window_hit_rate={timing_hit_rate:.6f}")
print(f"preview_frame_size={preview.size[0]}x{preview.size[1]}")
print(f"preview_brand_bg_hit_rate={preview_bg:.6f}")

failures = []
if open_bg_rate < 0.85:
    failures.append(f"open bumper brand-bg hit {open_bg_rate:.6f} < 0.85")
if clean_plate_rate < 0.97:
    failures.append(f"clean-body plate hit {clean_plate_rate:.6f} < 0.97")
if open_at_clean >= 0.05:
    failures.append(f"open bumper still visible at 3.50s ({open_at_clean:.6f})")
if lower_primary_rate < 0.70:
    failures.append(f"lower-third primary hit {lower_primary_rate:.6f} < 0.70")
if lower_off_body_rate < 0.90:
    failures.append(f"body above lower third {lower_off_body_rate:.6f} < 0.90")
if lower_at_open >= 0.20:
    failures.append(f"lower third visible during open ({lower_at_open:.6f})")
if end_bg_rate < 0.85:
    failures.append(f"end card brand-bg hit {end_bg_rate:.6f} < 0.85")
if lower_at_end >= 0.15:
    failures.append(f"lower third visible during end card ({lower_at_end:.6f})")
if safe_violation_rate > 0.002 or bad_outside > 8:
    failures.append(
        f"safe-zone violations {bad_outside}/{total_outside} "
        f"rate={safe_violation_rate:.6f}"
    )
if not preview_ok or preview_bg < 0.85:
    failures.append(f"preview brand-bg hit {preview_bg:.6f} < 0.85")
if failures:
    sys.stderr.write("E2E FAIL: " + "; ".join(failures) + "\n")
    sys.exit(1)

print("E2E OK")
print(
    "metrics "
    f"timing_window_hit_rate={timing_hit_rate:.6f} "
    f"open_brand_bg_hit_rate={open_bg_rate:.6f} "
    f"lower_third_primary_hit_rate={lower_primary_rate:.6f} "
    f"end_brand_bg_hit_rate={end_bg_rate:.6f} "
    f"clean_plate_hit_rate={clean_plate_rate:.6f} "
    f"safe_zone_outside_brand_pixels={bad_outside} "
    f"safe_zone_violation_rate={safe_violation_rate:.6f} "
    f"preview_brand_bg_hit_rate={preview_bg:.6f} "
    f"frame_size=320x240 "
    f"frame_count={len(frames)}"
)
PY
