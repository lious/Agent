/// Smart pre-render cache with dirty-range invalidation and LRU eviction.
/// Web-safe: this library does not import the dart IO library.
library;

import '../formats/hash.dart';
import '../model/time.dart';
import '../model/timeline.dart';
import 'export_preset.dart';

/// Deterministic fingerprint over source, effects, parameters, and export config.
final class CacheFingerprint {
  static String compute({
    required String sourceContentHash,
    List<InterchangeEffect> effects = const [],
    Map<String, String> parameters = const {},
    ExportPreset? preset,
    Map<String, String> exportConfig = const {},
  }) {
    final effectPart = [
      for (final effect in effects) effect.fingerprintSource,
    ].join('&');
    final paramKeys = parameters.keys.toList()..sort();
    final paramPart = [
      for (final key in paramKeys) '$key=${parameters[key]}',
    ].join(',');
    final exportFields = <String, String>{
      ...?preset?.fingerprintFields,
      ...exportConfig,
    };
    final exportKeys = exportFields.keys.toList()..sort();
    final exportPart = [
      for (final key in exportKeys) '$key=${exportFields[key]}',
    ].join(',');
    return fnv1a64(
      'source=$sourceContentHash|effects=$effectPart|params=$paramPart|export=$exportPart',
    );
  }
}

/// One cached interval for a fingerprint. [payloadRef] is an opaque handle
/// (no filesystem I/O is performed here).
final class CachedSegment {
  CachedSegment({
    required this.id,
    required this.fingerprint,
    required this.range,
    this.payloadRef,
    int? lastAccess,
  }) : lastAccess = lastAccess ?? 0;

  final String id;
  final String fingerprint;
  final InterchangeRange range;
  final String? payloadRef;
  final int lastAccess;

  InterchangeTime get start => range.start;
  InterchangeTime get end => range.end;
  InterchangeTime get duration => range.duration;

  CachedSegment copyWith({InterchangeRange? range, int? lastAccess}) {
    return CachedSegment(
      id: id,
      fingerprint: fingerprint,
      range: range ?? this.range,
      payloadRef: payloadRef,
      lastAccess: lastAccess ?? this.lastAccess,
    );
  }
}

final class CacheLookup {
  const CacheLookup({
    required this.hits,
    required this.missing,
    required this.reusedDuration,
    required this.requested,
  });

  final List<CachedSegment> hits;
  final List<InterchangeRange> missing;
  final InterchangeTime reusedDuration;
  final InterchangeRange requested;

  bool get isFullHit => missing.isEmpty && !requested.isEmpty;
  bool get isMiss => hits.isEmpty;
}

final class CacheStats {
  const CacheStats({
    required this.segmentCount,
    required this.queryCount,
    required this.fullHitCount,
    required this.reusedDuration,
    required this.queriedDuration,
    required this.dirtyRanges,
  });

  final int segmentCount;
  final int queryCount;
  final int fullHitCount;
  final InterchangeTime reusedDuration;
  final InterchangeTime queriedDuration;
  final List<InterchangeRange> dirtyRanges;

  /// Time-weighted coverage of all queries; 0 when nothing has been queried.
  double get hitRate {
    if (queriedDuration.isZero) {
      return 0;
    }
    return reusedDuration.seconds / queriedDuration.seconds;
  }
}

final class SmartRenderCache {
  SmartRenderCache({this.maxSegments});

  /// Optional capacity budget in segment count (LRU eviction).
  final int? maxSegments;

  final Map<String, CachedSegment> _segments = {};
  var _clock = 0;
  var _ids = 0;
  var _queryCount = 0;
  var _fullHitCount = 0;
  var _reused = InterchangeTime.zero;
  var _queried = InterchangeTime.zero;
  final List<InterchangeRange> _dirty = [];

  int get length => _segments.length;

  CachedSegment put({
    String? id,
    required String fingerprint,
    required InterchangeRange range,
    String? payloadRef,
  }) {
    if (range.isEmpty) {
      throw ArgumentError('cannot cache an empty range');
    }
    final segmentId = id ?? 'seg-${++_ids}';
    if (_segments.containsKey(segmentId)) {
      throw StateError('cache segment $segmentId already exists');
    }
    final segment = CachedSegment(
      id: segmentId,
      fingerprint: fingerprint,
      range: range,
      payloadRef: payloadRef,
      lastAccess: ++_clock,
    );
    _segments[segmentId] = segment;
    _evictIfNeeded();
    return segment;
  }

  CacheLookup query({
    required String fingerprint,
    required InterchangeRange range,
  }) {
    _queryCount++;
    _queried += range.duration;
    if (range.isEmpty) {
      return CacheLookup(
        hits: const [],
        missing: const [],
        reusedDuration: InterchangeTime.zero,
        requested: range,
      );
    }
    final hits = <CachedSegment>[];
    var reused = InterchangeTime.zero;
    for (final segment in _segments.values) {
      if (segment.fingerprint != fingerprint) {
        continue;
      }
      final overlap = segment.range.intersection(range);
      if (overlap == null) {
        continue;
      }
      final touched = segment.copyWith(
        range: overlap,
        lastAccess: ++_clock,
      );
      hits.add(touched);
      _segments[segment.id] = segment.copyWith(lastAccess: touched.lastAccess);
      reused += overlap.duration;
    }
    hits.sort((a, b) => a.start.compareTo(b.start));
    final missing = _subtractAll(range, [for (final hit in hits) hit.range]);
    _reused += reused;
    if (missing.isEmpty) {
      _fullHitCount++;
    }
    return CacheLookup(
      hits: List.unmodifiable(hits),
      missing: List.unmodifiable(missing),
      reusedDuration: reused,
      requested: range,
    );
  }

  /// Mark [range] dirty for [fingerprint] (or every fingerprint if omitted).
  /// Overlapping cached segments are trimmed so unchanged tails stay reusable.
  List<InterchangeRange> invalidate({
    required InterchangeRange range,
    String? fingerprint,
  }) {
    _dirty.add(range);
    final removed = <InterchangeRange>[];
    final updated = <String, CachedSegment?>{};
    final splits = <CachedSegment>[];
    for (final segment in _segments.values) {
      if (fingerprint != null && segment.fingerprint != fingerprint) {
        continue;
      }
      if (!segment.range.overlaps(range)) {
        continue;
      }
      removed.add(segment.range.intersection(range)!);
      final remaining = segment.range.subtract(range);
      if (remaining.isEmpty) {
        updated[segment.id] = null;
      } else if (remaining.length == 1) {
        updated[segment.id] = segment.copyWith(range: remaining.first);
      } else {
        updated[segment.id] = null;
        for (final part in remaining) {
          splits.add(
            CachedSegment(
              id: '${segment.id}-split-${++_ids}',
              fingerprint: segment.fingerprint,
              range: part,
              payloadRef: segment.payloadRef,
              lastAccess: segment.lastAccess,
            ),
          );
        }
      }
    }
    for (final entry in updated.entries) {
      if (entry.value == null) {
        _segments.remove(entry.key);
      } else {
        _segments[entry.key] = entry.value!;
      }
    }
    for (final split in splits) {
      _segments[split.id] = split;
    }
    return List.unmodifiable(removed);
  }

  void evict(String id) {
    _segments.remove(id);
  }

  void evictToBudget(int maxSegments) {
    if (maxSegments < 0) {
      throw ArgumentError('maxSegments must be >= 0');
    }
    _evictWhile((_) => _segments.length > maxSegments);
  }

  CacheStats get stats => CacheStats(
        segmentCount: _segments.length,
        queryCount: _queryCount,
        fullHitCount: _fullHitCount,
        reusedDuration: _reused,
        queriedDuration: _queried,
        dirtyRanges: List.unmodifiable(_dirty),
      );

  void _evictIfNeeded() {
    final budget = maxSegments;
    if (budget == null) {
      return;
    }
    evictToBudget(budget);
  }

  void _evictWhile(bool Function(int length) shouldEvict) {
    while (shouldEvict(_segments.length) && _segments.isNotEmpty) {
      CachedSegment? oldest;
      for (final segment in _segments.values) {
        if (oldest == null || segment.lastAccess < oldest.lastAccess) {
          oldest = segment;
        }
      }
      _segments.remove(oldest!.id);
    }
  }

  List<InterchangeRange> _subtractAll(
    InterchangeRange range,
    List<InterchangeRange> cuts,
  ) {
    var remaining = [range];
    for (final cut in cuts) {
      final next = <InterchangeRange>[];
      for (final part in remaining) {
        next.addAll(part.subtract(cut));
      }
      remaining = next;
    }
    remaining.sort((a, b) => a.start.compareTo(b.start));
    return remaining;
  }
}
