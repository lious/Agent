#!/usr/bin/env bash
# Synthesize a 3.000 s 48 kHz 1000 Hz constant-amplitude sine, then run
# the Phase 27.04 program bookend afade planner. Compile
# soft_hsin_inout (chained in+out), music_exp_out (out-only), and
# report_only (empty graph) in Dart; run the real FFmpeg 7.1.5 graphs;
# and assert that bookend envelopes drop at the ends while the mid
# section peak and fundamental frequency are preserved, and that
# report_only does not change PCM.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P27_BOOKEND_AFADE_E2E_DIR:-/tmp/studio_p27_bookend_afade_e2e}"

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

AFADE_HELP="$("${FFMPEG_BIN}" -hide_banner -h filter=afade 2>&1 || true)"
if ! grep -q "Fade in/out input audio" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade did not describe fade in/out" >&2
  exit 1
fi
if ! grep -E -q "^\s+type\s+" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade did not describe type" >&2
  exit 1
fi
if ! grep -E -q "^\s+start_time\s+" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade did not describe start_time" >&2
  exit 1
fi
if ! grep -E -q "^\s+duration\s+" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade did not describe duration" >&2
  exit 1
fi
if ! grep -E -q "^\s+curve\s+" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade did not describe curve" >&2
  exit 1
fi
if ! grep -q "hsin" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade missing hsin curve" >&2
  exit 1
fi
if ! grep -q "tri" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade missing tri curve" >&2
  exit 1
fi
if ! grep -q "exp" <<<"${AFADE_HELP}"; then
  echo "E2E FAIL: ffmpeg -h filter=afade missing exp curve" >&2
  exit 1
fi
echo "afade: type/t in|out; start_time/st; duration/d; start_sample/ss; nb_samples/ns; curve includes tri/hsin/exp/qsin/log (default tri)"
echo "This path compiles afade only; it does not emit acrossfade, adeclick, adeclip, loudnorm, limiter, adelay, or room-tone beds"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

python3 - "${WORKDIR}" << 'PYGEN'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
duration = 3.0
n = int(sr * duration)
amp = 0.80
freq = 1000.0

samples = [amp * math.sin(2 * math.pi * freq * (i / sr)) for i in range(n)]

def write(path, frames):
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        packed = b"".join(
            struct.pack("<h", max(-32767, min(32767, int(round(s * 32767)))))
            for s in frames
        )
        w.writeframes(packed)

write(f"{workdir}/source.wav", samples)
print(
    f"synthesized {duration:.3f} s 48 kHz {freq:.0f} Hz sine @ amp={amp:.2f}; "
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

cat > "${WORKDIR}/compile_bookend_afade.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_bookend_afade.dart <presetId> <durationSec> '
    '<plan.json> <graph.txt>',
  );
}

void main(List<String> args) {
  if (args.length != 4) {
    usage();
    exit(2);
  }
  final presetId = BookendAfadePresetId.fromId(args[0]);
  final durationSec = double.parse(args[1]);
  final jsonPath = args[2];
  final graphPath = args[3];
  const planner = BookendAfadePlanner();
  final plan = planner.plan(
    input: BookendAfadeInput(durationSec: durationSec, sampleRateHz: 48000),
    presetId: presetId,
  );
  if (!plan.isReportOnly && !plan.hasError && plan.filterGraph.isEmpty) {
    stderr.writeln('E2E FAIL: fade preset did not produce an afade graph');
    stderr.writeln(plan.toCanonicalJson());
    exit(1);
  }
  if (plan.filterGraph.contains('enable=')) {
    stderr.writeln('E2E FAIL: forged fade-detection timestamp (enable=)');
    exit(1);
  }
  for (final forbidden in [
    'acrossfade',
    'adeclick',
    'adeclip',
    'loudnorm',
    'limiter',
    'adelay',
    'aloop',
  ]) {
    if (plan.filterGraph.contains(forbidden)) {
      stderr.writeln('E2E FAIL: forbidden filter $forbidden in graph');
      exit(1);
    }
  }
  File(jsonPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
  File(graphPath).writeAsStringSync('${plan.filterGraph}\n');
  stdout.writeln('preset=${plan.preset.id.id}');
  stdout.writeln('appliesFade=${plan.appliesFade}');
  stdout.writeln('isReportOnly=${plan.isReportOnly}');
  stdout.writeln('hasError=${plan.hasError}');
  stdout.writeln('errorCode=${plan.errorCode}');
  stdout.writeln('expectedOutputDurationSec=${plan.expectedOutputDurationSec}');
  stdout.writeln('durationToleranceSec=${plan.durationToleranceSec}');
  stdout.writeln('appliedFadeInSec=${plan.appliedFadeInSec}');
  stdout.writeln('appliedFadeOutSec=${plan.appliedFadeOutSec}');
  stdout.writeln('fadeOutStartSec=${plan.fadeOutStartSec}');
  stdout.writeln('curve=${plan.curve.ffmpegName}');
  stdout.writeln('usesFilterComplex=${plan.usesFilterComplex}');
  stdout.writeln('usesAfade=${plan.usesAfade}');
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
    "${WORKDIR}/compile_bookend_afade.dart" \
    "${preset}" "3.0" \
    "${WORKDIR}/${label}.json" "${WORKDIR}/${label}.graph") \
    | tee "${WORKDIR}/${label}.plan.log"
}

plan_case "soft_hsin_inout" "soft"
plan_case "music_exp_out" "music"
plan_case "report_only" "report"

SOFT_FILTER="$(tr -d '\n' < "${WORKDIR}/soft.graph")"
MUSIC_FILTER="$(tr -d '\n' < "${WORKDIR}/music.graph")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report.graph")"
echo
echo "soft_hsin_inout filter: ${SOFT_FILTER}"
echo "music_exp_out filter: ${MUSIC_FILTER}"
echo "report_only filter: '${REPORT_FILTER}'"

EXPECTED_SOFT='[0:a]afade=type=in:start_time=0.0:duration=0.5:curve=hsin,afade=type=out:start_time=2.5:duration=0.5:curve=hsin[ba_out]'
EXPECTED_MUSIC='[0:a]afade=type=out:start_time=1.5:duration=1.5:curve=exp[ba_out]'

if [[ "${SOFT_FILTER}" != "${EXPECTED_SOFT}" ]]; then
  echo "E2E FAIL: unexpected soft_hsin_inout graph: ${SOFT_FILTER}" >&2
  exit 1
fi
if [[ "${MUSIC_FILTER}" != "${EXPECTED_MUSIC}" ]]; then
  echo "E2E FAIL: unexpected music_exp_out graph: ${MUSIC_FILTER}" >&2
  exit 1
fi
if [[ -n "${REPORT_FILTER}" ]]; then
  echo "E2E FAIL: report_only graph must be empty, got: ${REPORT_FILTER}" >&2
  exit 1
fi
if ! grep -q "report_only_no_fade" "${WORKDIR}/report.plan.log"; then
  echo "E2E FAIL: report_only plan missing report_only_no_fade warning" >&2
  exit 1
fi
if grep -q "enable=" "${WORKDIR}/soft.graph" "${WORKDIR}/music.graph"; then
  echo "E2E FAIL: graphs must not forge fade-detection timestamps" >&2
  exit 1
fi

echo
echo "=== Render soft_hsin_inout ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source.wav" \
  -filter_complex "${SOFT_FILTER}" -map "[ba_out]" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/soft.wav"

echo
echo "=== Render music_exp_out ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source.wav" \
  -filter_complex "${MUSIC_FILTER}" -map "[ba_out]" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/music.wav"

echo
echo "=== Render report_only (no fade filter) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source.wav" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/report.wav"

python3 - "${WORKDIR}" << 'PYASSERT'
import math, struct, sys, wave

workdir = sys.argv[1]
sr = 48000
freq = 1000.0
n_expected = sr * 3

def read_wav(path):
    with wave.open(path, "r") as w:
        assert w.getnchannels() == 1
        assert w.getsampwidth() == 2
        assert w.getframerate() == sr
        raw = w.readframes(w.getnframes())
    samples = [
        struct.unpack_from("<h", raw, i)[0] / 32767.0
        for i in range(0, len(raw), 2)
    ]
    return samples

def peak_abs(samples):
    return max(abs(x) for x in samples) if samples else 0.0

def rms(samples):
    if not samples:
        return 0.0
    return math.sqrt(sum(x * x for x in samples) / len(samples))

def peak_frequency(samples, sample_rate):
    n = len(samples)
    windowed = [
        samples[i] * (0.5 - 0.5 * math.cos(2 * math.pi * i / max(n - 1, 1)))
        for i in range(n)
    ]
    # DFT magnitude around expected 1000 Hz
    best_f = 0.0
    best_mag = -1.0
    for f in range(980, 1021):
        re = 0.0
        im = 0.0
        w = 2 * math.pi * f / sample_rate
        for i, x in enumerate(windowed):
            re += x * math.cos(w * i)
            im -= x * math.sin(w * i)
        mag = math.hypot(re, im)
        if mag > best_mag:
            best_mag = mag
            best_f = float(f)
    return best_f, best_mag

source = read_wav(f"{workdir}/source.wav")
soft = read_wav(f"{workdir}/soft.wav")
music = read_wav(f"{workdir}/music.wav")
report = read_wav(f"{workdir}/report.wav")

for name, samples in (
    ("source", source),
    ("soft", soft),
    ("music", music),
    ("report", report),
):
    if len(samples) != n_expected:
        print(
            f"E2E FAIL: {name} sample count {len(samples)} != {n_expected}",
            file=sys.stderr,
        )
        sys.exit(1)

# Windows: first/last 80 ms for envelope; mid 200 ms around 1.5 s
win = int(0.080 * sr)
mid_start = int(1.40 * sr)
mid_end = int(1.60 * sr)

src_start = peak_abs(source[:win])
src_end = peak_abs(source[-win:])
src_mid = peak_abs(source[mid_start:mid_end])

soft_start = peak_abs(soft[:win])
soft_end = peak_abs(soft[-win:])
soft_mid = peak_abs(soft[mid_start:mid_end])

music_start = peak_abs(music[:win])
music_end = peak_abs(music[-win:])
music_mid = peak_abs(music[mid_start:mid_end])

print(
    f"source peaks start={src_start:.4f} mid={src_mid:.4f} end={src_end:.4f}"
)
print(
    f"soft_hsin peaks start={soft_start:.4f} mid={soft_mid:.4f} end={soft_end:.4f}"
)
print(
    f"music_exp peaks start={music_start:.4f} mid={music_mid:.4f} end={music_end:.4f}"
)

if soft_start >= src_start * 0.55:
    print(
        f"E2E FAIL: soft start envelope did not drop enough "
        f"({soft_start:.4f} vs source {src_start:.4f})",
        file=sys.stderr,
    )
    sys.exit(1)
if soft_end >= src_end * 0.55:
    print(
        f"E2E FAIL: soft end envelope did not drop enough "
        f"({soft_end:.4f} vs source {src_end:.4f})",
        file=sys.stderr,
    )
    sys.exit(1)
if soft_mid < src_mid * 0.90:
    print(
        f"E2E FAIL: soft mid peak not preserved "
        f"({soft_mid:.4f} vs source {src_mid:.4f})",
        file=sys.stderr,
    )
    sys.exit(1)

# music_exp_out: no fade-in, so start stays high; end drops; mid preserved
if music_start < src_start * 0.90:
    print(
        f"E2E FAIL: music_exp_out start should remain high "
        f"({music_start:.4f} vs source {src_start:.4f})",
        file=sys.stderr,
    )
    sys.exit(1)
if music_end >= src_end * 0.55:
    print(
        f"E2E FAIL: music_exp_out end envelope did not drop enough "
        f"({music_end:.4f} vs source {src_end:.4f})",
        file=sys.stderr,
    )
    sys.exit(1)
if music_mid < src_mid * 0.90:
    print(
        f"E2E FAIL: music_exp_out mid peak not preserved "
        f"({music_mid:.4f} vs source {src_mid:.4f})",
        file=sys.stderr,
    )
    sys.exit(1)

freq_src, _ = peak_frequency(source[mid_start:mid_end], sr)
freq_soft, _ = peak_frequency(soft[mid_start:mid_end], sr)
freq_music, _ = peak_frequency(music[mid_start:mid_end], sr)
print(
    f"peak frequency source={freq_src:.1f} soft={freq_soft:.1f} "
    f"music={freq_music:.1f} Hz (expected 1000)"
)
for name, f in (("soft", freq_soft), ("music", freq_music), ("source", freq_src)):
    if abs(f - 1000.0) > 2.0:
        print(f"E2E FAIL: {name} tone frequency not preserved: {f} Hz", file=sys.stderr)
        sys.exit(1)

mismatches = sum(1 for a, b in zip(source, report) if a != b)
if mismatches != 0:
    print(
        f"E2E FAIL: report_only changed PCM ({mismatches} sample mismatches)",
        file=sys.stderr,
    )
    sys.exit(1)

print(
    "envelope, mid-peak, frequency, duration, and report_only PCM "
    "assertions passed"
)
print(
    "summary: soft start/end "
    f"{soft_start:.4f}/{soft_end:.4f} (src {src_start:.4f}/{src_end:.4f}); "
    f"mid {soft_mid:.4f}; music start/end {music_start:.4f}/{music_end:.4f}; "
    f"frequency {freq_soft:.1f} Hz; report_only PCM unchanged"
)
PYASSERT

echo
echo "E2E OK"
