#!/usr/bin/env bash
# Synthesize test media, compile a 9.03 filter graph via
# AiPipelineRenderCompiler, render a real MP4, and probe the result.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P9_RENDER_E2E_DIR:-/tmp/studio_p9_ai_render_e2e}"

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

# 16:9 1280x720 color-bar source, 3 seconds @ 30 fps, no embedded audio.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc=size=1280x720:rate=30:duration=3" \
  -c:v libx264 -pix_fmt yuv420p -preset ultrafast -an \
  "${WORKDIR}/src.mp4"

# Simulated 8.02 denoised voice track: 48 kHz 440 Hz sine, 3 seconds.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=3" \
  -c:a pcm_s16le \
  "${WORKDIR}/voice.wav"

# Bilingual SRT (Chinese + English) for 8.04 hard-burn.
cat > "${WORKDIR}/bilingual.srt" << 'SRT'
1
00:00:00,000 --> 00:00:02,000
欢迎来到工作室
Welcome to the studio

2
00:00:02,000 --> 00:00:03,000
九比十六导出测试
9:16 export test
SRT

# Temporary Dart driver in /tmp: import the compiler from the workspace
# package config so E2E executes the real AiPipelineRenderCompiler.
PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile.dart <spec.json>');
    exit(2);
  }
  final raw = jsonDecode(File(args[0]).readAsStringSync());
  if (raw is! Map) {
    stderr.writeln('spec JSON must be an object');
    exit(2);
  }
  final spec = AiRenderPipelineSpec.fromJson({
    for (final entry in raw.entries) entry.key.toString(): entry.value,
  });
  final result = const AiPipelineRenderCompiler().compile(spec);
  stdout.write(jsonEncode(result.toJson()));
}
DART

# 9:16 center square crop of the 1280x720 source, scaled to 720x1280,
# plus 8.02 voice-replace, YouTube loudnorm, and SRT hard-burn.
python3 - << PY
import json
from pathlib import Path
workdir = Path("${WORKDIR}")
spec = {
    "inputVideoPath": str(workdir / "src.mp4"),
    "outputPath": str(workdir / "out.mp4"),
    "reframe": {
        "crop": {"width": 720, "height": 720, "x": 280, "y": 0},
        "target": {"preset": "9:16", "width": 720, "height": 1280},
    },
    "voiceReplace": {"denoisedAudioPath": str(workdir / "voice.wav")},
    "loudness": {"presetId": "youtube"},
    "subtitle": {
        "path": str(workdir / "bilingual.srt"),
        "format": "srt",
        "mode": "hardBurn",
    },
    "encode": {
        "videoCodec": "libx264",
        "audioCodec": "aac",
        "container": "mp4",
        "pixelFormat": "yuv420p",
        "audioSampleRate": 48000,
        "videoPreset": "ultrafast",
        "faststart": True,
    },
}
(workdir / "spec.json").write_text(json.dumps(spec, ensure_ascii=False, indent=2), encoding="utf-8")
PY

echo "Compiling filter graph with AiPipelineRenderCompiler"
dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/compile.dart" "${WORKDIR}/spec.json" \
  > "${WORKDIR}/compile.json"

# Extract argv without putting a second copy of the compiler in the repo.
python3 - "${WORKDIR}/compile.json" "${WORKDIR}/ffmpeg.args" << 'PY'
import json, sys
from pathlib import Path

result_path = Path(sys.argv[1])
args_path = Path(sys.argv[2])
result = json.loads(result_path.read_text(encoding="utf-8"))
args = result.get("args")
filter_complex = result.get("filterComplex") or ""
if not isinstance(args, list) or not args:
    print("E2E FAIL: compiler returned no args", file=sys.stderr)
    sys.exit(1)
if "crop=720:720:280:0,scale=720:1280" not in filter_complex:
    print(f"E2E FAIL: missing 9:16 crop/scale in filter_complex: {filter_complex}", file=sys.stderr)
    sys.exit(1)
if "loudnorm=I=-14:TP=-1.0:LRA=11" not in filter_complex:
    print(f"E2E FAIL: missing YouTube loudnorm in filter_complex: {filter_complex}", file=sys.stderr)
    sys.exit(1)
if "subtitles=filename=" not in filter_complex:
    print(f"E2E FAIL: missing subtitle hard-burn in filter_complex: {filter_complex}", file=sys.stderr)
    sys.exit(1)
args_path.write_text("\n".join(args) + "\n", encoding="utf-8")
print("Compiled filter_complex=" + filter_complex)
print("Compiled args=" + " ".join(args))
PY

# Reconstruct argv from the compiler output and run a real FFmpeg export.
mapfile -t FFMPEG_ARGS < "${WORKDIR}/ffmpeg.args"
echo "Rendering ${WORKDIR}/out.mp4"
if ! ffmpeg "${FFMPEG_ARGS[@]}" -loglevel error 2>"${WORKDIR}/ffmpeg.err"; then
  echo "E2E FAIL: ffmpeg render failed" >&2
  cat "${WORKDIR}/ffmpeg.err" >&2
  echo "args: ${FFMPEG_ARGS[*]}" >&2
  exit 1
fi

if [[ ! -s "${WORKDIR}/out.mp4" ]]; then
  echo "E2E FAIL: output MP4 missing or empty: ${WORKDIR}/out.mp4" >&2
  exit 1
fi

ffprobe -v error -show_streams -show_format -of json "${WORKDIR}/out.mp4" \
  > "${WORKDIR}/probe.json"

python3 - "${WORKDIR}/probe.json" << 'PY'
import json, sys
from pathlib import Path

probe = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
streams = probe.get("streams") or []
video = next((s for s in streams if s.get("codec_type") == "video"), None)
audio = next((s for s in streams if s.get("codec_type") == "audio"), None)
errors = []

if video is None:
    errors.append("output has no video stream")
else:
    width = int(video.get("width") or 0)
    height = int(video.get("height") or 0)
    if width != 720 or height != 1280:
        errors.append(f"resolution is {width}x{height}, expected 720x1280")

if audio is None:
    errors.append("output has no audio stream")
else:
    rate = int(audio.get("sample_rate") or 0)
    if rate != 48000:
        errors.append(f"audio sample rate is {rate}, expected 48000")

duration = probe.get("format", {}).get("duration")
try:
    duration_f = float(duration)
except (TypeError, ValueError):
    duration_f = None
    errors.append(f"duration is not a number: {duration!r}")
else:
    if duration_f < 2.5 or duration_f > 3.5:
        errors.append(f"duration is {duration_f:.3f}s, expected ~3s")

if errors:
    print("E2E FAIL:", file=sys.stderr)
    for item in errors:
        print(f"  - {item}", file=sys.stderr)
    print(json.dumps(probe, ensure_ascii=False, indent=2), file=sys.stderr)
    sys.exit(1)

print(
    "E2E measured "
    f"resolution={video.get('width')}x{video.get('height')} "
    f"videoCodec={video.get('codec_name')} "
    f"audioCodec={audio.get('codec_name')} "
    f"audioSampleRate={audio.get('sample_rate')} "
    f"durationSec={duration_f:.3f}"
)
PY

echo "E2E OK"
