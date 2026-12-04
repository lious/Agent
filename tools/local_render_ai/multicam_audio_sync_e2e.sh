#!/usr/bin/env bash
# Synthesize three 48 kHz mono clap tracks with known +650 ms / -350 ms
# delays, run MulticamSyncEngine (audio NCC + hybrid_verify), then
# align-mix them with FFmpeg 7.1.5 adelay/amix and check that the
# in-phase peak is higher than the unaligned mix.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P19_MULTICAM_SYNC_E2E_DIR:-/tmp/studio_p19_multicam_sync_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# 6.0 s, 48 kHz mono 16-bit PCM. Three 40 ms decaying 2 kHz claps at
# irregular times uniquely lock the NCC. Sign convention:
#   cam_b started 650 ms *later* than cam_a  -> expected relativeOffsetMs = +650
#     (claps appear 650 ms earlier on cam_b: 0.550 / 2.100 / 3.450)
#   cam_c started 350 ms *earlier* than cam_a -> expected relativeOffsetMs = -350
#     (claps appear 350 ms later on cam_c: 1.550 / 3.100 / 4.450)
# cam_b / cam_c also carry -36 dBFS white noise.
pulse() {
  local t="$1"
  echo "between(t\,${t}\,${t}+0.040)*0.30*exp(-(t-${t})/0.008)*sin(2*PI*2000*(t-${t}))"
}

NOISE="(random(0)-0.5)*2*0.015849"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='$(pulse 1.200)+$(pulse 2.750)+$(pulse 4.100)':s=48000:d=6" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/cam_a.wav"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='$(pulse 0.550)+$(pulse 2.100)+$(pulse 3.450)+${NOISE}':s=48000:d=6" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/cam_b.wav"

ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=exprs='$(pulse 1.550)+$(pulse 3.100)+$(pulse 4.450)+${NOISE}':s=48000:d=6" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/cam_c.wav"

echo "Synthesized cam_a / cam_b (+650 ms) / cam_c (-350 ms) WAVs:"
for cam in cam_a cam_b cam_c; do
  echo "--- ${cam} ---"
  ffprobe -v error -select_streams a:0 \
    -show_entries stream=sample_rate,channels,duration,codec_name \
    -show_entries format=duration,size \
    -of default=nw=1 "${WORKDIR}/${cam}.wav"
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

cat > "${WORKDIR}/run_sync.dart" << 'DART'
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 5) {
    stderr.writeln(
      'usage: run_sync.dart <cam_a.wav> <cam_b.wav> <cam_c.wav> '
      '<result.json> <graph.txt>',
    );
    exit(2);
  }
  final camA = decodeWavPcm(File(args[0]).readAsBytesSync());
  final camB = decodeWavPcm(File(args[1]).readAsBytesSync());
  final camC = decodeWavPcm(File(args[2]).readAsBytesSync());
  for (final pcm in [camA, camB, camC]) {
    if (pcm.sampleRateHz != 48000) {
      fail('sample rate is ${pcm.sampleRateHz}, expected 48000');
    }
    if (pcm.channels != 1) {
      fail('channels is ${pcm.channels}, expected 1');
    }
  }

  const engine = MulticamSyncEngine();
  final cameras = [
    MulticamCameraTrack(
      cameraId: 'cam_a',
      durationMs: camA.durationMs,
      sampleRateHz: camA.sampleRateHz,
      channelCount: camA.channels,
      samples: camA.samples,
      startTimecode: SmpteTimecode.parse('00:00:00:00', frameRate: 30),
    ),
    MulticamCameraTrack(
      cameraId: 'cam_b',
      durationMs: camB.durationMs,
      sampleRateHz: camB.sampleRateHz,
      channelCount: camB.channels,
      samples: camB.samples,
      // 650 ms is 19.5 frames at 30 fps; use 20 frames = 666.6... ms
      // so hybrid_verify has a small, still-within-threshold TC offset
      // of ~16.7 ms (< 40 ms) and does not emit a mismatch warning.
      startTimecode: SmpteTimecode.parse('00:00:00:20', frameRate: 30),
    ),
    MulticamCameraTrack(
      cameraId: 'cam_c',
      durationMs: camC.durationMs,
      sampleRateHz: camC.sampleRateHz,
      channelCount: camC.channels,
      samples: camC.samples,
      // -350 ms is -10.5 frames; 00:00:00:00 minus 11 frames is
      // represented as a later TC? cam_c started earlier, so its
      // start TC is *before* cam_a. Use 23:59:59:19 at 30 fps? That
      // would wrap. Instead omit wrapping and pass a TC 11 frames
      // earlier via 00:00:00:00 for cam_c and shift cam_a... We only
      // need hybrid to run audio for cam_c if we skip its TC, or we
      // give it 00:00:00:00 and give cam_a a later TC, which would
      // change the reference. Simpler: no TC on cam_c.
    ),
  ];

  final xcorrPlan = engine.sync(
    config: MulticamSyncConfig(
      strategy: MulticamSyncStrategy.audioWaveformXcorr,
      maxSearchOffsetMs: 2000,
      minConfidence: 0.55,
      frameRate: 30,
      referenceCameraId: 'cam_a',
      envelopeHopMs: 5,
      driftWarningThresholdMs: 40,
    ),
    cameras: cameras,
  );
  final hybridPlan = engine.sync(
    config: MulticamSyncConfig(
      strategy: MulticamSyncStrategy.hybridVerify,
      maxSearchOffsetMs: 2000,
      minConfidence: 0.55,
      frameRate: 30,
      referenceCameraId: 'cam_a',
      envelopeHopMs: 5,
      driftWarningThresholdMs: 40,
    ),
    cameras: cameras,
  );

  final failures = <String>[];
  void check(MulticamSyncPlan plan, String label) {
    final b = plan.alignmentFor('cam_b');
    final c = plan.alignmentFor('cam_c');
    final bErr = (b.relativeOffsetMs - 650).abs();
    final cErr = (c.relativeOffsetMs - (-350)).abs();
    stdout.writeln('$label.cam_b.relativeOffsetMs=${b.relativeOffsetMs}');
    stdout.writeln('$label.cam_b.errorMs=${bErr.toStringAsFixed(3)}');
    stdout.writeln('$label.cam_b.confidence=${b.confidence}');
    stdout.writeln('$label.cam_b.timelineStartMs=${b.timelineStartMs}');
    stdout.writeln('$label.cam_c.relativeOffsetMs=${c.relativeOffsetMs}');
    stdout.writeln('$label.cam_c.errorMs=${cErr.toStringAsFixed(3)}');
    stdout.writeln('$label.cam_c.confidence=${c.confidence}');
    stdout.writeln('$label.cam_c.timelineStartMs=${c.timelineStartMs}');
    stdout.writeln(
      '$label.cam_a.timelineStartMs=${plan.alignmentFor('cam_a').timelineStartMs}',
    );
    if (bErr > 15) {
      failures.add('$label cam_b error ${bErr.toStringAsFixed(3)} ms > 15');
    }
    if (cErr > 15) {
      failures.add('$label cam_c error ${cErr.toStringAsFixed(3)} ms > 15');
    }
    if (b.confidence < 0.75) {
      failures.add('$label cam_b confidence ${b.confidence} < 0.75');
    }
    if (c.confidence < 0.75) {
      failures.add('$label cam_c confidence ${c.confidence} < 0.75');
    }
  }

  stdout.writeln('expected.cam_b.relativeOffsetMs=650.0');
  stdout.writeln('expected.cam_c.relativeOffsetMs=-350.0');
  check(xcorrPlan, 'xcorr');
  check(hybridPlan, 'hybrid');

  // Use the audio-NCC plan for FFmpeg alignment.
  final graph = xcorrPlan.compiledAmixFilterGraph();
  File(args[4]).writeAsStringSync(graph);
  File(args[3]).writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'xcorr': jsonDecode(xcorrPlan.toCanonicalJson()),
      'hybrid': jsonDecode(hybridPlan.toCanonicalJson()),
      'graph': graph,
    }),
  );
  stdout.writeln('filterGraph=$graph');
  stdout.writeln(
    'canonicalJsonRoundTrip=${xcorrPlan.toCanonicalJson() == MulticamSyncPlan.fromCanonicalJson(xcorrPlan.toCanonicalJson()).toCanonicalJson()}',
  );

  if (failures.isNotEmpty) {
    stdout.writeln('E2E FAIL:');
    for (final item in failures) {
      stdout.writeln('  - $item');
    }
    exit(1);
  }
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

  double get durationMs => samples.length / channels * 1000.0 / sampleRateHz;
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
  } else if ((audioFormat == 3 || audioFormat == 1) && bitsPerSample == 32) {
    if (length % 4 != 0) fail('odd PCM32 data length $length');
    for (var i = 0; i < length; i += 4) {
      if (audioFormat == 3) {
        samples.add(data.getFloat32(dataStart + i, Endian.little));
      } else {
        samples.add(data.getInt32(dataStart + i, Endian.little) / 2147483648.0);
      }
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

echo "Running MulticamSyncEngine on the three WAV files..."
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/run_sync.dart" \
  "${WORKDIR}/cam_a.wav" \
  "${WORKDIR}/cam_b.wav" \
  "${WORKDIR}/cam_c.wav" \
  "${WORKDIR}/sync_result.json" \
  "${WORKDIR}/align_graph.txt") | tee "${WORKDIR}/sync_stdout.txt"

if ! grep -q 'canonicalJsonRoundTrip=true' "${WORKDIR}/sync_stdout.txt"; then
  echo "E2E FAIL: engine run did not confirm a canonical JSON round-trip" >&2
  exit 1
fi
if [[ ! -s "${WORKDIR}/align_graph.txt" ]]; then
  echo "E2E FAIL: align filter graph was not written" >&2
  exit 1
fi

GRAPH="$(cat "${WORKDIR}/align_graph.txt")"
echo "Aligning and mixing with FFmpeg filter graph:"
echo "  ${GRAPH}"

ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/cam_a.wav" \
  -i "${WORKDIR}/cam_b.wav" \
  -i "${WORKDIR}/cam_c.wav" \
  -filter_complex "${GRAPH}" \
  -map "[aout]" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/aligned.wav"

# Unaligned mix: same three inputs, no adelay.
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/cam_a.wav" \
  -i "${WORKDIR}/cam_b.wav" \
  -i "${WORKDIR}/cam_c.wav" \
  -filter_complex "[0:a][1:a][2:a]amix=inputs=3:duration=longest:normalize=0[aout]" \
  -map "[aout]" \
  -ar 48000 -ac 1 -c:a pcm_s16le \
  "${WORKDIR}/unaligned.wav"

measure_peak() {
  local wav="$1"
  local log="$2"
  ffmpeg -hide_banner -nostats -i "${wav}" \
    -af volumedetect -f null - >"${log}" 2>&1 || {
    echo "E2E FAIL: volumedetect failed for ${wav}" >&2
    cat "${log}" >&2
    exit 1
  }
}

measure_peak "${WORKDIR}/aligned.wav" "${WORKDIR}/aligned_vol.txt"
measure_peak "${WORKDIR}/unaligned.wav" "${WORKDIR}/unaligned_vol.txt"

python3 - "${WORKDIR}" << 'PY'
import re
import sys
from pathlib import Path

work = Path(sys.argv[1])

def peak(path: Path) -> float:
    text = path.read_text()
    match = re.search(r"max_volume:\s*([+-]?\d+(?:\.\d+)?)\s*dB", text)
    if not match:
        raise SystemExit(f"E2E FAIL: no max_volume in {path}\n{text}")
    return float(match.group(1))

aligned = peak(work / "aligned_vol.txt")
unaligned = peak(work / "unaligned_vol.txt")
delta = aligned - unaligned
print(f"aligned.max_volume_db={aligned:.3f}")
print(f"unaligned.max_volume_db={unaligned:.3f}")
print(f"aligned_minus_unaligned_db={delta:.3f}")
# In-phase addition of three ~-10.5 dBFS claps should be several dB
# louder than the unaligned single-clap peak. Require a clear 3 dB
# (2x power / ~1.4x amplitude) improvement as a sync proof.
if delta < 3.0:
    raise SystemExit(
        f"E2E FAIL: aligned mix peak {aligned:.3f} dB is not at least "
        f"3 dB above the unaligned mix {unaligned:.3f} dB (delta {delta:.3f} dB)"
    )
print("E2E OK")
PY
