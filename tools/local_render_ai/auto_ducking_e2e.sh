#!/usr/bin/env bash
# Synthesize a 48 kHz music bed and a pulsed speech sidechain, compile
# a sidechain-compress filter graph in Dart, run it through FFmpeg
# 7.1.5, and check that music drops under speech and recovers after.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P15_AUTO_DUCKING_E2E_DIR:-/tmp/studio_p15_auto_ducking_e2e}"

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

# 6 s, 48 kHz stereo music bed: 220 Hz + 330 Hz at a stable ~-14 dBFS
# RMS. Two explicit aevalsrc channels avoid a mono-to-stereo pan law.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
0.20*sin(2*PI*220*t)+0.20*sin(2*PI*330*t)|\
0.20*sin(2*PI*220*t)+0.20*sin(2*PI*330*t)':s=48000:d=6" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/music.wav"

# Matching 6 s speech sidechain: silence, then a -4 dBFS 1 kHz pulse
# from 1.5–3.5 s, then silence again.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
if(between(t\,1.5\,3.5)\,0.630957*sin(2*PI*1000*t)\,0)|\
if(between(t\,1.5\,3.5)\,0.630957*sin(2*PI*1000*t)\,0)':s=48000:d=6" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/voice.wav"

echo "Synthesized music and voice WAVs:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/music.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_ducking.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'usage: compile_ducking.dart <sidechain.txt> <volume.txt>',
    );
    exit(2);
  }
  const planner = SidechainDuckingPlanner();
  final plan = planner.plan(
    spec: AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue),
    musicDurationSec: 6.0,
    speechRegions: [
      DuckingSpeechRegion(startSec: 1.5, endSec: 3.5),
    ],
  );
  if (plan.sidechainFilterGraph.isEmpty || plan.volumeFilterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner returned an empty filter graph');
    exit(1);
  }
  File(args[0]).writeAsStringSync('${plan.sidechainFilterGraph}\n');
  File(args[1]).writeAsStringSync('${plan.volumeFilterGraph}\n');
  stdout.writeln('preset=${plan.spec.presetId}');
  stdout.writeln('thresholdDb=${plan.spec.thresholdDb}');
  stdout.writeln('duckAmountDb=${plan.spec.duckAmountDb}');
  stdout.writeln('sidechainFilterGraph=${plan.sidechainFilterGraph}');
  stdout.writeln('volumeFilterGraph=${plan.volumeFilterGraph}');
  stdout.writeln('segments=${plan.envelope.length}');
}
DART

echo
echo "=== Compile sidechain and volume filter graphs ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_ducking.dart" \
  "${WORKDIR}/sidechain_graph.txt" \
  "${WORKDIR}/volume_graph.txt") \
  | tee "${WORKDIR}/compile.log"

SIDECHAIN_GRAPH="$(tr -d '\n' < "${WORKDIR}/sidechain_graph.txt")"
VOLUME_GRAPH="$(tr -d '\n' < "${WORKDIR}/volume_graph.txt")"
if [[ -z "${SIDECHAIN_GRAPH}" || -z "${VOLUME_GRAPH}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi
echo "Compiled sidechain graph: ${SIDECHAIN_GRAPH}"
echo "Compiled volume graph: ${VOLUME_GRAPH}"

echo
echo "=== Apply sidechaincompress with FFmpeg ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/music.wav" \
  -i "${WORKDIR}/voice.wav" \
  -filter_complex "${SIDECHAIN_GRAPH}" \
  -map "[ducked]" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/ducked.wav" >"${WORKDIR}/render_sidechain.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the compiled sidechaincompress graph" >&2
  cat "${WORKDIR}/render_sidechain.log" >&2
  exit 1
}

if [[ ! -s "${WORKDIR}/ducked.wav" ]]; then
  echo "E2E FAIL: ducked WAV is missing or empty" >&2
  exit 1
fi

echo
echo "=== Apply volume envelope graph with FFmpeg (syntax check) ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/music.wav" \
  -af "${VOLUME_GRAPH}" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/volume_shaped.wav" >"${WORKDIR}/render_volume.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the compiled volume envelope graph" >&2
  cat "${WORKDIR}/render_volume.log" >&2
  exit 1
}

if [[ ! -s "${WORKDIR}/volume_shaped.wav" ]]; then
  echo "E2E FAIL: volume-shaped WAV is missing or empty" >&2
  exit 1
fi

measure_volume() {
  local input="$1"
  local start="$2"
  local duration="$3"
  local label="$4"
  local log="${WORKDIR}/vol_${label}.log"
  ffmpeg -hide_banner -nostats \
    -ss "${start}" -t "${duration}" -i "${input}" \
    -af volumedetect -f null - >"${log}" 2>&1 || {
    echo "E2E FAIL: volumedetect failed for ${label}" >&2
    cat "${log}" >&2
    exit 1
  }
  python3 - "${log}" "${WORKDIR}/vol_${label}.json" "${label}" << 'PY'
import json, re, sys
log_path, out_path, label = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(log_path, encoding="utf-8", errors="replace").read()
def grab(name):
    match = re.search(rf"{name}:\s*([+-]?\d+(?:\.\d+)?)\s*dB", text)
    if not match:
        raise SystemExit(f"E2E FAIL: missing {name} in {label} log")
    return float(match.group(1))
mean = grab("mean_volume")
peak = grab("max_volume")
payload = {"label": label, "mean_db": mean, "max_db": peak}
json.dump(payload, open(out_path, "w", encoding="utf-8"), indent=2)
print(f"{label}: mean={mean:.3f} dB  max={peak:.3f} dB")
PY
}

measure_astats() {
  local input="$1"
  local start="$2"
  local duration="$3"
  local label="$4"
  local log="${WORKDIR}/astats_${label}.log"
  ffmpeg -hide_banner -nostats \
    -ss "${start}" -t "${duration}" -i "${input}" \
    -af astats=metadata=1:reset=1 -f null - >"${log}" 2>&1 || {
    echo "E2E FAIL: astats failed for ${label}" >&2
    cat "${log}" >&2
    exit 1
  }
  python3 - "${log}" "${WORKDIR}/astats_${label}.json" "${label}" << 'PY'
import json, re, sys
log_path, out_path, label = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(log_path, encoding="utf-8", errors="replace").read()
match = re.search(r"RMS level dB:\s*([+-]?\d+(?:\.\d+)?)", text)
if not match:
    raise SystemExit(f"E2E FAIL: missing RMS level in {label} astats log")
rms = float(match.group(1))
payload = {"label": label, "rms_db": rms}
json.dump(payload, open(out_path, "w", encoding="utf-8"), indent=2)
print(f"{label}: astats_rms={rms:.3f} dB")
PY
}

probe_stream() {
  local input="$1"
  local out="$2"
  ffprobe -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,codec_name \
    -show_entries format=duration,size \
    -of json "${input}" >"${out}"
}

echo
echo "=== Probe input / output streams ==="
probe_stream "${WORKDIR}/music.wav" "${WORKDIR}/music_probe.json"
probe_stream "${WORKDIR}/ducked.wav" "${WORKDIR}/ducked_probe.json"
probe_stream "${WORKDIR}/volume_shaped.wav" "${WORKDIR}/volume_probe.json"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/ducked.wav"

echo
echo "=== Volume: pre-silence, active duck, post-recovery ==="
# Skip the first 200 ms of the pre-silence window; the active window
# sits inside the 1.5–3.5 s pulse after attack has settled; the post
# window starts 1 s after the pulse ends so release (250 ms) is done.
measure_volume "${WORKDIR}/music.wav" 0.2 1.0 "music_pre"
measure_volume "${WORKDIR}/music.wav" 1.8 1.4 "music_active"
measure_volume "${WORKDIR}/music.wav" 4.5 1.0 "music_post"
measure_volume "${WORKDIR}/ducked.wav" 0.2 1.0 "ducked_pre"
measure_volume "${WORKDIR}/ducked.wav" 1.8 1.4 "ducked_active"
measure_volume "${WORKDIR}/ducked.wav" 4.5 1.0 "ducked_post"

echo
echo "=== astats RMS confirmation ==="
measure_astats "${WORKDIR}/music.wav" 0.2 1.0 "music_pre"
measure_astats "${WORKDIR}/ducked.wav" 0.2 1.0 "ducked_pre"
measure_astats "${WORKDIR}/ducked.wav" 1.8 1.4 "ducked_active"
measure_astats "${WORKDIR}/ducked.wav" 4.5 1.0 "ducked_post"

python3 - "${WORKDIR}" << 'PY'
import json, sys
from pathlib import Path

work = Path(sys.argv[1])

def load(name):
    return json.loads((work / name).read_text(encoding="utf-8"))

def duration_of(probe):
    stream = probe["streams"][0]
    fmt = probe["format"]
    value = stream.get("duration") or fmt.get("duration")
    return float(value)

music_probe = load("music_probe.json")
ducked_probe = load("ducked_probe.json")
volume_probe = load("volume_probe.json")
music_stream = music_probe["streams"][0]
ducked_stream = ducked_probe["streams"][0]
volume_stream = volume_probe["streams"][0]
music_dur = duration_of(music_probe)
ducked_dur = duration_of(ducked_probe)
volume_dur = duration_of(volume_probe)

failures = []

if int(ducked_stream["sample_rate"]) != 48000:
    failures.append(
        f"ducked sample rate is {ducked_stream['sample_rate']}, expected 48000"
    )
if int(ducked_stream["channels"]) != 2:
    failures.append(
        f"ducked channels is {ducked_stream['channels']}, expected 2"
    )
if abs(ducked_dur - 6.0) > 0.05:
    failures.append(f"ducked duration is {ducked_dur:.6f}s, expected 6.0s ±0.05")
if abs(ducked_dur - music_dur) > 0.05:
    failures.append(
        f"ducked duration {ducked_dur:.6f}s differs from music {music_dur:.6f}s"
    )
if int(volume_stream["sample_rate"]) != 48000:
    failures.append(
        f"volume-shaped sample rate is {volume_stream['sample_rate']}, expected 48000"
    )
if abs(volume_dur - 6.0) > 0.05:
    failures.append(
        f"volume-shaped duration is {volume_dur:.6f}s, expected 6.0s ±0.05"
    )

def mean(name):
    return float(load(f"vol_{name}.json")["mean_db"])

music_pre = mean("music_pre")
music_active = mean("music_active")
music_post = mean("music_post")
ducked_pre = mean("ducked_pre")
ducked_active = mean("ducked_active")
ducked_post = mean("ducked_post")

drop_vs_input = music_active - ducked_active
drop_vs_pre = ducked_pre - ducked_active
recover_vs_pre = abs(ducked_post - ducked_pre)
recover_vs_orig = abs(ducked_post - music_post)

print(
    f"music:  sr={music_stream['sample_rate']} ch={music_stream['channels']} "
    f"dur={music_dur:.6f}s"
)
print(
    f"ducked: sr={ducked_stream['sample_rate']} ch={ducked_stream['channels']} "
    f"dur={ducked_dur:.6f}s"
)
print(
    f"pre-silence:  music={music_pre:.3f} dB  ducked={ducked_pre:.3f} dB"
)
print(
    f"active duck:  music={music_active:.3f} dB  ducked={ducked_active:.3f} dB  "
    f"drop_vs_input={drop_vs_input:.3f} dB  drop_vs_pre={drop_vs_pre:.3f} dB"
)
print(
    f"post-recover: music={music_post:.3f} dB  ducked={ducked_post:.3f} dB  "
    f"delta_vs_pre={recover_vs_pre:.3f} dB  delta_vs_orig={recover_vs_orig:.3f} dB"
)

if drop_vs_input < 6.0:
    failures.append(
        f"active duck vs input is only {drop_vs_input:.3f} dB, expected >= 6 dB"
    )
if drop_vs_pre < 6.0:
    failures.append(
        f"active duck vs pre-silence is only {drop_vs_pre:.3f} dB, expected >= 6 dB"
    )
if recover_vs_pre > 1.5:
    failures.append(
        f"post-silence vs pre-silence differs by {recover_vs_pre:.3f} dB, expected <= 1.5 dB"
    )
if recover_vs_orig > 1.5:
    failures.append(
        f"post-silence vs original music differs by {recover_vs_orig:.3f} dB, expected <= 1.5 dB"
    )

if failures:
    print("E2E FAIL:")
    for item in failures:
        print(f"  - {item}")
    sys.exit(1)

print("E2E OK")
PY
