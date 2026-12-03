/// De-esser specification compiled to FFmpeg `deesser`.
/// Web-safe: no dart:io.
library;

import '../dsp_math.dart';
import 'fx_units.dart';

/// Output mode of FFmpeg 7.1.5 `deesser` (`s=`).
enum DeEsserMode {
  /// Pass the input unchanged (`s=i`). Useful for A/B debugging.
  input('input', 'i'),

  /// Normal de-essed output (`s=o`).
  output('output', 'o'),

  /// Isolated sibilance residual (`s=e`).
  ess('ess', 'e');

  const DeEsserMode(this.id, this.ffmpegValue);

  final String id;
  final String ffmpegValue;

  static DeEsserMode fromId(String id) {
    return DeEsserMode.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(id, 'mode', 'unknown de-esser mode'),
    );
  }
}

/// Sibilance suppressor compiled to FFmpeg 7.1.5 `deesser`.
///
/// [centerFrequencyHz] is the user-facing sibilance band (typically
/// 5–9 kHz) and is preserved in the canonical JSON contract. FFmpeg's
/// `deesser` filter does *not* take a Hertz center frequency: its `f`
/// option is a 0..1 "frequency content to keep" blend, verified with
/// `ffmpeg -h filter=deesser`. That blend is [frequencyKeep].
///
/// [intensity] maps to `i` (0..1). [maxReductionDb] (0..24) is scaled
/// into `m` (max de-essing, 0..1) as `maxReductionDb / 24`.
final class DeEsserSpec {
  DeEsserSpec({
    required this.centerFrequencyHz,
    required this.intensity,
    this.maxReductionDb = defaultMaxReductionDb,
    this.frequencyKeep = defaultFrequencyKeep,
    this.mode = DeEsserMode.output,
    this.bypass = false,
  }) {
    _validate();
  }

  static const centerFrequencyHzMin = 20.0;
  static const centerFrequencyHzMax = 20000.0;
  static const intensityMin = 0.0;
  static const intensityMax = 1.0;
  static const maxReductionDbMin = 0.0;
  static const maxReductionDbMax = 24.0;
  static const defaultMaxReductionDb = 12.0;
  static const frequencyKeepMin = 0.0;
  static const frequencyKeepMax = 1.0;
  static const defaultFrequencyKeep = 0.5;

  static const jsonKeys = <String>[
    'centerFrequencyHz',
    'intensity',
    'maxReductionDb',
    'frequencyKeep',
    'mode',
    'bypass',
  ];

  /// User-facing sibilance band in Hertz (stored in JSON; not an
  /// FFmpeg `deesser` Hertz argument).
  final double centerFrequencyHz;

  /// FFmpeg `deesser` `i` intensity, 0..1.
  final double intensity;

  /// Maximum reduction in dB, scaled into FFmpeg `m` (0..1).
  final double maxReductionDb;

  /// FFmpeg `deesser` `f` "frequency content to keep", 0..1.
  final double frequencyKeep;

  final DeEsserMode mode;
  final bool bypass;

  /// FFmpeg `m` max-deessing amount derived from [maxReductionDb].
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
    requireInRange(
      frequencyKeep,
      'frequencyKeep',
      frequencyKeepMin,
      frequencyKeepMax,
    );
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when [bypass] is set.
  String? toFilterFragment() {
    if (bypass) return null;
    return 'deesser='
        'i=${formatFilterNumber(intensity)}:'
        'm=${formatFilterNumber(maxDeessLinear)}:'
        'f=${formatFilterNumber(frequencyKeep)}:'
        's=${mode.ffmpegValue}';
  }

  Map<String, Object?> toJson() => {
    'centerFrequencyHz': centerFrequencyHz,
    'intensity': intensity,
    'maxReductionDb': maxReductionDb,
    'frequencyKeep': frequencyKeep,
    'mode': mode.id,
    'bypass': bypass,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeEsserSpec fromJson(Map<String, Object?> json) {
    return DeEsserSpec(
      centerFrequencyHz: requireJsonFiniteArg(json, 'centerFrequencyHz'),
      intensity: requireJsonFiniteArg(json, 'intensity'),
      maxReductionDb: requireJsonFiniteArg(json, 'maxReductionDb'),
      frequencyKeep: requireJsonFiniteArg(json, 'frequencyKeep'),
      mode: DeEsserMode.fromId(requireJsonStringArg(json, 'mode')),
      bypass: requireJsonBoolArg(json, 'bypass'),
    );
  }

  DeEsserSpec copyWith({
    double? centerFrequencyHz,
    double? intensity,
    double? maxReductionDb,
    double? frequencyKeep,
    DeEsserMode? mode,
    bool? bypass,
  }) {
    return DeEsserSpec(
      centerFrequencyHz: centerFrequencyHz ?? this.centerFrequencyHz,
      intensity: intensity ?? this.intensity,
      maxReductionDb: maxReductionDb ?? this.maxReductionDb,
      frequencyKeep: frequencyKeep ?? this.frequencyKeep,
      mode: mode ?? this.mode,
      bypass: bypass ?? this.bypass,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DeEsserSpec &&
        other.centerFrequencyHz == centerFrequencyHz &&
        other.intensity == intensity &&
        other.maxReductionDb == maxReductionDb &&
        other.frequencyKeep == frequencyKeep &&
        other.mode == mode &&
        other.bypass == bypass;
  }

  @override
  int get hashCode => Object.hash(
    centerFrequencyHz,
    intensity,
    maxReductionDb,
    frequencyKeep,
    mode,
    bypass,
  );
}
