#!/usr/bin/env bash
# Synthesize a 6.0 s 48 kHz mono dialogue test wav with rumble, voice
# core, sibilance and a noise floor, compile a cleanup chain in Dart,
# run it through FFmpeg 7.1.5, and assert measurable improvements.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P20_DIALOGUE_CLEANUP_E2E_DIR:-/tmp/studio_p20_dialogue_cleanup_e2e}"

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

# 6.0 s, 48 kHz mono float WAV. Designed component levels:
#   * silence [0.0, 1.5 s] and [4.5, 6.0 s]: -40 dB white noise
#   * active  [1.5, 4.5 s]: 40 Hz rumble at -4 dB, 400 Hz + 900 Hz
#     voice core at -10 dB each, 7 kHz sibilance at -4 dB
# The four tones can sum above 0 dBFS, so the active mix is scaled by
# 0.5 to stay inside aevalsrc's [-1, 1] range while preserving ratios.
# pcm_f32le keeps those levels intact for band measurements.
ffmpeg -y -hide_banner -loglevel error -f lavfi -i "aevalsrc=exprs='\
0.5*if(between(t\,1.5\,4.5),\
  0.63095734448*sin(2*PI*40*t)+\
  0.31622776601*sin(2*PI*400*t)+\
  0.31622776601*sin(2*PI*900*t)+\
  0.63095734448*sin(2*PI*7000*t),\
  0)+\
0.01*random(0)':s=48000:d=6" \
  -ar 48000 -ac 1 -c:a pcm_f32le \
  "${WORKDIR}/input.wav"

echo "Synthesized 6.0 s 48 kHz mono test WAV:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/input.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_cleanup.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: compile_cleanup.dart <graph.txt> <plan.json>');
    exit(2);
  }
  const planner = DialogueCleanupPlanner();
  final profile = DialogueDiagnosticProfile(
    integratedLufs: -12,
    truePeakDbTp: -0.5,
    noiseFloorDb: -40,
    lowFreqRumbleDb: -4,
    sibilanceExcessDb: 6,
  );
  final plan = planner.plan(
    profile: profile,
    presetId: DialogueCleanupPresetId.podcastCloseMic,
  );
  if (plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner returned an empty filter graph');
    exit(1);
  }
  if (!plan.filterGraph.contains('highpass=') ||
      !plan.filterGraph.contains('agate=') ||
      !plan.filterGraph.contains('equalizer=') ||
      !plan.filterGraph.contains('acompressor=') ||
      !plan.filterGraph.contains('alimiter=')) {
    stderr.writeln('E2E FAIL: compiled graph is missing a required stage');
    stderr.writeln(plan.filterGraph);
    exit(1);
  }
  File(args[0]).writeAsStringSync('${plan.filterGraph}\n');
  File(args[1]).writeAsStringSync('${plan.toCanonicalJson()}\n');
  stdout.writeln('preset=${plan.presetId.id}');
  stdout.writeln('cutoffHz=${plan.dePlosive.cutoffHz}');
  stdout.writeln('cascadeCount=${plan.dePlosive.cascadeCount}');
  stdout.writeln('sibilanceCutDb=${plan.deEsser.maxReductionDb}');
  stdout.writeln('gateThresholdDb=${plan.noiseGate.thresholdDb}');
  stdout.writeln('targetLufs=${plan.master.targetLufs}');
  stdout.writeln('ceilingDbTp=${plan.master.truePeakCeilingDbTp}');
  stdout.writeln(
    'estimatedRumbleReductionDb=${plan.estimate.estimatedRumbleReductionDb}',
  );
  stdout.writeln(
    'estimatedSibilanceReductionDb=${plan.estimate.estimatedSibilanceReductionDb}',
  );
  stdout.writeln('filterGraph=${plan.filterGraph}');
}
DART

echo
echo "=== Compile dialogue cleanup filter graph ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_cleanup.dart" \
  "${WORKDIR}/graph.txt" \
  "${WORKDIR}/plan.json") \
  | tee "${WORKDIR}/compile.log"

GRAPH="$(tr -d '\n' < "${WORKDIR}/graph.txt")"
if [[ -z "${GRAPH}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi
echo "Compiled -af graph: ${GRAPH}"

echo
echo "=== Render cleanup chain with FFmpeg ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -af "${GRAPH}" \
  -ar 48000 -ac 1 -c:a pcm_f32le \
  "${WORKDIR}/output.wav" >"${WORKDIR}/render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the compiled -af graph" >&2
  cat "${WORKDIR}/render.log" >&2
  exit 1
}
if [[ ! -s "${WORKDIR}/output.wav" ]]; then
  echo "E2E FAIL: ${WORKDIR}/output.wav is missing or empty" >&2
  exit 1
fi

probe_wav() {
  local input="$1"
  local out="$2"
  ffprobe -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,codec_name \
    -show_entries format=duration,size \
    -of json "${input}" >"${out}"
}

probe_wav "${WORKDIR}/input.wav" "${WORKDIR}/input_probe.json"
probe_wav "${WORKDIR}/output.wav" "${WORKDIR}/output_probe.json"

measure_volume() {
  local input="$1"
  local start="$2"
  local duration="$3"
  local af="$4"
  local label="$5"
  local log="${WORKDIR}/vol_${label}.log"
  ffmpeg -hide_banner -nostats \
    -ss "${start}" -t "${duration}" -i "${input}" \
    -af "${af},volumedetect" -f null - >"${log}" 2>&1 || {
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

echo
echo "=== Measure input / output bands ==="
# Mid-active window avoids gate attack/release edges.
measure_volume "${WORKDIR}/input.wav" 0.0 6.0 "anull" "in_all"
measure_volume "${WORKDIR}/output.wav" 0.0 6.0 "anull" "out_all"
measure_volume "${WORKDIR}/input.wav" 2.0 2.0 "bandpass=f=40:t=h:w=20" "in_40"
measure_volume "${WORKDIR}/output.wav" 2.0 2.0 "bandpass=f=40:t=h:w=20" "out_40"
measure_volume "${WORKDIR}/input.wav" 2.0 2.0 "bandpass=f=7000:t=h:w=400" "in_7k"
measure_volume "${WORKDIR}/output.wav" 2.0 2.0 "bandpass=f=7000:t=h:w=400" "out_7k"
measure_volume "${WORKDIR}/input.wav" 2.0 2.0 "highpass=f=300:poles=2,lowpass=f=1200" "in_voice"
measure_volume "${WORKDIR}/output.wav" 2.0 2.0 "highpass=f=300:poles=2,lowpass=f=1200" "out_voice"
measure_volume "${WORKDIR}/input.wav" 0.2 1.1 "anull" "in_sil"
measure_volume "${WORKDIR}/output.wav" 0.2 1.1 "anull" "out_sil"
measure_volume "${WORKDIR}/output.wav" 4.7 1.1 "anull" "out_sil2"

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

failures = []
inp = load("input_probe.json")
out = load("output_probe.json")
for label, probe in (("input", inp), ("output", out)):
    stream = probe["streams"][0]
    dur = duration_of(probe)
    if int(stream["sample_rate"]) != 48000:
        failures.append(f"{label} sample rate is {stream['sample_rate']}, expected 48000")
    if int(stream["channels"]) != 1:
        failures.append(f"{label} channels is {stream['channels']}, expected 1")
    if abs(dur - 6.0) > 0.05:
        failures.append(f"{label} duration is {dur:.6f}s, expected 6.0s ±0.05")

def vol(name):
    return load(f"vol_{name}.json")

in_all, out_all = vol("in_all"), vol("out_all")
in_40, out_40 = vol("in_40"), vol("out_40")
in_7k, out_7k = vol("in_7k"), vol("out_7k")
in_voice, out_voice = vol("in_voice"), vol("out_voice")
in_sil, out_sil = vol("in_sil"), vol("out_sil")
out_sil2 = vol("out_sil2")

rumble_drop = float(in_40["mean_db"]) - float(out_40["mean_db"])
sibilance_drop = float(in_7k["mean_db"]) - float(out_7k["mean_db"])
voice_drop = float(in_voice["mean_db"]) - float(out_voice["mean_db"])
noise_drop = float(in_sil["mean_db"]) - float(out_sil["mean_db"])
noise_drop_end = float(in_sil["mean_db"]) - float(out_sil2["mean_db"])
out_peak = float(out_all["max_db"])
ceiling = -1.0
peak_tolerance = 0.15

print(
    f"40 Hz rumble:  in={in_40['mean_db']:.3f} dB  out={out_40['mean_db']:.3f} dB  "
    f"drop={rumble_drop:.3f} dB"
)
print(
    f"7 kHz sibilance: in={in_7k['mean_db']:.3f} dB  out={out_7k['mean_db']:.3f} dB  "
    f"drop={sibilance_drop:.3f} dB"
)
print(
    f"Voice 300-1200 Hz: in={in_voice['mean_db']:.3f} dB  out={out_voice['mean_db']:.3f} dB  "
    f"drop={voice_drop:.3f} dB"
)
print(
    f"Silence floor: in={in_sil['mean_db']:.3f} dB  out={out_sil['mean_db']:.3f} dB  "
    f"drop={noise_drop:.3f} dB  (end {out_sil2['mean_db']:.3f} dB, drop {noise_drop_end:.3f} dB)"
)
print(
    f"Output peak: {out_peak:.3f} dB  ceiling={ceiling:.1f} dBTP  "
    f"limit={ceiling + peak_tolerance:.2f} dB"
)

if rumble_drop < 15.0:
    failures.append(
        f"40 Hz rumble dropped only {rumble_drop:.3f} dB, expected >= 15 dB"
    )
if sibilance_drop < 4.0:
    failures.append(
        f"7 kHz sibilance dropped only {sibilance_drop:.3f} dB, expected >= 4 dB"
    )
if out_peak > ceiling + peak_tolerance:
    failures.append(
        f"output peak {out_peak:.3f} dB exceeds ceiling {ceiling:.1f} + {peak_tolerance:.2f} dB"
    )
if voice_drop > 8.0:
    failures.append(
        f"voice core 300-1200 Hz dropped {voice_drop:.3f} dB, expected <= 8 dB"
    )
if noise_drop < 10.0 or noise_drop_end < 10.0:
    failures.append(
        f"silence floor dropped {noise_drop:.3f} / {noise_drop_end:.3f} dB, expected >= 10 dB"
    )

if failures:
    print("E2E FAIL:")
    for item in failures:
        print(f"  - {item}")
    sys.exit(1)

print(
    "E2E OK  "
    f"rumble={rumble_drop:.3f} dB  sibilance={sibilance_drop:.3f} dB  "
    f"voice_drop={voice_drop:.3f} dB  noise_drop={noise_drop:.3f} dB  "
    f"peak={out_peak:.3f} dB"
)
PY
