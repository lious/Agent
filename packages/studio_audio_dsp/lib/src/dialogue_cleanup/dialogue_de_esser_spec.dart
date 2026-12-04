/// Dialogue de-esser specification compiled to a peaking `equalizer`
/// cut and an optional FFmpeg `deesser`. Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'dialogue_cleanup_units.dart';

/// Sibilance suppressor. [centerFrequencyHz] is the user-facing
/// 5–9 kHz band stored in JSON and compiled to a peaking `equalizer`
/// cut of `-[maxReductionDb]` dB so the attenuation is measurable at
/// a known Hertz value. Optional [useFfmpegDeesser] appends FFmpeg's
/// `deesser` (whose `f` option is a 0..1 blend, not Hertz).
final class DialogueDeEsserSpec {
  DialogueDeEsserSpec({
    required this.centerFrequencyHz,
    required this.intensity,
    required this.maxReductionDb,
    this.q = defaultQ,
    this.useFfmpegDeesser = true,
    this.frequencyKeep = defaultFrequencyKeep,
  }) {
    _validate();
  }

  static const centerFrequencyHzMin = 4000.0;
  static const centerFrequencyHzMax = 12000.0;
  static const intensityMin = 0.0;
  static const intensityMax = 1.0;
  static const maxReductionDbMin = 0.0;
  static const maxReductionDbMax = 18.0;
  static const defaultQ = 2.5;
  static const frequencyKeepMin = 0.0;
  static const frequencyKeepMax = 1.0;
  static const defaultFrequencyKeep = 0.5;

  static const jsonKeys = <String>[
    'centerFrequencyHz',
    'intensity',
    'maxReductionDb',
    'q',
    'useFfmpegDeesser',
    'frequencyKeep',
  ];

  /// Sibilance band centre in Hertz (compiled to `equalizer` `f=`).
  final double centerFrequencyHz;

  /// 0..1 strength, also mapped to FFmpeg `deesser` `i`.
  final double intensity;

  /// Maximum peaking-EQ cut at [centerFrequencyHz], in dB.
  final double maxReductionDb;

  /// Q of the peaking `equalizer` cut.
  final double q;

  /// When true, append FFmpeg `deesser` after the peaking cut.
  final bool useFfmpegDeesser;

  /// FFmpeg `deesser` `f` "frequency content to keep", 0..1.
  final double frequencyKeep;

  /// FFmpeg `deesser` `m` amount derived from [maxReductionDb].
  double get maxDeessLinear =>
      clampDouble(maxReductionDb / maxReductionDbMax, 0.0, 1.0);

  void _validate() {
    requireInRange(
      centerFrequencyHz,
      'centerFrequencyHz',
      centerFrequencyHzMin,
      centerFrequencyHzMax,
    );
    requireInRange(intensity, 'intensity', intensityMin, intensityMax);
    requireInRange(
      maxReductionDb,
      'maxReductionDb',
      maxReductionDbMin,
      maxReductionDbMax,
    );
    requireInRange(q, 'q', dialogueEqQMin, dialogueEqQMax);
    requireInRange(
      frequencyKeep,
      'frequencyKeep',
      frequencyKeepMin,
      frequencyKeepMax,
    );
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when no cut is
  /// requested and the optional `deesser` is disabled.
  String? toFilterFragment() {
    final parts = <String>[];
    if (maxReductionDb > dialogueEqGainEpsilonDb) {
      parts.add(
        'equalizer='
        'f=${formatFilterNumber(centerFrequencyHz)}:'
        't=q:'
        'w=${formatFilterNumber(q)}:'
        'g=${formatFilterNumber(-maxReductionDb)}',
      );
    }
    if (useFfmpegDeesser && intensity > dialogueEqGainEpsilonDb) {
      parts.add(
        'deesser='
        'i=${formatFilterNumber(intensity)}:'
        'm=${formatFilterNumber(maxDeessLinear)}:'
        'f=${formatFilterNumber(frequencyKeep)}:'
        's=o',
      );
    }
    if (parts.isEmpty) return null;
    return parts.join(',');
  }

  Map<String, Object?> toJson() => {
    'centerFrequencyHz': centerFrequencyHz,
    'intensity': intensity,
    'maxReductionDb': maxReductionDb,
    'q': q,
    'useFfmpegDeesser': useFfmpegDeesser,
    'frequencyKeep': frequencyKeep,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueDeEsserSpec fromJson(Map<String, Object?> json) {
    return DialogueDeEsserSpec(
      centerFrequencyHz: requireJsonFiniteArg(json, 'centerFrequencyHz'),
      intensity: requireJsonFiniteArg(json, 'intensity'),
      maxReductionDb: requireJsonFiniteArg(json, 'maxReductionDb'),
      q: requireJsonFiniteArg(json, 'q'),
      useFfmpegDeesser: requireJsonBoolArg(json, 'useFfmpegDeesser'),
      frequencyKeep: requireJsonFiniteArg(json, 'frequencyKeep'),
    );
  }

  DialogueDeEsserSpec copyWith({
    double? centerFrequencyHz,
    double? intensity,
    double? maxReductionDb,
    double? q,
    bool? useFfmpegDeesser,
    double? frequencyKeep,
  }) {
    return DialogueDeEsserSpec(
      centerFrequencyHz: centerFrequencyHz ?? this.centerFrequencyHz,
      intensity: intensity ?? this.intensity,
      maxReductionDb: maxReductionDb ?? this.maxReductionDb,
      q: q ?? this.q,
      useFfmpegDeesser: useFfmpegDeesser ?? this.useFfmpegDeesser,
      frequencyKeep: frequencyKeep ?? this.frequencyKeep,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueDeEsserSpec &&
        other.centerFrequencyHz == centerFrequencyHz &&
        other.intensity == intensity &&
        other.maxReductionDb == maxReductionDb &&
        other.q == q &&
        other.useFfmpegDeesser == useFfmpegDeesser &&
        other.frequencyKeep == frequencyKeep;
  }

  @override
  int get hashCode => Object.hash(
    centerFrequencyHz,
    intensity,
    maxReductionDb,
    q,
    useFfmpegDeesser,
    frequencyKeep,
  );
}
