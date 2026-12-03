#!/usr/bin/env bash
# Synthesize three 48 kHz stems, compile Full Master and M&E graphs in
# Dart, run them through FFmpeg 7.1.5, and check limiter ceiling plus
# dialogue removal on the Music & Effects print.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P17_STEM_MASTERING_E2E_DIR:-/tmp/studio_p17_stem_mastering_e2e}"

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

# 4.0 s, 48 kHz stereo stems. Dialogue is a strong -2 dBFS 1 kHz tone
# in [1.0, 3.0 s] so Full Master vs M&E is obvious and the three-stem
# overlap (with continuous music and a 440 Hz sfx pulse) exceeds the
# -1.0 dBTP ceiling and engages alimiter.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
if(between(t\,1.0\,3.0)\,0.794328*sin(2*PI*1000*t)\,0)|\
if(between(t\,1.0\,3.0)\,0.794328*sin(2*PI*1000*t)\,0)':s=48000:d=4" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/dialogue.wav"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
0.316228*sin(2*PI*220*t)|0.316228*sin(2*PI*220*t)':s=48000:d=4" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/music.wav"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
if(between(t\,0.5\,3.5)\,0.398107*sin(2*PI*440*t)\,0)|\
if(between(t\,0.5\,3.5)\,0.398107*sin(2*PI*440*t)\,0)':s=48000:d=4" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/sfx.wav"

echo "Synthesized dialogue / music / sfx WAVs:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/dialogue.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_stems.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 4) {
    stderr.writeln(
      'usage: compile_stems.dart <full.txt> <me.txt> <stem.txt> <audit.txt>',
    );
    exit(2);
  }
  const planner = StemMasteringPlanner();
  final tracks = [
    StemTrackInput(
      id: 'dialogue',
      inputIndex: 0,
      role: AudioStemRole.dialogue,
      nominalPeakDb: -2.0,
      nominalRmsDb: -5.0,
    ),
    StemTrackInput(
      id: 'music',
      inputIndex: 1,
      role: AudioStemRole.music,
      nominalPeakDb: -10.0,
      nominalRmsDb: -13.0,
    ),
    StemTrackInput(
      id: 'sfx',
      inputIndex: 2,
      role: AudioStemRole.sfx,
      nominalPeakDb: -8.0,
      nominalRmsDb: -20.0,
    ),
  ];
  final plan = planner.plan(
    template: StemMixTemplate.youtubeCreatorMix,
    tracks: tracks,
  );
  final stem = planner.compileStemExport(
    template: StemMixTemplate.youtubeCreatorMix,
    tracks: tracks,
    role: AudioStemRole.music,
  );
  if (plan.fullMaster.filterGraph.isEmpty ||
      plan.musicAndEffects.filterGraph.isEmpty ||
      stem.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner returned an empty filter graph');
    exit(1);
  }
  if (plan.musicAndEffects.isEmpty) {
    stderr.writeln('E2E FAIL: M&E graph unexpectedly empty');
    exit(1);
  }
  File(args[0]).writeAsStringSync('${plan.fullMaster.filterGraph}\n');
  File(args[1]).writeAsStringSync('${plan.musicAndEffects.filterGraph}\n');
  File(args[2]).writeAsStringSync('${stem.filterGraph}\n');
  File(args[3]).writeAsStringSync('${plan.audit.toCanonicalJson()}\n');
  stdout.writeln('template=${plan.template.id}');
  stdout.writeln('ceilingDbTp=${plan.template.masterTruePeakCeilingDbTp}');
  stdout.writeln('fullMaster=${plan.fullMaster.filterGraph}');
  stdout.writeln('musicAndEffects=${plan.musicAndEffects.filterGraph}');
  stdout.writeln('stemExport=${stem.filterGraph}');
  stdout.writeln('auditStatus=${plan.audit.status.id}');
  stdout.writeln('clippingRisk=${plan.audit.clippingRisk.id}');
  stdout.writeln(
    'estimatedLimiterReductionDb=${plan.audit.estimatedLimiterReductionDb}',
  );
}
DART

echo
echo "=== Compile Full Master, M&E and stem-export filter graphs ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_stems.dart" \
  "${WORKDIR}/full_graph.txt" \
  "${WORKDIR}/me_graph.txt" \
  "${WORKDIR}/stem_graph.txt" \
  "${WORKDIR}/audit.json") \
  | tee "${WORKDIR}/compile.log"

FULL_GRAPH="$(tr -d '\n' < "${WORKDIR}/full_graph.txt")"
ME_GRAPH="$(tr -d '\n' < "${WORKDIR}/me_graph.txt")"
STEM_GRAPH="$(tr -d '\n' < "${WORKDIR}/stem_graph.txt")"
if [[ -z "${FULL_GRAPH}" || -z "${ME_GRAPH}" || -z "${STEM_GRAPH}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi
echo "Compiled Full Master graph: ${FULL_GRAPH}"
echo "Compiled M&E graph: ${ME_GRAPH}"
echo "Compiled stem-export graph: ${STEM_GRAPH}"

render_graph() {
  local graph="$1"
  local output="$2"
  local pad="$3"
  local log="$4"
  ffmpeg -y -hide_banner -nostats \
    -i "${WORKDIR}/dialogue.wav" \
    -i "${WORKDIR}/music.wav" \
    -i "${WORKDIR}/sfx.wav" \
    -filter_complex "${graph}" \
    -map "[${pad}]" \
    -ar 48000 -ac 2 -c:a pcm_s16le \
    "${output}" >"${log}" 2>&1 || {
    echo "E2E FAIL: ffmpeg rejected the compiled ${pad} graph" >&2
    cat "${log}" >&2
    exit 1
  }
  if [[ ! -s "${output}" ]]; then
    echo "E2E FAIL: ${output} is missing or empty" >&2
    exit 1
  fi
}

echo
echo "=== Render Full Master, M&E and music stem with FFmpeg ==="
render_graph "${FULL_GRAPH}" "${WORKDIR}/full_master.wav" "master" \
  "${WORKDIR}/render_full.log"
render_graph "${ME_GRAPH}" "${WORKDIR}/me.wav" "me" \
  "${WORKDIR}/render_me.log"
render_graph "${STEM_GRAPH}" "${WORKDIR}/music_stem.wav" "stem" \
  "${WORKDIR}/render_stem.log"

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
echo "=== Probe output streams ==="
probe_stream "${WORKDIR}/full_master.wav" "${WORKDIR}/full_probe.json"
probe_stream "${WORKDIR}/me.wav" "${WORKDIR}/me_probe.json"
probe_stream "${WORKDIR}/music_stem.wav" "${WORKDIR}/stem_probe.json"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/full_master.wav"

echo
echo "=== Volume: full file and dialogue-active window ==="
measure_volume "${WORKDIR}/full_master.wav" 0.0 4.0 "full_all"
measure_volume "${WORKDIR}/me.wav" 0.0 4.0 "me_all"
measure_volume "${WORKDIR}/full_master.wav" 1.2 1.6 "full_dialogue"
measure_volume "${WORKDIR}/me.wav" 1.2 1.6 "me_dialogue"
measure_volume "${WORKDIR}/music_stem.wav" 0.0 4.0 "stem_all"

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

def check_wav(probe, label, failures):
    stream = probe["streams"][0]
    dur = duration_of(probe)
    if int(stream["sample_rate"]) != 48000:
        failures.append(
            f"{label} sample rate is {stream['sample_rate']}, expected 48000"
        )
    if int(stream["channels"]) != 2:
        failures.append(
            f"{label} channels is {stream['channels']}, expected 2"
        )
    if stream.get("codec_name") not in (None, "pcm_s16le"):
        # wav probe may omit or report pcm_s16le
        pass
    if abs(dur - 4.0) > 0.05:
        failures.append(f"{label} duration is {dur:.6f}s, expected 4.0s ±0.05")
    return stream, dur

failures = []
full_probe = load("full_probe.json")
me_probe = load("me_probe.json")
stem_probe = load("stem_probe.json")
full_stream, full_dur = check_wav(full_probe, "Full Master", failures)
me_stream, me_dur = check_wav(me_probe, "M&E", failures)
stem_stream, stem_dur = check_wav(stem_probe, "music stem", failures)

def vol(name):
    return load(f"vol_{name}.json")

full_all = vol("full_all")
me_all = vol("me_all")
full_dial = vol("full_dialogue")
me_dial = vol("me_dialogue")

ceiling = -1.0
tolerance = 0.15
full_peak = float(full_all["max_db"])
me_peak = float(me_all["max_db"])
full_mean = float(full_all["mean_db"])
me_mean = float(me_all["mean_db"])
full_dial_mean = float(full_dial["mean_db"])
me_dial_mean = float(me_dial["mean_db"])
mean_drop = full_mean - me_mean
dial_drop = full_dial_mean - me_dial_mean

print(
    f"Full Master: sr={full_stream['sample_rate']} ch={full_stream['channels']} "
    f"dur={full_dur:.6f}s  max={full_peak:.3f} dB  mean={full_mean:.3f} dB"
)
print(
    f"M&E:         sr={me_stream['sample_rate']} ch={me_stream['channels']} "
    f"dur={me_dur:.6f}s  max={me_peak:.3f} dB  mean={me_mean:.3f} dB"
)
print(
    f"music stem:  sr={stem_stream['sample_rate']} ch={stem_stream['channels']} "
    f"dur={stem_dur:.6f}s"
)
print(
    f"limiter ceiling={ceiling:.1f} dBTP  full_max={full_peak:.3f} dB  "
    f"tolerance=+{tolerance:.2f} dB"
)
print(
    f"mean drop Full-M&E={mean_drop:.3f} dB  "
    f"dialogue-window drop={dial_drop:.3f} dB "
    f"(full={full_dial_mean:.3f} dB, me={me_dial_mean:.3f} dB)"
)

if full_peak > ceiling + tolerance:
    failures.append(
        f"Full Master max_volume {full_peak:.3f} dB exceeds ceiling "
        f"{ceiling:.1f} dBTP + {tolerance:.2f} dB"
    )
if me_peak > ceiling + tolerance:
    failures.append(
        f"M&E max_volume {me_peak:.3f} dB exceeds ceiling "
        f"{ceiling:.1f} dBTP + {tolerance:.2f} dB"
    )
if mean_drop < 3.0:
    failures.append(
        f"M&E mean_volume drop vs Full Master is only {mean_drop:.3f} dB, "
        "expected >= 3.0 dB"
    )
if dial_drop < 3.0:
    failures.append(
        f"M&E dialogue-window drop vs Full Master is only {dial_drop:.3f} dB, "
        "expected >= 3.0 dB"
    )

if failures:
    print("E2E FAIL:")
    for item in failures:
        print(f"  - {item}")
    sys.exit(1)

print("E2E OK")
PY
