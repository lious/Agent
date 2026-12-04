#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 320x240 fixture with colour / tone markers
# on known filler windows, run the Phase 22.02 FillerCutPlanner on
# caller-supplied word timestamps (no ASR), apply the planner's FFmpeg
# trim/concat command, and verify duration, A/V sync, and that cut
# windows disappeared while protected windows remained.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_filler_cut_e2e.XXXXXX)"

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
echo "=== Synthesize 8.0s 30fps 320x240 colour/tone fixture ==="
# Segment colours / tones:
#   0.0-2.0 grey 440 Hz      (sentence-start "Um" + speech)
#   2.0-2.4 red  1000 Hz     (filler "um" — should be cut)
#   2.4-3.2 grey 440 Hz      (kept speech)
#   3.2-3.8 blue 2000 Hz     (filler "you know" — should be cut)
#   3.8-5.2 grey 440 Hz      (lexical "like a plan")
#   5.2-5.6 yellow 250 Hz    (filler "嗯" — should be cut)
#   5.6-6.4 grey 440 Hz      (kept speech)
#   6.4-6.8 magenta 3000 Hz  (locked "uh" — should be kept)
#   6.8-8.0 grey 440 Hz      (thanks)
#
# Expected remaining after three cuts (400+600+400 ms): 6.600 s.
# Locked magenta remaps to output 5.000-5.400 s.

make_seg() {
  local name="$1" color="$2" freq="$3" dur="$4"
  ffmpeg -y -hide_banner -loglevel error \
    -f lavfi -i "color=c=${color}:s=320x240:r=30:d=${dur}" \
    -f lavfi -i "sine=frequency=${freq}:sample_rate=48000:duration=${dur}" \
    -filter_complex "[0:v]format=yuv420p[v]" \
    -map "[v]" -map 1:a \
    -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
    -c:a aac -ar 48000 -ac 2 -shortest \
    "${WORKDIR}/${name}"
}

make_seg seg_grey1.mp4 0x2A2A2A 440 2.0
make_seg seg_red.mp4 0xFF0000 1000 0.4
make_seg seg_grey2.mp4 0x2A2A2A 440 0.8
make_seg seg_blue.mp4 0x0000FF 2000 0.6
make_seg seg_grey3.mp4 0x2A2A2A 440 1.4
make_seg seg_yellow.mp4 0xFFFF00 250 0.4
make_seg seg_grey4.mp4 0x2A2A2A 440 0.8
make_seg seg_magenta.mp4 0xFF00FF 3000 0.4
make_seg seg_grey5.mp4 0x2A2A2A 440 1.2

cat > "${WORKDIR}/concat.txt" << 'LIST'
file 'seg_grey1.mp4'
file 'seg_red.mp4'
file 'seg_grey2.mp4'
file 'seg_blue.mp4'
file 'seg_grey3.mp4'
file 'seg_yellow.mp4'
file 'seg_grey4.mp4'
file 'seg_magenta.mp4'
file 'seg_grey5.mp4'
LIST

ffmpeg -y -hide_banner -loglevel error \
  -f concat -safe 0 -i "${WORKDIR}/concat.txt" \
  -c copy \
  "${WORKDIR}/source_8s.mp4"

if [[ ! -s "${WORKDIR}/source_8s.mp4" ]]; then
  echo "E2E FAIL: source_8s.mp4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source_8s.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_filler_cut.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

FillerCutWordTimestamp w({
  required int i,
  required String text,
  required int start,
  required int end,
  bool userEdited = false,
  bool locked = false,
}) {
  return FillerCutWordTimestamp(
    wordIndex: i,
    text: text,
    startMs: start,
    endMs: end,
    userEdited: userEdited,
    locked: locked,
  );
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: compile_filler_cut.dart <source-duration-ms> <output-dir>');
    exit(2);
  }
  final sourceDurationMs = int.parse(args[0]);
  final outDir = Directory(args[1]);

  final config = FillerCutConfig.interviewSafe().copyWith(
    padBeforeMs: 0,
    padAfterMs: 0,
    minKeepDurationMs: 0,
    minFillerDurationMs: 0,
    sentenceStartProtect: true,
    fps: 30,
  );
  const planner = FillerCutPlanner();

  final missing = planner.plan(config: config, sourceDurationMs: sourceDurationMs);
  if (missing.isOk ||
      missing.errorCode != FillerCutCodes.missingWordTimestamps) {
    stderr.writeln(
      'E2E FAIL: empty timestamps must return '
      '${FillerCutCodes.missingWordTimestamps}, got '
      '${missing.errorCode}',
    );
    exit(1);
  }

  final words = <FillerCutWordTimestamp>[
    w(i: 0, text: 'Um', start: 0, end: 400),
    w(i: 1, text: 'today', start: 400, end: 1000),
    w(i: 2, text: 'we', start: 1000, end: 1600),
    w(i: 3, text: 'talk', start: 1600, end: 2000),
    w(i: 4, text: 'um', start: 2000, end: 2400),
    w(i: 5, text: 'about', start: 2400, end: 3200),
    w(i: 6, text: 'you', start: 3200, end: 3500),
    w(i: 7, text: 'know', start: 3500, end: 3800),
    w(i: 8, text: 'like', start: 3800, end: 4100),
    w(i: 9, text: 'a', start: 4100, end: 4300),
    w(i: 10, text: 'plan', start: 4300, end: 4800),
    w(i: 11, text: 'and', start: 4800, end: 5200),
    w(i: 12, text: '嗯', start: 5200, end: 5600),
    w(i: 13, text: 'ideas', start: 5600, end: 6400),
    w(i: 14, text: 'uh', start: 6400, end: 6800, locked: true),
    w(i: 15, text: 'thanks', start: 6800, end: 8000),
  ];

  final outcome = planner.plan(
    config: config,
    sourceDurationMs: sourceDurationMs,
    words: words,
  );
  if (!outcome.isOk || outcome.plan == null) {
    stderr.writeln(
      'E2E FAIL: planner rejected known timestamps: '
      '${outcome.errorCode} ${outcome.errorMessage}',
    );
    exit(1);
  }
  final plan = outcome.plan!;

  File('${outDir.path}/missing.json')
      .writeAsStringSync(missing.toCanonicalJson());
  File('${outDir.path}/plan.json').writeAsStringSync(plan.toCanonicalJson());
  File('${outDir.path}/ffmpeg_commands.json').writeAsStringSync(
    jsonEncode({
      'commands': [for (final command in plan.ffmpegCutCommands) command.toJson()],
    }),
  );
  stdout.writeln('missing_error_code=${missing.errorCode}');
  stdout.writeln(
    'cuts=${[for (final cut in plan.cuts) '${cut.startMs}-${cut.endMs}:${cut.matchedLexeme}'].join(',')}',
  );
  stdout.writeln(
    'suppressed=${[for (final hit in plan.suppressed) '${hit.matchedLexeme}:${hit.reason}'].join(',')}',
  );
  stdout.writeln('remaining_duration_ms=${plan.remainingDurationMs}');
  stdout.writeln('kept_word_count=${plan.keptWordCount}');
  stdout.writeln('total_word_count=${plan.totalWordCount}');
}
DART

echo
echo "=== Run FillerCutPlanner on known word timestamps (no ASR) ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_filler_cut.dart" \
  8000 "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

if [[ ! -s "${WORKDIR}/plan.json" || ! -s "${WORKDIR}/ffmpeg_commands.json" ]]; then
  echo "E2E FAIL: planner did not write plan / command files" >&2
  exit 1
fi

echo
echo "=== Apply planner FFmpeg trim/concat command ==="
python3 - "${WORKDIR}" << 'PY'
import json
import subprocess
import sys
from pathlib import Path

work = Path(sys.argv[1])
source = work / "source_8s.mp4"
output = work / "filler_cut_output.mp4"
commands = json.loads((work / "ffmpeg_commands.json").read_text(encoding="utf-8"))
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))

items = commands.get("commands") or []
if len(items) != 1:
    raise SystemExit(f"E2E FAIL: expected 1 FFmpeg command, got {len(items)}")

item = items[0]
args = []
for arg in item["args"]:
    if arg == "INPUT":
        args.append(str(source))
    elif arg in {"OUTPUT", item.get("outputFilename")}:
        args.append(str(output))
    else:
        args.append(arg)

result = subprocess.run(["ffmpeg", *args], check=False, capture_output=True, text=True)
if result.returncode != 0:
    sys.stderr.write(result.stderr)
    raise SystemExit("E2E FAIL: ffmpeg rejected the planner cut command")
if not output.is_file() or output.stat().st_size <= 0:
    raise SystemExit("E2E FAIL: filler_cut_output.mp4 is missing or empty")
print(f"wrote {output.name} size={output.stat().st_size}")
print("planned_cuts_ms=" + ",".join(f"{c['startMs']}-{c['endMs']}" for c in plan["cuts"]))
print(f"planned_remaining_ms={plan['remainingDurationMs']}")
PY

echo
echo "=== Probe duration, A/V sync, cuts, and kept markers ==="
python3 - "${WORKDIR}" << 'PY'
import json
import subprocess
import sys
from pathlib import Path

work = Path(sys.argv[1])
output = work / "filler_cut_output.mp4"
plan = json.loads((work / "plan.json").read_text(encoding="utf-8"))
missing = json.loads((work / "missing.json").read_text(encoding="utf-8"))
limit = 0.15
frame_ms = 1000.0 / 30.0

if missing.get("errorCode") != "FILLER_CUT_MISSING_WORD_TIMESTAMPS":
    raise SystemExit(
        f"E2E FAIL: missing-timestamp error code was {missing.get('errorCode')}"
    )

cuts = plan["cuts"]
expected_cuts = [(2000, 2400, "um"), (3200, 3800, "you know"), (5200, 5600, "嗯")]
if len(cuts) != 3:
    raise SystemExit(f"E2E FAIL: expected 3 cuts, got {len(cuts)}: {cuts}")
for (exp_start, exp_end, exp_lex), cut in zip(expected_cuts, cuts):
    start = int(cut["startMs"])
    end = int(cut["endMs"])
    if abs(start - exp_start) > frame_ms or abs(end - exp_end) > frame_ms:
        raise SystemExit(
            f"E2E FAIL: cut {cut} differs from expected {exp_start}-{exp_end} "
            f"by more than one frame"
        )
    if cut["matchedLexeme"] != exp_lex:
        raise SystemExit(
            f"E2E FAIL: cut lexeme {cut['matchedLexeme']} != {exp_lex}"
        )
    print(f"cut_ok {start}-{end} {cut['matchedLexeme']}")

suppressed = {f"{s['matchedLexeme']}:{s['reason']}" for s in plan["suppressed"]}
if "um:sentence_start_protect" not in suppressed:
    raise SystemExit(f"E2E FAIL: sentence-start Um was not protected: {suppressed}")
if "uh:locked" not in suppressed:
    raise SystemExit(f"E2E FAIL: locked uh was not suppressed: {suppressed}")
if any(s["matchedLexeme"] == "like" and s["reason"] == "filler_lexicon" for s in cuts):
    raise SystemExit("E2E FAIL: lexical 'like' was cut")
print("protected_ok sentence_start=Um locked=uh lexical_like=kept")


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


def stream_duration(data: dict, kind: str) -> float | None:
    for stream in data.get("streams") or []:
        if stream.get("codec_type") == kind and stream.get("duration") not in (
            None,
            "N/A",
        ):
            return float(stream["duration"])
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


data = probe(output)
measured = duration_of(data)
audio_dur = stream_duration(data, "audio")
video_dur = stream_duration(data, "video")
frames = frame_count(data)
size = int((data.get("format") or {}).get("size") or output.stat().st_size)
expected = float(plan["remainingDurationMs"]) / 1000.0
error = abs(measured - expected)
av_diff = None
if audio_dur is not None and video_dur is not None:
    av_diff = abs(audio_dur - video_dur)
elif audio_dur is not None:
    av_diff = abs(audio_dur - measured)

print(
    f"output planned={expected:.3f}s measured={measured:.6f}s "
    f"error={error:.6f}s frames={frames} size={size} "
    f"video={video_dur} audio={audio_dur} av_diff={av_diff}"
)
if frames <= 0:
    raise SystemExit("E2E FAIL: output has no video frames")
if size <= 0:
    raise SystemExit("E2E FAIL: output file is empty")
if error > limit:
    raise SystemExit(
        f"E2E FAIL: duration {measured:.6f}s differs from planned "
        f"{expected:.3f}s by {error:.6f}s (limit {limit:.2f}s)"
    )
if av_diff is None:
    raise SystemExit("E2E FAIL: missing audio or video duration for A/V sync")
if av_diff > limit:
    raise SystemExit(
        f"E2E FAIL: A/V duration diff {av_diff:.6f}s exceeds {limit:.2f}s"
    )
if audio_dur is not None and abs(audio_dur - expected) > limit:
    raise SystemExit(
        f"E2E FAIL: audio duration {audio_dur:.6f}s differs from planned "
        f"{expected:.3f}s by more than {limit:.2f}s"
    )


def sample_rgb(path: Path, t: float) -> tuple[int, int, int]:
    raw = subprocess.check_output(
        [
            "ffmpeg",
            "-hide_banner",
            "-loglevel",
            "error",
            "-ss",
            f"{t:.3f}",
            "-i",
            str(path),
            "-vframes",
            "1",
            "-vf",
            "scale=1:1:flags=area,format=rgb24",
            "-f",
            "rawvideo",
            "pipe:1",
        ]
    )
    if len(raw) < 3:
        raise SystemExit(f"E2E FAIL: could not sample frame at {t:.3f}s")
    return raw[0], raw[1], raw[2]


def mean_volume(path: Path, t: float, duration: float, freq: int, width: int = 60) -> float:
    result = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-nostats",
            "-ss",
            f"{t:.3f}",
            "-t",
            f"{duration:.3f}",
            "-i",
            str(path),
            "-af",
            f"bandpass=f={freq}:width_type=h:w={width},volumedetect",
            "-f",
            "null",
            "-",
        ],
        check=False,
        capture_output=True,
        text=True,
    )
    text = result.stderr
    for line in text.splitlines():
        if "mean_volume:" in line:
            return float(line.split("mean_volume:")[1].split("dB")[0].strip())
    raise SystemExit(f"E2E FAIL: volumedetect produced no mean_volume at {t:.3f}s\n{text}")


def is_grey(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return max(r, g, b) - min(r, g, b) < 30 and 20 <= r <= 80


def is_red(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return r >= 160 and g < 80 and b < 80


def is_blue(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return b >= 160 and r < 80 and g < 80


def is_yellow(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return r >= 160 and g >= 160 and b < 80


def is_magenta(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return r >= 160 and b >= 160 and g < 80


samples = {
    "kept_open_1.000": (1.000, is_grey, "grey opening speech"),
    "after_um_cut_2.100": (2.100, is_grey, "grey after um cut (not red)"),
    "lexical_like_3.200": (3.200, is_grey, "grey lexical like window (not blue)"),
    "after_cn_cut_4.500": (4.500, is_grey, "grey after 嗯 cut (not yellow)"),
    "locked_uh_5.200": (5.200, is_magenta, "magenta locked uh remapped"),
}

for name, (t, pred, label) in samples.items():
    rgb = sample_rgb(output, t)
    print(f"frame {name} t={t:.3f}s rgb={rgb} ({label})")
    if not pred(rgb):
        raise SystemExit(
            f"E2E FAIL: {name} at {t:.3f}s rgb={rgb} did not match {label}"
        )
    if name.startswith("after_um") and is_red(rgb):
        raise SystemExit("E2E FAIL: red um window is still present")
    if name.startswith("lexical") and is_blue(rgb):
        raise SystemExit("E2E FAIL: blue you-know window is still present")
    if name.startswith("after_cn") and is_yellow(rgb):
        raise SystemExit("E2E FAIL: yellow 嗯 window is still present")

# Narrow bandpass checks: cut tones (1000 / 2000 / 250 Hz) must be
# near the leakage floor measured on the kept 440 Hz window, while
# 440 Hz speech and the remapped 3000 Hz locked "uh" remain strong.
keep_band = mean_volume(output, 1.000, 0.20, 440)
locked_band = mean_volume(output, 5.100, 0.20, 3000)
um_band = mean_volume(output, 2.050, 0.20, 1000)
blue_band = mean_volume(output, 2.900, 0.20, 2000)
yellow_band = mean_volume(output, 4.350, 0.20, 250)
leak_1000 = mean_volume(output, 1.000, 0.20, 1000)
leak_2000 = mean_volume(output, 1.000, 0.20, 2000)
leak_250 = mean_volume(output, 1.000, 0.20, 250)
print(
    f"audio_bands_dB um1000={um_band:.2f} youknow2000={blue_band:.2f} "
    f"cn250={yellow_band:.2f} speech440={keep_band:.2f} locked3000={locked_band:.2f} "
    f"leak1000={leak_1000:.2f} leak2000={leak_2000:.2f} leak250={leak_250:.2f}"
)
if keep_band <= -40:
    raise SystemExit("E2E FAIL: kept 440 Hz speech window is too quiet")
if locked_band <= -40:
    raise SystemExit("E2E FAIL: locked 3000 Hz uh window is missing from the output")
for name, value, floor in (
    ("1000 Hz um", um_band, leak_1000),
    ("2000 Hz you-know", blue_band, leak_2000),
    ("250 Hz 嗯", yellow_band, leak_250),
):
    if value > floor + 6:
        raise SystemExit(
            f"E2E FAIL: {name} tone still present ({value:.2f} dB, "
            f"leakage floor {floor:.2f} dB)"
        )

print("marker, duration, and A/V checks OK")
PY

echo
echo "E2E OK"
