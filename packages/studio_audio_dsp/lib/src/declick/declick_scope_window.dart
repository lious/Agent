/// A merged repair or report window on the source timeline.
/// Web-safe: no dart:io.
library;

import 'declick_units.dart';

/// Inclusive start / exclusive-feeling end of an `enable`
/// `between(t,start,end)` interval (both ends are written as times
/// in seconds). [sourceIds] lists the caller-supplied impulse
/// points that produced this interval, in first-seen order after
/// merge. The planner never invents a window when no points were
/// provided.
final class DeclickScopeWindow {
  DeclickScopeWindow({
    required double startSec,
    required double endSec,
    required List<String> sourceIds,
    required this.clamped,
  }) : startSec = canonicalizeDeclickDouble(startSec),
       endSec = canonicalizeDeclickDouble(endSec),
       sourceIds = List<String>.unmodifiable(sourceIds) {
    _validate();
  }

  static const jsonKeys = <String>[
    'startSec',
    'endSec',
    'sourceIds',
    'clamped',
  ];

  final double startSec;
  final double endSec;
  final List<String> sourceIds;
  final bool clamped;

  double get durationSec => canonicalizeDeclickDouble(endSec - startSec);

  void _validate() {
    requireInRange(startSec, 'startSec', declickTimeMin, declickTimeMax);
    requireInRange(endSec, 'endSec', declickTimeMin, declickTimeMax);
    if (endSec - startSec <= declickEpsilon) {
      throw ArgumentError.value(endSec, 'endSec', 'must be > startSec');
    }
    if (sourceIds.isEmpty) {
      throw ArgumentError.value(sourceIds, 'sourceIds', 'must not be empty');
    }
    final seen = <String>{};
    for (final id in sourceIds) {
      requireNonEmpty(id, 'sourceIds');
      if (!seen.add(id)) {
        throw ArgumentError.value(id, 'sourceIds', 'must be unique');
      }
    }
  }

  Map<String, Object?> toJson() => {
    'startSec': startSec,
    'endSec': endSec,
    'sourceIds': sourceIds,
    'clamped': clamped,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickScopeWindow fromJson(Map<String, Object?> json) {
    final rawIds = requireJsonListArg(json, 'sourceIds');
    final ids = <String>[];
    for (final item in rawIds) {
      if (item is! String || item.isEmpty) {
        throw ArgumentError.value(
          item,
          'sourceIds',
          'each entry must be a non-empty string',
        );
      }
      ids.add(item);
    }
    return DeclickScopeWindow(
      startSec: requireJsonFiniteArg(json, 'startSec'),
      endSec: requireJsonFiniteArg(json, 'endSec'),
      sourceIds: ids,
      clamped: requireJsonBoolArg(json, 'clamped'),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DeclickScopeWindow) return false;
    if (other.startSec != startSec ||
        other.endSec != endSec ||
        other.clamped != clamped ||
        other.sourceIds.length != sourceIds.length) {
      return false;
    }
    for (var i = 0; i < sourceIds.length; i++) {
      if (other.sourceIds[i] != sourceIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(startSec, endSec, Object.hashAll(sourceIds), clamped);
}
