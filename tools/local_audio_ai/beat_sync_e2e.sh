#!/usr/bin/env bash
# Synthesize a 120 BPM pulse WAV, run BeatMarkerDetector + BeatSyncCutPlanner,
# and check that adjacent every-beat cut intervals stay within ±30 ms of 0.500 s.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P10_BEAT_SYNC_E2E_DIR:-/tmp/studio_p10_beat_sync_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# 8 s, 48 kHz mono s16le, 120 BPM clicks starting at t=0.500 s
# (interval 0.500 s; last click at 7.500 s). Fast exponential decay so
# each onset is a short spectral-flux peak rather than a sustained tone.
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=if(lt(t\,0.5)\,0\,sin(2*PI*200*t)*exp(-400*mod(t\,0.5))):s=48000:d=8" \
  -ac 1 -ar 48000 -c:a pcm_s16le \
  "${WORKDIR}/beats.wav"

echo "Synthesized WAV:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -of default=nw=1 "${WORKDIR}/beats.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/plan_beats.dart" << 'DART'
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

class WavPcm {
  WavPcm({
    required this.sampleRate,
    required this.channels,
    required this.samples,
  });

  final int sampleRate;
  final int channels;
  final List<double> samples; // mono downmix in -1..1
}

WavPcm readPcm16Wav(String path) {
  final bytes = File(path).readAsBytesSync();
  if (bytes.length < 44) {
    throw StateError('WAV too short: $path');
  }
  final data = ByteData.sublistView(bytes);
  if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
      String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE') {
    throw StateError('Not a RIFF/WAVE file: $path');
  }
  var offset = 12;
  var sampleRate = 0;
  var channels = 0;
  var bits = 0;
  var dataStart = -1;
  var dataSize = 0;
  while (offset + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = data.getUint32(offset + 4, Endian.little);
    final payload = offset + 8;
    if (id == 'fmt ') {
      final format = data.getUint16(payload, Endian.little);
      channels = data.getUint16(payload + 2, Endian.little);
      sampleRate = data.getUint32(payload + 4, Endian.little);
      bits = data.getUint16(payload + 14, Endian.little);
      if (format != 1 || bits != 16) {
        throw StateError('Expected PCM s16le, got format=$format bits=$bits');
      }
    } else if (id == 'data') {
      dataStart = payload;
      dataSize = size;
      break;
    }
    offset = payload + size + (size.isOdd ? 1 : 0);
  }
  if (dataStart < 0 || sampleRate <= 0 || channels <= 0) {
    throw StateError('WAV is missing fmt/data: $path');
  }
  final frameCount = dataSize ~/ (channels * 2);
  final mono = List<double>.filled(frameCount, 0);
  var cursor = dataStart;
  for (var i = 0; i < frameCount; i++) {
    var sum = 0.0;
    for (var c = 0; c < channels; c++) {
      sum += data.getInt16(cursor, Endian.little);
      cursor += 2;
    }
    mono[i] = (sum / channels) / 32768.0;
  }
  return WavPcm(sampleRate: sampleRate, channels: channels, samples: mono);
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: plan_beats.dart <beats.wav>');
    exit(2);
  }
  final wav = readPcm16Wav(args[0]);
  final buffer = AudioBuffer(sampleRate: wav.sampleRate, planes: [wav.samples]);
  final duration = buffer.frames / buffer.sampleRate;
  const planner = BeatSyncCutPlanner();
  final policy = BeatSyncCutPolicy(
    mode: BeatSyncCutMode.everyBeat,
    minShotDurationSec: 0.3,
  );
  final plan = planner.planFromBuffer(buffer, policy: policy);
  final cuts = [
    for (final point in plan.points)
      if (point.reason != BeatSyncCutReason.timelineStart &&
          point.reason != BeatSyncCutReason.timelineEnd)
        point.timeSeconds,
  ];
  final times = [for (final point in plan.points) point.timeSeconds];
  final intervals = <double>[];
  for (var i = 1; i < times.length; i++) {
    intervals.add(times[i] - times[i - 1]);
  }
  final interiorIntervals = <double>[];
  for (var i = 1; i < cuts.length; i++) {
    interiorIntervals.add(cuts[i] - cuts[i - 1]);
  }
  var maxError = 0.0;
  var sum = 0.0;
  for (final interval in interiorIntervals) {
    sum += interval;
    final error = (interval - 0.5).abs();
    if (error > maxError) maxError = error;
  }
  final mean = interiorIntervals.isEmpty ? 0.0 : sum / interiorIntervals.length;
  final report = {
    'ok': cuts.length >= 10 &&
        interiorIntervals.length >= 9 &&
        maxError <= 0.030,
    'sampleRate': wav.sampleRate,
    'channels': wav.channels,
    'durationSec': duration,
    'markerCount': plan.stats.markerCount,
    'interiorCutCount': cuts.length,
    'shotCount': plan.shotCount,
    'meanIntervalSec': mean,
    'maxErrorSec': maxError,
    'maxErrorMs': maxError * 1000,
    'cutTimesSec': cuts,
    'interiorIntervalsSec': interiorIntervals,
    'allIntervalsSec': intervals,
  };
  stdout.write(jsonEncode(report));
}
DART

echo "Planning cuts with BeatMarkerDetector + BeatSyncCutPlanner"
dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/plan_beats.dart" "${WORKDIR}/beats.wav" \
  > "${WORKDIR}/plan.json"

python3 - "${WORKDIR}/plan.json" << 'PY'
import json, sys
from pathlib import Path

report = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
markers = report.get("markerCount", 0)
cuts = report.get("interiorCutCount", 0)
shots = report.get("shotCount", 0)
mean = float(report.get("meanIntervalSec", 0.0))
err_ms = float(report.get("maxErrorMs", 1e9))
ok = bool(report.get("ok"))

print(f"markers={markers} interiorCuts={cuts} shots={shots}")
print(f"meanInterval={mean:.6f}s maxError={err_ms:.3f}ms")

if markers < 10:
    print(f"E2E FAIL: not enough detected beats: {markers}", file=sys.stderr)
    sys.exit(1)
if cuts < 10:
    print(f"E2E FAIL: not enough interior cut points: {cuts}", file=sys.stderr)
    sys.exit(1)
if err_ms > 30.0 + 1e-9 or not ok:
    print(
        f"E2E FAIL: max adjacent-cut error {err_ms:.3f} ms exceeds ±30 ms",
        file=sys.stderr,
    )
    sys.exit(1)
print("E2E OK")
PY
