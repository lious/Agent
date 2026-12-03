/// Smart timeline interval pre-render planner.
/// Web-safe: this library does not import dart:io.
library;

import 'dart:async';

import 'dart:convert';

import 'package:crypto/crypto.dart';

enum TimelinePreRenderStatus { valid, stale, rendering, failed }

/// One cacheable timeline interval with a content fingerprint.
final class TimelinePreRenderSegment {
  TimelinePreRenderSegment({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.contentFingerprint,
    this.status = TimelinePreRenderStatus.stale,
    this.cacheUri = '',
    this.sizeBytes = 0,
    this.lastRenderedAt,
    this.errorMessage = '',
    Map<String, Object?> content = const {},
  }) : content = Map.unmodifiable(content) {
    if (id.isEmpty) throw ArgumentError('id must not be empty');
    if (startMs < 0 || endMs <= startMs) {
      throw ArgumentError('segment time range must satisfy endMs > startMs >= 0');
    }
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(contentFingerprint)) {
      throw ArgumentError('contentFingerprint must be 64-char lowercase hex');
    }
    if (sizeBytes < 0) throw ArgumentError('sizeBytes must be >= 0');
  }

  final String id;
  final int startMs, endMs;
  final String contentFingerprint;
  final TimelinePreRenderStatus status;
  final String cacheUri;
  final int sizeBytes;
  final DateTime? lastRenderedAt;
  final String errorMessage;
  final Map<String, Object?> content;

  int get durationMs => endMs - startMs;

  TimelinePreRenderSegment copyWith({
    TimelinePreRenderStatus? status,
    String? cacheUri,
    int? sizeBytes,
    DateTime? lastRenderedAt,
    String? errorMessage,
    String? contentFingerprint,
    Map<String, Object?>? content,
  }) =>
      TimelinePreRenderSegment(
        id: id,
        startMs: startMs,
        endMs: endMs,
        contentFingerprint: contentFingerprint ?? this.contentFingerprint,
        status: status ?? this.status,
        cacheUri: cacheUri ?? this.cacheUri,
        sizeBytes: sizeBytes ?? this.sizeBytes,
        lastRenderedAt: lastRenderedAt ?? this.lastRenderedAt,
        errorMessage: errorMessage ?? this.errorMessage,
        content: content ?? this.content,
      );

  Map<String, Object?> toJson() => {
        'cacheUri': cacheUri,
        'content': content,
        'contentFingerprint': contentFingerprint,
        'endMs': endMs,
        'errorMessage': errorMessage,
        'id': id,
        'lastRenderedAt': lastRenderedAt?.toUtc().toIso8601String(),
        'sizeBytes': sizeBytes,
        'startMs': startMs,
        'status': status.name,
      };

  factory TimelinePreRenderSegment.fromJson(Map<String, Object?> json) =>
      TimelinePreRenderSegment(
        id: json['id'] as String,
        startMs: (json['startMs'] as num).toInt(),
        endMs: (json['endMs'] as num).toInt(),
        contentFingerprint: json['contentFingerprint'] as String,
        status: TimelinePreRenderStatus.values.byName(json['status'] as String),
        cacheUri: json['cacheUri'] as String? ?? '',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        lastRenderedAt: json['lastRenderedAt'] == null
            ? null
            : DateTime.parse(json['lastRenderedAt'] as String),
        errorMessage: json['errorMessage'] as String? ?? '',
        content: Map<String, Object?>.from(
          (json['content'] as Map?)?.cast<String, Object?>() ?? const {},
        ),
      );
}

/// Result of planning which segments need work.
final class TimelinePreRenderPlan {
  TimelinePreRenderPlan({
    required List<TimelinePreRenderSegment> segments,
    required List<String> renderOrderIds,
    required List<String> reusableIds,
    required List<String> evictIds,
    required this.validCount,
    required this.staleCount,
    required this.renderingCount,
    required this.failedCount,
  })  : segments = List.unmodifiable(segments),
        renderOrderIds = List.unmodifiable(renderOrderIds),
        reusableIds = List.unmodifiable(reusableIds),
        evictIds = List.unmodifiable(evictIds);

  final List<TimelinePreRenderSegment> segments;
  final List<String> renderOrderIds;
  final List<String> reusableIds;
  final List<String> evictIds;
  final int validCount, staleCount, renderingCount, failedCount;
}

/// Plans dirty-segment pre-renders with playhead priority and disk-budget LRU.
final class TimelinePreRenderPlanner {
  const TimelinePreRenderPlanner();

  /// Canonical SHA-256 of a segment's editable content description.
  static String fingerprint(Map<String, Object?> content) {
    final encoded = jsonEncode(_canonicalize(content));
    return sha256.convert(utf8.encode(encoded)).toString();
  }

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => '$k').toList()..sort();
      return {
        for (final k in keys) k: _canonicalize(value[k]),
      };
    }
    if (value is List) {
      return [for (final item in value) _canonicalize(item)];
    }
    return value;
  }

  TimelinePreRenderSegment buildSegment({
    required String id,
    required int startMs,
    required int endMs,
    required Map<String, Object?> content,
    TimelinePreRenderSegment? previous,
  }) {
    final fp = fingerprint(content);
    if (previous != null &&
        previous.id == id &&
        previous.contentFingerprint == fp &&
        previous.status == TimelinePreRenderStatus.valid &&
        previous.cacheUri.isNotEmpty) {
      return previous.copyWith(content: content, contentFingerprint: fp);
    }
    return TimelinePreRenderSegment(
      id: id,
      startMs: startMs,
      endMs: endMs,
      contentFingerprint: fp,
      content: content,
      status: TimelinePreRenderStatus.stale,
      cacheUri: '',
      sizeBytes: 0,
    );
  }

  /// Reconcile [desired] against cached [existing] by id + fingerprint.
  /// Unchanged valid segments are reused; fingerprint changes mark stale.
  TimelinePreRenderPlan plan({
    required List<TimelinePreRenderSegment> desired,
    List<TimelinePreRenderSegment> existing = const [],
    int playheadMs = 0,
    int maxBudgetBytes = 512 * 1024 * 1024,
  }) {
    if (maxBudgetBytes <= 0) {
      throw ArgumentError('maxBudgetBytes must be positive');
    }
    final existingById = {for (final s in existing) s.id: s};
    final reconciled = <TimelinePreRenderSegment>[];
    for (final next in desired) {
      final prev = existingById[next.id];
      if (prev != null &&
          prev.contentFingerprint == next.contentFingerprint &&
          prev.status == TimelinePreRenderStatus.valid &&
          prev.cacheUri.isNotEmpty) {
        reconciled.add(
          prev.copyWith(
            content: next.content,
            contentFingerprint: next.contentFingerprint,
          ),
        );
      } else if (prev != null &&
          prev.contentFingerprint == next.contentFingerprint &&
          prev.status == TimelinePreRenderStatus.rendering) {
        reconciled.add(prev);
      } else {
        reconciled.add(
          next.copyWith(
            status: TimelinePreRenderStatus.stale,
            cacheUri: '',
            sizeBytes: 0,
            errorMessage: '',
          ),
        );
      }
    }

    final reusableIds = [
      for (final s in reconciled)
        if (s.status == TimelinePreRenderStatus.valid) s.id,
    ];
    final dirty = [
      for (final s in reconciled)
        if (s.status == TimelinePreRenderStatus.stale ||
            s.status == TimelinePreRenderStatus.failed)
          s,
    ];
    dirty.sort((a, b) {
      final da = _distanceToPlayhead(a, playheadMs);
      final db = _distanceToPlayhead(b, playheadMs);
      final cmp = da.compareTo(db);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });

    // Disk budget eviction among currently valid segments (LRU by lastRenderedAt).
    final valid = [
      for (final s in reconciled)
        if (s.status == TimelinePreRenderStatus.valid) s,
    ]..sort((a, b) {
        final at = a.lastRenderedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt = b.lastRenderedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final cmp = at.compareTo(bt);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });
    var usage = valid.fold<int>(0, (sum, s) => sum + s.sizeBytes);
    final evictIds = <String>[];
    final kept = List<TimelinePreRenderSegment>.from(reconciled);
    for (final s in valid) {
      if (usage <= maxBudgetBytes) break;
      usage -= s.sizeBytes;
      evictIds.add(s.id);
      final idx = kept.indexWhere((x) => x.id == s.id);
      if (idx >= 0) {
        kept[idx] = s.copyWith(
          status: TimelinePreRenderStatus.stale,
          cacheUri: '',
          sizeBytes: 0,
        );
      }
    }

    int count(TimelinePreRenderStatus status) =>
        kept.where((s) => s.status == status).length;

    return TimelinePreRenderPlan(
      segments: kept,
      renderOrderIds: [for (final s in dirty) s.id],
      reusableIds: reusableIds,
      evictIds: evictIds,
      validCount: count(TimelinePreRenderStatus.valid),
      staleCount: count(TimelinePreRenderStatus.stale),
      renderingCount: count(TimelinePreRenderStatus.rendering),
      failedCount: count(TimelinePreRenderStatus.failed),
    );
  }

  static int _distanceToPlayhead(TimelinePreRenderSegment s, int playheadMs) {
    if (playheadMs >= s.startMs && playheadMs < s.endMs) return 0;
    if (playheadMs < s.startMs) return s.startMs - playheadMs;
    return playheadMs - s.endMs;
  }
}


final class PreRenderExecuteResult {
  const PreRenderExecuteResult({
    required this.segmentId,
    required this.outputPath,
    required this.cacheHit,
    required this.cancelled,
    required this.sizeBytes,
  });

  final String segmentId, outputPath;
  final bool cacheHit, cancelled;
  final int sizeBytes;
}

abstract class PreRenderExecutorPort {
  Future<PreRenderExecuteResult> renderSegment({
    required String sourcePath,
    required TimelinePreRenderSegment segment,
    required String outputPath,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  });
}

final class UnavailablePreRenderExecutor implements PreRenderExecutorPort {
  const UnavailablePreRenderExecutor({
    this.reasonZh = '当前平台不可用真实 FFmpeg 预渲染。',
    this.reasonEn =
        'Real FFmpeg timeline pre-render is unavailable on this platform.',
  });

  final String reasonZh, reasonEn;

  @override
  Future<PreRenderExecuteResult> renderSegment({
    required String sourcePath,
    required TimelinePreRenderSegment segment,
    required String outputPath,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) async {
    throw UnsupportedError('$reasonZh / $reasonEn');
  }
}
