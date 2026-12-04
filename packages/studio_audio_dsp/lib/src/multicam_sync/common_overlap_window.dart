/// Public overlap of every aligned camera on the unified timeline.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_units.dart';

/// Intersection of every camera's `[timelineStartMs, timelineEndMs]`.
///
/// When the cameras never share a common window,
/// [hasCommonOverlap] is `false` and [commonOverlapDurationMs] is
/// `0`. [commonOverlapStartMs] / [commonOverlapEndMs] still record
/// `max(starts)` and `min(ends)` so the gap is inspectable.
final class CommonOverlapWindow {
  CommonOverlapWindow({
    required this.hasCommonOverlap,
    required double commonOverlapStartMs,
    required double commonOverlapEndMs,
    required double commonOverlapDurationMs,
  }) : commonOverlapStartMs = canonicalizeSyncDouble(
         commonOverlapStartMs,
         'commonOverlapStartMs',
       ),
       commonOverlapEndMs = canonicalizeSyncDouble(
         commonOverlapEndMs,
         'commonOverlapEndMs',
       ),
       commonOverlapDurationMs = canonicalizeSyncDouble(
         commonOverlapDurationMs,
         'commonOverlapDurationMs',
       ) {
    if (hasCommonOverlap) {
      if (this.commonOverlapEndMs <= this.commonOverlapStartMs) {
        throw ArgumentError(
          'common overlap end must be greater than start when '
          'hasCommonOverlap is true',
        );
      }
      final derived = this.commonOverlapEndMs - this.commonOverlapStartMs;
      if ((derived - this.commonOverlapDurationMs).abs() > 1e-6) {
        throw ArgumentError.value(
          commonOverlapDurationMs,
          'commonOverlapDurationMs',
          'must equal end - start',
        );
      }
    } else if (this.commonOverlapDurationMs != 0.0) {
      throw ArgumentError.value(
        commonOverlapDurationMs,
        'commonOverlapDurationMs',
        'must be 0 when hasCommonOverlap is false',
      );
    }
  }

  /// Build from the inclusive start/end of every camera on the
  /// unified timeline.
  factory CommonOverlapWindow.fromRanges({
    required Iterable<(double, double)> ranges,
  }) {
    final list = ranges.toList(growable: false);
    if (list.isEmpty) {
      throw ArgumentError.value(ranges, 'ranges', 'must not be empty');
    }
    var start = list.first.$1;
    var end = list.first.$2;
    for (final range in list) {
      if (range.$1 > start) start = range.$1;
      if (range.$2 < end) end = range.$2;
    }
    if (end > start) {
      return CommonOverlapWindow(
        hasCommonOverlap: true,
        commonOverlapStartMs: start,
        commonOverlapEndMs: end,
        commonOverlapDurationMs: end - start,
      );
    }
    return CommonOverlapWindow(
      hasCommonOverlap: false,
      commonOverlapStartMs: start,
      commonOverlapEndMs: end,
      commonOverlapDurationMs: 0.0,
    );
  }

  static const jsonKeys = <String>[
    'hasCommonOverlap',
    'commonOverlapStartMs',
    'commonOverlapEndMs',
    'commonOverlapDurationMs',
  ];

  final bool hasCommonOverlap;
  final double commonOverlapStartMs;
  final double commonOverlapEndMs;
  final double commonOverlapDurationMs;

  Map<String, Object?> toJson() => {
    'hasCommonOverlap': hasCommonOverlap,
    'commonOverlapStartMs': commonOverlapStartMs,
    'commonOverlapEndMs': commonOverlapEndMs,
    'commonOverlapDurationMs': commonOverlapDurationMs,
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static CommonOverlapWindow fromJson(Map<String, Object?> json) {
    return CommonOverlapWindow(
      hasCommonOverlap: requireJsonBoolArg(json, 'hasCommonOverlap'),
      commonOverlapStartMs: requireJsonFiniteArg(json, 'commonOverlapStartMs'),
      commonOverlapEndMs: requireJsonFiniteArg(json, 'commonOverlapEndMs'),
      commonOverlapDurationMs: requireJsonFiniteArg(
        json,
        'commonOverlapDurationMs',
      ),
    );
  }

  static CommonOverlapWindow fromCanonicalJson(String encoded) {
    return CommonOverlapWindow.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'commonOverlap'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CommonOverlapWindow &&
        other.hasCommonOverlap == hasCommonOverlap &&
        other.commonOverlapStartMs == commonOverlapStartMs &&
        other.commonOverlapEndMs == commonOverlapEndMs &&
        other.commonOverlapDurationMs == commonOverlapDurationMs;
  }

  @override
  int get hashCode => Object.hash(
    hasCommonOverlap,
    commonOverlapStartMs,
    commonOverlapEndMs,
    commonOverlapDurationMs,
  );
}
