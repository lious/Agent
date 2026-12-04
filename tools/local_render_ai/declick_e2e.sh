#!/usr/bin/env bash
# Overlay known short impulses on a 1.000 s 48 kHz 1000 Hz sine and
# run the Phase 25.04 impulse declick planner. Compile dialogue_pops
# (full-segment adeclick, no forged timestamps) and report_only (no
# repair filter) in Dart; run the real FFmpeg 7.1.5 graphs; and
# assert that after declick the impulse peak drops substantially
# while the tone frequency is preserved, and that report_only does
# not change PCM.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P25_DECLICK_E2E_DIR:-/tmp/studio_p25_declick_e2e}"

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

FFMPEG_BIN="${FFMPEG_BIN:-/usr/bin/ffmpeg}"
FFPROBE_BIN="${FFPROBE_BIN:-/usr/bin/ffprobe}"

FFMPEG_VERSION="$("${FFMPEG_BIN}" -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
if [[ ! "${FFMPEG_VERSION}" =~ ^ffmpeg\ version\ 7\.1 ]]; then
  echo "E2E FAIL: expected FFmpeg 7.1.x, got ${FFMPEG_VERSION}" >&2
  exit 1
fi

ADECLICK_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=adeclick 2>&1 || true)"
if ! grep -q "Remove impulsive noise" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclick did not describe impulsive noise" >&2
  exit 1
fi
if ! grep -E -q "^\s+window\s+" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclick did not describe window" >&2
  exit 1
fi
if ! grep -E -q "^\s+w\s+" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclick did not describe short option w" >&2
  exit 1
fi
if ! grep -q "from 10 to 100" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: unexpected adeclick window range on this binary" >&2
  exit 1
fi
if ! grep -E -q "^\s+overlap\s+" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclick did not describe overlap" >&2
  exit 1
fi
if ! grep -E -q "^\s+threshold\s+" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclick did not describe threshold" >&2
  exit 1
fi
if grep -E -q "Filter adeclip" <<<"${ADECLICK_HELP}"; then
  echo "E2E FAIL: adeclick help unexpectedly described adeclip" >&2
  exit 1
fi
echo "adeclick: window/w is 10–100 (default 55, milliseconds); overlap/o 50–95; arorder/a 0–25; threshold/t 1–100; burst/b 0–10; method/m add|save; timeline enable is supported"
echo "This path compiles adeclick only; it does not emit adeclip or acrossfade"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
n = sr  # 1.000 s
amp = 0.20
freq = 1000.0
impulse_times = (0.25, 0.50, 0.75)
impulse_amp = 0.95
impulse_len = 2

tone = [amp * math.sin(2 * math.pi * freq * (i / sr)) for i in range(n)]
clicked = list(tone)
for t in impulse_times:
    i = int(round(t * sr))
    for k in range(impulse_len):
        if 0 <= i + k < n:
            clicked[i + k] = impulse_amp if tone[i + k] >= 0 else -impulse_amp

def write(path, samples):
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = b"".join(
            struct.pack("<h", max(-32767, min(32767, int(round(s * 32767)))))
            for s in samples
        )
        w.writeframes(frames)

write(f"{workdir}/clicked.wav", clicked)
write(f"{workdir}/tone.wav", tone)

def peak_around(samples, t, window=0.010):
    a = max(0, int(round((t - window) * sr)))
    b = min(len(samples) - 1, int(round((t + window) * sr)))
    return max(abs(x) for x in samples[a : b + 1])

peaks = [peak_around(clicked, t) for t in impulse_times]
print(
    "synthesized 1.000 s 48 kHz 1000 Hz sine @ 0.20 with impulses "
    f"at 0.25/0.50/0.75 s; input peaks={','.join(f'{p:.6f}' for p in peaks)}"
)
PYGEN

echo "Clicked / clean-tone probes:"
for wav in clicked.wav tone.wav; do
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
    -show_entries format=duration,size \
    -of default=nw=1 "${WORKDIR}/${wav}"
done

for wav in clicked.wav tone.wav; do
  dur="$("${FFPROBE_BIN}" -v error -select_streams a:0 -show_entries stream=duration -of default=nw=1:nk=1 "${WORKDIR}/${wav}")"
  samples="$("${FFPROBE_BIN}" -v error -select_streams a:0 -show_entries stream=duration_ts -of default=nw=1:nk=1 "${WORKDIR}/${wav}")"
  python3 - "${dur}" "${samples}" "${wav}" << 'PYCHECK'
import sys
duration = float(sys.argv[1])
samples = int(sys.argv[2])
name = sys.argv[3]
if abs(duration - 1.0) > 0.01 or samples != 48000:
    print(f"E2E FAIL: {name} expected 1.000 s / 48000 samples, got {duration}s / {samples}", file=sys.stderr)
    sys.exit(1)
PYCHECK
done

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_declick.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_declick.dart <presetId> <durationSec> '
    '<plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 4) {
    usage();
    exit(2);
  }
  final presetId = DeclickPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final jsonPath = args[2];
  final graphPath = args[3];
  const planner = DeclickPlanner();
  final plan = planner.plan(
    input: DeclickInput(durationSec: durationSec, sampleRateHz: 48000),
    presetId: presetId,
  );
  if (!plan.isReportOnly && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: repair preset did not produce an adeclick graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.reportedImpulses.isNotEmpty) {
    stderr.writeln('E2E FAIL: planner forged impulse timestamps');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesRepair=${plan.appliesRepair}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('isFullSegment=${plan.isFullSegment}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('durationToleranceSec=${plan.durationToleranceSec}');
  stdout.writeln('windowMs=${plan.preset.windowMs}');
  stdout.writeln('overlapPercent=${plan.preset.overlapPercent}');
  stdout.writeln('arOrderPercent=${plan.preset.arOrderPercent}');
  stdout.writeln('threshold=${plan.preset.threshold}');
  stdout.writeln('burstPercent=${plan.preset.burstPercent}');
  stdout.writeln('overlapMethod=${plan.preset.overlapMethod.ffmpegName}');
  stdout.writeln('reportedImpulseCount=${plan.reportedImpulses.length}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesAdeclick=${plan.usesAdeclick}');
  stdout.writeln('outputLabel=${plan.outputLabel}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
  stdout.writeln('warnings=${plan.warnings.map((w) => w.code).join(",")}');
}
DART

plan_case() {
  local preset="$1"
  local label="$2"
  echo
  echo "=== Plan ${preset} ==="
  (cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
    "${WORKDIR}/compile_declick.dart" \
    "${preset}" "1.0" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "dialogue_pops" "dialogue"
plan_case "report_only" "report"

DIALOGUE_FILTER="$(tr -d '\n' < "${WORKDIR}/dialogue.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "dialogue_pops filter: ${DIALOGUE_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

if [[ "${DIALOGUE_FILTER}" != "[0:a]adeclick=window=40.0:overlap=75.0:arorder=4.0:threshold=3.0:burst=2.0:method=add[dc_out]" ]]; then
  echo "E2E FAIL: unexpected dialogue_pops graph: ${DIALOGUE_FILTER}" >&2
  exit 1
fi
if [[ -n "${REPORT_FILTER}" ]]; then
  echo "E2E FAIL: report_only graph must be empty, got: ${REPORT_FILTER}" >&2
  exit 1
fi
if grep -E -q 'adeclick|adeclip|acrossfade|afade' "${WORKDIR}/report.graph"; then
  echo "E2E FAIL: report_only graph must not contain adeclick, adeclip, acrossfade, or afade" >&2
  exit 1
fi
if grep -E -q 'adeclip|acrossfade|afade' "${WORKDIR}/dialogue.graph"; then
  echo "E2E FAIL: dialogue_pops graph must not contain adeclip, acrossfade, or afade" >&2
  exit 1
fi
if ! grep -q "impulse_points_unspecified" "${WORKDIR}/dialogue.plan.log"; then
  echo "E2E FAIL: dialogue_pops plan missing impulse_points_unspecified warning" >&2
  exit 1
fi
if ! grep -q "report_only_no_repair" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_repair warning" >&2
  exit 1
fi
if ! grep -q "reportedImpulseCount=0" "${WORKDIR}/dialogue.plan.log"; then
  echo "E2E FAIL: dialogue_pops plan must not forge impulse timestamps" >&2
  exit 1
fi

echo
echo "=== Render dialogue_pops ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/clicked.wav" \
  -filter_complex "${DIALOGUE_FILTER}" -map "[dc_out]" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/dialogue.wav"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/dialogue.wav"

echo
echo "=== Render report_only (no repair filter) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/clicked.wav" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/report.wav"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/report.wav"

python3 - "${WORKDIR}" << 'PYASSERT'
import math, struct, sys, wave

workdir = sys.argv[1]
sr_expected = 48000
impulse_times = (0.25, 0.50, 0.75)

def load(path):
    with wave.open(path) as w:
        assert w.getnchannels() == 1, w.getnchannels()
        assert w.getframerate() == 48000, w.getframerate()
        n = w.getnframes()
        raw = w.readframes(n)
        samples = [struct.unpack_from("<h", raw, i * 2)[0] / 32767.0 for i in range(n)]
        return w.getframerate(), samples

def peak_around(samples, sr, t, window=0.010):
    a = max(0, int(round((t - window) * sr)))
    b = min(len(samples) - 1, int(round((t + window) * sr)))
    return max(abs(x) for x in samples[a : b + 1]), a, b

def goertzel_power(samples, sr, freq):
    n = len(samples)
    k = int(round(freq * n / sr))
    omega = 2 * math.pi * k / n
    coeff = 2 * math.cos(omega)
    s0 = s1 = s2 = 0.0
    for x in samples:
        s0 = x + coeff * s1 - s2
        s2 = s1
        s1 = s0
    return s1 * s1 + s2 * s2 - coeff * s1 * s2

def peak_frequency(samples, sr, lo=800.0, hi=1200.0, step=1.0):
    best_f = lo
    best_p = -1.0
    f = lo
    while f <= hi + 1e-9:
        p = goertzel_power(samples, sr, f)
        if p > best_p:
            best_p = p
            best_f = f
        f += step
    return best_f, best_p

sr, clicked = load(f"{workdir}/clicked.wav")
_, dialogue = load(f"{workdir}/dialogue.wav")
_, report = load(f"{workdir}/report.wav")

dialogue_dur = len(dialogue) / sr
report_dur = len(report) / sr
print(f"dialogue duration={dialogue_dur:.6f}s samples={len(dialogue)} expected=1.000")
print(f"report duration={report_dur:.6f}s samples={len(report)} expected=1.000")

if abs(dialogue_dur - 1.0) > 0.005 or len(dialogue) != 48000:
    print(f"E2E FAIL: dialogue_pops duration {dialogue_dur} / {len(dialogue)} samples", file=sys.stderr)
    sys.exit(1)
if abs(report_dur - 1.0) > 0.005 or len(report) != 48000:
    print(f"E2E FAIL: report_only duration {report_dur} / {len(report)} samples", file=sys.stderr)
    sys.exit(1)

if report != clicked:
    mismatches = sum(1 for a, b in zip(report, clicked) if a != b)
    print(f"E2E FAIL: report_only changed PCM ({mismatches} sample mismatches)", file=sys.stderr)
    sys.exit(1)
print("report_only PCM is bit-identical to the clicked input")

print("impulse peaks:")
after_peaks = []
before_peaks = []
for t in impulse_times:
    before, *_ = peak_around(clicked, sr, t)
    after, *_ = peak_around(dialogue, sr, t)
    before_peaks.append(before)
    after_peaks.append(after)
    print(f"  t={t:.2f}s before={before:.6f} after={after:.6f}")
    if after >= before * 0.40:
        print(
            f"E2E FAIL: impulse peak at {t}s did not drop substantially "
            f"({after} vs {before})",
            file=sys.stderr,
        )
        sys.exit(1)
    if after >= 0.40:
        print(
            f"E2E FAIL: residual impulse peak at {t}s is still high ({after})",
            file=sys.stderr,
        )
        sys.exit(1)

# Tone frequency must remain 1000 Hz after declick. Skip a tiny
# margin at the edges so windowing does not bias the peak bin.
freq_before, _ = peak_frequency(clicked, sr)
freq_after, _ = peak_frequency(dialogue, sr)
print(f"peak frequency before={freq_before:.1f} Hz after={freq_after:.1f} Hz (expected 1000)")
if abs(freq_after - 1000.0) > 2.0:
    print(f"E2E FAIL: tone frequency not preserved: {freq_after} Hz", file=sys.stderr)
    sys.exit(1)
if abs(freq_before - 1000.0) > 5.0:
    print(f"E2E FAIL: input tone frequency looks wrong: {freq_before} Hz", file=sys.stderr)
    sys.exit(1)

print(
    "impulse-peak, frequency, duration, and report_only PCM "
    "assertions passed"
)
print(
    "summary: dialogue_pops peaks "
    f"{','.join(f'{p:.3f}' for p in before_peaks)} -> "
    f"{','.join(f'{p:.3f}' for p in after_peaks)}; "
    f"frequency {freq_after:.1f} Hz; report_only PCM unchanged"
)
PYASSERT

echo
echo "E2E OK"
