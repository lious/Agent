/// Apply optional true-peak limiter to interleaved stereo PCM after bus mix48k.
///
/// Shared play/export post-mix step. Default is off. Does not claim V-024 or
/// I-060 and never forces the limiter onto the default export path.
/// Aligns with local [TruePeakLimiterNode] (same node as I-060 worktree
/// limiter.dart); does not copy unmerged I-060 stream/policy modules.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'buffer.dart';
import 'limiter.dart';

/// Result of optionally limiting mixed program audio after the bus mix.
final class ProgramLimiterAfterBusMixResult {
  const ProgramLimiterAfterBusMixResult({
    required this.interleavedStereo,
    required this.peak,
    required this.appliedLimiter,
  });

  final Float32List interleavedStereo;
  final double peak;
  final bool appliedLimiter;

  /// Always false: limiter is never on the default export path.
  bool get defaultExportUsesLimiter => false;
  bool get v024Claimed => false;
  bool get i060Claimed => false;
}

double _peakOfInterleaved(Float32List interleaved) {
  var peak = 0.0;
  for (final s in interleaved) {
    final a = s.abs();
    if (a > peak) peak = a;
  }
  return peak;
}

/// When [limiterEnabled] is false, returns the same PCM unchanged.
/// When true, runs [TruePeakLimiterNode] on de-interleaved stereo @ 48 kHz
/// and returns delay-compensated interleaved PCM (length error ≤ 1 sample).
ProgramLimiterAfterBusMixResult applyProgramLimiterAfterBusMix({
  required Float32List interleavedStereo,
  required bool limiterEnabled,
  double ceilingDbTp = -1.0,
  int sampleRate = 48000,
  TruePeakLimiterNode? limiter,
}) {
  if (interleavedStereo.length % 2 != 0) {
    throw ArgumentError('interleaved stereo length must be even');
  }
  if (!limiterEnabled) {
    return ProgramLimiterAfterBusMixResult(
      interleavedStereo: interleavedStereo,
      peak: _peakOfInterleaved(interleavedStereo),
      appliedLimiter: false,
    );
  }
  final frames = interleavedStereo.length ~/ 2;
  final left = List<double>.filled(frames, 0);
  final right = List<double>.filled(frames, 0);
  for (var i = 0; i < frames; i++) {
    left[i] = interleavedStereo[i * 2];
    right[i] = interleavedStereo[i * 2 + 1];
  }
  final node = limiter ?? TruePeakLimiterNode();
  final (out, _) = node.process(
    AudioBuffer.stereo(left, right, sampleRate: sampleRate),
    ceilingDbTp: ceilingDbTp,
  );
  final outFrames = out.frames;
  final interleaved = Float32List(outFrames * 2);
  for (var i = 0; i < outFrames; i++) {
    interleaved[i * 2] = out.planes[0][i];
    interleaved[i * 2 + 1] = out.planes[1][i];
  }
  // Length may differ by ≤ 1 sample vs input; callers using sampleCount from
  // the mix recipe keep the recipe count — pad/truncate to input frames.
  final matched = Float32List(frames * 2);
  final copy = math.min(frames, outFrames);
  matched.setRange(0, copy * 2, interleaved);
  return ProgramLimiterAfterBusMixResult(
    interleavedStereo: matched,
    peak: _peakOfInterleaved(matched),
    appliedLimiter: true,
  );
}
