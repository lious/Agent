#!/usr/bin/env bash
# Synthesize a 3.000 s / 48 kHz s16le stereo bed (left 440 Hz /
# right 880 Hz, each at −12 dB on the default lavfi sine) and run
# the Phase 34.04 standalone dynaudnorm planner. Compile
# dynaudnorm_mild, dynaudnorm_strong, and report_only in Dart;
# run the real FFmpeg 7.1.5 graphs; and assert that:
#   * Source WAV SHA (including header) is the locked
#     e463e111…145d7187 value and peak is −30.060426 dB.
#   * After apply, layout / sample rate / duration / sample count
#     stay 2 ch / 48000 / 3.000000 s / 144000 samples (0-sample
#     duration error).
#   * mild peak −30.060426 → −10.062115 dB (up about 19.998 dB,
#     i.e. maxgain=10); RMS −33.0737 → −13.4549 dB; WAV SHA
#     98dc3285…5bc06c.
#   * strong peak → −0.651262 dB; RMS → −4.0578 dB; WAV SHA
#     31004959…8df041.
#   * report_only / empty spec copy the source (bit-identical).
#   * Graphs are the locked short-window dynaudnorm=framelen=100:
#     gausssize=3:… forms. A bare dynaudnorm or the default
#     framelen=500:gausssize=31 window is a hard failure on this
#     3 s board (that default is bit-identical identity here).
#     loudnorm or alimiter stand-ins are also hard failures.
#
# Locked dynaudnorm syntax on this machine's FFmpeg 7.1.5 (probed
# with `ffmpeg -h filter=dynaudnorm`):
#   * framelen <int> 10–8000, default 500 — always written.
#   * gausssize <int> 3–301 (odd), default 31 — always written.
#   * peak <double> 0–1, default 0.95 — always written.
#   * maxgain <double> 1–100, default 10 — always written.
#   * targetrms, coupling, correctdc, altboundary, compress,
#     threshold — always written with long names, booleans as 1/0.
#   * channels / overlap / curve and timeline enable exist but
#     are never emitted.
#   * Compiled graphs always use the long names in that key
#     order, with integer values and no trailing .0:
#     [0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]
#     [0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]
#   * dynaudnorm does not change duration, sample rate, or
#     (legal mono / stereo) channel count.
# Compare raw PCM or the documented encoder WAV SHA; do not use a
# lossy codec round-trip SHA as a pass condition. Do not use an
# s16 round-trip to claim equivalence with loudnorm.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P34_DYNAUDNORM_E2E_DIR:-/tmp/studio_p34_dynaudnorm}"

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

DYNAUDNORM_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=dynaudnorm 2>&1 || true)"
if ! grep -qi "dynaudnorm" <<<"${DYNAUDNORM_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=dynaudnorm did not describe dynaudnorm" >&2
  exit 1
fi
for key in framelen gausssize peak maxgain targetrms coupling correctdc altboundary compress threshold; do
  if ! grep -E -q "^[[:space:]]+${key}[[:space:]]+" <<<"${DYNAUDNORM_HELP}"; then
    echo "E2E FAIL: ffmpeg -h filter=dynaudnorm did not describe ${key}" >&2
    exit 1
  fi
done
if ! grep -q "default 500" <<<"${DYNAUDNORM_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=dynaudnorm did not document default framelen=500" >&2
  exit 1
fi
if ! grep -q "default 31" <<<"${DYNAUDNORM_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=dynaudnorm did not document default gausssize=31" >&2
  exit 1
fi
if ! grep -qiE "enable" <<<"${DYNAUDNORM_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=dynaudnorm did not document timeline enable" >&2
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

cat > "${WORKDIR}/compile_dynaudnorm.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_dynaudnorm.dart <presetId-or-dash> <durationSec> '
    '<channelCount> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetToken = args[0];
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final jsonPath = args[3];
  final graphPath = args[4];

  DynaudnormPresetId? presetId;
  if (presetToken != '-') {
    presetId = DynaudnormPresetId.fromId(presetToken);
  }

  const planner = DynaudnormPlanner();
  final plan = planner.plan(
    input: DynaudnormInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
    ),
    presetId: presetId,
  );
  if (presetId != null &&
      !presetId.reportsOnly &&
      (channelCount == 1 || channelCount == 2) &&
      !plan.hasError &&
      plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: apply preset did not produce a dynaudnorm graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: graph emits enable=');
    exit(1);
  }
  for (final forbidden in [
    'loudnorm',
    'alimiter',
    'asoftclip',
    'speechnorm',
    'silenceremove',
    'extrastereo',
    'aemphasis',
    'stereowiden',
    'channels=',
    'overlap=',
    'curve=',
    'es_out',
    'aem_out',
    'mhn_out',
    'rhp_out',
    'hlp_out',
    'outdoor_wind_rumble',
    'stereo_widen_mild',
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
  if (plan.filterGraph.contains('dynaudnorm') &&
      !plan.filterGraph.contains('dynaudnorm=framelen=')) {
    stderr.writeln('E2E FAIL: graph emits a bare dynaudnorm (not a no-op)');
    exit(1);
  }
  if (plan.filterGraph.contains('framelen=500') ||
      plan.filterGraph.contains('gausssize=31')) {
    stderr.writeln(
      'E2E FAIL: 3 s board must not use the default framelen=500:gausssize=31 window',
    );
    exit(1);
  }
  if ((plan.isReportOnly || plan.hasError) &&
      plan.filterGraph.contains('dynaudnorm')) {
    stderr.writeln('E2E FAIL: report_only / error graph must not contain dynaudnorm');
    exit(1);
  }
  if (plan.outputLabel != 'dn_out') {
    stderr.writeln('E2E FAIL: output pad must be dn_out, got ${plan.outputLabel}');
    exit(1);
  }
  if (plan.expectedOutputSampleRateHz != 48000) {
    stderr.writeln(
      'E2E FAIL: planner must not change sample rate, got ${plan.expectedOutputSampleRateHz}',
    );
    exit(1);
  }
  if (plan.expectedOutputChannelCount != channelCount) {
    stderr.writeln(
      'E2E FAIL: planner must not change channel count, got ${plan.expectedOutputChannelCount}',
    );
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesDynaudnorm=${plan.appliesDynaudnorm}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('expectedOutputSampleRateHz=${plan.expectedOutputSampleRateHz}');
  stdout.writeln('expectedOutputChannelCount=${plan.expectedOutputChannelCount}');
  stdout.writeln('appliedFramelen=${plan.appliedFramelen}');
  stdout.writeln('appliedGausssize=${plan.appliedGausssize}');
  stdout.writeln('appliedPeak=${plan.appliedPeak}');
  stdout.writeln('appliedMaxgain=${plan.appliedMaxgain}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesDynaudnorm=${plan.usesDynaudnorm}');
  stdout.writeln('outputLabel=${plan.outputLabel}');
  stdout.writeln('channelCount=${plan.input.channelCount}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
  stdout.writeln('warnings=${plan.warnings.map((w) => w.code).join(",")}');
}
DART

plan_case() {
  local preset="$1"
  local channels="$2"
  local label="$3"
  echo
  echo "=== Plan preset=${preset} ch=${channels} (${label}) ==="
  (cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
    "${WORKDIR}/compile_dynaudnorm.dart" \
    "${preset}" "3.0" "${channels}" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "dynaudnorm_mild" "2" "mild"
plan_case "dynaudnorm_strong" "2" "strong"
plan_case "report_only" "2" "report"
plan_case "-" "2" "empty"

MILD_FILTER="$(tr -d '\n' < "${WORKDIR}/mild.graph")"
STRONG_FILTER="$(tr -d '\n' < "${WORKDIR}/strong.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
EMPTY_FILTER="$(tr -d '\n' < "${WORKDIR}/empty.graph")"
echo
echo "dynaudnorm_mild filter: ${MILD_FILTER}"
echo "dynaudnorm_strong filter: ${STRONG_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"
echo "empty-spec filter: '${EMPTY_FILTER}'"

EXPECTED_MILD='[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]'
EXPECTED_STRONG='[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]'

if [[ "${MILD_FILTER}" != "${EXPECTED_MILD}" ]]; then
  echo "E2E FAIL: unexpected dynaudnorm_mild graph: ${MILD_FILTER}" >&2
  exit 1
fi
if [[ "${STRONG_FILTER}" != "${EXPECTED_STRONG}" ]]; then
  echo "E2E FAIL: unexpected dynaudnorm_strong graph: ${STRONG_FILTER}" >&2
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
if ! grep -q "report_only_no_filter" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_filter warning" >&2
  exit 1
fi
if ! grep -q "insufficientDynaudnormSpec" "${WORKDIR}/empty.plan.log"; then
  echo "E2E FAIL: empty spec missing insufficientDynaudnormSpec" >&2
  exit 1
fi
if grep -q "dynaudnorm" "${WORKDIR}/report.graph" "${WORKDIR}/empty.graph"; then
  echo "E2E FAIL: no-op / reject graphs must not contain dynaudnorm" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/mild.graph" "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: graphs must not emit enable=" >&2
  exit 1
fi
if grep -E -q 'es_out|aem_out|rhp_out|hlp_out|mhn_out' "${WORKDIR}/mild.graph" \
    "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: graphs must not reuse es_out, aem_out, rhp_out, hlp_out, or mhn_out" >&2
  exit 1
fi
if grep -E -q 'loudnorm|alimiter|asoftclip|speechnorm|silenceremove|extrastereo|aemphasis' \
    "${WORKDIR}/mild.graph" "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: graphs must not use a loudnorm / alimiter stand-in" >&2
  exit 1
fi
if grep -E -q 'framelen=500|gausssize=31' "${WORKDIR}/mild.graph" \
    "${WORKDIR}/strong.graph"; then
  echo "E2E FAIL: 3 s apply graphs must use the locked short window, not 500/31" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local src="$2"
  local out="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${src}" \
    -filter_complex "${filter}" -map "[dn_out]" \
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
echo "=== Render dynaudnorm_mild and dynaudnorm_strong ==="
render_graph "${MILD_FILTER}" "${WORKDIR}/source_stereo.wav" "${WORKDIR}/mild.wav"
render_graph "${STRONG_FILTER}" "${WORKDIR}/source_stereo.wav" "${WORKDIR}/strong.wav"

echo
echo "=== copy_source for report_only / empty spec ==="
copy_source "${WORKDIR}/source_stereo.wav" "${WORKDIR}/report.wav"
copy_source "${WORKDIR}/source_stereo.wav" "${WORKDIR}/empty.wav"

# Negative control: a one-shot loudnorm on a scratch file must not
# be the pass path and must not rewrite the source. On this binary
# it raises 48 kHz to 192000.
echo
echo "=== Negative control: one-shot loudnorm raises 48 kHz to 192000 ==="
SOURCE_SHA_BEFORE="$(sha256sum "${WORKDIR}/source_stereo.wav" | awk '{print $1}')"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source_stereo.wav" \
  -af "loudnorm=I=-16:LRA=11:TP=-1.5" \
  -c:a pcm_s16le \
  "${WORKDIR}/loudnorm_control.wav"
LOUDNORM_RATE="$("${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate -of csv=p=0 \
  "${WORKDIR}/loudnorm_control.wav")"
echo "loudnorm control sample_rate=${LOUDNORM_RATE}"
if [[ "${LOUDNORM_RATE}" != "192000" ]]; then
  echo "E2E FAIL: expected one-shot loudnorm to raise rate to 192000, got ${LOUDNORM_RATE}" >&2
  exit 1
fi
SOURCE_SHA_AFTER="$(sha256sum "${WORKDIR}/source_stereo.wav" | awk '{print $1}')"
if [[ "${SOURCE_SHA_BEFORE}" != "${SOURCE_SHA_AFTER}" ]] || \
   [[ "${SOURCE_SHA_AFTER}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: loudnorm control rewrote the source board" >&2
  exit 1
fi
# The pass-path graphs must not be this loudnorm filter.
if [[ "${MILD_FILTER}" == *loudnorm* ]] || [[ "${STRONG_FILTER}" == *loudnorm* ]]; then
  echo "E2E FAIL: planner output must not be loudnorm" >&2
  exit 1
fi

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

python3 - "${WORKDIR}" << 'PYASSERT'
import array
import hashlib
import math
import sys
import wave

workdir = sys.argv[1]

EXPECTED_SOURCE_SHA = "e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187"
EXPECTED_MILD_SHA = "98dc328526db78991a1292f0f1ac7a3b538e03afb12340e252c882d6e35bc06c"
EXPECTED_STRONG_SHA = "310049598ccbf85ce5616072b008589df229529c7591cb90bbadf167df8df041"
EXPECTED_PEAK_SRC = -30.060426
EXPECTED_PEAK_MILD = -10.062115
EXPECTED_PEAK_STRONG = -0.651262
EXPECTED_RMS_SRC = -33.0737
EXPECTED_RMS_MILD = -13.4549
EXPECTED_RMS_STRONG = -4.0578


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


def peak_db(samples):
    peak = max(abs(sample) for sample in samples)
    if peak == 0:
        return float("-inf")
    return 20.0 * math.log10(peak / 32767.0)


def rms_db(samples):
    if not samples:
        return float("-inf")
    acc = 0.0
    for sample in samples:
        acc += float(sample) * float(sample)
    rms = math.sqrt(acc / len(samples))
    if rms == 0:
        return float("-inf")
    return 20.0 * math.log10(rms / 32767.0)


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


def almost(label, actual, expected, digits):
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
src_peak = peak_db(src_samples)
src_rms = rms_db(src_samples)
almost("source peak dB", src_peak, EXPECTED_PEAK_SRC, 6)
almost("source RMS dB", src_rms, EXPECTED_RMS_SRC, 4)
print(
    f"source: 2 ch / {src_rate} / {src_n} / 3.000000 s "
    f"peak={src_peak:.6f} dB rms={src_rms:.4f} dB sha={src_sha}"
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
mild_peak = peak_db(mild_samples)
mild_rms = rms_db(mild_samples)
almost("mild peak dB", mild_peak, EXPECTED_PEAK_MILD, 6)
almost("mild RMS dB", mild_rms, EXPECTED_RMS_MILD, 4)
mild_delta = mild_peak - src_peak
print(
    f"mild: 2 ch / {mild_rate} / {mild_n} / 3.000000 s "
    f"peak={mild_peak:.6f} dB (up {mild_delta:.6f} dB) "
    f"rms={mild_rms:.4f} dB sha={mild_sha}"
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
strong_peak = peak_db(strong_samples)
strong_rms = rms_db(strong_samples)
almost("strong peak dB", strong_peak, EXPECTED_PEAK_STRONG, 6)
almost("strong RMS dB", strong_rms, EXPECTED_RMS_STRONG, 4)
print(
    f"strong: 2 ch / {strong_rate} / {strong_n} / 3.000000 s "
    f"peak={strong_peak:.6f} dB rms={strong_rms:.4f} dB sha={strong_sha}"
)

for label in ("report", "empty"):
    ch, rate, n, samples, raw = read_wav(f"{workdir}/{label}.wav")
    assert_layout(label, ch, rate, n)
    if raw != src_raw or sha256_file(f"{workdir}/{label}.wav") != EXPECTED_SOURCE_SHA:
        print(
            f"E2E FAIL: {label} is not copy_source / not bit-identical to the stereo source",
            file=sys.stderr,
        )
        sys.exit(1)
    print(f"{label}: copy_source PCM bit-identical to source_stereo")

print(
    "summary: mild/strong preserve 48000 Hz / 2 ch / 144000 samples "
    f"(0-sample duration error); peak {src_peak:.6f} → mild {mild_peak:.6f} "
    f"(up {mild_delta:.6f}) → strong {strong_peak:.6f} dB; "
    f"RMS {src_rms:.4f} → mild {mild_rms:.4f} → strong {strong_rms:.4f} dB"
)
print(
    f"MEASURED peak_src={src_peak:.6f} peak_mild={mild_peak:.6f} "
    f"peak_strong={strong_peak:.6f} peak_mild_up={mild_delta:.6f} "
    f"rms_src={src_rms:.4f} rms_mild={mild_rms:.4f} rms_strong={strong_rms:.4f} "
    f"samples={mild_n} rate={mild_rate} channels={mild_ch} "
    f"source_sha={src_sha} mild_sha={mild_sha} strong_sha={strong_sha}"
)
PYASSERT

echo
echo "E2E OK"
