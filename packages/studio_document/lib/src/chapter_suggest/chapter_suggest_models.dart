part of 'chapter_suggest.dart';

/// A word- or sentence-level caption / subtitle cue used as a structure clue.
final class ChapterSuggestCue {
  ChapterSuggestCue({
    required this.text,
    required this.startMs,
    required this.endMs,
    this.isHeading = false,
  }) {
    _validateText(text, field: 'text');
  }

  factory ChapterSuggestCue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterSuggestCue(
      text: _asString(map['text'], field: 'text'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
      isHeading: _asBool(
        map['isHeading'],
        defaultValue: false,
        field: 'isHeading',
      ),
    );
  }

  final String text;
  final int startMs;
  final int endMs;
  final bool isHeading;

  Map<String, Object?> toJson() => {
    'endMs': endMs,
    'isHeading': isHeading,
    'startMs': startMs,
    'text': text,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterSuggestCue && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A long pause used as a structure clue.
///
/// Constructors and JSON accept either `[startMs, endMs]` or
/// `[atMs, durationMs]`. Canonical serialization always uses
/// `startMs` / `endMs`.
final class ChapterSuggestPause {
  ChapterSuggestPause({int? startMs, int? endMs, int? atMs, int? durationMs})
    : startMs = _resolvePauseStart(startMs: startMs, atMs: atMs),
      endMs = _resolvePauseEnd(
        startMs: startMs,
        endMs: endMs,
        atMs: atMs,
        durationMs: durationMs,
      );

  factory ChapterSuggestPause.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterSuggestPause(
      startMs: _asIntOrNull(map['startMs'], field: 'startMs'),
      endMs: _asIntOrNull(map['endMs'], field: 'endMs'),
      atMs: _asIntOrNull(map['atMs'], field: 'atMs'),
      durationMs: _asIntOrNull(map['durationMs'], field: 'durationMs'),
    );
  }

  final int startMs;
  final int endMs;

  int get durationMs => _saturate(endMs - startMs);
  int get atMs => startMs;

  Map<String, Object?> toJson() => {'endMs': endMs, 'startMs': startMs};

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterSuggestPause && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int _resolvePauseStart({int? startMs, int? atMs}) {
  if (startMs != null) return startMs;
  if (atMs != null) return atMs;
  throw const ChapterSuggestException(
    ChapterSuggestCodes.invalidTimeRange,
    path: 'startMs',
    message: 'pause requires startMs or atMs',
  );
}

int _resolvePauseEnd({int? startMs, int? endMs, int? atMs, int? durationMs}) {
  if (endMs != null) return endMs;
  final start = _resolvePauseStart(startMs: startMs, atMs: atMs);
  if (durationMs != null) return _saturate(start + durationMs);
  throw const ChapterSuggestException(
    ChapterSuggestCodes.invalidTimeRange,
    path: 'endMs',
    message: 'pause requires endMs or durationMs',
  );
}

/// A highlight or hook segment that may seed a chapter mark and title.
final class ChapterSuggestHighlight {
  ChapterSuggestHighlight({
    required this.startMs,
    required this.endMs,
    this.title,
    this.tag,
  }) {
    if (title != null) _validateText(title!, field: 'title');
    if (tag != null) _validateText(tag!, field: 'tag');
  }

  factory ChapterSuggestHighlight.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterSuggestHighlight(
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
      title: _emptyToNull(_asStringOrNull(map['title'])),
      tag: _emptyToNull(_asStringOrNull(map['tag'])),
    );
  }

  final int startMs;
  final int endMs;
  final String? title;
  final String? tag;

  Map<String, Object?> toJson() => {
    'endMs': endMs,
    'startMs': startMs,
    'tag': tag,
    'title': title,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterSuggestHighlight && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable input to [ChapterSuggestPlanner.plan].
final class ChapterSuggestRequest {
  ChapterSuggestRequest({
    List<ChapterSuggestCue> captions = const [],
    List<ChapterSuggestPause> pauses = const [],
    List<ChapterSuggestHighlight> highlights = const [],
    required this.programDurationMs,
    required this.presetId,
  }) : captions = List.unmodifiable(captions),
       pauses = List.unmodifiable(pauses),
       highlights = List.unmodifiable(highlights) {
    _validateResourceLimit(this.captions.length, _maxCues, field: 'captions');
    _validateResourceLimit(this.pauses.length, _maxCues, field: 'pauses');
    _validateResourceLimit(
      this.highlights.length,
      _maxCues,
      field: 'highlights',
    );
    _validateText(presetId, field: 'presetId');
  }

  factory ChapterSuggestRequest.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterSuggestRequest(
      captions: [
        for (final item in _asMapList(map['captions'], 'captions'))
          ChapterSuggestCue.fromJson(item),
      ],
      pauses: [
        for (final item in _asMapList(map['pauses'], 'pauses'))
          ChapterSuggestPause.fromJson(item),
      ],
      highlights: [
        for (final item in _asMapList(map['highlights'], 'highlights'))
          ChapterSuggestHighlight.fromJson(item),
      ],
      programDurationMs: _asInt(
        map['programDurationMs'],
        field: 'programDurationMs',
      ),
      presetId: _asString(map['presetId'], field: 'presetId'),
    );
  }

  final List<ChapterSuggestCue> captions;
  final List<ChapterSuggestPause> pauses;
  final List<ChapterSuggestHighlight> highlights;
  final int programDurationMs;
  final String presetId;

  bool get hasStructureCues =>
      captions.isNotEmpty || pauses.isNotEmpty || highlights.isNotEmpty;

  Map<String, Object?> toJson() => {
    'captions': [for (final cue in captions) cue.toJson()],
    'highlights': [for (final item in highlights) item.toJson()],
    'pauses': [for (final pause in pauses) pause.toJson()],
    'presetId': presetId,
    'programDurationMs': programDurationMs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterSuggestRequest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A single planner diagnostic with a stable [code].
final class ChapterSuggestDiagnostic {
  ChapterSuggestDiagnostic({
    required this.code,
    required this.severity,
    required this.message,
  }) {
    _validateText(code, field: 'code');
    _validateText(message, field: 'message');
  }

  factory ChapterSuggestDiagnostic.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterSuggestDiagnostic(
      code: _asString(map['code'], field: 'code'),
      severity: _parseSeverity(map['severity'], field: 'severity'),
      message: _asString(map['message'], field: 'message'),
    );
  }

  final String code;
  final ChapterSuggestSeverity severity;
  final String message;

  Map<String, Object?> toJson() => {
    'code': code,
    'message': message,
    'severity': severity.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterSuggestDiagnostic && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable result of [ChapterSuggestPlanner.plan].
///
/// When [ok] is false, [markers] is empty and [errorCode] names the
/// reason. Successful plans always start at 0, contain at least
/// [chapterSuggestMinChapterCount] marks, and respect
/// [chapterSuggestMinDurationMs].
final class ChapterSuggestPlan {
  ChapterSuggestPlan({
    required this.ok,
    this.errorCode,
    required this.presetId,
    required this.programDurationMs,
    required List<TimelineChapterMarker> markers,
    required List<ChapterSuggestDiagnostic> diagnostics,
    this.minDurationMs = chapterSuggestMinDurationMs,
  }) : markers = List.unmodifiable(markers),
       diagnostics = List.unmodifiable(diagnostics) {
    _validateText(presetId, field: 'presetId');
    if (errorCode != null) _validateText(errorCode!, field: 'errorCode');
    _validateResourceLimit(this.markers.length, _maxCues, field: 'markers');
    _validateResourceLimit(
      this.diagnostics.length,
      _maxDiagnostics,
      field: 'diagnostics',
    );
    if (ok && errorCode != null) {
      throw const ChapterSuggestException(
        ChapterSuggestCodes.invalidStructure,
        path: 'errorCode',
        message: 'successful plans must not carry an errorCode',
      );
    }
    if (!ok && this.markers.isNotEmpty) {
      throw const ChapterSuggestException(
        ChapterSuggestCodes.invalidStructure,
        path: 'markers',
        message: 'failed plans must not silently emit a marker list',
      );
    }
  }

  factory ChapterSuggestPlan.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ChapterSuggestPlan(
      ok: _asBool(map['ok'], field: 'ok'),
      errorCode: _emptyToNull(_asStringOrNull(map['errorCode'])),
      presetId: _asString(map['presetId'], field: 'presetId'),
      programDurationMs: _asInt(
        map['programDurationMs'],
        field: 'programDurationMs',
      ),
      markers: [
        for (final item in _asMapList(map['markers'], 'markers'))
          TimelineChapterMarker.fromJson(item),
      ],
      diagnostics: [
        for (final item in _asMapList(map['diagnostics'], 'diagnostics'))
          ChapterSuggestDiagnostic.fromJson(item),
      ],
      minDurationMs: _asInt(
        map['minDurationMs'],
        defaultValue: chapterSuggestMinDurationMs,
        field: 'minDurationMs',
      ),
    );
  }

  final bool ok;
  final String? errorCode;
  final String presetId;
  final int programDurationMs;
  final List<TimelineChapterMarker> markers;
  final List<ChapterSuggestDiagnostic> diagnostics;
  final int minDurationMs;

  /// Render an ffmetadata document for the suggested chapters.
  ///
  /// Each chapter's `END` is the next chapter start, or
  /// [programDurationMs] for the last chapter. TIMEBASE is `1/1000`.
  String toFfmetadata({String? title}) {
    final buf = StringBuffer(';FFMETADATA1\n');
    if (title != null && title.isNotEmpty) {
      buf.write('title=${_escapeFfmetadata(title)}\n');
    }
    for (var i = 0; i < markers.length; i++) {
      final start = markers[i].startMs;
      final end = i + 1 < markers.length
          ? markers[i + 1].startMs
          : programDurationMs;
      buf
        ..write('\n[CHAPTER]\n')
        ..write('TIMEBASE=1/1000\n')
        ..write('START=$start\n')
        ..write('END=$end\n')
        ..write('title=${_escapeFfmetadata(markers[i].title)}\n');
    }
    return buf.toString();
  }

  Map<String, Object?> toJson() => {
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'errorCode': errorCode,
    'markers': [for (final marker in markers) marker.toJson()],
    'minDurationMs': minDurationMs,
    'ok': ok,
    'presetId': presetId,
    'programDurationMs': programDurationMs,
    'schemaVersion': chapterSuggestSchemaVersion,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ChapterSuggestPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

String _escapeFfmetadata(String value) {
  // FFmpeg ffmetadata: escape `\`, `=`, `;`, `#`, and newlines.
  final buf = StringBuffer();
  for (final unit in value.codeUnits) {
    switch (unit) {
      case 0x5C: // \
      case 0x3D: // =
      case 0x3B: // ;
      case 0x23: // #
      case 0x0A: // \n
      case 0x0D: // \r
        buf.writeCharCode(0x5C);
        buf.writeCharCode(unit);
      default:
        buf.writeCharCode(unit);
    }
  }
  return buf.toString();
}
