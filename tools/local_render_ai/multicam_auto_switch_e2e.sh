#!/usr/bin/env bash
# Synthesize three 8.0 s 30 fps 320x240 colour-block angles with
# distinct tones, run the Phase 23.02 SpeakerEnergyAutoSwitchPlanner
# on known energy envelopes consistent with the synthesis (A 0-3s,
# B 3-6s, C 6-8s), compose with the planner's FFmpeg trim/concat
# command, and verify duration, A/V sync, mid-shot colours, audio
# follow vs locked-master, and the minimum-shot hold.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_multicam_auto_switch_e2e.XXXXXX)"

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
echo "=== Synthesize 8.0s 30fps 320x240 red/blue/green angles ==="
# Each angle is a solid colour plus a constant identifying tone so
# follow-video vs locked-master audio can be checked independently of
# the (known) energy envelopes fed to the planner.
make_angle() {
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

make_angle cam_a.mp4 0xFF0000 440
make_angle cam_b.mp4 0x0000FF 880
make_angle cam_c.mp4 0x00FF00 1320

for name in cam_a.mp4 cam_b.mp4 cam_c.mp4; do
  if [[ ! -s "${WORKDIR}/${name}" ]]; then
    echo "E2E FAIL: ${name} is missing or empty" >&2
    exit 1
  fi
done

ffprobe -v error \
  -show_entries stream=codec_name,codec_type,avg_frame_rate,duration,sample_rate,nb_frames \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/cam_a.mp4"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_auto_switch.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';

EnergyEnvelopeSample s(int t, double e) =>
    EnergyEnvelopeSample(timestampMs: t, energy: e);

SpeakerEnergyAngleInput angle(
  String id,
  List<EnergyEnvelopeSample> samples, {
  bool isMaster = false,
}) {
  return SpeakerEnergyAngleInput(
    angleId: id,
    energySamples: samples,
    isMaster: isMaster,
  );
}

void writeJson(File file, Object? value) {
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(value));
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_auto_switch.dart OUT_DIR');
    exit(2);
  }
  final outDir = Directory(args[0]);

  const planner = SpeakerEnergyAutoSwitchPlanner();
  const durationMs = 8000;

  final trio = [
    angle('cam_a', [s(0, 0.85), s(3000, 0.08)], isMaster: true),
    angle('cam_b', [s(0, 0.08), s(3000, 0.90), s(6000, 0.08)]),
    angle('cam_c', [s(0, 0.08), s(6000, 0.88)]),
  ];

  final talk = planner.plan(
    config: SpeakerEnergyAutoSwitchConfig.talkShow(),
    sourceDurationMs: durationMs,
    angles: trio,
  );
  if (!talk.isOk) {
    stderr.writeln('PLAN FAIL talk_show: ${talk.errorCode} ${talk.errorMessage}');
    exit(1);
  }

  final locked = planner.plan(
    config: SpeakerEnergyAutoSwitchConfig.interviewLockedMaster(),
    sourceDurationMs: durationMs,
    angles: trio,
  );
  if (!locked.isOk) {
    stderr.writeln(
      'PLAN FAIL interview_locked_master: ${locked.errorCode} ${locked.errorMessage}',
    );
    exit(1);
  }

  final spike = planner.plan(
    config: SpeakerEnergyAutoSwitchConfig.talkShow(),
    sourceDurationMs: durationMs,
    angles: [
      angle('cam_a', [s(0, 0.80)], isMaster: true),
      angle('cam_b', [s(0, 0.08), s(400, 0.95), s(700, 0.08)]),
      angle('cam_c', [s(0, 0.08)]),
    ],
  );
  if (!spike.isOk) {
    stderr.writeln('PLAN FAIL min_shot: ${spike.errorCode} ${spike.errorMessage}');
    exit(1);
  }

  writeJson(File('${outDir.path}/talk_show_plan.json'), talk.plan!.toJson());
  writeJson(File('${outDir.path}/locked_master_plan.json'), locked.plan!.toJson());
  writeJson(File('${outDir.path}/min_shot_plan.json'), spike.plan!.toJson());

  stdout.writeln(
    'PLAN talk_show cuts=${talk.plan!.cuts.map((c) => '${c.atMs}:${c.toAngleId}').join(',')} '
    'shots=${talk.plan!.shots.map((s) => '${s.startMs}-${s.endMs}:${s.angleId}').join(',')} '
    'minShot=${talk.plan!.config.minShotDurationMs}',
  );
  stdout.writeln(
    'PLAN locked_master cuts=${locked.plan!.cuts.map((c) => '${c.atMs}:${c.toAngleId}').join(',')} '
    'audioLocked=${locked.plan!.audioTrack.lockedMaster} '
    'audioAngle=${locked.plan!.audioTrack.masterAngleId} '
    'audioSegments=${locked.plan!.audioTrack.segments.length}',
  );
  stdout.writeln(
    'PLAN min_shot cuts=${spike.plan!.cuts.length} '
    'shots=${spike.plan!.shots.length} '
    'held=${spike.plan!.suppressedCandidates.map((s) => s.reason).toSet().join(',')}',
  );
}
DART

echo
echo "=== Run SpeakerEnergyAutoSwitchPlanner ==="
dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/compile_auto_switch.dart" "${WORKDIR}"

export E2E_WORKDIR="${WORKDIR}"
python3 << 'PY'
import json
import os
import subprocess
import sys
from pathlib import Path

workdir = Path(os.environ["E2E_WORKDIR"])
limit = 0.15

def load(name: str) -> dict:
    return json.loads((workdir / name).read_text())


talk = load("talk_show_plan.json")
locked = load("locked_master_plan.json")
spike = load("min_shot_plan.json")

# --- Planner assertions -------------------------------------------------
talk_cuts = [(c["atMs"], c["toAngleId"]) for c in talk["cuts"]]
if talk_cuts != [(3000, "cam_b"), (6000, "cam_c")]:
    raise SystemExit(f"E2E FAIL: unexpected talk_show cuts {talk_cuts}")

talk_shots = [(s["startMs"], s["endMs"], s["angleId"]) for s in talk["shots"]]
if talk_shots != [(0, 3000, "cam_a"), (3000, 6000, "cam_b"), (6000, 8000, "cam_c")]:
    raise SystemExit(f"E2E FAIL: unexpected talk_show shots {talk_shots}")

min_shot = int(talk["config"]["minShotDurationMs"])
for start, end, angle in talk_shots:
    if end - start < min_shot:
        raise SystemExit(
            f"E2E FAIL: talk_show shot {start}-{end}:{angle} shorter than minShot {min_shot}"
        )

if not locked["audioTrack"]["lockedMaster"]:
    raise SystemExit("E2E FAIL: interview_locked_master audio is not locked")
if locked["audioTrack"]["masterAngleId"] != "cam_a":
    raise SystemExit("E2E FAIL: locked master is not cam_a")
if len(locked["audioTrack"]["segments"]) != 1:
    raise SystemExit("E2E FAIL: locked audio should be a single segment")
if [c["toAngleId"] for c in locked["cuts"]] != ["cam_b", "cam_c"]:
    raise SystemExit(f"E2E FAIL: unexpected locked cuts {locked['cuts']}")

if spike["cuts"]:
    raise SystemExit(f"E2E FAIL: min-shot spike produced cuts {spike['cuts']}")
if len(spike["shots"]) != 1 or spike["shots"][0]["durationMs"] != 8000:
    raise SystemExit(f"E2E FAIL: min-shot spike produced shots {spike['shots']}")
reasons = {s["reason"] for s in spike["suppressedCandidates"]}
if "min_shot_hold" not in reasons:
    raise SystemExit(f"E2E FAIL: min-shot spike reasons {reasons} missing min_shot_hold")

print(
    "planner talk_show cuts=3000:cam_b,6000:cam_c "
    "shots=0-3000:cam_a,3000-6000:cam_b,6000-8000:cam_c"
)
print(
    "planner locked_master picture cuts match talk_show; "
    "audio locked to cam_a for 0-8000"
)
print("planner min_shot: 400-700 ms cam_b spike held (min_shot_hold), 1 shot 8000 ms")


# --- Compose both programs ---------------------------------------------
def compose(plan: dict, output: Path) -> None:
    args = []
    placeholders = {
        item["pathPlaceholder"]: str(workdir / f"{item['angleId']}.mp4")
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


talk_out = workdir / "talk_show_out.mp4"
locked_out = workdir / "locked_master_out.mp4"
print("=== Compose talk_show and interview_locked_master ===")
compose(talk, talk_out)
compose(locked, locked_out)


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


def check_duration(path: Path, expected: float, label: str) -> None:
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


check_duration(talk_out, 8.0, "talk_show")
check_duration(locked_out, 8.0, "locked_master")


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


def is_red(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return r >= 160 and g < 80 and b < 80


def is_blue(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return b >= 160 and r < 80 and g < 80


def is_green(rgb: tuple[int, int, int]) -> bool:
    r, g, b = rgb
    return g >= 160 and r < 80 and b < 80


frame_checks = [
    (1.5, is_red, "red cam_a"),
    (4.5, is_blue, "blue cam_b"),
    (7.0, is_green, "green cam_c"),
]
for label, path in (("talk_show", talk_out), ("locked_master", locked_out)):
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


# Follow-video: 440 Hz on shot 1, 880 Hz on shot 2, 1320 Hz on shot 3.
talk_bands = {
    "t1.5_440": mean_volume(talk_out, 1.5, 0.20, 440),
    "t1.5_880": mean_volume(talk_out, 1.5, 0.20, 880),
    "t4.5_880": mean_volume(talk_out, 4.5, 0.20, 880),
    "t4.5_440": mean_volume(talk_out, 4.5, 0.20, 440),
    "t7.0_1320": mean_volume(talk_out, 7.0, 0.20, 1320),
    "t7.0_440": mean_volume(talk_out, 7.0, 0.20, 440),
}
print(
    "talk_show audio_bands_dB "
    + " ".join(f"{k}={v:.2f}" for k, v in talk_bands.items())
)
if talk_bands["t1.5_440"] <= -40 or talk_bands["t1.5_440"] < talk_bands["t1.5_880"] + 10:
    raise SystemExit("E2E FAIL: talk_show 1.5s is not dominated by 440 Hz cam_a")
if talk_bands["t4.5_880"] <= -40 or talk_bands["t4.5_880"] < talk_bands["t4.5_440"] + 10:
    raise SystemExit("E2E FAIL: talk_show 4.5s is not dominated by 880 Hz cam_b")
if talk_bands["t7.0_1320"] <= -40 or talk_bands["t7.0_1320"] < talk_bands["t7.0_440"] + 10:
    raise SystemExit("E2E FAIL: talk_show 7.0s is not dominated by 1320 Hz cam_c")

# Locked master: 440 Hz remains dominant in every picture window.
locked_bands = {
    "t1.5_440": mean_volume(locked_out, 1.5, 0.20, 440),
    "t4.5_440": mean_volume(locked_out, 4.5, 0.20, 440),
    "t4.5_880": mean_volume(locked_out, 4.5, 0.20, 880),
    "t7.0_440": mean_volume(locked_out, 7.0, 0.20, 440),
    "t7.0_1320": mean_volume(locked_out, 7.0, 0.20, 1320),
}
print(
    "locked_master audio_bands_dB "
    + " ".join(f"{k}={v:.2f}" for k, v in locked_bands.items())
)
for key in ("t1.5_440", "t4.5_440", "t7.0_440"):
    if locked_bands[key] <= -40:
        raise SystemExit(f"E2E FAIL: locked_master {key} is missing 440 Hz master audio")
if locked_bands["t4.5_440"] < locked_bands["t4.5_880"] + 10:
    raise SystemExit("E2E FAIL: locked_master 4.5s still follows cam_b audio")
if locked_bands["t7.0_440"] < locked_bands["t7.0_1320"] + 10:
    raise SystemExit("E2E FAIL: locked_master 7.0s still follows cam_c audio")

print("marker, duration, and A/V checks OK")
PY

echo
echo "E2E OK"
