#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 640x360 plate with a high-frequency
# checker in a known rectangle, a green control patch outside it, and
# a 440 Hz tone. Run the Increment 25.02 PrivacyBlurPlanner, apply the
# planned crop + boxblur/geq + overlay graph with real FFmpeg 7.1.5,
# and verify that the cover is visible only inside the rectangle and
# only inside the time window. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_privacy_blur_e2e.XXXXXX)"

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
echo "=== Synthesize 8.0s source (checker privacy box + green control patch) ==="
# Background 0x2A4A70, 8x8 red/yellow checker in 80,60 192x128,
# solid green control patch at 400,200 80x80, 440 Hz sine.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x2A4A70:s=640x360:r=30:d=8" \
  -f lavfi -i "color=c=0xE02020:s=192x128:r=30:d=8,format=gbrp,geq=r='if(mod(floor(X/8)+floor(Y/8)\,2),224,32)':g='if(mod(floor(X/8)+floor(Y/8)\,2),32,200)':b=32:interpolation=nearest,format=yuv420p" \
  -f lavfi -i "color=c=0x20C060:s=80x80:r=30:d=8" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=8" \
  -filter_complex "[0:v][1:v]overlay=80:60[tmp];[tmp][2:v]overlay=400:200,format=yuv420p[v]" \
  -map "[v]" -map 3:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  "${WORKDIR}/src.mp4"

if [[ ! -s "${WORKDIR}/src.mp4" ]]; then
  echo "E2E FAIL: src.mp4 is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames,duration \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/src.mp4"

echo
echo "=== Compile privacy blur plans ==="
cat > "${WORKDIR}/compile_privacy_blur.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_privacy_blur.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = PrivacyBlurPlanner();
  final region = PrivacyBlurRegion(
    id: 'checker',
    rect: PrivacyBlurRect(x: 80, y: 60, width: 192, height: 128),
    startMs: 2000,
    endMs: 6000,
    coordinateSpace: PrivacyBlurCoordinateSpace.pixel,
  );

  PrivacyBlurRequest requestFor(String presetId) {
    return PrivacyBlurRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: presetId,
      regions: [region],
    );
  }

  void writePlan(String name, PrivacyBlurPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt').writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json').writeAsStringSync(plan.toCanonicalJsonString());
    final applied = [
      for (final item in plan.appliedRegions)
        {
          'id': item.id,
          'x': item.x,
          'y': item.y,
          'width': item.width,
          'height': item.height,
          'startMs': item.startMs,
          'endMs': item.endMs,
          'coverFilter': item.coverFilter,
          'enableExpr': item.enableExpr,
        },
    ];
    File('${outDir.path}/$name.applied.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'ok': plan.ok,
        'preset': plan.preset.id,
        'filterNames': plan.filterNames,
        'issueCodes': [for (final issue in plan.issues) issue.code.id],
        'applied': applied,
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length}',
    );
  }

  for (final preset in PrivacyBlurPreset.catalog) {
    writePlan(preset.id, planner.plan(requestFor(preset.id)));
  }

  final empty = planner.plan(requestFor('boxblur_soft').copyWithoutRegions());
  writePlan('empty_regions', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: empty region list must not produce an OK cover graph',
    );
    exit(1);
  }
  if (empty.insufficientRegionsIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty region list must return insufficientPrivacyRegions',
    );
    exit(1);
  }

  final overflow = planner.plan(
    PrivacyBlurRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: 'solid_bar',
      regions: [
        PrivacyBlurRegion(
          id: 'overflow',
          rect: PrivacyBlurRect(x: -40, y: -20, width: 200, height: 160),
          startMs: 2000,
          endMs: 6000,
        ),
      ],
    ),
  );
  writePlan('overflow_clamped', overflow);
  if (!overflow.ok) {
    stderr.writeln('E2E FAIL: overflow rectangle should clamp and apply');
    exit(1);
  }
  final box = overflow.appliedRegions.single;
  if (box.x < 0 || box.y < 0 || box.width <= 0 || box.height <= 0) {
    stderr.writeln(
      'E2E FAIL: clamped rectangle has a negative or empty size: '
      '${box.x},${box.y} ${box.width}x${box.height}',
    );
    exit(1);
  }
  if (box.x != 0 || box.y != 0 || box.width != 160 || box.height != 140) {
    stderr.writeln(
      'E2E FAIL: unexpected clamped rectangle '
      '${box.x},${box.y} ${box.width}x${box.height}',
    );
    exit(1);
  }
  if (overflow.filterGraph.contains('crop=-')) {
    stderr.writeln('E2E FAIL: filter graph contains a negative crop size');
    exit(1);
  }
}

extension on PrivacyBlurRequest {
  PrivacyBlurRequest copyWithoutRegions() => PrivacyBlurRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: presetId,
        regions: const [],
        barRed: barRed,
        barGreen: barGreen,
        barBlue: barBlue,
        outputPixelFormat: outputPixelFormat,
      );
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_privacy_blur.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in boxblur_soft boxblur_heavy pixel_mosaic solid_bar overflow_clamped; do
  if [[ ! -s "${WORKDIR}/${name}.graph.txt" ]]; then
    echo "E2E FAIL: missing graph for ${name}" >&2
    exit 1
  fi
  if [[ "$(cat "${WORKDIR}/${name}.ok.txt")" != "true" ]]; then
    echo "E2E FAIL: expected ${name} plan to be OK" >&2
    exit 1
  fi
done

if [[ "$(cat "${WORKDIR}/empty_regions.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_regions plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_regions.graph.txt" ]]; then
  echo "E2E FAIL: empty_regions must not emit a filter graph" >&2
  exit 1
fi
echo "empty_regions rejected with insufficientPrivacyRegions (no pass-through graph)"

echo
echo "=== Render planned graphs with real FFmpeg ==="
render_plan() {
  local name="$1"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/src.mp4" \
    -filter_complex "${graph}" \
    -map "[vout]" -map 0:a \
    -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
    -c:a copy \
    "${WORKDIR}/out_${name}.mp4"
  if [[ ! -s "${WORKDIR}/out_${name}.mp4" ]]; then
    echo "E2E FAIL: out_${name}.mp4 is missing or empty" >&2
    exit 1
  fi
  echo "rendered out_${name}.mp4"
}

for name in boxblur_soft boxblur_heavy pixel_mosaic solid_bar overflow_clamped; do
  render_plan "${name}"
done

# A silent empty-regions "success" would be rendering the source as a
# covered output. Do not do that; the rejected plan has no graph.
echo "empty_regions was not rendered (rejected plan has no graph)"

extract_frame() {
  local input="$1"
  local ts="$2"
  local output="$3"
  # Seek after opening the input so the timestamp lands on a decoded
  # frame rather than the nearest keyframe.
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${input}" -ss "${ts}" -frames:v 1 -an -c:v png \
    "${output}"
  if [[ ! -s "${output}" ]]; then
    echo "E2E FAIL: missing frame ${output}" >&2
    exit 1
  fi
}

echo
echo "=== Extract source and output frames ==="
mkdir -p "${WORKDIR}/frames"
for ts in 0.50 4.00 7.00; do
  stamp="$(printf '%g' "${ts}")"
  extract_frame "${WORKDIR}/src.mp4" "${ts}" "${WORKDIR}/frames/src_t${stamp}.png"
  for name in boxblur_soft boxblur_heavy pixel_mosaic solid_bar; do
    extract_frame "${WORKDIR}/out_${name}.mp4" "${ts}" \
      "${WORKDIR}/frames/${name}_t${stamp}.png"
  done
done
# Overflow cover is at the top-left; inspect t=4s only.
extract_frame "${WORKDIR}/out_overflow_clamped.mp4" 4.00 \
  "${WORKDIR}/frames/overflow_clamped_t4.png"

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

BOX = (80, 60, 80 + 192, 60 + 128)  # left, top, right, bottom
OUTSIDE_SAMPLE = (400, 200, 400 + 80, 200 + 80)  # green control patch
# A mid-background sample well away from the box and its blur halo.
BACKGROUND_SAMPLE = (500, 40, 560, 80)
OVERFLOW_BOX = (0, 0, 160, 140)
BAR_COLOR = (16, 16, 16)


def load(path: Path) -> Image.Image:
    if not path.is_file() or path.stat().st_size <= 0:
        raise SystemExit(f"E2E FAIL: missing image {path}")
    return Image.open(path).convert("RGB")


def region_pixels(im: Image.Image, box: tuple[int, int, int, int]):
    return list(im.crop(box).getdata())


def mad(a, b) -> float:
    if len(a) != len(b) or not a:
        raise SystemExit("E2E FAIL: region size mismatch")
    total = 0
    for pa, pb in zip(a, b):
        total += abs(pa[0] - pb[0]) + abs(pa[1] - pb[1]) + abs(pa[2] - pb[2])
    return total / (len(a) * 3)


def max_channel_delta(a, b) -> int:
    worst = 0
    for pa, pb in zip(a, b):
        for i in range(3):
            d = abs(pa[i] - pb[i])
            if d > worst:
                worst = d
    return worst


def variance(pixels) -> float:
    if not pixels:
        return 0.0
    n = len(pixels) * 3
    acc = [0.0, 0.0, 0.0]
    for p in pixels:
        acc[0] += p[0]
        acc[1] += p[1]
        acc[2] += p[2]
    mean = [c / len(pixels) for c in acc]
    var = 0.0
    for p in pixels:
        for i in range(3):
            d = p[i] - mean[i]
            var += d * d
    return var / n


def mean_rgb(pixels) -> tuple[float, float, float]:
    acc = [0.0, 0.0, 0.0]
    for p in pixels:
        acc[0] += p[0]
        acc[1] += p[1]
        acc[2] += p[2]
    n = float(len(pixels))
    return (acc[0] / n, acc[1] / n, acc[2] / n)


def unique_colors(pixels) -> int:
    return len(set(pixels))


def probe(path: Path) -> dict:
    raw = subprocess.check_output(
        [
            ffprobe,
            "-v",
            "error",
            "-count_frames",
            "-show_entries",
            "stream=codec_type,duration,nb_frames,nb_read_frames,avg_frame_rate",
            "-show_entries",
            "format=duration,size",
            "-of",
            "json",
            str(path),
        ]
    )
    return json.loads(raw)


def stream_duration(data: dict, kind: str):
    for stream in data.get("streams") or []:
        if stream.get("codec_type") != kind:
            continue
        raw = stream.get("duration")
        if raw not in (None, "N/A"):
            return float(raw)
    return None


def duration_of(data: dict) -> float:
    fmt = data.get("format") or {}
    if fmt.get("duration") not in (None, "N/A"):
        return float(fmt["duration"])
    video = stream_duration(data, "video")
    if video is not None:
        return video
    raise SystemExit("E2E FAIL: missing duration in ffprobe output")


def frame_count(data: dict) -> int:
    for stream in data.get("streams") or []:
        if stream.get("codec_type") != "video":
            continue
        for key in ("nb_read_frames", "nb_frames"):
            raw = stream.get(key)
            if raw not in (None, "N/A"):
                return int(raw)
    return 0


def check_duration(path: Path, expected: float, label: str) -> tuple[float, int, float]:
    data = probe(path)
    measured = duration_of(data)
    audio_dur = stream_duration(data, "audio")
    video_dur = stream_duration(data, "video")
    frames = frame_count(data)
    size = int((data.get("format") or {}).get("size") or path.stat().st_size)
    error = abs(measured - expected)
    av_diff = None
    if audio_dur is not None and video_dur is not None:
        av_diff = abs(audio_dur - video_dur)
    elif audio_dur is not None:
        av_diff = abs(audio_dur - measured)
    print(
        f"{label} planned={expected:.3f}s measured={measured:.6f}s "
        f"error={error:.6f}s frames={frames} size={size} "
        f"video={video_dur} audio={audio_dur} av_diff={av_diff}"
    )
    if frames <= 0:
        raise SystemExit(f"E2E FAIL: {label} has no video frames")
    if size <= 0:
        raise SystemExit(f"E2E FAIL: {label} is empty")
    if error > limit:
        raise SystemExit(
            f"E2E FAIL: {label} duration {measured:.6f}s differs from "
            f"{expected:.3f}s by {error:.6f}s (limit {limit:.2f}s)"
        )
    if av_diff is None:
        raise SystemExit(f"E2E FAIL: {label} missing audio or video duration")
    if av_diff > limit:
        raise SystemExit(
            f"E2E FAIL: {label} A/V duration diff {av_diff:.6f}s exceeds {limit:.2f}s"
        )
    return measured, frames, av_diff


# yuv420 encode/decode slop for "unchanged" pixels.
UNCHANGED_MAD = 3.0
UNCHANGED_MAX = 8
# Covered region must differ clearly from the source checker.
COVERED_MAD = 12.0
GREEN_MEAN_G = 140.0


def compare(label: str, src: Image.Image, out: Image.Image, box, expect_cover: bool):
    src_px = region_pixels(src, box)
    out_px = region_pixels(out, box)
    value = mad(src_px, out_px)
    peak = max_channel_delta(src_px, out_px)
    src_var = variance(src_px)
    out_var = variance(out_px)
    print(
        f"{label} mad={value:.3f} max_delta={peak} "
        f"src_var={src_var:.2f} out_var={out_var:.2f} "
        f"unique {unique_colors(src_px)}->{_unique(out_px)}"
    )
    if expect_cover:
        if value < COVERED_MAD:
            raise SystemExit(
                f"E2E FAIL: {label} should be covered (mad {value:.3f} < {COVERED_MAD})"
            )
    else:
        if value > UNCHANGED_MAD or peak > UNCHANGED_MAX:
            raise SystemExit(
                f"E2E FAIL: {label} should match the source "
                f"(mad {value:.3f}, max {peak})"
            )
    return value, out_var


def _unique(pixels) -> int:
    return unique_colors(pixels)


presets = ("boxblur_soft", "boxblur_heavy", "pixel_mosaic", "solid_bar")
times = ("0.5", "4", "7")
images = {}
for preset in ("src",) + presets:
    for t in times:
        images[(preset, t)] = load(work / "frames" / f"{preset}_t{t}.png")

# Time-window and outside-box identity.
for preset in presets:
    for t, expect_cover in (("0.5", False), ("4", True), ("7", False)):
        compare(
            f"{preset} inside-box t={t}s",
            images[("src", t)],
            images[(preset, t)],
            BOX,
            expect_cover,
        )
        compare(
            f"{preset} control-patch t={t}s",
            images[("src", t)],
            images[(preset, t)],
            OUTSIDE_SAMPLE,
            False,
        )
        compare(
            f"{preset} background t={t}s",
            images[("src", t)],
            images[(preset, t)],
            BACKGROUND_SAMPLE,
            False,
        )
        # The green control patch must stay green at every timestamp.
        gmean = mean_rgb(region_pixels(images[(preset, t)], OUTSIDE_SAMPLE))
        print(f"{preset} control-patch t={t}s mean_rgb={tuple(round(c, 2) for c in gmean)}")
        if gmean[1] < GREEN_MEAN_G or gmean[1] <= gmean[0] or gmean[1] <= gmean[2]:
            raise SystemExit(
                f"E2E FAIL: {preset} control patch at t={t}s is not green: {gmean}"
            )

# Soft vs heavy: heavy must flatten more (lower spatial variance).
soft_var = variance(region_pixels(images[("boxblur_soft", "4")], BOX))
heavy_var = variance(region_pixels(images[("boxblur_heavy", "4")], BOX))
soft_mad, _ = compare(
    "boxblur_soft vs source (metric only already checked)",
    images[("src", "4")],
    images[("boxblur_soft", "4")],
    BOX,
    True,
)
# The compare above already printed; just use vars.
print(f"preset contrast boxblur_soft var={soft_var:.2f} boxblur_heavy var={heavy_var:.2f}")
if heavy_var >= soft_var * 0.85:
    raise SystemExit(
        f"E2E FAIL: boxblur_heavy variance {heavy_var:.2f} is not clearly "
        f"below boxblur_soft {soft_var:.2f}"
    )

# Mosaic: the 8px checker is flattened into 16px cells. Source unique
# colors are already few after yuv420, so also require a sharp drop in
# spatial variance.
src_unique = unique_colors(region_pixels(images[("src", "4")], BOX))
mosaic_px = region_pixels(images[("pixel_mosaic", "4")], BOX)
mosaic_unique = unique_colors(mosaic_px)
mosaic_var = variance(mosaic_px)
src_var = variance(region_pixels(images[("src", "4")], BOX))
print(
    f"pixel_mosaic unique colors src={src_unique} out={mosaic_unique} "
    f"var src={src_var:.2f} out={mosaic_var:.2f}"
)
if mosaic_unique >= src_unique:
    raise SystemExit(
        f"E2E FAIL: mosaic unique colors {mosaic_unique} did not drop "
        f"from source {src_unique}"
    )
if mosaic_var >= src_var * 0.05:
    raise SystemExit(
        f"E2E FAIL: mosaic variance {mosaic_var:.2f} did not collapse "
        f"from source {src_var:.2f}"
    )

# Solid bar: near-uniform #101010.
bar_px = region_pixels(images[("solid_bar", "4")], BOX)
bar_mean = mean_rgb(bar_px)
bar_var = variance(bar_px)
print(
    f"solid_bar t=4s mean_rgb={tuple(round(c, 2) for c in bar_mean)} "
    f"var={bar_var:.3f} target={BAR_COLOR}"
)
for i, target in enumerate(BAR_COLOR):
    if abs(bar_mean[i] - target) > 8:
        raise SystemExit(
            f"E2E FAIL: solid_bar mean {bar_mean} is not close to {BAR_COLOR}"
        )
if bar_var > 8.0:
    raise SystemExit(f"E2E FAIL: solid_bar variance {bar_var:.3f} is not uniform")

# Overflow clamped solid bar covers the top-left 160x140 at t=4s.
overflow = load(work / "frames" / "overflow_clamped_t4.png")
src4 = images[("src", "4")]
ov_px = region_pixels(overflow, OVERFLOW_BOX)
ov_mean = mean_rgb(ov_px)
ov_mad = mad(region_pixels(src4, OVERFLOW_BOX), ov_px)
print(
    f"overflow_clamped t=4s box=0,0 160x140 mad={ov_mad:.3f} "
    f"mean_rgb={tuple(round(c, 2) for c in ov_mean)}"
)
if ov_mad < COVERED_MAD:
    raise SystemExit("E2E FAIL: overflow clamped region was not covered")
if any(abs(ov_mean[i] - BAR_COLOR[i]) > 8 for i in range(3)):
    raise SystemExit(
        f"E2E FAIL: overflow clamped mean {ov_mean} is not the solid bar"
    )
# A point clearly outside the clamped box should stay background-like.
outside_overflow = (200, 200, 260, 240)
compare(
    "overflow_clamped outside-box t=4s",
    src4,
    overflow,
    outside_overflow,
    False,
)

for name in presets + ("overflow_clamped",):
    check_duration(work / f"out_{name}.mp4", 8.0, name)
check_duration(work / "src.mp4", 8.0, "src")

print("pixel, preset-contrast, duration, and A/V checks OK")
PY

echo
echo "E2E OK"
