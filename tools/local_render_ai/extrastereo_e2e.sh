#!/usr/bin/env bash
# Synthesize a 3.000 s / 48 kHz s16le stereo bed (left 440 Hz /
# right 880 Hz, each at −12 dB on the default lavfi sine) and run
# the Phase 33.04 standalone stereo-widen planner. Compile
# stereo_widen_mild, stereo_widen_strong, and report_only in Dart;
# run the real FFmpeg 7.1.5 graphs; and assert that:
#   * Source WAV SHA (including header) is the locked
#     e463e111…145d7187 value and channel-1 peak is −30.060426 dB.
#   * After apply, layout / sample rate / duration / sample count
#     stay 2 ch / 48000 / 3.000000 s / 144000 samples (0-sample
#     duration error).
#   * mid RMS stays 514.322381. side RMS scales by m:
#     source 514.322391 → mild 771.515952 ≈ ×1.5 →
#     strong 1285.773708 ≈ ×2.5.
#   * Peaks (channel 1, astats / 32767 reference): mild
#     −27.548999 dB (up 2.511427 dB), strong −23.342636 dB
#     (up 6.717790 dB).
#   * mild / strong WAV SHAs match the locked values.
#   * report_only / empty spec / m=1 / mono input copy the source.
#     Mono stays 1 ch and never emits a widen graph.
#   * Graphs are the locked extrastereo=m=…:c=1 forms. A bare
#     extrastereo is a hard failure (the 7.1.5 defaults are
#     m=2.5:c=1 and would change PCM). dialoguenhance or
#     stereowiden stand-ins are also hard failures.
#
# Locked extrastereo syntax on this machine's FFmpeg 7.1.5 (probed
# with `ffmpeg -h filter=extrastereo`):
#   * m <float> −10..10, default 2.5 — always written.
#   * c <boolean> default true — always written as c=1, never
#     c=true. Do not use a c=1 vs c=0 SHA difference as a pass
#     condition (bit-identical on this box on both the −12 dB
#     board and a +3 dB hot board; not yet clipping).
#   * Timeline enable is supported but never emitted.
#   * Compiled graphs always use the long names m then c, in that
#     key order:
#     [0:a]extrastereo=m=1.5:c=1[es_out]
#     [0:a]extrastereo=m=2.5:c=1[es_out]
#   * extrastereo does not change duration, sample rate, or (legal
#     stereo) channel count.
# Compare raw PCM or the documented encoder WAV SHA; do not use a
# lossy codec round-trip SHA as a pass condition.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P33_EXTRASTEREO_E2E_DIR:-/tmp/studio_p33_extrastereo}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

for tool in dart ffmpeg ffprobe python3 sha256sum; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_BIN="${FFMPEG_BIN:-/usr/bin/ffmpeg}"
FFPROBE_BIN="${FFPROBE_BIN:-/usr/bin/ffprobe}"

FFMPEG_VERSION="$("${FFMPEG_BIN}" -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
if [[ ! "${FFMPEG_VERSION}" =~ ^ffmpeg\ version\ 7\.1\.5 ]]; then
  echo "E2E FAIL: expected FFmpeg 7.1.5, got ${FFMPEG_VERSION}" >&2
  exit 1
fi

EXTRASTEREO_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=extrastereo 2>&1 || true)"
if ! grep -q "Widen the stereo image" <<<"${EXTRASTEREO_HELP}" && \
   ! grep -qi "extrastereo" <<<"${EXTRASTEREO_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=extrastereo did not describe extrastereo" >&2
  exit 1
fi
if ! grep -E -q "^\s+m\s+" <<<"${EXTRASTEREO_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=extrastereo did not describe m" >&2
  exit 1
fi
if ! grep -E -q "^\s+c\s+" <<<"${EXTRASTEREO_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=extrastereo did not describe c" >&2
  exit 1
fi
if ! grep -q "default 2.5" <<<"${EXTRASTEREO_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=extrastereo did not document default m=2.5" >&2
  exit 1
fi
if ! grep -qiE "enable" <<<"${EXTRASTEREO_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=extrastereo did not document timeline enable" >&2
  exit 1
fi

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

echo "Synthesizing 3.000 s / 48 kHz / 2 ch lavfi sines (L 440 Hz / R 880 Hz, each −12 dB)"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=3,volume=-12dB" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=3,volume=-12dB" \
  -filter_complex "[0:a][1:a]join=inputs=2:channel_layout=stereo" \
  -c:a pcm_s16le "${WORKDIR}/source_stereo.wav"

echo "Synthesizing 3.000 s / 48 kHz mono 440 Hz −12 dB bed"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=3,volume=-12dB" \
  -c:a pcm_s16le "${WORKDIR}/source_mono.wav"

echo "Source stereo probe:"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source_stereo.wav"

SOURCE_SHA="$(sha256sum "${WORKDIR}/source_stereo.wav" | awk '{print $1}')"
EXPECTED_SOURCE_SHA="e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187"
echo "Source stereo SHA: ${SOURCE_SHA}"
if [[ "${SOURCE_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: unexpected source WAV SHA: ${SOURCE_SHA}" >&2
  exit 1
fi

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_extrastereo.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/src/extrastereo/extrastereo_units.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_extrastereo.dart <presetId-or-dash> <durationSec> '
    '<channelCount> <m-or-dash> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 6) {
    usage();
    exit(2);
  }
  final presetToken = args[0];
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final mToken = args[3];
  final jsonPath = args[4];
  final graphPath = args[5];

  ExtrastereoPresetId? presetId;
  if (presetToken != '-') {
    presetId = ExtrastereoPresetId.fromId(presetToken);
  }
  double? m;
  if (mToken != '-') {
    m = double.parse(mToken);
  }

  const planner = ExtrastereoPlanner();
  final plan = planner.plan(
    input: ExtrastereoInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
      m: m,
    ),
    presetId: presetId,
  );
  if (presetId != null &&
      !presetId.reportsOnly &&
      channelCount == 2 &&
      (m == null || isLegalApplyM(m)) &&
      !plan.hasError &&
      plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: apply preset did not produce an extrastereo graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: graph emits enable=');
    exit(1);
  }
  for (final forbidden in [
    'stereowiden',
    'crossfeed',
    'bs2b',
    'stereotools',
    'dialoguenhance',
    'aemphasis',
    'highpass',
    'lowpass',
    'bandreject',
    'c=true',
    'aem_out',
    'rhp_out',
    'hlp_out',
    'mhn_out',
    'outdoor_wind_rumble',
    'deemph_cd',
    'rumble_cut_40',
    'hiss_cut_8k',
    'hum_notch_50',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden token $forbidden in graph');
      exit(1);
    }
  }
  if (emitsBareExtrastereo(plan.filterGraph)) {
    stderr.writeln('E2E FAIL: graph emits a bare extrastereo (not a no-op)');
    exit(1);
  }
  if ((plan.isReportOnly || plan.hasError) &&
      plan.filterGraph.contains('extrastereo')) {
    stderr.writeln('E2E FAIL: report_only / error graph must not contain extrastereo');
    exit(1);
  }
  if (plan.outputLabel != 'es_out') {
    stderr.writeln('E2E FAIL: output pad must be es_out, got ${plan.outputLabel}');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesExtrastereo=${plan.appliesExtrastereo}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('requestedM=${plan.requestedM}');
  stdout.writeln('appliedM=${plan.appliedM}');
  stdout.writeln('requestedC=${plan.requestedC}');
  stdout.writeln('appliedC=${plan.appliedC}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesExtrastereo=${plan.usesExtrastereo}');
  stdout.writeln('outputLabel=${plan.outputLabel}');
  stdout.writeln('channelCount=${plan.input.channelCount}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
  stdout.writeln('warnings=${plan.warnings.map((w) => w.code).join(",")}');
}
DART

plan_case() {
  local preset="$1"
  local channels="$2"
  local mtoken="$3"
  local label="$4"
  echo
  echo "=== Plan preset=${preset} ch=${channels} m=${mtoken} (${label}) ==="
  (cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
    "${WORKDIR}/compile_extrastereo.dart" \
    "${preset}" "3.0" "${channels}" "${mtoken}" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "stereo_widen_mild" "2" "-" "mild"
plan_case "stereo_widen_strong" "2" "-" "strong"
plan_case "report_only" "2" "-" "report"
plan_case "-" "2" "-" "empty"
plan_case "-" "2" "1" "identity"
plan_case "stereo_widen_mild" "1" "-" "mono"

MILD_FILTER="$(tr -d '\n' < "${WORKDIR}/mild.graph")"
STRONG_FILTER="$(tr -d '\n' < "${WORKDIR}/strong.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
EMPTY_FILTER="$(tr -d '\n' < "${WORKDIR}/empty.graph")"
IDENTITY_FILTER="$(tr -d '\n' < "${WORKDIR}/identity.graph")"
MONO_FILTER="$(tr -d '\n' < "${WORKDIR}/mono.graph")"
echo
echo "stereo_widen_mild filter: ${MILD_FILTER}"
echo "stereo_widen_strong filter: ${STRONG_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"
echo "empty-spec filter: '${EMPTY_FILTER}'"
echo "m=1 filter: '${IDENTITY_FILTER}'"
echo "mono filter: '${MONO_FILTER}'"

EXPECTED_MILD='[0:a]extrastereo=m=1.5:c=1[es_out]'
EXPECTED_STRONG='[0:a]extrastereo=m=2.5:c=1[es_out]'

if [[ "${MILD_FILTER}" != "${EXPECTED_MILD}" ]]; then
  echo "E2E FAIL: unexpected stereo_widen_mild graph: ${MILD_FILTER}" >&2
  exit 1
fi
if [[ "${STRONG_FILTER}" != "${EXPECTED_STRONG}" ]]; then
  echo "E2E FAIL: unexpected stereo_widen_strong graph: ${STRONG_FILTER}" >&2
  exit 1
fi
if [[ -n "${REPORT_FILTER}" ]]; then
  echo "E2E FAIL: report_only graph must be empty, got: ${REPORT_FILTER}" >&2
  exit 1
fi
if [[ -n "${EMPTY_FILTER}" ]]; then
  echo "E2E FAIL: empty-spec graph must be empty, got: ${EMPTY_FILTER}" >&2
  exit 1
fi
if [[ -n "${IDENTITY_FILTER}" ]]; then
  echo "E2E FAIL: m=1 graph must be empty, got: ${IDENTITY_FILTER}" >&2
  exit 1
fi
if [[ -n "${MONO_FILTER}" ]]; then
  echo "E2E FAIL: mono graph must be empty, got: ${MONO_FILTER}" >&2
  exit 1
fi
if ! grep -q "report_only_no_filter" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_filter warning" >&2
  exit 1
fi
if ! grep -q "insufficientExtrastereoSpec" "${WORKDIR}/empty.plan.log"; then
  echo "E2E FAIL: empty spec missing insufficientExtrastereoSpec" >&2
  exit 1
fi
if ! grep -q "insufficientExtrastereoSpec" "${WORKDIR}/identity.plan.log"; then
  echo "E2E FAIL: m=1 missing insufficientExtrastereoSpec" >&2
  exit 1
fi
if ! grep -q "unsupportedChannelLayout" "${WORKDIR}/mono.plan.log"; then
  echo "E2E FAIL: mono plan missing unsupportedChannelLayout" >&2
  exit 1
fi
if grep -q "extrastereo" "${WORKDIR}/report.graph" "${WORKDIR}/empty.graph" \
    "${WORKDIR}/identity.graph" "${WORKDIR}/mono.graph"; then
  echo "E2E FAIL: no-op / reject graphs must not contain extrastereo" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/mild.graph" "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: graphs must not emit enable=" >&2
  exit 1
fi
if grep -E -q 'aem_out|rhp_out|hlp_out|mhn_out' "${WORKDIR}/mild.graph" \
    "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: graphs must not reuse aem_out, rhp_out, hlp_out, or mhn_out" >&2
  exit 1
fi
if grep -E -q 'dialoguenhance|stereowiden|crossfeed|bs2b|stereotools|aemphasis|highpass' \
    "${WORKDIR}/mild.graph" "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: graphs must not use a dialoguenhance / stereowiden stand-in" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local src="$2"
  local out="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${src}" \
    -filter_complex "${filter}" -map "[es_out]" \
    -c:a pcm_s16le \
    "${out}"
}

copy_source() {
  local src="$1"
  local out="$2"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${src}" \
    -c:a pcm_s16le \
    "${out}"
}

echo
echo "=== Render stereo_widen_mild and stereo_widen_strong ==="
render_graph "${MILD_FILTER}" "${WORKDIR}/source_stereo.wav" "${WORKDIR}/mild.wav"
render_graph "${STRONG_FILTER}" "${WORKDIR}/source_stereo.wav" "${WORKDIR}/strong.wav"

echo
echo "=== copy_source for report_only / empty spec / m=1 / mono ==="
copy_source "${WORKDIR}/source_stereo.wav" "${WORKDIR}/report.wav"
copy_source "${WORKDIR}/source_stereo.wav" "${WORKDIR}/empty.wav"
copy_source "${WORKDIR}/source_stereo.wav" "${WORKDIR}/identity.wav"
copy_source "${WORKDIR}/source_mono.wav" "${WORKDIR}/mono.wav"

probe_wav() {
  local path="$1"
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,duration_ts \
    -of default=nw=1 "${path}"
}

echo
echo "source probe:"; probe_wav "${WORKDIR}/source_stereo.wav"
echo "mild probe:"; probe_wav "${WORKDIR}/mild.wav"
echo "strong probe:"; probe_wav "${WORKDIR}/strong.wav"
echo "report probe:"; probe_wav "${WORKDIR}/report.wav"
echo "mono out probe:"; probe_wav "${WORKDIR}/mono.wav"

python3 - "${WORKDIR}" << 'PYASSERT'
import array
import hashlib
import math
import sys
import wave

workdir = sys.argv[1]

EXPECTED_SOURCE_SHA = "e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187"
EXPECTED_MILD_SHA = "2b5e917e8d139185ba5cd77c09a999139da634f76c4880dd255090406ecdc5aa"
EXPECTED_STRONG_SHA = "174966a9eae8bd4a3b62f380577e9cd6808df2fbb3c5ef658d7f6e7343732ea3"
EXPECTED_MID_RMS = 514.322381
EXPECTED_SIDE_SRC = 514.322391
EXPECTED_SIDE_MILD = 771.515952
EXPECTED_SIDE_STRONG = 1285.773708
EXPECTED_PEAK_SRC = -30.060426
EXPECTED_PEAK_MILD = -27.548999
EXPECTED_PEAK_STRONG = -23.342636
EXPECTED_PEAK_MILD_DELTA = 2.511427
EXPECTED_PEAK_STRONG_DELTA = 6.717790


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def read_wav(path):
    with wave.open(path, "rb") as handle:
        channels = handle.getnchannels()
        rate = handle.getframerate()
        sample_count = handle.getnframes()
        width = handle.getsampwidth()
        raw = handle.readframes(sample_count)
    if width != 2:
        print(f"E2E FAIL: {path} is not pcm_s16le (width={width})", file=sys.stderr)
        sys.exit(1)
    samples = array.array("h")
    samples.frombytes(raw)
    return channels, rate, sample_count, samples, raw


def peak_db_ch1(samples, channels):
    if channels == 1:
        peak = max(abs(sample) for sample in samples)
    else:
        peak = max(abs(samples[i]) for i in range(0, len(samples), channels))
    if peak == 0:
        return float("-inf")
    return 20.0 * math.log10(peak / 32767.0)


def mid_side_rms(samples, channels):
    if channels != 2:
        return None, None
    left = samples[0::2]
    right = samples[1::2]
    mid_sum = 0.0
    side_sum = 0.0
    count = len(left)
    for left_s, right_s in zip(left, right):
        mid = (left_s + right_s) / 2.0
        side = (left_s - right_s) / 2.0
        mid_sum += mid * mid
        side_sum += side * side
    return math.sqrt(mid_sum / count), math.sqrt(side_sum / count)


def assert_layout(label, channels, rate, sample_count, expected_channels=2):
    if channels != expected_channels or rate != 48000 or sample_count != 144000:
        print(
            f"E2E FAIL: {label} layout {channels} ch / {rate} Hz / "
            f"{sample_count} samples, expected {expected_channels} ch / "
            "48000 / 144000 (0-sample duration error)",
            file=sys.stderr,
        )
        sys.exit(1)
    duration = sample_count / rate
    if abs(duration - 3.0) > 1e-12:
        print(
            f"E2E FAIL: {label} duration {duration:.6f} s, expected 3.000000 s",
            file=sys.stderr,
        )
        sys.exit(1)


def almost(label, actual, expected, digits=6):
    rounded = round(actual, digits)
    if rounded != expected:
        print(
            f"E2E FAIL: {label} measured {actual:.9f} (rounded {rounded}), "
            f"expected {expected}",
            file=sys.stderr,
        )
        sys.exit(1)


src_ch, src_rate, src_n, src_samples, src_raw = read_wav(f"{workdir}/source_stereo.wav")
assert_layout("source", src_ch, src_rate, src_n)
src_sha = sha256_file(f"{workdir}/source_stereo.wav")
if src_sha != EXPECTED_SOURCE_SHA:
    print(f"E2E FAIL: source SHA {src_sha}", file=sys.stderr)
    sys.exit(1)
src_mid, src_side = mid_side_rms(src_samples, src_ch)
src_peak = peak_db_ch1(src_samples, src_ch)
almost("source mid RMS", src_mid, EXPECTED_MID_RMS)
almost("source side RMS", src_side, EXPECTED_SIDE_SRC)
almost("source ch1 peak dB", src_peak, EXPECTED_PEAK_SRC)
print(
    f"source: 2 ch / {src_rate} / {src_n} / 3.000000 s "
    f"mid_rms={src_mid:.6f} side_rms={src_side:.6f} "
    f"peak_ch1={src_peak:.6f} dB sha={src_sha}"
)

mild_ch, mild_rate, mild_n, mild_samples, mild_raw = read_wav(f"{workdir}/mild.wav")
assert_layout("mild", mild_ch, mild_rate, mild_n)
mild_sha = sha256_file(f"{workdir}/mild.wav")
if mild_sha != EXPECTED_MILD_SHA:
    print(f"E2E FAIL: mild SHA {mild_sha}", file=sys.stderr)
    sys.exit(1)
if mild_raw == src_raw:
    print("E2E FAIL: mild PCM is bit-identical to source (must change PCM)", file=sys.stderr)
    sys.exit(1)
mild_mid, mild_side = mid_side_rms(mild_samples, mild_ch)
mild_peak = peak_db_ch1(mild_samples, mild_ch)
almost("mild mid RMS", mild_mid, EXPECTED_MID_RMS)
almost("mild side RMS", mild_side, EXPECTED_SIDE_MILD)
almost("mild ch1 peak dB", mild_peak, EXPECTED_PEAK_MILD)
mild_delta = mild_peak - src_peak
almost("mild peak rise dB", mild_delta, EXPECTED_PEAK_MILD_DELTA)
print(
    f"mild: 2 ch / {mild_rate} / {mild_n} / 3.000000 s "
    f"mid_rms={mild_mid:.6f} side_rms={mild_side:.6f} "
    f"(×{mild_side / src_side:.6f}) peak_ch1={mild_peak:.6f} dB "
    f"(up {mild_delta:.6f} dB) sha={mild_sha}"
)

strong_ch, strong_rate, strong_n, strong_samples, strong_raw = read_wav(
    f"{workdir}/strong.wav"
)
assert_layout("strong", strong_ch, strong_rate, strong_n)
strong_sha = sha256_file(f"{workdir}/strong.wav")
if strong_sha != EXPECTED_STRONG_SHA:
    print(f"E2E FAIL: strong SHA {strong_sha}", file=sys.stderr)
    sys.exit(1)
if strong_raw == src_raw:
    print("E2E FAIL: strong PCM is bit-identical to source (must change PCM)", file=sys.stderr)
    sys.exit(1)
strong_mid, strong_side = mid_side_rms(strong_samples, strong_ch)
strong_peak = peak_db_ch1(strong_samples, strong_ch)
almost("strong mid RMS", strong_mid, EXPECTED_MID_RMS)
almost("strong side RMS", strong_side, EXPECTED_SIDE_STRONG)
almost("strong ch1 peak dB", strong_peak, EXPECTED_PEAK_STRONG)
strong_delta = strong_peak - src_peak
almost("strong peak rise dB", strong_delta, EXPECTED_PEAK_STRONG_DELTA)
print(
    f"strong: 2 ch / {strong_rate} / {strong_n} / 3.000000 s "
    f"mid_rms={strong_mid:.6f} side_rms={strong_side:.6f} "
    f"(×{strong_side / src_side:.6f}) peak_ch1={strong_peak:.6f} dB "
    f"(up {strong_delta:.6f} dB) sha={strong_sha}"
)

for label in ("report", "empty", "identity"):
    ch, rate, n, samples, raw = read_wav(f"{workdir}/{label}.wav")
    assert_layout(label, ch, rate, n)
    if raw != src_raw or sha256_file(f"{workdir}/{label}.wav") != EXPECTED_SOURCE_SHA:
        print(
            f"E2E FAIL: {label} is not copy_source / not bit-identical to the stereo source",
            file=sys.stderr,
        )
        sys.exit(1)
    print(f"{label}: copy_source PCM bit-identical to source_stereo")

mono_src_ch, mono_src_rate, mono_src_n, _, mono_src_raw = read_wav(
    f"{workdir}/source_mono.wav"
)
assert_layout("source_mono", mono_src_ch, mono_src_rate, mono_src_n, expected_channels=1)
mono_ch, mono_rate, mono_n, _, mono_raw = read_wav(f"{workdir}/mono.wav")
assert_layout("mono_out", mono_ch, mono_rate, mono_n, expected_channels=1)
if mono_raw != mono_src_raw:
    print("E2E FAIL: mono copy_source is not bit-identical (layout must stay 1 ch)", file=sys.stderr)
    sys.exit(1)
print("mono: copy_source stayed 1 ch / 48000 / 144000 / 3.000000 s")

print(
    "summary: mild/strong preserve 48000 Hz / 2 ch / 144000 samples "
    f"(0-sample duration error); mid RMS {src_mid:.6f} held; "
    f"side RMS {src_side:.6f} → mild {mild_side:.6f} → strong {strong_side:.6f}; "
    f"peak {src_peak:.6f} → mild {mild_peak:.6f} (up {mild_delta:.6f}) "
    f"→ strong {strong_peak:.6f} (up {strong_delta:.6f}) dB"
)
print(
    f"MEASURED mid_rms={src_mid:.6f} "
    f"side_src={src_side:.6f} side_mild={mild_side:.6f} side_strong={strong_side:.6f} "
    f"peak_src={src_peak:.6f} peak_mild={mild_peak:.6f} peak_strong={strong_peak:.6f} "
    f"peak_mild_up={mild_delta:.6f} peak_strong_up={strong_delta:.6f} "
    f"samples={mild_n} rate={mild_rate} channels={mild_ch} "
    f"source_sha={src_sha} mild_sha={mild_sha} strong_sha={strong_sha}"
)
PYASSERT

echo
echo "E2E OK"
