/// Noise gate specification compiled to FFmpeg `agate`.
/// Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'fx_units.dart';

/// Downward noise gate whose Dart-facing threshold and closed-gate
/// range are in dB, compiled to the linear amplitudes required by
/// FFmpeg 7.1.5 `agate`.
final class NoiseGateSpec {
  NoiseGateSpec({
    required this.thresholdDb,
    required this.ratio,
    required this.rangeDb,
    required this.attackMs,
    required this.releaseMs,
    this.bypass = false,
  }) {
    _validate();
  }

  static const thresholdDbMin = -90.0;
  static const thresholdDbMax = 0.0;
  static const ratioMin = 1.0;
  static const ratioMax = 9000.0;

  /// Closed-gate gain in dBFS. 0 dB means no reduction; -90 dB is a
  /// near-mute floor (FFmpeg `range` is a linear amplitude, 0..1).
  static const rangeDbMin = -90.0;
  static const rangeDbMax = 0.0;
  static const attackMsMin = 0.01;
  static const attackMsMax = 9000.0;
  static const releaseMsMin = 0.01;
  static const releaseMsMax = 9000.0;

  static const jsonKeys = <String>[
    'thresholdDb',
    'ratio',
    'rangeDb',
    'attackMs',
    'releaseMs',
    'bypass',
  ];

  final double thresholdDb;
  final double ratio;

  /// Closed-gate output gain in dB (non-positive).
  final double rangeDb;
  final double attackMs;
  final double releaseMs;
  final bool bypass;

  /// Linear amplitude expected by FFmpeg `agate=threshold=`.
  double get thresholdLinear =>
      clampDouble(dbToLinearAmplitude(thresholdDb, 'thresholdDb'), 0.0, 1.0);

  /// Linear closed-gate gain expected by FFmpeg `agate=range=`.
  double get rangeLinear =>
      clampDouble(dbToLinearAmplitude(rangeDb, 'rangeDb'), 0.0, 1.0);

  void _validate() {
    requireInRange(thresholdDb, 'thresholdDb', thresholdDbMin, thresholdDbMax);
    requireInRange(ratio, 'ratio', ratioMin, ratioMax);
    requireInRange(rangeDb, 'rangeDb', rangeDbMin, rangeDbMax);
    requireInRange(attackMs, 'attackMs', attackMsMin, attackMsMax);
    requireInRange(releaseMs, 'releaseMs', releaseMsMin, releaseMsMax);
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when [bypass] is set.
  String? toFilterFragment() {
    if (bypass) return null;
    return 'agate='
        'threshold=${formatFilterNumber(thresholdLinear)}:'
        'ratio=${formatFilterNumber(ratio)}:'
        'range=${formatFilterNumber(rangeLinear)}:'
        'attack=${formatFilterNumber(attackMs)}:'
        'release=${formatFilterNumber(releaseMs)}';
  }

  Map<String, Object?> toJson() => {
    'thresholdDb': thresholdDb,
    'ratio': ratio,
    'rangeDb': rangeDb,
    'attackMs': attackMs,
    'releaseMs': releaseMs,
    'bypass': bypass,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static NoiseGateSpec fromJson(Map<String, Object?> json) {
    return NoiseGateSpec(
      thresholdDb: requireJsonFiniteArg(json, 'thresholdDb'),
      ratio: requireJsonFiniteArg(json, 'ratio'),
      rangeDb: requireJsonFiniteArg(json, 'rangeDb'),
      attackMs: requireJsonFiniteArg(json, 'attackMs'),
      releaseMs: requireJsonFiniteArg(json, 'releaseMs'),
      bypass: requireJsonBoolArg(json, 'bypass'),
    );
  }

  NoiseGateSpec copyWith({
    double? thresholdDb,
    double? ratio,
    double? rangeDb,
    double? attackMs,
    double? releaseMs,
    bool? bypass,
  }) {
    return NoiseGateSpec(
      thresholdDb: thresholdDb ?? this.thresholdDb,
      ratio: ratio ?? this.ratio,
      rangeDb: rangeDb ?? this.rangeDb,
      attackMs: attackMs ?? this.attackMs,
      releaseMs: releaseMs ?? this.releaseMs,
      bypass: bypass ?? this.bypass,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NoiseGateSpec &&
        other.thresholdDb == thresholdDb &&
        other.ratio == ratio &&
        other.rangeDb == rangeDb &&
        other.attackMs == attackMs &&
        other.releaseMs == releaseMs &&
        other.bypass == bypass;
  }

  @override
  int get hashCode => Object.hash(
    thresholdDb,
    ratio,
    rangeDb,
    attackMs,
    releaseMs,
    bypass,
  );
}
