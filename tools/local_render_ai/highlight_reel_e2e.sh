#!/usr/bin/env bash
# Synthesize a 12.0 s 30 fps 320x240 MP4 with clearly alternating
# low-energy / high-energy A/V sections, compile a highlight-reel plan
# in Dart, apply the planner's trim/atrim/concat filter graph with a
# real FFmpeg  render, and verify duration, A/V sync, and frame count.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_highlight_reel_e2e.XXXXXX)"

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
echo "=== Synthesize 12.0s 30fps 320x240 high/low energy fixture ==="
# Sections (seconds):
#   0-2   quiet 440 Hz  (low energy)
#   2-4   loud  880 Hz  (hook)
#   4-6   quiet 440 Hz  (low energy)
#   6-8   loud  880 Hz  (build)
#   8-10  loud  880 Hz  (climax)
#  10-12  loud  880 Hz  (CTA)
AUDIO_EXPR="if(between(t\,2\,4)+between(t\,6\,12)\,0.45*sin(2*PI*880*t),0.04*sin(2*PI*440*t))"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='${AUDIO_EXPR}|${AUDIO_EXPR}':s=48000:d=12" \
  -f lavfi -i testsrc2=size=320x240:rate=30:duration=12 \
  -shortest \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -b:a 192k \
  "${WORKDIR}/source_12s.mp4"

if [[ ! -s "${WORKDIR}/source_12s.mp4" ]]; then
  echo "E2E FAIL: source_12s.mp4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source_12s.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_highlight_reel.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_highlight_reel.dart <output-dir>');
    exit(2);
  }
  final outDir = Directory(args[0]);

  final config = HighlightReelConfig(
    id: 'e2e_6s_hook',
    kind: HighlightReelPresetKind.tiktok30sHook,
    nameEn: 'E2E 6s Hook Reel',
    nameZh: '端到端 6 秒高光',
    targetDurationMs: 6000,
    pinGoldenHookFirst: true,
    goldenHookMaxDurationMs: 3000,
    minSegmentDurationMs: 1500,
    maxSegmentDurationMs: 5000,
    weights: HighlightSignalWeights(),
    transitionOverlapMs: 200,
    mergeGapMs: 300,
  );

  const planner = HighlightReelPlanner();
  final plan = planner.plan(
    config: config,
    sourceTotalDurationMs: 12000,
    candidates: [
      HighlightCandidateSegment(
        id: 'low-open',
        sourceStartMs: 0,
        sourceEndMs: 1500,
        audioEnergy: 0.10,
        visualMotion: 0.12,
        subtitleKeywordScore: 0,
        manualStarScore: 0,
      ),
      HighlightCandidateSegment(
        id: 'hook',
        sourceStartMs: 2000,
        sourceEndMs: 3500,
        audioEnergy: 0.95,
        visualMotion: 0.90,
        subtitleKeywordScore: 0.40,
        manualStarScore: 0,
        preferredRole: HighlightNarrativeRole.hook,
        label: 'hook',
      ),
      HighlightCandidateSegment(
        id: 'low-mid',
        sourceStartMs: 4000,
        sourceEndMs: 5500,
        audioEnergy: 0.12,
        visualMotion: 0.10,
        subtitleKeywordScore: 0,
        manualStarScore: 0,
      ),
      HighlightCandidateSegment(
        id: 'build',
        sourceStartMs: 6000,
        sourceEndMs: 7500,
        audioEnergy: 0.60,
        visualMotion: 0.55,
        subtitleKeywordScore: 0.20,
        manualStarScore: 0,
        preferredRole: HighlightNarrativeRole.build,
      ),
      HighlightCandidateSegment(
        id: 'climax',
        sourceStartMs: 8000,
        sourceEndMs: 9500,
        audioEnergy: 0.88,
        visualMotion: 0.92,
        subtitleKeywordScore: 0.30,
        manualStarScore: 0,
        preferredRole: HighlightNarrativeRole.climax,
      ),
      HighlightCandidateSegment(
        id: 'cta',
        sourceStartMs: 10500,
        sourceEndMs: 12000,
        audioEnergy: 0.80,
        visualMotion: 0.70,
        subtitleKeywordScore: 0.50,
        manualStarScore: 0.20,
        preferredRole: HighlightNarrativeRole.cta,
      ),
    ],
  );

  if (plan.segments.isEmpty || plan.ffmpegFilterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner returned an empty highlight-reel plan');
    exit(1);
  }
  if (plan.totalReelDurationMs > config.targetDurationMs) {
    stderr.writeln(
      'E2E FAIL: planned duration ${plan.totalReelDurationMs} ms '
      'exceeds target ${config.targetDurationMs} ms',
    );
    exit(1);
  }

  File('${outDir.path}/filter_complex.txt')
      .writeAsStringSync('${plan.ffmpegFilterGraph}\n');
  File('${outDir.path}/plan.json').writeAsStringSync(plan.toCanonicalJson());
  File('${outDir.path}/plan_pretty.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(
      jsonDecode(plan.toCanonicalJson()),
    ),
  );

  stdout.writeln('configId=${config.id}');
  stdout.writeln('targetDurationMs=${config.targetDurationMs}');
  stdout.writeln('totalReelDurationMs=${plan.totalReelDurationMs}');
  stdout.writeln('sourceCoverageRatio=${plan.sourceCoverageRatio}');
  stdout.writeln('budgetUtilizationRatio=${plan.budgetUtilizationRatio}');
  stdout.writeln('segmentCount=${plan.segments.length}');
  stdout.writeln(
    'roles=${[for (final segment in plan.segments) segment.role.id].join(",")}',
  );
  stdout.writeln(
    'segmentIds=${[for (final segment in plan.segments) segment.segmentId].join(",")}',
  );
  stdout.writeln('hasPinnedHook=${plan.hasPinnedHook}');
  stdout.writeln('ffmpegFilterGraph=${plan.ffmpegFilterGraph}');
}
DART

echo
echo "=== Compile 6s Hook → Build → Climax → CTA highlight-reel plan ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_highlight_reel.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

FILTER_COMPLEX="$(tr -d '\n' < "${WORKDIR}/filter_complex.txt")"
if [[ -z "${FILTER_COMPLEX}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi

echo
echo "=== Render highlight reel with the planner filter graph ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/source_12s.mp4" \
  -filter_complex "${FILTER_COMPLEX}" \
  -map "[outv]" -map "[outa]" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 \
  "${WORKDIR}/highlight_out.mp4" >"${WORKDIR}/render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the highlight-reel filter graph" >&2
  echo "filter_complex=${FILTER_COMPLEX}" >&2
  cat "${WORKDIR}/render.log" >&2
  exit 1
}

if [[ ! -s "${WORKDIR}/highlight_out.mp4" ]]; then
  echo "E2E FAIL: highlight_out.mp4 is missing or empty" >&2
  exit 1
fi

echo
echo "=== Probe output duration, sync, and frame count ==="
ffprobe -v error \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/highlight_out.mp4"

ffprobe -v error \
  -count_frames \
  -show_entries stream=codec_type,codec_name,avg_frame_rate,r_frame_rate,duration,sample_rate,nb_frames,nb_read_frames \
  -show_entries format=duration,size \
  -of json "${WORKDIR}/highlight_out.mp4" >"${WORKDIR}/output_probe.json"

python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

work = Path(sys.argv[1])
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))
probe = json.loads((work / "output_probe.json").read_text(encoding="utf-8"))


def streams_by_type(data):
    found = {}
    for stream in data.get("streams", []):
        found[stream.get("codec_type")] = stream
    return found


def stream_duration(data, kind):
    stream = streams_by_type(data).get(kind)
    if stream is None:
        raise SystemExit(f"E2E FAIL: missing {kind} stream")
    if stream.get("duration") not in (None, "N/A"):
        return float(stream["duration"])
    fmt = data.get("format") or {}
    if fmt.get("duration") not in (None, "N/A"):
        return float(fmt["duration"])
    raise SystemExit(f"E2E FAIL: missing {kind} duration")


streams = streams_by_type(probe)
if "video" not in streams or "audio" not in streams:
    raise SystemExit("E2E FAIL: output is missing a video or audio stream")

video = streams["video"]
audio = streams["audio"]
video_dur = stream_duration(probe, "video")
audio_dur = stream_duration(probe, "audio")
format_dur = float((probe.get("format") or {}).get("duration"))
av_diff = abs(video_dur - audio_dur)
planned = float(plan["totalReelDurationMs"]) / 1000.0
target = float(plan["config"]["targetDurationMs"]) / 1000.0
plan_error = abs(format_dur - planned)

frames = 0
for key in ("nb_read_frames", "nb_frames"):
    raw = video.get(key)
    if raw not in (None, "N/A"):
        frames = int(raw)
        break

size = int((probe.get("format") or {}).get("size") or 0)
roles = [item.get("role") for item in plan.get("segments", [])]
segment_count = len(plan.get("segments", []))

print(
    f"planned={planned:.6f}s "
    f"target={target:.6f}s "
    f"output_format={format_dur:.6f}s "
    f"output_video={video_dur:.6f}s "
    f"output_audio={audio_dur:.6f}s "
    f"av_diff={av_diff:.6f}s "
    f"plan_error={plan_error:.6f}s "
    f"frames={frames} "
    f"size={size} "
    f"segments={segment_count} "
    f"roles={','.join(str(role) for role in roles)}"
)

if size <= 0:
    raise SystemExit("E2E FAIL: output MP4 is empty")
if frames <= 0:
    raise SystemExit("E2E FAIL: output video has no frames")
if plan_error > 0.25:
    raise SystemExit(
        f"E2E FAIL: output duration {format_dur:.6f}s differs from planned "
        f"{planned:.6f}s by {plan_error:.6f}s (limit 0.25s)"
    )
if format_dur > target + 0.25:
    raise SystemExit(
        f"E2E FAIL: output duration {format_dur:.6f}s exceeds target "
        f"{target:.6f}s by more than 0.25s"
    )
if av_diff > 0.20:
    raise SystemExit(
        f"E2E FAIL: A/V duration difference {av_diff:.6f}s exceeds 0.20s"
    )
print("duration, budget, sync and frame-count checks OK")
PY

echo
echo "E2E OK"
