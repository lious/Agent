/// Auto-ducking parameter specification. Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'auto_ducking_preset.dart';
import 'ducking_units.dart';

/// Validated music-under-dialogue ducking parameters.
///
/// [duckAmountDb] is the downward reduction *magnitude* in the range
/// [0.5, 36] dB. The corresponding target music gain is
/// [targetGainDb] = `-[duckAmountDb]` (so 12 dB of ducking yields
/// −12 dB). [ratio] and [kneeDb] may be supplied explicitly or derived
/// from [duckAmountDb] via [ratioForDuckAmount] /
/// [kneeDbForDuckAmount].
final class AutoDuckingSpec {
  AutoDuckingSpec({
    required this.thresholdDb,
    required this.duckAmountDb,
    required this.attackMs,
    required this.holdMs,
    required this.releaseMs,
    this.sidechainHighPassHz = defaultSidechainHighPassHz,
    required this.ratio,
    this.kneeDb = defaultKneeDb,
    this.presetId,
  }) {
    _validate();
  }

  /// Build one of the four catalogued presets.
  factory AutoDuckingSpec.preset(AutoDuckingPreset preset) {
    switch (preset) {
      case AutoDuckingPreset.podcastDialogue:
        return AutoDuckingSpec(
          thresholdDb: -24.0,
          duckAmountDb: 12.0,
          attackMs: 20.0,
          holdMs: 80.0,
          releaseMs: 250.0,
          sidechainHighPassHz: 120.0,
          ratio: 8.0,
          kneeDb: 6.0,
          presetId: preset.id,
        );
      case AutoDuckingPreset.vlogVoiceover:
        return AutoDuckingSpec(
          thresholdDb: -22.0,
          duckAmountDb: 9.0,
          attackMs: 15.0,
          holdMs: 60.0,
          releaseMs: 200.0,
          sidechainHighPassHz: 150.0,
          ratio: 6.0,
          kneeDb: 6.0,
          presetId: preset.id,
        );
      case AutoDuckingPreset.cinematicSubtle:
        return AutoDuckingSpec(
          thresholdDb: -20.0,
          duckAmountDb: 4.0,
          attackMs: 40.0,
          holdMs: 100.0,
          releaseMs: 400.0,
          sidechainHighPassHz: 80.0,
          ratio: 3.0,
          kneeDb: 9.0,
          presetId: preset.id,
        );
      case AutoDuckingPreset.aggressiveBroadcast:
        return AutoDuckingSpec(
          thresholdDb: -28.0,
          duckAmountDb: 18.0,
          attackMs: 8.0,
          holdMs: 120.0,
          releaseMs: 180.0,
          sidechainHighPassHz: 100.0,
          ratio: 12.0,
          kneeDb: 3.0,
          presetId: preset.id,
        );
    }
  }

  /// Derive ratio and knee from [duckAmountDb], keeping the other
  /// fields explicit. The ratio assumes a design sidechain peak of
  /// 0 dBFS against [thresholdDb], then clamps into FFmpeg's 1..20
  /// range.
  factory AutoDuckingSpec.withMappedDynamics({
    required double thresholdDb,
    required double duckAmountDb,
    required double attackMs,
    required double holdMs,
    required double releaseMs,
    double? sidechainHighPassHz = defaultSidechainHighPassHz,
    String? presetId,
  }) {
    return AutoDuckingSpec(
      thresholdDb: thresholdDb,
      duckAmountDb: duckAmountDb,
      attackMs: attackMs,
      holdMs: holdMs,
      releaseMs: releaseMs,
      sidechainHighPassHz: sidechainHighPassHz,
      ratio: ratioForDuckAmount(
        duckAmountDb: duckAmountDb,
        thresholdDb: thresholdDb,
      ),
      kneeDb: kneeDbForDuckAmount(duckAmountDb),
      presetId: presetId,
    );
  }

  static const thresholdDbMin = -60.0;
  static const thresholdDbMax = 0.0;
  static const duckAmountDbMin = 0.5;
  static const duckAmountDbMax = 36.0;
  static const attackMsMin = 0.01;
  static const attackMsMax = 2000.0;
  static const holdMsMin = 0.0;
  static const holdMsMax = 9000.0;
  static const releaseMsMin = 0.01;
  static const releaseMsMax = 9000.0;

  /// `null` disables the sidechain high-pass. When set, the cutoff
  /// must sit in [sidechainHighPassHzMin]..[sidechainHighPassHzMax].
  static const defaultSidechainHighPassHz = 120.0;
  static const sidechainHighPassHzMin = 60.0;
  static const sidechainHighPassHzMax = 1000.0;
  static const ratioMin = 1.0;
  static const ratioMax = 20.0;
  static const kneeDbMin = 0.0;

  /// 20 * log10(8) is about 18.0618 dB; stay just inside the ceiling.
  static const kneeDbMax = 18.06;
  static const defaultKneeDb = 9.0;

  /// Design sidechain peak (dBFS) used by [ratioForDuckAmount].
  static const designSidechainPeakDb = 0.0;

  static const jsonKeys = <String>[
    'thresholdDb',
    'duckAmountDb',
    'attackMs',
    'holdMs',
    'releaseMs',
    'sidechainHighPassHz',
    'ratio',
    'kneeDb',
    'presetId',
  ];

  final double thresholdDb;
  final double duckAmountDb;
  final double attackMs;
  final double holdMs;
  final double releaseMs;

  /// Sidechain detector high-pass cutoff in Hertz, or `null` to leave
  /// the sidechain unfiltered.
  final double? sidechainHighPassHz;
  final double ratio;
  final double kneeDb;

  /// Catalog id when this spec was built from a preset; otherwise
  /// `null` for a custom specification.
  final String? presetId;

  /// Target music gain in dB during a full hold: `-[duckAmountDb]`.
  double get targetGainDb => -duckAmountDb;

  /// Linear amplitude expected by FFmpeg `sidechaincompress=threshold=`.
  double get thresholdLinear => clampDouble(
    dbToLinearAmplitude(thresholdDb, 'thresholdDb'),
    ffmpegCompressorThresholdLinearMin,
    ffmpegCompressorThresholdLinearMax,
  );

  /// Linear knee expected by FFmpeg `sidechaincompress=knee=`.
  double get kneeLinear => clampDouble(
    dbToLinearAmplitude(kneeDb, 'kneeDb'),
    ffmpegKneeLinearMin,
    ffmpegKneeLinearMax,
  );

  /// Attack time in seconds (envelope planning).
  double get attackSec => msToSec(attackMs, 'attackMs');

  /// Hold time in seconds (envelope planning, not an FFmpeg parameter).
  double get holdSec => msToSec(holdMs, 'holdMs');

  /// Release time in seconds (envelope planning).
  double get releaseSec => msToSec(releaseMs, 'releaseMs');

  /// Map a duck amount to an FFmpeg ratio, assuming the sidechain
  /// reaches [designSidechainPeakDb]. `ratio = 1 / (1 - duck/overshoot)`,
  /// clamped into 1..20. Falls back to 20 when the requested duck is
  /// at or above the design overshoot.
  static double ratioForDuckAmount({
    required double duckAmountDb,
    required double thresholdDb,
    double designPeakDb = designSidechainPeakDb,
  }) {
    requireInRange(
      duckAmountDb,
      'duckAmountDb',
      duckAmountDbMin,
      duckAmountDbMax,
    );
    requireInRange(thresholdDb, 'thresholdDb', thresholdDbMin, thresholdDbMax);
    requireFinite(designPeakDb, 'designPeakDb');
    final overshoot = designPeakDb - thresholdDb;
    if (!(overshoot > duckAmountDb) || overshoot <= 0) {
      return ratioMax;
    }
    final ratio = 1.0 / (1.0 - duckAmountDb / overshoot);
    return clampDouble(ratio, ratioMin, ratioMax);
  }

  /// Softer knees for smaller ducks, harder knees for aggressive ones.
  /// 12 dB of ducking maps to 6 dB of knee, clamped into 0..18.06.
  static double kneeDbForDuckAmount(double duckAmountDb) {
    requireInRange(
      duckAmountDb,
      'duckAmountDb',
      duckAmountDbMin,
      duckAmountDbMax,
    );
    final mapped = clampDouble(18.0 - duckAmountDb, kneeDbMin, kneeDbMax);
    return mapped;
  }

  void _validate() {
    requireInRange(thresholdDb, 'thresholdDb', thresholdDbMin, thresholdDbMax);
    requireInRange(
      duckAmountDb,
      'duckAmountDb',
      duckAmountDbMin,
      duckAmountDbMax,
    );
    requireInRange(attackMs, 'attackMs', attackMsMin, attackMsMax);
    requireInRange(holdMs, 'holdMs', holdMsMin, holdMsMax);
    requireInRange(releaseMs, 'releaseMs', releaseMsMin, releaseMsMax);
    requireInRange(ratio, 'ratio', ratioMin, ratioMax);
    requireInRange(kneeDb, 'kneeDb', kneeDbMin, kneeDbMax);
    final highPass = sidechainHighPassHz;
    if (highPass != null) {
      requireInRange(
        highPass,
        'sidechainHighPassHz',
        sidechainHighPassHzMin,
        sidechainHighPassHzMax,
      );
    }
    if (presetId != null && presetId!.isEmpty) {
      throw ArgumentError.value(presetId, 'presetId', 'must not be empty');
    }
  }

  Map<String, Object?> toJson() => {
    'thresholdDb': thresholdDb,
    'duckAmountDb': duckAmountDb,
    'attackMs': attackMs,
    'holdMs': holdMs,
    'releaseMs': releaseMs,
    'sidechainHighPassHz': sidechainHighPassHz,
    'ratio': ratio,
    'kneeDb': kneeDb,
    'presetId': presetId,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AutoDuckingSpec fromJson(Map<String, Object?> json) {
    return AutoDuckingSpec(
      thresholdDb: requireJsonFiniteArg(json, 'thresholdDb'),
      duckAmountDb: requireJsonFiniteArg(json, 'duckAmountDb'),
      attackMs: requireJsonFiniteArg(json, 'attackMs'),
      holdMs: requireJsonFiniteArg(json, 'holdMs'),
      releaseMs: requireJsonFiniteArg(json, 'releaseMs'),
      sidechainHighPassHz: requireJsonNullableFiniteArg(
        json,
        'sidechainHighPassHz',
      ),
      ratio: requireJsonFiniteArg(json, 'ratio'),
      kneeDb: requireJsonFiniteArg(json, 'kneeDb'),
      presetId: requireJsonNullableStringArg(json, 'presetId'),
    );
  }

  AutoDuckingSpec copyWith({
    double? thresholdDb,
    double? duckAmountDb,
    double? attackMs,
    double? holdMs,
    double? releaseMs,
    Object? sidechainHighPassHz = _copySentinel,
    double? ratio,
    double? kneeDb,
    Object? presetId = _copySentinel,
  }) {
    return AutoDuckingSpec(
      thresholdDb: thresholdDb ?? this.thresholdDb,
      duckAmountDb: duckAmountDb ?? this.duckAmountDb,
      attackMs: attackMs ?? this.attackMs,
      holdMs: holdMs ?? this.holdMs,
      releaseMs: releaseMs ?? this.releaseMs,
      sidechainHighPassHz: identical(sidechainHighPassHz, _copySentinel)
          ? this.sidechainHighPassHz
          : sidechainHighPassHz as double?,
      ratio: ratio ?? this.ratio,
      kneeDb: kneeDb ?? this.kneeDb,
      presetId: identical(presetId, _copySentinel)
          ? this.presetId
          : presetId as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AutoDuckingSpec &&
        other.thresholdDb == thresholdDb &&
        other.duckAmountDb == duckAmountDb &&
        other.attackMs == attackMs &&
        other.holdMs == holdMs &&
        other.releaseMs == releaseMs &&
        other.sidechainHighPassHz == sidechainHighPassHz &&
        other.ratio == ratio &&
        other.kneeDb == kneeDb &&
        other.presetId == presetId;
  }

  @override
  int get hashCode => Object.hash(
    thresholdDb,
    duckAmountDb,
    attackMs,
    holdMs,
    releaseMs,
    sidechainHighPassHz,
    ratio,
    kneeDb,
    presetId,
  );
}

const Object _copySentinel = Object();

double? requireJsonNullableFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number or null');
  }
  final number = value.toDouble();
  if (!number.isFinite) {
    throw ArgumentError.value(value, key, 'must be a finite number or null');
  }
  return number;
}

String? requireJsonNullableStringArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string or null');
  }
  return value;
}
