/// Parametric EQ band that compiles to a single FFmpeg 7.1.5 filter.
/// Web-safe: no dart:io.
library;

import 'fx_units.dart';

/// Supported FFmpeg EQ / pass filter shapes for [ParametricEqBand].
enum ParametricEqBandType {
  highPass('high-pass', 'highpass'),
  lowShelf('low-shelf', 'lowshelf'),
  peak('peak', 'equalizer'),
  highShelf('high-shelf', 'highshelf'),
  lowPass('low-pass', 'lowpass');

  const ParametricEqBandType(this.id, this.ffmpegFilter);

  /// Stable kebab-case wire identifier.
  final String id;

  /// FFmpeg 7.1.5 filter name used by [ParametricEqBand.toFilterFragment].
  final String ffmpegFilter;

  bool get hasGain =>
      this == ParametricEqBandType.lowShelf ||
      this == ParametricEqBandType.peak ||
      this == ParametricEqBandType.highShelf;

  static ParametricEqBandType fromId(String id) {
    return ParametricEqBandType.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(id, 'type', 'unknown EQ band type'),
    );
  }
}

/// One high-pass, shelf, peak, or low-pass band in an FX chain.
///
/// Frequencies are Hertz. Gain is dB (ignored by high/low-pass filters,
/// which have no gain argument on FFmpeg 7.1.5). [q] is a Q-factor and
/// is emitted as `width_type=q:width=...`.
final class ParametricEqBand {
  ParametricEqBand({
    required this.type,
    required this.frequencyHz,
    this.gainDb = 0.0,
    this.q = defaultQ,
    this.bypass = false,
  }) {
    _validate();
  }

  static const frequencyHzMin = 20.0;
  static const frequencyHzMax = 20000.0;
  static const gainDbMin = -24.0;
  static const gainDbMax = 24.0;
  static const qMin = 0.1;
  static const qMax = 30.0;
  static const defaultQ = 0.707;

  static const jsonKeys = <String>[
    'type',
    'frequencyHz',
    'gainDb',
    'q',
    'bypass',
  ];

  final ParametricEqBandType type;
  final double frequencyHz;
  final double gainDb;
  final double q;
  final bool bypass;

  void _validate() {
    requireInRange(frequencyHz, 'frequencyHz', frequencyHzMin, frequencyHzMax);
    requireInRange(gainDb, 'gainDb', gainDbMin, gainDbMax);
    requireInRange(q, 'q', qMin, qMax);
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when [bypass] is set.
  String? toFilterFragment() {
    if (bypass) return null;
    final frequency = formatFilterNumber(frequencyHz);
    final width = formatFilterNumber(q);
    final filter = type.ffmpegFilter;
    if (type.hasGain) {
      final gain = formatFilterNumber(gainDb);
      return '$filter=frequency=$frequency:width_type=q:width=$width:gain=$gain';
    }
    return '$filter=frequency=$frequency:width_type=q:width=$width';
  }

  Map<String, Object?> toJson() => {
    'type': type.id,
    'frequencyHz': frequencyHz,
    'gainDb': gainDb,
    'q': q,
    'bypass': bypass,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ParametricEqBand fromJson(Map<String, Object?> json) {
    return ParametricEqBand(
      type: ParametricEqBandType.fromId(requireJsonStringArg(json, 'type')),
      frequencyHz: requireJsonFiniteArg(json, 'frequencyHz'),
      gainDb: requireJsonFiniteArg(json, 'gainDb'),
      q: requireJsonFiniteArg(json, 'q'),
      bypass: requireJsonBoolArg(json, 'bypass'),
    );
  }

  ParametricEqBand copyWith({
    ParametricEqBandType? type,
    double? frequencyHz,
    double? gainDb,
    double? q,
    bool? bypass,
  }) {
    return ParametricEqBand(
      type: type ?? this.type,
      frequencyHz: frequencyHz ?? this.frequencyHz,
      gainDb: gainDb ?? this.gainDb,
      q: q ?? this.q,
      bypass: bypass ?? this.bypass,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ParametricEqBand &&
        other.type == type &&
        other.frequencyHz == frequencyHz &&
        other.gainDb == gainDb &&
        other.q == q &&
        other.bypass == bypass;
  }

  @override
  int get hashCode => Object.hash(type, frequencyHz, gainDb, q, bypass);
}
