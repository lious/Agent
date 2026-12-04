/// Input dialogue diagnostic features consumed by the cleanup planner.
/// Web-safe: no dart:io.
library;

import 'dialogue_cleanup_units.dart';

/// Measured or estimated diagnostics for one dialogue recording.
final class DialogueDiagnosticProfile {
  DialogueDiagnosticProfile({
    required this.integratedLufs,
    required this.truePeakDbTp,
    required this.noiseFloorDb,
    required this.lowFreqRumbleDb,
    required this.sibilanceExcessDb,
    this.reverbRt60Sec,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'integratedLufs',
    'truePeakDbTp',
    'noiseFloorDb',
    'lowFreqRumbleDb',
    'sibilanceExcessDb',
    'reverbRt60Sec',
  ];

  /// Integrated loudness of the dialogue stem, in LUFS.
  final double integratedLufs;

  /// True-peak estimate, in dBTP.
  final double truePeakDbTp;

  /// Noise-floor estimate in the silent regions, in dBFS.
  final double noiseFloorDb;

  /// Low-frequency rumble / plosive energy level, in dBFS.
  final double lowFreqRumbleDb;

  /// 5–9 kHz sibilance energy in excess of the voice core, in dB.
  final double sibilanceExcessDb;

  /// Optional mid-frequency RT60 estimate, in seconds.
  final double? reverbRt60Sec;

  void _validate() {
    requireInRange(
      integratedLufs,
      'integratedLufs',
      dialogueDiagnosticDbMin,
      dialogueDiagnosticDbMax,
    );
    requireInRange(
      truePeakDbTp,
      'truePeakDbTp',
      dialogueDiagnosticDbMin,
      dialogueDiagnosticDbMax,
    );
    requireInRange(
      noiseFloorDb,
      'noiseFloorDb',
      dialogueDiagnosticDbMin,
      dialogueDiagnosticDbMax,
    );
    requireInRange(
      lowFreqRumbleDb,
      'lowFreqRumbleDb',
      dialogueDiagnosticDbMin,
      dialogueDiagnosticDbMax,
    );
    requireInRange(
      sibilanceExcessDb,
      'sibilanceExcessDb',
      dialogueDiagnosticDbMin,
      dialogueDiagnosticDbMax,
    );
    final rt60 = reverbRt60Sec;
    if (rt60 != null) {
      requireInRange(
        rt60,
        'reverbRt60Sec',
        dialogueRt60SecMin,
        dialogueRt60SecMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'integratedLufs': integratedLufs,
    'truePeakDbTp': truePeakDbTp,
    'noiseFloorDb': noiseFloorDb,
    'lowFreqRumbleDb': lowFreqRumbleDb,
    'sibilanceExcessDb': sibilanceExcessDb,
    'reverbRt60Sec': reverbRt60Sec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueDiagnosticProfile fromJson(Map<String, Object?> json) {
    return DialogueDiagnosticProfile(
      integratedLufs: requireJsonFiniteArg(json, 'integratedLufs'),
      truePeakDbTp: requireJsonFiniteArg(json, 'truePeakDbTp'),
      noiseFloorDb: requireJsonFiniteArg(json, 'noiseFloorDb'),
      lowFreqRumbleDb: requireJsonFiniteArg(json, 'lowFreqRumbleDb'),
      sibilanceExcessDb: requireJsonFiniteArg(json, 'sibilanceExcessDb'),
      reverbRt60Sec: optionalJsonFiniteArg(json, 'reverbRt60Sec'),
    );
  }

  DialogueDiagnosticProfile copyWith({
    double? integratedLufs,
    double? truePeakDbTp,
    double? noiseFloorDb,
    double? lowFreqRumbleDb,
    double? sibilanceExcessDb,
    double? reverbRt60Sec,
    bool clearReverbRt60Sec = false,
  }) {
    return DialogueDiagnosticProfile(
      integratedLufs: integratedLufs ?? this.integratedLufs,
      truePeakDbTp: truePeakDbTp ?? this.truePeakDbTp,
      noiseFloorDb: noiseFloorDb ?? this.noiseFloorDb,
      lowFreqRumbleDb: lowFreqRumbleDb ?? this.lowFreqRumbleDb,
      sibilanceExcessDb: sibilanceExcessDb ?? this.sibilanceExcessDb,
      reverbRt60Sec: clearReverbRt60Sec
          ? null
          : (reverbRt60Sec ?? this.reverbRt60Sec),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueDiagnosticProfile &&
        other.integratedLufs == integratedLufs &&
        other.truePeakDbTp == truePeakDbTp &&
        other.noiseFloorDb == noiseFloorDb &&
        other.lowFreqRumbleDb == lowFreqRumbleDb &&
        other.sibilanceExcessDb == sibilanceExcessDb &&
        other.reverbRt60Sec == reverbRt60Sec;
  }

  @override
  int get hashCode => Object.hash(
    integratedLufs,
    truePeakDbTp,
    noiseFloorDb,
    lowFreqRumbleDb,
    sibilanceExcessDb,
    reverbRt60Sec,
  );
}
