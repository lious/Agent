#!/usr/bin/env bash
# Synthesize a known 120 BPM kick train with FFmpeg 7.1.5, run
# AudioBeatEnergyDetector on the PCM, and check BPM, beat count,
# alignment, downbeats, snap, and canonical JSON round-trip.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P16_BEAT_ENERGY_MARKERS_E2E_DIR:-/tmp/studio_p16_beat_energy_markers_e2e}"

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

# 6.0 s, 48 kHz mono 16-bit PCM. A short 80 Hz decaying sine (~45 ms)
# is placed every 500 ms (120 BPM) at t = 0.0, 0.5, ..., 5.5 s
# (12 pulses). Beats 1/5/9 (4/4 downbeats at 0/2/4 s) are slightly
# stronger (0.95 vs 0.65).
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='\
between(t-0.5*floor(t/0.5)\,0\,0.045)*\
if(eq(mod(floor(t/0.5)\,4)\,0)\,0.95\,0.65)*\
exp(-(t-0.5*floor(t/0.5))/0.010)*\
sin(2*PI*80*(t-0.5*floor(t/0.5)))':s=48000:d=6" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/kicks.wav"

echo "Synthesized 120 BPM kick WAV:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
  -of default=nw=1 "${WORKDIR}/kicks.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

cat > "${WORKDIR}/run_detector.dart" << 'DART'
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: run_detector.dart <kicks.wav>');
    exit(2);
  }
  final wav = File(args.single).readAsBytesSync();
  final pcm = decodeWavPcm(wav);
  if (pcm.sampleRateHz != 48000) {
    fail('sample rate is ${pcm.sampleRateHz}, expected 48000');
  }
  if (pcm.channels != 1) {
    fail('channels is ${pcm.channels}, expected 1');
  }

  final track = AudioBeatEnergyDetector().detect(
    samples: pcm.samples,
    sampleRateHz: pcm.sampleRateHz,
    channels: pcm.channels,
  );

  const expectedTimes = <double>[
    0, 500, 1000, 1500, 2000, 2500, 3000, 3500, 4000, 4500, 5000, 5500,
  ];
  const expectedDownbeats = <double>[0, 2000, 4000];
  const maxAlignmentMs = 25.0;

  final failures = <String>[];
  if (!track.estimatedBpm.isFinite || track.estimatedBpm.isNaN) {
    failures.add('estimated BPM is not finite: ${track.estimatedBpm}');
  }
  if (track.estimatedBpm < 118.0 || track.estimatedBpm > 122.0) {
    failures.add(
      'estimated BPM is ${track.estimatedBpm}, expected 118..122',
    );
  }
  if (track.markers.length != expectedTimes.length) {
    failures.add(
      'detected ${track.markers.length} beats, expected ${expectedTimes.length}',
    );
  }

  var maxErr = 0.0;
  for (final expected in expectedTimes) {
    var best = double.infinity;
    for (final marker in track.markers) {
      final err = (marker.timeMs - expected).abs();
      if (err < best) best = err;
    }
    if (best > maxAlignmentMs) {
      failures.add(
        'beat at ${expected.toStringAsFixed(1)} ms has alignment '
        '${best.isFinite ? best.toStringAsFixed(3) : best} ms, '
        'expected <= $maxAlignmentMs',
      );
    }
    if (best.isFinite && best > maxErr) maxErr = best;
  }

  final downbeats = [
    for (final marker in track.markers)
      if (marker.isDownbeat) marker.timeMs,
  ];
  if (downbeats.length != expectedDownbeats.length) {
    failures.add(
      'downbeat count is ${downbeats.length}, '
      'expected ${expectedDownbeats.length} ($downbeats)',
    );
  }
  for (final expected in expectedDownbeats) {
    final hit = downbeats.any((time) => (time - expected).abs() <= maxAlignmentMs);
    if (!hit) {
      failures.add('missing 4/4 downbeat near $expected ms, got $downbeats');
    }
  }

  final snapHit = track.snapToNearestBeat(12, 25);
  if (snapHit == null) {
    failures.add('snapToNearestBeat(12, 25) returned null');
  } else if ((snapHit.timeMs - 0).abs() > maxAlignmentMs) {
    failures.add(
      'snapToNearestBeat(12, 25) landed at ${snapHit.timeMs}, expected ~0',
    );
  }
  final snapTime = track.snapTimeToNearestBeatMs(2010, 25);
  if (snapTime == null || (snapTime - 2000).abs() > maxAlignmentMs) {
    failures.add(
      'snapTimeToNearestBeatMs(2010, 25) was $snapTime, expected ~2000',
    );
  }
  if (track.snapToNearestBeat(250, 20) != null) {
    failures.add('snapToNearestBeat(250, 20) should miss (return null)');
  }

  final encoded = track.toCanonicalJsonString();
  final again = BeatMarkerTrack.fromCanonicalJsonString(encoded)
      .toCanonicalJsonString();
  if (again != encoded) {
    failures.add('canonical JSON was not byte-identical after a round trip');
  }

  stdout.writeln('sampleRateHz=${pcm.sampleRateHz}');
  stdout.writeln('channels=${pcm.channels}');
  stdout.writeln('durationMs=${track.durationMs}');
  stdout.writeln('estimatedBpm=${track.estimatedBpm}');
  stdout.writeln('beatCount=${track.markers.length}');
  stdout.writeln('maxAlignmentErrorMs=${maxErr.toStringAsFixed(3)}');
  stdout.writeln(
    'detectedTimesMs=${[for (final m in track.markers) m.timeMs.toStringAsFixed(2)]}',
  );
  stdout.writeln(
    'downbeatsMs=${[for (final t in downbeats) t.toStringAsFixed(2)]}',
  );

  if (failures.isNotEmpty) {
    stdout.writeln('E2E FAIL:');
    for (final item in failures) {
      stdout.writeln('  - $item');
    }
    exit(1);
  }
  stdout.writeln('E2E OK');
}

Never fail(String message) {
  stdout.writeln('E2E FAIL: $message');
  exit(1);
}

class DecodedWav {
  DecodedWav({
    required this.samples,
    required this.sampleRateHz,
    required this.channels,
  });

  final List<double> samples;
  final int sampleRateHz;
  final int channels;
}

DecodedWav decodeWavPcm(Uint8List bytes) {
  if (bytes.length < 44) {
    fail('WAV is too short (${bytes.length} bytes)');
  }
  final data = ByteData.sublistView(bytes);
  if (latin1.decode(bytes.sublist(0, 4)) != 'RIFF' ||
      latin1.decode(bytes.sublist(8, 12)) != 'WAVE') {
    fail('input is not a RIFF/WAVE file');
  }
  var offset = 12;
  int? audioFormat;
  int? channels;
  int? sampleRate;
  int? bitsPerSample;
  int? dataStart;
  int? dataLength;
  while (offset + 8 <= bytes.length) {
    final id = latin1.decode(bytes.sublist(offset, offset + 4));
    final size = data.getUint32(offset + 4, Endian.little);
    final payload = offset + 8;
    if (id == 'fmt ') {
      if (payload + 16 > bytes.length) fail('truncated fmt chunk');
      audioFormat = data.getUint16(payload, Endian.little);
      channels = data.getUint16(payload + 2, Endian.little);
      sampleRate = data.getUint32(payload + 4, Endian.little);
      bitsPerSample = data.getUint16(payload + 14, Endian.little);
    } else if (id == 'data') {
      dataStart = payload;
      dataLength = size;
      break;
    }
    var next = payload + size;
    if (next.isOdd) next++;
    offset = next;
  }
  if (audioFormat == null ||
      channels == null ||
      sampleRate == null ||
      bitsPerSample == null ||
      dataStart == null ||
      dataLength == null) {
    fail('WAV is missing fmt or data chunk');
  }
  final available = bytes.length - dataStart;
  final length = dataLength < available ? dataLength : available;
  final samples = <double>[];
  if (audioFormat == 1 && bitsPerSample == 16) {
    if (length % 2 != 0) fail('odd PCM16 data length $length');
    for (var i = 0; i < length; i += 2) {
      samples.add(data.getInt16(dataStart + i, Endian.little) / 32768.0);
    }
  } else if (audioFormat == 3 && bitsPerSample == 32) {
    if (length % 4 != 0) fail('odd PCM32 data length $length');
    for (var i = 0; i < length; i += 4) {
      samples.add(data.getFloat32(dataStart + i, Endian.little));
    }
  } else {
    fail('unsupported WAV format=$audioFormat bits=$bitsPerSample');
  }
  return DecodedWav(
    samples: samples,
    sampleRateHz: sampleRate,
    channels: channels,
  );
}
DART

echo
echo "=== Run AudioBeatEnergyDetector on the synthesized kick train ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/run_detector.dart" \
  "${WORKDIR}/kicks.wav") \
  | tee "${WORKDIR}/detect.log"

if ! grep -q '^E2E OK$' "${WORKDIR}/detect.log"; then
  echo "E2E FAIL: detector runner did not print E2E OK" >&2
  exit 1
fi
