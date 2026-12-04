#!/usr/bin/env bash
# Synthesize a 3.000 s 48 kHz stereo bed: 12000 Hz hiss sine mixed
# with a 1000 Hz mid sine. 12000 Hz is used (rather than 11500 Hz)
# because it sits on the hiss_cut_12k 3 dB point, so a 2-pole
# lowpass still shows a clear, measurable high-band drop without
# pulling the 1 kHz peak down. Then run the Phase 30.04 standalone
# hiss lowpass planner. Compile hiss_cut_8k, hiss_cut_10k,
# hiss_cut_12k, and report_only in Dart; run the real FFmpeg 7.1.5
# graphs; and assert that:
#   * After 8 kHz, 10 kHz, and 12 kHz lowpass, high-band energy
#     around 12 kHz is significantly / measurably down and the
#     1000 Hz mid peak is preserved (not pulled down).
#   * The 12 kHz preset still measurably attenuates the 12 kHz hiss.
#   * Sample rate 48000 and 2 channels are preserved; duration is
#     unchanged within a tight tolerance.
#   * report_only PCM is bit-identical to the source.
#
# Numeric tolerances (documented here and asserted below):
#   * Mid-band peak (1000 Hz bin magnitude, mean of both channels)
#     after apply stays within 8% of the source peak (relative).
#     A 2-pole lowpass at 8/10/12 kHz leaves 1 kHz essentially
#     untouched (theoretical |H| ≈ 1).
#   * High-band energy (11000–13000 Hz integrated power, mean of
#     both channels) after hiss_cut_8k is at most 30% of the source
#     (theoretical |H|^2 at 12 kHz / 8 kHz ≈ 0.165).
#   * After hiss_cut_10k, high-band energy is at most 45% of the
#     source (theoretical |H|^2 at 12 kHz / 10 kHz ≈ 0.325).
#   * After hiss_cut_12k, high-band energy is at most 70% of the
#     source (a 2-pole lowpass at 12 kHz still measurably
#     attenuates a 12 kHz sine; theoretical |H|^2 is 0.5).
#   * Duration must match the source within 1 sample
#     (1 / 48000 s ≈ 0.0000208 s).
#
# Locked lowpass syntax on this machine's FFmpeg 7.1.5 (probed with
# `ffmpeg -h filter=lowpass`):
#   * frequency/f <double> 0–999999, default 500 — this path never
#     uses that default and never emits 500 as a hiss cutoff.
#   * poles/p <int> 1–2, default 2.
#   * mix/m <double> 0–1, default 1.
#   * width_type/width/channels/normalize/transform/precision/
#     blocksize and timeline enable are documented but not emitted.
#   * Compiled graphs always use short name `f` and long names
#     `poles` and `mix`, in that key order, always emitting all three:
#     [0:a]lowpass=f=<Hz>:poles=<n>:mix=<mix>[hlp_out]
#   * Lowpass does not change duration.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P30_HISS_LOWPASS_E2E_DIR:-/tmp/studio_p30_hiss_lowpass_e2e}"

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

LOWPASS_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=lowpass 2>&1 || true)"
if ! grep -q "Apply a low-pass filter with 3dB point frequency" <<<"${LOWPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=lowpass did not describe low-pass" >&2
  exit 1
fi
if ! grep -E -q "^\s+frequency\s+" <<<"${LOWPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=lowpass did not describe frequency" >&2
  exit 1
fi
if ! grep -E -q "^\s+poles\s+" <<<"${LOWPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=lowpass did not describe poles" >&2
  exit 1
fi
if ! grep -E -q "^\s+mix\s+" <<<"${LOWPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=lowpass did not describe mix" >&2
  exit 1
fi
if ! grep -q "default 500" <<<"${LOWPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=lowpass did not document default 500" >&2
  exit 1
fi
echo "lowpass: frequency/f <double> 0–999999 (default 500); poles/p 1–2 (default 2); mix/m 0–1 (default 1)"
echo "Locked syntax (probed on 7.1.5): [0:a]lowpass=f=<Hz>:poles=<n>:mix=<mix>[hlp_out]"
echo "This path compiles a single lowpass only; it does not emit highpass, afftdn, deesser, adeclick, adeclip, acrossfade, afade, loudnorm, adelay, or room-tone beds, and never uses the 500 Hz default, outdoor_wind_rumble, or rumble_cut_* ids."
echo "Hiss tone choice: 12000 Hz (on the hiss_cut_12k 3 dB point) mixed with 1000 Hz mid."

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
duration = 3.0
n = int(sr * duration)
# Stereo bed: 12000 Hz hiss + 1000 Hz mid, identical on both channels.
# 12000 Hz is chosen because it sits on the 12 kHz preset's 3 dB
# point, so hiss_cut_12k still measurably attenuates it. Amplitudes
# leave headroom so the mix does not clip in s16.
hiss_amp = 0.45
mid_amp = 0.35
left = [0.0] * n
right = [0.0] * n
for i in range(n):
    t = i / sr
    sample = hiss_amp * math.sin(2.0 * math.pi * 12000.0 * t) + mid_amp * math.sin(
        2.0 * math.pi * 1000.0 * t
    )
    left[i] = sample
    right[i] = sample

def pack_stereo(left_frames, right_frames):
    packed = bytearray()
    for a, b in zip(left_frames, right_frames):
        packed += struct.pack(
            "<hh",
            max(-32767, min(32767, int(round(a * 32767)))),
            max(-32767, min(32767, int(round(b * 32767)))),
        )
    return bytes(packed)

with wave.open(f"{workdir}/source.wav", "w") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes(pack_stereo(left, right))

print(
    f"synthesized {duration:.3f} s 48 kHz stereo bed: "
    f"12000 Hz hiss + 1000 Hz mid; samples={n}"
)
PYGEN

echo "Source probe:"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_hiss_lowpass.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/src/hiss_lowpass/hiss_lowpass_units.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_hiss_lowpass.dart <presetId> <durationSec> '
    '<channelCount> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetId = HissLowpassPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final jsonPath = args[3];
  final graphPath = args[4];
  const planner = HissLowpassPlanner();
  final plan = planner.plan(
    input: HissLowpassInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
    ),
    presetId: presetId,
  );
  if (!plan.isReportOnly && !plan.hasError && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: hiss preset did not produce a lowpass graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: forged hiss-detection timestamp (enable=)');
    exit(1);
  }
  for (final forbidden in [
    'highpass',
    'afftdn',
    'deesser',
    'adeclick',
    'adeclip',
    'acrossfade',
    'afade',
    'loudnorm',
    'adelay',
    'aloop',
    'anoisesrc',
    'outdoor_wind_rumble',
    'rumble_cut_40',
    'rumble_cut_80',
    'rumble_cut_120',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden token $forbidden in graph');
      exit(1);
    }
  }
  if (emitsFfmpegDefaultCutoff(plan.filterGraph)) {
    stderr.writeln('E2E FAIL: graph emits the FFmpeg 500 Hz default');
    exit(1);
  }
  if (plan.preset.id.id == 'outdoor_wind_rumble' ||
      plan.preset.id.id.startsWith('rumble_cut_')) {
    stderr.writeln('E2E FAIL: occupied cleanup or rumble preset id reused');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesLowpass=${plan.appliesLowpass}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('requestedCutoffHz=${plan.requestedCutoffHz}');
  stdout.writeln('appliedCutoffHz=${plan.appliedCutoffHz}');
  stdout.writeln('appliedPoles=${plan.appliedPoles}');
  stdout.writeln('appliedMix=${plan.appliedMix}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesLowpass=${plan.usesLowpass}');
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
    "${WORKDIR}/compile_hiss_lowpass.dart" \
    "${preset}" "3.0" "2" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "hiss_cut_8k" "cut8k"
plan_case "hiss_cut_10k" "cut10k"
plan_case "hiss_cut_12k" "cut12k"
plan_case "report_only" "report"

CUT8K_FILTER="$(tr -d '\n' < "${WORKDIR}/cut8k.graph")"
CUT10K_FILTER="$(tr -d '\n' < "${WORKDIR}/cut10k.graph")"
CUT12K_FILTER="$(tr -d '\n' < "${WORKDIR}/cut12k.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "hiss_cut_8k filter: ${CUT8K_FILTER}"
echo "hiss_cut_10k filter: ${CUT10K_FILTER}"
echo "hiss_cut_12k filter: ${CUT12K_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

EXPECTED_CUT8K='[0:a]lowpass=f=8000.0:poles=2:mix=1.0[hlp_out]'
EXPECTED_CUT10K='[0:a]lowpass=f=10000.0:poles=2:mix=1.0[hlp_out]'
EXPECTED_CUT12K='[0:a]lowpass=f=12000.0:poles=2:mix=1.0[hlp_out]'

if [[ "${CUT8K_FILTER}" != "${EXPECTED_CUT8K}" ]]; then
  echo "E2E FAIL: unexpected hiss_cut_8k graph: ${CUT8K_FILTER}" >&2
  exit 1
fi
if [[ "${CUT10K_FILTER}" != "${EXPECTED_CUT10K}" ]]; then
  echo "E2E FAIL: unexpected hiss_cut_10k graph: ${CUT10K_FILTER}" >&2
  exit 1
fi
if [[ "${CUT12K_FILTER}" != "${EXPECTED_CUT12K}" ]]; then
  echo "E2E FAIL: unexpected hiss_cut_12k graph: ${CUT12K_FILTER}" >&2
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
if grep -q "enable=" "${WORKDIR}/cut8k.graph" "${WORKDIR}/cut10k.graph" \
    "${WORKDIR}/cut12k.graph"; then
  echo "E2E FAIL: graphs must not forge hiss-detection timestamps" >&2
  exit 1
fi
if grep -E -q 'f=500(\.0|:|])|frequency=500' "${WORKDIR}/cut8k.graph" \
    "${WORKDIR}/cut10k.graph" "${WORKDIR}/cut12k.graph"; then
  echo "E2E FAIL: graphs must not emit the FFmpeg 500 Hz default" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local out="$2"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/source.wav" \
    -filter_complex "${filter}" -map "[hlp_out]" \
    -c:a pcm_s16le \
    "${out}"
}

echo
echo "=== Render hiss_cut_8k ==="
render_graph "${CUT8K_FILTER}" "${WORKDIR}/cut8k.wav"

echo
echo "=== Render hiss_cut_10k ==="
render_graph "${CUT10K_FILTER}" "${WORKDIR}/cut10k.wav"

echo
echo "=== Render hiss_cut_12k ==="
render_graph "${CUT12K_FILTER}" "${WORKDIR}/cut12k.wav"

echo
echo "=== Render report_only (no filter, PCM pass-through) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source.wav" \
  -c:a pcm_s16le \
  "${WORKDIR}/report.wav"

probe_wav() {
  local path="$1"
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration \
    -of default=nw=1 "${path}"
}

echo
echo "cut8k probe:"; probe_wav "${WORKDIR}/cut8k.wav"
echo "cut10k probe:"; probe_wav "${WORKDIR}/cut10k.wav"
echo "cut12k probe:"; probe_wav "${WORKDIR}/cut12k.wav"
echo "report probe:"; probe_wav "${WORKDIR}/report.wav"

python3 - "${WORKDIR}" << 'PYASSERT'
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
# 8 kHz cut must drop 11–13 kHz energy to at most 30% of source.
high_energy_8k_max_ratio = 0.30
# 10 kHz cut must drop 11–13 kHz energy to at most 45% of source.
high_energy_10k_max_ratio = 0.45
# 12 kHz cut must still measurably attenuate 12 kHz (at most 70%).
high_energy_12k_max_ratio = 0.70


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


def band_energy(channel, rate, f_lo, f_hi):
    spectrum = np.fft.rfft(channel)
    freqs = np.fft.rfftfreq(channel.size, d=1.0 / rate)
    mask = (freqs >= f_lo) & (freqs <= f_hi)
    return float(np.sum(np.abs(spectrum[mask]) ** 2))


def bin_peak(channel, rate, freq):
    spectrum = np.fft.rfft(channel)
    freqs = np.fft.rfftfreq(channel.size, d=1.0 / rate)
    k = int(np.argmin(np.abs(freqs - freq)))
    return float(np.abs(spectrum[k]))


def mean_high_energy(samples, rate):
    values = [
        band_energy(samples[:, c], rate, 11000.0, 13000.0)
        for c in range(samples.shape[1])
    ]
    return float(np.mean(values))


def mean_mid_peak(samples, rate):
    values = [bin_peak(samples[:, c], rate, 1000.0) for c in range(samples.shape[1])]
    return float(np.mean(values))


src_rate, src_ch, src_n, src_raw, src = read_wav(f"{workdir}/source.wav")
if src_rate != sr_expected or src_ch != ch_expected:
    print(f"E2E FAIL: source layout {src_rate}/{src_ch}", file=sys.stderr)
    sys.exit(1)
src_duration = src_n / src_rate
if abs(src_duration - duration_expected) > duration_tol_sec:
    print(
        f"E2E FAIL: source duration {src_duration:.6f}s "
        f"not within {duration_tol_sec:.6f}s of {duration_expected:.3f}s",
        file=sys.stderr,
    )
    sys.exit(1)

src_high = mean_high_energy(src, src_rate)
src_mid = mean_mid_peak(src, src_rate)
print(
    f"source: rate={src_rate} ch={src_ch} n={src_n} "
    f"duration={src_duration:.6f}s "
    f"high_band_energy(11-13kHz)={src_high:.4f} mid_peak(1000Hz)={src_mid:.4f}"
)

cases = {
    "cut8k": (f"{workdir}/cut8k.wav", "hiss_cut_8k", high_energy_8k_max_ratio),
    "cut10k": (f"{workdir}/cut10k.wav", "hiss_cut_10k", high_energy_10k_max_ratio),
    "cut12k": (f"{workdir}/cut12k.wav", "hiss_cut_12k", high_energy_12k_max_ratio),
}

for name, (path, label, high_max_ratio) in cases.items():
    rate, ch, n, raw, samples = read_wav(path)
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
    high = mean_high_energy(samples, rate)
    mid = mean_mid_peak(samples, rate)
    high_ratio = high / src_high if src_high > 0 else float("inf")
    mid_ratio = mid / src_mid if src_mid > 0 else float("inf")
    print(
        f"{label}: high_band_energy={high:.4f} (ratio={high_ratio:.4f}, "
        f"max={high_max_ratio:.2f}) mid_peak={mid:.4f} "
        f"(ratio={mid_ratio:.4f}, rel_tol={mid_peak_rel_tol:.2f})"
    )
    if high_ratio > high_max_ratio:
        print(
            f"E2E FAIL: {label} high-band energy ratio {high_ratio:.4f} "
            f"exceeds {high_max_ratio:.2f}",
            file=sys.stderr,
        )
        sys.exit(1)
    if abs(mid_ratio - 1.0) > mid_peak_rel_tol:
        print(
            f"E2E FAIL: {label} mid peak ratio {mid_ratio:.4f} "
            f"not within {mid_peak_rel_tol:.2f} of 1.0",
            file=sys.stderr,
        )
        sys.exit(1)

rep_rate, rep_ch, rep_n, rep_raw, rep = read_wav(f"{workdir}/report.wav")
if rep_rate != src_rate or rep_ch != src_ch:
    print(f"E2E FAIL: report_only layout {rep_rate}/{rep_ch}", file=sys.stderr)
    sys.exit(1)
rep_duration = rep_n / rep_rate
if abs(rep_duration - src_duration) > duration_tol_sec:
    print(
        f"E2E FAIL: report_only duration {rep_duration:.6f}s "
        f"not within {duration_tol_sec:.6f}s of source",
        file=sys.stderr,
    )
    sys.exit(1)
if rep_raw != src_raw:
    mismatches = sum(1 for a, b in zip(src_raw, rep_raw) if a != b)
    print(
        f"E2E FAIL: report_only changed PCM "
        f"(len {len(rep_raw)} vs {len(src_raw)}, mismatches={mismatches})",
        file=sys.stderr,
    )
    sys.exit(1)

print(
    "high-band energy, mid peak, duration, channel/rate, and "
    "report_only PCM assertions passed"
)
print(
    "summary: cut8k/cut10k/cut12k preserve 48000 Hz / 2 ch / 3.000 s; "
    "12 kHz high-band energy is significantly down at 8/10 kHz and "
    "measurably down at 12 kHz; 1000 Hz mid peak stays within "
    f"{mid_peak_rel_tol * 100:.0f}%; report_only PCM bit-identical to source"
)
PYASSERT

echo
echo "E2E OK"
