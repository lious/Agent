#!/usr/bin/env bash
# Join two 1.000 s 48 kHz tones (1000 Hz ending at +1, 400 Hz starting
# at -1) with the Phase 24.04 editorial-join planner. Compile
# jump_cut_soft (10 ms equal-power acrossfade) and hard_cut_report
# (concat, no fade) in Dart; run the real FFmpeg 7.1.5 graphs; and
# assert duration error plus a reduced seam click for the fade preset
# versus the unsmoothed hard cut. hard_cut_report must keep the click
# and must not emit afade/acrossfade.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P24_EDIT_JOIN_SMOOTH_E2E_DIR:-/tmp/studio_p24_edit_join_smooth_e2e}"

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

ACROSSFADE_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=acrossfade 2>&1 || true)"
AFADE_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=afade 2>&1 || true)"
if ! grep -q "overlap" <<<"${ACROSSFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=acrossfade did not describe overlap" >&2
  exit 1
fi
if grep -E -q "^\s+(n|inputs)\s+" <<<"${ACROSSFADE_HELP}"; then
  echo "E2E FAIL: unexpected n/inputs option on this acrossfade binary" >&2
  exit 1
fi
if ! grep -q "set fade duration" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade did not describe duration" >&2
  exit 1
fi
echo "acrossfade: two inputs, d is a duration (seconds), o=1 overlaps, curves include tri and hsin"
echo "afade: d is a duration (seconds); this E2E uses acrossfade for the overlap itself"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
n = sr  # 1.000 s

# 1000 Hz ending at +1.0; 400 Hz starting at -1.0 so the unsmoothed
# join is a full-scale polarity flip (click of 2.0).
t_end = (n - 1) / sr
phi_left = math.pi / 2 - 2 * math.pi * 1000 * t_end
left = [math.sin(2 * math.pi * 1000 * (i / sr) + phi_left) for i in range(n)]
phi_right = -math.pi / 2
right = [math.sin(2 * math.pi * 400 * (i / sr) + phi_right) for i in range(n)]
if abs(left[-1] - 1.0) > 1e-9 or abs(right[0] + 1.0) > 1e-9:
    raise SystemExit(f"phase setup failed: left_end={left[-1]} right_start={right[0]}")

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

write(f"{workdir}/left.wav", left)
write(f"{workdir}/right.wav", right)
print(f"synthesized 1.000 s 48 kHz tones; unsmoothed jump={right[0] - left[-1]}")
PYGEN

echo "Left (1000 Hz) / right (400 Hz) probes:"
for wav in left.wav right.wav; do
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name \
    -show_entries format=duration,size \
    -of default=nw=1 "${WORKDIR}/${wav}"
done

for wav in left.wav right.wav; do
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

cat > "${WORKDIR}/compile_edit_join_smooth.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_edit_join_smooth.dart <presetId> <incoming> <outgoing> '
    '[peak] [click] <plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 5 && args.length != 7) {
    usage();
    exit(2);
  }
  final presetId = EditJoinSmoothPresetId.fromId(args[0]);
  final incoming = double.parse(args[1]);
  final outgoing = double.parse(args[2]);
  var jsonPath = args[3];
  var graphPath = args[4];
  double? peak;
  double? click;
  if (args.length == 7) {
    peak = double.parse(args[3]);
    click = double.parse(args[4]);
    jsonPath = args[5];
    graphPath = args[6];
  }
  const planner = EditJoinSmoothPlanner();
  final plan = planner.plan(
    input: EditJoinSmoothInput.twoWindows(
      incomingDurationSec: incoming,
      outgoingDurationSec: outgoing,
      measuredSeamPeaks: peak == null ? null : <double?>[peak],
      measuredSeamClicks: click == null ? null : <double?>[click],
    ),
    presetId: presetId,
  );
  if (plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: planner did not produce a join graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('canSmooth=${plan.canSmooth}');
  stdout.writeln('isHardCutReport=${plan.isHardCutReport}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('durationToleranceSec=${plan.durationToleranceSec}');
  stdout.writeln('appliedCrossfadeSec=${plan.joins.first.appliedCrossfadeSec}');
  stdout.writeln('fadeCurve=${plan.joins.first.fadeCurve.id}');
  stdout.writeln('ffmpegCurve=${plan.joins.first.ffmpegCurve}');
  stdout.writeln('seamTimeSec=${plan.joins.first.seamTimeSec}');
  stdout.writeln('reportedSeamPeak=${plan.joins.first.reportedSeamPeak}');
  stdout.writeln('reportedSeamClick=${plan.joins.first.reportedSeamClick}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('outputLabel=${plan.outputLabel}');
  stdout.writeln('filterGraph=${plan.filterGraph}');
  stdout.writeln(
    'warnings=${plan.warnings.map((w) => w.code).join(",")}',
  );
}
DART

plan_case() {
  local preset="$1"
  local label="$2"
  shift 2
  echo
  echo "=== Plan ${preset} ==="
  (cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
    "${WORKDIR}/compile_edit_join_smooth.dart" \
    "${preset}" "1.0" "1.0" "$@" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "jump_cut_soft" "jump"
plan_case "hard_cut_report" "hard" "1.0" "2.0"

JUMP_FILTER="$(tr -d '\n' < "${WORKDIR}/jump.graph")"
HARD_FILTER="$(tr -d '\n' < "${WORKDIR}/hard.graph")"
echo
echo "jump_cut_soft filter: ${JUMP_FILTER}"
echo "hard_cut_report filter: ${HARD_FILTER}"

if [[ "${JUMP_FILTER}" != "[0:a][1:a]acrossfade=d=0.01:o=1:c1=hsin:c2=hsin[ejs_out]" ]]; then
  echo "E2E FAIL: unexpected jump_cut_soft graph: ${JUMP_FILTER}" >&2
  exit 1
fi
if [[ "${HARD_FILTER}" != "[0:a][1:a]concat=n=2:v=0:a=1[ejs_out]" ]]; then
  echo "E2E FAIL: unexpected hard_cut_report graph: ${HARD_FILTER}" >&2
  exit 1
fi
if grep -E -q 'acrossfade|afade' "${WORKDIR}/hard.graph"; then
  echo "E2E FAIL: hard_cut_report graph must not contain acrossfade or afade" >&2
  exit 1
fi
if ! grep -q "hard_cut_no_fade" "${WORKDIR}/hard.plan.log"; then
  echo "E2E FAIL: hard_cut_report plan missing hard_cut_no_fade warning" >&2
  exit 1
fi

render_case() {
  local label="$1"
  local filter="$2"
  echo
  echo "=== Render ${label} ==="
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/left.wav" -i "${WORKDIR}/right.wav" \
    -filter_complex "${filter}" -map "[ejs_out]" \
    -ar 48000 -ac 1 -c:a pcm_s16le \
    "${WORKDIR}/${label}.wav"
  "${FFPROBE_BIN}" -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,duration_ts \
    -show_entries format=duration \
    -of default=nw=1 "${WORKDIR}/${label}.wav"
}

render_case "jump" "${JUMP_FILTER}"
render_case "hard" "${HARD_FILTER}"

python3 - "${WORKDIR}" << 'PYASSERT'
import struct, sys, wave

workdir = sys.argv[1]

def load(path):
    with wave.open(path) as w:
        assert w.getnchannels() == 1, w.getnchannels()
        assert w.getframerate() == 48000, w.getframerate()
        n = w.getnframes()
        raw = w.readframes(n)
        samples = [struct.unpack_from("<h", raw, i * 2)[0] / 32767.0 for i in range(n)]
        return 48000, samples

def click_around(samples, sr, t, window=0.010):
    a = max(1, int(round((t - window) * sr)))
    b = min(len(samples) - 1, int(round((t + window) * sr)))
    peak = max(abs(x) for x in samples[a : b + 1])
    click = max(abs(samples[i] - samples[i - 1]) for i in range(a, b + 1))
    return peak, click, a, b, len(samples) / sr

sr, jump = load(f"{workdir}/jump.wav")
_, hard = load(f"{workdir}/hard.wav")

jump_dur = len(jump) / sr
hard_dur = len(hard) / sr
print(f"jump duration={jump_dur:.6f}s samples={len(jump)} expected=1.990")
print(f"hard duration={hard_dur:.6f}s samples={len(hard)} expected=2.000")

if abs(jump_dur - 1.990) > 0.005:
    print(f"E2E FAIL: jump_cut_soft duration {jump_dur} outside 1.990 ± 0.005", file=sys.stderr)
    sys.exit(1)
if abs(hard_dur - 2.000) > 0.005:
    print(f"E2E FAIL: hard_cut_report duration {hard_dur} outside 2.000 ± 0.005", file=sys.stderr)
    sys.exit(1)
if len(jump) != 95520:
    print(f"E2E FAIL: jump_cut_soft sample count {len(jump)} != 95520", file=sys.stderr)
    sys.exit(1)
if len(hard) != 96000:
    print(f"E2E FAIL: hard_cut_report sample count {len(hard)} != 96000", file=sys.stderr)
    sys.exit(1)

jump_peak, jump_click, *_ = click_around(jump, sr, 0.995, 0.015)
hard_peak, hard_click, *_ = click_around(hard, sr, 1.000, 0.015)
# Exact hard-cut sample.
i = sr
hard_delta = hard[i] - hard[i - 1]
print(f"jump seam peak={jump_peak:.6f} click={jump_click:.6f}")
print(f"hard seam peak={hard_peak:.6f} click={hard_click:.6f} exact_delta={hard_delta:.6f}")

if hard_click < 1.5:
    print(f"E2E FAIL: hard_cut_report seam click {hard_click} should remain high", file=sys.stderr)
    sys.exit(1)
if jump_click >= hard_click * 0.25:
    print(
        f"E2E FAIL: jump_cut_soft click {jump_click} was not reduced vs hard {hard_click}",
        file=sys.stderr,
    )
    sys.exit(1)
if jump_click >= 0.5:
    print(f"E2E FAIL: jump_cut_soft click {jump_click} still looks like a hard cut", file=sys.stderr)
    sys.exit(1)

print("duration, sample-count, and seam-click assertions passed")
PYASSERT

echo
echo "E2E OK"
