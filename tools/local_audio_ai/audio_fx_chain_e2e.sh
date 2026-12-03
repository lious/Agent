#!/usr/bin/env bash
# Synthesize a 48 kHz fixture with a noise floor, a speech-like bed,
# and peak pulses; compile the Podcast Voice FX chain in Dart; run the
# resulting FFmpeg 7.1 filter graph; and check duration, peak control,
# and gate reduction.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P13_AUDIO_FX_E2E_DIR:-/tmp/studio_p13_audio_fx_chain_e2e}"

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

# 6 s, 48 kHz stereo generated as two explicit aevalsrc
# channels (avoid mono->stereo -3 dB pan law):
#   0.0–1.5 s  low-level bipolar noise (~-54 dBFS peak)
#   1.5–4.0 s  speech-like mid band with slow AM
#   4.0–5.5 s  quiet bed plus isolated 50 ms 0.98-amplitude pulses
#   5.5–6.0 s  return to the low noise floor
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
if(lt(t\,1.5)\,0.002*(2*random(0)-1)\,
if(lt(t\,4.0)\,(0.16+0.04*sin(2*PI*3*t))*(sin(2*PI*220*t)+0.6*sin(2*PI*800*t)+0.35*sin(2*PI*1600*t)+0.2*sin(2*PI*3200*t))\,
if(lt(t\,5.5)\,if(lt(mod(t\,0.4)\,0.05)\,0.98*sin(2*PI*1000*t)\,0.10*sin(2*PI*800*t))\,
0.002*(2*random(1)-1))))|\
if(lt(t\,1.5)\,0.002*(2*random(2)-1)\,
if(lt(t\,4.0)\,(0.16+0.04*sin(2*PI*3*t))*(sin(2*PI*220*t)+0.6*sin(2*PI*800*t)+0.35*sin(2*PI*1600*t)+0.2*sin(2*PI*3200*t))\,
if(lt(t\,5.5)\,if(lt(mod(t\,0.4)\,0.05)\,0.98*sin(2*PI*1000*t)\,0.10*sin(2*PI*800*t))\,
0.002*(2*random(3)-1))))':s=48000:d=6" \
  -ar 48000 -c:a pcm_s16le \
  "${WORKDIR}/input.wav"

echo "Synthesized input WAV:"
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

cat > "${WORKDIR}/compile_fx.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_fx.dart <filter-graph.txt>');
    exit(2);
  }
  const planner = AudioFxChainPlanner();
  final compiled = planner.compilePreset(AudioFxPreset.podcastVoice);
  if (compiled.bypassed || compiled.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner returned an empty or bypassed graph');
    exit(1);
  }
  File(args[0]).writeAsStringSync('${compiled.filterGraph}\n');
  stdout.writeln('preset=${compiled.spec.presetId}');
  stdout.writeln('nameEn=${compiled.spec.nameEn}');
  stdout.writeln('stages=${compiled.activeFilters.length}');
  stdout.writeln('filterGraph=${compiled.filterGraph}');
}
DART

echo
echo "=== Compile Podcast Voice filter graph ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_fx.dart" "${WORKDIR}/filter_graph.txt") \
  | tee "${WORKDIR}/compile.log"

FILTER_GRAPH="$(tr -d '\n' < "${WORKDIR}/filter_graph.txt")"
if [[ -z "${FILTER_GRAPH}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi
echo "Compiled -af: ${FILTER_GRAPH}"

echo
echo "=== Apply compiled FX chain with FFmpeg ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -af "${FILTER_GRAPH}" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/output.wav" >"${WORKDIR}/render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the compiled filter graph" >&2
  cat "${WORKDIR}/render.log" >&2
  exit 1
}

if [[ ! -s "${WORKDIR}/output.wav" ]]; then
  echo "E2E FAIL: output WAV is missing or empty" >&2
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
probe_stream "${WORKDIR}/input.wav" "${WORKDIR}/input_probe.json"
probe_stream "${WORKDIR}/output.wav" "${WORKDIR}/output_probe.json"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/output.wav"

echo
echo "=== Volume: full file, noise floor, peak pulses ==="
# Noise: skip the first 200 ms so the gate has time to close.
# Peaks live at 4.00 / 4.40 / 4.80 s; take 3.95–5.45 s.
measure_volume "${WORKDIR}/input.wav" 0 6 "input_full"
measure_volume "${WORKDIR}/output.wav" 0 6 "output_full"
measure_volume "${WORKDIR}/input.wav" 0.25 1.2 "input_noise"
measure_volume "${WORKDIR}/output.wav" 0.25 1.2 "output_noise"
measure_volume "${WORKDIR}/input.wav" 3.95 1.5 "input_peaks"
measure_volume "${WORKDIR}/output.wav" 3.95 1.5 "output_peaks"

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

input_probe = load("input_probe.json")
output_probe = load("output_probe.json")
in_stream = input_probe["streams"][0]
out_stream = output_probe["streams"][0]
in_dur = duration_of(input_probe)
out_dur = duration_of(output_probe)
out_size = int(output_probe["format"]["size"])

print(
    f"input:  sr={in_stream['sample_rate']} ch={in_stream['channels']} "
    f"dur={in_dur:.6f}s"
)
print(
    f"output: sr={out_stream['sample_rate']} ch={out_stream['channels']} "
    f"dur={out_dur:.6f}s size={out_size}"
)

if out_size <= 44:
    raise SystemExit("E2E FAIL: output WAV is empty")
if str(out_stream["sample_rate"]) != "48000":
    raise SystemExit(
        f"E2E FAIL: output sample rate is {out_stream['sample_rate']}, expected 48000"
    )
if int(out_stream["channels"]) != 2:
    raise SystemExit(
        f"E2E FAIL: output channels are {out_stream['channels']}, expected 2"
    )
if abs(out_dur - in_dur) > 0.1:
    raise SystemExit(
        f"E2E FAIL: duration changed from {in_dur:.6f}s to {out_dur:.6f}s "
        f"(tolerance ±0.1s)"
    )
print(f"duration delta={abs(out_dur - in_dur):.6f}s (tolerance 0.1s) OK")

input_full = load("vol_input_full.json")
output_full = load("vol_output_full.json")
input_noise = load("vol_input_noise.json")
output_noise = load("vol_output_noise.json")
input_peaks = load("vol_input_peaks.json")
output_peaks = load("vol_output_peaks.json")

peak_drop = input_peaks["max_db"] - output_peaks["max_db"]
full_peak_drop = input_full["max_db"] - output_full["max_db"]
noise_drop = input_noise["mean_db"] - output_noise["mean_db"]
# volumedetect reports 0 dB as the clipping ceiling; a limited
# signal should sit at or below the -1 dB alimiter ceiling, with a
# small PCM / detector tolerance.
print(
    f"peaks:  in_max={input_peaks['max_db']:.3f} dB  "
    f"out_max={output_peaks['max_db']:.3f} dB  drop={peak_drop:.3f} dB"
)
print(
    f"full:   in_max={input_full['max_db']:.3f} dB  "
    f"out_max={output_full['max_db']:.3f} dB  drop={full_peak_drop:.3f} dB"
)
print(
    f"noise:  in_mean={input_noise['mean_db']:.3f} dB  "
    f"out_mean={output_noise['mean_db']:.3f} dB  drop={noise_drop:.3f} dB"
)

if input_peaks["max_db"] < -0.5:
    raise SystemExit(
        f"E2E FAIL: fixture pulses were too quiet "
        f"(in_max={input_peaks['max_db']:.3f} dB, need at least -0.5 dBFS)"
    )
if peak_drop < 0.3:
    raise SystemExit(
        f"E2E FAIL: peak control did not reduce the pulses "
        f"(drop={peak_drop:.3f} dB, in_max={input_peaks['max_db']:.3f} dB, "
        f"out_max={output_peaks['max_db']:.3f} dB)"
    )
if output_peaks["max_db"] > -0.7:
    raise SystemExit(
        f"E2E FAIL: output peak {output_peaks['max_db']:.3f} dB was not held "
        "near or below the -1.0 dB alimiter ceiling"
    )
if noise_drop < 3.0:
    raise SystemExit(
        f"E2E FAIL: noise floor was not gated (mean drop {noise_drop:.3f} dB, "
        "need at least 3 dB)"
    )
print("peak control and noise-gate reduction OK")
PY

echo
echo "E2E OK"
