/// Sidechain auto-ducker: a vocal (or other) key envelope lowers a
/// programme / music bed. Web-safe: no dart:io.
///
/// When the linked sidechain peak is above [thresholdDb], the programme
/// is attenuated by [reductionDb] after a smooth [attackMs]. After the
/// key falls back below the threshold, [holdMs] is waited out and the
/// gain then recovers over [releaseMs]. The per-sample gain is a
/// one-pole envelope, so it does not click; outputs are finite.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'buffer.dart';
import 'codes.dart';
import 'dsp_math.dart';

final class DuckingTrace {
  const DuckingTrace({required this.gainLinear, required this.maxReductionDb});

  final List<double> gainLinear;
  final double maxReductionDb;
}

final class AutoDuckingProcessor {
  AutoDuckingProcessor({
    required this.sampleRate,
    this.thresholdDb = -32,
    this.reductionDb = 9,
    this.attackMs = 20,
    this.releaseMs = 250,
    this.holdMs = 50,
  }) {
    _validate();
    _updateCoeffs();
  }

  final int sampleRate;
  double thresholdDb;
  double reductionDb;
  double attackMs;
  double releaseMs;
  double holdMs;

  double _grDb = 0;
  int _holdRemaining = 0;
  double _attackCoeff = 0;
  double _releaseCoeff = 0;

  void _validate() {
    if (sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'ducker.sampleRate');
    }
    final params = [thresholdDb, reductionDb, attackMs, releaseMs, holdMs];
    if (!params.every((value) => value.isFinite)) {
      throw const StudioException(dspNonFiniteInput, 'ducker');
    }
    if (reductionDb < 0 || attackMs < 0 || releaseMs < 0 || holdMs < 0) {
      throw const StudioException(dspUnsupportedLayout, 'ducker.envelope');
    }
  }

  void _updateCoeffs() {
    _attackCoeff = smoothingCoeff(attackMs / 1000.0, sampleRate);
    _releaseCoeff = smoothingCoeff(releaseMs / 1000.0, sampleRate);
  }

  void applyParameters({
    double? thresholdDb,
    double? reductionDb,
    double? attackMs,
    double? releaseMs,
    double? holdMs,
  }) {
    if (thresholdDb != null) this.thresholdDb = thresholdDb;
    if (reductionDb != null) this.reductionDb = reductionDb;
    if (attackMs != null) this.attackMs = attackMs;
    if (releaseMs != null) this.releaseMs = releaseMs;
    if (holdMs != null) this.holdMs = holdMs;
    _validate();
    _updateCoeffs();
  }

  void reset() {
    _grDb = 0;
    _holdRemaining = 0;
  }

  double processSample({required double program, required double sidechain}) {
    final gain = advanceSidechain(sidechain.abs());
    return finiteOrZero(program * gain);
  }

  /// Advance the envelope from a linked sidechain peak and return the
  /// linear programme gain for this sample.
  double advanceSidechain(double sidechainPeakLinear) {
    final levelDb = linearToDb(sidechainPeakLinear);
    if (levelDb >= thresholdDb) {
      _holdRemaining = math.max(0, (holdMs / 1000.0 * sampleRate).round());
    } else if (_holdRemaining > 0) {
      _holdRemaining -= 1;
    }
    final open = levelDb >= thresholdDb || _holdRemaining > 0;
    final desired = open ? reductionDb : 0.0;
    final coeff = desired > _grDb ? _attackCoeff : _releaseCoeff;
    _grDb = desired + (_grDb - desired) * coeff;
    if (!_grDb.isFinite || _grDb < 0) _grDb = 0;
    return dbToLinear(-_grDb);
  }

  (AudioBuffer, DuckingTrace) process({
    required AudioBuffer program,
    required AudioBuffer sidechain,
  }) {
    if (program.sampleRate != sampleRate ||
        sidechain.sampleRate != sampleRate) {
      throw const StudioException(dspUnsupportedLayout, 'ducker.sampleRate');
    }
    final frames = math.min(program.frames, sidechain.frames);
    final planes = [
      for (var c = 0; c < program.channels; c++) List<double>.filled(frames, 0),
    ];
    final gains = List<double>.filled(frames, 1);
    var maxReduction = 0.0;
    for (var i = 0; i < frames; i++) {
      var peak = 0.0;
      for (final plane in sidechain.planes) {
        if (i < plane.length) {
          final a = plane[i].abs();
          if (a > peak) peak = a;
        }
      }
      final gain = advanceSidechain(peak);
      gains[i] = gain;
      final reduction = gain < 1 ? -linearToDb(gain) : 0.0;
      if (reduction > maxReduction) maxReduction = reduction;
      for (var c = 0; c < planes.length; c++) {
        final x = i < program.planes[c].length ? program.planes[c][i] : 0.0;
        planes[c][i] = finiteOrZero(x * gain);
      }
    }
    return (
      AudioBuffer(sampleRate: sampleRate, planes: planes),
      DuckingTrace(gainLinear: gains, maxReductionDb: maxReduction),
    );
  }
}
