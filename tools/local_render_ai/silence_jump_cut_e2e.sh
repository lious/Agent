#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 320x240 MP4 with three speech pulses and
# long silence gaps, detect silence with FFmpeg 7.1.5 silencedetect,
# compile a jump-cut filter graph in Dart, render the compact clip, and
# verify duration, A/V sync, codecs, and the absence of long silences.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P18_SILENCE_JUMPCUT_E2E_DIR:-/tmp/studio_p18_silence_jumpcut_e2e}"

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
echo "=== Synthesize 8.0s 30fps 320x240 speech+silence fixture ==="
# Three voice-like pulses at [0.5, 2.0], [4.0, 5.2], [6.8, 7.8] (3.7s
# of tone) and four silence gaps totalling 4.3s, including 2.0s and
# 1.6s mid-clip pauses.
VOICE_EXPR="(0.25*sin(2*PI*180*t)+0.20*sin(2*PI*360*t)+0.15*sin(2*PI*900*t))*if(between(t\,0.5\,2.0)+between(t\,4.0\,5.2)+between(t\,6.8\,7.8)\,1\,0)"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='${VOICE_EXPR}|${VOICE_EXPR}':s=48000:d=8" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/input.wav"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i testsrc2=size=320x240:rate=30:duration=8 \
  -i "${WORKDIR}/input.wav" \
  -t 8 \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -b:a 192k \
  "${WORKDIR}/input.mp4"

if [[ ! -s "${WORKDIR}/input.mp4" || ! -s "${WORKDIR}/input.wav" ]]; then
  echo "E2E FAIL: input media is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/input.mp4"

echo
echo "=== Detect silence on the PCM source with silencedetect ==="
# Detect on the PCM WAV so AAC priming does not smear the edges.
# Threshold matches the podcast_tight preset (-35 dBFS) and the
# 200 ms minimum silence duration.
ffmpeg -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -af silencedetect=noise=-35dB:d=0.2 \
  -f null - >"${WORKDIR}/silencedetect.log" 2>&1 || {
  echo "E2E FAIL: silencedetect rejected the fixture WAV" >&2
  cat "${WORKDIR}/silencedetect.log" >&2
  exit 1
}

python3 - "${WORKDIR}" << 'PY'
import json
import re
import sys
from pathlib import Path

work = Path(sys.argv[1])
text = (work / "silencedetect.log").read_text(encoding="utf-8", errors="replace")
starts = [float(v) for v in re.findall(r"silence_start:\s*([0-9.]+)", text)]
ends = [float(v) for v in re.findall(r"silence_end:\s*([0-9.]+)", text)]
source_duration = 8.0
if len(ends) == len(starts) - 1:
    ends.append(source_duration)
if len(starts) != len(ends):
    raise SystemExit(
        f"E2E FAIL: silencedetect start/end mismatch starts={starts} ends={ends}"
    )
ranges = []
for start, end in zip(starts, ends):
    if end <= start:
        continue
    ranges.append({"startMs": start * 1000.0, "endMs": end * 1000.0})
if len(ranges) < 3:
    raise SystemExit(f"E2E FAIL: expected at least 3 silence ranges, got {ranges}")
# The fixture must expose the two long mid-clip pauses (~2.0s and ~1.6s).
long_gaps = [item for item in ranges if item["endMs"] - item["startMs"] >= 1400]
if len(long_gaps) < 2:
    raise SystemExit(f"E2E FAIL: missing long silence gaps in {ranges}")
(work / "silence_ranges.json").write_text(
    json.dumps({"sourceDurationMs": source_duration * 1000.0, "silenceRanges": ranges}, indent=2),
    encoding="utf-8",
)
print(f"detected {len(ranges)} silence range(s):")
for item in ranges:
    start = item["startMs"] / 1000.0
    end = item["endMs"] / 1000.0
    print(f"  {start:.3f}s .. {end:.3f}s  ({end - start:.3f}s)")
PY

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_jump_cut.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: compile_jump_cut.dart <silence-json> <output-dir>');
    exit(2);
  }
  final payload = jsonDecode(File(args[0]).readAsStringSync()) as Map;
  final outDir = Directory(args[1]);
  final sourceDurationMs = (payload['sourceDurationMs'] as num).toDouble();
  final rawRanges = payload['silenceRanges'] as List;
  final silenceRanges = [
    for (final item in rawRanges)
      TimeRangeMs(
        startMs: (item['startMs'] as num).toDouble(),
        endMs: (item['endMs'] as num).toDouble(),
      ),
  ];

  const planner = SilenceJumpCutPlanner();
  final config = SilenceJumpCutConfig.preset(SilenceJumpCutPreset.podcastTight);
  final plan = planner.planFromSilenceRanges(
    sourceDurationMs: sourceDurationMs,
    silenceRanges: silenceRanges,
    config: config,
  );
  if (plan.retainedSegments.isEmpty || plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner returned an empty jump-cut plan');
    exit(1);
  }

  File('${outDir.path}/filter_complex.txt').writeAsStringSync('${plan.filterGraph}\n');
  File('${outDir.path}/audio_filter.txt').writeAsStringSync('${plan.audioFilterGraph}\n');
  File('${outDir.path}/ffmpeg_args.json').writeAsStringSync(
    jsonEncode(
      plan.buildFfmpegArgs('${outDir.path}/input.mp4', '${outDir.path}/output.mp4'),
    ),
  );
  File('${outDir.path}/plan.json').writeAsStringSync(plan.toCanonicalJson());

  stdout.writeln('preset=${config.preset!.id}');
  stdout.writeln('sourceDurationMs=${plan.sourceDurationMs}');
  stdout.writeln('outputDurationMs=${plan.outputDurationMs}');
  stdout.writeln('savedDurationMs=${plan.savedDurationMs}');
  stdout.writeln('compressionRatio=${plan.compressionRatio}');
  stdout.writeln('timeSavedPercent=${plan.timeSavedPercent}');
  stdout.writeln('retainedSegments=${plan.retainedSegments.length}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
}
DART

echo
echo "=== Compile podcast_tight jump-cut plan from measured silences ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_jump_cut.dart" \
  "${WORKDIR}/silence_ranges.json" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

FILTER_COMPLEX="$(tr -d '\n' < "${WORKDIR}/filter_complex.txt")"
if [[ -z "${FILTER_COMPLEX}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi

echo
echo "=== Render compact jump-cut MP4 ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.mp4" \
  -filter_complex "${FILTER_COMPLEX}" \
  -map "[vout]" -map "[aout]" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 \
  "${WORKDIR}/output.mp4" >"${WORKDIR}/render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the jump-cut filter graph" >&2
  echo "filter_complex=${FILTER_COMPLEX}" >&2
  cat "${WORKDIR}/render.log" >&2
  exit 1
}

if [[ ! -s "${WORKDIR}/output.mp4" ]]; then
  echo "E2E FAIL: output MP4 is missing or empty" >&2
  exit 1
fi

echo
echo "=== Probe output and scan for leftover long silences ==="
ffprobe -v error \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,duration,sample_rate \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/output.mp4"

ffprobe -v error \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,r_frame_rate,duration,sample_rate \
  -show_entries format=duration,size \
  -of json "${WORKDIR}/input.mp4" >"${WORKDIR}/input_probe.json"
ffprobe -v error \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,r_frame_rate,duration,sample_rate \
  -show_entries format=duration,size \
  -of json "${WORKDIR}/output.mp4" >"${WORKDIR}/output_probe.json"

ffmpeg -hide_banner -nostats \
  -i "${WORKDIR}/output.mp4" \
  -af silencedetect=noise=-35dB:d=0.8 \
  -f null - >"${WORKDIR}/output_silencedetect.log" 2>&1 || {
  echo "E2E FAIL: silencedetect rejected the output MP4" >&2
  cat "${WORKDIR}/output_silencedetect.log" >&2
  exit 1
}

python3 - "${WORKDIR}" << 'PY'
import json
import re
import sys
from pathlib import Path

work = Path(sys.argv[1])
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))
probe = json.loads((work / "output_probe.json").read_text(encoding="utf-8"))
input_probe = json.loads((work / "input_probe.json").read_text(encoding="utf-8"))
silence_log = (work / "output_silencedetect.log").read_text(
    encoding="utf-8", errors="replace"
)

def streams_by_type(data):
    found = {}
    for stream in data.get("streams", []):
        found[stream.get("codec_type")] = stream
    return found

def duration_of(data, stream=None):
    candidates = []
    if stream and stream.get("duration") not in (None, "N/A"):
        candidates.append(float(stream["duration"]))
    fmt = data.get("format") or {}
    if fmt.get("duration") not in (None, "N/A"):
        candidates.append(float(fmt["duration"]))
    if not candidates:
        raise SystemExit("E2E FAIL: missing duration")
    return candidates[0] if stream is not None and stream.get("duration") else max(candidates)

def stream_duration(data, kind):
    stream = streams_by_type(data).get(kind)
    if stream is None:
        raise SystemExit(f"E2E FAIL: missing {kind} stream")
    if stream.get("duration") not in (None, "N/A"):
        return float(stream["duration"])
    return duration_of(data, stream)

input_streams = streams_by_type(input_probe)
output_streams = streams_by_type(probe)
if "video" not in output_streams or "audio" not in output_streams:
    raise SystemExit("E2E FAIL: output is missing a video or audio stream")
video = output_streams["video"]
audio = output_streams["audio"]
if video.get("codec_name") != "h264":
    raise SystemExit(f"E2E FAIL: video codec is {video.get('codec_name')}, expected h264")
if audio.get("codec_name") != "aac":
    raise SystemExit(f"E2E FAIL: audio codec is {audio.get('codec_name')}, expected aac")

input_duration = duration_of(input_probe, input_streams.get("video"))
video_dur = stream_duration(probe, "video")
audio_dur = stream_duration(probe, "audio")
format_dur = float((probe.get("format") or {}).get("duration"))
av_diff = abs(video_dur - audio_dur)
planned = float(plan["outputDurationMs"]) / 1000.0
saved_actual = input_duration - format_dur
plan_error = abs(format_dur - planned)

starts = [float(v) for v in re.findall(r"silence_start:\s*([0-9.]+)", silence_log)]
ends = [float(v) for v in re.findall(r"silence_end:\s*([0-9.]+)", silence_log)]
if len(ends) == len(starts) - 1:
    ends.append(audio_dur)
long_silences = 0
long_list = []
for start, end in zip(starts, ends):
    dur = end - start
    if dur >= 0.8 - 1e-6:
        long_silences += 1
        long_list.append((start, end, dur))

print(
    f"input_duration={input_duration:.6f}s "
    f"planned={planned:.6f}s "
    f"output_video={video_dur:.6f}s "
    f"output_audio={audio_dur:.6f}s "
    f"output_format={format_dur:.6f}s "
    f"av_diff={av_diff:.6f}s "
    f"saved={saved_actual:.6f}s "
    f"plan_error={plan_error:.6f}s "
    f"long_silences={long_silences}"
)

if av_diff > 0.15:
    raise SystemExit(
        f"E2E FAIL: A/V duration difference {av_diff:.6f}s exceeds 0.15s"
    )
if saved_actual < 3.0:
    raise SystemExit(
        f"E2E FAIL: duration only shortened by {saved_actual:.6f}s, expected >= 3.0s"
    )
if plan_error > 0.25:
    raise SystemExit(
        f"E2E FAIL: output duration {format_dur:.6f}s differs from planned "
        f"{planned:.6f}s by {plan_error:.6f}s (limit 0.25s)"
    )
if long_silences != 0:
    raise SystemExit(
        f"E2E FAIL: output still contains {long_silences} silence(s) >= 0.8s: {long_list}"
    )
size = int(probe["format"]["size"])
if size <= 0:
    raise SystemExit("E2E FAIL: output MP4 is empty")
print("duration, sync, codec and leftover-silence checks OK")
PY

echo
echo "E2E OK"
