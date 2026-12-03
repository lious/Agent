part of 'publish_metadata.dart';

/// A chapter mark on a timeline, expressed in milliseconds from zero.
final class TimelineChapterMarker {
  TimelineChapterMarker({
    this.id,
    required this.startMs,
    required this.title,
  }) {
    if (id != null) _validateId(id!, field: 'id');
    _validateText(title, field: 'title');
  }

  factory TimelineChapterMarker.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineChapterMarker(
      id: _emptyToNull(_asStringOrNull(map['id'])),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      title: _asString(map['title'], field: 'title'),
    );
  }

  final String? id;
  final int startMs;
  final String title;

  Map<String, Object?> toJson() => {
    'id': id,
    'startMs': startMs,
    'title': title,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineChapterMarker && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A single chapter-timestamp diagnostic with a stable rule code.
final class ChapterTimestampIssue {
  ChapterTimestampIssue({
    required this.ruleCode,
    required this.severity,
    required this.message,
    this.index,
  }) {
    if (ruleCode.trim().isEmpty) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: 'ruleCode',
        message: 'ruleCode must not be empty',
      );
    }
    _validateText(ruleCode, field: 'ruleCode');
    _validateText(message, field: 'message');
    if (index != null && index! < 0) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidRange,
        path: 'index',
        message: 'index must be >= 0, got $index',
      );
    }
  }

  factory ChapterTimestampIssue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterTimestampIssue(
      ruleCode: _asString(map['ruleCode'], field: 'ruleCode'),
      severity: _parseSeverity(map['severity'], field: 'severity'),
      message: _asString(map['message'], field: 'message'),
      index: _asIntOrNull(map['index'], field: 'index'),
    );
  }

  final String ruleCode;
  final PublishIssueSeverity severity;
  final String message;
  final int? index;

  Map<String, Object?> toJson() => {
    'index': index,
    'message': message,
    'ruleCode': ruleCode,
    'severity': severity.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterTimestampIssue && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ChapterTimestampBuilder.build].
final class ChapterTimestampBuildResult {
  ChapterTimestampBuildResult({
    required List<TimelineChapterMarker> chapters,
    required this.chapterBlock,
    required List<ChapterTimestampIssue> issues,
    required this.isValid,
    required this.timestampFormat,
    this.totalDurationMs,
  }) : chapters = List.unmodifiable(chapters),
       issues = List.unmodifiable(issues) {
    _validateResourceLimit(this.chapters.length, _maxChapters, field: 'chapters');
    _validateResourceLimit(this.issues.length, _maxIssues, field: 'issues');
    _validateText(chapterBlock, field: 'chapterBlock');
    if (totalDurationMs != null) {
      _validateNonNegativeInt(totalDurationMs!, field: 'totalDurationMs');
    }
  }

  factory ChapterTimestampBuildResult.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final chapters = [
      for (final item in _asMapList(map['chapters'], 'chapters'))
        TimelineChapterMarker.fromJson(item),
    ];
    final issues = [
      for (final item in _asMapList(map['issues'], 'issues'))
        ChapterTimestampIssue.fromJson(item),
    ];
    final totalDurationMs = _asIntOrNull(
      map['totalDurationMs'],
      field: 'totalDurationMs',
    );
    final timestampFormat = _parseEnum(
      map['timestampFormat'],
      values: ChapterTimestampFormat.values,
      field: 'timestampFormat',
      defaultValue: _resolveChapterFormat(
        markers: chapters,
        totalDurationMs: totalDurationMs,
      ),
    );
    final chapterBlock = _asString(
      map['chapterBlock'],
      defaultValue: _renderChapterBlock(chapters, timestampFormat),
      field: 'chapterBlock',
    );
    final isValid = _asBool(
      map['isValid'],
      defaultValue: issues.every(
        (issue) => issue.severity != PublishIssueSeverity.error,
      ),
      field: 'isValid',
    );
    return ChapterTimestampBuildResult(
      chapters: chapters,
      chapterBlock: chapterBlock,
      issues: issues,
      isValid: isValid,
      timestampFormat: timestampFormat,
      totalDurationMs: totalDurationMs,
    );
  }

  final List<TimelineChapterMarker> chapters;
  final String chapterBlock;
  final List<ChapterTimestampIssue> issues;
  final bool isValid;
  final ChapterTimestampFormat timestampFormat;
  final int? totalDurationMs;

  List<ChapterTimestampIssue> get errors => [
    for (final issue in issues)
      if (issue.severity == PublishIssueSeverity.error) issue,
  ];

  List<ChapterTimestampIssue> get warnings => [
    for (final issue in issues)
      if (issue.severity == PublishIssueSeverity.warning) issue,
  ];

  Map<String, Object?> toJson() => {
    'chapterBlock': chapterBlock,
    'chapters': [for (final chapter in chapters) chapter.toJson()],
    'isValid': isValid,
    'issues': [for (final issue in issues) issue.toJson()],
    'schemaVersion': chapterTimestampSchemaVersion,
    'timestampFormat': timestampFormat.name,
    'totalDurationMs': totalDurationMs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterTimestampBuildResult &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Builds and validates YouTube / generic chapter timestamp blocks.
final class ChapterTimestampBuilder {
  const ChapterTimestampBuilder({
    this.minChapterCount = publishMinChapterCount,
    this.minChapterDurationMs = publishMinChapterDurationMs,
  });

  final int minChapterCount;
  final int minChapterDurationMs;

  /// Generate a chapter block and a deterministic issue list for [markers].
  ///
  /// When [totalDurationMs] is provided it is used both for overflow
  /// detection and for measuring the duration of the last chapter.
  ChapterTimestampBuildResult build({
    required List<TimelineChapterMarker> markers,
    int? totalDurationMs,
  }) {
    _validateResourceLimit(markers.length, _maxChapters, field: 'markers');
    if (minChapterCount < 1) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidRange,
        path: 'minChapterCount',
        message: 'minChapterCount must be >= 1, got $minChapterCount',
      );
    }
    if (minChapterDurationMs < 0) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidRange,
        path: 'minChapterDurationMs',
        message:
            'minChapterDurationMs must be >= 0, got $minChapterDurationMs',
      );
    }
    if (totalDurationMs != null) {
      _validateNonNegativeInt(totalDurationMs, field: 'totalDurationMs');
    }

    final chapters = List<TimelineChapterMarker>.unmodifiable(markers);
    final issues = <ChapterTimestampIssue>[];

    for (var i = 0; i < chapters.length; i++) {
      if (chapters[i].startMs < 0) {
        issues.add(
          ChapterTimestampIssue(
            ruleCode: PublishMetadataCodes.chapterNegativeStart,
            severity: PublishIssueSeverity.error,
            index: i,
            message:
                'Chapter ${i + 1} starts at ${chapters[i].startMs} ms; '
                'start times must be >= 0.',
          ),
        );
      }
    }

    if (chapters.isEmpty || chapters.first.startMs != 0) {
      final actual = chapters.isEmpty
          ? 'no chapters were provided'
          : 'the first chapter starts at ${chapters.first.startMs} ms';
      issues.add(
        ChapterTimestampIssue(
          ruleCode: PublishMetadataCodes.chapterMustStartAtZero,
          severity: PublishIssueSeverity.error,
          index: chapters.isEmpty ? null : 0,
          message:
              'Chapter timestamps must start at 00:00 (startMs == 0); $actual.',
        ),
      );
    }

    if (chapters.length < minChapterCount) {
      issues.add(
        ChapterTimestampIssue(
          ruleCode: PublishMetadataCodes.chapterCountBelowMin,
          severity: PublishIssueSeverity.error,
          message:
              'At least $minChapterCount chapters are required, '
              'got ${chapters.length}.',
        ),
      );
    }

    for (var i = 1; i < chapters.length; i++) {
      if (chapters[i].startMs <= chapters[i - 1].startMs) {
        issues.add(
          ChapterTimestampIssue(
            ruleCode: PublishMetadataCodes.chapterNotMonotonic,
            severity: PublishIssueSeverity.error,
            index: i,
            message:
                'Chapter ${i + 1} starts at ${chapters[i].startMs} ms, which '
                'is not strictly after chapter $i '
                '(${chapters[i - 1].startMs} ms).',
          ),
        );
      }
    }

    if (totalDurationMs != null) {
      for (var i = 0; i < chapters.length; i++) {
        if (chapters[i].startMs >= totalDurationMs) {
          issues.add(
            ChapterTimestampIssue(
              ruleCode: PublishMetadataCodes.chapterExceedsDuration,
              severity: PublishIssueSeverity.error,
              index: i,
              message:
                  'Chapter ${i + 1} starts at ${chapters[i].startMs} ms, '
                  'which is not before the total duration '
                  '($totalDurationMs ms).',
            ),
          );
        }
      }
    }

    for (var i = 1; i < chapters.length; i++) {
      final previous = chapters[i - 1].startMs;
      final current = chapters[i].startMs;
      if (previous >= 0 && current > previous) {
        final duration = current - previous;
        if (duration < minChapterDurationMs) {
          issues.add(
            ChapterTimestampIssue(
              ruleCode: PublishMetadataCodes.chapterDurationBelowMin,
              severity: PublishIssueSeverity.error,
              index: i - 1,
              message:
                  'Chapter $i lasts $duration ms; each chapter must be at '
                  'least $minChapterDurationMs ms.',
            ),
          );
        }
      }
    }
    if (totalDurationMs != null && chapters.isNotEmpty) {
      final last = chapters.last.startMs;
      if (last >= 0 && last < totalDurationMs) {
        final duration = totalDurationMs - last;
        if (duration < minChapterDurationMs) {
          issues.add(
            ChapterTimestampIssue(
              ruleCode: PublishMetadataCodes.chapterDurationBelowMin,
              severity: PublishIssueSeverity.error,
              index: chapters.length - 1,
              message:
                  'The last chapter lasts $duration ms; each chapter must '
                  'be at least $minChapterDurationMs ms.',
            ),
          );
        }
      }
    }

    for (var i = 0; i < chapters.length; i++) {
      if (chapters[i].title.trim().isEmpty) {
        issues.add(
          ChapterTimestampIssue(
            ruleCode: PublishMetadataCodes.chapterEmptyTitle,
            severity: PublishIssueSeverity.error,
            index: i,
            message: 'Chapter ${i + 1} has an empty title.',
          ),
        );
      }
    }

    _validateResourceLimit(issues.length, _maxIssues, field: 'issues');

    final timestampFormat = _resolveChapterFormat(
      markers: chapters,
      totalDurationMs: totalDurationMs,
    );
    final chapterBlock = _renderChapterBlock(chapters, timestampFormat);
    final isValid = issues.every(
      (issue) => issue.severity != PublishIssueSeverity.error,
    );
    return ChapterTimestampBuildResult(
      chapters: chapters,
      chapterBlock: chapterBlock,
      issues: issues,
      isValid: isValid,
      timestampFormat: timestampFormat,
      totalDurationMs: totalDurationMs,
    );
  }
}

ChapterTimestampFormat _resolveChapterFormat({
  required List<TimelineChapterMarker> markers,
  int? totalDurationMs,
}) {
  final useHours = usesHourTimestampFormat(
    totalDurationMs: totalDurationMs,
    timestampsMs: [for (final marker in markers) marker.startMs],
  );
  return useHours
      ? ChapterTimestampFormat.hhmmss
      : ChapterTimestampFormat.mmss;
}

String _renderChapterBlock(
  List<TimelineChapterMarker> chapters,
  ChapterTimestampFormat format,
) {
  if (chapters.isEmpty) return '';
  final useHours = format == ChapterTimestampFormat.hhmmss;
  return [
    for (final chapter in chapters)
      '${formatPublishTimestamp(chapter.startMs, useHours: useHours)} '
      '${chapter.title}',
  ].join('\n');
}
