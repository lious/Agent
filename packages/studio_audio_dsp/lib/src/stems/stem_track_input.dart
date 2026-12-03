/// One stem feed into [StemMasteringPlanner]. Web-safe: no dart:io.
library;

import 'audio_stem_role.dart';
import 'stems_units.dart';

/// A single input stem: FFmpeg input index, role, optional offsets.
///
/// [gainOffsetDb] and [panOffset] are added to the template rule for
/// [role]. [muted] stems are omitted from every compiled mix (including
/// a same-id stem export). [nominalPeakDb] / [nominalRmsDb] are used
/// only by the headroom auditor; they do not change the filter graph.
final class StemTrackInput {
  StemTrackInput({
    required this.id,
    required this.inputIndex,
    required this.role,
    this.gainOffsetDb = 0.0,
    this.panOffset = 0.0,
    this.muted = false,
    this.nominalPeakDb,
    this.nominalRmsDb,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'inputIndex',
    'role',
    'gainOffsetDb',
    'panOffset',
    'muted',
    'nominalPeakDb',
    'nominalRmsDb',
  ];

  final String id;

  /// Zero-based FFmpeg input index referenced as `[inputIndex:a]`.
  final int inputIndex;
  final AudioStemRole role;
  final double gainOffsetDb;
  final double panOffset;
  final bool muted;

  /// Optional observed or nominal peak level of the raw stem, in dBFS.
  final double? nominalPeakDb;

  /// Optional observed or nominal RMS level of the raw stem, in dBFS.
  final double? nominalRmsDb;

  void _validate() {
    requireNonEmpty(id, 'id');
    if (inputIndex < 0 || inputIndex > stemInputIndexMax) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$stemInputIndexMax',
      );
    }
    requireInRange(
      gainOffsetDb,
      'gainOffsetDb',
      stemGainOffsetDbMin,
      stemGainOffsetDbMax,
    );
    requireFinite(panOffset, 'panOffset');
    final peak = nominalPeakDb;
    final rms = nominalRmsDb;
    if (peak != null) {
      requireInRange(
        peak,
        'nominalPeakDb',
        stemNominalLevelDbMin,
        stemNominalLevelDbMax,
      );
    }
    if (rms != null) {
      requireInRange(
        rms,
        'nominalRmsDb',
        stemNominalLevelDbMin,
        stemNominalLevelDbMax,
      );
    }
    if (peak != null && rms != null && rms > peak) {
      throw ArgumentError.value(
        rms,
        'nominalRmsDb',
        'must be less than or equal to nominalPeakDb ($peak)',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'inputIndex': inputIndex,
    'role': role.id,
    'gainOffsetDb': gainOffsetDb,
    'panOffset': panOffset,
    'muted': muted,
    'nominalPeakDb': nominalPeakDb,
    'nominalRmsDb': nominalRmsDb,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemTrackInput fromJson(Map<String, Object?> json) {
    return StemTrackInput(
      id: requireJsonStringArg(json, 'id'),
      inputIndex: requireJsonIntArg(json, 'inputIndex'),
      role: AudioStemRole.fromId(requireJsonStringArg(json, 'role')),
      gainOffsetDb: requireJsonFiniteArg(json, 'gainOffsetDb'),
      panOffset: requireJsonFiniteArg(json, 'panOffset'),
      muted: requireJsonBoolArg(json, 'muted'),
      nominalPeakDb: optionalJsonFiniteArg(json, 'nominalPeakDb'),
      nominalRmsDb: optionalJsonFiniteArg(json, 'nominalRmsDb'),
    );
  }

  StemTrackInput copyWith({
    String? id,
    int? inputIndex,
    AudioStemRole? role,
    double? gainOffsetDb,
    double? panOffset,
    bool? muted,
    double? nominalPeakDb,
    bool clearNominalPeakDb = false,
    double? nominalRmsDb,
    bool clearNominalRmsDb = false,
  }) {
    return StemTrackInput(
      id: id ?? this.id,
      inputIndex: inputIndex ?? this.inputIndex,
      role: role ?? this.role,
      gainOffsetDb: gainOffsetDb ?? this.gainOffsetDb,
      panOffset: panOffset ?? this.panOffset,
      muted: muted ?? this.muted,
      nominalPeakDb: clearNominalPeakDb
          ? null
          : (nominalPeakDb ?? this.nominalPeakDb),
      nominalRmsDb: clearNominalRmsDb
          ? null
          : (nominalRmsDb ?? this.nominalRmsDb),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemTrackInput &&
        other.id == id &&
        other.inputIndex == inputIndex &&
        other.role == role &&
        other.gainOffsetDb == gainOffsetDb &&
        other.panOffset == panOffset &&
        other.muted == muted &&
        other.nominalPeakDb == nominalPeakDb &&
        other.nominalRmsDb == nominalRmsDb;
  }

  @override
  int get hashCode => Object.hash(
    id,
    inputIndex,
    role,
    gainOffsetDb,
    panOffset,
    muted,
    nominalPeakDb,
    nominalRmsDb,
  );
}
