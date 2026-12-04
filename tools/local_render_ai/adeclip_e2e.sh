#!/usr/bin/env bash
# Hard-limit a 1.000 s 48 kHz 1000 Hz sine so it clips, then run the
# Phase 26.04 limiter-repair planner. Compile dialogue_soft
# (full-segment adeclip, no forged timestamps) and report_only (no
# repair filter) in Dart; run the real FFmpeg 7.1.5 graphs; and
# assert that after adeclip the clipped-sample ratio / peak
# distortion drops while the tone frequency is preserved, and that
# report_only does not change PCM.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P26_ADECLIP_E2E_DIR:-/tmp/studio_p26_adeclip_e2e}"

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

ADECLIP_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=adeclip 2>&1 || true)"
if ! grep -q "Remove clipping from input audio" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe clipping removal" >&2
  exit 1
fi
if ! grep -E -q "^\s+window\s+" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe window" >&2
  exit 1
fi
if ! grep -E -q "^\s+w\s+" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe short option w" >&2
  exit 1
fi
if ! grep -q "from 10 to 100" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: unexpected adeclip window range on this binary" >&2
  exit 1
fi
if ! grep -E -q "^\s+overlap\s+" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe overlap" >&2
  exit 1
fi
if ! grep -E -q "^\s+threshold\s+" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe threshold" >&2
  exit 1
fi
if ! grep -E -q "^\s+hsize\s+" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe hsize" >&2
  exit 1
fi
if ! grep -E -q "^\s+arorder\s+" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adeclip did not describe arorder" >&2
  exit 1
fi
if grep -E -q "Filter adeclick" <<<"${ADECLIP_HELP}"; then
  echo "E2E FAIL: adeclip help unexpectedly described adeclick" >&2
  exit 1
fi
echo "adeclip: window/w is 10–100 (default 55, milliseconds); overlap/o 50–95; arorder/a 0–25; threshold/t 1–100; hsize/n 100–9999; method/m add|save"
echo "This path compiles adeclip only; it does not emit adeclick, acrossfade, afade, loudnorm, or limiter"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
n = sr  # 1.000 s
amp = 1.40  # intentional overdrive before hard clip
freq = 1000.0
clip_level = 0.85

ideal = [amp * math.sin(2 * math.pi * freq * (i / sr)) for i in range(n)]
clipped = [max(-clip_level, min(clip_level, x)) for x in ideal]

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

write(f"{workdir}/clipped.wav", clipped)
write(f"{workdir}/ideal.wav", [max(-1.0, min(1.0, x)) for x in ideal])

rail = sum(1 for x in clipped if abs(abs(x) - clip_level) < 1e-9)
print(
    "synthesized 1.000 s 48 kHz 1000 Hz sine @ amp=1.40 hard-clipped to "
    f"±{clip_level:.2f}; rail_samples={rail}/{n} "
    f"({100.0 * rail / n:.2f}%)"
)
PYGEN

echo "Clipped / ideal probes:"
for wav in clipped.wav ideal.wav; do
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
    -show_entries format=duration,size \
    -of default=nw=1 "${WORKDIR}/${wav}"
done

for wav in clipped.wav ideal.wav; do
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

cat > "${WORKDIR}/compile_adeclip.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_adeclip.dart <presetId> <durationSec> '
    '<plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 4) {
    usage();
    exit(2);
  }
  final presetId = AdeclipPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final jsonPath = args[2];
  final graphPath = args[3];
  const planner = AdeclipPlanner();
  final plan = planner.plan(
    input: AdeclipInput(durationSec: durationSec, sampleRateHz: 48000),
    presetId: presetId,
  );
  if (!plan.isReportOnly && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: repair preset did not produce an adeclip graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: planner forged clip-detection timestamps via enable=');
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
  stdout.writeln('hsize=${plan.preset.hsize}');
  stdout.writeln('overlapMethod=${plan.preset.overlapMethod.ffmpegName}');
  stdout.writeln('measuredTruePeak=${plan.input.measuredTruePeak}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesAdeclip=${plan.usesAdeclip}');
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
    "${WORKDIR}/compile_adeclip.dart" \
    "${preset}" "1.0" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "dialogue_soft" "dialogue"
plan_case "report_only" "report"

DIALOGUE_FILTER="$(tr -d '\n' < "${WORKDIR}/dialogue.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "dialogue_soft filter: ${DIALOGUE_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

if [[ "${DIALOGUE_FILTER}" != "[0:a]adeclip=window=55.0:overlap=75.0:arorder=8.0:threshold=8.0:hsize=1000:method=add[ac_out]" ]]; then
  echo "E2E FAIL: unexpected dialogue_soft graph: ${DIALOGUE_FILTER}" >&2
  exit 1
fi
if [[ -n "${REPORT_FILTER}" ]]; then
  echo "E2E FAIL: report_only graph must be empty, got: ${REPORT_FILTER}" >&2
  exit 1
fi
if grep -E -q 'adeclip|adeclick|acrossfade|afade|loudnorm|limiter' "${WORKDIR}/report.graph"; then
  echo "E2E FAIL: report_only graph must not contain adeclip, adeclick, acrossfade, afade, loudnorm, or limiter" >&2
  exit 1
fi
if grep -E -q 'adeclick|acrossfade|afade|loudnorm|limiter' "${WORKDIR}/dialogue.graph"; then
  echo "E2E FAIL: dialogue_soft graph must not contain adeclick, acrossfade, afade, loudnorm, or limiter" >&2
  exit 1
fi
if ! grep -q "clip_peak_unmeasured" "${WORKDIR}/dialogue.plan.log"; then
  echo "E2E FAIL: dialogue_soft plan missing clip_peak_unmeasured warning" >&2
  exit 1
fi
if ! grep -q "report_only_no_repair" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_repair warning" >&2
  exit 1
fi
if ! grep -q "clip_peak_unmeasured" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing clip_peak_unmeasured warning" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/dialogue.graph"; then
  echo "E2E FAIL: dialogue_soft must not forge clip-detection timestamps" >&2
  exit 1
fi

echo
echo "=== Render dialogue_soft ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/clipped.wav" \
  -filter_complex "${DIALOGUE_FILTER}" -map "[ac_out]" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/dialogue.wav"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/dialogue.wav"

echo
echo "=== Render report_only (no repair filter) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/clipped.wav" \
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
clip_level = 0.85
eps = 1.0 / 32767.0

def load(path):
    with wave.open(path) as w:
        assert w.getnchannels() == 1, w.getnchannels()
        assert w.getframerate() == 48000, w.getframerate()
        n = w.getnframes()
        raw = w.readframes(n)
        samples = [struct.unpack_from("<h", raw, i * 2)[0] / 32767.0 for i in range(n)]
        return w.getframerate(), samples

def rail_count(samples, level=clip_level):
    return sum(1 for x in samples if abs(abs(x) - level) <= (2 * eps))

def peak_abs(samples):
    return max(abs(x) for x in samples)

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

def rms_error_vs_sine(samples, sr, freq=1000.0, amp=None):
    n = len(samples)
    if amp is None:
        # Fit amplitude by least squares against unit sine.
        s = [math.sin(2 * math.pi * freq * (i / sr)) for i in range(n)]
        denom = sum(v * v for v in s)
        amp = sum(a * b for a, b in zip(samples, s)) / denom if denom else 0.0
    err = 0.0
    for i, x in enumerate(samples):
        ideal = amp * math.sin(2 * math.pi * freq * (i / sr))
        d = x - ideal
        err += d * d
    return math.sqrt(err / n), amp

sr, clipped = load(f"{workdir}/clipped.wav")
_, dialogue = load(f"{workdir}/dialogue.wav")
_, report = load(f"{workdir}/report.wav")

dialogue_dur = len(dialogue) / sr
report_dur = len(report) / sr
print(f"dialogue duration={dialogue_dur:.6f}s samples={len(dialogue)} expected=1.000")
print(f"report duration={report_dur:.6f}s samples={len(report)} expected=1.000")

if abs(dialogue_dur - 1.0) > 0.005 or len(dialogue) != 48000:
    print(f"E2E FAIL: dialogue_soft duration {dialogue_dur} / {len(dialogue)} samples", file=sys.stderr)
    sys.exit(1)
if abs(report_dur - 1.0) > 0.005 or len(report) != 48000:
    print(f"E2E FAIL: report_only duration {report_dur} / {len(report)} samples", file=sys.stderr)
    sys.exit(1)

if report != clipped:
    mismatches = sum(1 for a, b in zip(report, clipped) if a != b)
    print(f"E2E FAIL: report_only changed PCM ({mismatches} sample mismatches)", file=sys.stderr)
    sys.exit(1)

before_rail = rail_count(clipped)
after_rail = rail_count(dialogue)
before_ratio = before_rail / len(clipped)
after_ratio = after_rail / len(dialogue)
before_err, before_amp = rms_error_vs_sine(clipped, sr)
after_err, after_amp = rms_error_vs_sine(dialogue, sr)
print(
    f"rail samples before={before_rail} ({100.0 * before_ratio:.2f}%) "
    f"after={after_rail} ({100.0 * after_ratio:.2f}%)"
)
print(
    f"sine RMS distortion before={before_err:.6f} (fit amp={before_amp:.4f}) "
    f"after={after_err:.6f} (fit amp={after_amp:.4f})"
)

if before_rail < 100:
    print(f"E2E FAIL: clipped input should have many rail samples, got {before_rail}", file=sys.stderr)
    sys.exit(1)
if after_ratio >= before_ratio * 0.70 and after_err >= before_err * 0.85:
    print(
        "E2E FAIL: adeclip did not reduce clipped-sample ratio or peak distortion "
        f"(ratio {before_ratio:.4f}->{after_ratio:.4f}, err {before_err:.6f}->{after_err:.6f})",
        file=sys.stderr,
    )
    sys.exit(1)
if after_ratio >= before_ratio and after_err >= before_err:
    print(
        "E2E FAIL: neither clipped-sample ratio nor distortion improved",
        file=sys.stderr,
    )
    sys.exit(1)

freq_before, _ = peak_frequency(clipped, sr)
freq_after, _ = peak_frequency(dialogue, sr)
print(f"peak frequency before={freq_before:.1f} Hz after={freq_after:.1f} Hz (expected 1000)")
if abs(freq_after - 1000.0) > 2.0:
    print(f"E2E FAIL: tone frequency not preserved: {freq_after} Hz", file=sys.stderr)
    sys.exit(1)
if abs(freq_before - 1000.0) > 5.0:
    print(f"E2E FAIL: input tone frequency looks wrong: {freq_before} Hz", file=sys.stderr)
    sys.exit(1)

print(
    "clipped-sample ratio / distortion, frequency, duration, and "
    "report_only PCM assertions passed"
)
print(
    "summary: dialogue_soft rail "
    f"{before_rail}->{after_rail} ({100.0 * before_ratio:.2f}%->{100.0 * after_ratio:.2f}%); "
    f"distortion {before_err:.6f}->{after_err:.6f}; "
    f"frequency {freq_after:.1f} Hz; report_only PCM unchanged"
)
PYASSERT

echo
echo "E2E OK"
