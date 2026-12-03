import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_contracts/studio_contracts.dart';

import '../dynamic_captions.dart';
import 'caption_post_processor.dart';

/// Schema id written into QA reports and auto-fix results (Increment 11.04).
const String captionQaSchemaVersion = 'studio.captionQa.v1';

/// Stable rule / error codes for caption compliance QA and auto-fix.
abstract final class CaptionQaCodes {
  static const presetInvalid = 'CAPTION_QA_PRESET_INVALID';
  static const resourceLimit = 'CAPTION_QA_RESOURCE_LIMIT';
  static const timeReversed = 'CAPTION_QA_TIME_REVERSED';
  static const zeroDuration = 'CAPTION_QA_ZERO_DURATION';
  static const overlap = 'CAPTION_QA_OVERLAP';
  static const emptyText = 'CAPTION_QA_EMPTY_TEXT';
  static const maxLinesExceeded = 'CAPTION_QA_MAX_LINES_EXCEEDED';
  static const cpsExceeded = 'CAPTION_QA_CPS_EXCEEDED';
  static const dwellTooShort = 'CAPTION_QA_DWELL_TOO_SHORT';
  static const dwellTooLong = 'CAPTION_QA_DWELL_TOO_LONG';
  static const gapTooShort = 'CAPTION_QA_GAP_TOO_SHORT';
  static const lineWidthExceeded = 'CAPTION_QA_LINE_WIDTH_EXCEEDED';
}

/// Severity assigned to a single [CaptionQaViolation].
enum CaptionQaSeverity { error, warning }

/// Immutable industry (or custom) caption-compliance preset.
final class CaptionQaPreset {
  /// Netflix timed-text style guide defaults (20 CPS, 833–7000 ms, 84 ms gap).
  static const netflix = CaptionQaPreset(
    id: 'netflix',
    maxCps: 20.0,
    minDwellMs: 833,
    maxDwellMs: 7000,
    minGapMs: 84,
    maxLineWidth: 42.0,
    maxLines: 2,
  );

  /// YouTube defaults: slightly faster CPS and a tighter 40 ms gap.
  static const youtube = CaptionQaPreset(
    id: 'youtube',
    maxCps: 25.0,
    minDwellMs: 700,
    maxDwellMs: 7000,
    minGapMs: 40,
    maxLineWidth: 42.0,
    maxLines: 2,
  );

  /// Vertical short-form defaults: 12 fullwidth CJK cells (width 24.0).
  static const shortVideoVertical = CaptionQaPreset(
    id: 'shortVideoVertical',
    maxCps: 22.0,
    minDwellMs: 500,
    maxDwellMs: 4000,
    minGapMs: 40,
    maxLineWidth: 24.0,
    maxLines: 2,
  );

  const CaptionQaPreset({
    this.id = 'custom',
    required this.maxCps,
    required this.minDwellMs,
    required this.maxDwellMs,
    required this.minGapMs,
    required this.maxLineWidth,
    required this.maxLines,
    this.cjkWidth = 2.0,
    this.latinWidth = 1.0,
    this.spaceWidth = 1.0,
  });

  final String id;
  final double maxCps;
  final int minDwellMs, maxDwellMs, minGapMs, maxLines;
  final double maxLineWidth, cjkWidth, latinWidth, spaceWidth;

  /// Equivalent-width policy shared with [CaptionPostProcessor].
  CaptionLineBreakPolicy get lineBreakPolicy => CaptionLineBreakPolicy(
    maxCps: maxCps,
    maxLineWidth: maxLineWidth,
    maxLines: maxLines,
    cjkWidth: cjkWidth,
    latinWidth: latinWidth,
    spaceWidth: spaceWidth,
  );

  void validate() {
    if (id.contains('\u0000') ||
        !_positive(maxCps) ||
        !_positive(maxLineWidth) ||
        !_positive(cjkWidth) ||
        !_positive(latinWidth) ||
        !_positive(spaceWidth) ||
        maxLines < 1 ||
        minDwellMs < 1 ||
        maxDwellMs < minDwellMs ||
        minGapMs < 0) {
      throw const StudioException(CaptionQaCodes.presetInvalid);
    }
  }

  factory CaptionQaPreset.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawId = _asString(map['id'], defaultValue: 'custom');
    final base = switch (rawId) {
      'netflix' => netflix,
      'youtube' => youtube,
      'shortVideoVertical' => shortVideoVertical,
      _ => const CaptionQaPreset(
        id: 'custom',
        maxCps: 20.0,
        minDwellMs: 833,
        maxDwellMs: 7000,
        minGapMs: 84,
        maxLineWidth: 42.0,
        maxLines: 2,
      ),
    };
    final preset = CaptionQaPreset(
      id: rawId.isEmpty ? 'custom' : rawId,
      maxCps: _asDouble(map['maxCps'], defaultValue: base.maxCps),
      minDwellMs: _asInt(map['minDwellMs'], defaultValue: base.minDwellMs),
      maxDwellMs: _asInt(map['maxDwellMs'], defaultValue: base.maxDwellMs),
      minGapMs: _asInt(map['minGapMs'], defaultValue: base.minGapMs),
      maxLineWidth: _asDouble(
        map['maxLineWidth'],
        defaultValue: base.maxLineWidth,
      ),
      maxLines: _asInt(map['maxLines'], defaultValue: base.maxLines),
      cjkWidth: _asDouble(map['cjkWidth'], defaultValue: base.cjkWidth),
      latinWidth: _asDouble(map['latinWidth'], defaultValue: base.latinWidth),
      spaceWidth: _asDouble(map['spaceWidth'], defaultValue: base.spaceWidth),
    );
    preset.validate();
    return preset;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'maxCps': maxCps,
    'minDwellMs': minDwellMs,
    'maxDwellMs': maxDwellMs,
    'minGapMs': minGapMs,
    'maxLineWidth': maxLineWidth,
    'maxLines': maxLines,
    'cjkWidth': cjkWidth,
    'latinWidth': latinWidth,
    'spaceWidth': spaceWidth,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  static bool _positive(double value) => value.isFinite && value > 0;

  @override
  bool operator ==(Object other) =>
      other is CaptionQaPreset &&
      other.id == id &&
      other.maxCps == maxCps &&
      other.minDwellMs == minDwellMs &&
      other.maxDwellMs == maxDwellMs &&
      other.minGapMs == minGapMs &&
      other.maxLineWidth == maxLineWidth &&
      other.maxLines == maxLines &&
      other.cjkWidth == cjkWidth &&
      other.latinWidth == latinWidth &&
      other.spaceWidth == spaceWidth;

  @override
  int get hashCode => Object.hash(
    id,
    maxCps,
    minDwellMs,
    maxDwellMs,
    minGapMs,
    maxLineWidth,
    maxLines,
    cjkWidth,
    latinWidth,
    spaceWidth,
  );
}

/// One caption cue accepted by [CaptionQaEngine] / [CaptionAutoFixer].
///
/// Invalid timings and empty text are legal here so the engine can report
/// them; they are not rewritten at construction time.
final class CaptionQaCue {
  CaptionQaCue({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.language = 'und',
    this.userEdited = false,
    this.protected = false,
    this.manuallyEdited = false,
    this.editedByUser = false,
    this.handEdited = false,
    this.locked = false,
    Set<String> manualFields = const {},
  }) : manualFields = Set.unmodifiable(manualFields) {
    if (id.contains('\u0000') ||
        text.contains('\u0000') ||
        language.contains('\u0000')) {
      throw const StudioException(CaptionQaCodes.presetInvalid);
    }
  }

  factory CaptionQaCue.fromWordTimedCaption(
    WordTimedCaption caption, {
    bool userEdited = false,
    bool protected = false,
    bool manuallyEdited = false,
    bool editedByUser = false,
    bool handEdited = false,
    bool locked = false,
    Set<String> manualFields = const {},
  }) => CaptionQaCue(
    id: caption.id,
    startMs: caption.startMs,
    endMs: caption.endMs,
    text: caption.text,
    language: caption.language,
    userEdited: userEdited,
    protected: protected,
    manuallyEdited: manuallyEdited,
    editedByUser: editedByUser,
    handEdited: handEdited,
    locked: locked,
    manualFields: manualFields,
  );

  factory CaptionQaCue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CaptionQaCue(
      id: _asString(map['id']),
      startMs: _asInt(map['startMs']),
      endMs: _asInt(map['endMs']),
      text: _asString(map['text'] ?? map['sourceText'] ?? map['primaryText']),
      language: _asString(map['language'], defaultValue: 'und'),
      userEdited: _asBool(map['userEdited']),
      protected: _asBool(map['protected']),
      manuallyEdited: _asBool(map['manuallyEdited']),
      editedByUser: _asBool(map['editedByUser']),
      handEdited: _asBool(map['handEdited']),
      locked: _asBool(map['locked']),
      manualFields: _asStringSet(map['manualFields']),
    );
  }

  final String id, text, language;
  final int startMs, endMs;
  final bool userEdited,
      protected,
      manuallyEdited,
      editedByUser,
      handEdited,
      locked;
  final Set<String> manualFields;

  int get durationMs => endMs - startMs;
  bool get hasPositiveDuration => endMs > startMs;

  /// Official I-010 / 8.04 / 9.02 semantics: hand-edited text or timing is
  /// frozen. [userEdited] is the Increment 11.04 flag; [manuallyEdited],
  /// [manualFields], and the sibling booleans stay compatible.
  bool get isProtected {
    if (userEdited ||
        protected ||
        manuallyEdited ||
        editedByUser ||
        handEdited ||
        locked) {
      return true;
    }
    return manualFields.contains('text') ||
        manualFields.contains('timing') ||
        manualFields.contains('translatedText') ||
        manualFields.contains('secondaryText');
  }

  CaptionQaCue copyWith({
    int? startMs,
    int? endMs,
    String? text,
    bool? userEdited,
  }) => CaptionQaCue(
    id: id,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    text: text ?? this.text,
    language: language,
    userEdited: userEdited ?? this.userEdited,
    protected: protected,
    manuallyEdited: manuallyEdited,
    editedByUser: editedByUser,
    handEdited: handEdited,
    locked: locked,
    manualFields: manualFields,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'startMs': startMs,
    'endMs': endMs,
    'text': text,
    'language': language,
    'userEdited': userEdited,
    'protected': protected,
    'manuallyEdited': manuallyEdited,
    'editedByUser': editedByUser,
    'handEdited': handEdited,
    'locked': locked,
    'manualFields': [for (final field in manualFields) field]..sort(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// One graded compliance finding.
final class CaptionQaViolation {
  CaptionQaViolation({
    required this.code,
    required this.severity,
    required List<String> cueIds,
    this.adjacentCueId,
    this.value,
    this.threshold,
    required this.message,
  }) : cueIds = List.unmodifiable(cueIds);

  factory CaptionQaViolation.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final severityName = _asString(map['severity']);
    final severity = CaptionQaSeverity.values.firstWhere(
      (item) => item.name == severityName,
      orElse: () => CaptionQaSeverity.warning,
    );
    return CaptionQaViolation(
      code: _asString(map['code']),
      severity: severity,
      cueIds: [for (final id in _asStringList(map['cueIds'])) id],
      adjacentCueId: map['adjacentCueId'] == null
          ? null
          : _asString(map['adjacentCueId']),
      value: _asNumOrNull(map['value']),
      threshold: _asNumOrNull(map['threshold']),
      message: _asString(map['message']),
    );
  }

  final String code, message;
  final CaptionQaSeverity severity;
  final List<String> cueIds;
  final String? adjacentCueId;
  final num? value, threshold;

  Map<String, Object?> toJson() => {
    'code': code,
    'severity': severity.name,
    'cueIds': cueIds,
    'adjacentCueId': adjacentCueId,
    'value': value,
    'threshold': threshold,
    'message': message,
  };
}

/// Immutable batch QA report, including a JCS canonical form.
final class CaptionQaReport {
  CaptionQaReport({
    required this.preset,
    required List<CaptionQaCue> cues,
    required List<CaptionQaViolation> violations,
    required List<String> affectedCueIds,
  }) : cues = List.unmodifiable(cues),
       violations = List.unmodifiable(violations),
       affectedCueIds = List.unmodifiable(affectedCueIds);

  final CaptionQaPreset preset;
  final List<CaptionQaCue> cues;
  final List<CaptionQaViolation> violations;
  final List<String> affectedCueIds;

  int get errorCount =>
      violations.where((v) => v.severity == CaptionQaSeverity.error).length;
  int get warningCount =>
      violations.where((v) => v.severity == CaptionQaSeverity.warning).length;
  bool get passed => errorCount == 0;
  bool get isClean => violations.isEmpty;

  factory CaptionQaReport.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final presetRaw = map['preset'];
    if (presetRaw is! Map) {
      throw const FormatException('preset must be an object');
    }
    return CaptionQaReport(
      preset: CaptionQaPreset.fromJson(_asStringKeyed(presetRaw)),
      cues: [
        for (final item in _asMapList(map['cues'], 'cues'))
          CaptionQaCue.fromJson(item),
      ],
      violations: [
        for (final item in _asMapList(map['violations'], 'violations'))
          CaptionQaViolation.fromJson(item),
      ],
      affectedCueIds: [
        for (final id in _asStringList(map['affectedCueIds'])) id,
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': captionQaSchemaVersion,
    'preset': preset.toJson(),
    'cues': [for (final cue in cues) cue.toJson()],
    'violations': [for (final item in violations) item.toJson()],
    'affectedCueIds': affectedCueIds,
    'errorCount': errorCount,
    'warningCount': warningCount,
    'passed': passed,
    'isClean': isClean,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// One non-destructive auto-fix mutation recorded in the audit trail.
final class CaptionAutoFixChange {
  const CaptionAutoFixChange({
    required this.cueId,
    required this.field,
    required this.before,
    required this.after,
    required this.reason,
  });

  factory CaptionAutoFixChange.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CaptionAutoFixChange(
      cueId: _asString(map['cueId']),
      field: _asString(map['field']),
      before: map['before'],
      after: map['after'],
      reason: _asString(map['reason']),
    );
  }

  final String cueId, field, reason;
  final Object? before, after;

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'field': field,
    'before': before,
    'after': after,
    'reason': reason,
  };
}

/// Immutable auto-fix result: new cue list, original snapshot, and audit.
final class CaptionAutoFixResult {
  CaptionAutoFixResult({
    required List<CaptionQaCue> originalCues,
    required List<CaptionQaCue> cues,
    required List<CaptionAutoFixChange> changes,
    required List<String> skippedUserEditedIds,
    required this.reportBefore,
    required this.reportAfter,
  }) : originalCues = List.unmodifiable(originalCues),
       cues = List.unmodifiable(cues),
       changes = List.unmodifiable(changes),
       skippedUserEditedIds = List.unmodifiable(skippedUserEditedIds);

  final List<CaptionQaCue> originalCues, cues;
  final List<CaptionAutoFixChange> changes;
  final List<String> skippedUserEditedIds;
  final CaptionQaReport reportBefore, reportAfter;

  int get skippedUserEditedCount => skippedUserEditedIds.length;
  bool get changed => changes.isNotEmpty;

  factory CaptionAutoFixResult.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final beforeRaw = map['reportBefore'];
    final afterRaw = map['reportAfter'];
    if (beforeRaw is! Map || afterRaw is! Map) {
      throw const FormatException('reports must be objects');
    }
    return CaptionAutoFixResult(
      originalCues: [
        for (final item in _asMapList(map['originalCues'], 'originalCues'))
          CaptionQaCue.fromJson(item),
      ],
      cues: [
        for (final item in _asMapList(map['cues'], 'cues'))
          CaptionQaCue.fromJson(item),
      ],
      changes: [
        for (final item in _asMapList(map['changes'], 'changes'))
          CaptionAutoFixChange.fromJson(item),
      ],
      skippedUserEditedIds: [
        for (final id in _asStringList(map['skippedUserEditedIds'])) id,
      ],
      reportBefore: CaptionQaReport.fromJson(_asStringKeyed(beforeRaw)),
      reportAfter: CaptionQaReport.fromJson(_asStringKeyed(afterRaw)),
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': captionQaSchemaVersion,
    'originalCues': [for (final cue in originalCues) cue.toJson()],
    'cues': [for (final cue in cues) cue.toJson()],
    'changes': [for (final change in changes) change.toJson()],
    'skippedUserEditedCount': skippedUserEditedCount,
    'skippedUserEditedIds': skippedUserEditedIds,
    'reportBefore': reportBefore.toJson(),
    'reportAfter': reportAfter.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());
}

/// Batch compliance inspector for a list of [CaptionQaCue]s.
final class CaptionQaEngine {
  const CaptionQaEngine({this.preset = CaptionQaPreset.netflix});

  final CaptionQaPreset preset;

  CaptionQaReport inspect(
    Iterable<CaptionQaCue> cues, {
    CaptionQaPreset? preset,
  }) {
    final resolved = preset ?? this.preset;
    resolved.validate();
    final list = List<CaptionQaCue>.unmodifiable(cues);
    if (list.length > 10000) {
      throw const StudioException(CaptionQaCodes.resourceLimit);
    }

    final violations = <CaptionQaViolation>[];
    for (final cue in list) {
      violations.addAll(_inspectCue(cue, resolved));
    }
    violations.addAll(_inspectPairs(list, resolved));

    final mentioned = <String>{for (final item in violations) ...item.cueIds};
    final affected = <String>[
      for (final cue in list)
        if (mentioned.remove(cue.id)) cue.id,
      ...mentioned,
    ];

    return CaptionQaReport(
      preset: resolved,
      cues: list,
      violations: violations,
      affectedCueIds: affected,
    );
  }

  List<CaptionQaViolation> _inspectCue(
    CaptionQaCue cue,
    CaptionQaPreset preset,
  ) {
    final out = <CaptionQaViolation>[];
    if (cue.endMs < cue.startMs) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.timeReversed,
          severity: CaptionQaSeverity.error,
          cueIds: [cue.id],
          value: cue.durationMs,
          threshold: 1,
          message:
              'Cue ${cue.id} ends at ${cue.endMs} ms before it starts at '
              '${cue.startMs} ms.',
        ),
      );
    } else if (cue.endMs == cue.startMs) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.zeroDuration,
          severity: CaptionQaSeverity.error,
          cueIds: [cue.id],
          value: 0,
          threshold: 1,
          message: 'Cue ${cue.id} has zero duration at ${cue.startMs} ms.',
        ),
      );
    }

    if (cue.text.trim().isEmpty) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.emptyText,
          severity: CaptionQaSeverity.error,
          cueIds: [cue.id],
          value: cue.text.length,
          threshold: 1,
          message: 'Cue ${cue.id} has empty text.',
        ),
      );
    }

    final lines = _visualLines(cue.text);
    if (lines.length > preset.maxLines) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.maxLinesExceeded,
          severity: CaptionQaSeverity.error,
          cueIds: [cue.id],
          value: lines.length,
          threshold: preset.maxLines,
          message:
              'Cue ${cue.id} has ${lines.length} lines, maximum is '
              '${preset.maxLines}.',
        ),
      );
    }

    var widest = 0.0;
    for (final line in lines) {
      final width = _lineWidth(line, preset);
      if (width > widest) widest = width;
    }
    if (widest > preset.maxLineWidth + 1e-12) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.lineWidthExceeded,
          severity: CaptionQaSeverity.warning,
          cueIds: [cue.id],
          value: widest,
          threshold: preset.maxLineWidth,
          message:
              'Cue ${cue.id} line width $widest exceeds '
              '${preset.maxLineWidth}.',
        ),
      );
    }

    if (!cue.hasPositiveDuration) return out;

    final duration = cue.durationMs;
    if (duration < preset.minDwellMs) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.dwellTooShort,
          severity: CaptionQaSeverity.warning,
          cueIds: [cue.id],
          value: duration,
          threshold: preset.minDwellMs,
          message:
              'Cue ${cue.id} dwell ${duration}ms is below '
              '${preset.minDwellMs}ms.',
        ),
      );
    } else if (duration > preset.maxDwellMs) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.dwellTooLong,
          severity: CaptionQaSeverity.warning,
          cueIds: [cue.id],
          value: duration,
          threshold: preset.maxDwellMs,
          message:
              'Cue ${cue.id} dwell ${duration}ms exceeds '
              '${preset.maxDwellMs}ms.',
        ),
      );
    }

    final readingWidth = _readingWidth(cue.text, preset);
    final cps = readingWidth / (duration / 1000.0);
    if (cps > preset.maxCps + 1e-12) {
      out.add(
        CaptionQaViolation(
          code: CaptionQaCodes.cpsExceeded,
          severity: CaptionQaSeverity.warning,
          cueIds: [cue.id],
          value: cps,
          threshold: preset.maxCps,
          message:
              'Cue ${cue.id} reading speed $cps CPS exceeds '
              '${preset.maxCps}.',
        ),
      );
    }
    return out;
  }

  List<CaptionQaViolation> _inspectPairs(
    List<CaptionQaCue> cues,
    CaptionQaPreset preset,
  ) {
    final order = _timelineOrder(cues);
    final out = <CaptionQaViolation>[];
    for (var i = 0; i < order.length - 1; i++) {
      final a = cues[order[i]];
      final b = cues[order[i + 1]];
      if (!a.hasPositiveDuration || !b.hasPositiveDuration) continue;
      final gap = b.startMs - a.endMs;
      if (gap < 0) {
        final overlap = -gap;
        out.add(
          CaptionQaViolation(
            code: CaptionQaCodes.overlap,
            severity: CaptionQaSeverity.error,
            cueIds: [a.id, b.id],
            adjacentCueId: b.id,
            value: overlap,
            threshold: 0,
            message:
                'Cue ${a.id} overlaps ${b.id} by ${overlap}ms '
                '(threshold: no overlap).',
          ),
        );
      } else if (gap < preset.minGapMs) {
        out.add(
          CaptionQaViolation(
            code: CaptionQaCodes.gapTooShort,
            severity: CaptionQaSeverity.warning,
            cueIds: [a.id, b.id],
            adjacentCueId: b.id,
            value: gap,
            threshold: preset.minGapMs,
            message:
                'Cue ${a.id} gap to ${b.id} is ${gap}ms, minimum is '
                '${preset.minGapMs}ms.',
          ),
        );
      }
    }
    return out;
  }
}

/// One-shot non-destructive auto-fixer. Never mutates the input list or cues.
final class CaptionAutoFixer {
  const CaptionAutoFixer({this.preset = CaptionQaPreset.netflix});

  final CaptionQaPreset preset;

  CaptionAutoFixResult fix(
    Iterable<CaptionQaCue> cues, {
    CaptionQaPreset? preset,
  }) {
    final resolved = preset ?? this.preset;
    resolved.validate();
    final original = [for (final cue in cues) cue];
    if (original.length > 10000) {
      throw const StudioException(CaptionQaCodes.resourceLimit);
    }
    final engine = CaptionQaEngine(preset: resolved);
    final before = engine.inspect(original);

    final working = [for (final cue in original) cue];
    final changes = <CaptionAutoFixChange>[];
    final skipped = <String>{};

    _fixOverlaps(working, resolved, changes, skipped);
    _fixShortGaps(working, resolved, changes, skipped);
    _fixOverlongLines(working, resolved, changes, skipped);

    final skippedIds = <String>[
      for (final cue in original)
        if (skipped.contains(cue.id)) cue.id,
    ];

    return CaptionAutoFixResult(
      originalCues: original,
      cues: working,
      changes: changes,
      skippedUserEditedIds: skippedIds,
      reportBefore: before,
      reportAfter: engine.inspect(working),
    );
  }

  void _fixOverlaps(
    List<CaptionQaCue> working,
    CaptionQaPreset preset,
    List<CaptionAutoFixChange> changes,
    Set<String> skipped,
  ) {
    final order = _timelineOrder(working);
    for (var i = 0; i < order.length - 1; i++) {
      final ai = order[i];
      final bi = order[i + 1];
      var a = working[ai];
      var b = working[bi];
      if (!a.hasPositiveDuration || !b.hasPositiveDuration) continue;
      if (b.startMs - a.endMs >= 0) continue;

      if (!a.isProtected) {
        final desired = b.startMs - preset.minGapMs;
        final minEnd = a.startMs + 1;
        final newEnd = desired < minEnd ? minEnd : desired;
        if (newEnd < a.endMs) {
          changes.add(
            CaptionAutoFixChange(
              cueId: a.id,
              field: 'endMs',
              before: a.endMs,
              after: newEnd,
              reason: 'overlap',
            ),
          );
          a = a.copyWith(endMs: newEnd);
          working[ai] = a;
        }
      } else {
        skipped.add(a.id);
      }

      a = working[ai];
      b = working[bi];
      if (b.startMs - a.endMs >= preset.minGapMs) continue;
      if (!b.isProtected) {
        final desired = a.endMs + preset.minGapMs;
        final maxStart = b.endMs - 1;
        if (desired > b.startMs && desired <= maxStart) {
          changes.add(
            CaptionAutoFixChange(
              cueId: b.id,
              field: 'startMs',
              before: b.startMs,
              after: desired,
              reason: 'overlap',
            ),
          );
          working[bi] = b.copyWith(startMs: desired);
        }
      } else {
        skipped.add(b.id);
      }
    }
  }

  void _fixShortGaps(
    List<CaptionQaCue> working,
    CaptionQaPreset preset,
    List<CaptionAutoFixChange> changes,
    Set<String> skipped,
  ) {
    final order = _timelineOrder(working);
    for (var i = 0; i < order.length - 1; i++) {
      final ai = order[i];
      final bi = order[i + 1];
      var a = working[ai];
      var b = working[bi];
      if (!a.hasPositiveDuration || !b.hasPositiveDuration) continue;
      final gap = b.startMs - a.endMs;
      if (gap < 0 || gap >= preset.minGapMs) continue;

      if (!a.isProtected) {
        final desired = b.startMs - preset.minGapMs;
        final minEnd =
            a.startMs + (preset.minDwellMs > 1 ? preset.minDwellMs : 1);
        if (desired >= minEnd && desired < a.endMs) {
          changes.add(
            CaptionAutoFixChange(
              cueId: a.id,
              field: 'endMs',
              before: a.endMs,
              after: desired,
              reason: 'shortGap',
            ),
          );
          working[ai] = a.copyWith(endMs: desired);
        } else if (minEnd < a.endMs) {
          changes.add(
            CaptionAutoFixChange(
              cueId: a.id,
              field: 'endMs',
              before: a.endMs,
              after: minEnd,
              reason: 'shortGap',
            ),
          );
          working[ai] = a.copyWith(endMs: minEnd);
        }
        continue;
      }

      skipped.add(a.id);
      if (!b.isProtected) {
        final desired = a.endMs + preset.minGapMs;
        final maxStart =
            b.endMs - (preset.minDwellMs > 1 ? preset.minDwellMs : 1);
        if (desired > b.startMs && desired <= maxStart) {
          changes.add(
            CaptionAutoFixChange(
              cueId: b.id,
              field: 'startMs',
              before: b.startMs,
              after: desired,
              reason: 'shortGap',
            ),
          );
          working[bi] = b.copyWith(startMs: desired);
        }
      } else {
        skipped.add(b.id);
      }
    }
  }

  void _fixOverlongLines(
    List<CaptionQaCue> working,
    CaptionQaPreset preset,
    List<CaptionAutoFixChange> changes,
    Set<String> skipped,
  ) {
    for (var i = 0; i < working.length; i++) {
      final cue = working[i];
      if (!_hasOverlongLine(cue, preset)) continue;
      if (cue.isProtected) {
        skipped.add(cue.id);
        continue;
      }
      final wrapped = _wrapCueText(cue.text, preset);
      if (wrapped == cue.text) continue;
      changes.add(
        CaptionAutoFixChange(
          cueId: cue.id,
          field: 'text',
          before: cue.text,
          after: wrapped,
          reason: 'lineWrap',
        ),
      );
      working[i] = cue.copyWith(text: wrapped);
    }
  }
}

List<int> _timelineOrder(List<CaptionQaCue> cues) {
  final order = [for (var i = 0; i < cues.length; i++) i];
  order.sort((i, j) {
    final a = cues[i], b = cues[j];
    final byStart = a.startMs.compareTo(b.startMs);
    if (byStart != 0) return byStart;
    final byEnd = a.endMs.compareTo(b.endMs);
    if (byEnd != 0) return byEnd;
    return i.compareTo(j);
  });
  return order;
}

List<String> _visualLines(String text) {
  if (text.isEmpty) return const [''];
  return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
}

double _lineWidth(String line, CaptionQaPreset preset) =>
    CaptionPostProcessor.equivalentWidth(line, preset.lineBreakPolicy);

double _readingWidth(String text, CaptionQaPreset preset) {
  final stripped = text.replaceAll(RegExp(r'[\r\n]'), '');
  return CaptionPostProcessor.equivalentWidth(stripped, preset.lineBreakPolicy);
}

bool _hasOverlongLine(CaptionQaCue cue, CaptionQaPreset preset) {
  for (final line in _visualLines(cue.text)) {
    if (_lineWidth(line, preset) > preset.maxLineWidth + 1e-12) return true;
  }
  return false;
}

String _wrapCueText(String text, CaptionQaPreset preset) {
  final lines = _visualLines(text);
  final out = <String>[];
  for (final line in lines) {
    if (_lineWidth(line, preset) > preset.maxLineWidth + 1e-12) {
      out.addAll(_wrapParagraph(line, preset));
    } else {
      out.add(line);
    }
  }
  return out.join('\n');
}

List<String> _wrapParagraph(String paragraph, CaptionQaPreset preset) {
  final tokens = _tokenize(paragraph, preset);
  if (tokens.isEmpty) return [''];
  final total = tokens.fold<double>(0, (sum, token) => sum + token.width);
  if (total <= preset.maxLineWidth + 1e-12) return [paragraph];
  if (preset.maxLines >= 2) {
    final balanced = _balancedTwoLineSplit(tokens, preset);
    if (balanced != null) return balanced;
  }
  return _greedyWrap(tokens, preset);
}

List<String>? _balancedTwoLineSplit(
  List<_QaToken> tokens,
  CaptionQaPreset preset,
) {
  var bestDiff = double.infinity;
  var bestScore = -1.0;
  int? bestK;
  for (var k = 0; k < tokens.length - 1; k++) {
    final left = tokens.sublist(0, k + 1);
    final right = tokens.sublist(k + 1);
    final leftText = _tokensToLine(left);
    final rightText = _tokensToLine(right);
    if (leftText.isEmpty || rightText.isEmpty) continue;
    final lw = _lineWidth(leftText, preset);
    final rw = _lineWidth(rightText, preset);
    if (lw > preset.maxLineWidth + 1e-12 || rw > preset.maxLineWidth + 1e-12) {
      continue;
    }
    final diff = (lw - rw).abs();
    var score = 0.0;
    if (tokens[k].breakPreferred) {
      score += 3;
    } else if (!tokens[k].isSpace) {
      score += 1;
    }
    if (diff < bestDiff - 1e-9 ||
        ((diff - bestDiff).abs() <= 1e-9 && score > bestScore)) {
      bestDiff = diff;
      bestScore = score;
      bestK = k;
    }
  }
  if (bestK == null) return null;
  return [
    _tokensToLine(tokens.sublist(0, bestK + 1)),
    _tokensToLine(tokens.sublist(bestK + 1)),
  ];
}

List<String> _greedyWrap(List<_QaToken> tokens, CaptionQaPreset preset) {
  final lines = <String>[];
  var current = <_QaToken>[];
  var width = 0.0;

  void flush() {
    final text = _tokensToLine(current);
    if (text.isNotEmpty || lines.isEmpty) lines.add(text);
    current = <_QaToken>[];
    width = 0.0;
  }

  for (final token in tokens) {
    if (current.isNotEmpty &&
        width + token.width > preset.maxLineWidth + 1e-12) {
      if (token.isSpace) {
        flush();
        continue;
      }
      flush();
    }
    if (current.isEmpty && token.isSpace) continue;
    current.add(token);
    width += token.width;
  }
  if (current.isNotEmpty) flush();
  return lines.isEmpty ? [''] : lines;
}

String _tokensToLine(List<_QaToken> tokens) {
  final raw = [for (final token in tokens) token.text].join();
  return raw.trim();
}

List<_QaToken> _tokenize(String text, CaptionQaPreset preset) {
  final tokens = <_QaToken>[];
  final buf = StringBuffer();
  var kind = -1;

  void flush({required bool breakPreferred}) {
    if (buf.isEmpty) return;
    final value = buf.toString();
    buf.clear();
    tokens.add(
      _QaToken(
        text: value,
        width: CaptionPostProcessor.equivalentWidth(
          value,
          preset.lineBreakPolicy,
        ),
        isSpace: value.trim().isEmpty,
        breakPreferred: breakPreferred,
      ),
    );
  }

  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    final punct = _isPunctuation(ch);
    if (punct && buf.isNotEmpty && kind != 0) {
      buf.write(ch);
      flush(breakPreferred: true);
      kind = -1;
      continue;
    }
    final k = (rune == 0x20 || rune == 0x09)
        ? 0
        : (_isLatinWordChar(rune) || _isLatinConnector(rune, kind))
        ? 1
        : 2;
    if (kind == k && (k == 0 || k == 1)) {
      buf.write(ch);
      continue;
    }
    flush(breakPreferred: false);
    if (k == 2) {
      buf.write(ch);
      flush(breakPreferred: false);
      kind = -1;
    } else {
      buf.write(ch);
      kind = k;
    }
  }
  flush(breakPreferred: false);
  return tokens;
}

bool _isPunctuation(String ch) =>
    CaptionLineBreakPolicy.strongPunctuation.contains(ch) ||
    CaptionLineBreakPolicy.weakPunctuation.contains(ch);

bool _isLatinWordChar(int rune) =>
    (rune >= 0x30 && rune <= 0x39) ||
    (rune >= 0x41 && rune <= 0x5A) ||
    (rune >= 0x61 && rune <= 0x7A) ||
    (rune >= 0xC0 && rune <= 0x24F) ||
    (rune >= 0x1E00 && rune <= 0x1EFF);

bool _isLatinConnector(int rune, int kind) =>
    kind == 1 && (rune == 0x27 || rune == 0x2019 || rune == 0x2D);

final class _QaToken {
  const _QaToken({
    required this.text,
    required this.width,
    required this.isSpace,
    required this.breakPreferred,
  });

  final String text;
  final double width;
  final bool isSpace, breakPreferred;
}

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

int _asInt(Object? value, {int defaultValue = 0}) {
  if (value == null) return defaultValue;
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw FormatException('expected an integer, got $value');
}

double _asDouble(Object? value, {required double defaultValue}) {
  if (value == null) return defaultValue;
  if (value is num) return value.toDouble();
  if (value is String && value.trim().isNotEmpty) {
    return double.parse(value.trim());
  }
  throw FormatException('expected a number, got $value');
}

num? _asNumOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value;
  if (value is String && value.trim().isNotEmpty) {
    return num.parse(value.trim());
  }
  throw FormatException('expected a number, got $value');
}

bool _asBool(Object? value, {bool defaultValue = false}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
  }
  throw FormatException('expected a boolean, got $value');
}

String _asString(Object? value, {String defaultValue = ''}) {
  if (value == null) return defaultValue;
  if (value is String) return value;
  return value.toString();
}

Set<String> _asStringSet(Object? value) => {
  for (final item in _asStringList(value)) item,
};

List<String> _asStringList(Object? value) {
  if (value == null) return const [];
  if (value is String) {
    return value.trim().isEmpty ? const [] : [value];
  }
  if (value is Iterable) {
    return [
      for (final item in value)
        if (item != null && item.toString().isNotEmpty) item.toString(),
    ];
  }
  throw FormatException('expected a string list, got $value');
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw FormatException('$field must be a list');
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw FormatException('$field entries must be objects, got $item'),
  ];
}
