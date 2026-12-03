part of 'localization.dart';

/// Container format used by [LocaleTimingComplianceAuditor] exports.
enum SubtitleExportFormat {
  srt,
  vtt,
  ass;

  String toJson() => name;

  String get fileExtension => name;

  static SubtitleExportFormat fromJson(
    Object? value, {
    String field = 'format',
  }) {
    final raw = _asString(value, field: field).trim().toLowerCase();
    return switch (raw) {
      'srt' => SubtitleExportFormat.srt,
      'vtt' || 'webvtt' => SubtitleExportFormat.vtt,
      'ass' => SubtitleExportFormat.ass,
      _ => throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStructure,
        path: field,
        message: 'unknown subtitle export format "$raw"',
      ),
    };
  }
}

/// Severity assigned to a single [LocaleComplianceIssue].
enum LocaleComplianceSeverity {
  error,
  warning;

  String toJson() => name;

  static LocaleComplianceSeverity fromJson(
    Object? value, {
    String field = 'severity',
  }) {
    final raw = _asString(value, field: field).trim().toLowerCase();
    return switch (raw) {
      'error' => LocaleComplianceSeverity.error,
      'warning' => LocaleComplianceSeverity.warning,
      _ => throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStructure,
        path: field,
        message: 'unknown severity "$raw"',
      ),
    };
  }
}

/// Locale-family caption timing and line-length rules.
///
/// Built-in defaults:
/// * Latin (`en-US`, `es-ES`, ...): 20 CPS, 42 chars/line, 2 lines, 700–7000 ms
/// * CJK (`zh-Hans`, `ja-JP`, ...): 13 CPS, 18 chars/line, 2 lines, 700–7000 ms
/// * RTL (`ar-SA`, ...): 17 CPS, 38 chars/line, 2 lines, 700–7000 ms
///
/// [maxDwellMs] is nullable: a null value means "no upper dwell bound".
final class LocaleTimingRules {
  const LocaleTimingRules({
    required this.id,
    required this.family,
    required this.maxCps,
    required this.maxCharsPerLine,
    required this.maxLines,
    required this.minDwellMs,
    this.maxDwellMs = 7000,
  });

  /// Latin (English, Spanish, and other Latn locales).
  static const latin = LocaleTimingRules(
    id: 'latin',
    family: LocaleScriptFamily.latin,
    maxCps: 20,
    maxCharsPerLine: 42,
    maxLines: 2,
    minDwellMs: 700,
    maxDwellMs: 7000,
  );

  /// CJK (Simplified/Traditional Chinese, Japanese, Korean).
  static const cjk = LocaleTimingRules(
    id: 'cjk',
    family: LocaleScriptFamily.cjk,
    maxCps: 13,
    maxCharsPerLine: 18,
    maxLines: 2,
    minDwellMs: 700,
    maxDwellMs: 7000,
  );

  /// RTL (Arabic, Hebrew, Persian, Urdu, ...).
  static const rtl = LocaleTimingRules(
    id: 'rtl',
    family: LocaleScriptFamily.rtl,
    maxCps: 17,
    maxCharsPerLine: 38,
    maxLines: 2,
    minDwellMs: 700,
    maxDwellMs: 7000,
  );

  /// Conservative fallback used for `und` / unrecognized families.
  static const other = LocaleTimingRules(
    id: 'other',
    family: LocaleScriptFamily.other,
    maxCps: 20,
    maxCharsPerLine: 42,
    maxLines: 2,
    minDwellMs: 700,
    maxDwellMs: 7000,
  );

  final String id;
  final LocaleScriptFamily family;
  final double maxCps;
  final int maxCharsPerLine;
  final int maxLines;
  final int minDwellMs;

  /// Inclusive maximum on-screen duration, or `null` for no upper bound.
  final int? maxDwellMs;

  /// Built-in (or [other]) rules for a BCP-47 tag.
  static LocaleTimingRules forLocale(String locale) {
    final parsed = Bcp47Locale.parse(locale, field: 'locale');
    return switch (parsed.family) {
      LocaleScriptFamily.latin => latin,
      LocaleScriptFamily.cjk => cjk,
      LocaleScriptFamily.rtl => rtl,
      LocaleScriptFamily.other => other,
    };
  }

  void validate() {
    if (id.contains('\u0000') ||
        !maxCps.isFinite ||
        maxCps <= 0 ||
        maxCharsPerLine < 1 ||
        maxLines < 1 ||
        minDwellMs < 0) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidRules,
        path: 'rules',
        message: 'timing rules are not strictly positive',
      );
    }
    final maxDwell = maxDwellMs;
    if (maxDwell != null && maxDwell < minDwellMs) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidRules,
        path: 'maxDwellMs',
        message: 'maxDwellMs must be >= minDwellMs when provided',
      );
    }
  }

  LocaleTimingRules copyWith({
    String? id,
    LocaleScriptFamily? family,
    double? maxCps,
    int? maxCharsPerLine,
    int? maxLines,
    int? minDwellMs,
    int? maxDwellMs,
    bool clearMaxDwellMs = false,
  }) => LocaleTimingRules(
    id: id ?? this.id,
    family: family ?? this.family,
    maxCps: maxCps ?? this.maxCps,
    maxCharsPerLine: maxCharsPerLine ?? this.maxCharsPerLine,
    maxLines: maxLines ?? this.maxLines,
    minDwellMs: minDwellMs ?? this.minDwellMs,
    maxDwellMs: clearMaxDwellMs ? null : (maxDwellMs ?? this.maxDwellMs),
  );

  factory LocaleTimingRules.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawId = _asString(map['id'], defaultValue: 'custom', field: 'id');
    final base = switch (rawId) {
      'latin' => latin,
      'cjk' => cjk,
      'rtl' => rtl,
      'other' => other,
      _ => latin,
    };
    return LocaleTimingRules(
      id: rawId.isEmpty ? 'custom' : rawId,
      family: map['family'] == null
          ? base.family
          : LocaleScriptFamily.fromJson(map['family']),
      maxCps: map['maxCps'] == null
          ? base.maxCps
          : _asDouble(map['maxCps'], field: 'maxCps'),
      maxCharsPerLine: map['maxCharsPerLine'] == null
          ? base.maxCharsPerLine
          : _asInt(map['maxCharsPerLine'], field: 'maxCharsPerLine'),
      maxLines: map['maxLines'] == null
          ? base.maxLines
          : _asInt(map['maxLines'], field: 'maxLines'),
      minDwellMs: map['minDwellMs'] == null
          ? base.minDwellMs
          : _asInt(map['minDwellMs'], field: 'minDwellMs'),
      maxDwellMs: map.containsKey('maxDwellMs')
          ? _asIntOrNull(map['maxDwellMs'], field: 'maxDwellMs')
          : base.maxDwellMs,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'family': family.toJson(),
    'maxCps': maxCps,
    'maxCharsPerLine': maxCharsPerLine,
    'maxLines': maxLines,
    'minDwellMs': minDwellMs,
    'maxDwellMs': maxDwellMs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is LocaleTimingRules && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One graded timing / layout finding against one or two cues.
final class LocaleComplianceIssue {
  LocaleComplianceIssue({
    required this.code,
    required this.severity,
    required List<String> cueIds,
    required this.message,
    this.value,
    this.threshold,
  }) : cueIds = List.unmodifiable(cueIds);

  final String code;
  final LocaleComplianceSeverity severity;
  final List<String> cueIds;
  final String message;
  final num? value;
  final num? threshold;

  factory LocaleComplianceIssue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return LocaleComplianceIssue(
      code: _asString(map['code'], field: 'code'),
      severity: LocaleComplianceSeverity.fromJson(map['severity']),
      cueIds: [
        for (final item in map['cueIds'] as List? ?? const [])
          _asString(item, field: 'cueIds'),
      ],
      message: _asString(map['message'], field: 'message'),
      value: map['value'] is num ? map['value'] as num : null,
      threshold: map['threshold'] is num ? map['threshold'] as num : null,
    );
  }

  Map<String, Object?> toJson() => {
    'code': code,
    'severity': severity.toJson(),
    'cueIds': cueIds,
    'message': message,
    'value': value,
    'threshold': threshold,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// Immutable compliance report for one [SubtitleLocaleTrack].
final class LocaleComplianceReport {
  LocaleComplianceReport({
    required this.trackId,
    required this.locale,
    required this.rules,
    required List<LocaleComplianceIssue> issues,
    required List<String> affectedCueIds,
    required this.cueCount,
  }) : issues = List.unmodifiable(issues),
       affectedCueIds = List.unmodifiable(affectedCueIds);

  final String trackId;
  final String locale;
  final LocaleTimingRules rules;
  final List<LocaleComplianceIssue> issues;
  final List<String> affectedCueIds;
  final int cueCount;

  bool get passed => issues.isEmpty;

  int get errorCount => issues
      .where((item) => item.severity == LocaleComplianceSeverity.error)
      .length;

  int get warningCount => issues
      .where((item) => item.severity == LocaleComplianceSeverity.warning)
      .length;

  Map<String, int> get issueCountsByCode {
    final counts = <String, int>{};
    for (final item in issues) {
      counts[item.code] = (counts[item.code] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort();
    return {for (final key in keys) key: counts[key]!};
  }

  factory LocaleComplianceReport.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return LocaleComplianceReport(
      trackId: _asString(map['trackId'], field: 'trackId'),
      locale: _asString(map['locale'], field: 'locale'),
      rules: LocaleTimingRules.fromJson(_requireMap(map['rules'], 'rules')),
      issues: [
        for (final item in _asMapList(map['issues'], 'issues'))
          LocaleComplianceIssue.fromJson(item),
      ],
      affectedCueIds: [
        for (final item in map['affectedCueIds'] as List? ?? const [])
          _asString(item, field: 'affectedCueIds'),
      ],
      cueCount: _asInt(map['cueCount'], field: 'cueCount'),
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': multilocaleSubtitleSchemaVersion,
    'trackId': trackId,
    'locale': locale,
    'rules': rules.toJson(),
    'issues': [for (final item in issues) item.toJson()],
    'affectedCueIds': affectedCueIds,
    'cueCount': cueCount,
    'passed': passed,
    'errorCount': errorCount,
    'warningCount': warningCount,
    'issueCountsByCode': issueCountsByCode,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// Deterministic multi-file SRT / WebVTT / ASS export.
final class MultilingualSubtitleExport {
  MultilingualSubtitleExport({required Map<String, String> files})
    : files = Map.unmodifiable({
        for (final key in (files.keys.toList()..sort())) key: files[key]!,
      });

  /// File name (e.g. `en-US.srt`, `zh-Hans+ar-SA.vtt`) to file body.
  final Map<String, String> files;

  factory MultilingualSubtitleExport.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final raw = map['files'];
    if (raw is! Map) {
      throw const MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStructure,
        path: 'files',
        message: 'files must be an object',
      );
    }
    return MultilingualSubtitleExport(
      files: {
        for (final entry in _asStringKeyed(raw).entries)
          entry.key: _asString(entry.value, field: 'files/${entry.key}'),
      },
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': multilocaleSubtitleSchemaVersion,
    'files': files,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// Locale-aware timing auditor and multilingual caption exporter.
final class LocaleTimingComplianceAuditor {
  const LocaleTimingComplianceAuditor({this.rules});

  /// Optional default override applied when a call does not pass rules.
  final LocaleTimingRules? rules;

  LocaleComplianceReport audit(
    SubtitleLocaleTrack track, {
    LocaleTimingRules? rules,
  }) {
    final resolved =
        rules ?? this.rules ?? LocaleTimingRules.forLocale(track.locale);
    resolved.validate();

    final issues = <LocaleComplianceIssue>[];
    for (final cue in track.cues) {
      issues.addAll(_inspectCue(cue, resolved));
    }
    issues.addAll(_inspectOverlaps(track.cues));

    final mentioned = <String>{for (final item in issues) ...item.cueIds};
    final affected = <String>[
      for (final cue in track.cues)
        if (mentioned.remove(cue.cueId)) cue.cueId,
      ...mentioned,
    ];

    return LocaleComplianceReport(
      trackId: track.trackId,
      locale: track.locale,
      rules: resolved,
      issues: issues,
      affectedCueIds: affected,
      cueCount: track.cues.length,
    );
  }

  /// Monolingual SRT / WebVTT / ASS body for one track.
  String exportTrack(
    SubtitleLocaleTrack track,
    SubtitleExportFormat format, {
    bool embedBidiIsolates = true,
  }) {
    switch (format) {
      case SubtitleExportFormat.srt:
      case SubtitleExportFormat.vtt:
        return _exportTimedText(
          _monoEvents(track, embedBidiIsolates: embedBidiIsolates),
          format,
          note: 'locale=${track.locale} isRtl=${track.isRtl}',
        );
      case SubtitleExportFormat.ass:
        return _exportAss(
          _monoEvents(track, embedBidiIsolates: embedBidiIsolates),
        );
    }
  }

  String exportSrt(
    SubtitleLocaleTrack track, {
    bool embedBidiIsolates = true,
  }) => exportTrack(
    track,
    SubtitleExportFormat.srt,
    embedBidiIsolates: embedBidiIsolates,
  );

  String exportVtt(
    SubtitleLocaleTrack track, {
    bool embedBidiIsolates = true,
  }) => exportTrack(
    track,
    SubtitleExportFormat.vtt,
    embedBidiIsolates: embedBidiIsolates,
  );

  String exportAss(
    SubtitleLocaleTrack track, {
    bool embedBidiIsolates = true,
  }) => exportTrack(
    track,
    SubtitleExportFormat.ass,
    embedBidiIsolates: embedBidiIsolates,
  );

  /// Stacked bilingual body: primary line above secondary, aligned by cueId
  /// then by start time. RTL / LTR runs are wrapped in bidi isolates.
  String exportBilingual(
    SubtitleLocaleTrack primary,
    SubtitleLocaleTrack secondary,
    SubtitleExportFormat format, {
    bool embedBidiIsolates = true,
  }) {
    final events = _bilingualEvents(
      primary,
      secondary,
      embedBidiIsolates: embedBidiIsolates,
    );
    final note =
        'primary=${primary.locale} secondary=${secondary.locale} '
        'primaryRtl=${primary.isRtl} secondaryRtl=${secondary.isRtl}';
    switch (format) {
      case SubtitleExportFormat.srt:
      case SubtitleExportFormat.vtt:
        return _exportTimedText(events, format, note: note);
      case SubtitleExportFormat.ass:
        return _exportAss(events);
    }
  }

  /// Batch-export every track as monolingual files, and every bilingual pair
  /// as stacked `{primary}+{secondary}.{ext}` files. Keys are sorted.
  MultilingualSubtitleExport exportBatch(
    Iterable<SubtitleLocaleTrack> tracks, {
    Set<SubtitleExportFormat> formats = const {
      SubtitleExportFormat.srt,
      SubtitleExportFormat.vtt,
      SubtitleExportFormat.ass,
    },
    bool includeBilingualStacked = true,
    bool embedBidiIsolates = true,
  }) {
    final list = [...tracks];
    final files = <String, String>{};
    for (final format in _sortedFormats(formats)) {
      for (final track in list) {
        final key = '${track.locale}.${format.fileExtension}';
        files[key] = exportTrack(
          track,
          format,
          embedBidiIsolates: embedBidiIsolates,
        );
      }
      if (!includeBilingualStacked) continue;
      for (final pair in _bilingualPairs(list)) {
        final key =
            '${pair.primary.locale}+${pair.secondary.locale}.'
            '${format.fileExtension}';
        files[key] = exportBilingual(
          pair.primary,
          pair.secondary,
          format,
          embedBidiIsolates: embedBidiIsolates,
        );
      }
    }
    return MultilingualSubtitleExport(files: files);
  }

  List<LocaleComplianceIssue> _inspectCue(
    LocalizedSubtitleCue cue,
    LocaleTimingRules rules,
  ) {
    final out = <LocaleComplianceIssue>[];
    if (cue.endMs < cue.startMs) {
      out.add(
        LocaleComplianceIssue(
          code: MultilocaleSubtitleCodes.timeReversed,
          severity: LocaleComplianceSeverity.error,
          cueIds: [cue.cueId],
          value: cue.durationMs,
          threshold: 1,
          message:
              'Cue ${cue.cueId} ends at ${cue.endMs} ms before it starts '
              'at ${cue.startMs} ms.',
        ),
      );
    } else if (cue.endMs == cue.startMs) {
      out.add(
        LocaleComplianceIssue(
          code: MultilocaleSubtitleCodes.zeroDuration,
          severity: LocaleComplianceSeverity.error,
          cueIds: [cue.cueId],
          value: 0,
          threshold: 1,
          message: 'Cue ${cue.cueId} has zero duration at ${cue.startMs} ms.',
        ),
      );
    }

    final text = cue.displayText;
    final lines = _visualLines(text);
    if (lines.length > rules.maxLines) {
      out.add(
        LocaleComplianceIssue(
          code: MultilocaleSubtitleCodes.maxLinesExceeded,
          severity: LocaleComplianceSeverity.error,
          cueIds: [cue.cueId],
          value: lines.length,
          threshold: rules.maxLines,
          message:
              'Cue ${cue.cueId} has ${lines.length} lines, maximum is '
              '${rules.maxLines}.',
        ),
      );
    }

    var widest = 0;
    for (final line in lines) {
      final width = _lineCharCount(line);
      if (width > widest) widest = width;
    }
    if (widest > rules.maxCharsPerLine) {
      out.add(
        LocaleComplianceIssue(
          code: MultilocaleSubtitleCodes.lineCharsExceeded,
          severity: LocaleComplianceSeverity.warning,
          cueIds: [cue.cueId],
          value: widest,
          threshold: rules.maxCharsPerLine,
          message:
              'Cue ${cue.cueId} line has $widest characters, maximum is '
              '${rules.maxCharsPerLine}.',
        ),
      );
    }

    if (!cue.hasPositiveDuration) return out;

    final duration = cue.durationMs;
    if (duration < rules.minDwellMs) {
      out.add(
        LocaleComplianceIssue(
          code: MultilocaleSubtitleCodes.dwellTooShort,
          severity: LocaleComplianceSeverity.warning,
          cueIds: [cue.cueId],
          value: duration,
          threshold: rules.minDwellMs,
          message:
              'Cue ${cue.cueId} dwell ${duration}ms is below '
              '${rules.minDwellMs}ms.',
        ),
      );
    } else {
      final maxDwell = rules.maxDwellMs;
      if (maxDwell != null && duration > maxDwell) {
        out.add(
          LocaleComplianceIssue(
            code: MultilocaleSubtitleCodes.dwellTooLong,
            severity: LocaleComplianceSeverity.warning,
            cueIds: [cue.cueId],
            value: duration,
            threshold: maxDwell,
            message:
                'Cue ${cue.cueId} dwell ${duration}ms exceeds ${maxDwell}ms.',
          ),
        );
      }
    }

    final chars = _readingCharCount(text);
    final cps = chars / (duration / 1000.0);
    if (cps > rules.maxCps + 1e-12) {
      out.add(
        LocaleComplianceIssue(
          code: MultilocaleSubtitleCodes.cpsExceeded,
          severity: LocaleComplianceSeverity.warning,
          cueIds: [cue.cueId],
          value: cps,
          threshold: rules.maxCps,
          message:
              'Cue ${cue.cueId} reading speed $cps CPS exceeds '
              '${rules.maxCps}.',
        ),
      );
    }
    return out;
  }

  List<LocaleComplianceIssue> _inspectOverlaps(
    List<LocalizedSubtitleCue> cues,
  ) {
    final out = <LocaleComplianceIssue>[];
    for (var i = 0; i < cues.length - 1; i++) {
      final a = cues[i];
      final b = cues[i + 1];
      if (!a.hasPositiveDuration || !b.hasPositiveDuration) continue;
      if (a.endMs > b.startMs) {
        final overlap = a.endMs - b.startMs;
        out.add(
          LocaleComplianceIssue(
            code: MultilocaleSubtitleCodes.overlap,
            severity: LocaleComplianceSeverity.error,
            cueIds: [a.cueId, b.cueId],
            value: overlap,
            threshold: 0,
            message: 'Cue ${a.cueId} overlaps ${b.cueId} by ${overlap}ms.',
          ),
        );
      }
    }
    return out;
  }
}

final class _ExportEvent {
  const _ExportEvent({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final String id;
  final int startMs;
  final int endMs;
  final String text;
}

List<_ExportEvent> _monoEvents(
  SubtitleLocaleTrack track, {
  required bool embedBidiIsolates,
}) => [
  for (final cue in track.cues)
    _ExportEvent(
      id: cue.cueId,
      startMs: cue.startMs,
      endMs: cue.endMs < cue.startMs ? cue.startMs : cue.endMs,
      text: _prepareExportText(
        cue.displayText,
        isRtl: track.isRtl,
        embedBidiIsolates: embedBidiIsolates,
      ),
    ),
];

List<_ExportEvent> _bilingualEvents(
  SubtitleLocaleTrack primary,
  SubtitleLocaleTrack secondary, {
  required bool embedBidiIsolates,
}) {
  final secondaryById = <String, LocalizedSubtitleCue>{
    for (final cue in secondary.cues) cue.cueId: cue,
  };
  final used = <String>{};
  final events = <_ExportEvent>[];

  String wrap(String text, {required bool isRtl}) => _prepareExportText(
    text,
    isRtl: isRtl,
    embedBidiIsolates: embedBidiIsolates,
  );

  for (final cue in primary.cues) {
    var partner = secondaryById[cue.cueId];
    if (partner != null) {
      used.add(partner.cueId);
    } else {
      partner = _timeAlignedCue(secondary.cues, cue, used);
      if (partner != null) used.add(partner.cueId);
    }
    final primaryText = wrap(cue.displayText, isRtl: primary.isRtl);
    final secondaryText = partner == null
        ? ''
        : wrap(partner.displayText, isRtl: secondary.isRtl);
    final body = secondaryText.isEmpty
        ? primaryText
        : '$primaryText\n$secondaryText';
    events.add(
      _ExportEvent(
        id: cue.cueId,
        startMs: cue.startMs,
        endMs: cue.endMs < cue.startMs ? cue.startMs : cue.endMs,
        text: body,
      ),
    );
  }

  for (final cue in secondary.cues) {
    if (used.contains(cue.cueId)) continue;
    events.add(
      _ExportEvent(
        id: cue.cueId,
        startMs: cue.startMs,
        endMs: cue.endMs < cue.startMs ? cue.startMs : cue.endMs,
        text: wrap(cue.displayText, isRtl: secondary.isRtl),
      ),
    );
  }

  events.sort((a, b) {
    final byStart = a.startMs.compareTo(b.startMs);
    return byStart != 0 ? byStart : a.id.compareTo(b.id);
  });
  return events;
}

LocalizedSubtitleCue? _timeAlignedCue(
  List<LocalizedSubtitleCue> cues,
  LocalizedSubtitleCue primary,
  Set<String> used,
) {
  for (final cue in cues) {
    if (used.contains(cue.cueId)) continue;
    if (cue.startMs == primary.startMs) return cue;
  }
  for (final cue in cues) {
    if (used.contains(cue.cueId)) continue;
    final overlaps = cue.startMs < primary.endMs && primary.startMs < cue.endMs;
    if (overlaps) return cue;
  }
  return null;
}

String _prepareExportText(
  String text, {
  required bool isRtl,
  required bool embedBidiIsolates,
}) {
  final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (!embedBidiIsolates) return normalized;
  final lines = normalized.split('\n');
  return [for (final line in lines) isolateSubtitleText(line, isRtl: isRtl)]
      .join('\n');
}

String _exportTimedText(
  List<_ExportEvent> events,
  SubtitleExportFormat format, {
  required String note,
}) {
  final out = StringBuffer();
  if (format == SubtitleExportFormat.vtt) {
    out
      ..writeln('WEBVTT')
      ..writeln()
      ..writeln('NOTE studio-multilocale $note')
      ..writeln();
  }
  var index = 0;
  for (final event in events) {
    final start = event.startMs < 0 ? 0 : event.startMs;
    final end = event.endMs < start ? start : event.endMs;
    final clockStart = formatSubtitleTimecode(
      start,
      srt: format == SubtitleExportFormat.srt,
    );
    final clockEnd = formatSubtitleTimecode(
      end,
      srt: format == SubtitleExportFormat.srt,
    );
    final body = _escapeTimedText(event.text);
    if (format == SubtitleExportFormat.vtt) {
      out.writeln(event.id);
    } else {
      out.writeln(++index);
    }
    out
      ..writeln('$clockStart --> $clockEnd')
      ..writeln(body)
      ..writeln();
  }
  return out.toString();
}

String _exportAss(List<_ExportEvent> events) {
  final out = StringBuffer()
    ..writeln('[Script Info]')
    ..writeln('Title: studio-multilocale')
    ..writeln('ScriptType: v4.00+')
    ..writeln('PlayResX: 1920')
    ..writeln('PlayResY: 1080')
    ..writeln('WrapStyle: 0')
    ..writeln('ScaledBorderAndShadow: yes')
    ..writeln('YCbCr Matrix: TV.709')
    ..writeln()
    ..writeln('[V4+ Styles]')
    ..writeln(
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
      'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
      'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
      'Alignment, MarginL, MarginR, MarginV, Encoding',
    )
    ..writeln(
      'Style: Default,Arial,48,&H00FFFFFF,&H000000FF,&H00000000,'
      '&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,64,64,64,1',
    )
    ..writeln()
    ..writeln('[Events]')
    ..writeln(
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, '
      'MarginV, Effect, Text',
    );
  for (final event in events) {
    final start = event.startMs < 0 ? 0 : event.startMs;
    final end = event.endMs < start ? start : event.endMs;
    out.writeln(
      'Dialogue: 0,${formatAssTimecode(start)},${formatAssTimecode(end)},'
      'Default,,0,0,0,,${_escapeAssText(event.text)}',
    );
  }
  return out.toString();
}

String _escapeTimedText(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String _escapeAssText(String text) => text
    .replaceAll(r'\', r'\\')
    .replaceAll('{', r'\{')
    .replaceAll('}', r'\}')
    .replaceAll('\n', r'\N')
    .replaceAll('\u00a0', r'\h');

/// Format [timeMs] as `HH:MM:SS,mmm` (SRT) or `HH:MM:SS.mmm` (WebVTT).
///
/// Hours are at least two digits and grow without an upper bound so this
/// helper stays dart2js-safe (no 64-bit integer literals).
String formatSubtitleTimecode(int timeMs, {required bool srt}) {
  if (timeMs < 0) {
    throw const MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidTime,
      path: 'timeMs',
      message: 'timeMs must be >= 0',
    );
  }
  final hours = timeMs ~/ 3600000;
  final rem = timeMs - hours * 3600000;
  final minutes = rem ~/ 60000;
  final seconds = (rem - minutes * 60000) ~/ 1000;
  final millis = rem - minutes * 60000 - seconds * 1000;
  final sep = srt ? ',' : '.';
  return '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}'
      '$sep${millis.toString().padLeft(3, '0')}';
}

/// Format [timeMs] as ASS `H:MM:SS.cc` (centiseconds, floored).
String formatAssTimecode(int timeMs) {
  if (timeMs < 0) {
    throw const MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidTime,
      path: 'timeMs',
      message: 'timeMs must be >= 0',
    );
  }
  final cs = timeMs ~/ 10;
  final hours = cs ~/ 360000;
  final rem = cs - hours * 360000;
  final minutes = rem ~/ 6000;
  final seconds = (rem - minutes * 6000) ~/ 100;
  final centis = rem - minutes * 6000 - seconds * 100;
  return '$hours:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}.'
      '${centis.toString().padLeft(2, '0')}';
}

List<SubtitleExportFormat> _sortedFormats(Set<SubtitleExportFormat> formats) {
  const order = [
    SubtitleExportFormat.srt,
    SubtitleExportFormat.vtt,
    SubtitleExportFormat.ass,
  ];
  return [
    for (final format in order)
      if (formats.contains(format)) format,
  ];
}

({SubtitleLocaleTrack primary, SubtitleLocaleTrack secondary}) _pairOf(
  SubtitleLocaleTrack primary,
  SubtitleLocaleTrack secondary,
) => (primary: primary, secondary: secondary);

List<({SubtitleLocaleTrack primary, SubtitleLocaleTrack secondary})>
_bilingualPairs(List<SubtitleLocaleTrack> tracks) {
  final byLocale = <String, List<SubtitleLocaleTrack>>{};
  for (final track in tracks) {
    (byLocale[track.locale] ??= []).add(track);
  }
  final seen = <String>{};
  final pairs =
      <({SubtitleLocaleTrack primary, SubtitleLocaleTrack secondary})>[];

  void addPair(SubtitleLocaleTrack primary, SubtitleLocaleTrack secondary) {
    if (primary.trackId == secondary.trackId) return;
    final key = '${primary.locale}+${secondary.locale}';
    if (!seen.add(key)) return;
    pairs.add(_pairOf(primary, secondary));
  }

  for (final track in tracks) {
    if (!track.isBilingualBound) continue;
    final primaryTag = track.primaryLocale!;
    final secondaryTag = track.secondaryLocale!;
    if (primaryTag == secondaryTag) continue;
    final primaries = byLocale[primaryTag];
    final secondaries = byLocale[secondaryTag];
    if (primaries == null || secondaries == null) continue;
    addPair(primaries.first, secondaries.first);
  }
  pairs.sort((a, b) {
    final byPrimary = a.primary.locale.compareTo(b.primary.locale);
    if (byPrimary != 0) return byPrimary;
    return a.secondary.locale.compareTo(b.secondary.locale);
  });
  return pairs;
}
