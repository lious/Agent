/// High-pass de-plosive / rumble specification compiled to FFmpeg
/// `highpass`. Web-safe: no dart:io.
library;

import 'dialogue_cleanup_units.dart';

/// De-plosive high-pass filter. Each stage is one FFmpeg `highpass`
/// with [poles] (1 or 2). [cascadeCount] identical stages are
/// concatenated for 2nd- or 4th-order rejection.
final class DialogueDePlosiveSpec {
  DialogueDePlosiveSpec({
    required this.cutoffHz,
    this.poles = 2,
    this.cascadeCount = 1,
  }) {
    _validate();
  }

  static const jsonKeys = <String>['cutoffHz', 'poles', 'cascadeCount'];

  /// 3 dB cutoff frequency in Hertz.
  final double cutoffHz;

  /// FFmpeg `highpass` poles per stage (1 or 2).
  final int poles;

  /// Number of cascaded identical `highpass` stages (1 or 2).
  final int cascadeCount;

  /// Total Butterworth order (`poles * cascadeCount`).
  int get order => poles * cascadeCount;

  void _validate() {
    requireInRange(cutoffHz, 'cutoffHz', dialogueHpfHzMin, dialogueHpfHzMax);
    requireIntInRange(poles, 'poles', dialogueHpfPolesMin, dialogueHpfPolesMax);
    requireIntInRange(
      cascadeCount,
      'cascadeCount',
      dialogueHpfCascadeMin,
      dialogueHpfCascadeMax,
    );
  }

  /// Deterministic FFmpeg 7.1.5 fragment (one or two `highpass` stages).
  String toFilterFragment() {
    final stage = 'highpass=f=${formatFilterNumber(cutoffHz)}:poles=$poles';
    if (cascadeCount == 1) return stage;
    return List<String>.filled(cascadeCount, stage).join(',');
  }

  Map<String, Object?> toJson() => {
    'cutoffHz': cutoffHz,
    'poles': poles,
    'cascadeCount': cascadeCount,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueDePlosiveSpec fromJson(Map<String, Object?> json) {
    return DialogueDePlosiveSpec(
      cutoffHz: requireJsonFiniteArg(json, 'cutoffHz'),
      poles: requireJsonIntArg(json, 'poles'),
      cascadeCount: requireJsonIntArg(json, 'cascadeCount'),
    );
  }

  DialogueDePlosiveSpec copyWith({
    double? cutoffHz,
    int? poles,
    int? cascadeCount,
  }) {
    return DialogueDePlosiveSpec(
      cutoffHz: cutoffHz ?? this.cutoffHz,
      poles: poles ?? this.poles,
      cascadeCount: cascadeCount ?? this.cascadeCount,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueDePlosiveSpec &&
        other.cutoffHz == cutoffHz &&
        other.poles == poles &&
        other.cascadeCount == cascadeCount;
  }

  @override
  int get hashCode => Object.hash(cutoffHz, poles, cascadeCount);
}
