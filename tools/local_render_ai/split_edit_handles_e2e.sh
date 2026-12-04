#!/usr/bin/env bash
# Synthesize three 8.0 s 30 fps 320x240 colour-block clips with distinct
# tones, run the Phase 24.01 SplitEditHandlePlanner on known picture
# cuts and (optional) planned word-level timestamps, compose with the
# planner's FFmpeg trim/atrim/concat command, and verify that picture
# cuts stay put while J-cut / L-cut audio handles lead or lag by the
# planned offset.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_split_edit_handles_e2e.XXXXXX)"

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
echo "=== Synthesize 8.0s 30fps 320x240 red/blue/green clips ==="
make_clip() {
  local name="$1" color="$2" freq="$3"
  ffmpeg -y -hide_banner -loglevel error \
    -f lavfi -i "color=c=${color}:s=320x240:r=30:d=8" \
    -f lavfi -i "sine=frequency=${freq}:sample_rate=48000:duration=8" \
    -filter_complex "[0:v]format=yuv420p[v]" \
    -map "[v]" -map 1:a \
    -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
    -c:a aac -ar 48000 -ac 2 -shortest \
    "${WORKDIR}/${name}"
}

make_clip shot_a.mp4 0xFF0000 440
make_clip shot_b.mp4 0x0000FF 880
make_clip shot_c.mp4 0x00FF00 1320

for name in shot_a.mp4 shot_b.mp4 shot_c.mp4; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: ${name} is missing or empty" >&2
    exit 1
  fi
done

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/shot_a.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_split_edit_handles.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

SplitEditShotSpan shot({
  required String id,
  required int start,
  required int end,
  int sourceIn = 1000,
  int mediaDuration = 8000,
  bool locked = false,
}) {
  final duration = end - start;
  return SplitEditShotSpan(
    shotId: id,
    videoClipId: 'v_$id',
    audioClipId: 'a_$id',
    startMs: start,
    endMs: end,
    sourceInMs: sourceIn,
    sourceOutMs: sourceIn + duration,
    mediaDurationMs: mediaDuration,
    locked: locked,
  );
}

List<SplitEditShotSpan> standardShots({
  bool lockB = false,
  int bSourceIn = 1000,
  int? bEnd,
}) {
  final midEnd = bEnd ?? 6000;
  return [
    shot(id: 'shot_a', start: 0, end: 3000),
    shot(id: 'shot_b', start: 3000, end: midEnd, sourceIn: bSourceIn, locked: lockB),
    shot(id: 'shot_c', start: midEnd, end: 8000),
  ];
}

void writeJson(File file, Object? value) {
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(value));
}

SplitEditHandlePlan mustPlan({
  required SplitEditHandleConfig config,
  required List<SplitEditShotSpan> shots,
  List<SplitEditHandleWordTimestamp>? words,
  bool requireWordTimestamps = false,
  String label = 'plan',
}) {
  const planner = SplitEditHandlePlanner();
  final outcome = planner.plan(
    config: config,
    sourceDurationMs: 8000,
    shots: shots,
    words: words,
    requireWordTimestamps: requireWordTimestamps,
  );
  if (!outcome.isOk) {
    stderr.writeln('PLAN FAIL $label: ${outcome.errorCode} ${outcome.errorMessage}');
    exit(1);
  }
  return outcome.plan!;
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_split_edit_handles.dart OUT_DIR');
    exit(2);
  }
  final outDir = Directory(args[0]);

  final interview = mustPlan(
    config: SplitEditHandleConfig.interviewNatural(),
    shots: standardShots(),
    label: 'interview_natural',
  );
  final documentary = mustPlan(
    config: SplitEditHandleConfig.documentaryOverlap(),
    shots: standardShots(),
    label: 'documentary_overlap',
  );
  final podcast = mustPlan(
    config: SplitEditHandleConfig.podcastTightHandles(),
    shots: standardShots(),
    label: 'podcast_tight_handles',
  );
  final trailer = mustPlan(
    config: SplitEditHandleConfig.trailerPunch(),
    shots: standardShots(),
    label: 'trailer_punch',
  );

  final dialogue = mustPlan(
    config: SplitEditHandleConfig.interviewNatural(),
    shots: standardShots(),
    words: [
      SplitEditHandleWordTimestamp(
        wordIndex: 0,
        text: 'hello',
        startMs: 2667,
        endMs: 2900,
      ),
      SplitEditHandleWordTimestamp(
        wordIndex: 1,
        text: 'there',
        startMs: 5200,
        endMs: 6333,
      ),
    ],
    label: 'dialogue_jl',
  );

  final missing = const SplitEditHandlePlanner().plan(
    config: SplitEditHandleConfig.interviewNatural(),
    sourceDurationMs: 8000,
    shots: standardShots(),
    requireWordTimestamps: true,
  );
  if (missing.isOk ||
      missing.errorCode != SplitEditHandleCodes.missingWordTimestamps) {
    stderr.writeln(
      'PLAN FAIL missing_words: expected '
      '${SplitEditHandleCodes.missingWordTimestamps}, '
      'got ${missing.errorCode}',
    );
    exit(1);
  }

  final locked = mustPlan(
    config: SplitEditHandleConfig.interviewNatural(),
    shots: standardShots(lockB: true),
    label: 'locked',
  );
  final close = mustPlan(
    config: SplitEditHandleConfig.interviewNatural(),
    shots: standardShots(bEnd: 3200),
    label: 'cuts_too_close',
  );
  final shortPreroll = mustPlan(
    config: SplitEditHandleConfig.interviewNatural(),
    shots: standardShots(bSourceIn: 100),
    label: 'insufficient_preroll',
  );

  writeJson(File('${outDir.path}/interview_natural_plan.json'), interview.toJson());
  writeJson(File('${outDir.path}/documentary_overlap_plan.json'), documentary.toJson());
  writeJson(File('${outDir.path}/podcast_tight_handles_plan.json'), podcast.toJson());
  writeJson(File('${outDir.path}/trailer_punch_plan.json'), trailer.toJson());
  writeJson(File('${outDir.path}/dialogue_jl_plan.json'), dialogue.toJson());
  writeJson(File('${outDir.path}/locked_plan.json'), locked.toJson());
  writeJson(File('${outDir.path}/close_plan.json'), close.toJson());
  writeJson(File('${outDir.path}/short_preroll_plan.json'), shortPreroll.toJson());
  writeJson(File('${outDir.path}/missing_words_outcome.json'), missing.toJson());

  String summarize(SplitEditHandlePlan plan) => plan.handles
      .map((h) => '${h.atMs}:${h.kind.id}:j${h.audioLeadMs}:l${h.audioLagMs}')
      .join(',');

  stdout.writeln('PLAN interview_natural handles=${summarize(interview)}');
  stdout.writeln('PLAN documentary_overlap handles=${summarize(documentary)}');
  stdout.writeln('PLAN podcast_tight_handles handles=${summarize(podcast)}');
  stdout.writeln('PLAN trailer_punch handles=${summarize(trailer)}');
  stdout.writeln(
    'PLAN dialogue_jl handles=${summarize(dialogue)} '
    'fromDialogue=${dialogue.handles.map((h) => h.fromDialogue).join(",")}',
  );
  stdout.writeln(
    'PLAN locked suppressed=${locked.suppressedHandles.map((s) => s.reason).toSet().join(",")}',
  );
  stdout.writeln(
    'PLAN close suppressed=${close.suppressedHandles.map((s) => '${s.atMs}:${s.reason}').join(",")}',
  );
  stdout.writeln(
    'PLAN short_preroll lead0=${shortPreroll.handles[0].audioLeadMs} '
    'warnings=${shortPreroll.handles[0].warnings.join(",")}',
  );
  stdout.writeln('PLAN missing_words code=${missing.errorCode}');
}
DART

echo
echo "=== Run SplitEditHandlePlanner ==="
dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/compile_split_edit_handles.dart" "${WORKDIR}"

export E2E_WORKDIR="${WORKDIR}"
python3 << 'PY'
import json
import os
import subprocess
import sys
from pathlib import Path

workdir = Path(os.environ["E2E_WORKDIR"])
limit = 0.15
audio_switch_tolerance_s = 0.050

def load(name: str) -> dict:
    return json.loads((workdir / name).read_text())


interview = load("interview_natural_plan.json")
documentary = load("documentary_overlap_plan.json")
podcast = load("podcast_tight_handles_plan.json")
trailer = load("trailer_punch_plan.json")
dialogue = load("dialogue_jl_plan.json")
locked = load("locked_plan.json")
close = load("close_plan.json")
short_preroll = load("short_preroll_plan.json")
missing = load("missing_words_outcome.json")


def handles_of(plan: dict):
    return [
        (
            h["atMs"],
            h["kind"],
            h["audioLeadMs"],
            h["audioLagMs"],
            h.get("audioSwitchMs"),
        )
        for h in plan["handles"]
    ]


if handles_of(interview) != [
    (3000, "j_cut", 333, 0, 2667),
    (6000, "j_cut", 333, 0, 5667),
]:
    raise SystemExit(f"E2E FAIL: unexpected interview handles {handles_of(interview)}")

if handles_of(documentary)[0][1:] != ("overlap", 533, 533, None):
    raise SystemExit(
        f"E2E FAIL: unexpected documentary handles {handles_of(documentary)}"
    )
if handles_of(podcast)[0][2] != 133 or handles_of(podcast)[0][3] != 133:
    raise SystemExit(f"E2E FAIL: unexpected podcast handles {handles_of(podcast)}")
if handles_of(trailer)[0][2] != 200 or handles_of(trailer)[0][3] != 67:
    raise SystemExit(f"E2E FAIL: unexpected trailer handles {handles_of(trailer)}")
if documentary["handles"][0]["audioLeadMs"] <= interview["handles"][0]["audioLeadMs"]:
    raise SystemExit("E2E FAIL: documentary overlap is not longer than interview lead")
if podcast["handles"][0]["audioLeadMs"] >= interview["handles"][0]["audioLeadMs"]:
    raise SystemExit("E2E FAIL: podcast tight handles are not shorter than interview")

if handles_of(dialogue) != [
    (3000, "j_cut", 333, 0, 2667),
    (6000, "l_cut", 0, 333, 6333),
]:
    raise SystemExit(f"E2E FAIL: unexpected dialogue J/L handles {handles_of(dialogue)}")
if not all(h["fromDialogue"] for h in dialogue["handles"]):
    raise SystemExit("E2E FAIL: dialogue handles were not marked fromDialogue")

if missing.get("isOk") or missing.get("errorCode") != "SPLIT_EDIT_HANDLES_MISSING_WORD_TIMESTAMPS":
    raise SystemExit(f"E2E FAIL: missing words outcome {missing}")

locked_reasons = {s["reason"] for s in locked["suppressedHandles"]}
if locked_reasons != {"locked"}:
    raise SystemExit(f"E2E FAIL: locked reasons {locked_reasons}")
if any(h["kind"] != "straight" for h in locked["handles"]):
    raise SystemExit("E2E FAIL: locked shots should produce straight cuts")

close_reasons = {s["reason"] for s in close["suppressedHandles"]}
if not close_reasons.intersection({"cuts_too_close", "min_picture_handle"}):
    raise SystemExit(f"E2E FAIL: close-cut reasons {close_reasons}")

if short_preroll["handles"][0]["audioLeadMs"] != 100:
    raise SystemExit(
        f"E2E FAIL: expected clamped lead 100ms, got {short_preroll['handles'][0]}"
    )
if "insufficient_duration" not in short_preroll["handles"][0]["warnings"]:
    raise SystemExit(
        f"E2E FAIL: short preroll warnings {short_preroll['handles'][0]['warnings']}"
    )

print(
    "planner interview_natural J-cuts 3000 lead=333 switch=2667; "
    "6000 lead=333 switch=5667"
)
print(
    "planner dialogue_jl J-cut 3000 lead=333 then L-cut 6000 lag=333; "
    "picture cuts stay at 3000 and 6000"
)
print(
    "planner presets lead/lag ms: "
    f"interview=333/0 documentary=533/533 podcast=133/133 trailer=200/67"
)
print("planner locked: both cuts suppressed (locked)")
print(f"planner close: suppressed {sorted(close_reasons)}")
print("planner short_preroll: lead clamped to 100ms (insufficient_duration)")
print("planner missing_words: SPLIT_EDIT_HANDLES_MISSING_WORD_TIMESTAMPS")


def compose(plan: dict, output: Path) -> None:
    args = []
    placeholders = {
        item["pathPlaceholder"]: str(workdir / f"{item['shotId']}.mp4")
        for item in plan["ffmpegCompose"]["inputs"]
    }
    output_name = plan["ffmpegCompose"]["outputFilename"]
    for arg in plan["ffmpegCompose"]["args"]:
        if arg in placeholders:
            args.append(placeholders[arg])
        elif arg in {"OUTPUT", output_name}:
            args.append(str(output))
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
        raise SystemExit(f"E2E FAIL: ffmpeg rejected compose for {output.name}")
    if not output.is_file() or output.stat().st_size <= 0:
        raise SystemExit(f"E2E FAIL: {output.name} is missing or empty")


interview_out = workdir / "interview_natural_out.mp4"
dialogue_out = workdir / "dialogue_jl_out.mp4"
documentary_out = workdir / "documentary_overlap_out.mp4"
print("=== Compose interview_natural, dialogue_jl, documentary_overlap ===")
compose(interview, interview_out)
compose(dialogue, dialogue_out)
compose(documentary, documentary_out)


def probe(path: Path) -> dict:
    raw = subprocess.check_output(
        [
            "ffprobe",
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


check_duration(interview_out, 8.0, "interview_natural")
check_duration(dialogue_out, 8.0, "dialogue_jl")
check_duration(documentary_out, 8.0, "documentary_overlap")


def sample_rgb(path: Path, t: float) -> tuple[int, int, int]:
    raw = subprocess.check_output(
        [
            "ffmpeg",
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(path),
            "-ss",
            f"{t:.3f}",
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


def is_red(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return r >= 160 and g < 80 and b < 80


def is_blue(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return b >= 160 and r < 80 and g < 80


def is_green(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return g >= 160 and r < 80 and b < 80


# Picture cuts must stay at 3.000s and 6.000s for every composed program.
frame_checks = [
    (1.500, is_red, "red shot_a"),
    (2.900, is_red, "red just before 3s cut"),
    (3.100, is_blue, "blue just after 3s cut"),
    (4.500, is_blue, "blue shot_b"),
    (5.900, is_blue, "blue just before 6s cut"),
    (6.100, is_green, "green just after 6s cut"),
    (7.000, is_green, "green shot_c"),
]
for label, path in (
    ("interview_natural", interview_out),
    ("dialogue_jl", dialogue_out),
    ("documentary_overlap", documentary_out),
):
    for t, pred, expected in frame_checks:
        rgb = sample_rgb(path, t)
        print(f"frame {label} t={t:.3f}s rgb={rgb} ({expected})")
        if not pred(rgb):
            raise SystemExit(
                f"E2E FAIL: {label} at {t:.3f}s rgb={rgb} did not match {expected}"
            )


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


def dominant_freq(path: Path, t: float, duration: float, candidates: list[int]) -> int:
    levels = {freq: mean_volume(path, t, duration, freq) for freq in candidates}
    return max(levels, key=levels.__getitem__)


def find_switch(path: Path, t0: float, t1: float, before_freq: int, after_freq: int) -> float:
    step = 0.010
    last_before = None
    t = t0
    while t <= t1 - step + 1e-9:
        before = mean_volume(path, t, step, before_freq)
        after = mean_volume(path, t, step, after_freq)
        if after > before:
            if last_before is None:
                return t
            return (last_before + t) / 2.0
        last_before = t
        t = round(t + step, 3)
    raise SystemExit(
        f"E2E FAIL: audio did not switch from {before_freq} to {after_freq} "
        f"between {t0:.3f}s and {t1:.3f}s"
    )


def check_switch(path: Path, label: str, planned_s: float, before_freq: int, after_freq: int) -> float:
    measured = find_switch(path, planned_s - 0.20, planned_s + 0.20, before_freq, after_freq)
    error_ms = abs(measured - planned_s) * 1000.0
    print(
        f"audio_switch {label} planned={planned_s:.3f}s measured={measured:.3f}s "
        f"error={error_ms:.1f}ms ({before_freq}Hz -> {after_freq}Hz)"
    )
    if abs(measured - planned_s) > audio_switch_tolerance_s:
        raise SystemExit(
            f"E2E FAIL: {label} audio switch {measured:.3f}s differs from "
            f"{planned_s:.3f}s by {error_ms:.1f}ms "
            f"(limit {audio_switch_tolerance_s * 1000:.0f}ms)"
        )
    return measured


# Interview: classic J-cuts, audio switches 333ms before each picture cut.
check_switch(interview_out, "interview_natural@3s", 2.667, 440, 880)
check_switch(interview_out, "interview_natural@6s", 5.667, 880, 1320)
# Mid-picture confirmation that audio has already followed the incoming shot.
for t, freq, other, where in (
    (1.50, 440, 880, "interview 1.5s"),
    (2.80, 880, 440, "interview J-handle 2.8s"),
    (4.50, 880, 440, "interview 4.5s"),
    (5.80, 1320, 880, "interview J-handle 5.8s"),
    (7.00, 1320, 880, "interview 7.0s"),
):
    level = mean_volume(interview_out, t, 0.10, freq)
    other_level = mean_volume(interview_out, t, 0.10, other)
    print(f"audio_band {where} {freq}Hz={level:.2f}dB {other}Hz={other_level:.2f}dB")
    if level <= -40 or level < other_level + 8:
        raise SystemExit(f"E2E FAIL: {where} is not dominated by {freq} Hz")

# Dialogue-driven: J-cut at 3s (switch 2.667) then L-cut at 6s (switch 6.333).
check_switch(dialogue_out, "dialogue_jl J@3s", 2.667, 440, 880)
check_switch(dialogue_out, "dialogue_jl L@6s", 6.333, 880, 1320)
# During the L-handle the picture is already green but audio is still 880 Hz.
l_handle_880 = mean_volume(dialogue_out, 6.150, 0.10, 880)
l_handle_1320 = mean_volume(dialogue_out, 6.150, 0.10, 1320)
print(
    f"audio_band dialogue L-handle 6.15s 880Hz={l_handle_880:.2f}dB "
    f"1320Hz={l_handle_1320:.2f}dB (picture is green)"
)
if l_handle_880 <= -40 or l_handle_880 < l_handle_1320 + 8:
    raise SystemExit("E2E FAIL: dialogue L-handle at 6.15s is not still 880 Hz")

# Documentary overlap: both tones present in the overlap window.
# First overlap is [2.467, 3.533].
mix_440 = mean_volume(documentary_out, 2.900, 0.20, 440)
mix_880 = mean_volume(documentary_out, 2.900, 0.20, 880)
print(f"audio_band documentary overlap 2.90s 440Hz={mix_440:.2f}dB 880Hz={mix_880:.2f}dB")
if mix_440 <= -45 or mix_880 <= -45:
    raise SystemExit("E2E FAIL: documentary overlap window is missing one of the tones")

print("picture-cut, handle-offset, duration, and A/V checks OK")
PY

echo
echo "E2E OK"
