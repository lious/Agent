#!/usr/bin/env bash
# Synthesize two 2.0 s 30 fps 320x240 solid-color clips (red / blue) with
# sine tones, run the Phase 24.02 EditTransitionPlanner, composite the
# planner's FFmpeg xfade / acrossfade graphs for all four built-in
# presets, and verify transition windows, midpoint mix, duration error
# and output frame size on extracted frames.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_edit_transitions_e2e.XXXXXX)"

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
echo "=== Synthesize 2.0s red / blue plates 320x240 @ 30 fps ==="
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xFF0000:s=320x240:r=30:d=2,format=rgb24" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=2" \
  -c:v ffv1 -pix_fmt rgb24 -c:a pcm_s16le \
  "${WORKDIR}/clip_a.mkv"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x0000FF:s=320x240:r=30:d=2,format=rgb24" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=2" \
  -c:v ffv1 -pix_fmt rgb24 -c:a pcm_s16le \
  "${WORKDIR}/clip_b.mkv"

for name in clip_a.mkv clip_b.mkv; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: ${name} is missing or empty" >&2
    exit 1
  fi
done

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/clip_a.mkv"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_edit_transitions.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_edit_transitions.dart <output-dir>');
    exit(2);
  }
  final outDir = Directory(args[0]);
  const planner = EditTransitionPlanner();
  final clips = [
    EditTransitionClip(id: 'clip_a', inPoint: 0.0, outPoint: 2.0),
    EditTransitionClip(id: 'clip_b', inPoint: 0.0, outPoint: 2.0),
  ];

  for (final preset in EditTransitionPreset.builtInPresets) {
    final exportPlan = planner.plan(
      EditTransitionRequest(
        preset: preset,
        clips: clips,
        width: 320,
        height: 240,
        frameRate: 30,
        intent: EditTransitionOutputIntent.export,
        includeAudio: true,
        generatePreviewFrame: false,
      ),
    );
    final previewPlan = planner.plan(
      EditTransitionRequest(
        preset: preset,
        clips: clips,
        width: 320,
        height: 240,
        frameRate: 30,
        intent: EditTransitionOutputIntent.preview,
        includeAudio: false,
        generatePreviewFrame: false,
      ),
    );
    File('${outDir.path}/${preset.id}_export.graph')
        .writeAsStringSync(exportPlan.exportFilterGraph);
    File('${outDir.path}/${preset.id}_preview.graph')
        .writeAsStringSync(previewPlan.previewFilterGraph);
    File('${outDir.path}/${preset.id}_meta.txt').writeAsStringSync(
      [
        'preset=${preset.id}',
        'transition=${preset.transition.id}',
        'applied=${exportPlan.appliedDurationSeconds}',
        'output=${exportPlan.outputDurationSeconds}',
        'offset=${exportPlan.seams.single.offsetSeconds}',
        'start=${exportPlan.seams.single.startSeconds}',
        'mid=${exportPlan.seams.single.midpointSeconds}',
        'end=${exportPlan.seams.single.endSeconds}',
        'width=320',
        'height=240',
        'frameRate=30.0',
      ].join('\n'),
    );
  }

  final still = planner.plan(
    EditTransitionRequest(
      preset: EditTransitionPreset.youtubeDissolve,
      clips: clips,
      width: 320,
      height: 240,
      frameRate: 30,
      intent: EditTransitionOutputIntent.preview,
      includeAudio: false,
      generatePreviewFrame: true,
      previewFrameIndex: 0,
    ),
  );
  File('${outDir.path}/youtube_dissolve_still.graph')
      .writeAsStringSync(still.previewFilterGraph);
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_edit_transitions.dart" \
  "${WORKDIR}")

echo
echo "=== Render export (yuv420p) and preview (rgb24) for each preset ==="
PRESETS=(youtube_dissolve film_dip_black social_whip_cut podcast_soft_fade)
for preset in "${PRESETS[@]}"; do
  export_graph="$(cat "${WORKDIR}/${preset}_export.graph")"
  preview_graph="$(cat "${WORKDIR}/${preset}_preview.graph")"
  ffmpeg -y -hide_banner -loglevel error \
    -i "${WORKDIR}/clip_a.mkv" \
    -i "${WORKDIR}/clip_b.mkv" \
    -filter_complex "${export_graph}" \
    -map "[vout]" -map "[aout]" \
    -c:v libx264 -preset ultrafast -crf 0 -pix_fmt yuv420p \
    -c:a aac -shortest \
    "${WORKDIR}/out_${preset}_export.mp4"

  ffmpeg -y -hide_banner -loglevel error \
    -i "${WORKDIR}/clip_a.mkv" \
    -i "${WORKDIR}/clip_b.mkv" \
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
  -i "${WORKDIR}/clip_a.mkv" \
  -i "${WORKDIR}/clip_b.mkv" \
  -filter_complex "$(cat "${WORKDIR}/youtube_dissolve_still.graph")" \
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

# Per-preset sample stamps written for Python.
cat > "${WORKDIR}/stamps.txt" << 'STAMPS'
youtube_dissolve pre=0.80 mid=1.60 post=2.40 trough=
film_dip_black pre=0.20 mid=1.25 post=2.20 trough=0.80
social_whip_cut pre=1.50 mid=1.90 post=2.20 trough=
podcast_soft_fade pre=1.20 mid=1.80 post=2.20 trough=
STAMPS

echo
echo "=== Extract preview frames at pre / mid / post (and trough) ==="
while read -r line; do
  [[ -z "${line}" ]] && continue
  preset="${line%% *}"
  rest="${line#* }"
  mkdir -p "${WORKDIR}/frames_${preset}"
  for pair in ${rest}; do
    key="${pair%%=*}"
    stamp="${pair#*=}"
    [[ -z "${stamp}" ]] && continue
    ffmpeg -y -hide_banner -loglevel error \
      -i "${WORKDIR}/out_${preset}_preview.mkv" \
      -ss "${stamp}" -frames:v 1 -c:v png \
      "${WORKDIR}/frames_${preset}/${key}.png"
  done
done < "${WORKDIR}/stamps.txt"

echo
echo "=== Write duration / frame-count sidecars ==="
for preset in "${PRESETS[@]}"; do
  ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1     "${WORKDIR}/out_${preset}_export.mp4" > "${WORKDIR}/duration_${preset}.txt"
  # Prefer nb_read_frames via a counted decode; fall back to nb_frames.
  frames="$(ffprobe -v error -count_frames -select_streams v:0     -show_entries stream=nb_read_frames -of default=nw=1:nk=1     "${WORKDIR}/out_${preset}_export.mp4")"
  if [[ -z "${frames}" || "${frames}" == "N/A" ]]; then
    frames="$(ffprobe -v error -select_streams v:0       -show_entries stream=nb_frames -of default=nw=1:nk=1       "${WORKDIR}/out_${preset}_export.mp4")"
  fi
  printf '%s\n' "${frames}" > "${WORKDIR}/nb_frames_${preset}.txt"
  echo "${preset} duration=$(cat "${WORKDIR}/duration_${preset}.txt") frames=${frames}"
done

echo
echo "=== Measure transition windows, midpoint mix, duration and size ==="
python3 - "${WORKDIR}" << 'PY'
import sys
from pathlib import Path

from PIL import Image

work = Path(sys.argv[1])

RED = (255, 0, 0)
BLUE = (0, 0, 255)
PURPLE = (127, 0, 127)
BLACK = (0, 0, 0)

PRESETS = {
    "youtube_dissolve": {
        "kind": "fade",
        "expected_duration": 3.20,
        "expected_frames": 96,
    },
    "film_dip_black": {
        "kind": "fadeblack",
        "expected_duration": 2.50,
        "expected_frames": 75,
    },
    "social_whip_cut": {
        "kind": "slideleft",
        "expected_duration": 3.80,
        "expected_frames": 114,
    },
    "podcast_soft_fade": {
        "kind": "fade",
        "expected_duration": 3.60,
        "expected_frames": 108,
    },
}

LEFT_BOX = (20, 40, 120, 200)
RIGHT_BOX = (200, 40, 300, 200)
FULL_BOX = (0, 0, 320, 240)
CENTER_BOX = (80, 60, 240, 180)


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


def luma(rgb):
    return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]


def hit_rate(im, box, target, tolerance):
    total = 0
    hits = 0
    for pix in pixels(im, box):
        total += 1
        if dist(pix, target) <= tolerance:
            hits += 1
    return hits / total if total else 0.0


def probe_duration(path):
    # filled by the shell via sidecar files written below? We parse
    # ffprobe files if present; otherwise read meta + a duration sidecar.
    text = path.read_text()
    for line in text.splitlines():
        if line.startswith("duration="):
            return float(line.split("=", 1)[1])
        if line.startswith("value="):
            return float(line.split("=", 1)[1])
    raise RuntimeError(f"no duration in {path}")


def read_meta(preset):
    meta = {}
    for line in (work / f"{preset}_meta.txt").read_text().splitlines():
        key, value = line.split("=", 1)
        meta[key] = value
    return meta


failures = []
metrics = {}
frame_size = None
frame_count_total = 0

for preset, spec in PRESETS.items():
    frame_dir = work / f"frames_{preset}"
    pre = load(frame_dir / "pre.png")
    mid = load(frame_dir / "mid.png")
    post = load(frame_dir / "post.png")
    for label, im in (("pre", pre), ("mid", mid), ("post", post)):
        if im.size != (320, 240):
            failures.append(f"{preset} {label} size {im.size} != 320x240")
    frame_size = pre.size
    frame_count_total += 3

    pre_red = hit_rate(pre, FULL_BOX, RED, 12.0)
    post_blue = hit_rate(post, FULL_BOX, BLUE, 12.0)
    metrics[f"{preset}_pre_red_hit_rate"] = pre_red
    metrics[f"{preset}_post_blue_hit_rate"] = post_blue
    if pre_red < 0.95:
        failures.append(f"{preset} pre red {pre_red:.6f} < 0.95")
    if post_blue < 0.95:
        failures.append(f"{preset} post blue {post_blue:.6f} < 0.95")

    kind = spec["kind"]
    if kind == "fade":
        mid_mix = hit_rate(mid, FULL_BOX, PURPLE, 18.0)
        metrics[f"{preset}_mid_mix_hit_rate"] = mid_mix
        if mid_mix < 0.90:
            failures.append(f"{preset} mid mix {mid_mix:.6f} < 0.90")
    elif kind == "fadeblack":
        trough = load(frame_dir / "trough.png")
        if trough.size != (320, 240):
            failures.append(f"{preset} trough size {trough.size} != 320x240")
        frame_count_total += 1
        trough_black = hit_rate(trough, CENTER_BOX, BLACK, 18.0)
        mid_luma = luma(avg(mid, CENTER_BOX))
        red_luma = luma(RED)
        blue_luma = luma(BLUE)
        metrics[f"{preset}_trough_black_hit_rate"] = trough_black
        metrics[f"{preset}_mid_luma"] = mid_luma
        if trough_black < 0.90:
            failures.append(
                f"{preset} trough black {trough_black:.6f} < 0.90"
            )
        if mid_luma >= min(red_luma, blue_luma):
            failures.append(
                f"{preset} mid luma {mid_luma:.3f} is not a dip "
                f"(min source {min(red_luma, blue_luma):.3f})"
            )
    elif kind == "slideleft":
        left_red = hit_rate(mid, LEFT_BOX, RED, 12.0)
        right_blue = hit_rate(mid, RIGHT_BOX, BLUE, 12.0)
        metrics[f"{preset}_mid_left_red_hit_rate"] = left_red
        metrics[f"{preset}_mid_right_blue_hit_rate"] = right_blue
        if left_red < 0.95:
            failures.append(f"{preset} mid left red {left_red:.6f} < 0.95")
        if right_blue < 0.95:
            failures.append(
                f"{preset} mid right blue {right_blue:.6f} < 0.95"
            )

    duration_path = work / f"duration_{preset}.txt"
    duration = float(duration_path.read_text().strip())
    expected = spec["expected_duration"]
    duration_error = abs(duration - expected)
    metrics[f"{preset}_duration"] = duration
    metrics[f"{preset}_duration_error"] = duration_error
    if duration_error > 0.05:
        failures.append(
            f"{preset} duration error {duration_error:.6f}s > 0.05s "
            f"(got {duration:.6f}, expected {expected:.3f})"
        )

    nb_path = work / f"nb_frames_{preset}.txt"
    nb_frames = int(nb_path.read_text().strip())
    metrics[f"{preset}_nb_frames"] = nb_frames
    if abs(nb_frames - spec["expected_frames"]) > 1:
        failures.append(
            f"{preset} nb_frames {nb_frames} != {spec['expected_frames']}±1"
        )

still = load(work / "out_preview_still.png")
still_ok = still.size == (320, 240)
still_red = hit_rate(still, FULL_BOX, RED, 12.0) if still_ok else 0.0
metrics["preview_still_red_hit_rate"] = still_red
if not still_ok or still_red < 0.95:
    failures.append(f"preview still red {still_red:.6f} < 0.95")

# Timing window hit-rate: pre is outgoing, post is incoming, midpoint
# check passed (counted as a window hit when its specific metric passed).
window_hits = 0
window_total = 0
for preset, spec in PRESETS.items():
    window_total += 3
    if metrics[f"{preset}_pre_red_hit_rate"] >= 0.95:
        window_hits += 1
    if metrics[f"{preset}_post_blue_hit_rate"] >= 0.95:
        window_hits += 1
    if spec["kind"] == "fade":
        if metrics[f"{preset}_mid_mix_hit_rate"] >= 0.90:
            window_hits += 1
    elif spec["kind"] == "fadeblack":
        if metrics[f"{preset}_trough_black_hit_rate"] >= 0.90:
            window_hits += 1
    elif spec["kind"] == "slideleft":
        if (
            metrics[f"{preset}_mid_left_red_hit_rate"] >= 0.95
            and metrics[f"{preset}_mid_right_blue_hit_rate"] >= 0.95
        ):
            window_hits += 1

timing_hit_rate = window_hits / window_total if window_total else 0.0
max_duration_error = max(
    metrics[f"{preset}_duration_error"] for preset in PRESETS
)

print(f"frame_size={frame_size[0]}x{frame_size[1]}")
print(f"sampled_frame_count={frame_count_total}")
print(f"timing_window_hit_rate={timing_hit_rate:.6f}")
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
    f"timing_window_hit_rate={timing_hit_rate:.6f} "
    f"max_duration_error_seconds={max_duration_error:.6f} "
    f"preview_still_red_hit_rate={still_red:.6f} "
    f"frame_size={frame_size[0]}x{frame_size[1]} "
    f"sampled_frame_count={frame_count_total}"
)
PY
