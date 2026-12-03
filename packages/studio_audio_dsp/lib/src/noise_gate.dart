/// Simple downward noise gate with range (maximum closed attenuation).
/// Web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'buffer.dart';
import 'codes.dart';
import 'dsp_math.dart';

final class NoiseGate {
  NoiseGate({
    required this.sampleRate,
    this.thresholdDb = -50,
    this.attackMs = 5,
    this.releaseMs = 50,
    this.rangeDb = 80,
    this.bypassed = false,
  }) {
    _validate();
    _updateCoeffs();
  }

  final int sampleRate;

  /// Open the gate when the linked peak is at or above this level.
  double thresholdDb;

  /// Time to open (gain rising toward unity).
  double attackMs;

  /// Time to close (gain falling toward the range floor).
  double releaseMs;

  /// Maximum attenuation when closed, as a positive dB amount
  /// (80 means the closed gain is −80 dB). Also accepted as the
  /// "attenuation range" of a downward gate.
  double rangeDb;
  bool bypassed;

  double _gain = 1;
  double _attackCoeff = 0;
  double _releaseCoeff = 0;
  double lastGainLinear = 1;
  double lastGainDb = 0;

  void _validate() {
    if (sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'gate.sampleRate');
    }
    if (![thresholdDb, attackMs, releaseMs, rangeDb].every((v) => v.isFinite)) {
      throw const StudioException(dspNonFiniteInput, 'gate');
    }
    if (attackMs < 0 || releaseMs < 0 || rangeDb < 0) {
      throw const StudioException(dspUnsupportedLayout, 'gate.envelope');
    }
  }

  void _updateCoeffs() {
    _attackCoeff = smoothingCoeff(attackMs / 1000.0, sampleRate);
    _releaseCoeff = smoothingCoeff(releaseMs / 1000.0, sampleRate);
  }

  void applyParameters({
    double? thresholdDb,
    double? attackMs,
    double? releaseMs,
    double? rangeDb,
    bool? bypassed,
  }) {
    if (thresholdDb != null) this.thresholdDb = thresholdDb;
    if (attackMs != null) this.attackMs = attackMs;
    if (releaseMs != null) this.releaseMs = releaseMs;
    if (rangeDb != null) this.rangeDb = rangeDb;
    if (bypassed != null) this.bypassed = bypassed;
    _validate();
    _updateCoeffs();
  }

  void reset() {
    _gain = 1;
    lastGainLinear = 1;
    lastGainDb = 0;
  }

  double process(double x) {
    final gain = advancePeak(x.abs());
    return finiteOrZero(x * gain);
  }

  AudioBuffer processBuffer(AudioBuffer input) {
    if (input.sampleRate != sampleRate) {
      throw const StudioException(dspUnsupportedLayout, 'gate.sampleRate');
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
      lastGainLinear = 1;
      lastGainDb = 0;
      return 1;
    }
    final levelDb = linearToDb(peakLinear);
    final closed = dbToLinear(-rangeDb);
    final target = levelDb >= thresholdDb ? 1.0 : closed;
    final coeff = target > _gain ? _attackCoeff : _releaseCoeff;
    _gain = target + (_gain - target) * coeff;
    if (!_gain.isFinite || _gain < 0) _gain = 0;
    lastGainLinear = _gain;
    lastGainDb = linearToDb(_gain);
    return _gain;
  }
}
