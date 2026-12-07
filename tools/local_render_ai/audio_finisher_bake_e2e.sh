#!/usr/bin/env bash
# Synthesize a 3.000 s / 48 kHz s16le stereo bed (left 440 Hz /
# right 880 Hz, each at −12 dB on the default lavfi sine) and run
# the Phase 36.04 audio finisher-bake planner. Compile the locked
# default chain plus report_only / all-skip / empty / invalid-order
# paths in Dart; run the real FFmpeg 7.1.5 graphs; and assert that:
#   * Source WAV SHA (including header) is the locked
#     e463e111…145d7187 value.
#   * After audio_bake_dynaudnorm_mild_then_apad_1s: still 2 ch /
#     48000 Hz, 4.000000 s / 192000 samples, WAV SHA
#     76e454f2…948244ed.
#   * Locked graph string is exactly:
#     [0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]
#   * report_only / empty / all_skip copy the source (bit-identical,
#     empty graph).
#   * A bare apad is a hard failure. loudnorm / leftover dn_out /
#     ap_out / enable= stand-ins are also hard failures.
#   * Sample rate and channel count are unchanged.
#
# The planner itself never launches FFmpeg; only this script does.
# Temporary files are cleaned up on exit. Honor
# STUDIO_P36_AUDIO_BAKE_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P36_AUDIO_BAKE_E2E_DIR:-$(mktemp -d /tmp/studio_p36_audio_bake_e2e.XXXXXX)}"
mkdir -p "${WORKDIR}"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3 sha256sum; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_BIN="${FFMPEG_BIN:-/usr/bin/ffmpeg}"
FFPROBE_BIN="${FFPROBE_BIN:-/usr/bin/ffprobe}"
if [[ ! -x "${FFMPEG_BIN}" && -x /usr/bin/ffmpeg ]]; then
  FFMPEG_BIN="/usr/bin/ffmpeg"
fi
if [[ ! -x "${FFPROBE_BIN}" && -x /usr/bin/ffprobe ]]; then
  FFPROBE_BIN="/usr/bin/ffprobe"
fi

FFMPEG_VERSION="$("${FFMPEG_BIN}" -version 2>&1 | head -n 1)"
DART_VERSION="$(dart --version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
echo "Using ${DART_VERSION}"
echo "ffmpeg_bin=${FFMPEG_BIN}"
echo "workdir=${WORKDIR}"

if [[ ! "${FFMPEG_VERSION}" =~ ^ffmpeg\ version\ 7\.1\.5 ]]; then
  echo "E2E FAIL: expected FFmpeg 7.1.5, got ${FFMPEG_VERSION}" >&2
  exit 1
fi

echo "Synthesizing 3.000 s / 48 kHz / 2 ch lavfi sines (L 440 Hz / R 880 Hz, each −12 dB)"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=3,volume=-12dB" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=3,volume=-12dB" \
  -filter_complex "[0:a][1:a]join=inputs=2:channel_layout=stereo" \
  -c:a pcm_s16le "${WORKDIR}/source_stereo.wav"

echo "Source stereo probe:"
"${FFPROBE_BIN}" -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,duration_ts,codec_name,nb_samples \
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

LOCKED_DEFAULT='[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]'
EXPECTED_BAKE_SHA="76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed"

echo
echo "=== Compile audio finisher-bake plans (3.000 s / 48 kHz / 2 ch) ==="
cat > "${WORKDIR}/compile_audio_finisher_bake.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_audio_finisher_bake.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = AudioFinisherBakePlanner();
  const durationSec = 3.0;

  final cases = <String, AudioFinisherBakeInput>{
    'locked_default': AudioFinisherBakeInput(durationSec: durationSec),
    'segments_mild_apad1s': AudioFinisherBakeInput(
      durationSec: durationSec,
      segmentPresetIds: const ['dynaudnorm_mild', 'apad_1s'],
    ),
    'report_only': AudioFinisherBakeInput(durationSec: durationSec),
    'all_skip': AudioFinisherBakeInput(
      durationSec: durationSec,
      segmentPresetIds: const ['report_only', 'report_only'],
    ),
    'empty_segments': AudioFinisherBakeInput(
      durationSec: durationSec,
      segmentPresetIds: const [],
    ),
    'invalid_order': AudioFinisherBakeInput(
      durationSec: durationSec,
      segmentPresetIds: const ['apad_1s', 'dynaudnorm_mild'],
    ),
  };

  final presetIds = <String, AudioFinisherBakePresetId?>{
    'locked_default':
        AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s,
    'segments_mild_apad1s': null,
    'report_only': AudioFinisherBakePresetId.reportOnly,
    'all_skip': null,
    'empty_segments': null,
    'invalid_order': null,
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(
      input: entry.value,
      presetId: presetIds[entry.key],
    );
    File('$outDir/${entry.key}.filter')
        .writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json')
        .writeAsStringSync('${plan.toCanonicalJson()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId.id}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode ?? ""}');
    stdout.writeln('appliesBake=${plan.appliesBake}');
    stdout.writeln('isReportOnly=${plan.isReportOnly}');
    stdout.writeln('outputLabel=${plan.outputLabel}');
    stdout.writeln(
      'expectedOutputDurationSec=${plan.expectedOutputDurationSec}',
    );
    stdout.writeln(
      'expectedOutputSampleRateHz=${plan.expectedOutputSampleRateHz}',
    );
    stdout.writeln(
      'expectedOutputChannelCount=${plan.expectedOutputChannelCount}',
    );
    stdout.writeln(
      'appliedSegments=${plan.appliedSegmentPresetIds.join(",")}',
    );
    stdout.writeln(
      'skippedSegments=${plan.skippedSegmentPresetIds.join(",")}',
    );
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_audio_finisher_bake.dart" "${WORKDIR}" \
  | tee "${WORKDIR}/compile.log")

DEFAULT_FILTER="$(tr -d '\n' < "${WORKDIR}/locked_default.filter")"
SEGMENTS_FILTER="$(tr -d '\n' < "${WORKDIR}/segments_mild_apad1s.filter")"
REPORT_FILTER="$(tr -d '\n' < "${WORKDIR}/report_only.filter")"
ALL_SKIP_FILTER="$(tr -d '\n' < "${WORKDIR}/all_skip.filter")"
EMPTY_FILTER="$(tr -d '\n' < "${WORKDIR}/empty_segments.filter")"
INVALID_FILTER="$(tr -d '\n' < "${WORKDIR}/invalid_order.filter")"

echo "locked_default filterGraph=${DEFAULT_FILTER}"
if [[ "${DEFAULT_FILTER}" != "${LOCKED_DEFAULT}" ]]; then
  echo "E2E FAIL: locked default graph mismatch" >&2
  echo "  got:      ${DEFAULT_FILTER}" >&2
  echo "  expected: ${LOCKED_DEFAULT}" >&2
  exit 1
fi
if [[ "${SEGMENTS_FILTER}" != "${LOCKED_DEFAULT}" ]]; then
  echo "E2E FAIL: segment-list bake graph mismatch" >&2
  exit 1
fi
for label in report_only all_skip empty_segments invalid_order; do
  filter="$(tr -d '\n' < "${WORKDIR}/${label}.filter")"
  if [[ -n "${filter}" ]]; then
    echo "E2E FAIL: ${label} must emit an empty graph, got: ${filter}" >&2
    exit 1
  fi
done

# Forbid bare apad / loudnorm / leftover child pads / enable=
for forbidden in 'loudnorm' 'enable=' '[dn_out]' '[ap_out]' 'alimiter' 'atrim'; do
  if [[ "${DEFAULT_FILTER}" == *"${forbidden}"* ]]; then
    echo "E2E FAIL: locked graph contains forbidden token ${forbidden}" >&2
    exit 1
  fi
done
if [[ "${DEFAULT_FILTER}" == *'apad]'* ]] || [[ "${DEFAULT_FILTER}" == *'apad,'* ]] || [[ "${DEFAULT_FILTER}" == *'[0:a]apad['* ]]; then
  echo "E2E FAIL: locked graph looks like a bare apad" >&2
  exit 1
fi
if [[ "${DEFAULT_FILTER}" != *'apad=pad_dur=1'* ]]; then
  echo "E2E FAIL: locked graph missing explicit apad=pad_dur=1" >&2
  exit 1
fi

echo
echo "=== Apply locked bake with FFmpeg 7.1.5 ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/source_stereo.wav" \
  -filter_complex "${DEFAULT_FILTER}" -map "[aout]" \
  -c:a pcm_s16le "${WORKDIR}/locked_default.wav"

# Copy-source paths (empty graph): ffmpeg -c copy
for label in report_only all_skip empty_segments; do
  cp "${WORKDIR}/source_stereo.wav" "${WORKDIR}/${label}.wav"
done

echo
echo "=== Probe / assert outputs ==="
python3 - << PYASSERT
import hashlib
import struct
import sys
import wave
from pathlib import Path

workdir = Path("${WORKDIR}")
EXPECTED_SOURCE_SHA = "${EXPECTED_SOURCE_SHA}"
EXPECTED_BAKE_SHA = "${EXPECTED_BAKE_SHA}"
LOCKED_DEFAULT = "${LOCKED_DEFAULT}"
SRC_SAMPLES = 144000
OUT_SAMPLES = 192000
RATE = 48000
CH = 2

def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def read_wav(path: Path):
    with wave.open(str(path), "rb") as wf:
        ch = wf.getnchannels()
        rate = wf.getframerate()
        n = wf.getnframes()
        width = wf.getsampwidth()
        raw = wf.readframes(n)
    if width != 2:
        print(f"E2E FAIL: {path.name} sample width {width}, expected 2", file=sys.stderr)
        sys.exit(1)
    samples = struct.unpack("<" + "h" * (len(raw) // 2), raw)
    return ch, rate, n, samples, raw

src_path = workdir / "source_stereo.wav"
src_sha = sha256_file(src_path)
if src_sha != EXPECTED_SOURCE_SHA:
    print(f"E2E FAIL: source SHA {src_sha}", file=sys.stderr)
    sys.exit(1)
src_ch, src_rate, src_n, src_samples, src_raw = read_wav(src_path)
if (src_ch, src_rate, src_n) != (CH, RATE, SRC_SAMPLES):
    print(
        f"E2E FAIL: source layout {src_ch}/{src_rate}/{src_n}",
        file=sys.stderr,
    )
    sys.exit(1)

bake_path = workdir / "locked_default.wav"
bake_sha = sha256_file(bake_path)
if bake_sha != EXPECTED_BAKE_SHA:
    print(
        f"E2E FAIL: bake WAV SHA {bake_sha}, expected {EXPECTED_BAKE_SHA}",
        file=sys.stderr,
    )
    sys.exit(1)
ch, rate, n, samples, raw = read_wav(bake_path)
if (ch, rate, n) != (CH, RATE, OUT_SAMPLES):
    print(
        f"E2E FAIL: bake layout {ch}/{rate}/{n}, expected {CH}/{RATE}/{OUT_SAMPLES}",
        file=sys.stderr,
    )
    sys.exit(1)
duration = n / float(rate)
if abs(duration - 4.0) > 1e-9:
    print(f"E2E FAIL: bake duration {duration}, expected 4.000000", file=sys.stderr)
    sys.exit(1)

# Confirm planner filter file still matches locked string.
filter_text = (workdir / "locked_default.filter").read_text().strip()
if filter_text != LOCKED_DEFAULT:
    print("E2E FAIL: filter file drifted from locked default", file=sys.stderr)
    sys.exit(1)

for label in ("report_only", "all_skip", "empty_segments"):
    path = workdir / f"{label}.wav"
    sha = sha256_file(path)
    if sha != EXPECTED_SOURCE_SHA:
        print(f"E2E FAIL: {label} SHA {sha}, expected source", file=sys.stderr)
        sys.exit(1)
    ch, rate, n, samples, raw = read_wav(path)
    if raw != src_raw:
        print(f"E2E FAIL: {label} PCM not bit-identical to source", file=sys.stderr)
        sys.exit(1)
    print(f"{label}: copy_source bit-identical sha={sha}")

print(
    f"MEASURED duration_out=4.000000 samples_out={OUT_SAMPLES} "
    f"rate={RATE} channels={CH} "
    f"source_sha={src_sha} bake_sha={bake_sha}"
)
print(f"LOCKED_GRAPH={LOCKED_DEFAULT}")
PYASSERT

echo
echo "E2E OK"
