/// One already-aligned editorial segment feeding a join.
/// Web-safe: no dart:io.
library;

import 'edit_join_smooth_units.dart';

/// A clip or PCM window on one side of an editorial cut. Durations
/// are in seconds. Optional [sourceStartSec] / [sourceEndSec] locate
/// the window inside an FFmpeg input so the compiler can emit
/// `atrim`. The planner never opens media.
final class EditJoinSmoothSegment {
  EditJoinSmoothSegment({
    required this.id,
    required double durationSec,
    int inputIndex = 0,
    double? sourceStartSec,
    double? sourceEndSec,
  }) : durationSec = canonicalizeEditJoinSmoothDouble(durationSec),
       inputIndex = requireInputIndex(inputIndex),
       sourceStartSec = sourceStartSec == null
           ? null
           : canonicalizeEditJoinSmoothDouble(sourceStartSec),
       sourceEndSec = sourceEndSec == null
           ? null
           : canonicalizeEditJoinSmoothDouble(sourceEndSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'durationSec',
    'inputIndex',
    'sourceStartSec',
    'sourceEndSec',
  ];

  /// Stable caller- or factory-assigned identifier.
  final String id;

  /// Usable duration of this window, in seconds. Must be > 0.
  final double durationSec;

  /// FFmpeg input index that holds this window (`[inputIndex:a]`).
  final int inputIndex;

  /// Optional inclusive start inside the source input, in seconds.
  final double? sourceStartSec;

  /// Optional exclusive end inside the source input, in seconds.
  final double? sourceEndSec;

  /// True when both source ends are known, so the compiler can trim.
  bool get hasSourceWindow => sourceStartSec != null && sourceEndSec != null;

  void _validate() {
    requireNonEmpty(id, 'id');
    requireInRange(
      durationSec,
      'durationSec',
      editJoinSmoothEpsilon,
      editJoinSmoothTimeMax,
    );
    final start = sourceStartSec;
    final end = sourceEndSec;
    if (start != null) {
      requireInRange(
        start,
        'sourceStartSec',
        editJoinSmoothTimeMin,
        editJoinSmoothTimeMax,
      );
    }
    if (end != null) {
      requireInRange(
        end,
        'sourceEndSec',
        editJoinSmoothTimeMin,
        editJoinSmoothTimeMax,
      );
    }
    if (start != null && end != null) {
      if (end - start <= editJoinSmoothEpsilon) {
        throw ArgumentError.value(
          end,
          'sourceEndSec',
          'must be > sourceStartSec',
        );
      }
      if (!nearlyEqual(end - start, durationSec)) {
        throw ArgumentError.value(
          durationSec,
          'durationSec',
          'must equal sourceEndSec - sourceStartSec',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'durationSec': durationSec,
    'inputIndex': inputIndex,
    'sourceStartSec': sourceStartSec,
    'sourceEndSec': sourceEndSec,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothSegment fromJson(Map<String, Object?> json) {
    return EditJoinSmoothSegment(
      id: requireJsonStringArg(json, 'id'),
      durationSec: requireJsonFiniteArg(json, 'durationSec'),
      inputIndex: optionalJsonIntArg(json, 'inputIndex') ?? 0,
      sourceStartSec: optionalJsonFiniteArg(json, 'sourceStartSec'),
      sourceEndSec: optionalJsonFiniteArg(json, 'sourceEndSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EditJoinSmoothSegment &&
        other.id == id &&
        other.durationSec == durationSec &&
        other.inputIndex == inputIndex &&
        other.sourceStartSec == sourceStartSec &&
        other.sourceEndSec == sourceEndSec;
  }

  @override
  int get hashCode =>
      Object.hash(id, durationSec, inputIndex, sourceStartSec, sourceEndSec);
}
