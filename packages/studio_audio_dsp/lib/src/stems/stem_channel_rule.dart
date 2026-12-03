/// Per-role channel rule inside a [StemMixTemplate]. Web-safe: no dart:io.
library;

import 'audio_stem_role.dart';
import 'stems_units.dart';

/// Gain, pan, and optional high/low-pass guards for one [AudioStemRole].
final class StemChannelRule {
  StemChannelRule({
    required this.role,
    required this.gainDb,
    this.pan = 0.0,
    this.highPassHz,
    this.lowPassHz,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'role',
    'gainDb',
    'pan',
    'highPassHz',
    'lowPassHz',
  ];

  final AudioStemRole role;
  final double gainDb;

  /// Constant-power stereo balance in `[-1.0, 1.0]` (left..right).
  final double pan;

  /// Optional high-pass cutoff in Hz. `null` disables the filter.
  final double? highPassHz;

  /// Optional low-pass cutoff in Hz. `null` disables the filter.
  final double? lowPassHz;

  void _validate() {
    requireInRange(gainDb, 'gainDb', stemGainDbMin, stemGainDbMax);
    requireInRange(pan, 'pan', -1.0, 1.0);
    final high = highPassHz;
    final low = lowPassHz;
    if (high != null) {
      requireInRange(high, 'highPassHz', stemFilterHzMin, stemFilterHzMax);
    }
    if (low != null) {
      requireInRange(low, 'lowPassHz', stemFilterHzMin, stemFilterHzMax);
    }
    if (high != null && low != null && high >= low) {
      throw ArgumentError.value(
        high,
        'highPassHz',
        'must be strictly below lowPassHz ($low)',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'role': role.id,
    'gainDb': gainDb,
    'pan': pan,
    'highPassHz': highPassHz,
    'lowPassHz': lowPassHz,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemChannelRule fromJson(Map<String, Object?> json) {
    return StemChannelRule(
      role: AudioStemRole.fromId(requireJsonStringArg(json, 'role')),
      gainDb: requireJsonFiniteArg(json, 'gainDb'),
      pan: requireJsonFiniteArg(json, 'pan'),
      highPassHz: optionalJsonFiniteArg(json, 'highPassHz'),
      lowPassHz: optionalJsonFiniteArg(json, 'lowPassHz'),
    );
  }

  StemChannelRule copyWith({
    AudioStemRole? role,
    double? gainDb,
    double? pan,
    double? highPassHz,
    bool clearHighPassHz = false,
    double? lowPassHz,
    bool clearLowPassHz = false,
  }) {
    return StemChannelRule(
      role: role ?? this.role,
      gainDb: gainDb ?? this.gainDb,
      pan: pan ?? this.pan,
      highPassHz: clearHighPassHz ? null : (highPassHz ?? this.highPassHz),
      lowPassHz: clearLowPassHz ? null : (lowPassHz ?? this.lowPassHz),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemChannelRule &&
        other.role == role &&
        other.gainDb == gainDb &&
        other.pan == pan &&
        other.highPassHz == highPassHz &&
        other.lowPassHz == lowPassHz;
  }

  @override
  int get hashCode => Object.hash(role, gainDb, pan, highPassHz, lowPassHz);
}
