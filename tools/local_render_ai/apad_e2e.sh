#!/usr/bin/env bash
# Synthesize a 3.000 s / 48 kHz s16le stereo bed (left 440 Hz /
# right 880 Hz, each at −12 dB on the default lavfi sine) and run
# the Phase 35.04 standalone program-silence-pad planner. Compile
# apad_1s, apad_whole_4s, and report_only in Dart; run the real
# FFmpeg 7.1.5 graphs; and assert that:
#   * Source WAV SHA (including header) is the locked
#     e463e111…145d7187 value.
#   * After apad_1s and apad_whole_4s (equivalent on this 3 s
#     source): still 2 ch / 48000 Hz, 4.000000 s / 192000 samples,
#     WAV SHA 90e5e68e…a1e1dd; first 144000 samples bit-identical
#     to the source; last 48000 samples all zero.
#   * report_only / empty spec / pad_dur=0 copy the source
#     (bit-identical, empty graph).
#   * Graphs are the locked apad=pad_dur=1 / apad=whole_dur=4
#     forms. A bare apad is a hard failure (pads forever until an
#     outer -t). loudnorm / dynaudnorm / alimiter / atrim /
#     pad_len stand-ins are also hard failures.
#
# Locked apad syntax on this machine's FFmpeg 7.1.5 (probed with
# `ffmpeg -h filter=apad`):
#   * packet_size <int> default 4096 — never emitted.
#   * pad_len / whole_len <int64> — never emitted by locked graphs
#     (prefer time-based pad_dur / whole_dur).
#   * pad_dur <duration> — written alone for apad_1s.
#   * whole_dur <duration> — written alone for apad_whole_4s.
#   * Timeline enable is supported but never emitted.
#   * Compiled graphs:
#     [0:a]apad=pad_dur=1[ap_out]
#     [0:a]apad=whole_dur=4[ap_out]
# Compare raw PCM or the documented encoder WAV SHA; do not use a
# lossy codec round-trip SHA as a pass condition.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P35_APAD_E2E_DIR:-/tmp/studio-p35-apad}"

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

APAD_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=apad 2>&1 || true)"
if ! grep -qi "Pad audio with silence" <<<"${APAD_HELP}" && \
   ! grep -qi "apad" <<<"${APAD_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=apad did not describe apad" >&2
  exit 1
fi
for key in packet_size pad_len whole_len pad_dur whole_dur; do
  if ! grep -E -q "^[[:space:]]+${key}[[:space:]]+" <<<"${APAD_HELP}"; then
    echo "E2E FAIL: ffmpeg -h filter=apad did not describe ${key}" >&2
    exit 1
  fi
done
if ! grep -qiE "enable" <<<"${APAD_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=apad did not document timeline enable" >&2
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

cat > "${WORKDIR}/compile_apad.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/src/apad/apad_units.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_apad.dart <presetId-or-dash> <durationSec> '
    '<channelCount> <padDur-or-dash> <wholeDur-or-dash> '
    '<plan.json> <graph.txt>',
  );
}

double? parseOptional(String token) {
  if (token == '-' || token.isEmpty) return null;
  return double.parse(token);
}

void main(List<String> args) {
  if (args.length != 7) {
    usage();
    exit(2);
  }
  final presetToken = args[0];
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final padDur = parseOptional(args[3]);
  final wholeDur = parseOptional(args[4]);
  final jsonPath = args[5];
  final graphPath = args[6];

  final input = ApadInput(
    durationSec: durationSec,
    sampleRateHz: 48000,
    channelCount: channelCount,
    padDur: padDur,
    wholeDur: wholeDur,
  );
  const planner = ApadPlanner();
  final ApadPlan plan;
  if (presetToken == '-' || presetToken.isEmpty) {
    plan = planner.plan(input: input);
  } else {
    plan = planner.plan(
      input: input,
      presetId: ApadPresetId.fromId(presetToken),
    );
  }

  for (final forbidden in const [
    'loudnorm',
    'dynaudnorm',
    'alimiter',
    'atrim',
    'enable=',
    'pad_len=',
    'whole_len=',
    'packet_size=',
    'dn_out',
    'es_out',
    'outdoor_wind_rumble',
    'dynaudnorm_mild',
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
  if (emitsBareApad(plan.filterGraph) ||
      emitsForbiddenApadKeys(plan.filterGraph)) {
    stderr.writeln('E2E FAIL: graph emits bare/forbidden apad keys');
    exit(1);
  }
  if ((plan.isReportOnly || plan.hasError) &&
      plan.filterGraph.contains('apad')) {
    stderr.writeln('E2E FAIL: report_only / error graph must not contain apad');
    exit(1);
  }
  if (plan.outputLabel != 'ap_out') {
    stderr.writeln('E2E FAIL: output pad must be ap_out, got ${plan.outputLabel}');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesApad=${plan.appliesApad}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('requestedPadDur=${plan.requestedPadDur}');
  stdout.writeln('appliedPadDur=${plan.appliedPadDur}');
  stdout.writeln('requestedWholeDur=${plan.requestedWholeDur}');
  stdout.writeln('appliedWholeDur=${plan.appliedWholeDur}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesApad=${plan.usesApad}');
  stdout.writeln('outputLabel=${plan.outputLabel}');
  stdout.writeln('channelCount=${plan.input.channelCount}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
  stdout.writeln('warnings=${plan.warnings.map((w) => w.code).join(",")}');
}
DART

plan_case() {
  local preset="$1"
  local channels="$2"
  local padtoken="$3"
  local wholetoken="$4"
  local label="$5"
  echo
  echo "=== Plan preset=${preset} ch=${channels} pad=${padtoken} whole=${wholetoken} (${label}) ==="
  (cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
    "${WORKDIR}/compile_apad.dart" \
    "${preset}" "3.0" "${channels}" "${padtoken}" "${wholetoken}" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "apad_1s" "2" "-" "-" "pad1s"
plan_case "apad_whole_4s" "2" "-" "-" "whole4s"
plan_case "report_only" "2" "-" "-" "report"
plan_case "-" "2" "-" "-" "empty"
plan_case "-" "2" "0" "-" "identity"
plan_case "apad_1s" "1" "-" "-" "mono"

PAD_FILTER="$(tr -d '\n' < "${WORKDIR}/pad1s.graph")"
WHOLE_FILTER="$(tr -d '\n' < "${WORKDIR}/whole4s.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
EMPTY_FILTER="$(tr -d '\n' < "${WORKDIR}/empty.graph")"
IDENTITY_FILTER="$(tr -d '\n' < "${WORKDIR}/identity.graph")"
MONO_FILTER="$(tr -d '\n' < "${WORKDIR}/mono.graph")"
echo
echo "apad_1s filter: ${PAD_FILTER}"
echo "apad_whole_4s filter: ${WHOLE_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"
echo "empty-spec filter: '${EMPTY_FILTER}'"
echo "pad_dur=0 filter: '${IDENTITY_FILTER}'"
echo "mono filter: '${MONO_FILTER}'"

EXPECTED_PAD='[0:a]apad=pad_dur=1[ap_out]'
EXPECTED_WHOLE='[0:a]apad=whole_dur=4[ap_out]'
EXPECTED_MONO='[0:a]apad=pad_dur=1[ap_out]'

if [[ "${PAD_FILTER}" != "${EXPECTED_PAD}" ]]; then
  echo "E2E FAIL: unexpected apad_1s graph: ${PAD_FILTER}" >&2
  exit 1
fi
if [[ "${WHOLE_FILTER}" != "${EXPECTED_WHOLE}" ]]; then
  echo "E2E FAIL: unexpected apad_whole_4s graph: ${WHOLE_FILTER}" >&2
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
  echo "E2E FAIL: pad_dur=0 graph must be empty, got: ${IDENTITY_FILTER}" >&2
  exit 1
fi
if [[ "${MONO_FILTER}" != "${EXPECTED_MONO}" ]]; then
  echo "E2E FAIL: unexpected mono graph: ${MONO_FILTER}" >&2
  exit 1
fi

render_apply() {
  local label="$1"
  local graph="$2"
  echo
  echo "Rendering ${label} with -filter_complex ${graph}"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/source_stereo.wav" \
    -filter_complex "${graph}" \
    -map "[ap_out]" -c:a pcm_s16le \
    "${WORKDIR}/${label}.wav"
}

render_copy() {
  local label="$1"
  echo
  echo "Copy-source ${label}"
  cp "${WORKDIR}/source_stereo.wav" "${WORKDIR}/${label}.wav"
}

render_apply "pad1s" "${PAD_FILTER}"
render_apply "whole4s" "${WHOLE_FILTER}"
render_copy "report"
render_copy "empty"
render_copy "identity"

python3 - "${WORKDIR}" << 'PYASSERT'
import array
import hashlib
import sys
import wave

workdir = sys.argv[1]

EXPECTED_SOURCE_SHA = "e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187"
EXPECTED_APAD_SHA = "90e5e68e92e18cb1a144386ca727d91fee0e73ef73c942acdfce7df37fa1e1dd"
SRC_SAMPLES = 144000
OUT_SAMPLES = 192000
TAIL_ZEROS = 48000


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


def assert_source_layout(label, channels, rate, sample_count):
    if channels != 2 or rate != 48000 or sample_count != SRC_SAMPLES:
        print(
            f"E2E FAIL: {label} layout {channels} ch / {rate} Hz / "
            f"{sample_count} samples, expected 2 ch / 48000 / {SRC_SAMPLES}",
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


def assert_padded_layout(label, channels, rate, sample_count):
    if channels != 2 or rate != 48000 or sample_count != OUT_SAMPLES:
        print(
            f"E2E FAIL: {label} layout {channels} ch / {rate} Hz / "
            f"{sample_count} samples, expected 2 ch / 48000 / {OUT_SAMPLES}",
            file=sys.stderr,
        )
        sys.exit(1)
    duration = sample_count / rate
    if abs(duration - 4.0) > 1e-12:
        print(
            f"E2E FAIL: {label} duration {duration:.6f} s, expected 4.000000 s",
            file=sys.stderr,
        )
        sys.exit(1)


src_ch, src_rate, src_n, src_samples, src_raw = read_wav(f"{workdir}/source_stereo.wav")
assert_source_layout("source", src_ch, src_rate, src_n)
src_sha = sha256_file(f"{workdir}/source_stereo.wav")
if src_sha != EXPECTED_SOURCE_SHA:
    print(f"E2E FAIL: source SHA {src_sha}", file=sys.stderr)
    sys.exit(1)
print(
    f"source: 2 ch / {src_rate} / {src_n} / 3.000000 s sha={src_sha}"
)

for label in ("pad1s", "whole4s"):
    ch, rate, n, samples, raw = read_wav(f"{workdir}/{label}.wav")
    assert_padded_layout(label, ch, rate, n)
    sha = sha256_file(f"{workdir}/{label}.wav")
    if sha != EXPECTED_APAD_SHA:
        print(f"E2E FAIL: {label} SHA {sha}, expected {EXPECTED_APAD_SHA}", file=sys.stderr)
        sys.exit(1)
    # interleaved s16: head frames bit-identical to source
    head = samples[: SRC_SAMPLES * ch]
    if head.tobytes() != src_samples.tobytes():
        print(f"E2E FAIL: {label} head {SRC_SAMPLES} frames not bit-identical to source", file=sys.stderr)
        sys.exit(1)
    tail = samples[SRC_SAMPLES * ch :]
    if len(tail) != TAIL_ZEROS * ch:
        print(
            f"E2E FAIL: {label} tail length {len(tail)}, expected {TAIL_ZEROS * ch}",
            file=sys.stderr,
        )
        sys.exit(1)
    if any(sample != 0 for sample in tail):
        nonzero = sum(1 for sample in tail if sample != 0)
        print(f"E2E FAIL: {label} tail has {nonzero} non-zero samples", file=sys.stderr)
        sys.exit(1)
    print(
        f"{label}: 2 ch / {rate} / {n} / 4.000000 s "
        f"head_identical=yes tail_zero_frames={TAIL_ZEROS} sha={sha}"
    )

for label in ("report", "empty", "identity"):
    ch, rate, n, samples, raw = read_wav(f"{workdir}/{label}.wav")
    assert_source_layout(label, ch, rate, n)
    sha = sha256_file(f"{workdir}/{label}.wav")
    if sha != EXPECTED_SOURCE_SHA:
        print(f"E2E FAIL: {label} SHA {sha}, expected source SHA", file=sys.stderr)
        sys.exit(1)
    if raw != src_raw:
        print(f"E2E FAIL: {label} PCM not bit-identical to source", file=sys.stderr)
        sys.exit(1)
    print(f"{label}: copy_source bit-identical sha={sha}")

print(
    f"MEASURED duration_out=4.000000 samples_out={OUT_SAMPLES} "
    f"head_frames={SRC_SAMPLES} tail_zero_frames={TAIL_ZEROS} "
    f"source_sha={src_sha} apad_sha={EXPECTED_APAD_SHA}"
)
PYASSERT

echo
echo "E2E OK"
