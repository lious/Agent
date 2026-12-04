#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 16:9 (320x180) three-band plate (red / green /
# blue) plus a 1:1 (180x180) crop of it, run the Phase 25.01
# SocialFitPlanner, composite the planner's FFmpeg scale / crop / pad /
# boxblur graphs, and verify exact output size, unchanged duration, and
# pad / crop / blur-fill pixel hits.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_social_fit_e2e.XXXXXX)"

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
echo "=== Synthesize 2.0s 16:9 320x180 RGB bands and a 180x180 1:1 plate ==="
# Left 160px red, right 160px blue so a 9:16 cover crop (x=110,w=100)
# spans both colors and the blur-fill bars are mixed, not a flat field.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xFF0000:s=160x180:r=30:d=2,format=rgb24" \
  -f lavfi -i "color=c=0x0000FF:s=160x180:r=30:d=2,format=rgb24" \
  -filter_complex "[0:v][1:v]hstack=inputs=2,format=rgb24[vout]" \
  -map "[vout]" -c:v ffv1 -pix_fmt rgb24 -an \
  "${WORKDIR}/src_16x9.mkv"

ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_16x9.mkv" \
  -filter_complex "[0:v]crop=180:180:70:0,format=rgb24[vout]" \
  -map "[vout]" -c:v ffv1 -pix_fmt rgb24 -an \
  "${WORKDIR}/src_1x1.mkv"

for name in src_16x9.mkv src_1x1.mkv; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: ${name} is missing or empty" >&2
    exit 1
  fi
done

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/src_16x9.mkv"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_social_fit.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_social_fit.dart <output-dir>');
    exit(2);
  }
  final outDir = Directory(args[0]);
  const planner = SocialFitPlanner();

  void writePlan(String stem, SocialFitPlan plan) {
    File('${outDir.path}/${stem}_export.graph')
        .writeAsStringSync(plan.exportFilterGraph);
    File('${outDir.path}/${stem}_preview.graph')
        .writeAsStringSync(plan.previewFilterGraph);
    final layout = plan.layout;
    File('${outDir.path}/${stem}_meta.txt').writeAsStringSync(
      [
        'preset=${plan.request.preset.id}',
        'mode=${plan.mode.id}',
        'source=${plan.request.sourceSizeToken}',
        'output=${plan.request.sizeToken}',
        'duration=${plan.outputDurationSeconds}',
        'frameRate=${plan.request.frameRate}',
        'contentX=${layout.contentRect.x}',
        'contentY=${layout.contentRect.y}',
        'contentW=${layout.contentRect.width}',
        'contentH=${layout.contentRect.height}',
        'padLeft=${layout.padLeft}',
        'padRight=${layout.padRight}',
        'padTop=${layout.padTop}',
        'padBottom=${layout.padBottom}',
        'coverX=${layout.coverCrop.x}',
        'coverY=${layout.coverCrop.y}',
        'coverW=${layout.coverCrop.width}',
        'coverH=${layout.coverCrop.height}',
        'usedReframeWindow=${layout.usedReframeWindow}',
        'blurRadius=${plan.appliedBlurLumaRadius}',
        'blurPower=${plan.appliedBlurLumaPower}',
      ].join('\n'),
    );
  }

  writePlan(
    'shorts_blur_fill',
    planner.plan(
      SocialFitRequest(
        preset: SocialFitPreset.shortsBlurFill,
        sourceWidth: 320,
        sourceHeight: 180,
        width: 180,
        height: 320,
        durationSeconds: 2.0,
        frameRate: 30,
        intent: SocialFitOutputIntent.export,
        generatePreviewFrame: false,
      ),
    ),
  );

  writePlan(
    'youtube_letterbox',
    planner.plan(
      SocialFitRequest(
        preset: SocialFitPreset.youtubeLetterbox,
        sourceWidth: 180,
        sourceHeight: 180,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 30,
        intent: SocialFitOutputIntent.export,
        generatePreviewFrame: false,
      ),
    ),
  );

  writePlan(
    'feed_center_crop',
    planner.plan(
      SocialFitRequest(
        preset: SocialFitPreset.feedCenterCrop,
        sourceWidth: 320,
        sourceHeight: 180,
        width: 180,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 30,
        intent: SocialFitOutputIntent.export,
        generatePreviewFrame: false,
      ),
    ),
  );

  writePlan(
    'square_pad',
    planner.plan(
      SocialFitRequest(
        preset: SocialFitPreset.squarePad,
        sourceWidth: 320,
        sourceHeight: 180,
        width: 320,
        height: 320,
        durationSeconds: 2.0,
        frameRate: 30,
        intent: SocialFitOutputIntent.export,
        generatePreviewFrame: false,
      ),
    ),
  );

  final still = planner.plan(
    SocialFitRequest(
      preset: SocialFitPreset.youtubeLetterbox,
      sourceWidth: 320,
      sourceHeight: 180,
      width: 320,
      height: 180,
      durationSeconds: 2.0,
      frameRate: 30,
      intent: SocialFitOutputIntent.preview,
      generatePreviewFrame: true,
      previewFrameIndex: 0,
    ),
  );
  File('${outDir.path}/youtube_letterbox_passthrough_preview.graph')
      .writeAsStringSync(still.previewFilterGraph);
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_social_fit.dart" \
  "${WORKDIR}")

echo
echo "=== Render export (yuv420p) and preview (rgb24) for each preset ==="
# youtube_letterbox is rendered from the 1:1 plate into 16:9 (pillarbox).
# The other three presets consume the 16:9 three-band source.
declare -A INPUTS=(
  [shorts_blur_fill]="${WORKDIR}/src_16x9.mkv"
  [youtube_letterbox]="${WORKDIR}/src_1x1.mkv"
  [feed_center_crop]="${WORKDIR}/src_16x9.mkv"
  [square_pad]="${WORKDIR}/src_16x9.mkv"
)
PRESETS=(shorts_blur_fill youtube_letterbox feed_center_crop square_pad)

for preset in "${PRESETS[@]}"; do
  export_graph="$(cat "${WORKDIR}/${preset}_export.graph")"
  preview_graph="$(cat "${WORKDIR}/${preset}_preview.graph")"
  input="${INPUTS[${preset}]}"
  echo "--- ${preset} export graph ---"
  echo "${export_graph}"

  ffmpeg -y -hide_banner -loglevel error \
    -i "${input}" \
    -filter_complex "${export_graph}" \
    -map "[vout]" \
    -c:v libx264 -preset ultrafast -crf 0 -pix_fmt yuv420p -an \
    "${WORKDIR}/out_${preset}_export.mp4"

  ffmpeg -y -hide_banner -loglevel error \
    -i "${input}" \
    -filter_complex "${preview_graph}" \
    -map "[vout]" \
    -c:v ffv1 -pix_fmt rgb24 -an \
    "${WORKDIR}/out_${preset}_preview.mkv"

  if [[ ! -s "${WORKDIR}/out_${preset}_export.mp4" || ! -s "${WORKDIR}/out_${preset}_preview.mkv" ]]; then
    echo "E2E FAIL: missing render for ${preset}" >&2
    exit 1
  fi
done

ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_16x9.mkv" \
  -filter_complex "$(cat "${WORKDIR}/youtube_letterbox_passthrough_preview.graph")" \
  -map "[vout]" -frames:v 1 -c:v png \
  "${WORKDIR}/out_preview_still.png"

echo
echo "=== Probe export streams ==="
for preset in "${PRESETS[@]}"; do
  echo "--- ${preset} ---"
  ffprobe -v error \
    -show_entries stream=width,height,nb_frames,avg_frame_rate,codec_type \
    -show_entries format=duration \
    -of default=nw=1 "${WORKDIR}/out_${preset}_export.mp4"
done

echo
echo "=== Extract mid-duration preview frames ==="
for preset in "${PRESETS[@]}"; do
  mkdir -p "${WORKDIR}/frames_${preset}"
  ffmpeg -y -hide_banner -loglevel error \
    -i "${WORKDIR}/out_${preset}_preview.mkv" \
    -ss 1.0 -frames:v 1 -c:v png \
    "${WORKDIR}/frames_${preset}/mid.png"
done

echo
echo "=== Write duration / frame-count sidecars ==="
for preset in "${PRESETS[@]}"; do
  ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 \
    "${WORKDIR}/out_${preset}_export.mp4" > "${WORKDIR}/duration_${preset}.txt"
  frames="$(ffprobe -v error -count_frames -select_streams v:0 \
    -show_entries stream=nb_read_frames -of default=nw=1:nk=1 \
    "${WORKDIR}/out_${preset}_export.mp4")"
  if [[ -z "${frames}" || "${frames}" == "N/A" ]]; then
    frames="$(ffprobe -v error -select_streams v:0 \
      -show_entries stream=nb_frames -of default=nw=1:nk=1 \
      "${WORKDIR}/out_${preset}_export.mp4")"
  fi
  printf '%s\n' "${frames}" > "${WORKDIR}/nb_frames_${preset}.txt"
  echo "${preset} duration=$(cat "${WORKDIR}/duration_${preset}.txt") frames=${frames}"
done

echo
echo "=== Measure exact size, duration and pad / crop / blur-fill hits ==="
python3 - "${WORKDIR}" << 'PY'
import sys
from pathlib import Path

from PIL import Image

work = Path(sys.argv[1])

RED = (255, 0, 0)
BLUE = (0, 0, 255)
BLACK = (0, 0, 0)

PRESETS = {
    "shorts_blur_fill": {"size": (180, 320), "expected_frames": 60},
    "youtube_letterbox": {"size": (320, 180), "expected_frames": 60},
    "feed_center_crop": {"size": (180, 180), "expected_frames": 60},
    "square_pad": {"size": (320, 320), "expected_frames": 60},
}

EXPECTED_DURATION = 2.0


def load(path):
    return Image.open(path).convert("RGB")


def pixels(im, box):
    cropped = im.crop(box)
    data = getattr(cropped, "get_flattened_data", None)
    if callable(data):
        return list(data())
    return list(cropped.getdata())


def dist(a, b):
    return (sum((a[i] - b[i]) ** 2 for i in range(3))) ** 0.5


def hit_rate(im, box, target, tolerance):
    total = 0
    hits = 0
    for pix in pixels(im, box):
        total += 1
        if dist(pix, target) <= tolerance:
            hits += 1
    return hits / total if total else 0.0


def luma(rgb):
    return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]


def avg(im, box):
    pix = pixels(im, box)
    n = len(pix)
    return tuple(sum(c[i] for c in pix) / n for i in range(3))


def variance(im, box):
    pix = pixels(im, box)
    mean = tuple(sum(c[i] for c in pix) / len(pix) for i in range(3))
    return sum(dist(p, mean) ** 2 for p in pix) / len(pix)


def read_meta(preset):
    meta = {}
    for line in (work / f"{preset}_meta.txt").read_text().splitlines():
        key, value = line.split("=", 1)
        meta[key] = value
    return meta


failures = []
metrics = {}
sampled = 0
exact_size_hits = 0

for preset, spec in PRESETS.items():
    mid = load(work / f"frames_{preset}" / "mid.png")
    expected_size = spec["size"]
    size_ok = mid.size == expected_size
    metrics[f"{preset}_width"] = mid.size[0]
    metrics[f"{preset}_height"] = mid.size[1]
    if size_ok:
        exact_size_hits += 1
    else:
        failures.append(
            f"{preset} size {mid.size} != {expected_size[0]}x{expected_size[1]}"
        )
    sampled += 1

    duration = float((work / f"duration_{preset}.txt").read_text().strip())
    duration_error = abs(duration - EXPECTED_DURATION)
    metrics[f"{preset}_duration"] = duration
    metrics[f"{preset}_duration_error"] = duration_error
    if duration_error > 0.05:
        failures.append(
            f"{preset} duration error {duration_error:.6f}s > 0.05s "
            f"(got {duration:.6f}, expected {EXPECTED_DURATION:.3f})"
        )

    nb_frames = int((work / f"nb_frames_{preset}.txt").read_text().strip())
    metrics[f"{preset}_nb_frames"] = nb_frames
    if abs(nb_frames - spec["expected_frames"]) > 1:
        failures.append(
            f"{preset} nb_frames {nb_frames} != {spec['expected_frames']}±1"
        )

    if preset == "youtube_letterbox":
        # 1:1 180x180 plate pillarboxed into 320x180 at x=70.
        # The 1:1 plate is a crop of the 16:9 red/blue plate at x=70,
        # so 90px red then 90px blue.
        left_pad = hit_rate(mid, (0, 0, 70, 180), BLACK, 12.0)
        right_pad = hit_rate(mid, (250, 0, 320, 180), BLACK, 12.0)
        content_red = hit_rate(mid, (80, 20, 140, 160), RED, 12.0)
        content_blue = hit_rate(mid, (180, 20, 240, 160), BLUE, 12.0)
        metrics["youtube_letterbox_left_pad_black_hit_rate"] = left_pad
        metrics["youtube_letterbox_right_pad_black_hit_rate"] = right_pad
        metrics["youtube_letterbox_content_red_hit_rate"] = content_red
        metrics["youtube_letterbox_content_blue_hit_rate"] = content_blue
        if left_pad < 0.95:
            failures.append(f"youtube_letterbox left pad {left_pad:.6f} < 0.95")
        if right_pad < 0.95:
            failures.append(
                f"youtube_letterbox right pad {right_pad:.6f} < 0.95"
            )
        if content_red < 0.95:
            failures.append(
                f"youtube_letterbox content red {content_red:.6f} < 0.95"
            )
        if content_blue < 0.95:
            failures.append(
                f"youtube_letterbox content blue {content_blue:.6f} < 0.95"
            )

    elif preset == "square_pad":
        # 16:9 320x180 letterboxed into 320x320 at y=70.
        top_pad = hit_rate(mid, (0, 0, 320, 70), BLACK, 12.0)
        bottom_pad = hit_rate(mid, (0, 250, 320, 320), BLACK, 12.0)
        left_red = hit_rate(mid, (4, 80, 150, 240), RED, 16.0)
        right_blue = hit_rate(mid, (170, 80, 316, 240), BLUE, 16.0)
        metrics["square_pad_top_pad_black_hit_rate"] = top_pad
        metrics["square_pad_bottom_pad_black_hit_rate"] = bottom_pad
        metrics["square_pad_content_red_hit_rate"] = left_red
        metrics["square_pad_content_blue_hit_rate"] = right_blue
        if top_pad < 0.95:
            failures.append(f"square_pad top pad {top_pad:.6f} < 0.95")
        if bottom_pad < 0.95:
            failures.append(f"square_pad bottom pad {bottom_pad:.6f} < 0.95")
        if left_red < 0.95:
            failures.append(f"square_pad content red {left_red:.6f} < 0.95")
        if right_blue < 0.95:
            failures.append(f"square_pad content blue {right_blue:.6f} < 0.95")

    elif preset == "feed_center_crop":
        # Cover crop x=70 w=180 of 320x180: 90px red then 90px blue.
        left_red = hit_rate(mid, (0, 20, 80, 160), RED, 16.0)
        right_blue = hit_rate(mid, (100, 20, 180, 160), BLUE, 16.0)
        metrics["feed_center_crop_left_red_hit_rate"] = left_red
        metrics["feed_center_crop_right_blue_hit_rate"] = right_blue
        if left_red < 0.95:
            failures.append(
                f"feed_center_crop left red {left_red:.6f} < 0.95"
            )
        if right_blue < 0.95:
            failures.append(
                f"feed_center_crop right blue {right_blue:.6f} < 0.95"
            )

    elif preset == "shorts_blur_fill":
        # Fitted content is 180x100 at y=110. Horizontal scale 180/320.
        # Red 0-90, blue 90-180 in the sharp band. Cover crop x=110,w=100
        # spans the red/blue seam, so the blur bars are mixed, not black.
        sharp_red = hit_rate(mid, (4, 120, 80, 200), RED, 24.0)
        sharp_blue = hit_rate(mid, (100, 120, 176, 200), BLUE, 24.0)
        top_bar = (0, 0, 180, 100)
        bottom_bar = (0, 220, 180, 320)
        top_black = hit_rate(mid, top_bar, BLACK, 12.0)
        bottom_black = hit_rate(mid, bottom_bar, BLACK, 12.0)
        top_var = variance(mid, top_bar)
        bottom_var = variance(mid, bottom_bar)
        metrics["shorts_blur_fill_sharp_red_hit_rate"] = sharp_red
        metrics["shorts_blur_fill_sharp_blue_hit_rate"] = sharp_blue
        metrics["shorts_blur_fill_top_bar_black_hit_rate"] = top_black
        metrics["shorts_blur_fill_bottom_bar_black_hit_rate"] = bottom_black
        metrics["shorts_blur_fill_top_bar_variance"] = top_var
        metrics["shorts_blur_fill_bottom_bar_variance"] = bottom_var
        if sharp_red < 0.90:
            failures.append(
                f"shorts_blur_fill sharp red {sharp_red:.6f} < 0.90"
            )
        if sharp_blue < 0.90:
            failures.append(
                f"shorts_blur_fill sharp blue {sharp_blue:.6f} < 0.90"
            )
        # Blur fill must not be a solid black letterbox.
        if top_black > 0.20:
            failures.append(
                f"shorts_blur_fill top bar looks like a black pad "
                f"(black hit {top_black:.6f} > 0.20)"
            )
        if bottom_black > 0.20:
            failures.append(
                f"shorts_blur_fill bottom bar looks like a black pad "
                f"(black hit {bottom_black:.6f} > 0.20)"
            )
        if top_var <= 10.0:
            failures.append(
                f"shorts_blur_fill top bar variance {top_var:.3f} <= 10 "
                "(expected a mixed blur)"
            )
        if bottom_var <= 10.0:
            failures.append(
                f"shorts_blur_fill bottom bar variance {bottom_var:.3f} <= 10 "
                "(expected a mixed blur)"
            )

still = load(work / "out_preview_still.png")
still_ok = still.size == (320, 180)
still_red = hit_rate(still, (4, 20, 150, 160), RED, 12.0) if still_ok else 0.0
still_blue = hit_rate(still, (170, 20, 316, 160), BLUE, 12.0) if still_ok else 0.0
metrics["preview_still_red_hit_rate"] = still_red
metrics["preview_still_blue_hit_rate"] = still_blue
if not still_ok:
    failures.append(f"preview still size {still.size} != 320x180")
elif still_red < 0.95 or still_blue < 0.95:
    failures.append(
        f"preview still red {still_red:.6f} / blue {still_blue:.6f} < 0.95"
    )
sampled += 1
if still_ok:
    exact_size_hits += 1

max_duration_error = max(
    metrics[f"{preset}_duration_error"] for preset in PRESETS
)
exact_size_rate = exact_size_hits / sampled if sampled else 0.0

print(f"sampled_frame_count={sampled}")
print(f"exact_target_size_hit_rate={exact_size_rate:.6f}")
print(f"max_duration_error_seconds={max_duration_error:.6f}")
for key in sorted(metrics):
    value = metrics[key]
    if isinstance(value, float):
        print(f"{key}={value:.6f}")
    else:
        print(f"{key}={value}")

if failures:
    sys.stderr.write("E2E FAIL: " + "; ".join(failures) + "\n")
    sys.exit(1)

print("E2E OK")
print(
    "metrics "
    f"exact_target_size_hit_rate={exact_size_rate:.6f} "
    f"max_duration_error_seconds={max_duration_error:.6f} "
    f"youtube_letterbox_left_pad_black_hit_rate="
    f"{metrics['youtube_letterbox_left_pad_black_hit_rate']:.6f} "
    f"square_pad_top_pad_black_hit_rate="
    f"{metrics['square_pad_top_pad_black_hit_rate']:.6f} "
    f"feed_center_crop_left_red_hit_rate="
    f"{metrics['feed_center_crop_left_red_hit_rate']:.6f} "
    f"shorts_blur_fill_sharp_red_hit_rate="
    f"{metrics['shorts_blur_fill_sharp_red_hit_rate']:.6f} "
    f"shorts_blur_fill_top_bar_black_hit_rate="
    f"{metrics['shorts_blur_fill_top_bar_black_hit_rate']:.6f} "
    f"sampled_frame_count={sampled}"
)
PY
