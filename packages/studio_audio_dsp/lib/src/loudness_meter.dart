/// ITU-R BS.1770-4 / EBU R128 loudness meter: momentary 400 ms,
/// short-term 3 s, integrated with −70 LUFS absolute and −10 LU
/// relative gating, plus 4× true-peak.
library;

import 'dart:math' as math;

import 'buffer.dart';
import 'k_weighting.dart';
import 'reading.dart';
import 'true_peak.dart';

final class LoudnessMeter {
  LoudnessMeter({
    TruePeakEstimator? truePeak,
    this.absoluteGateLufs = -70.0,
    this.relativeGateLu = 10.0,
  }) : truePeak = truePeak ?? TruePeakEstimator();

  final TruePeakEstimator truePeak;
  final double absoluteGateLufs;
  final double relativeGateLu;

  static const _offset = -0.691;

  /// BS.1770-4 channel weights. LFE (index 3 in 5.1) is excluded.
  static List<double> channelWeights(int channels) {
    return switch (channels) {
      1 => const [1.0],
      2 => const [1.0, 1.0],
      6 => const [1.0, 1.0, 1.0, 0.0, 1.41, 1.41],
      _ => List<double>.filled(channels, 1.0),
    };
  }

  static double lufsFromMeanSquare(double meanSquare) {
    if (meanSquare <= 0) return double.negativeInfinity;
    return _offset + 10 * math.log(meanSquare) / math.ln10;
  }

  static double meanSquareThreshold(double lufs) {
    return math.pow(10, (lufs - _offset) / 10).toDouble();
  }

  LoudnessReading analyze(AudioBuffer buffer) {
    final weights = channelWeights(buffer.channels);
    final weighting = KWeighting.forSampleRate(buffer.sampleRate);
    final filtered = [
      for (final plane in buffer.planes) weighting.process(plane),
    ];
    final hop = math.max(1, (buffer.sampleRate * 0.1).round());
    final blockM = math.max(1, (buffer.sampleRate * 0.4).round());
    final blockS = math.max(1, (buffer.sampleRate * 3.0).round());
    final blockSquares = <double>[];
    var maxMomentaryMs = 0.0;
    for (var start = 0; start + blockM <= buffer.frames; start += hop) {
      final z = _weightedMeanSquare(filtered, weights, start, blockM);
      blockSquares.add(z);
      if (z > maxMomentaryMs) maxMomentaryMs = z;
    }
    final lastMomentaryStart = buffer.frames - blockM;
    final momentaryPartial = lastMomentaryStart < 0;
    final momentaryMs = _weightedMeanSquare(
      filtered,
      weights,
      math.max(0, lastMomentaryStart),
      momentaryPartial ? buffer.frames : blockM,
    );
    final lastShortStart = buffer.frames - blockS;
    final shortTermPartial = lastShortStart < 0;
    final shortMs = _weightedMeanSquare(
      filtered,
      weights,
      math.max(0, lastShortStart),
      shortTermPartial ? buffer.frames : blockS,
    );

    final absoluteThreshold = meanSquareThreshold(absoluteGateLufs);
    final afterAbsolute = [
      for (final z in blockSquares)
        if (z >= absoluteThreshold) z,
    ];
    var integrated = double.nan;
    var silence = false;
    if (afterAbsolute.isEmpty) {
      silence = buffer.frames == 0 || _isQuiet(filtered);
      integrated = double.negativeInfinity;
    } else {
      final absMean = _mean(afterAbsolute);
      final relativeThreshold =
          meanSquareThreshold(lufsFromMeanSquare(absMean) - relativeGateLu);
      final afterRelative = [
        for (final z in afterAbsolute)
          if (z >= relativeThreshold) z,
      ];
      if (afterRelative.isEmpty) {
        silence = true;
        integrated = double.negativeInfinity;
      } else {
        integrated = lufsFromMeanSquare(_mean(afterRelative));
        silence = false;
      }
    }

    var samplePeak = 0.0;
    for (final plane in buffer.planes) {
      for (final sample in plane) {
        final abs = sample.abs();
        if (abs > samplePeak) samplePeak = abs;
      }
    }
    final tp = truePeak.peakLinearBuffer(buffer.planes);
    final reading = LoudnessReading(
      integratedLufs: LoudnessReading.finiteOrNull(integrated),
      momentaryLufs: LoudnessReading.finiteOrNull(lufsFromMeanSquare(momentaryMs)),
      shortTermLufs: LoudnessReading.finiteOrNull(lufsFromMeanSquare(shortMs)),
      truePeakDbTp: LoudnessReading.finiteOrNull(TruePeakEstimator.toDbTp(tp)),
      maxMomentaryLufs: LoudnessReading.finiteOrNull(
        lufsFromMeanSquare(maxMomentaryMs),
      ),
      samplePeakDb: LoudnessReading.finiteOrNull(
        TruePeakEstimator.toDbTp(samplePeak),
      ),
      isSilence: silence,
      silenceFloorLufs: absoluteGateLufs,
      shortTermPartial: shortTermPartial,
      momentaryPartial: momentaryPartial,
    );
    _assertFiniteJson(reading);
    return reading;
  }

  static bool _isQuiet(List<List<double>> planes) {
    for (final plane in planes) {
      for (final sample in plane) {
        if (sample.abs() > 1e-12) return false;
      }
    }
    return true;
  }

  static double _weightedMeanSquare(
    List<List<double>> planes,
    List<double> weights,
    int start,
    int length,
  ) {
    if (length <= 0) return 0;
    var sum = 0.0;
    for (var channel = 0; channel < planes.length; channel++) {
      final weight = channel < weights.length ? weights[channel] : 1.0;
      if (weight == 0) continue;
      var acc = 0.0;
      final plane = planes[channel];
      final end = math.min(start + length, plane.length);
      for (var i = start; i < end; i++) {
        final s = plane[i];
        acc += s * s;
      }
      final count = end - start;
      if (count > 0) sum += weight * (acc / count);
    }
    return sum;
  }

  static double _mean(List<double> values) {
    var sum = 0.0;
    for (final value in values) {
      sum += value;
    }
    return sum / values.length;
  }

  static void _assertFiniteJson(LoudnessReading reading) {
    for (final value in reading.toJson().values) {
      if (value is double && !value.isFinite) {
        throw StateError('NaN/Inf leaked into loudness JSON');
      }
    }
  }
}
