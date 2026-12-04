#!/usr/bin/env bash
# Synthesize a 6.0 s 48 kHz mono programme with a jump-cut silence
# hole, a nearby usable room-tone bed, a speech window and a windy
# window; compile a room-tone fill in Dart; run it through FFmpeg
# 7.1.5; and assert the hole is gone without a hard click.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P22_ROOM_TONE_E2E_DIR:-/tmp/studio_p22_room_tone_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
if [[ ! "${FFMPEG_VERSION}" =~ ^ffmpeg\ version\ 7\.1 ]]; then
  echo "E2E FAIL: expected FFmpeg 7.1.x, got ${FFMPEG_VERSION}" >&2
  exit 1
fi

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# 6.0 s, 48 kHz mono float WAV:
#   0.00-1.50 s  speech (400 Hz + 900 Hz)
#   1.50-2.00 s  room-tone bed (quiet uniform noise)
#   2.00-2.80 s  digital-silence jump-cut hole
#   2.80-4.50 s  speech
#   4.50-5.50 s  40 Hz wind rumble
#   5.50-6.00 s  speech
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs=0.2*sin(2*PI*400*t)+0.2*sin(2*PI*900*t):s=48000:d=1.5" \
  -f lavfi -i "aevalsrc=exprs=0.012*random(0):s=48000:d=0.5" \
  -f lavfi -i "anullsrc=r=48000:cl=mono:d=0.8" \
  -f lavfi -i "aevalsrc=exprs=0.2*sin(2*PI*400*t)+0.2*sin(2*PI*900*t):s=48000:d=1.7" \
  -f lavfi -i "aevalsrc=exprs=0.1*sin(2*PI*40*t):s=48000:d=1.0" \
  -f lavfi -i "aevalsrc=exprs=0.2*sin(2*PI*400*t)+0.2*sin(2*PI*900*t):s=48000:d=0.5" \
  -filter_complex "[0:a][1:a][2:a][3:a][4:a][5:a]concat=n=6:v=0:a=1[out]" \
  -map "[out]" -ar 48000 -ac 1 -c:a pcm_f32le \
  "${WORKDIR}/input.wav"

echo "Synthesized 6.0 s 48 kHz mono test WAV:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/input.wav"

measure_region() {
  local input="$1"
  local start="$2"
  local finish="$3"
  local out="$4"
  local filter="$5"
  ffmpeg -hide_banner -nostats -i "${input}" \
    -af "atrim=start=${start}:end=${finish},${filter}astats=metadata=1:reset=1" \
    -f null - >"${out}" 2>&1 || {
    echo "E2E FAIL: astats measurement failed for ${start}-${finish} on ${input}" >&2
    cat "${out}" >&2
    exit 1
  }
}

parse_astats() {
  local log="$1"
  python3 - "$log" << 'PY'
import re, sys
text = open(sys.argv[1], encoding='utf-8', errors='replace').read()
# Prefer the Overall section if present, else the last channel block.
overall = text
if 'Overall' in text:
    overall = text.split('Overall')[-1]
def grab(name):
    # FFmpeg 7.1.5 astats prints "RMS level dB:" / "Peak level dB:"
    # after a "[Parsed_astats_N @ 0x...] " prefix.
    pattern = r'%s(?: dB)?:\s*([+-]?(?:inf|nan|[\d.]+))' % re.escape(name)
    match = re.search(pattern, overall, re.I)
    if not match:
        print(f'MISSING {name}', file=sys.stderr)
        sys.exit(1)
    value = match.group(1).lower()
    if value in ('inf', '+inf'):
        print('inf')
    elif value in ('-inf',):
        print('-inf')
    elif value == 'nan':
        print('nan')
    else:
        print(value)
grab('RMS level')
grab('Peak level')
PY
}

rms_of() { parse_astats "$1" | sed -n '1p'; }
peak_of() { parse_astats "$1" | sed -n '2p'; }

# Bed, hole, speech and wind measurements on the source.
measure_region "${WORKDIR}/input.wav" 1.5 2.0 "${WORKDIR}/src_bed.log" ""
measure_region "${WORKDIR}/input.wav" 2.0 2.8 "${WORKDIR}/src_gap.log" ""
measure_region "${WORKDIR}/input.wav" 0.0 1.5 "${WORKDIR}/src_speech.log" ""
measure_region "${WORKDIR}/input.wav" 4.5 5.5 "${WORKDIR}/src_wind.log" ""
measure_region "${WORKDIR}/input.wav" 1.5 2.0 "${WORKDIR}/src_bed_wind.log" "lowpass=f=80,"
measure_region "${WORKDIR}/input.wav" 4.5 5.5 "${WORKDIR}/src_wind_lf.log" "lowpass=f=80,"

BED_RMS="$(rms_of "${WORKDIR}/src_bed.log")"
BED_PEAK="$(peak_of "${WORKDIR}/src_bed.log")"
GAP_RMS="$(rms_of "${WORKDIR}/src_gap.log")"
GAP_PEAK="$(peak_of "${WORKDIR}/src_gap.log")"
SPEECH_RMS="$(rms_of "${WORKDIR}/src_speech.log")"
WIND_RMS="$(rms_of "${WORKDIR}/src_wind.log")"
BED_WIND_RMS="$(rms_of "${WORKDIR}/src_bed_wind.log")"
WIND_LF_RMS="$(rms_of "${WORKDIR}/src_wind_lf.log")"

echo
echo "=== Source region levels (dBFS) ==="
echo "bed[1.50-2.00]    RMS=${BED_RMS}  Peak=${BED_PEAK}"
echo "gap[2.00-2.80]    RMS=${GAP_RMS}  Peak=${GAP_PEAK}"
echo "speech[0.00-1.50] RMS=${SPEECH_RMS}"
echo "wind[4.50-5.50]   RMS=${WIND_RMS}  LF80=${WIND_LF_RMS}"
echo "bed LF80          RMS=${BED_WIND_RMS}"

python3 - "$GAP_RMS" << 'PY'
import math, sys
raw = sys.argv[1]
if raw == '-inf':
    sys.exit(0)
value = float(raw)
if math.isfinite(value) and value > -80:
    print(f'E2E FAIL: source gap is not a silence hole (RMS {value} dBFS, need <= -80)', file=sys.stderr)
    sys.exit(1)
PY

python3 - "$BED_RMS" << 'PY'
import math, sys
value = float(sys.argv[1])
if not math.isfinite(value) or value > -20 or value < -70:
    print(f'E2E FAIL: room-tone bed RMS {value} dBFS is not a usable mid-low bed', file=sys.stderr)
    sys.exit(1)
PY

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_room_tone.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_room_tone.dart <presetId> <bedRms> <bedWind> <speechRms> <windRms> <windLf> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 8) {
    usage();
    exit(2);
  }
  final presetId = RoomTonePresetId.fromId(args[0]);
  final bedRms = double.parse(args[1]);
  final bedWind = double.parse(args[2]);
  final speechRms = double.parse(args[3]);
  final windRms = double.parse(args[4]);
  final windLf = double.parse(args[5]);
  const planner = RoomTonePlanner();
  final plan = planner.plan(
    input: RoomToneInput(
      sampleRateHz: 48000,
      programDurationSec: 6.0,
      gaps: [RoomToneGap(id: 'jump_cut', startSec: 2.0, endSec: 2.8)],
      windows: [
        RoomToneSampleWindow(
          id: 'speech',
          startSec: 0.0,
          endSec: 1.5,
          rmsDb: speechRms,
          speechLikelihood: 0.95,
          musicLikelihood: 0.0,
          windRumbleDb: speechRms - 20,
        ),
        RoomToneSampleWindow(
          id: 'bed',
          startSec: 1.5,
          endSec: 2.0,
          rmsDb: bedRms,
          speechLikelihood: 0.0,
          musicLikelihood: 0.0,
          windRumbleDb: bedWind,
        ),
        RoomToneSampleWindow(
          id: 'wind',
          startSec: 4.5,
          endSec: 5.5,
          rmsDb: windRms,
          speechLikelihood: 0.0,
          musicLikelihood: 0.0,
          windRumbleDb: windLf,
        ),
      ],
    ),
    presetId: presetId,
  );
  if (!plan.canFill || plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner did not produce a fill');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  final fill = plan.fills.single;
  if (fill.sample?.id != 'bed') {
    stderr.writeln('E2E FAIL: planner did not select the room-tone bed');
    stderr.writeln('selected=${fill.sample?.id}');
    exit(1);
  }
  if (!fill.looped || fill.loopCount < 1) {
    stderr.writeln('E2E FAIL: expected the 0.5 s bed to loop into the 0.8 s gap');
    exit(1);
  }
  if (!plan.filterGraph.contains('acrossfade=') ||
      !plan.filterGraph.contains('aloop=') ||
      !plan.filterGraph.contains('afade=t=in') ||
      !plan.filterGraph.contains('concat=')) {
    stderr.writeln('E2E FAIL: compiled graph is missing a required stage');
    stderr.writeln(plan.filterGraph);
    exit(1);
  }
  File(args[6]).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(args[7]).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('selected=${fill.sample!.id}');
  stdout.writeln('looped=${fill.looped}');
  stdout.writeln('loopCount=${fill.loopCount}');
  stdout.writeln('cycleSamples=${fill.cycleSamples}');
  stdout.writeln('cycleDurationSec=${fill.cycleDurationSec}');
  stdout.writeln('edgeCrossfadeSec=${fill.edgeCrossfadeSec}');
  stdout.writeln('loopCrossfadeSec=${fill.loopCrossfadeSec}');
  stdout.writeln('estimatedFillRmsDb=${fill.estimatedFillRmsDb}');
  stdout.writeln('fillLevelToleranceDb=${plan.preset.fillLevelToleranceDb}');
  stdout.writeln('outputLabel=${plan.outputLabel}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
}
DART

echo
echo "=== Compile dialogue_edit room-tone plan ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_room_tone.dart" \
  dialogue_edit \
  "${BED_RMS}" "${BED_WIND_RMS}" "${SPEECH_RMS}" "${WIND_RMS}" "${WIND_LF_RMS}" \
  "${WORKDIR}/plan_dialogue.json" \
  "${WORKDIR}/graph_dialogue.txt") \
  | tee "${WORKDIR}/compile_dialogue.log"

echo
echo "=== Compile interview_room room-tone plan ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_room_tone.dart" \
  interview_room \
  "${BED_RMS}" "${BED_WIND_RMS}" "${SPEECH_RMS}" "${WIND_RMS}" "${WIND_LF_RMS}" \
  "${WORKDIR}/plan_interview.json" \
  "${WORKDIR}/graph_interview.txt") \
  | tee "${WORKDIR}/compile_interview.log"

GRAPH="$(tr -d '\n' < "${WORKDIR}/graph_dialogue.txt")"
if [[ -z "${GRAPH}" ]]; then
  echo "E2E FAIL: compiled filter graph was empty" >&2
  exit 1
fi
echo
echo "Compiled -filter_complex graph: ${GRAPH}"

TOLERANCE="$(python3 - "${WORKDIR}/compile_dialogue.log" << 'PY'
import pathlib, sys
for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
    if line.startswith('fillLevelToleranceDb='):
        print(line.split('=', 1)[1])
        break
else:
    raise SystemExit('missing fillLevelToleranceDb')
PY
)"
ESTIMATE="$(python3 - "${WORKDIR}/compile_dialogue.log" << 'PY'
import pathlib, sys
for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
    if line.startswith('estimatedFillRmsDb='):
        print(line.split('=', 1)[1])
        break
else:
    raise SystemExit('missing estimatedFillRmsDb')
PY
)"

echo
echo "=== Render dialogue_edit fill with FFmpeg ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -filter_complex "${GRAPH}" \
  -map "[rt_out]" \
  -ar 48000 -ac 1 -c:a pcm_f32le \
  "${WORKDIR}/output.wav" >"${WORKDIR}/render.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the compiled -filter_complex graph" >&2
  cat "${WORKDIR}/render.log" >&2
  exit 1
}
if [[ ! -s "${WORKDIR}/output.wav" ]]; then
  echo "E2E FAIL: ${WORKDIR}/output.wav is missing or empty" >&2
  exit 1
fi

OUT_DURATION="$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/output.wav")"
IN_DURATION="$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/input.wav")"
python3 - "$IN_DURATION" "$OUT_DURATION" << 'PY'
import sys
inp, out = float(sys.argv[1]), float(sys.argv[2])
if abs(inp - out) > 0.02:
    print(f'E2E FAIL: duration changed from {inp} s to {out} s', file=sys.stderr)
    sys.exit(1)
PY

# Centre of the filled hole (exclude 20 ms edge fades).
measure_region "${WORKDIR}/output.wav" 2.15 2.65 "${WORKDIR}/out_gap_center.log" ""
# Mid-loop splice sits near 2.0 + (0.5 - 0.02) = 2.48 s; a 40 ms window covers it.
measure_region "${WORKDIR}/output.wav" 2.46 2.50 "${WORKDIR}/out_loop_splice.log" ""
# Boundary continuity: stay on the fill side of each programme splice
# so the measurement is not contaminated by the original speech onset
# at 2.80 s (which already peaks near -8 dBFS in the source).
measure_region "${WORKDIR}/output.wav" 2.00 2.02 "${WORKDIR}/out_in_splice.log" ""
measure_region "${WORKDIR}/output.wav" 2.78 2.80 "${WORKDIR}/out_out_splice.log" ""
measure_region "${WORKDIR}/input.wav" 2.79 2.81 "${WORKDIR}/src_speech_onset.log" ""
measure_region "${WORKDIR}/output.wav" 2.79 2.81 "${WORKDIR}/out_speech_onset.log" ""
# Speech before the hole should be unchanged enough to still be loud.
measure_region "${WORKDIR}/output.wav" 0.20 1.30 "${WORKDIR}/out_speech.log" ""

OUT_GAP_RMS="$(rms_of "${WORKDIR}/out_gap_center.log")"
OUT_GAP_PEAK="$(peak_of "${WORKDIR}/out_gap_center.log")"
OUT_LOOP_RMS="$(rms_of "${WORKDIR}/out_loop_splice.log")"
OUT_IN_PEAK="$(peak_of "${WORKDIR}/out_in_splice.log")"
OUT_OUT_PEAK="$(peak_of "${WORKDIR}/out_out_splice.log")"
OUT_SPEECH_RMS="$(rms_of "${WORKDIR}/out_speech.log")"
SRC_ONSET_PEAK="$(peak_of "${WORKDIR}/src_speech_onset.log")"
OUT_ONSET_PEAK="$(peak_of "${WORKDIR}/out_speech_onset.log")"

echo
echo "=== Filled-region levels (dBFS) ==="
echo "filled center[2.15-2.65] RMS=${OUT_GAP_RMS}  Peak=${OUT_GAP_PEAK}"
echo "loop splice[2.46-2.50]   RMS=${OUT_LOOP_RMS}"
echo "in splice[2.00-2.02]     Peak=${OUT_IN_PEAK}"
echo "out splice[2.78-2.80]    Peak=${OUT_OUT_PEAK}"
echo "speech onset src/out     Peak=${SRC_ONSET_PEAK} / ${OUT_ONSET_PEAK}"
echo "speech[0.20-1.30]        RMS=${OUT_SPEECH_RMS}"

python3 - "$GAP_RMS" "$OUT_GAP_RMS" "$BED_RMS" "$ESTIMATE" "$TOLERANCE" \
  "$OUT_LOOP_RMS" "$OUT_IN_PEAK" "$OUT_OUT_PEAK" "$BED_PEAK" "$OUT_SPEECH_RMS" "$SPEECH_RMS" \
  "$SRC_ONSET_PEAK" "$OUT_ONSET_PEAK" << 'PY'
import math, sys

def parse(name, raw):
    if raw == '-inf':
        return float('-inf')
    if raw == 'inf':
        return float('inf')
    value = float(raw)
    if not math.isfinite(value):
        print(f'E2E FAIL: {name} is not finite ({raw})', file=sys.stderr)
        sys.exit(1)
    return value

src_gap = sys.argv[1]
out_gap = parse('filled-center RMS', sys.argv[2])
bed = parse('bed RMS', sys.argv[3])
estimate = parse('estimated fill RMS', sys.argv[4])
tolerance = parse('tolerance', sys.argv[5])
loop_rms = parse('loop-splice RMS', sys.argv[6])
in_peak = parse('in-splice peak', sys.argv[7])
out_peak = parse('out-splice peak', sys.argv[8])
bed_peak = parse('bed peak', sys.argv[9])
out_speech = parse('output speech RMS', sys.argv[10])
src_speech = parse('source speech RMS', sys.argv[11])
src_onset = parse('source speech-onset peak', sys.argv[12])
out_onset = parse('output speech-onset peak', sys.argv[13])

if src_gap != '-inf':
    src_gap_v = parse('source gap RMS', src_gap)
    if out_gap <= src_gap_v + 6:
        print(
            f'E2E FAIL: filled gap RMS {out_gap:.2f} dBFS is still close to the '
            f'source hole ({src_gap_v:.2f} dBFS)',
            file=sys.stderr,
        )
        sys.exit(1)

delta_bed = abs(out_gap - bed)
if delta_bed > tolerance + 1e-6:
    print(
        f'E2E FAIL: filled-center RMS {out_gap:.2f} dBFS is {delta_bed:.2f} dB '
        f'from the source bed {bed:.2f} dBFS (tolerance {tolerance:.2f} dB)',
        file=sys.stderr,
    )
    sys.exit(1)

delta_est = abs(out_gap - estimate)
if delta_est > tolerance + 1e-6:
    print(
        f'E2E FAIL: filled-center RMS {out_gap:.2f} dBFS is {delta_est:.2f} dB '
        f'from the planned {estimate:.2f} dBFS (tolerance {tolerance:.2f} dB)',
        file=sys.stderr,
    )
    sys.exit(1)

# A hard click on the fill side would jump well above the bed peak.
click_ceiling = bed_peak + 8.0
for name, peak in (('in-splice', in_peak), ('out-splice', out_peak)):
    if peak > click_ceiling:
        print(
            f'E2E FAIL: {name} peak {peak:.2f} dBFS exceeds click ceiling '
            f'{click_ceiling:.2f} dBFS (bed peak {bed_peak:.2f} dBFS)',
            file=sys.stderr,
        )
        sys.exit(1)

if abs(loop_rms - bed) > tolerance + 1e-6:
    print(
        f'E2E FAIL: loop-splice RMS {loop_rms:.2f} dBFS is not within '
        f'{tolerance:.2f} dB of the source bed {bed:.2f} dBFS',
        file=sys.stderr,
    )
    sys.exit(1)

if abs(out_onset - src_onset) > 1.0:
    print(
        f'E2E FAIL: speech-onset peak changed from {src_onset:.2f} to '
        f'{out_onset:.2f} dBFS',
        file=sys.stderr,
    )
    sys.exit(1)

if abs(out_speech - src_speech) > 1.0:
    print(
        f'E2E FAIL: speech region changed from {src_speech:.2f} to '
        f'{out_speech:.2f} dBFS',
        file=sys.stderr,
    )
    sys.exit(1)

print(
    f'fill_delta_vs_bed_db={delta_bed:.3f}\n'
    f'fill_delta_vs_plan_db={delta_est:.3f}\n'
    f'click_ceiling_db={click_ceiling:.3f}'
)
PY

echo
echo "E2E OK"
echo "preset=dialogue_edit (also compiled interview_room)"
echo "source_gap_rms_db=${GAP_RMS}"
echo "source_bed_rms_db=${BED_RMS}"
echo "filled_gap_center_rms_db=${OUT_GAP_RMS}"
echo "filled_gap_center_peak_db=${OUT_GAP_PEAK}"
echo "loop_splice_rms_db=${OUT_LOOP_RMS}"
echo "in_splice_peak_db=${OUT_IN_PEAK}"
echo "out_splice_peak_db=${OUT_OUT_PEAK}"
echo "fill_level_tolerance_db=${TOLERANCE}"
echo "applied_filter=${GRAPH}"
