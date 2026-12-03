/// Dynamics compressor specification compiled to FFmpeg `acompressor`.
/// Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'fx_units.dart';

/// Downward compressor whose Dart-facing parameters are in dB / ms,
/// compiled to the linear units required by FFmpeg 7.1.5 `acompressor`.
final class DynamicsCompressorSpec {
  DynamicsCompressorSpec({
    required this.thresholdDb,
    required this.ratio,
    required this.attackMs,
    required this.releaseMs,
    this.makeupDb = 0.0,
    this.kneeDb = defaultKneeDb,
    this.bypass = false,
  }) {
    _validate();
  }

  /// Tightened slightly inside the FFmpeg linear floor so
  /// [thresholdLinear] is always >= [ffmpegCompressorThresholdLinearMin].
  static const thresholdDbMin = -60.2;
  static const thresholdDbMax = 0.0;
  static const ratioMin = 1.0;
  static const ratioMax = 20.0;
  static const attackMsMin = 0.01;
  static const attackMsMax = 2000.0;
  static const releaseMsMin = 0.01;
  static const releaseMsMax = 9000.0;
  static const makeupDbMin = 0.0;

  /// 20 * log10(64) is about 36.1236 dB; stay just inside the ceiling.
  static const makeupDbMax = 36.12;
  static const kneeDbMin = 0.0;

  /// 20 * log10(8) is about 18.0618 dB; stay just inside the ceiling.
  static const kneeDbMax = 18.06;
  static const defaultKneeDb = 9.0;

  static const jsonKeys = <String>[
    'thresholdDb',
    'ratio',
    'attackMs',
    'releaseMs',
    'makeupDb',
    'kneeDb',
    'bypass',
  ];

  final double thresholdDb;
  final double ratio;
  final double attackMs;
  final double releaseMs;
  final double makeupDb;
  final double kneeDb;
  final bool bypass;

  /// Linear amplitude expected by FFmpeg `acompressor=threshold=`.
  double get thresholdLinear =>
      clampDouble(
        dbToLinearAmplitude(thresholdDb, 'thresholdDb'),
        ffmpegCompressorThresholdLinearMin,
        ffmpegCompressorThresholdLinearMax,
      );

  /// Linear makeup gain expected by FFmpeg `acompressor=makeup=`.
  double get makeupLinear =>
      clampDouble(
        dbToLinearAmplitude(makeupDb, 'makeupDb'),
        ffmpegCompressorMakeupLinearMin,
        ffmpegCompressorMakeupLinearMax,
      );

  /// Linear knee expected by FFmpeg `acompressor=knee=`.
  double get kneeLinear =>
      clampDouble(
        dbToLinearAmplitude(kneeDb, 'kneeDb'),
        ffmpegKneeLinearMin,
        ffmpegKneeLinearMax,
      );

  void _validate() {
    requireInRange(thresholdDb, 'thresholdDb', thresholdDbMin, thresholdDbMax);
    requireInRange(ratio, 'ratio', ratioMin, ratioMax);
    requireInRange(attackMs, 'attackMs', attackMsMin, attackMsMax);
    requireInRange(releaseMs, 'releaseMs', releaseMsMin, releaseMsMax);
    requireInRange(makeupDb, 'makeupDb', makeupDbMin, makeupDbMax);
    requireInRange(kneeDb, 'kneeDb', kneeDbMin, kneeDbMax);
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when [bypass] is set.
  String? toFilterFragment() {
    if (bypass) return null;
    return 'acompressor='
        'threshold=${formatFilterNumber(thresholdLinear)}:'
        'ratio=${formatFilterNumber(ratio)}:'
        'attack=${formatFilterNumber(attackMs)}:'
        'release=${formatFilterNumber(releaseMs)}:'
        'makeup=${formatFilterNumber(makeupLinear)}:'
        'knee=${formatFilterNumber(kneeLinear)}';
  }

  Map<String, Object?> toJson() => {
    'thresholdDb': thresholdDb,
    'ratio': ratio,
    'attackMs': attackMs,
    'releaseMs': releaseMs,
    'makeupDb': makeupDb,
    'kneeDb': kneeDb,
    'bypass': bypass,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DynamicsCompressorSpec fromJson(Map<String, Object?> json) {
    return DynamicsCompressorSpec(
      thresholdDb: requireJsonFiniteArg(json, 'thresholdDb'),
      ratio: requireJsonFiniteArg(json, 'ratio'),
      attackMs: requireJsonFiniteArg(json, 'attackMs'),
      releaseMs: requireJsonFiniteArg(json, 'releaseMs'),
      makeupDb: requireJsonFiniteArg(json, 'makeupDb'),
      kneeDb: requireJsonFiniteArg(json, 'kneeDb'),
      bypass: requireJsonBoolArg(json, 'bypass'),
    );
  }

  DynamicsCompressorSpec copyWith({
    double? thresholdDb,
    double? ratio,
    double? attackMs,
    double? releaseMs,
    double? makeupDb,
    double? kneeDb,
    bool? bypass,
  }) {
    return DynamicsCompressorSpec(
      thresholdDb: thresholdDb ?? this.thresholdDb,
      ratio: ratio ?? this.ratio,
      attackMs: attackMs ?? this.attackMs,
      releaseMs: releaseMs ?? this.releaseMs,
      makeupDb: makeupDb ?? this.makeupDb,
      kneeDb: kneeDb ?? this.kneeDb,
      bypass: bypass ?? this.bypass,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DynamicsCompressorSpec &&
        other.thresholdDb == thresholdDb &&
        other.ratio == ratio &&
        other.attackMs == attackMs &&
        other.releaseMs == releaseMs &&
        other.makeupDb == makeupDb &&
        other.kneeDb == kneeDb &&
        other.bypass == bypass;
  }

  @override
  int get hashCode => Object.hash(
    thresholdDb,
    ratio,
    attackMs,
    releaseMs,
    makeupDb,
    kneeDb,
    bypass,
  );
}
