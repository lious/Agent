import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

/// Task 9 / S3 Step 4: limiter after bus mix on the shared program-audio path.
/// Uses existing TruePeakLimiterNode. Does not claim V-024 or I-060.
void main() {
  Float32List hotInterleaved({required int frames, double peak = 2.0}) {
    final out = Float32List(frames * 2);
    for (var i = 0; i < frames; i++) {
      final s = peak * ((i % 48) < 24 ? 1.0 : -1.0);
      out[i * 2] = s;
      out[i * 2 + 1] = s;
    }
    return out;
  }

  test('disabled limiter leaves interleaved bus-mix PCM unchanged', () {
    final input = hotInterleaved(frames: 4800);
    final before = Float32List.fromList(input);
    final result = applyProgramLimiterAfterBusMix(
      interleavedStereo: input,
      limiterEnabled: false,
    );
    expect(result.appliedLimiter, isFalse);
    expect(result.defaultExportUsesLimiter, isFalse);
    expect(result.v024Claimed, isFalse);
    expect(result.i060Claimed, isFalse);
    expect(result.interleavedStereo, equals(before));
    expect(result.peak, greaterThan(1.0));
  });

  test('enabled limiter after bus mix brings hot PCM under ceiling', () {
    final input = hotInterleaved(frames: 4800, peak: 2.0);
    final result = applyProgramLimiterAfterBusMix(
      interleavedStereo: input,
      limiterEnabled: true,
      ceilingDbTp: -1.0,
    );
    expect(result.appliedLimiter, isTrue);
    expect(result.defaultExportUsesLimiter, isFalse);
    expect(result.v024Claimed, isFalse);
    expect(result.i060Claimed, isFalse);
    expect(result.peak, lessThanOrEqualTo(1.0));
    final left = <double>[
      for (var i = 0; i < result.interleavedStereo.length; i += 2)
        result.interleavedStereo[i],
    ];
    final right = <double>[
      for (var i = 1; i < result.interleavedStereo.length; i += 2)
        result.interleavedStereo[i],
    ];
    final tp = TruePeakEstimator().peakLinearBuffer([left, right]);
    expect(TruePeakEstimator.toDbTp(tp), lessThanOrEqualTo(-1.0 + 0.1));
  });

  test('limiter stays off unless caller passes enabled true', () {
    // Mirrors ProgramLimiterChoice(enabled: false) default — no invented name.
    const enabled = false;
    final result = applyProgramLimiterAfterBusMix(
      interleavedStereo: hotInterleaved(frames: 480),
      limiterEnabled: enabled,
    );
    expect(result.appliedLimiter, isFalse);
    expect(result.defaultExportUsesLimiter, isFalse);
  });
}
