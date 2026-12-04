/// Dialogue compressor plus target-loudness true-peak limiter.
/// Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'dialogue_cleanup_units.dart';

/// Dynamics + limiter stage of the dialogue cleanup chain.
///
/// Dart-facing compressor fields are in dB / ms and compile to the
/// linear units required by FFmpeg 7.1.5 `acompressor`. The limiter
/// ceiling [truePeakCeilingDbTp] compiles to linear `alimiter` `limit`
/// with `level=false:latency=true`.
final class DialogueMasterLimiterSpec {
  DialogueMasterLimiterSpec({
    required this.targetLufs,
    required this.truePeakCeilingDbTp,
    required this.compressorThresholdDb,
    required this.compressorRatio,
    required this.compressorAttackMs,
    required this.compressorReleaseMs,
    this.compressorMakeupDb = 0.0,
    this.compressorKneeDb = defaultCompressorKneeDb,
    this.limiterAttackMs = defaultLimiterAttackMs,
    this.limiterReleaseMs = defaultLimiterReleaseMs,
  }) {
    _validate();
  }

  /// Tightened slightly inside the FFmpeg linear floor so
  /// [compressorThresholdLinear] stays >= the filter minimum.
  static const compressorThresholdDbMin = -60.2;
  static const compressorThresholdDbMax = 0.0;
  static const compressorRatioMin = 1.0;
  static const compressorRatioMax = 20.0;
  static const compressorAttackMsMin = 0.01;
  static const compressorAttackMsMax = 2000.0;
  static const compressorReleaseMsMin = 0.01;
  static const compressorReleaseMsMax = 9000.0;
  static const compressorMakeupDbMin = 0.0;
  static const compressorMakeupDbMax = 36.12;
  static const compressorKneeDbMin = 0.0;
  static const compressorKneeDbMax = 18.06;
  static const defaultCompressorKneeDb = 6.0;
  static const limiterAttackMsMin = 0.1;
  static const limiterAttackMsMax = 80.0;
  static const limiterReleaseMsMin = 1.0;
  static const limiterReleaseMsMax = 8000.0;
  static const defaultLimiterAttackMs = 5.0;
  static const defaultLimiterReleaseMs = 50.0;
  static const truePeakCeilingDbTpMin = -24.0;
  static const truePeakCeilingDbTpMax = 0.0;

  static const jsonKeys = <String>[
    'targetLufs',
    'truePeakCeilingDbTp',
    'compressorThresholdDb',
    'compressorRatio',
    'compressorAttackMs',
    'compressorReleaseMs',
    'compressorMakeupDb',
    'compressorKneeDb',
    'limiterAttackMs',
    'limiterReleaseMs',
  ];

  final double targetLufs;
  final double truePeakCeilingDbTp;
  final double compressorThresholdDb;
  final double compressorRatio;
  final double compressorAttackMs;
  final double compressorReleaseMs;
  final double compressorMakeupDb;
  final double compressorKneeDb;
  final double limiterAttackMs;
  final double limiterReleaseMs;

  double get compressorThresholdLinear => clampDouble(
    dbToLinearAmplitude(compressorThresholdDb, 'compressorThresholdDb'),
    ffmpegCompressorThresholdLinearMin,
    ffmpegCompressorThresholdLinearMax,
  );

  double get compressorMakeupLinear => clampDouble(
    dbToLinearAmplitude(compressorMakeupDb, 'compressorMakeupDb'),
    ffmpegCompressorMakeupLinearMin,
    ffmpegCompressorMakeupLinearMax,
  );

  double get compressorKneeLinear => clampDouble(
    dbToLinearAmplitude(compressorKneeDb, 'compressorKneeDb'),
    ffmpegKneeLinearMin,
    ffmpegKneeLinearMax,
  );

  double get limiterLimitLinear => clampDouble(
    dbToLinearAmplitude(truePeakCeilingDbTp, 'truePeakCeilingDbTp'),
    ffmpegLimiterLimitLinearMin,
    ffmpegLimiterLimitLinearMax,
  );

  void _validate() {
    requireInRange(
      targetLufs,
      'targetLufs',
      dialogueTargetLufsMin,
      dialogueTargetLufsMax,
    );
    requireInRange(
      truePeakCeilingDbTp,
      'truePeakCeilingDbTp',
      truePeakCeilingDbTpMin,
      truePeakCeilingDbTpMax,
    );
    requireInRange(
      compressorThresholdDb,
      'compressorThresholdDb',
      compressorThresholdDbMin,
      compressorThresholdDbMax,
    );
    requireInRange(
      compressorRatio,
      'compressorRatio',
      compressorRatioMin,
      compressorRatioMax,
    );
    requireInRange(
      compressorAttackMs,
      'compressorAttackMs',
      compressorAttackMsMin,
      compressorAttackMsMax,
    );
    requireInRange(
      compressorReleaseMs,
      'compressorReleaseMs',
      compressorReleaseMsMin,
      compressorReleaseMsMax,
    );
    requireInRange(
      compressorMakeupDb,
      'compressorMakeupDb',
      compressorMakeupDbMin,
      compressorMakeupDbMax,
    );
    requireInRange(
      compressorKneeDb,
      'compressorKneeDb',
      compressorKneeDbMin,
      compressorKneeDbMax,
    );
    requireInRange(
      limiterAttackMs,
      'limiterAttackMs',
      limiterAttackMsMin,
      limiterAttackMsMax,
    );
    requireInRange(
      limiterReleaseMs,
      'limiterReleaseMs',
      limiterReleaseMsMin,
      limiterReleaseMsMax,
    );
  }

  /// Deterministic FFmpeg 7.1.5 `acompressor` fragment.
  String toCompressorFragment() {
    return 'acompressor='
        'threshold=${formatFilterNumber(compressorThresholdLinear)}:'
        'ratio=${formatFilterNumber(compressorRatio)}:'
        'attack=${formatFilterNumber(compressorAttackMs)}:'
        'release=${formatFilterNumber(compressorReleaseMs)}:'
        'makeup=${formatFilterNumber(compressorMakeupLinear)}:'
        'knee=${formatFilterNumber(compressorKneeLinear)}';
  }

  /// Deterministic FFmpeg 7.1.5 `alimiter` fragment.
  String toLimiterFragment() {
    return 'alimiter='
        'limit=${formatFilterNumber(limiterLimitLinear)}:'
        'attack=${formatFilterNumber(limiterAttackMs)}:'
        'release=${formatFilterNumber(limiterReleaseMs)}:'
        'level=false:'
        'latency=true';
  }

  /// Compressor followed by the true-peak limiter.
  String toFilterFragment() =>
      '${toCompressorFragment()},${toLimiterFragment()}';

  Map<String, Object?> toJson() => {
    'targetLufs': targetLufs,
    'truePeakCeilingDbTp': truePeakCeilingDbTp,
    'compressorThresholdDb': compressorThresholdDb,
    'compressorRatio': compressorRatio,
    'compressorAttackMs': compressorAttackMs,
    'compressorReleaseMs': compressorReleaseMs,
    'compressorMakeupDb': compressorMakeupDb,
    'compressorKneeDb': compressorKneeDb,
    'limiterAttackMs': limiterAttackMs,
    'limiterReleaseMs': limiterReleaseMs,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueMasterLimiterSpec fromJson(Map<String, Object?> json) {
    return DialogueMasterLimiterSpec(
      targetLufs: requireJsonFiniteArg(json, 'targetLufs'),
      truePeakCeilingDbTp: requireJsonFiniteArg(json, 'truePeakCeilingDbTp'),
      compressorThresholdDb: requireJsonFiniteArg(
        json,
        'compressorThresholdDb',
      ),
      compressorRatio: requireJsonFiniteArg(json, 'compressorRatio'),
      compressorAttackMs: requireJsonFiniteArg(json, 'compressorAttackMs'),
      compressorReleaseMs: requireJsonFiniteArg(json, 'compressorReleaseMs'),
      compressorMakeupDb: requireJsonFiniteArg(json, 'compressorMakeupDb'),
      compressorKneeDb: requireJsonFiniteArg(json, 'compressorKneeDb'),
      limiterAttackMs: requireJsonFiniteArg(json, 'limiterAttackMs'),
      limiterReleaseMs: requireJsonFiniteArg(json, 'limiterReleaseMs'),
    );
  }

  DialogueMasterLimiterSpec copyWith({
    double? targetLufs,
    double? truePeakCeilingDbTp,
    double? compressorThresholdDb,
    double? compressorRatio,
    double? compressorAttackMs,
    double? compressorReleaseMs,
    double? compressorMakeupDb,
    double? compressorKneeDb,
    double? limiterAttackMs,
    double? limiterReleaseMs,
  }) {
    return DialogueMasterLimiterSpec(
      targetLufs: targetLufs ?? this.targetLufs,
      truePeakCeilingDbTp: truePeakCeilingDbTp ?? this.truePeakCeilingDbTp,
      compressorThresholdDb:
          compressorThresholdDb ?? this.compressorThresholdDb,
      compressorRatio: compressorRatio ?? this.compressorRatio,
      compressorAttackMs: compressorAttackMs ?? this.compressorAttackMs,
      compressorReleaseMs: compressorReleaseMs ?? this.compressorReleaseMs,
      compressorMakeupDb: compressorMakeupDb ?? this.compressorMakeupDb,
      compressorKneeDb: compressorKneeDb ?? this.compressorKneeDb,
      limiterAttackMs: limiterAttackMs ?? this.limiterAttackMs,
      limiterReleaseMs: limiterReleaseMs ?? this.limiterReleaseMs,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueMasterLimiterSpec &&
        other.targetLufs == targetLufs &&
        other.truePeakCeilingDbTp == truePeakCeilingDbTp &&
        other.compressorThresholdDb == compressorThresholdDb &&
        other.compressorRatio == compressorRatio &&
        other.compressorAttackMs == compressorAttackMs &&
        other.compressorReleaseMs == compressorReleaseMs &&
        other.compressorMakeupDb == compressorMakeupDb &&
        other.compressorKneeDb == compressorKneeDb &&
        other.limiterAttackMs == limiterAttackMs &&
        other.limiterReleaseMs == limiterReleaseMs;
  }

  @override
  int get hashCode => Object.hash(
    targetLufs,
    truePeakCeilingDbTp,
    compressorThresholdDb,
    compressorRatio,
    compressorAttackMs,
    compressorReleaseMs,
    compressorMakeupDb,
    compressorKneeDb,
    limiterAttackMs,
    limiterReleaseMs,
  );
}
