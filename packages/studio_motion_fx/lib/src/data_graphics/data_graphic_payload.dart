/// Kind-specific immutable payloads for data-driven graphic widgets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_exceptions.dart';
import 'data_graphic_json.dart';

/// One contiguous chapter segment on a chapter progress bar.
final class DataGraphicChapterSegment {
  /// Creates a chapter segment. [id] and [title] must be non-empty
  /// after trimming; [endMs] must be strictly greater than [startMs].
  factory DataGraphicChapterSegment({
    required String id,
    required String title,
    required int startMs,
    required int endMs,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'chapter id must be a non-empty string',
      );
    }
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'chapter title must be a non-empty string',
      );
    }
    if (endMs <= startMs) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidDuration,
        'chapter endMs must be > startMs, got startMs=$startMs endMs=$endMs',
      );
    }
    return DataGraphicChapterSegment._(
      id: trimmedId,
      title: trimmedTitle,
      startMs: startMs,
      endMs: endMs,
    );
  }

  const DataGraphicChapterSegment._({
    required this.id,
    required this.title,
    required this.startMs,
    required this.endMs,
  });

  /// Stable chapter identifier, unique within a single widget.
  final String id;

  /// Display title of the chapter.
  final String title;

  /// Inclusive start of the chapter, in milliseconds.
  final int startMs;

  /// Exclusive end of the chapter (inclusive for the last chapter),
  /// in milliseconds. Always strictly greater than [startMs].
  final int endMs;

  /// Duration in milliseconds (`endMs - startMs`), always `> 0`.
  int get durationMs => endMs - startMs;

  /// Unit progress of [timeMs] inside this chapter, clamped to
  /// `[0.0, 1.0]`.
  double progressAt(int timeMs) {
    if (timeMs <= startMs) {
      return 0.0;
    }
    if (timeMs >= endMs) {
      return 1.0;
    }
    return canonicalDouble(
      (timeMs - startMs).toDouble() / durationMs.toDouble(),
      'chapterProgress',
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'endMs': endMs,
    'id': id,
    'startMs': startMs,
    'title': title,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a chapter segment.
  factory DataGraphicChapterSegment.fromJson(Object? json) {
    final map = requireObject(json, 'chapter');
    return DataGraphicChapterSegment(
      id: requireString(requireField(map, 'id'), 'id'),
      title: requireString(requireField(map, 'title'), 'title'),
      startMs: requireInt(requireField(map, 'startMs'), 'startMs'),
      endMs: requireInt(requireField(map, 'endMs'), 'endMs'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicChapterSegment &&
      other.id == id &&
      other.title == title &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(id, title, startMs, endMs);

  @override
  String toString() =>
      'DataGraphicChapterSegment($id, "$title", $startMs..$endMs)';
}

/// Ordered, contiguous, non-overlapping chapter list for a progress bar.
final class DataGraphicChapterProgressPayload {
  /// Creates a chapter-progress payload.
  ///
  /// [chapters] must be non-empty, have unique ids, lie inside
  /// `[[rangeStartMs], [rangeEndMs]]`, and form a contiguous cover of
  /// that range (`chapter[i].endMs == chapter[i + 1].startMs`, first
  /// start equals [rangeStartMs], last end equals [rangeEndMs]).
  factory DataGraphicChapterProgressPayload({
    required List<DataGraphicChapterSegment> chapters,
    required int rangeStartMs,
    required int rangeEndMs,
  }) {
    if (chapters.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidPayload,
        'chapter_progress_bar requires at least one chapter',
      );
    }
    if (rangeEndMs <= rangeStartMs) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidDuration,
        'chapter range endMs must be > startMs, got '
        'startMs=$rangeStartMs endMs=$rangeEndMs',
      );
    }
    final ids = <String>{};
    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      if (!ids.add(chapter.id)) {
        throw DataGraphicException(
          DataGraphicErrorCode.invalidPayload,
          'duplicate chapter id: ${chapter.id}',
        );
      }
      if (chapter.startMs < rangeStartMs || chapter.endMs > rangeEndMs) {
        throw DataGraphicException(
          DataGraphicErrorCode.invalidPayload,
          'chapter ${chapter.id} must lie inside the widget range '
          '[$rangeStartMs, $rangeEndMs], got '
          '[${chapter.startMs}, ${chapter.endMs}]',
        );
      }
      if (i == 0 && chapter.startMs != rangeStartMs) {
        throw DataGraphicException(
          DataGraphicErrorCode.invalidPayload,
          'first chapter must start at $rangeStartMs, '
          'got ${chapter.startMs}',
        );
      }
      if (i == chapters.length - 1 && chapter.endMs != rangeEndMs) {
        throw DataGraphicException(
          DataGraphicErrorCode.invalidPayload,
          'last chapter must end at $rangeEndMs, got ${chapter.endMs}',
        );
      }
      if (i > 0) {
        final previous = chapters[i - 1];
        if (previous.endMs != chapter.startMs) {
          throw DataGraphicException(
            DataGraphicErrorCode.invalidPayload,
            'chapters must be contiguous and non-overlapping: '
            '${previous.id} ends at ${previous.endMs} but '
            '${chapter.id} starts at ${chapter.startMs}',
          );
        }
      }
    }
    return DataGraphicChapterProgressPayload._(
      chapters: unmodifiableList(chapters),
    );
  }

  const DataGraphicChapterProgressPayload._({required this.chapters});

  /// Ordered chapter list covering the widget's time range.
  final List<DataGraphicChapterSegment> chapters;

  /// Resolves the active chapter at [timeMs].
  ///
  /// Intervals are half-open `[startMs, endMs)` except the last
  /// chapter, which is closed on the right so `timeMs == endMs` still
  /// maps to the final chapter at progress `1.0`. Times before the
  /// first start map to the first chapter at progress `0.0`; times
  /// after the last end map to the last chapter at progress `1.0`.
  DataGraphicChapterHit hitAt(int timeMs) {
    final first = chapters.first;
    final last = chapters.last;
    if (timeMs <= first.startMs) {
      return DataGraphicChapterHit(chapter: first, index: 0, progress: 0.0);
    }
    if (timeMs >= last.endMs) {
      return DataGraphicChapterHit(
        chapter: last,
        index: chapters.length - 1,
        progress: 1.0,
      );
    }
    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      final isLast = i == chapters.length - 1;
      if (timeMs >= chapter.startMs && (isLast || timeMs < chapter.endMs)) {
        return DataGraphicChapterHit(
          chapter: chapter,
          index: i,
          progress: chapter.progressAt(timeMs),
        );
      }
    }
    // Contiguous covers cannot reach here; keep a deterministic
    // fallback for completeness.
    return DataGraphicChapterHit(
      chapter: last,
      index: chapters.length - 1,
      progress: last.progressAt(timeMs),
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'chapters': [for (final chapter in chapters) chapter.toJson()],
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a chapter-progress payload covering [[rangeStartMs],
  /// [rangeEndMs]].
  factory DataGraphicChapterProgressPayload.fromJson(
    Object? json, {
    required int rangeStartMs,
    required int rangeEndMs,
  }) {
    final map = requireObject(json, 'payload');
    final rawChapters = requireList(requireField(map, 'chapters'), 'chapters');
    return DataGraphicChapterProgressPayload(
      chapters: [
        for (final item in rawChapters)
          DataGraphicChapterSegment.fromJson(item),
      ],
      rangeStartMs: rangeStartMs,
      rangeEndMs: rangeEndMs,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicChapterProgressPayload &&
      listEquals(other.chapters, chapters);

  @override
  int get hashCode => Object.hashAll(chapters);

  @override
  String toString() =>
      'DataGraphicChapterProgressPayload(${chapters.length} chapters)';
}

/// Result of resolving a chapter at a point in time.
final class DataGraphicChapterHit {
  /// Creates a chapter-hit snapshot.
  const DataGraphicChapterHit({
    required this.chapter,
    required this.index,
    required this.progress,
  });

  /// Active chapter.
  final DataGraphicChapterSegment chapter;

  /// Zero-based index of [chapter] in the payload list.
  final int index;

  /// In-chapter progress, in `[0.0, 1.0]`.
  final double progress;
}

/// Countdown-timer payload: initial remainder and rounding strategy.
final class DataGraphicCountdownPayload {
  /// Creates a countdown payload.
  ///
  /// [initialRemainingMs] must be `> 0`. When it is omitted at the
  /// widget factory, it is derived from `endMs - startMs`.
  factory DataGraphicCountdownPayload({
    required int initialRemainingMs,
    bool ceilingSeconds = true,
  }) {
    if (initialRemainingMs <= 0) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidDuration,
        'initialRemainingMs must be > 0, got $initialRemainingMs',
      );
    }
    return DataGraphicCountdownPayload._(
      initialRemainingMs: initialRemainingMs,
      ceilingSeconds: ceilingSeconds,
    );
  }

  const DataGraphicCountdownPayload._({
    required this.initialRemainingMs,
    required this.ceilingSeconds,
  });

  /// Remaining duration at the widget's [startMs], in milliseconds.
  final int initialRemainingMs;

  /// When `true`, displayed clock units use ceiling so that entering
  /// a 15-second remainder shows `00:15`. A zero remainder always
  /// shows `00:00` regardless of this flag.
  final bool ceilingSeconds;

  /// Remaining milliseconds at [timeMs] given a widget that starts
  /// at [startMs]. The result is clamped into `[0, initialRemainingMs]`.
  int remainingMsAt({required int timeMs, required int startMs}) {
    final elapsed = timeMs - startMs;
    final remaining = initialRemainingMs - elapsed;
    if (remaining <= 0) {
      return 0;
    }
    if (remaining >= initialRemainingMs) {
      return initialRemainingMs;
    }
    return remaining;
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'ceilingSeconds': ceilingSeconds,
    'initialRemainingMs': initialRemainingMs,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a countdown payload.
  factory DataGraphicCountdownPayload.fromJson(Object? json) {
    final map = requireObject(json, 'payload');
    return DataGraphicCountdownPayload(
      initialRemainingMs: requireInt(
        requireField(map, 'initialRemainingMs'),
        'initialRemainingMs',
      ),
      ceilingSeconds: requireBool(
        requireField(map, 'ceilingSeconds'),
        'ceilingSeconds',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicCountdownPayload &&
      other.initialRemainingMs == initialRemainingMs &&
      other.ceilingSeconds == ceilingSeconds;

  @override
  int get hashCode => Object.hash(initialRemainingMs, ceilingSeconds);

  @override
  String toString() =>
      'DataGraphicCountdownPayload(initialRemainingMs: $initialRemainingMs, '
      'ceilingSeconds: $ceilingSeconds)';
}

/// Lower-third stat-card payload: labels and an eased numeric metric.
final class DataGraphicLowerThirdStatPayload {
  /// Creates a lower-third payload.
  ///
  /// [title] and [metricLabel] must be non-empty after trimming.
  /// [subtitle] may be empty. Start and end values must be finite;
  /// `-0.0` is folded to `0.0`.
  factory DataGraphicLowerThirdStatPayload({
    required String title,
    String subtitle = '',
    required String metricLabel,
    required double metricStartValue,
    required double metricEndValue,
  }) {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidPayload,
        'lower-third title must be a non-empty string',
      );
    }
    final trimmedLabel = metricLabel.trim();
    if (trimmedLabel.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidPayload,
        'lower-third metricLabel must be a non-empty string',
      );
    }
    return DataGraphicLowerThirdStatPayload._(
      title: trimmedTitle,
      subtitle: subtitle.trim(),
      metricLabel: trimmedLabel,
      metricStartValue: canonicalDouble(metricStartValue, 'metricStartValue'),
      metricEndValue: canonicalDouble(metricEndValue, 'metricEndValue'),
    );
  }

  const DataGraphicLowerThirdStatPayload._({
    required this.title,
    required this.subtitle,
    required this.metricLabel,
    required this.metricStartValue,
    required this.metricEndValue,
  });

  /// Primary label (row title).
  final String title;

  /// Secondary label / source line. May be empty.
  final String subtitle;

  /// Metric caption shown next to the formatted value.
  final String metricLabel;

  /// Metric value at eased progress `0`.
  final double metricStartValue;

  /// Metric value at eased progress `1`.
  final double metricEndValue;

  /// Eased metric value at [easedProgress] in `[0, 1]`.
  double valueAt(double easedProgress) {
    final t = clampRange(easedProgress, 'easedProgress', 0.0, 1.0);
    return canonicalDouble(
      metricStartValue + (metricEndValue - metricStartValue) * t,
      'currentNumericValue',
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'metricEndValue': metricEndValue,
    'metricLabel': metricLabel,
    'metricStartValue': metricStartValue,
    'subtitle': subtitle,
    'title': title,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a lower-third payload.
  factory DataGraphicLowerThirdStatPayload.fromJson(Object? json) {
    final map = requireObject(json, 'payload');
    return DataGraphicLowerThirdStatPayload(
      title: requireString(requireField(map, 'title'), 'title'),
      subtitle: requireString(requireField(map, 'subtitle'), 'subtitle'),
      metricLabel: requireString(
        requireField(map, 'metricLabel'),
        'metricLabel',
      ),
      metricStartValue: requireFinite(
        requireField(map, 'metricStartValue'),
        'metricStartValue',
      ),
      metricEndValue: requireFinite(
        requireField(map, 'metricEndValue'),
        'metricEndValue',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicLowerThirdStatPayload &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.metricLabel == metricLabel &&
      other.metricStartValue == metricStartValue &&
      other.metricEndValue == metricEndValue;

  @override
  int get hashCode => Object.hash(
    title,
    subtitle,
    metricLabel,
    metricStartValue,
    metricEndValue,
  );

  @override
  String toString() =>
      'DataGraphicLowerThirdStatPayload("$title", $metricLabel: '
      '$metricStartValue -> $metricEndValue)';
}

/// Live metric-counter payload: a label and an eased numeric range.
final class DataGraphicLiveMetricPayload {
  /// Creates a live-metric payload.
  ///
  /// [label] must be non-empty after trimming. Start and end values
  /// must be finite; `-0.0` is folded to `0.0`. Growth and decay are
  /// both legal.
  factory DataGraphicLiveMetricPayload({
    required String label,
    required double startValue,
    required double endValue,
  }) {
    final trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidPayload,
        'live-metric label must be a non-empty string',
      );
    }
    return DataGraphicLiveMetricPayload._(
      label: trimmedLabel,
      startValue: canonicalDouble(startValue, 'startValue'),
      endValue: canonicalDouble(endValue, 'endValue'),
    );
  }

  const DataGraphicLiveMetricPayload._({
    required this.label,
    required this.startValue,
    required this.endValue,
  });

  /// Caption shown next to the formatted rolling number.
  final String label;

  /// Value at eased progress `0`.
  final double startValue;

  /// Value at eased progress `1`.
  final double endValue;

  /// Eased metric value at [easedProgress] in `[0, 1]`.
  double valueAt(double easedProgress) {
    final t = clampRange(easedProgress, 'easedProgress', 0.0, 1.0);
    return canonicalDouble(
      startValue + (endValue - startValue) * t,
      'currentNumericValue',
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'endValue': endValue,
    'label': label,
    'startValue': startValue,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a live-metric payload.
  factory DataGraphicLiveMetricPayload.fromJson(Object? json) {
    final map = requireObject(json, 'payload');
    return DataGraphicLiveMetricPayload(
      label: requireString(requireField(map, 'label'), 'label'),
      startValue: requireFinite(requireField(map, 'startValue'), 'startValue'),
      endValue: requireFinite(requireField(map, 'endValue'), 'endValue'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicLiveMetricPayload &&
      other.label == label &&
      other.startValue == startValue &&
      other.endValue == endValue;

  @override
  int get hashCode => Object.hash(label, startValue, endValue);

  @override
  String toString() =>
      'DataGraphicLiveMetricPayload("$label", $startValue -> $endValue)';
}
