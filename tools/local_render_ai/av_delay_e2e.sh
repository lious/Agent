#!/usr/bin/env bash
# Synthesize a 1.000 s 48 kHz stereo impulse (click at sample 0), then
# run the Phase 28.04 generic A/V delay planner. Compile
# audio_lag_40ms, audio_lag_80ms, stereo_uniform_20ms, and
# report_only in Dart; run the real FFmpeg 7.1.5 graphs; and assert
# that the first peak shifts by the requested milliseconds within
# the documented 1.0 ms tolerance, that channel count and sample
# rate are preserved, and that report_only does not change PCM.
#
# Locked adelay syntax on this machine's FFmpeg 7.1.5 (probed; the
# short help only documents `delays` and `all`, not `|` or `ms`):
#   * Bare numbers are milliseconds; an `ms` suffix is optional and
#     also milliseconds. This planner always writes `ms`.
#   * `S` is samples; `s` is seconds. Not used here.
#   * Channel lists use `|`. `all=1` applies the last listed delay
#     to remaining channels. Without `all=1`, unspecified channels
#     are not delayed.
#   * Compiled uniform graphs look like:
#     [0:a]adelay=delays=40.0ms:all=1[avd_out]
#   * Output duration grows by the maximum applied delay.
#   * Negative delays are rejected by 7.1.5 and are out of scope.
# The planner itself never launches FFmpeg; only this script does.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P28_AV_DELAY_E2E_DIR:-/tmp/studio_p28_av_delay_e2e}"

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

ADELAY_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=adelay 2>&1 || true)"
if ! grep -q "Delay one or more audio channels" <<<"${ADELAY_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adelay did not describe channel delay" >&2
  exit 1
fi
if ! grep -E -q "^\s+delays\s+" <<<"${ADELAY_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adelay did not describe delays" >&2
  exit 1
fi
if ! grep -E -q "^\s+all\s+" <<<"${ADELAY_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=adelay did not describe all" >&2
  exit 1
fi
echo "adelay: delays <string>; all <boolean> (default false)"
echo "Locked syntax (probed on 7.1.5): delays=<n>ms or delays=<n>ms|<n>ms; all=1 applies last delay to remaining channels; bare numbers are milliseconds; ms suffix optional-and-used; S=samples; s=seconds"
echo "This path compiles adelay only; it does not emit acrossfade, afade, adeclick, adeclip, loudnorm, highpass, limiter, or room-tone beds"
echo "Compensation direction: positive audio delay shifts audio later than picture (talk-track waits for a late picture path). Negative delay is out of scope."

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import struct, sys, wave

workdir = sys.argv[1]
sr = 48000
duration = 1.0
n = int(sr * duration)
# 1-sample impulse at t=0 on both stereo channels, then silence.
left = [0.0] * n
right = [0.0] * n
left[0] = 0.95
right[0] = 0.95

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
    f"synthesized {duration:.3f} s 48 kHz stereo impulse at sample 0; "
    f"samples={n}"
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

cat > "${WORKDIR}/compile_av_delay.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_av_delay.dart <presetId> <durationSec> '
    '<channelCount> <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5) {
    usage();
    exit(2);
  }
  final presetId = AvDelayPresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final channelCount = int.parse(args[2]);
  final jsonPath = args[3];
  final graphPath = args[4];
  const planner = AvDelayPlanner();
  final plan = planner.plan(
    input: AvDelayInput(
      durationSec: durationSec,
      sampleRateHz: 48000,
      channelCount: channelCount,
    ),
    presetId: presetId,
  );
  if (!plan.isReportOnly && !plan.hasError && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: delay preset did not produce an adelay graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: forged A/V offset detection timestamp (enable=)');
    exit(1);
  }
  for (final forbidden in [
    'acrossfade',
    'afade',
    'adeclick',
    'adeclip',
    'loudnorm',
    'highpass',
    'limiter',
    'aloop',
    'atrim',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden filter $forbidden in graph');
      exit(1);
    }
  }
  if (plan.filterGraph.contains('adelay=0') ||
      plan.filterGraph.contains('delays=0ms') ||
      plan.filterGraph.contains('delays=0.0ms')) {
    stderr.writeln('E2E FAIL: silent no-op adelay=0 is not allowed');
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesDelay=${plan.appliesDelay}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('shiftToleranceSec=${plan.shiftToleranceSec}');
  stdout.writeln('appliedDelaysMs=${plan.appliedDelaysMs.join("|")}');
  stdout.writeln('appliedMaxDelayMs=${plan.appliedMaxDelayMs}');
  stdout.writeln('usesAll=${plan.usesAll}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesAdelay=${plan.usesAdelay}');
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
    "${WORKDIR}/compile_av_delay.dart" \
    "${preset}" "1.0" "2" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "audio_lag_40ms" "lag40"
plan_case "audio_lag_80ms" "lag80"
plan_case "stereo_uniform_20ms" "stereo20"
plan_case "report_only" "report"

LAG40_FILTER="$(tr -d '\n' < "${WORKDIR}/lag40.graph")"
LAG80_FILTER="$(tr -d '\n' < "${WORKDIR}/lag80.graph")"
STEREO20_FILTER="$(tr -d '\n' < "${WORKDIR}/stereo20.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "audio_lag_40ms filter: ${LAG40_FILTER}"
echo "audio_lag_80ms filter: ${LAG80_FILTER}"
echo "stereo_uniform_20ms filter: ${STEREO20_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

EXPECTED_LAG40='[0:a]adelay=delays=40.0ms:all=1[avd_out]'
EXPECTED_LAG80='[0:a]adelay=delays=80.0ms:all=1[avd_out]'
EXPECTED_STEREO20='[0:a]adelay=delays=20.0ms:all=1[avd_out]'

if [[ "${LAG40_FILTER}" != "${EXPECTED_LAG40}" ]]; then
  echo "E2E FAIL: unexpected audio_lag_40ms graph: ${LAG40_FILTER}" >&2
  exit 1
fi
if [[ "${LAG80_FILTER}" != "${EXPECTED_LAG80}" ]]; then
  echo "E2E FAIL: unexpected audio_lag_80ms graph: ${LAG80_FILTER}" >&2
  exit 1
fi
if [[ "${STEREO20_FILTER}" != "${EXPECTED_STEREO20}" ]]; then
  echo "E2E FAIL: unexpected stereo_uniform_20ms graph: ${STEREO20_FILTER}" >&2
  exit 1
fi
if [[ -n "${REPORT_FILTER}" ]]; then
  echo "E2E FAIL: report_only graph must be empty, got: ${REPORT_FILTER}" >&2
  exit 1
fi
if ! grep -q "report_only_no_delay" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_delay warning" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/lag40.graph" "${WORKDIR}/lag80.graph" \
    "${WORKDIR}/stereo20.graph"; then
  echo "E2E FAIL: graphs must not forge A/V offset detection timestamps" >&2
  exit 1
fi

render_graph() {
  local filter="$1"
  local out="$2"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/source.wav" \
    -filter_complex "${filter}" -map "[avd_out]" \
    -ar 48000 -ac 2 -c:a pcm_s16le \
    "${out}"
}

echo
echo "=== Render audio_lag_40ms ==="
render_graph "${LAG40_FILTER}" "${WORKDIR}/lag40.wav"

echo
echo "=== Render audio_lag_80ms ==="
render_graph "${LAG80_FILTER}" "${WORKDIR}/lag80.wav"

echo
echo "=== Render stereo_uniform_20ms ==="
render_graph "${STEREO20_FILTER}" "${WORKDIR}/stereo20.wav"

echo
echo "=== Render report_only (no adelay filter) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source.wav" \
  -ar 48000 -ac 2 -c:a pcm_s16le \
  "${WORKDIR}/report.wav"

echo "Delayed probes:"
for label in lag40 lag80 stereo20 report; do
  echo "--- ${label} ---"
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration \
    -of default=nw=1 "${WORKDIR}/${label}.wav"
done

python3 - "${WORKDIR}" << 'PYASSERT'
import struct, sys, wave

workdir = sys.argv[1]
sr = 48000
tolerance_sec = 0.001  # documented 1.0 ms inclusive shift window
source_n = sr * 1

def read_wav(path):
    with wave.open(path, "r") as w:
        channels = w.getnchannels()
        width = w.getsampwidth()
        rate = w.getframerate()
        n = w.getnframes()
        raw = w.readframes(n)
    if width != 2:
        print(f"E2E FAIL: {path} sample width {width} != 2", file=sys.stderr)
        sys.exit(1)
    return rate, channels, n, raw

def first_peak_ms(raw, channels, rate, channel):
    count = len(raw) // 2
    vals = struct.unpack("<" + "h" * count, raw)
    chan = vals[channel::channels]
    peak_i = max(range(len(chan)), key=lambda i: abs(chan[i]))
    first_nz = next((i for i, v in enumerate(chan) if v != 0), None)
    if first_nz is None:
        print(f"E2E FAIL: channel {channel} is silent", file=sys.stderr)
        sys.exit(1)
    return first_nz * 1000.0 / rate, peak_i * 1000.0 / rate, chan[peak_i]

src_rate, src_ch, src_n, src_raw = read_wav(f"{workdir}/source.wav")
if src_rate != sr or src_ch != 2 or src_n != source_n:
    print(
        f"E2E FAIL: source layout {src_rate}/{src_ch}/{src_n}",
        file=sys.stderr,
    )
    sys.exit(1)

cases = (
    ("lag40", 40.0, 1.04),
    ("lag80", 80.0, 1.08),
    ("stereo20", 20.0, 1.02),
)

src_nz, src_peak, _ = first_peak_ms(src_raw, src_ch, src_rate, 0)
print(
    f"source first-nonzero={src_nz:.4f} ms peak={src_peak:.4f} ms "
    f"(expect 0.0000)"
)

for name, expected_ms, expected_dur in cases:
    rate, ch, n, raw = read_wav(f"{workdir}/{name}.wav")
    if rate != sr:
        print(f"E2E FAIL: {name} sample rate {rate} != {sr}", file=sys.stderr)
        sys.exit(1)
    if ch != 2:
        print(f"E2E FAIL: {name} channels {ch} != 2", file=sys.stderr)
        sys.exit(1)
    duration = n / rate
    if abs(duration - expected_dur) > 0.002:
        print(
            f"E2E FAIL: {name} duration {duration:.6f} s != {expected_dur:.3f} s",
            file=sys.stderr,
        )
        sys.exit(1)
    for channel in (0, 1):
        nz_ms, peak_ms, peak = first_peak_ms(raw, ch, rate, channel)
        shift_error = abs(peak_ms - expected_ms)
        print(
            f"{name} ch{channel}: first-nonzero={nz_ms:.4f} ms "
            f"peak={peak_ms:.4f} ms peak_val={peak} "
            f"(expect {expected_ms:.1f} ms, err={shift_error:.4f} ms, "
            f"tol={tolerance_sec * 1000:.1f} ms)"
        )
        if shift_error > tolerance_sec * 1000.0:
            print(
                f"E2E FAIL: {name} ch{channel} peak shift {peak_ms:.4f} ms "
                f"not within {tolerance_sec * 1000:.1f} ms of {expected_ms:.1f}",
                file=sys.stderr,
            )
            sys.exit(1)
        if abs(nz_ms - expected_ms) > tolerance_sec * 1000.0:
            print(
                f"E2E FAIL: {name} ch{channel} first-nonzero {nz_ms:.4f} ms "
                f"not within {tolerance_sec * 1000:.1f} ms of {expected_ms:.1f}",
                file=sys.stderr,
            )
            sys.exit(1)

rep_rate, rep_ch, rep_n, rep_raw = read_wav(f"{workdir}/report.wav")
if rep_rate != sr or rep_ch != 2:
    print(
        f"E2E FAIL: report_only layout {rep_rate}/{rep_ch}",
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
    "peak-shift, first-nonzero, duration, channel/rate, and "
    "report_only PCM assertions passed"
)
print(
    "summary: lag40/lag80/stereo20 first peaks at 40/80/20 ms "
    f"within {tolerance_sec * 1000:.1f} ms; both stereo channels delayed; "
    "sample rate 48000 Hz and 2 channels preserved; "
    "report_only PCM bit-identical to source"
)
PYASSERT

echo
echo "E2E OK"
