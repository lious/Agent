#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 320x240 test MP4, compile 0.5x optical-flow
# and 2.0x nearest speed-ramp graphs in Dart, run them through FFmpeg
# 7.1, and check codecs, frame rate, and duration.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P14_SPEED_RAMP_E2E_DIR:-/tmp/studio_p14_speed_ramp_retime_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

echo
echo "=== Synthesize 2.0s 30fps 320x240 test MP4 ==="
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i testsrc2=size=320x240:rate=30:duration=2 \
  -f lavfi -i sine=frequency=1000:sample_rate=48000:duration=2 \
  -t 2 \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 \
  "${WORKDIR}/input.mp4"

if [[ ! -s "${WORKDIR}/input.mp4" ]]; then
  echo "E2E FAIL: input MP4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,avg_frame_rate,r_frame_rate,duration,sample_rate \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/input.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_retime.dart" << 'DART'
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_retime.dart <output-dir>');
    exit(2);
  }
  final outDir = Directory(args[0]);
  const planner = SpeedRampRetimePlanner();

  final slow = planner.compile(
    SpeedRampRetimeSpec.seconds(
      sourceDurationSec: 2.0,
      sourceFps: 30,
      targetFps: 30,
      curve: SpeedRampCurve.constant(0.5),
      interpMode: RetimeFrameInterpMode.opticalFlow,
      keepAudioPitch: true,
    ),
  );
  final fast = planner.compile(
    SpeedRampRetimeSpec.seconds(
      sourceDurationSec: 2.0,
      sourceFps: 30,
      targetFps: 30,
      curve: SpeedRampCurve.constant(2.0),
      interpMode: RetimeFrameInterpMode.nearest,
      keepAudioPitch: true,
    ),
  );

  if (slow.usesFilterComplex || fast.usesFilterComplex) {
    stderr.writeln('E2E FAIL: expected linear -vf/-af graphs');
    exit(1);
  }
  if (slow.videoFilterGraph.isEmpty || slow.audioFilterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: 0.5x planner returned an empty graph');
    exit(1);
  }
  if (fast.videoFilterGraph.isEmpty || fast.audioFilterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: 2.0x planner returned an empty graph');
    exit(1);
  }

  File('${outDir.path}/slow_vf.txt').writeAsStringSync('${slow.videoFilterGraph}\n');
  File('${outDir.path}/slow_af.txt').writeAsStringSync('${slow.audioFilterGraph}\n');
  File('${outDir.path}/fast_vf.txt').writeAsStringSync('${fast.videoFilterGraph}\n');
  File('${outDir.path}/fast_af.txt').writeAsStringSync('${fast.audioFilterGraph}\n');

  stdout.writeln('slow.videoFilterGraph=${slow.videoFilterGraph}');
  stdout.writeln('slow.audioFilterGraph=${slow.audioFilterGraph}');
  stdout.writeln('slow.outputDurationSec=${slow.outputDurationSec}');
  stdout.writeln('fast.videoFilterGraph=${fast.videoFilterGraph}');
  stdout.writeln('fast.audioFilterGraph=${fast.audioFilterGraph}');
  stdout.writeln('fast.outputDurationSec=${fast.outputDurationSec}');
}
DART

echo
echo "=== Compile 0.5x optical-flow and 2.0x nearest graphs ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_retime.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

SLOW_VF="$(tr -d '\n' < "${WORKDIR}/slow_vf.txt")"
SLOW_AF="$(tr -d '\n' < "${WORKDIR}/slow_af.txt")"
FAST_VF="$(tr -d '\n' < "${WORKDIR}/fast_vf.txt")"
FAST_AF="$(tr -d '\n' < "${WORKDIR}/fast_af.txt")"

if [[ -z "${SLOW_VF}" || -z "${SLOW_AF}" || -z "${FAST_VF}" || -z "${FAST_AF}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi

echo
echo "=== Render 0.5x optical-flow slow-mo ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.mp4" \
  -vf "${SLOW_VF}" \
  -af "${SLOW_AF}" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 \
  "${WORKDIR}/slow.mp4" >"${WORKDIR}/slow_render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the 0.5x filter graph" >&2
  cat "${WORKDIR}/slow_render.log" >&2
  exit 1
}

echo
echo "=== Render 2.0x nearest fast-forward ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.mp4" \
  -vf "${FAST_VF}" \
  -af "${FAST_AF}" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 \
  "${WORKDIR}/fast.mp4" >"${WORKDIR}/fast_render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the 2.0x filter graph" >&2
  cat "${WORKDIR}/fast_render.log" >&2
  exit 1
}

probe_media() {
  local input="$1"
  local out="$2"
  ffprobe -v error \
    -show_entries stream=codec_type,codec_name,avg_frame_rate,r_frame_rate,duration,sample_rate \
    -show_entries format=duration,size \
    -of json "${input}" >"${out}"
}

echo
echo "=== Probe outputs ==="
probe_media "${WORKDIR}/input.mp4" "${WORKDIR}/input_probe.json"
probe_media "${WORKDIR}/slow.mp4" "${WORKDIR}/slow_probe.json"
probe_media "${WORKDIR}/fast.mp4" "${WORKDIR}/fast_probe.json"

ffprobe -v error \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,duration \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/slow.mp4"
echo "---"
ffprobe -v error \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,duration \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/fast.mp4"

python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

work = Path(sys.argv[1])

def load(name):
    return json.loads((work / name).read_text(encoding="utf-8"))

def streams_by_type(probe):
    found = {}
    for stream in probe.get("streams", []):
        found[stream.get("codec_type")] = stream
    return found

def fps_of(stream):
    for key in ("r_frame_rate", "avg_frame_rate"):
        raw = stream.get(key) or ""
        if not raw or raw in ("0/0", "N/A"):
            continue
        if "/" in raw:
            num, den = raw.split("/", 1)
            denom = float(den)
            if denom == 0:
                continue
            return float(num) / denom
        return float(raw)
    raise SystemExit(f"E2E FAIL: missing frame rate in {stream}")

def duration_of(probe, stream=None):
    candidates = []
    if stream and stream.get("duration"):
        candidates.append(float(stream["duration"]))
    fmt = probe.get("format") or {}
    if fmt.get("duration"):
        candidates.append(float(fmt["duration"]))
    if not candidates:
        raise SystemExit("E2E FAIL: missing duration")
    return max(candidates)

def check(label, probe_name, min_sec, max_sec):
    probe = load(probe_name)
    streams = streams_by_type(probe)
    if "video" not in streams or "audio" not in streams:
        raise SystemExit(f"E2E FAIL: {label} is missing a video or audio stream")
    video = streams["video"]
    audio = streams["audio"]
    if video.get("codec_name") != "h264":
        raise SystemExit(
            f"E2E FAIL: {label} video codec is {video.get('codec_name')}, expected h264"
        )
    if audio.get("codec_name") != "aac":
        raise SystemExit(
            f"E2E FAIL: {label} audio codec is {audio.get('codec_name')}, expected aac"
        )
    fps = fps_of(video)
    if abs(fps - 30.0) > 0.05:
        raise SystemExit(f"E2E FAIL: {label} frame rate is {fps}, expected 30 fps")
    duration = duration_of(probe, video)
    size = int(probe["format"]["size"])
    if size <= 0:
        raise SystemExit(f"E2E FAIL: {label} MP4 is empty")
    print(
        f"{label}: codec=h264/aac fps={fps:.3f} "
        f"dur={duration:.6f}s size={size}"
    )
    if not (min_sec <= duration <= max_sec):
        raise SystemExit(
            f"E2E FAIL: {label} duration {duration:.6f}s is outside "
            f"[{min_sec}, {max_sec}]s"
        )
    print(f"{label} duration in [{min_sec}, {max_sec}]s OK")
    return duration, fps

slow_dur, slow_fps = check("0.5x", "slow_probe.json", 3.7, 4.3)
fast_dur, fast_fps = check("2.0x", "fast_probe.json", 0.8, 1.2)
print(
    f"summary: slow={slow_dur:.6f}s @ {slow_fps:.3f}fps, "
    f"fast={fast_dur:.6f}s @ {fast_fps:.3f}fps"
)
PY

echo
echo "E2E OK"
