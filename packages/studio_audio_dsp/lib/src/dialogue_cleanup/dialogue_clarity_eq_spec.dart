/// Dialogue clarity EQ (warmth / presence / optional mud cut).
/// Web-safe: no dart:io.
library;

import 'dialogue_cleanup_units.dart';

/// Three-band voice-clarity EQ compiled to FFmpeg `equalizer` stages.
/// Bands whose gain is exactly 0 dB are omitted from the filter graph.
final class DialogueClarityEqSpec {
  DialogueClarityEqSpec({
    required this.warmthFrequencyHz,
    required this.warmthGainDb,
    required this.presenceFrequencyHz,
    required this.presenceGainDb,
    this.warmthQ = defaultWarmthQ,
    this.presenceQ = defaultPresenceQ,
    this.mudFrequencyHz = defaultMudFrequencyHz,
    this.mudGainDb = 0.0,
    this.mudQ = defaultMudQ,
  }) {
    _validate();
  }

  static const defaultWarmthQ = 0.8;
  static const defaultPresenceQ = 1.2;
  static const defaultMudFrequencyHz = 250.0;
  static const defaultMudQ = 1.0;

  static const jsonKeys = <String>[
    'warmthFrequencyHz',
    'warmthGainDb',
    'warmthQ',
    'presenceFrequencyHz',
    'presenceGainDb',
    'presenceQ',
    'mudFrequencyHz',
    'mudGainDb',
    'mudQ',
  ];

  final double warmthFrequencyHz;
  final double warmthGainDb;
  final double warmthQ;
  final double presenceFrequencyHz;
  final double presenceGainDb;
  final double presenceQ;
  final double mudFrequencyHz;

  /// Low-mid mud cut in dB (zero or negative in presets).
  final double mudGainDb;
  final double mudQ;

  void _validate() {
    _validateBand('warmthFrequencyHz', warmthFrequencyHz);
    _validateBand('presenceFrequencyHz', presenceFrequencyHz);
    _validateBand('mudFrequencyHz', mudFrequencyHz);
    requireInRange(
      warmthGainDb,
      'warmthGainDb',
      dialogueEqGainDbMin,
      dialogueEqGainDbMax,
    );
    requireInRange(
      presenceGainDb,
      'presenceGainDb',
      dialogueEqGainDbMin,
      dialogueEqGainDbMax,
    );
    requireInRange(
      mudGainDb,
      'mudGainDb',
      dialogueEqGainDbMin,
      dialogueEqGainDbMax,
    );
    requireInRange(warmthQ, 'warmthQ', dialogueEqQMin, dialogueEqQMax);
    requireInRange(presenceQ, 'presenceQ', dialogueEqQMin, dialogueEqQMax);
    requireInRange(mudQ, 'mudQ', dialogueEqQMin, dialogueEqQMax);
  }

  void _validateBand(String name, double frequencyHz) {
    requireInRange(frequencyHz, name, dialogueEqHzMin, dialogueEqHzMax);
  }

  static String? _bandFragment(double frequencyHz, double q, double gainDb) {
    if (gainDb.abs() <= dialogueEqGainEpsilonDb) return null;
    return 'equalizer='
        'f=${formatFilterNumber(frequencyHz)}:'
        't=q:'
        'w=${formatFilterNumber(q)}:'
        'g=${formatFilterNumber(gainDb)}';
  }

  /// Deterministic FFmpeg 7.1.5 fragment, or `null` when every band
  /// is a 0 dB bypass.
  String? toFilterFragment() {
    final parts = <String>[
      ?_bandFragment(mudFrequencyHz, mudQ, mudGainDb),
      ?_bandFragment(warmthFrequencyHz, warmthQ, warmthGainDb),
      ?_bandFragment(presenceFrequencyHz, presenceQ, presenceGainDb),
    ];
    if (parts.isEmpty) return null;
    return parts.join(',');
  }

  Map<String, Object?> toJson() => {
    'warmthFrequencyHz': warmthFrequencyHz,
    'warmthGainDb': warmthGainDb,
    'warmthQ': warmthQ,
    'presenceFrequencyHz': presenceFrequencyHz,
    'presenceGainDb': presenceGainDb,
    'presenceQ': presenceQ,
    'mudFrequencyHz': mudFrequencyHz,
    'mudGainDb': mudGainDb,
    'mudQ': mudQ,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueClarityEqSpec fromJson(Map<String, Object?> json) {
    return DialogueClarityEqSpec(
      warmthFrequencyHz: requireJsonFiniteArg(json, 'warmthFrequencyHz'),
      warmthGainDb: requireJsonFiniteArg(json, 'warmthGainDb'),
      warmthQ: requireJsonFiniteArg(json, 'warmthQ'),
      presenceFrequencyHz: requireJsonFiniteArg(json, 'presenceFrequencyHz'),
      presenceGainDb: requireJsonFiniteArg(json, 'presenceGainDb'),
      presenceQ: requireJsonFiniteArg(json, 'presenceQ'),
      mudFrequencyHz: requireJsonFiniteArg(json, 'mudFrequencyHz'),
      mudGainDb: requireJsonFiniteArg(json, 'mudGainDb'),
      mudQ: requireJsonFiniteArg(json, 'mudQ'),
    );
  }

  DialogueClarityEqSpec copyWith({
    double? warmthFrequencyHz,
    double? warmthGainDb,
    double? warmthQ,
    double? presenceFrequencyHz,
    double? presenceGainDb,
    double? presenceQ,
    double? mudFrequencyHz,
    double? mudGainDb,
    double? mudQ,
  }) {
    return DialogueClarityEqSpec(
      warmthFrequencyHz: warmthFrequencyHz ?? this.warmthFrequencyHz,
      warmthGainDb: warmthGainDb ?? this.warmthGainDb,
      warmthQ: warmthQ ?? this.warmthQ,
      presenceFrequencyHz: presenceFrequencyHz ?? this.presenceFrequencyHz,
      presenceGainDb: presenceGainDb ?? this.presenceGainDb,
      presenceQ: presenceQ ?? this.presenceQ,
      mudFrequencyHz: mudFrequencyHz ?? this.mudFrequencyHz,
      mudGainDb: mudGainDb ?? this.mudGainDb,
      mudQ: mudQ ?? this.mudQ,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueClarityEqSpec &&
        other.warmthFrequencyHz == warmthFrequencyHz &&
        other.warmthGainDb == warmthGainDb &&
        other.warmthQ == warmthQ &&
        other.presenceFrequencyHz == presenceFrequencyHz &&
        other.presenceGainDb == presenceGainDb &&
        other.presenceQ == presenceQ &&
        other.mudFrequencyHz == mudFrequencyHz &&
        other.mudGainDb == mudGainDb &&
        other.mudQ == mudQ;
  }

  @override
  int get hashCode => Object.hash(
    warmthFrequencyHz,
    warmthGainDb,
    warmthQ,
    presenceFrequencyHz,
    presenceGainDb,
    presenceQ,
    mudFrequencyHz,
    mudGainDb,
    mudQ,
  );
}
