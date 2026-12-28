import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Float32List _sineInterleaved({
  required int frames,
  double freqHz = 440.0,
  double amp = 0.25,
  int sampleRate = 48000,
}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final s = amp * math.sin(2 * math.pi * freqHz * i / sampleRate);
    out[i * 2] = s;
    out[i * 2 + 1] = s;
  }
  return out;
}

void main() {
  group('T2: ProgramAudioTrackStripSpec range & cosine pan', () {
    test('accepts faderDb in [-96, 12] including [-96, -60) and rejects out-of-range/non-finite', () {
      final lowValid = ProgramAudioTrackStripSpec.fromWorkbenchMixerMap(
        null,
        fallbackTrackGainDb: -72.0,
      );
      expect(lowValid.faderDb, -72.0);
      expect(lowValid.isIdentity, isFalse);

      final savedLow = ProgramAudioTrackStripSpec.fromJson({'faderDb': -96.0});
      expect(savedLow.faderDb, -96.0);

      final highValid = ProgramAudioTrackStripSpec.fromJson({'faderDb': 12.0});
      expect(highValid.faderDb, 12.0);

      for (final bad in [-96.1, 12.1, double.nan, double.infinity, double.negativeInfinity]) {
        expect(
          () => ProgramAudioTrackStripSpec(faderDb: bad),
          throwsA(isA<StudioException>().having((e) => e.code, 'code', 'AUDIO_PARAMETER_RANGE')),
        );
      }
      expect(
        () => ProgramAudioTrackStripSpec.fromJson({'faderDb': 'bad'}),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'AUDIO_PARAMETER_RANGE')),
      );
    });

    test('programTrackCosinePanGains matches mixer cosine law (pan=0.5 -> left ~0.707, right=1.0)', () {
      final gains = programTrackCosinePanGains(0.5);
      expect(gains.left, closeTo(math.cos(0.5 * math.pi / 2), 1e-12));
      expect(gains.left, closeTo(0.70710678, 1e-6));
      expect(gains.right, 1.0);

      final neg = programTrackCosinePanGains(-0.5);
      expect(neg.left, 1.0);
      expect(neg.right, closeTo(0.70710678, 1e-6));
    });
  });

  group('T3: StatefulProgramTrackStripProcessor cross-block continuity', () {
    test('multi-block 1024-frame EQ+Compressor+Gate matches single-shot buffer with no boundary clicks', () {
      final spec = ProgramAudioTrackStripSpec(
        faderDb: -3.0,
        pan: 0.25,
        eqEnabled: true,
        eqLowGain: 4.0,
        eqMidGain: -2.0,
        eqHighGain: 3.0,
        compressorEnabled: true,
        compThreshold: -18.0,
        compRatio: 4.0,
        gateEnabled: true,
        gateThreshold: -60.0,
      );
      const totalFrames = 4096;
      final input = _sineInterleaved(frames: totalFrames, amp: 0.5);

      // Single-shot
      final single = StatefulProgramTrackStripProcessor(spec: spec)
          .processInterleavedStereoBlock(input);

      // Chunked across 4 x 1024-frame blocks with one persistent processor
      final stateful = StatefulProgramTrackStripProcessor(spec: spec);
      final chunked = Float32List(totalFrames * 2);
      for (var start = 0; start < totalFrames; start += 1024) {
        final slice = Float32List.sublistView(input, start * 2, (start + 1024) * 2);
        final out = stateful.processInterleavedStereoBlock(slice);
        chunked.setRange(start * 2, (start + 1024) * 2, out);
      }

      for (var i = 0; i < totalFrames * 2; i++) {
        expect(chunked[i], closeTo(single[i], 1e-6), reason: 'sample $i');
      }
    });

    test('bypass (identity strip) returns unchanged samples', () {
      final spec = ProgramAudioTrackStripSpec();
      expect(spec.isIdentity, isTrue);
      final input = _sineInterleaved(frames: 512, amp: 0.4);
      final out = StatefulProgramTrackStripProcessor(spec: spec)
          .processInterleavedStereoBlock(input);
      for (var i = 0; i < input.length; i++) {
        expect(out[i], closeTo(input[i], 1e-7));
      }
    });
  });

  group('T6: applyProgramTwoPassLufsAfterBusMix', () {
    test('defaults off and leaves PCM unchanged', () {
      final spec = ProgramAudioTwoPassLufsSpec();
      expect(spec.enabled, isFalse);
      final input = _sineInterleaved(frames: 48000, amp: 0.1);
      final res = applyProgramTwoPassLufsAfterBusMix(
        interleavedStereo: input,
        spec: spec,
      );
      expect(res.appliedTwoPassLufs, isFalse);
      expect(res.appliedLimiter, isFalse);
      expect(res.defaultExportUsesLimiter, isFalse);
      expect(identical(res.interleavedStereo, input), isTrue);
    });

    test('normalizes toward targetLufs and respects ceilingDbTp', () {
      final spec = ProgramAudioTwoPassLufsSpec(
        enabled: true,
        targetLufs: -14.0,
        ceilingDbTp: -1.0,
      );
      final input = _sineInterleaved(frames: 48000 * 2, amp: 0.05);
      final res = applyProgramTwoPassLufsAfterBusMix(
        interleavedStereo: input,
        spec: spec,
      );
      expect(res.appliedTwoPassLufs, isTrue);
      expect(res.appliedLimiter, isTrue);
      expect(res.isSilence, isFalse);
      expect(res.outputLufs, isNotNull);
      expect(res.outputLufs!, closeTo(-14.0, 0.5));
      expect(res.truePeakDbTp, isNotNull);
      expect(res.truePeakDbTp!, lessThanOrEqualTo(-1.0 + 0.05));
    });

    test('pure silence safely falls back without NaN/Inf', () {
      final spec = ProgramAudioTwoPassLufsSpec(enabled: true, targetLufs: -14.0);
      final silence = Float32List(48000 * 2);
      final res = applyProgramTwoPassLufsAfterBusMix(
        interleavedStereo: silence,
        spec: spec,
      );
      expect(res.appliedTwoPassLufs, isFalse);
      expect(res.isSilence, isTrue);
      expect(res.interleavedStereo.every((s) => s.isFinite), isTrue);
    });
  });
}
