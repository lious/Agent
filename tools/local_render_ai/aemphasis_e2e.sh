#!/usr/bin/env bash
# Synthesize 3.000 s / 48 kHz stereo sine beds and run the Phase 32.04
# standalone de-emphasis planner. Compile deemph_cd, deemph_riaa,
# deemph_75fm, deemph_50fm, and report_only in Dart; run the real
# FFmpeg 7.1.5 graphs; and assert that:
#   * After deemph_cd on an 8 kHz sine, the 8 kHz peak drops
#     substantially (this box: about 5.62 dB, -22.33 → -27.94 dB
#     when measured as Peak level dB after
#     bandpass=f=8000:width_type=h:w=50).
#   * After deemph_cd on a 1 kHz sine, the 1 kHz peak is
#     essentially held (this box: about 0.006 dB).
#   * Sample rate 48000 and 2 channels are preserved; duration is
#     unchanged with 0-sample error (144000 samples).
#   * report_only PCM is bit-identical to the source.
#   * Graphs are the locked mode=reproduction / type=cd|riaa|75fm|50fm
#     forms. A bare aemphasis is a hard failure (the 7.1.5 defaults
#     are CD reproduction and would change PCM). A highpass stand-in
#     is also a hard failure (it would pull 1 kHz down).
#
# Numeric tolerances (documented here and asserted below):
#   * 8 kHz Peak level dB after the locked bandpass measurement
#     must drop by at least 4.5 dB and at most 7.5 dB (this box
#     is about 5.62 dB).
#   * 1 kHz Peak level dB after the same measurement must change
#     by at most 0.15 dB in magnitude (this box is about 0.006 dB).
#   * Duration must match the source with 0-sample error.
#
# Locked aemphasis syntax on this machine's FFmpeg 7.1.5 (probed
# with `ffmpeg -h filter=aemphasis`):
#   * level_in <double> 0–64, default 1 — this path never emits it.
#   * level_out <double> 0–64, default 1 — this path never emits it.
#   * mode: reproduction (default, 0) | production (1). Apply
#     presets always emit mode=reproduction. production is not an
#     apply preset in this phase.
#   * type: col, emi, bsi, riaa, cd (default, 4), 50fm, 75fm,
#     50kf, 75kf. This phase applies only cd, riaa, 75fm, 50fm.
#   * Timeline enable is supported but never emitted.
#   * Compiled graphs always use the long names mode then type,
#     in that key order, and omit levels:
#     [0:a]aemphasis=mode=reproduction:type=<type>[aem_out]
#   * aemphasis does not change duration.
#   * A production-then-reproduction s16 roundtrip is not
#     bit-identical on this box and is never used as a pass
#     condition.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P32_AEMPHASIS_E2E_DIR:-/tmp/studio_p32_aemphasis}"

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

AEMPHASIS_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=aemphasis 2>&1 || true)"
if ! grep -q "Audio emphasis" <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not describe Audio emphasis" >&2
  exit 1
fi
if ! grep -E -q "^\s+level_in\s+" <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not describe level_in" >&2
  exit 1
fi
if ! grep -E -q "^\s+mode\s+" <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not describe mode" >&2
  exit 1
fi
if ! grep -E -q "^\s+type\s+" <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not describe type" >&2
  exit 1
fi
if ! grep -q "default reproduction" <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not document default reproduction" >&2
  exit 1
fi
if ! grep -q "default cd" <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not document default cd" >&2
  exit 1
fi
if ! grep -q "This filter has support for timeline through the 'enable' option." <<<"${AEMPHASIS_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=aemphasis did not document timeline enable" >&2
  exit 1
fi
echo "aemphasis: level_in/level_out <double> 0–64 (default 1); mode reproduction (default, 0) | production (1); type col/emi/bsi/riaa/cd (default, 4)/50fm/75fm/50kf/75kf"
echo "Locked syntax (probed on 7.1.5): [0:a]aemphasis=mode=reproduction:type=<cd|riaa|75fm|50fm>[aem_out]"
echo "This path never emits a bare aemphasis, enable=, level_in, level_out, highpass, lowpass, treble, bass, equalizer, firequalizer, bandreject, asubcut, loudnorm, dialoguenhance, or room-tone beds, and never uses outdoor_wind_rumble, rumble_cut_*, hiss_cut_*, or hum_notch_* ids."

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

echo "Synthesizing 3.000 s / 48 kHz / 2 ch lavfi sine beds at 8000 Hz and 1000 Hz"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=8000:sample_rate=48000:duration=3,aformat=channel_layouts=stereo" \
  -c:a pcm_s16le "${WORKDIR}/source_8k.wav"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=1000:sample_rate=48000:duration=3,aformat=channel_layouts=stereo" \
  -c:a pcm_s16le "${WORKDIR}/source_1k.wav"

echo "Source 8 kHz bed probe:"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/source_8k.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/compile_aemphasis.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/src/aemphasis/aemphasis_units.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_aemphasis.dart <presetId> <durationSec> '
    '<channelCount> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetId = AemphasisPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final jsonPath = args[3];
  final graphPath = args[4];
  const planner = AemphasisPlanner();
  final plan = planner.plan(
    input: AemphasisInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
    ),
    presetId: presetId,
  );
  if (!plan.isReportOnly && !plan.hasError && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: de-emphasis preset did not produce an aemphasis graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: forged emphasis-detection timestamp (enable=)');
    exit(1);
  }
  for (final forbidden in [
    'highpass',
    'lowpass',
    'treble',
    'bass',
    'equalizer',
    'firequalizer',
    'bandreject',
    'asubcut',
    'loudnorm',
    'dialoguenhance',
    'adeclick',
    'adeclip',
    'acrossfade',
    'afade',
    'adelay',
    'aloop',
    'anoisesrc',
    'level_in',
    'level_out',
    'rhp_out',
    'hlp_out',
    'mhn_out',
    'outdoor_wind_rumble',
    'rumble_cut_40',
    'rumble_cut_80',
    'rumble_cut_120',
    'hiss_cut_8k',
    'hiss_cut_10k',
    'hiss_cut_12k',
    'hum_notch_50',
    'hum_notch_60',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden token $forbidden in graph');
      exit(1);
    }
  }
  if (emitsBareAemphasis(plan.filterGraph)) {
    stderr.writeln('E2E FAIL: graph emits a bare aemphasis (not a no-op)');
    exit(1);
  }
  if (plan.isReportOnly && plan.filterGraph.contains('aemphasis')) {
    stderr.writeln('E2E FAIL: report_only graph must not contain aemphasis');
    exit(1);
  }
  if (plan.preset.id.id == 'outdoor_wind_rumble' ||
      plan.preset.id.id.startsWith('rumble_cut_') ||
      plan.preset.id.id.startsWith('hiss_cut_') ||
      plan.preset.id.id.startsWith('hum_notch_')) {
    stderr.writeln('E2E FAIL: occupied cleanup, rumble, hiss, or hum preset id reused');
    exit(1);
  }
  if (plan.outputLabel != 'aem_out') {
    stderr.writeln('E2E FAIL: output pad must be aem_out, got ${plan.outputLabel}');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesAemphasis=${plan.appliesAemphasis}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('requestedType=${plan.requestedType}');
  stdout.writeln('appliedType=${plan.appliedType}');
  stdout.writeln('requestedMode=${plan.requestedMode}');
  stdout.writeln('appliedMode=${plan.appliedMode}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesAemphasis=${plan.usesAemphasis}');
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
    "${WORKDIR}/compile_aemphasis.dart" \
    "${preset}" "3.0" "2" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "deemph_cd" "cd"
plan_case "deemph_riaa" "riaa"
plan_case "deemph_75fm" "fm75"
plan_case "deemph_50fm" "fm50"
plan_case "report_only" "report"

CD_FILTER="$(tr -d '\n' < "${WORKDIR}/cd.graph")"
RIAA_FILTER="$(tr -d '\n' < "${WORKDIR}/riaa.graph")"
FM75_FILTER="$(tr -d '\n' < "${WORKDIR}/fm75.graph")"
FM50_FILTER="$(tr -d '\n' < "${WORKDIR}/fm50.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "deemph_cd filter: ${CD_FILTER}"
echo "deemph_riaa filter: ${RIAA_FILTER}"
echo "deemph_75fm filter: ${FM75_FILTER}"
echo "deemph_50fm filter: ${FM50_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

EXPECTED_CD='[0:a]aemphasis=mode=reproduction:type=cd[aem_out]'
EXPECTED_RIAA='[0:a]aemphasis=mode=reproduction:type=riaa[aem_out]'
EXPECTED_FM75='[0:a]aemphasis=mode=reproduction:type=75fm[aem_out]'
EXPECTED_FM50='[0:a]aemphasis=mode=reproduction:type=50fm[aem_out]'

if [[ "${CD_FILTER}" != "${EXPECTED_CD}" ]]; then
  echo "E2E FAIL: unexpected deemph_cd graph: ${CD_FILTER}" >&2
  exit 1
fi
if [[ "${RIAA_FILTER}" != "${EXPECTED_RIAA}" ]]; then
  echo "E2E FAIL: unexpected deemph_riaa graph: ${RIAA_FILTER}" >&2
  exit 1
fi
if [[ "${FM75_FILTER}" != "${EXPECTED_FM75}" ]]; then
  echo "E2E FAIL: unexpected deemph_75fm graph: ${FM75_FILTER}" >&2
  exit 1
fi
if [[ "${FM50_FILTER}" != "${EXPECTED_FM50}" ]]; then
  echo "E2E FAIL: unexpected deemph_50fm graph: ${FM50_FILTER}" >&2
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
if grep -q "aemphasis" "${WORKDIR}/report.graph"; then
  echo "E2E FAIL: report_only graph must not contain aemphasis" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/cd.graph" "${WORKDIR}/riaa.graph" \
    "${WORKDIR}/fm75.graph" "${WORKDIR}/fm50.graph"; then
  echo "E2E FAIL: graphs must not emit enable=" >&2
  exit 1
fi
if grep -E -q 'level_in|level_out' "${WORKDIR}/cd.graph" \
    "${WORKDIR}/riaa.graph" "${WORKDIR}/fm75.graph" "${WORKDIR}/fm50.graph"; then
  echo "E2E FAIL: graphs must omit level_in / level_out" >&2
  exit 1
fi
if grep -E -q 'rhp_out|hlp_out|mhn_out' "${WORKDIR}/cd.graph" \
    "${WORKDIR}/riaa.graph" "${WORKDIR}/fm75.graph" "${WORKDIR}/fm50.graph"; then
  echo "E2E FAIL: graphs must not reuse rhp_out, hlp_out, or mhn_out" >&2
  exit 1
fi
if grep -E -q 'highpass|treble|equalizer|dialoguenhance' "${WORKDIR}/cd.graph" \
    "${WORKDIR}/riaa.graph" "${WORKDIR}/fm75.graph" "${WORKDIR}/fm50.graph"; then
  echo "E2E FAIL: graphs must not use a highpass / treble / equalizer / dialoguenhance stand-in" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local src="$2"
  local out="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${src}" \
    -filter_complex "${filter}" -map "[aem_out]" \
    -c:a pcm_s16le \
    "${out}"
}

echo
echo "=== Render deemph_cd on 8 kHz and 1 kHz beds ==="
render_graph "${CD_FILTER}" "${WORKDIR}/source_8k.wav" "${WORKDIR}/cd_8k.wav"
render_graph "${CD_FILTER}" "${WORKDIR}/source_1k.wav" "${WORKDIR}/cd_1k.wav"

echo
echo "=== Smoke-render deemph_riaa / deemph_75fm / deemph_50fm on the 8 kHz bed ==="
render_graph "${RIAA_FILTER}" "${WORKDIR}/source_8k.wav" "${WORKDIR}/riaa_8k.wav"
render_graph "${FM75_FILTER}" "${WORKDIR}/source_8k.wav" "${WORKDIR}/fm75_8k.wav"
render_graph "${FM50_FILTER}" "${WORKDIR}/source_8k.wav" "${WORKDIR}/fm50_8k.wav"

echo
echo "=== Render report_only (no filter, PCM pass-through) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source_8k.wav" \
  -c:a pcm_s16le \
  "${WORKDIR}/report.wav"

probe_wav() {
  local path="$1"
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration \
    -of default=nw=1 "${path}"
}

echo
echo "cd_8k probe:"; probe_wav "${WORKDIR}/cd_8k.wav"
echo "cd_1k probe:"; probe_wav "${WORKDIR}/cd_1k.wav"
echo "report probe:"; probe_wav "${WORKDIR}/report.wav"

python3 - "${WORKDIR}" "${FFMPEG_BIN}" << 'PYASSERT'
import math
import subprocess
import sys
import wave

workdir = sys.argv[1]
ffmpeg = sys.argv[2]
sr_expected = 48000
ch_expected = 2
duration_expected = 3.0
n_expected = 144000
# 8 kHz Peak level dB after bandpass=f=8000:width_type=h:w=50
# must drop by about 5.62 dB on this box (-22.33 → -27.94).
min_8k_drop_db = 4.5
max_8k_drop_db = 7.5
# 1 kHz must be essentially held (this box ~0.006 dB).
max_1k_change_db = 0.15


def read_wav(path):
    with wave.open(path, "r") as w:
        rate = w.getframerate()
        ch = w.getnchannels()
        n = w.getnframes()
        width = w.getsampwidth()
        raw = w.readframes(n)
    if width != 2:
        raise SystemExit(f"E2E FAIL: {path} sample width {width}, expected 2")
    return rate, ch, n, raw


def peak_level_db(path, freq):
    """Peak level dB after a narrow horizontal bandpass around freq.

    This is the measurement that matches the probed 8 kHz figures on
    this box (about -22.33 → -27.94 dB, a 5.62 dB drop).
    """
    proc = subprocess.run(
        [
            ffmpeg,
            "-hide_banner",
            "-i",
            path,
            "-af",
            f"bandpass=f={freq}:width_type=h:w=50,astats=metadata=1:reset=0",
            "-f",
            "null",
            "-",
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
    )
    values = []
    for line in proc.stderr.splitlines():
        if "Peak level dB:" in line:
            values.append(float(line.split("Peak level dB:")[-1].strip()))
    if not values:
        raise SystemExit(f"E2E FAIL: no Peak level dB from astats for {path} @ {freq} Hz")
    return values[-1]


def assert_layout(label, rate, ch, n, expected_n):
    duration = n / rate
    print(f"{label}: rate={rate} ch={ch} n={n} duration={duration:.6f}s")
    if rate != sr_expected or ch != ch_expected:
        print(
            f"E2E FAIL: {label} layout {rate}/{ch}, expected "
            f"{sr_expected}/{ch_expected}",
            file=sys.stderr,
        )
        sys.exit(1)
    if n != expected_n:
        print(
            f"E2E FAIL: {label} sample count {n} is not exactly {expected_n} "
            f"(0-sample duration error required)",
            file=sys.stderr,
        )
        sys.exit(1)
    return duration


src8_rate, src8_ch, src8_n, src8_raw = read_wav(f"{workdir}/source_8k.wav")
if src8_n != n_expected or src8_rate != sr_expected or src8_ch != ch_expected:
    print(
        f"E2E FAIL: source_8k layout {src8_rate}/{src8_ch}/{src8_n}, "
        f"expected {sr_expected}/{ch_expected}/{n_expected}",
        file=sys.stderr,
    )
    sys.exit(1)
src8_duration = src8_n / src8_rate
src8_db = peak_level_db(f"{workdir}/source_8k.wav", 8000)
print(
    f"source_8k: rate={src8_rate} ch={src8_ch} n={src8_n} "
    f"duration={src8_duration:.6f}s peak(8kHz)={src8_db:.3f} dB"
)

out8_rate, out8_ch, out8_n, _ = read_wav(f"{workdir}/cd_8k.wav")
assert_layout("deemph_cd 8 kHz", out8_rate, out8_ch, out8_n, src8_n)
out8_db = peak_level_db(f"{workdir}/cd_8k.wav", 8000)
drop_8k = src8_db - out8_db
print(
    f"deemph_cd 8 kHz: src={src8_db:.3f} dB out={out8_db:.3f} dB "
    f"drop={drop_8k:.3f} dB (expect about 5.62 dB, -22.33 → -27.94)"
)
if not (min_8k_drop_db <= drop_8k <= max_8k_drop_db):
    print(
        f"E2E FAIL: deemph_cd 8 kHz drop {drop_8k:.3f} dB is outside "
        f"{min_8k_drop_db:.1f}..{max_8k_drop_db:.1f} dB "
        f"(a bare default aemphasis is not a no-op, and highpass is not a stand-in)",
        file=sys.stderr,
    )
    sys.exit(1)

src1_rate, src1_ch, src1_n, _ = read_wav(f"{workdir}/source_1k.wav")
assert_layout("source_1k", src1_rate, src1_ch, src1_n, n_expected)
src1_db = peak_level_db(f"{workdir}/source_1k.wav", 1000)
out1_rate, out1_ch, out1_n, _ = read_wav(f"{workdir}/cd_1k.wav")
assert_layout("deemph_cd 1 kHz", out1_rate, out1_ch, out1_n, src1_n)
out1_db = peak_level_db(f"{workdir}/cd_1k.wav", 1000)
delta_1k = out1_db - src1_db
print(
    f"deemph_cd 1 kHz: src={src1_db:.3f} dB out={out1_db:.3f} dB "
    f"delta={delta_1k:.3f} dB (expect about 0.006 dB hold)"
)
if abs(delta_1k) > max_1k_change_db:
    print(
        f"E2E FAIL: deemph_cd 1 kHz changed by {delta_1k:.3f} dB, "
        f"exceeds {max_1k_change_db:.2f} dB "
        f"(1 kHz must be held; a highpass stand-in is not this path)",
        file=sys.stderr,
    )
    sys.exit(1)

# Optional smoke: other apply presets must change the 8 kHz bed
# (not identity) and preserve layout, without being used as the
# CD pass condition.
for label, path in (
    ("deemph_riaa", f"{workdir}/riaa_8k.wav"),
    ("deemph_75fm", f"{workdir}/fm75_8k.wav"),
    ("deemph_50fm", f"{workdir}/fm50_8k.wav"),
):
    rate, ch, n, raw = read_wav(path)
    assert_layout(label, rate, ch, n, src8_n)
    if raw == src8_raw:
        print(
            f"E2E FAIL: {label} PCM is bit-identical to the 8 kHz source "
            f"(apply graphs must change PCM; report_only is the no-op path)",
            file=sys.stderr,
        )
        sys.exit(1)
    print(f"{label}: 8 kHz bed layout preserved and PCM changed")

rep_rate, rep_ch, rep_n, rep_raw = read_wav(f"{workdir}/report.wav")
assert_layout("report_only", rep_rate, rep_ch, rep_n, src8_n)
if rep_raw != src8_raw:
    print(
        "E2E FAIL: report_only PCM is not bit-identical to the 8 kHz source "
        "(a bare aemphasis is not report_only and would change PCM)",
        file=sys.stderr,
    )
    sys.exit(1)
print("report_only: PCM is bit-identical to source_8k")

print(
    "summary: deemph_cd preserves 48000 Hz / 2 ch / 144000 samples (0-sample "
    f"duration error); 8 kHz {src8_db:.3f} → {out8_db:.3f} dB "
    f"(drop {drop_8k:.3f} dB); 1 kHz {src1_db:.3f} → {out1_db:.3f} dB "
    f"(delta {delta_1k:.3f} dB); report_only PCM bit-identical"
)
print(
    f"MEASURED 8kHz_src_dB={src8_db:.6f} 8kHz_out_dB={out8_db:.6f} "
    f"8kHz_drop_dB={drop_8k:.6f} 1kHz_src_dB={src1_db:.6f} "
    f"1kHz_out_dB={out1_db:.6f} 1kHz_delta_dB={delta_1k:.6f} "
    f"samples={out8_n} rate={out8_rate} channels={out8_ch}"
)
PYASSERT

echo
echo "E2E OK"
