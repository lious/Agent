#!/usr/bin/env bash
# Synthesize a 5.0 s 48 kHz 1000 Hz VO bed that does not already match
# a 4.0 s picture window; compile interview_vo (1.25x fit) and
# drama_lip_sync_safe (clamped 1.08x, no crop) plans in Dart; run the
# real FFmpeg 7.1.5 atempo graphs; and assert duration, rate product,
# and that pitch is unchanged (atempo is tempo-only).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P23_DUB_CONFORM_E2E_DIR:-/tmp/studio_p23_dub_conform_e2e}"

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

ATEMPO_HELP="$(ffmpeg -hide_banner -h filter=atempo 2>&1 || true)"
if ! grep -q "tempo" <<<"${ATEMPO_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=atempo did not describe tempo" >&2
  exit 1
fi
echo "atempo help: $(echo "${ATEMPO_HELP}" | awk '/set tempo scale/{print; exit}')"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# 5.000 s, 48 kHz mono 1000 Hz sine — clearly measurable duration and
# pitch, and deliberately not equal to the 4.000 s target window.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=1000:sample_rate=48000:duration=5" \
  -t 5 -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/input.wav"

echo "Synthesized 5.0 s 48 kHz mono 1000 Hz VO bed:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/input.wav"

INPUT_DURATION="$(ffprobe -v error -select_streams a:0 -show_entries stream=duration -of default=nw=1:nk=1 "${WORKDIR}/input.wav")"
INPUT_SAMPLES="$(ffprobe -v error -select_streams a:0 -show_entries stream=duration_ts -of default=nw=1:nk=1 "${WORKDIR}/input.wav")"
echo "input duration=${INPUT_DURATION}s samples=${INPUT_SAMPLES}"

python3 - "${INPUT_DURATION}" "${INPUT_SAMPLES}" << 'PYCHECKINPUT'
import sys
duration = float(sys.argv[1])
samples = int(sys.argv[2])
if abs(duration - 5.0) > 0.01 or samples != 240000:
    print(f"E2E FAIL: expected 5.000 s / 240000 samples, got {duration}s / {samples}", file=sys.stderr)
    sys.exit(1)
PYCHECKINPUT

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_dub_conform.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_dub_conform.dart <presetId> <measured> <target> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetId = DubConformPresetId.fromId(args[0]);
  final measured = double.parse(args[1]);
  final target = double.parse(args[2]);
  const planner = DubConformPlanner();
  final plan = planner.plan(
    input: DubConformInput(
      measuredDurationSec: measured,
      targetDurationSec: target,
    ),
    presetId: presetId,
  );
  if (!plan.canConform || plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner did not produce a conform graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  File(args[3]).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(args[4]).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('canConform=${plan.canConform}');
  stdout.writeln('rateClamped=${plan.rateClamped}');
  stdout.writeln('requiredRate=${plan.requiredRate}');
  stdout.writeln('appliedRate=${plan.appliedRate}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('remainderSec=${plan.remainderSec}');
  stdout.writeln('durationToleranceSec=${plan.preset.durationToleranceSec}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
  stdout.writeln(
    'warnings=${plan.warnings.map((w) => w.code).join(",")}',
  );
}
DART

plan_case() {
  local preset="$1"
  local measured="$2"
  local target="$3"
  local label="$4"
  echo
  echo "=== Plan ${preset} (${measured}s VO -> ${target}s window) ==="
  (cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
    "${WORKDIR}/compile_dub_conform.dart" \
    "${preset}" "${measured}" "${target}" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "interview_vo" "5.0" "4.0" "interview"
plan_case "drama_lip_sync_safe" "5.0" "4.0" "drama"

INTERVIEW_FILTER="$(tr -d '\n' < "${WORKDIR}/interview.graph")"
DRAMA_FILTER="$(tr -d '\n' < "${WORKDIR}/drama.graph")"
echo
echo "interview filter: ${INTERVIEW_FILTER}"
echo "drama filter:     ${DRAMA_FILTER}"

if [[ "${INTERVIEW_FILTER}" != "atempo=1.25" ]]; then
  echo "E2E FAIL: expected interview_vo filter atempo=1.25, got ${INTERVIEW_FILTER}" >&2
  exit 1
fi
if [[ "${DRAMA_FILTER}" != "atempo=1.08" ]]; then
  echo "E2E FAIL: expected drama_lip_sync_safe filter atempo=1.08, got ${DRAMA_FILTER}" >&2
  exit 1
fi
if grep -q "rate_exceeds_limits" "${WORKDIR}/interview.plan.log"; then
  echo "E2E FAIL: interview_vo should fit 1.25 without clamping" >&2
  exit 1
fi
if ! grep -q "warnings=.*rate_exceeds_limits" "${WORKDIR}/drama.plan.log"; then
  echo "E2E FAIL: drama_lip_sync_safe should warn rate_exceeds_limits" >&2
  exit 1
fi

run_filter() {
  local filter="$1"
  local output="$2"
  ffmpeg -y -hide_banner -loglevel error \
    -i "${WORKDIR}/input.wav" \
    -af "${filter}" \
    -ar 48000 -ac 1 -c:a pcm_s16le \
    "${output}"
}

echo
echo "=== Run real FFmpeg atempo graphs ==="
run_filter "${INTERVIEW_FILTER}" "${WORKDIR}/interview.wav"
run_filter "${DRAMA_FILTER}" "${WORKDIR}/drama.wav"

duration_of() {
  ffprobe -v error -select_streams a:0 \
    -show_entries stream=duration -of default=nw=1:nk=1 "$1"
}
samples_of() {
  ffprobe -v error -select_streams a:0 \
    -show_entries stream=duration_ts -of default=nw=1:nk=1 "$1"
}

INTERVIEW_OUT_DUR="$(duration_of "${WORKDIR}/interview.wav")"
INTERVIEW_OUT_SAMPLES="$(samples_of "${WORKDIR}/interview.wav")"
DRAMA_OUT_DUR="$(duration_of "${WORKDIR}/drama.wav")"
DRAMA_OUT_SAMPLES="$(samples_of "${WORKDIR}/drama.wav")"

INTERVIEW_EXPECTED="$(awk -F= '/expectedOutputDurationSec=/{print $2}' "${WORKDIR}/interview.plan.log")"
DRAMA_EXPECTED="$(awk -F= '/expectedOutputDurationSec=/{print $2}' "${WORKDIR}/drama.plan.log")"
INTERVIEW_RATE="$(awk -F= '/appliedRate=/{print $2}' "${WORKDIR}/interview.plan.log")"
DRAMA_RATE="$(awk -F= '/appliedRate=/{print $2}' "${WORKDIR}/drama.plan.log")"
INTERVIEW_TOL="$(awk -F= '/durationToleranceSec=/{print $2}' "${WORKDIR}/interview.plan.log")"
DRAMA_TOL="$(awk -F= '/durationToleranceSec=/{print $2}' "${WORKDIR}/drama.plan.log")"
DRAMA_REMAINDER="$(awk -F= '/remainderSec=/{print $2}' "${WORKDIR}/drama.plan.log")"

echo "interview output duration=${INTERVIEW_OUT_DUR}s samples=${INTERVIEW_OUT_SAMPLES}"
echo "drama output     duration=${DRAMA_OUT_DUR}s samples=${DRAMA_OUT_SAMPLES}"

python3 - \
  "${INTERVIEW_OUT_DUR}" "${INTERVIEW_EXPECTED}" "${INTERVIEW_TOL}" "interview_vo" \
  "${DRAMA_OUT_DUR}" "${DRAMA_EXPECTED}" "${DRAMA_TOL}" "drama_lip_sync_safe" \
  "${DRAMA_REMAINDER}" << 'PYCHECKDUR'
import sys

def check(label, measured, expected, tolerance):
    measured = float(measured)
    expected = float(expected)
    tolerance = float(tolerance)
    err = abs(measured - expected)
    print(f"{label}: measured={measured:.6f}s expected={expected:.6f}s err={err:.6f}s tol={tolerance:.6f}s")
    if err > tolerance:
        print(f"E2E FAIL: {label} duration {measured:.6f}s is outside {expected:.6f}s ± {tolerance:.6f}s", file=sys.stderr)
        sys.exit(1)

check(sys.argv[4], sys.argv[1], sys.argv[2], sys.argv[3])
check(sys.argv[8], sys.argv[5], sys.argv[6], sys.argv[7])
remainder = float(sys.argv[9])
# Clamped drama output must NOT have been cropped to the 4.0 s window.
if remainder <= 0.5:
    print(f"E2E FAIL: drama remainder {remainder}s is too small; dialogue may have been cropped", file=sys.stderr)
    sys.exit(1)
drama = float(sys.argv[5])
if abs(drama - 4.0) <= 0.05:
    print(f"E2E FAIL: drama output {drama}s looks cropped to the 4.0s target", file=sys.stderr)
    sys.exit(1)
PYCHECKDUR

# Pitch check: atempo is tempo-only, so the 1000 Hz tone must stay
# near 1000 Hz (not 1000 * rate, which asetrate would produce).
python3 - \
  "${WORKDIR}/input.wav" \
  "${WORKDIR}/interview.wav" \
  "${WORKDIR}/drama.wav" \
  "${INTERVIEW_RATE}" \
  "${DRAMA_RATE}" << 'PYCHECKPITCH'
import math, struct, sys, wave

def read_mono_s16(path):
    with wave.open(path, "rb") as handle:
        if handle.getnchannels() != 1 or handle.getsampwidth() != 2:
            raise SystemExit(f"E2E FAIL: {path} is not mono s16le")
        sr = handle.getframerate()
        n = handle.getnframes()
        samples = struct.unpack("<" + "h" * n, handle.readframes(n))
    return sr, samples

def goertzel(samples, sr, freq):
    n = len(samples)
    k = int(0.5 + (n * freq / sr))
    omega = 2.0 * math.pi * k / n
    coeff = 2.0 * math.cos(omega)
    s0 = s1 = s2 = 0.0
    for value in samples:
        s0 = value + coeff * s1 - s2
        s2 = s1
        s1 = s0
    return s1 * s1 + s2 * s2 - coeff * s1 * s2

def mid_window(samples, sr, start=0.2, length=0.5):
    a = int(start * sr)
    b = a + int(length * sr)
    if b > len(samples):
        raise SystemExit("E2E FAIL: audio shorter than the pitch-analysis window")
    return samples[a:b]

def peak_near(samples, sr, candidates):
    scored = [(freq, goertzel(samples, sr, freq)) for freq in candidates]
    scored.sort(key=lambda item: item[1], reverse=True)
    return scored

_, src = read_mono_s16(sys.argv[1])
sr_i, interview = read_mono_s16(sys.argv[2])
sr_d, drama = read_mono_s16(sys.argv[3])
interview_rate = float(sys.argv[4])
drama_rate = float(sys.argv[5])

for label, sr, samples, rate in (
    ("interview_vo", sr_i, interview, interview_rate),
    ("drama_lip_sync_safe", sr_d, drama, drama_rate),
):
    window = mid_window(samples, sr)
    candidates = (1000.0, 1000.0 * rate, 800.0, 1250.0)
    scored = peak_near(window, sr, candidates)
    winner, power = scored[0]
    print(f"{label} pitch probe: winner={winner:.1f}Hz rate={rate} scores={[(f, round(p, 1)) for f, p in scored]}")
    if abs(winner - 1000.0) > 1e-6:
        print(f"E2E FAIL: {label} dominant tone is {winner} Hz (pitch appears shifted; atempo must be tempo-only)", file=sys.stderr)
        sys.exit(1)
    # The unshifted 1000 Hz bin must beat the rate-shifted bin.
    unshifted = dict(scored)[1000.0]
    shifted = dict(scored)[1000.0 * rate]
    if unshifted <= shifted:
        print(f"E2E FAIL: {label} 1000 Hz energy {unshifted} is not stronger than {1000.0 * rate} Hz energy {shifted}", file=sys.stderr)
        sys.exit(1)
PYCHECKPITCH

# Confirm the E2E left no media inside the repo.
if find "${ROOT}" -type f \( -name '*.wav' -o -name '*.mp4' -o -name '*.flac' \) \
    -not -path '*/.git/*' | grep -q .; then
  echo "E2E FAIL: temporary media leaked into the repository" >&2
  find "${ROOT}" -type f \( -name '*.wav' -o -name '*.mp4' -o -name '*.flac' \) -not -path '*/.git/*' >&2
  exit 1
fi

echo
echo "E2E OK"
echo "ffmpeg=${FFMPEG_VERSION}"
echo "interview_vo: input=5.000s target=4.000s rate=${INTERVIEW_RATE} output=${INTERVIEW_OUT_DUR}s samples=${INTERVIEW_OUT_SAMPLES} filter=${INTERVIEW_FILTER} tolerance=${INTERVIEW_TOL}s"
echo "drama_lip_sync_safe: input=5.000s target=4.000s clamped_rate=${DRAMA_RATE} output=${DRAMA_OUT_DUR}s samples=${DRAMA_OUT_SAMPLES} remainder=${DRAMA_REMAINDER}s filter=${DRAMA_FILTER} (not cropped to 4.000s)"
