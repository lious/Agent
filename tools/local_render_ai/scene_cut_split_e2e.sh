#!/usr/bin/env bash
# Synthesize a 9.0 s 30 fps 320x240 MP4 with four visually distinct
# hard-cut shots, extract per-frame FFmpeg scdet / scene scores, run
# the Phase 20.02 SceneCutDetectorPlanner, slice the four shots with
# the planner's FFmpeg commands, and verify durations with ffprobe.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_scene_cut_e2e.XXXXXX)"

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
echo "=== Synthesize 9.0s 30fps 320x240 four-shot hard-cut fixture ==="
# Shots:
#   0.0–2.0 s  solid red + white grid / box
#   2.0–4.5 s  SMPTE color bars
#   4.5–7.0 s  deep blue + white stripes
#   7.0–9.0 s  testsrc2 motion pattern
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=red:s=320x240:r=30:d=2,drawgrid=width=40:height=40:thickness=2:color=white,drawbox=x=40:y=40:w=240:h=160:t=6:c=white" \
  -f lavfi -i "smptebars=s=320x240:r=30:d=2.5" \
  -f lavfi -i "color=c=0x000080:s=320x240:r=30:d=2.5,drawbox=x=0:y=20:w=iw:h=16:t=fill:c=white,drawbox=x=0:y=80:w=iw:h=16:t=fill:c=white,drawbox=x=0:y=140:w=iw:h=16:t=fill:c=white,drawbox=x=0:y=200:w=iw:h=16:t=fill:c=white" \
  -f lavfi -i "testsrc2=s=320x240:r=30:d=2" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=9" \
  -filter_complex "[0:v][1:v][2:v][3:v]concat=n=4:v=1:a=0,format=yuv420p[v]" \
  -map "[v]" -map 4:a \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/source_9s.mp4"

if [[ ! -s "${WORKDIR}/source_9s.mp4" ]]; then
  echo "E2E FAIL: source_9s.mp4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source_9s.mp4"

echo
echo "=== Extract per-frame scdet + scene + luma scores ==="
ffmpeg -hide_banner -loglevel error -i "${WORKDIR}/source_9s.mp4" \
  -vf "scdet=t=0,select='gte(scene,0)',signalstats,metadata=print:file=${WORKDIR}/scdet.txt" \
  -f null -

if [[ ! -s "${WORKDIR}/scdet.txt" ]]; then
  echo "E2E FAIL: scdet metadata file is missing or empty" >&2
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

cat > "${WORKDIR}/compile_scene_cut.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

void main(List<String> args) {
  if (args.length != 3) {
    stderr.writeln(
      'usage: compile_scene_cut.dart <metadata> <source-duration-ms> <output-dir>',
    );
    exit(2);
  }
  final metadataPath = args[0];
  final sourceDurationMs = int.parse(args[1]);
  final outDir = Directory(args[2]);

  final samples = _parseMetadata(File(metadataPath).readAsStringSync());
  if (samples.isEmpty) {
    stderr.writeln('E2E FAIL: no frame-change samples parsed from metadata');
    exit(1);
  }

  final config = SceneCutConfig.standardEditorial();
  const planner = SceneCutDetectorPlanner();
  final plan = planner.plan(
    config: config,
    sourceDurationMs: sourceDurationMs,
    samples: samples,
  );

  File('${outDir.path}/plan.json').writeAsStringSync(plan.toCanonicalJson());
  File('${outDir.path}/plan_pretty.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(
      jsonDecode(plan.toCanonicalJson()),
    ),
  );
  File('${outDir.path}/ffmpeg_commands.json').writeAsStringSync(
    jsonEncode({
      'commands': [
        for (final command in plan.ffmpegSliceCommands) command.toJson(),
      ],
    }),
  );

  stdout.writeln('configId=${config.id}');
  stdout.writeln('fps=${plan.fps}');
  stdout.writeln('frameCount=${plan.frameCount}');
  stdout.writeln('sampleCount=${samples.length}');
  stdout.writeln('sourceDurationMs=${plan.sourceDurationMs}');
  stdout.writeln('cutCount=${plan.cuts.length}');
  stdout.writeln('shotCount=${plan.shots.length}');
  stdout.writeln(
    'cutTimestampsMs=${[for (final cut in plan.cuts) cut.timestampMs].join(",")}',
  );
  stdout.writeln(
    'cutKinds=${[for (final cut in plan.cuts) cut.kind.id].join(",")}',
  );
  stdout.writeln(
    'cutScores=${[for (final cut in plan.cuts) cut.score].join(",")}',
  );
  stdout.writeln(
    'shotIds=${[for (final shot in plan.shots) shot.shotId].join(",")}',
  );
  stdout.writeln(
    'shotDurationsMs=${[for (final shot in plan.shots) shot.durationMs].join(",")}',
  );
  stdout.writeln('suppressedCount=${plan.suppressedCandidates.length}');

  const expected = <int>[2000, 4500, 7000];
  const toleranceMs = 100;
  if (plan.cuts.length != 3 || plan.shots.length != 4) {
    stderr.writeln(
      'E2E FAIL: expected 3 cuts and 4 shots, '
      'got ${plan.cuts.length} cuts and ${plan.shots.length} shots',
    );
    exit(1);
  }
  for (var i = 0; i < expected.length; i++) {
    final error = (plan.cuts[i].timestampMs - expected[i]).abs();
    stdout.writeln(
      'cut[$i]=${plan.cuts[i].timestampMs}ms expected=${expected[i]}ms error=${error}ms',
    );
    if (error > toleranceMs) {
      stderr.writeln(
        'E2E FAIL: cut[$i] at ${plan.cuts[i].timestampMs} ms is more than '
        '${toleranceMs} ms from expected ${expected[i]} ms',
      );
      exit(1);
    }
    if (plan.cuts[i].kind != SceneCutKind.hardCut) {
      stderr.writeln(
        'E2E FAIL: cut[$i] was ${plan.cuts[i].kind.id}, expected hardCut',
      );
      exit(1);
    }
  }
}

List<FrameChangeSample> _parseMetadata(String text) {
  final samples = <FrameChangeSample>[];
  final framePattern = RegExp(r'^frame:(\d+)\s+pts:\S+\s+pts_time:(\S+)');
  final metaPattern = RegExp(r'^lavfi\.([^=]+)=(.*)$');
  var frameIndex = -1;
  var ptsTime = 0.0;
  final fields = <String, String>{};

  void flush() {
    if (frameIndex < 0) return;
    final scdRaw = double.tryParse(fields['scd.score'] ?? '') ?? 0.0;
    final sceneRaw = double.tryParse(fields['scene_score'] ?? '') ?? 0.0;
    final yAvg = double.tryParse(fields['signalstats.YAVG'] ?? '') ?? 128.0;
    final scd = scdRaw > 1.0 ? scdRaw / 100.0 : scdRaw;
    var sceneScore = sceneRaw;
    if (scd > sceneScore) sceneScore = scd;
    if (sceneScore < 0) sceneScore = 0;
    if (sceneScore > 1) sceneScore = 1;
    var luma = yAvg / 255.0;
    if (luma < 0) luma = 0;
    if (luma > 1) luma = 1;
    final timestampMs = (ptsTime * 1000.0).round();
    samples.add(
      FrameChangeSample(
        frameIndex: frameIndex,
        timestampMs: timestampMs < 0 ? 0 : timestampMs,
        sceneScore: sceneScore,
        lumaMean: luma,
        histogramDiff: scd < 0 ? 0 : (scd > 1 ? 1 : scd),
      ),
    );
  }

  for (final line in text.split('\n')) {
    final frameMatch = framePattern.firstMatch(line);
    if (frameMatch != null) {
      flush();
      frameIndex = int.parse(frameMatch.group(1)!);
      ptsTime = double.parse(frameMatch.group(2)!);
      fields.clear();
      continue;
    }
    final metaMatch = metaPattern.firstMatch(line);
    if (metaMatch != null) {
      fields[metaMatch.group(1)!] = metaMatch.group(2)!.trim();
    }
  }
  flush();
  return samples;
}
DART

echo
echo "=== Run SceneCutDetectorPlanner on real FFmpeg scores ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_scene_cut.dart" \
  "${WORKDIR}/scdet.txt" 9000 "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

if [[ ! -s "${WORKDIR}/plan.json" || ! -s "${WORKDIR}/ffmpeg_commands.json" ]]; then
  echo "E2E FAIL: planner did not write plan / command files" >&2
  exit 1
fi

echo
echo "=== Slice four shots with planner FFmpeg commands ==="
python3 - "${WORKDIR}" << 'PY'
import json
import subprocess
import sys
from pathlib import Path

work = Path(sys.argv[1])
source = work / "source_9s.mp4"
commands = json.loads((work / "ffmpeg_commands.json").read_text(encoding="utf-8"))
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))

items = commands.get("commands") or []
if len(items) != 4:
    raise SystemExit(f"E2E FAIL: expected 4 FFmpeg slice commands, got {len(items)}")

for item in items:
    args = []
    for arg in item["args"]:
        if arg == "INPUT":
            args.append(str(source))
        elif arg == item["outputFilename"]:
            args.append(str(work / item["outputFilename"]))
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
        raise SystemExit(
            f"E2E FAIL: ffmpeg rejected slice command for {item['outputFilename']}"
        )
    output = work / item["outputFilename"]
    if not output.is_file() or output.stat().st_size <= 0:
        raise SystemExit(f"E2E FAIL: {output.name} is missing or empty")
    print(
        f"sliced {item['shotId']} start={item['startSec']} "
        f"duration={item['durationSec']} -> {output.name} "
        f"size={output.stat().st_size}"
    )

expected = [2.0, 2.5, 2.5, 2.0]
print("expected_shot_durations_s=" + ",".join(f"{value:.3f}" for value in expected))
print("planned_shot_durations_ms=" + ",".join(str(s["durationMs"]) for s in plan["shots"]))
PY

echo
echo "=== Probe sliced shot durations and frame counts ==="
python3 - "${WORKDIR}" << 'PY'
import json
import subprocess
import sys
from pathlib import Path

work = Path(sys.argv[1])
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))
expected = [2.0, 2.5, 2.5, 2.0]
limit = 0.15

def probe(path: Path) -> dict:
    raw = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-count_frames",
            "-show_entries",
            "stream=codec_type,duration,nb_frames,nb_read_frames",
            "-show_entries",
            "format=duration,size",
            "-of",
            "json",
            str(path),
        ],
        text=True,
    )
    return json.loads(raw)


def duration_of(data: dict) -> float:
    fmt = data.get("format") or {}
    if fmt.get("duration") not in (None, "N/A"):
        return float(fmt["duration"])
    for stream in data.get("streams") or []:
        if stream.get("codec_type") == "video" and stream.get("duration") not in (
            None,
            "N/A",
        ):
            return float(stream["duration"])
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


print("cut_timestamps_ms=" + ",".join(str(c["timestampMs"]) for c in plan["cuts"]))
for index, expected_dur in enumerate(expected, start=1):
    name = f"shot_{index:03d}.mp4"
    path = work / name
    if not path.is_file() or path.stat().st_size <= 0:
        raise SystemExit(f"E2E FAIL: {name} is missing or empty")
    data = probe(path)
    measured = duration_of(data)
    frames = frame_count(data)
    size = int((data.get("format") or {}).get("size") or path.stat().st_size)
    error = abs(measured - expected_dur)
    planned = float(plan["shots"][index - 1]["durationMs"]) / 1000.0
    print(
        f"{name} planned={planned:.3f}s expected={expected_dur:.3f}s "
        f"measured={measured:.6f}s error={error:.6f}s frames={frames} size={size}"
    )
    if frames <= 0:
        raise SystemExit(f"E2E FAIL: {name} has no video frames")
    if error > limit:
        raise SystemExit(
            f"E2E FAIL: {name} duration {measured:.6f}s differs from "
            f"expected {expected_dur:.3f}s by {error:.6f}s (limit {limit:.2f}s)"
        )

print("shot duration and frame-count checks OK")
PY

echo
echo "E2E OK"
