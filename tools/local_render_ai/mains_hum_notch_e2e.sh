#!/usr/bin/env bash
# Synthesize 3.000 s / 48 kHz stereo beds and run the Phase 31.04
# standalone mains-hum notch planner. Compile hum_notch_50,
# hum_notch_50_harmonics, hum_notch_60, and report_only in Dart;
# run the real FFmpeg 7.1.5 graphs; and assert that:
#   * After hum_notch_50 on a 50 Hz + 1000 Hz bed, energy near
#     50 Hz drops substantially (this box, Q=5, about 25 dB) and
#     the 1000 Hz mid peak is preserved (not pulled down).
#   * After hum_notch_50_harmonics on a 50 + 150 + 250 + 1000 Hz
#     bed, 50 / 150 / 250 Hz are measurably attenuated and 1000 Hz
#     is still preserved.
#   * After hum_notch_60 on a 60 Hz + 1000 Hz bed, energy near
#     60 Hz drops substantially and 1000 Hz is preserved.
#   * Sample rate 48000 and 2 channels are preserved; duration is
#     unchanged within a 1-sample tolerance.
#   * report_only PCM is bit-identical to the source.
#   * Graphs are the locked f=50.0 / f=60.0 Q=5 forms. A default
#     3000 Hz bandreject is a hard failure (it would leave 50 Hz
#     almost untouched and could pull mid-highs down).
#
# Numeric tolerances (documented here and asserted below):
#   * Mid-band peak (1000 Hz bin magnitude, mean of both channels)
#     after apply stays within 8% of the source peak (relative).
#   * 50 Hz (and 60 Hz) bin-peak magnitude after the matching
#     fundamental notch must drop by at least 15 dB (this box,
#     Q=5, is about 25 dB).
#   * 150 Hz and 250 Hz bin-peak magnitudes after the 50 Hz
#     harmonic preset must each drop by at least 10 dB.
#   * Duration must match the source within 1 sample
#     (1 / 48000 s ≈ 0.0000208 s).
#
# Locked bandreject syntax on this machine's FFmpeg 7.1.5 (probed
# with `ffmpeg -h filter=bandreject`):
#   * frequency/f <double> 0–999999, default 3000 — this path
#     never uses that default and never emits 3000 as a mains
#     notch.
#   * width_type/t default q; this path always emits the long
#     name width_type=q.
#   * width/w <double> 0–99999, default 0.5 — this path always
#     emits width=5.0 explicitly.
#   * mix/m <double> 0–1, default 1; this path always emits the
#     long name mix=1.0.
#   * channels/normalize/transform/precision/blocksize and
#     timeline enable are documented but not emitted.
#   * Compiled graphs always use short name `f` and long names
#     `width_type`, `width`, and `mix`, in that key order:
#     [0:a]bandreject=f=<Hz>:width_type=q:width=5.0:mix=1.0[mhn_out]
#   * bandreject does not change duration.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P31_MAINS_HUM_NOTCH_E2E_DIR:-/tmp/studio_p31_mains_hum_notch}"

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
if [[ ! "${FFMPEG_VERSION}" =~ ^ffmpeg\ version\ 7\.1\.5 ]]; then
  echo "E2E FAIL: expected FFmpeg 7.1.5, got ${FFMPEG_VERSION}" >&2
  exit 1
fi

BANDREJECT_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=bandreject 2>&1 || true)"
if ! grep -q "Apply a two-pole Butterworth band-reject filter" <<<"${BANDREJECT_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=bandreject did not describe band-reject" >&2
  exit 1
fi
if ! grep -E -q "^\s+frequency\s+" <<<"${BANDREJECT_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=bandreject did not describe frequency" >&2
  exit 1
fi
if ! grep -E -q "^\s+width_type\s+" <<<"${BANDREJECT_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=bandreject did not describe width_type" >&2
  exit 1
fi
if ! grep -E -q "^\s+width\s+" <<<"${BANDREJECT_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=bandreject did not describe width" >&2
  exit 1
fi
if ! grep -E -q "^\s+mix\s+" <<<"${BANDREJECT_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=bandreject did not describe mix" >&2
  exit 1
fi
if ! grep -q "default 3000" <<<"${BANDREJECT_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=bandreject did not document default 3000" >&2
  exit 1
fi
echo "bandreject: frequency/f <double> 0–999999 (default 3000); width_type/t default q; width/w default 0.5; mix/m 0–1 (default 1)"
echo "Locked syntax (probed on 7.1.5): [0:a]bandreject=f=<Hz>:width_type=q:width=5.0:mix=1.0[mhn_out]"
echo "This path never emits a bare default bandreject, highpass, lowpass, afftdn, deesser, equalizer, adeclick, adeclip, loudnorm, adelay, or room-tone beds, and never uses the 3000 Hz default, outdoor_wind_rumble, rumble_cut_*, or hiss_cut_* ids."

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
duration = 3.0
n = int(sr * duration)


def pack_stereo(left_frames, right_frames):
    packed = bytearray()
    for a, b in zip(left_frames, right_frames):
        packed += struct.pack(
            "<hh",
            max(-32767, min(32767, int(round(a * 32767)))),
            max(-32767, min(32767, int(round(b * 32767)))),
        )
    return bytes(packed)


def write_bed(path, tones):
    left = [0.0] * n
    right = [0.0] * n
    for i in range(n):
        t = i / sr
        sample = 0.0
        for freq, amp in tones:
            sample += amp * math.sin(2.0 * math.pi * freq * t)
        left[i] = sample
        right[i] = sample
    with wave.open(path, "w") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pack_stereo(left, right))


# 50 Hz hum + 1000 Hz mid. Amplitudes leave headroom in s16.
write_bed(f"{workdir}/source_50.wav", ((50.0, 0.45), (1000.0, 0.35)))
# Harmonic bed also includes 150 Hz and 250 Hz odd harmonics.
write_bed(
    f"{workdir}/source_harm.wav",
    ((50.0, 0.28), (150.0, 0.22), (250.0, 0.22), (1000.0, 0.28)),
)
# Optional 60 Hz companion bed.
write_bed(f"{workdir}/source_60.wav", ((60.0, 0.45), (1000.0, 0.35)))

print(
    f"synthesized {duration:.3f} s 48 kHz stereo beds: "
    f"50+1000, 50+150+250+1000, and 60+1000; samples={n}"
)
PYGEN

echo "Source 50 Hz bed probe:"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source_50.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_mains_hum_notch.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/src/mains_hum_notch/mains_hum_notch_units.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_mains_hum_notch.dart <presetId> <durationSec> '
    '<channelCount> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetId = MainsHumNotchPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final jsonPath = args[3];
  final graphPath = args[4];
  const planner = MainsHumNotchPlanner();
  final plan = planner.plan(
    input: MainsHumNotchInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
    ),
    presetId: presetId,
  );
  if (!plan.isReportOnly && !plan.hasError && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: mains preset did not produce a bandreject graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: forged hum-detection timestamp (enable=)');
    exit(1);
  }
  for (final forbidden in [
    'highpass',
    'lowpass',
    'afftdn',
    'deesser',
    'equalizer',
    'adeclick',
    'adeclip',
    'acrossfade',
    'afade',
    'loudnorm',
    'adelay',
    'aloop',
    'anoisesrc',
    'rhp_out',
    'hlp_out',
    'outdoor_wind_rumble',
    'rumble_cut_40',
    'rumble_cut_80',
    'rumble_cut_120',
    'hiss_cut_8k',
    'hiss_cut_10k',
    'hiss_cut_12k',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden token $forbidden in graph');
      exit(1);
    }
  }
  if (emitsFfmpegDefaultFrequency(plan.filterGraph) ||
      emitsBareDefaultBandreject(plan.filterGraph)) {
    stderr.writeln('E2E FAIL: graph emits the FFmpeg 3000 Hz default');
    exit(1);
  }
  if (plan.preset.id.id == 'outdoor_wind_rumble' ||
      plan.preset.id.id.startsWith('rumble_cut_') ||
      plan.preset.id.id.startsWith('hiss_cut_')) {
    stderr.writeln('E2E FAIL: occupied cleanup, rumble, or hiss preset id reused');
    exit(1);
  }
  if (plan.outputLabel != 'mhn_out') {
    stderr.writeln('E2E FAIL: output pad must be mhn_out, got ${plan.outputLabel}');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesBandreject=${plan.appliesBandreject}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('requestedFundamentalHz=${plan.requestedFundamentalHz}');
  stdout.writeln('appliedFundamentalHz=${plan.appliedFundamentalHz}');
  stdout.writeln('appliedIncludeOddHarmonics=${plan.appliedIncludeOddHarmonics}');
  stdout.writeln('appliedNotchFrequencies=${plan.appliedNotchFrequencies}');
  stdout.writeln('appliedWidth=${plan.appliedWidth}');
  stdout.writeln('appliedMix=${plan.appliedMix}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesBandreject=${plan.usesBandreject}');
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
    "${WORKDIR}/compile_mains_hum_notch.dart" \
    "${preset}" "3.0" "2" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "hum_notch_50" "notch50"
plan_case "hum_notch_50_harmonics" "harm50"
plan_case "hum_notch_60" "notch60"
plan_case "report_only" "report"

NOTCH50_FILTER="$(tr -d '\n' < "${WORKDIR}/notch50.graph")"
HARM50_FILTER="$(tr -d '\n' < "${WORKDIR}/harm50.graph")"
NOTCH60_FILTER="$(tr -d '\n' < "${WORKDIR}/notch60.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "hum_notch_50 filter: ${NOTCH50_FILTER}"
echo "hum_notch_50_harmonics filter: ${HARM50_FILTER}"
echo "hum_notch_60 filter: ${NOTCH60_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

EXPECTED_50='[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]'
EXPECTED_HARM50='[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0,bandreject=f=150.0:width_type=q:width=5.0:mix=1.0,bandreject=f=250.0:width_type=q:width=5.0:mix=1.0[mhn_out]'
EXPECTED_60='[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0[mhn_out]'

if [[ "${NOTCH50_FILTER}" != "${EXPECTED_50}" ]]; then
  echo "E2E FAIL: unexpected hum_notch_50 graph: ${NOTCH50_FILTER}" >&2
  exit 1
fi
if [[ "${HARM50_FILTER}" != "${EXPECTED_HARM50}" ]]; then
  echo "E2E FAIL: unexpected hum_notch_50_harmonics graph: ${HARM50_FILTER}" >&2
  exit 1
fi
if [[ "${NOTCH60_FILTER}" != "${EXPECTED_60}" ]]; then
  echo "E2E FAIL: unexpected hum_notch_60 graph: ${NOTCH60_FILTER}" >&2
  exit 1
fi
if [[ -n "${REPORT_FILTER}" ]]; then
  echo "E2E FAIL: report_only graph must be empty, got: ${REPORT_FILTER}" >&2
  exit 1
fi
if ! grep -q "report_only_no_filter" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_filter warning" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/notch50.graph" "${WORKDIR}/harm50.graph" \
    "${WORKDIR}/notch60.graph"; then
  echo "E2E FAIL: graphs must not forge hum-detection timestamps" >&2
  exit 1
fi
if grep -E -q 'f=3000(\.0|:|])|frequency=3000' "${WORKDIR}/notch50.graph" \
    "${WORKDIR}/harm50.graph" "${WORKDIR}/notch60.graph"; then
  echo "E2E FAIL: graphs must not emit the FFmpeg 3000 Hz default" >&2
  exit 1
fi
if grep -E -q 'rhp_out|hlp_out' "${WORKDIR}/notch50.graph" \
    "${WORKDIR}/harm50.graph" "${WORKDIR}/notch60.graph"; then
  echo "E2E FAIL: graphs must not reuse rhp_out or hlp_out" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local src="$2"
  local out="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${src}" \
    -filter_complex "${filter}" -map "[mhn_out]" \
    -c:a pcm_s16le \
    "${out}"
}

echo
echo "=== Render hum_notch_50 ==="
render_graph "${NOTCH50_FILTER}" "${WORKDIR}/source_50.wav" "${WORKDIR}/notch50.wav"

echo
echo "=== Render hum_notch_50_harmonics ==="
render_graph "${HARM50_FILTER}" "${WORKDIR}/source_harm.wav" "${WORKDIR}/harm50.wav"

echo
echo "=== Render hum_notch_60 ==="
render_graph "${NOTCH60_FILTER}" "${WORKDIR}/source_60.wav" "${WORKDIR}/notch60.wav"

echo
echo "=== Render report_only (no filter, PCM pass-through) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source_50.wav" \
  -c:a pcm_s16le \
  "${WORKDIR}/report.wav"

probe_wav() {
  local path="$1"
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration \
    -of default=nw=1 "${path}"
}

echo
echo "notch50 probe:"; probe_wav "${WORKDIR}/notch50.wav"
echo "harm50 probe:"; probe_wav "${WORKDIR}/harm50.wav"
echo "notch60 probe:"; probe_wav "${WORKDIR}/notch60.wav"
echo "report probe:"; probe_wav "${WORKDIR}/report.wav"

python3 - "${WORKDIR}" << 'PYASSERT'
import math
import sys
import wave

import numpy as np

workdir = sys.argv[1]
sr_expected = 48000
ch_expected = 2
duration_expected = 3.0
# Duration must match the source within 1 sample.
duration_tol_sec = 1.0 / sr_expected
# Mid-band peak (1000 Hz) must stay within 8% of the source peak.
mid_peak_rel_tol = 0.08
# Fundamental (50/60 Hz) must drop by at least 15 dB (this box ~25 dB).
fundamental_min_drop_db = 15.0
# Harmonics must show a measurable drop of at least 10 dB.
harmonic_min_drop_db = 10.0


def read_wav(path):
    with wave.open(path, "r") as w:
        rate = w.getframerate()
        ch = w.getnchannels()
        n = w.getnframes()
        width = w.getsampwidth()
        raw = w.readframes(n)
    if width != 2:
        raise SystemExit(f"E2E FAIL: {path} sample width {width}, expected 2")
    samples = np.frombuffer(raw, dtype="<i2").reshape(n, ch).astype(np.float64)
    return rate, ch, n, raw, samples


def bin_peak(channel, rate, freq):
    spectrum = np.fft.rfft(channel)
    freqs = np.fft.rfftfreq(channel.size, d=1.0 / rate)
    k = int(np.argmin(np.abs(freqs - freq)))
    return float(np.abs(spectrum[k]))


def mean_bin_peak(samples, rate, freq):
    values = [bin_peak(samples[:, c], rate, freq) for c in range(samples.shape[1])]
    return float(np.mean(values))


def db_from_ratio(ratio):
    if ratio <= 0:
        return float("-inf")
    return 20.0 * math.log10(ratio)


def assert_layout(label, rate, ch, n, src_duration):
    duration = n / rate
    print(f"{label}: rate={rate} ch={ch} n={n} duration={duration:.6f}s")
    if rate != sr_expected or ch != ch_expected:
        print(
            f"E2E FAIL: {label} layout {rate}/{ch}, expected "
            f"{sr_expected}/{ch_expected}",
            file=sys.stderr,
        )
        sys.exit(1)
    if abs(duration - src_duration) > duration_tol_sec:
        print(
            f"E2E FAIL: {label} duration {duration:.6f}s "
            f"not within {duration_tol_sec:.6f}s of source {src_duration:.6f}s",
            file=sys.stderr,
        )
        sys.exit(1)
    return duration


def assert_drop(label, freq, src_peak, out_peak, min_drop_db):
    ratio = out_peak / src_peak if src_peak > 0 else float("inf")
    drop_db = -db_from_ratio(ratio)
    src_db = db_from_ratio(src_peak)
    out_db = db_from_ratio(out_peak)
    print(
        f"{label}: {freq:.1f} Hz peak src={src_peak:.4f} ({src_db:.2f} dB rel) "
        f"out={out_peak:.4f} ({out_db:.2f} dB rel) "
        f"ratio={ratio:.6f} drop={drop_db:.2f} dB (min {min_drop_db:.1f} dB)"
    )
    if drop_db < min_drop_db:
        print(
            f"E2E FAIL: {label} {freq:.1f} Hz drop {drop_db:.2f} dB "
            f"is below {min_drop_db:.1f} dB",
            file=sys.stderr,
        )
        sys.exit(1)
    return ratio, drop_db


def assert_mid(label, src_mid, out_mid):
    ratio = out_mid / src_mid if src_mid > 0 else float("inf")
    print(
        f"{label}: 1000 Hz mid peak src={src_mid:.4f} out={out_mid:.4f} "
        f"ratio={ratio:.4f} (rel_tol={mid_peak_rel_tol:.2f})"
    )
    if abs(ratio - 1.0) > mid_peak_rel_tol:
        print(
            f"E2E FAIL: {label} 1000 Hz mid peak ratio {ratio:.4f} "
            f"not within {mid_peak_rel_tol:.2f} of 1.0 "
            f"(1 kHz must be preserved; a 3000 Hz default notch is not a mains path)",
            file=sys.stderr,
        )
        sys.exit(1)
    return ratio


src50_rate, src50_ch, src50_n, src50_raw, src50 = read_wav(
    f"{workdir}/source_50.wav"
)
if src50_rate != sr_expected or src50_ch != ch_expected:
    print(f"E2E FAIL: source_50 layout {src50_rate}/{src50_ch}", file=sys.stderr)
    sys.exit(1)
src50_duration = src50_n / src50_rate
if abs(src50_duration - duration_expected) > duration_tol_sec:
    print(
        f"E2E FAIL: source_50 duration {src50_duration:.6f}s "
        f"not within {duration_tol_sec:.6f}s of {duration_expected:.3f}s",
        file=sys.stderr,
    )
    sys.exit(1)

src50_hum = mean_bin_peak(src50, src50_rate, 50.0)
src50_mid = mean_bin_peak(src50, src50_rate, 1000.0)
print(
    f"source_50: rate={src50_rate} ch={src50_ch} n={src50_n} "
    f"duration={src50_duration:.6f}s "
    f"peak(50Hz)={src50_hum:.4f} peak(1000Hz)={src50_mid:.4f}"
)

out50_rate, out50_ch, out50_n, _, out50 = read_wav(f"{workdir}/notch50.wav")
assert_layout("hum_notch_50", out50_rate, out50_ch, out50_n, src50_duration)
out50_hum = mean_bin_peak(out50, out50_rate, 50.0)
out50_mid = mean_bin_peak(out50, out50_rate, 1000.0)
notch50_ratio, notch50_drop = assert_drop(
    "hum_notch_50", 50.0, src50_hum, out50_hum, fundamental_min_drop_db
)
notch50_mid_ratio = assert_mid("hum_notch_50", src50_mid, out50_mid)

srch_rate, srch_ch, srch_n, _, srch = read_wav(f"{workdir}/source_harm.wav")
srch_duration = srch_n / srch_rate
assert_layout("source_harm", srch_rate, srch_ch, srch_n, duration_expected)
srch_50 = mean_bin_peak(srch, srch_rate, 50.0)
srch_150 = mean_bin_peak(srch, srch_rate, 150.0)
srch_250 = mean_bin_peak(srch, srch_rate, 250.0)
srch_mid = mean_bin_peak(srch, srch_rate, 1000.0)
print(
    f"source_harm: peak(50Hz)={srch_50:.4f} peak(150Hz)={srch_150:.4f} "
    f"peak(250Hz)={srch_250:.4f} peak(1000Hz)={srch_mid:.4f}"
)

outh_rate, outh_ch, outh_n, _, outh = read_wav(f"{workdir}/harm50.wav")
assert_layout("hum_notch_50_harmonics", outh_rate, outh_ch, outh_n, srch_duration)
outh_50 = mean_bin_peak(outh, outh_rate, 50.0)
outh_150 = mean_bin_peak(outh, outh_rate, 150.0)
outh_250 = mean_bin_peak(outh, outh_rate, 250.0)
outh_mid = mean_bin_peak(outh, outh_rate, 1000.0)
harm50_ratio, harm50_drop = assert_drop(
    "hum_notch_50_harmonics", 50.0, srch_50, outh_50, fundamental_min_drop_db
)
harm150_ratio, harm150_drop = assert_drop(
    "hum_notch_50_harmonics", 150.0, srch_150, outh_150, harmonic_min_drop_db
)
harm250_ratio, harm250_drop = assert_drop(
    "hum_notch_50_harmonics", 250.0, srch_250, outh_250, harmonic_min_drop_db
)
harm_mid_ratio = assert_mid("hum_notch_50_harmonics", srch_mid, outh_mid)

src60_rate, src60_ch, src60_n, _, src60 = read_wav(f"{workdir}/source_60.wav")
src60_duration = src60_n / src60_rate
assert_layout("source_60", src60_rate, src60_ch, src60_n, duration_expected)
src60_hum = mean_bin_peak(src60, src60_rate, 60.0)
src60_mid = mean_bin_peak(src60, src60_rate, 1000.0)
out60_rate, out60_ch, out60_n, _, out60 = read_wav(f"{workdir}/notch60.wav")
assert_layout("hum_notch_60", out60_rate, out60_ch, out60_n, src60_duration)
out60_hum = mean_bin_peak(out60, out60_rate, 60.0)
out60_mid = mean_bin_peak(out60, out60_rate, 1000.0)
notch60_ratio, notch60_drop = assert_drop(
    "hum_notch_60", 60.0, src60_hum, out60_hum, fundamental_min_drop_db
)
notch60_mid_ratio = assert_mid("hum_notch_60", src60_mid, out60_mid)

rep_rate, rep_ch, rep_n, rep_raw, _ = read_wav(f"{workdir}/report.wav")
if rep_rate != src50_rate or rep_ch != src50_ch:
    print(f"E2E FAIL: report_only layout {rep_rate}/{rep_ch}", file=sys.stderr)
    sys.exit(1)
rep_duration = rep_n / rep_rate
if abs(rep_duration - src50_duration) > duration_tol_sec:
    print(
        f"E2E FAIL: report_only duration {rep_duration:.6f}s "
        f"not within {duration_tol_sec:.6f}s of source",
        file=sys.stderr,
    )
    sys.exit(1)
if rep_raw != src50_raw:
    mismatches = sum(1 for a, b in zip(src50_raw, rep_raw) if a != b)
    print(
        f"E2E FAIL: report_only changed PCM "
        f"(len {len(rep_raw)} vs {len(src50_raw)}, mismatches={mismatches})",
        file=sys.stderr,
    )
    sys.exit(1)

print("frequency drop, mid peak, duration, channel/rate, and report_only PCM assertions passed")
print(
    "summary: hum_notch_50 / harmonics / hum_notch_60 preserve "
    "48000 Hz / 2 ch / 3.000 s; "
    f"50 Hz drop={notch50_drop:.2f} dB (ratio={notch50_ratio:.6f}); "
    f"1 kHz mid ratio={notch50_mid_ratio:.4f}; "
    f"harmonic 150 Hz drop={harm150_drop:.2f} dB (ratio={harm150_ratio:.6f}), "
    f"250 Hz drop={harm250_drop:.2f} dB (ratio={harm250_ratio:.6f}), "
    f"1 kHz mid ratio={harm_mid_ratio:.4f}; "
    f"60 Hz drop={notch60_drop:.2f} dB (ratio={notch60_ratio:.6f}), "
    f"1 kHz mid ratio={notch60_mid_ratio:.4f}; "
    "report_only PCM bit-identical to source"
)
PYASSERT

echo
echo "E2E OK"
