/// Feed-forward peak compressor with linked multi-channel detection.
/// Web-safe: no dart:io. Numerically stable: no NaN/Inf on the output.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'buffer.dart';
import 'codes.dart';
import 'dsp_math.dart';

/// Static hard-knee gain reduction in dB for a given input level.
double compressorGainReductionDb({
  required double levelDb,
  required double thresholdDb,
  required double ratio,
}) {
  if (ratio < 1) ratio = 1;
  if (levelDb <= thresholdDb) return 0;
  return (levelDb - thresholdDb) * (1 - 1 / ratio);
}

final class DynamicsCompressor {
  DynamicsCompressor({
    required this.sampleRate,
    this.thresholdDb = -20,
    this.ratio = 4,
    this.attackMs = 10,
    this.releaseMs = 100,
    this.makeupDb = 0,
    this.bypassed = false,
  }) {
    _validate();
    _updateCoeffs();
  }

  final int sampleRate;
  double thresholdDb;
  double ratio;
  double attackMs;
  double releaseMs;
  double makeupDb;
  bool bypassed;

  double _grDb = 0;
  double _attackCoeff = 0;
  double _releaseCoeff = 0;
  double lastGainReductionDb = 0;

  void _validate() {
    if (sampleRate <= 0) {
      throw const StudioException(
        dspUnsupportedLayout,
        'compressor.sampleRate',
      );
    }
    if (![
      thresholdDb,
      ratio,
      attackMs,
      releaseMs,
      makeupDb,
    ].every((v) => v.isFinite)) {
      throw const StudioException(dspNonFiniteInput, 'compressor');
    }
    if (ratio < 1) {
      throw const StudioException(dspUnsupportedLayout, 'compressor.ratio');
    }
    if (attackMs < 0 || releaseMs < 0) {
      throw const StudioException(dspUnsupportedLayout, 'compressor.envelope');
    }
  }

  void _updateCoeffs() {
    _attackCoeff = smoothingCoeff(attackMs / 1000.0, sampleRate);
    _releaseCoeff = smoothingCoeff(releaseMs / 1000.0, sampleRate);
  }

  /// Recompute coefficients after a live parameter change.
  void applyParameters({
    double? thresholdDb,
    double? ratio,
    double? attackMs,
    double? releaseMs,
    double? makeupDb,
    bool? bypassed,
  }) {
    if (thresholdDb != null) this.thresholdDb = thresholdDb;
    if (ratio != null) this.ratio = ratio;
    if (attackMs != null) this.attackMs = attackMs;
    if (releaseMs != null) this.releaseMs = releaseMs;
    if (makeupDb != null) this.makeupDb = makeupDb;
    if (bypassed != null) this.bypassed = bypassed;
    _validate();
    _updateCoeffs();
  }

  void reset() {
    _grDb = 0;
    lastGainReductionDb = 0;
  }

  double process(double x) {
    final gain = advancePeak(x.abs());
    return finiteOrZero(x * gain);
  }

  /// Linked stereo/multi-channel: one detector from the frame peak.
  AudioBuffer processBuffer(AudioBuffer input) {
    if (input.sampleRate != sampleRate) {
      throw const StudioException(
        dspUnsupportedLayout,
        'compressor.sampleRate',
      );
    }
    if (bypassed) return input.copy();
    final planes = [for (final plane in input.planes) List<double>.from(plane)];
    for (var i = 0; i < input.frames; i++) {
      var peak = 0.0;
      for (final plane in input.planes) {
        final a = plane[i].abs();
        if (a > peak) peak = a;
      }
      final gain = advancePeak(peak);
      for (var c = 0; c < planes.length; c++) {
        planes[c][i] = finiteOrZero(input.planes[c][i] * gain);
      }
    }
    return AudioBuffer(sampleRate: sampleRate, planes: planes);
  }

  double advancePeak(double peakLinear) {
    if (bypassed) {
      lastGainReductionDb = 0;
      return dbToLinear(makeupDb);
    }
    final levelDb = linearToDb(peakLinear);
    final desired = compressorGainReductionDb(
      levelDb: levelDb,
      thresholdDb: thresholdDb,
      ratio: ratio,
    );
    final coeff = desired > _grDb ? _attackCoeff : _releaseCoeff;
    _grDb = desired + (_grDb - desired) * coeff;
    if (!_grDb.isFinite || _grDb < 0) _grDb = 0;
    lastGainReductionDb = _grDb;
    return dbToLinear(-_grDb + makeupDb);
  }
}
