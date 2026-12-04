#!/usr/bin/env bash
# Synthesize a 3.000 s 48 kHz stereo bed: 25 Hz rumble sine mixed with
# a 1000 Hz mid sine. Then run the Phase 29.04 standalone rumble
# highpass planner. Compile rumble_cut_40, rumble_cut_80,
# rumble_cut_120, and report_only in Dart; run the real FFmpeg 7.1.5
# graphs; and assert that:
#   * After 80 Hz and 120 Hz highpass, low-band energy around 25 Hz
#     is significantly down and the 1000 Hz mid peak is preserved.
#   * The 40 Hz preset still measurably attenuates the 25 Hz rumble.
#   * Sample rate 48000 and 2 channels are preserved; duration is
#     unchanged within a tight tolerance.
#   * report_only PCM is bit-identical to the source.
#
# Numeric tolerances (documented here and asserted below):
#   * Mid-band peak (1000 Hz bin magnitude, mean of both channels)
#     after apply stays within 8% of the source peak (relative).
#   * Low-band energy (15–35 Hz integrated power, mean of both
#     channels) after rumble_cut_80 or rumble_cut_120 is at most
#     15% of the source low-band energy (expected much lower for a
#     2-pole Butterworth-style highpass).
#   * Low-band energy after rumble_cut_40 is at most 50% of the
#     source (a 2-pole highpass at 40 Hz still measurably attenuates
#     25 Hz; theoretical |H|^2 is about 0.13).
#   * Duration must match the source within 1 sample
#     (1 / 48000 s ≈ 0.0000208 s).
#
# Locked highpass syntax on this machine's FFmpeg 7.1.5 (probed with
# `ffmpeg -h filter=highpass`):
#   * frequency/f <double> 0–999999, default 3000 — this path never
#     uses that default and never emits 3000 as a rumble cutoff.
#   * poles/p <int> 1–2, default 2.
#   * mix/m <double> 0–1, default 1.
#   * width_type/width/channels/normalize/transform/precision/
#     blocksize and timeline enable are documented but not emitted.
#   * Compiled graphs always use short name `f` and long names
#     `poles` and `mix`, in that key order, always emitting all three:
#     [0:a]highpass=f=<Hz>:poles=<n>:mix=<mix>[rhp_out]
#   * Highpass does not change duration.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P29_RUMBLE_HIGHPASS_E2E_DIR:-/tmp/studio_p29_rumble_highpass_e2e}"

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

HIGHPASS_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=highpass 2>&1 || true)"
if ! grep -q "Apply a high-pass filter with 3dB point frequency" <<<"${HIGHPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=highpass did not describe high-pass" >&2
  exit 1
fi
if ! grep -E -q "^\s+frequency\s+" <<<"${HIGHPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=highpass did not describe frequency" >&2
  exit 1
fi
if ! grep -E -q "^\s+poles\s+" <<<"${HIGHPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=highpass did not describe poles" >&2
  exit 1
fi
if ! grep -E -q "^\s+mix\s+" <<<"${HIGHPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=highpass did not describe mix" >&2
  exit 1
fi
if ! grep -q "default 3000" <<<"${HIGHPASS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=highpass did not document default 3000" >&2
  exit 1
fi
echo "highpass: frequency/f <double> 0–999999 (default 3000); poles/p 1–2 (default 2); mix/m 0–1 (default 1)"
echo "Locked syntax (probed on 7.1.5): [0:a]highpass=f=<Hz>:poles=<n>:mix=<mix>[rhp_out]"
echo "This path compiles a single highpass only; it does not emit afftdn, adeclick, adeclip, acrossfade, afade, loudnorm, adelay, lowpass, or room-tone beds, and never uses the 3000 Hz default or outdoor_wind_rumble."

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
duration = 3.0
n = int(sr * duration)
# Stereo bed: 25 Hz rumble + 1000 Hz mid, identical on both channels.
# Amplitudes leave headroom so the mix does not clip in s16.
rumble_amp = 0.45
mid_amp = 0.35
left = [0.0] * n
right = [0.0] * n
for i in range(n):
    t = i / sr
    sample = rumble_amp * math.sin(2.0 * math.pi * 25.0 * t) + mid_amp * math.sin(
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
    f"25 Hz rumble + 1000 Hz mid; samples={n}"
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

cat > "${WORKDIR}/compile_rumble_highpass.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_rumble_highpass.dart <presetId> <durationSec> '
    '<channelCount> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetId = RumbleHighpassPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final jsonPath = args[3];
  final graphPath = args[4];
  const planner = RumbleHighpassPlanner();
  final plan = planner.plan(
    input: RumbleHighpassInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
    ),
    presetId: presetId,
  );
  if (!plan.isReportOnly && !plan.hasError && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: rumble preset did not produce a highpass graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: forged rumble-detection timestamp (enable=)');
    exit(1);
  }
  for (final forbidden in [
    'afftdn',
    'adeclick',
    'adeclip',
    'acrossfade',
    'afade',
    'loudnorm',
    'adelay',
    'lowpass',
    'aloop',
    'anoisesrc',
    'outdoor_wind_rumble',
    'f=3000',
    'frequency=3000',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden token $forbidden in graph');
      exit(1);
    }
  }
  if (plan.preset.id.id == 'outdoor_wind_rumble') {
    stderr.writeln('E2E FAIL: occupied dialogue-cleanup preset id reused');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesHighpass=${plan.appliesHighpass}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('requestedCutoffHz=${plan.requestedCutoffHz}');
  stdout.writeln('appliedCutoffHz=${plan.appliedCutoffHz}');
  stdout.writeln('appliedPoles=${plan.appliedPoles}');
  stdout.writeln('appliedMix=${plan.appliedMix}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesHighpass=${plan.usesHighpass}');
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
    "${WORKDIR}/compile_rumble_highpass.dart" \
    "${preset}" "3.0" "2" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "rumble_cut_40" "cut40"
plan_case "rumble_cut_80" "cut80"
plan_case "rumble_cut_120" "cut120"
plan_case "report_only" "report"

CUT40_FILTER="$(tr -d '\n' < "${WORKDIR}/cut40.graph")"
CUT80_FILTER="$(tr -d '\n' < "${WORKDIR}/cut80.graph")"
CUT120_FILTER="$(tr -d '\n' < "${WORKDIR}/cut120.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "rumble_cut_40 filter: ${CUT40_FILTER}"
echo "rumble_cut_80 filter: ${CUT80_FILTER}"
echo "rumble_cut_120 filter: ${CUT120_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

EXPECTED_CUT40='[0:a]highpass=f=40.0:poles=2:mix=1.0[rhp_out]'
EXPECTED_CUT80='[0:a]highpass=f=80.0:poles=2:mix=1.0[rhp_out]'
EXPECTED_CUT120='[0:a]highpass=f=120.0:poles=2:mix=1.0[rhp_out]'

if [[ "${CUT40_FILTER}" != "${EXPECTED_CUT40}" ]]; then
  echo "E2E FAIL: unexpected rumble_cut_40 graph: ${CUT40_FILTER}" >&2
  exit 1
fi
if [[ "${CUT80_FILTER}" != "${EXPECTED_CUT80}" ]]; then
  echo "E2E FAIL: unexpected rumble_cut_80 graph: ${CUT80_FILTER}" >&2
  exit 1
fi
if [[ "${CUT120_FILTER}" != "${EXPECTED_CUT120}" ]]; then
  echo "E2E FAIL: unexpected rumble_cut_120 graph: ${CUT120_FILTER}" >&2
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
if grep -q "enable=" "${WORKDIR}/cut40.graph" "${WORKDIR}/cut80.graph" \
    "${WORKDIR}/cut120.graph"; then
  echo "E2E FAIL: graphs must not forge rumble-detection timestamps" >&2
  exit 1
fi
if grep -q "f=3000" "${WORKDIR}/cut40.graph" "${WORKDIR}/cut80.graph" \
    "${WORKDIR}/cut120.graph"; then
  echo "E2E FAIL: graphs must not emit the FFmpeg 3000 Hz default" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local out="$2"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/source.wav" \
    -filter_complex "${filter}" -map "[rhp_out]" \
    -c:a pcm_s16le \
    "${out}"
}

echo
echo "=== Render rumble_cut_40 ==="
render_graph "${CUT40_FILTER}" "${WORKDIR}/cut40.wav"

echo
echo "=== Render rumble_cut_80 ==="
render_graph "${CUT80_FILTER}" "${WORKDIR}/cut80.wav"

echo
echo "=== Render rumble_cut_120 ==="
render_graph "${CUT120_FILTER}" "${WORKDIR}/cut120.wav"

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
echo "cut40 probe:"; probe_wav "${WORKDIR}/cut40.wav"
echo "cut80 probe:"; probe_wav "${WORKDIR}/cut80.wav"
echo "cut120 probe:"; probe_wav "${WORKDIR}/cut120.wav"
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
# 80/120 Hz cuts must drop 15–35 Hz energy to at most 15% of source.
low_energy_80_120_max_ratio = 0.15
# 40 Hz cut must still measurably attenuate 25 Hz (at most 50%).
low_energy_40_max_ratio = 0.50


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


def mean_low_energy(samples, rate):
    values = [
        band_energy(samples[:, c], rate, 15.0, 35.0)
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

src_low = mean_low_energy(src, src_rate)
src_mid = mean_mid_peak(src, src_rate)
print(
    f"source: rate={src_rate} ch={src_ch} n={src_n} "
    f"duration={src_duration:.6f}s "
    f"low_band_energy(15-35Hz)={src_low:.4f} mid_peak(1000Hz)={src_mid:.4f}"
)

cases = {
    "cut40": (f"{workdir}/cut40.wav", "rumble_cut_40", low_energy_40_max_ratio),
    "cut80": (f"{workdir}/cut80.wav", "rumble_cut_80", low_energy_80_120_max_ratio),
    "cut120": (f"{workdir}/cut120.wav", "rumble_cut_120", low_energy_80_120_max_ratio),
}

for name, (path, label, low_max_ratio) in cases.items():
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
    low = mean_low_energy(samples, rate)
    mid = mean_mid_peak(samples, rate)
    low_ratio = low / src_low if src_low > 0 else float("inf")
    mid_ratio = mid / src_mid if src_mid > 0 else float("inf")
    print(
        f"{label}: low_band_energy={low:.4f} (ratio={low_ratio:.4f}, "
        f"max={low_max_ratio:.2f}) mid_peak={mid:.4f} "
        f"(ratio={mid_ratio:.4f}, rel_tol={mid_peak_rel_tol:.2f})"
    )
    if low_ratio > low_max_ratio:
        print(
            f"E2E FAIL: {label} low-band energy ratio {low_ratio:.4f} "
            f"exceeds {low_max_ratio:.2f}",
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
    "low-band energy, mid peak, duration, channel/rate, and "
    "report_only PCM assertions passed"
)
print(
    "summary: cut40/cut80/cut120 preserve 48000 Hz / 2 ch / 3.000 s; "
    "25 Hz low-band energy is measurably down at 40 Hz and significantly "
    "down at 80/120 Hz; 1000 Hz mid peak stays within "
    f"{mid_peak_rel_tol * 100:.0f}%; report_only PCM bit-identical to source"
)
PYASSERT

echo
echo "E2E OK"
