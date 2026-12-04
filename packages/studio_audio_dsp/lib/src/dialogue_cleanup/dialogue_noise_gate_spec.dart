/// Dialogue noise-gate / optional FFT denoise specification compiled
/// to FFmpeg `agate` and `afftdn`. Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'dialogue_cleanup_units.dart';

/// Downward noise gate whose Dart-facing threshold and closed-gate
/// range are in dB, compiled to the linear amplitudes required by
/// FFmpeg 7.1.5 `agate`. A positive [afftdnReductionDb] prepends a
/// mild `afftdn` stage.
final class DialogueNoiseGateSpec {
  DialogueNoiseGateSpec({
    required this.thresholdDb,
    required this.rangeDb,
    required this.attackMs,
    required this.releaseMs,
    this.ratio = defaultRatio,
    this.afftdnReductionDb = 0.0,
    this.afftdnNoiseFloorDb,
  }) {
    _validate();
  }

  static const thresholdDbMin = -90.0;
  static const thresholdDbMax = 0.0;
  static const rangeDbMin = -90.0;
  static const rangeDbMax = 0.0;
  static const ratioMin = 1.0;
  static const ratioMax = 9000.0;
  static const defaultRatio = 10.0;
  static const attackMsMin = 0.01;
  static const attackMsMax = 9000.0;
  static const releaseMsMin = 0.01;
  static const releaseMsMax = 9000.0;

  static const jsonKeys = <String>[
    'thresholdDb',
    'rangeDb',
    'attackMs',
    'releaseMs',
    'ratio',
    'afftdnReductionDb',
    'afftdnNoiseFloorDb',
  ];

  /// Open/close threshold in dBFS, compiled to linear `threshold`.
  final double thresholdDb;

  /// Closed-gate output gain in dB (non-positive).
  final double rangeDb;
  final double attackMs;
  final double releaseMs;
  final double ratio;

  /// FFmpeg `afftdn` `nr` in dB. Zero omits the denoise stage.
  final double afftdnReductionDb;

  /// Optional `afftdn` `nf` override in dB. When null, the planner
  /// fills it from the diagnostic noise floor (clamped to -80..-20).
  final double? afftdnNoiseFloorDb;

  /// Linear amplitude expected by FFmpeg `agate=threshold=`.
  double get thresholdLinear =>
      clampDouble(dbToLinearAmplitude(thresholdDb, 'thresholdDb'), 0.0, 1.0);

  /// Linear closed-gate gain expected by FFmpeg `agate=range=`.
  double get rangeLinear =>
      clampDouble(dbToLinearAmplitude(rangeDb, 'rangeDb'), 0.0, 1.0);

  void _validate() {
    requireInRange(thresholdDb, 'thresholdDb', thresholdDbMin, thresholdDbMax);
    requireInRange(rangeDb, 'rangeDb', rangeDbMin, rangeDbMax);
    requireInRange(attackMs, 'attackMs', attackMsMin, attackMsMax);
    requireInRange(releaseMs, 'releaseMs', releaseMsMin, releaseMsMax);
    requireInRange(ratio, 'ratio', ratioMin, ratioMax);
    requireInRange(
      afftdnReductionDb,
      'afftdnReductionDb',
      dialogueAfftdnReductionDbMin,
      dialogueAfftdnReductionDbMax,
    );
    final floor = afftdnNoiseFloorDb;
    if (floor != null) {
      requireInRange(
        floor,
        'afftdnNoiseFloorDb',
        dialogueAfftdnNoiseFloorDbMin,
        dialogueAfftdnNoiseFloorDbMax,
      );
    }
  }

  /// Deterministic FFmpeg 7.1.5 fragment (`afftdn` optional + `agate`).
  ///
  /// [resolvedAfftdnNoiseFloorDb] is used when [afftdnNoiseFloorDb] is
  /// null and denoise is enabled. Ignored when denoise is off.
  String toFilterFragment({double? resolvedAfftdnNoiseFloorDb}) {
    final parts = <String>[];
    if (afftdnReductionDb > dialogueEqGainEpsilonDb) {
      final floor = clampAfftdnNoiseFloorDb(
        afftdnNoiseFloorDb ??
            resolvedAfftdnNoiseFloorDb ??
            dialogueAfftdnNoiseFloorDbMin,
      );
      parts.add(
        'afftdn='
        'nr=${formatFilterNumber(afftdnReductionDb)}:'
        'nf=${formatFilterNumber(floor)}',
      );
    }
    parts.add(
      'agate='
      'threshold=${formatFilterNumber(thresholdLinear)}:'
      'ratio=${formatFilterNumber(ratio)}:'
      'range=${formatFilterNumber(rangeLinear)}:'
      'attack=${formatFilterNumber(attackMs)}:'
      'release=${formatFilterNumber(releaseMs)}',
    );
    return parts.join(',');
  }

  Map<String, Object?> toJson() => {
    'thresholdDb': thresholdDb,
    'rangeDb': rangeDb,
    'attackMs': attackMs,
    'releaseMs': releaseMs,
    'ratio': ratio,
    'afftdnReductionDb': afftdnReductionDb,
    'afftdnNoiseFloorDb': afftdnNoiseFloorDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueNoiseGateSpec fromJson(Map<String, Object?> json) {
    return DialogueNoiseGateSpec(
      thresholdDb: requireJsonFiniteArg(json, 'thresholdDb'),
      rangeDb: requireJsonFiniteArg(json, 'rangeDb'),
      attackMs: requireJsonFiniteArg(json, 'attackMs'),
      releaseMs: requireJsonFiniteArg(json, 'releaseMs'),
      ratio: requireJsonFiniteArg(json, 'ratio'),
      afftdnReductionDb: requireJsonFiniteArg(json, 'afftdnReductionDb'),
      afftdnNoiseFloorDb: optionalJsonFiniteArg(json, 'afftdnNoiseFloorDb'),
    );
  }

  DialogueNoiseGateSpec copyWith({
    double? thresholdDb,
    double? rangeDb,
    double? attackMs,
    double? releaseMs,
    double? ratio,
    double? afftdnReductionDb,
    double? afftdnNoiseFloorDb,
    bool clearAfftdnNoiseFloorDb = false,
  }) {
    return DialogueNoiseGateSpec(
      thresholdDb: thresholdDb ?? this.thresholdDb,
      rangeDb: rangeDb ?? this.rangeDb,
      attackMs: attackMs ?? this.attackMs,
      releaseMs: releaseMs ?? this.releaseMs,
      ratio: ratio ?? this.ratio,
      afftdnReductionDb: afftdnReductionDb ?? this.afftdnReductionDb,
      afftdnNoiseFloorDb: clearAfftdnNoiseFloorDb
          ? null
          : (afftdnNoiseFloorDb ?? this.afftdnNoiseFloorDb),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueNoiseGateSpec &&
        other.thresholdDb == thresholdDb &&
        other.rangeDb == rangeDb &&
        other.attackMs == attackMs &&
        other.releaseMs == releaseMs &&
        other.ratio == ratio &&
        other.afftdnReductionDb == afftdnReductionDb &&
        other.afftdnNoiseFloorDb == afftdnNoiseFloorDb;
  }

  @override
  int get hashCode => Object.hash(
    thresholdDb,
    rangeDb,
    attackMs,
    releaseMs,
    ratio,
    afftdnReductionDb,
    afftdnNoiseFloorDb,
  );
}
