#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 320x240 grey A-roll plus red/blue/yellow
# B-roll plates, run the Phase 21.02 BrollInsertPlanner, composite
# with the planner's FFmpeg overlay graph, and verify duration, A/V
# sync, and mid-window colors.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_broll_insert_e2e.XXXXXX)"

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

echo
echo "=== Synthesize 8.0s grey A-roll and red/blue/yellow B-roll plates ==="
# A-roll: deep grey + 440 Hz tone, 8.0 s, 30 fps, 320x240.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x2A2A2A:s=320x240:r=30:d=8" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=8" \
  -filter_complex "[0:v]format=yuv420p[v]" \
  -map "[v]" -map 1:a \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/base_8s.mp4"

# B-roll plates with distinct tones so adelay/amix has an audio stream.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xFF0000:s=320x240:r=30:d=4" \
  -f lavfi -i "sine=frequency=660:sample_rate=48000:duration=4" \
  -filter_complex "[0:v]format=yuv420p[v]" \
  -map "[v]" -map 1:a \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/broll_red.mp4"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x0000FF:s=320x240:r=30:d=4" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=4" \
  -filter_complex "[0:v]format=yuv420p[v]" \
  -map "[v]" -map 1:a \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/broll_blue.mp4"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xFFFF00:s=320x240:r=30:d=3" \
  -f lavfi -i "sine=frequency=330:sample_rate=48000:duration=3" \
  -filter_complex "[0:v]format=yuv420p[v]" \
  -map "[v]" -map 1:a \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/broll_yellow.mp4"

for name in base_8s.mp4 broll_red.mp4 broll_blue.mp4 broll_yellow.mp4; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: ${name} is missing or empty" >&2
    exit 1
  fi
done

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/base_8s.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_broll_insert.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: compile_broll_insert.dart <source-duration-ms> <output-dir>');
    exit(2);
  }
  final sourceDurationMs = int.parse(args[0]);
  final outDir = Directory(args[1]);

  final config = BrollInsertConfig.explainerDense();
  const planner = BrollInsertPlanner();
  final plan = planner.plan(
    config: config,
    sourceDurationMs: sourceDurationMs,
    cues: [
      DialogueCue(
        cueId: 'cue_intro',
        startMs: 200,
        endMs: 1400,
        keywords: const ['forest'],
        topicTags: const ['nature'],
      ),
      DialogueCue(
        cueId: 'cue_city',
        startMs: 3000,
        endMs: 5000,
        keywords: const ['city', 'skyline'],
        topicTags: const ['urban'],
      ),
      DialogueCue(
        cueId: 'cue_ocean',
        startMs: 5600,
        endMs: 7500,
        keywords: const ['ocean'],
        topicTags: const ['water'],
      ),
    ],
    candidates: [
      BrollCandidate(
        clipId: 'broll_red',
        durationMs: 4000,
        tags: const ['city', 'skyline'],
        priority: 8,
        sourceLabel: 'red plate',
      ),
      BrollCandidate(
        clipId: 'broll_blue',
        durationMs: 4000,
        tags: const ['ocean', 'water'],
        priority: 7,
        sourceLabel: 'blue plate',
      ),
      BrollCandidate(
        clipId: 'broll_yellow',
        durationMs: 3000,
        tags: const ['forest', 'nature'],
        priority: 3,
        sourceLabel: 'yellow plate',
      ),
    ],
  );

  File('${outDir.path}/plan.json').writeAsStringSync(plan.toCanonicalJson());
  File('${outDir.path}/plan_pretty.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(
      jsonDecode(plan.toCanonicalJson()),
    ),
  );
  File('${outDir.path}/ffmpeg_overlay.json').writeAsStringSync(
    plan.ffmpegOverlay.toCanonicalJson(),
  );

  stdout.writeln('configId=${config.id}');
  stdout.writeln('fps=${plan.fps}');
  stdout.writeln('hookProtectMs=${config.hookProtectMs}');
  stdout.writeln('minGapMs=${config.minGapMs}');
  stdout.writeln('sourceDurationMs=${plan.sourceDurationMs}');
  stdout.writeln('insertCount=${plan.inserts.length}');
  stdout.writeln('insertedDurationMs=${plan.coverage.insertedDurationMs}');
  stdout.writeln('coverageRatio=${plan.coverage.coverageRatio}');
  stdout.writeln('cuesCovered=${plan.coverage.cuesCovered}');
  stdout.writeln('cuesTotal=${plan.coverage.cuesTotal}');
  stdout.writeln('suppressedCount=${plan.coverage.suppressedCount}');
  stdout.writeln(
    'insertWindows=${[
      for (final insert in plan.inserts)
        '${insert.insertId}:${insert.clipId}:${insert.videoStartMs}-${insert.videoEndMs}',
    ].join(",")}',
  );
  stdout.writeln(
    'audioWindows=${[
      for (final insert in plan.inserts)
        '${insert.insertId}:${insert.audioLeadKind.id}:${insert.audioStartMs}-${insert.audioEndMs}',
    ].join(",")}',
  );
  stdout.writeln('filterComplex=${plan.ffmpegOverlay.filterComplex}');

  if (plan.inserts.length < 2) {
    stderr.writeln(
      'E2E FAIL: expected at least 2 inserts, got ${plan.inserts.length}',
    );
    exit(1);
  }
  for (final insert in plan.inserts) {
    if (insert.videoStartMs < config.hookProtectMs) {
      stderr.writeln(
        'E2E FAIL: ${insert.insertId} starts at ${insert.videoStartMs} '
        'inside hook protection ${config.hookProtectMs}',
      );
      exit(1);
    }
  }
  for (var i = 1; i < plan.inserts.length; i++) {
    final gap =
        plan.inserts[i].videoStartMs - plan.inserts[i - 1].videoEndMs;
    if (gap < config.minGapMs) {
      stderr.writeln(
        'E2E FAIL: gap $gap ms between inserts is < minGapMs ${config.minGapMs}',
      );
      exit(1);
    }
  }
  final hookHits = plan.suppressed.where(
    (item) => item.reason == BrollSuppressedReason.hookProtect,
  );
  if (hookHits.isEmpty) {
    stderr.writeln(
      'E2E FAIL: expected the opening-hook cue to be recorded as hook_protect',
    );
    exit(1);
  }
}
DART

echo
echo "=== Run BrollInsertPlanner ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_broll_insert.dart" \
  8000 "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

if [[ ! -s "${WORKDIR}/plan.json" || ! -s "${WORKDIR}/ffmpeg_overlay.json" ]]; then
  echo "E2E FAIL: planner did not write plan / overlay files" >&2
  exit 1
fi

echo
echo "=== Composite with planner FFmpeg overlay graph ==="
python3 - "${WORKDIR}" << 'PY'
import json
import subprocess
import sys
from pathlib import Path

work = Path(sys.argv[1])
overlay = json.loads((work / "ffmpeg_overlay.json").read_text(encoding="utf-8"))
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))

path_by_placeholder = {
    "BASE": str(work / "base_8s.mp4"),
    "CLIP_broll_red": str(work / "broll_red.mp4"),
    "CLIP_broll_blue": str(work / "broll_blue.mp4"),
    "CLIP_broll_yellow": str(work / "broll_yellow.mp4"),
}

args = []
for arg in overlay["args"]:
    if arg in path_by_placeholder:
        args.append(path_by_placeholder[arg])
    elif arg == overlay["outputFilename"]:
        args.append(str(work / overlay["outputFilename"]))
    else:
        args.append(arg)

result = subprocess.run(
    ["ffmpeg", *args],
    check=False,
    capture_output=True,
    text=True,
)
if result.returncode != 0:
    sys.stderr.write(result.stderr)
    raise SystemExit("E2E FAIL: ffmpeg rejected the planner overlay command")

composed = work / overlay["outputFilename"]
if not composed.is_file() or composed.stat().st_size == 0:
    raise SystemExit("E2E FAIL: composed output is missing or empty")


def probe_stream(path: Path, stream: str, typ: str) -> dict:
    probed = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            stream,
            "-show_entries",
            f"stream=codec_type,duration,nb_frames,nb_read_frames:{typ}=duration",
            "-count_frames",
            "-of",
            "json",
            str(path),
        ],
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(probed.stdout)


def duration_of(payload: dict, typ: str) -> float:
    streams = payload.get("streams") or []
    fmt = payload.get("format") or {}
    values = []
    for item in streams:
        raw = item.get("duration")
        if raw not in (None, "N/A", ""):
            values.append(float(raw))
    raw = fmt.get("duration")
    if raw not in (None, "N/A", ""):
        values.append(float(raw))
    if not values:
        raise SystemExit(f"E2E FAIL: could not read {typ} duration")
    return values[0]


video_probe = probe_stream(composed, "v:0", "format")
audio_probe = probe_stream(composed, "a:0", "format")
video_duration = duration_of(video_probe, "video")
audio_duration = duration_of(audio_probe, "audio")
video_frames = 0
for item in video_probe.get("streams") or []:
    for key in ("nb_read_frames", "nb_frames"):
        raw = item.get(key)
        if raw not in (None, "N/A", ""):
            video_frames = int(raw)
            break

print(f"composedVideoDurationSec={video_duration:.3f}")
print(f"composedAudioDurationSec={audio_duration:.3f}")
print(f"composedVideoFrames={video_frames}")
print(f"avDurationDeltaSec={abs(video_duration - audio_duration):.3f}")

if abs(video_duration - 8.0) > 0.15:
    raise SystemExit(
        f"E2E FAIL: composed duration {video_duration:.3f}s is more than 0.15s from 8.000s"
    )
if video_frames <= 0:
    raise SystemExit("E2E FAIL: composed video has no frames")
if abs(video_duration - audio_duration) > 0.15:
    raise SystemExit(
        f"E2E FAIL: audio/video duration delta {abs(video_duration - audio_duration):.3f}s exceeds 0.15s"
    )


def sample_rgb(path: Path, time_sec: float) -> tuple[float, float, float]:
    png = work / f"sample_{time_sec:.3f}.png"
    result = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-loglevel",
            "error",
            "-ss",
            f"{time_sec:.3f}",
            "-i",
            str(path),
            "-frames:v",
            "1",
            "-f",
            "image2",
            "-y",
            str(png),
        ],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0 or not png.is_file():
        sys.stderr.write(result.stderr)
        raise SystemExit(f"E2E FAIL: could not extract frame at {time_sec:.3f}s")
    raw = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(png),
            "-vf",
            "format=rgb24,scale=1:1",
            "-f",
            "rawvideo",
            "pipe:1",
        ],
        check=True,
        capture_output=True,
    ).stdout
    if len(raw) < 3:
        raise SystemExit(f"E2E FAIL: empty RGB sample at {time_sec:.3f}s")
    return raw[0], raw[1], raw[2]


def classify(rgb: tuple[float, float, float]) -> str:
    r, g, b = rgb
    if r > 150 and r > g + 40 and r > b + 40:
        return "red"
    if b > 150 and b > r + 40 and b > g + 40:
        return "blue"
    if r > 150 and g > 150 and b < 80:
        return "yellow"
    if r < 120 and g < 120 and b < 120 and max(r, g, b) - min(r, g, b) < 40:
        return "grey"
    return f"unknown({r:.1f},{g:.1f},{b:.1f})"


expected_by_clip = {
    "broll_red": "red",
    "broll_blue": "blue",
    "broll_yellow": "yellow",
}

hook_ms = int(plan["config"]["hookProtectMs"])
hook_time = (hook_ms / 2) / 1000.0
hook_rgb = sample_rgb(composed, hook_time)
hook_color = classify(hook_rgb)
print(
    f"hookSampleTimeSec={hook_time:.3f} rgb={hook_rgb[0]:.1f},{hook_rgb[1]:.1f},{hook_rgb[2]:.1f} color={hook_color}"
)
if hook_color != "grey":
    raise SystemExit(
        f"E2E FAIL: hook-window mid frame is {hook_color}, expected base grey"
    )

for insert in plan["inserts"]:
    mid_ms = insert["videoStartMs"] + insert["durationMs"] / 2.0
    mid_sec = mid_ms / 1000.0
    rgb = sample_rgb(composed, mid_sec)
    color = classify(rgb)
    expected = expected_by_clip[insert["clipId"]]
    print(
        f"insert={insert['insertId']} clip={insert['clipId']} "
        f"windowMs={insert['videoStartMs']}-{insert['videoEndMs']} "
        f"sampleTimeSec={mid_sec:.3f} rgb={rgb[0]:.1f},{rgb[1]:.1f},{rgb[2]:.1f} "
        f"color={color} expected={expected}"
    )
    if color != expected:
        raise SystemExit(
            f"E2E FAIL: {insert['insertId']} mid-window color is {color}, expected {expected}"
        )

metrics = work / "metrics.env"
metrics.write_text(
    "\n".join(
        [
            f"COMPOSED_VIDEO_SEC={video_duration:.3f}",
            f"COMPOSED_AUDIO_SEC={audio_duration:.3f}",
            f"COMPOSED_FRAMES={video_frames}",
            f"AV_DELTA_SEC={abs(video_duration - audio_duration):.3f}",
        ]
    )
    + "\n",
    encoding="utf-8",
)
PY

echo
echo "=== Measured metrics ==="
# shellcheck disable=SC1091
source "${WORKDIR}/metrics.env"
INSERT_WINDOWS="$(python3 - "${WORKDIR}/plan.json" << 'PY'
import json, sys
plan = json.loads(open(sys.argv[1], encoding="utf-8").read())
parts = [
    f"{item['insertId']} {item['clipId']} {item['videoStartMs']}-{item['videoEndMs']}"
    for item in plan["inserts"]
]
print("; ".join(parts))
PY
)"
echo "insertWindowsMs=${INSERT_WINDOWS}"
echo "composedDurationSec=${COMPOSED_VIDEO_SEC}"
echo "composedAudioDurationSec=${COMPOSED_AUDIO_SEC}"
echo "avDurationDeltaSec=${AV_DELTA_SEC}"
echo "composedVideoFrames=${COMPOSED_FRAMES}"
echo "E2E OK"
