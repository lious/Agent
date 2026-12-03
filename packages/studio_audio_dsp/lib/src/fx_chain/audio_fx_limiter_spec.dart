/// Safety limiter specification compiled to FFmpeg `alimiter`.
/// Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'fx_units.dart';

/// Lookahead limiter used as the optional last stage of an FX chain.
///
/// [limitDb] is a dBFS ceiling compiled to the linear `limit` argument
/// of FFmpeg 7.1.5 `alimiter` (0.0625..1). [compensateLatency] defaults
/// to true so the lookahead delay does not change the output duration.
final class AudioFxLimiterSpec {
  AudioFxLimiterSpec({
    required this.limitDb,
    this.attackMs = defaultAttackMs,
    this.releaseMs = defaultReleaseMs,
    this.autoLevel = false,
    this.compensateLatency = true,
    this.bypass = false,
  }) {
    _validate();
  }

  static const limitDbMin = -24.0;
  static const limitDbMax = 0.0;
  static const attackMsMin = 0.1;
  static const attackMsMax = 80.0;
  static const releaseMsMin = 1.0;
  static const releaseMsMax = 8000.0;
  static const defaultAttackMs = 5.0;
  static const defaultReleaseMs = 50.0;
  static const defaultLimitDb = -1.0;

  static const jsonKeys = <String>[
    'limitDb',
    'attackMs',
    'releaseMs',
    'autoLevel',
    'compensateLatency',
    'bypass',
  ];

  final double limitDb;
  final double attackMs;
  final double releaseMs;

  /// FFmpeg `level` auto-makeup. Defaults to false so the chain's
  /// makeup gain stays deterministic.
  final bool autoLevel;

  /// FFmpeg `latency` delay compensation. Defaults to true so the
  /// output duration matches the input.
  final bool compensateLatency;
  final bool bypass;

  /// Linear ceiling expected by FFmpeg `alimiter=limit=`.
  double get limitLinear =>
      clampDouble(
        dbToLinearAmplitude(limitDb, 'limitDb'),
        ffmpegLimiterLimitLinearMin,
        ffmpegLimiterLimitLinearMax,
      );

  void _validate() {
    requireInRange(limitDb, 'limitDb', limitDbMin, limitDbMax);
    requireInRange(attackMs, 'attackMs', attackMsMin, attackMsMax);
    requireInRange(releaseMs, 'releaseMs', releaseMsMin, releaseMsMax);
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when [bypass] is set.
  String? toFilterFragment() {
    if (bypass) return null;
    return 'alimiter='
        'limit=${formatFilterNumber(limitLinear)}:'
        'attack=${formatFilterNumber(attackMs)}:'
        'release=${formatFilterNumber(releaseMs)}:'
        'level=${autoLevel ? 'true' : 'false'}:'
        'latency=${compensateLatency ? 'true' : 'false'}';
  }

  Map<String, Object?> toJson() => {
    'limitDb': limitDb,
    'attackMs': attackMs,
    'releaseMs': releaseMs,
    'autoLevel': autoLevel,
    'compensateLatency': compensateLatency,
    'bypass': bypass,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFxLimiterSpec fromJson(Map<String, Object?> json) {
    return AudioFxLimiterSpec(
      limitDb: requireJsonFiniteArg(json, 'limitDb'),
      attackMs: requireJsonFiniteArg(json, 'attackMs'),
      releaseMs: requireJsonFiniteArg(json, 'releaseMs'),
      autoLevel: requireJsonBoolArg(json, 'autoLevel'),
      compensateLatency: requireJsonBoolArg(json, 'compensateLatency'),
      bypass: requireJsonBoolArg(json, 'bypass'),
    );
  }

  AudioFxLimiterSpec copyWith({
    double? limitDb,
    double? attackMs,
    double? releaseMs,
    bool? autoLevel,
    bool? compensateLatency,
    bool? bypass,
  }) {
    return AudioFxLimiterSpec(
      limitDb: limitDb ?? this.limitDb,
      attackMs: attackMs ?? this.attackMs,
      releaseMs: releaseMs ?? this.releaseMs,
      autoLevel: autoLevel ?? this.autoLevel,
      compensateLatency: compensateLatency ?? this.compensateLatency,
      bypass: bypass ?? this.bypass,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFxLimiterSpec &&
        other.limitDb == limitDb &&
        other.attackMs == attackMs &&
        other.releaseMs == releaseMs &&
        other.autoLevel == autoLevel &&
        other.compensateLatency == compensateLatency &&
        other.bypass == bypass;
  }

  @override
  int get hashCode => Object.hash(
    limitDb,
    attackMs,
    releaseMs,
    autoLevel,
    compensateLatency,
    bypass,
  );
}
