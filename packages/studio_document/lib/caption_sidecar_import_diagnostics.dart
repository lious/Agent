/// Pure-Dart pre-import inspection, exact rational [Q] overlap and manual-edit
/// / locked-track conflict diagnostics, and deterministic Chinese warning
/// descriptions for SRT / WebVTT / ASS sidecar imports.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero `package:flutter`.
/// Never burns subtitles into MP4 or preview frames; S4 compositor remains the
/// sole frame renderer. Never weakens [CaptionStore] fail-closed admission or
/// mutates the target [ProjectDocument].
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Describes all [CaptionFormats.decode] warning codes (plus shared font/layout
/// fallback warnings) as deterministic Chinese user-facing messages.
List<String> describeCaptionImportWarnings(Set<String> warnings) {
  final sorted = warnings.toList()..sort();
  return [for (final code in sorted) _describeSingleImportWarning(code)];
}

String _describeSingleImportWarning(String code) {
  switch (code) {
    case 'SUBTITLE_MARKUP_DROPPED':
      return '导入的 SRT/WebVTT 字幕包含内联富文本标签（如 <b>/<i>），已按纯文本子集剥离。';
    case 'ASS_OVERRIDE_DROPPED':
      return '导入的 ASS 字幕包含内联覆盖标签（{...}），当前受支持子集已剥离，不保证任意 ASS 效果无损往返。';
    case 'ASS_STYLE_FORMAT_DROPPED':
      return '导入的 ASS 样式表头（Format）格式异常或不完整，已忽略该样式定义。';
    case 'ASS_STYLE_FIELDS_DROPPED':
      return '导入的 ASS 样式包含当前子集未渲染的静态字段（如颜色/描边/阴影/缩放/对齐），已降级丢弃。';
    case 'ASS_STYLE_FONT_NOT_RENDERED':
      return '导入的 ASS 样式字体不会在当前预览/导出中自动烧录或嵌入，仅记录策略校验结果。';
    case 'ASS_EVENT_DROPPED':
      return '导入的 ASS 事件区包含非 Dialogue 行（如 Comment）或无效事件，已跳过未导入。';
    case 'ASS_EVENT_STYLE_DROPPED':
      return '导入的 ASS 对白引用了自定义样式名，当前子集不保留逐条样式名，已降级为默认样式。';
    case 'WEBVTT_METADATA_DROPPED':
      return '导入的 WebVTT 包含头部元数据、NOTE 注释或 STYLE/REGION 块，已按纯文本子集丢弃。';
    case 'WEBVTT_CUE_SETTINGS_DROPPED':
      return '导入的 WebVTT 条目包含位置/对齐设置（cue settings），当前子集已降级丢弃。';
  }
  const unresolvedPrefix = 'ASS_STYLE_FONT_UNRESOLVED:';
  if (code.startsWith(unresolvedPrefix)) {
    final family = code.substring(unresolvedPrefix.length);
    return '导入的 ASS 样式声明了字体「$family」，但未提供字体策略，无法确认本机可用性与版式一致性。';
  }
  return describeCaptionSidecarWarnings(<String>{code}).single;
}

/// One conflict where an imported cue strictly overlaps an existing project cue
/// protected by manual edit locks (`manualFields`) or a locked caption track.
final class CaptionImportManualConflict {
  const CaptionImportManualConflict({
    required this.importedCueIndex,
    required this.existingCueId,
    required this.manualFields,
    required this.trackLocked,
    required this.overlapStart,
    required this.overlapEnd,
  });

  final int importedCueIndex;
  final String existingCueId;
  final List<String> manualFields;
  final bool trackLocked;
  final Q overlapStart;
  final Q overlapEnd;

  Map<String, Object?> toJson() => <String, Object?>{
    'importedCueIndex': importedCueIndex,
    'existingCueId': existingCueId,
    'manualFields': manualFields,
    'trackLocked': trackLocked,
    'overlapStart': overlapStart.toJson(),
    'overlapEnd': overlapEnd.toJson(),
  };
}

/// Deterministic, non-mutating pre-import inspection report for SRT / WebVTT /
/// ASS sidecar text.
final class CaptionSidecarImportReport {
  const CaptionSidecarImportReport({
    required this.format,
    required this.cues,
    required this.importReady,
    required this.internalOverlaps,
    required this.documentOverlaps,
    required this.manualConflicts,
    required this.warnings,
    required this.warningDescriptions,
    required this.detectedScripts,
    required this.hasRtl,
    required this.hasEmoji,
    required this.hasMultiline,
    required this.hasNonIntegerTimecodes,
  });

  final CaptionFormat format;
  final List<CaptionCue> cues;
  final bool importReady;
  final List<CaptionOverlapDiagnostic> internalOverlaps;
  final List<CaptionOverlapDiagnostic> documentOverlaps;
  final List<CaptionImportManualConflict> manualConflicts;
  final Set<String> warnings;
  final List<String> warningDescriptions;
  final List<String> detectedScripts;
  final bool hasRtl;
  final bool hasEmoji;
  final bool hasMultiline;
  final bool hasNonIntegerTimecodes;

  Map<String, Object?> toJson() {
    final sortedWarnings = warnings.toList()..sort();
    return <String, Object?>{
      'format': format.name,
      'cueCount': cues.length,
      'importReady': importReady,
      'internalOverlapCount': internalOverlaps.length,
      'documentOverlapCount': documentOverlaps.length,
      'manualConflicts': [for (final c in manualConflicts) c.toJson()],
      'warnings': sortedWarnings,
      'warningDescriptions': warningDescriptions,
      'detectedScripts': detectedScripts,
      'hasRtl': hasRtl,
      'hasEmoji': hasEmoji,
      'hasMultiline': hasMultiline,
      'hasNonIntegerTimecodes': hasNonIntegerTimecodes,
    };
  }
}

bool _isNonIntegerSecondOrMs(Q timeSeconds) {
  return (timeSeconds.n * BigInt.from(1000)) % timeSeconds.d != BigInt.zero ||
      timeSeconds.n % timeSeconds.d != BigInt.zero;
}

Q _parseSrtVttTimestamp(String raw) {
  final m = RegExp(r'^(?:(\d+):)?(\d{2}):(\d{2})[.,](\d{3})$').firstMatch(raw);
  if (m == null) throw const StudioException('SUBTITLE_PARSE_FAILED');
  final h = int.parse(m[1] ?? '0');
  final min = int.parse(m[2]!);
  final sec = int.parse(m[3]!);
  final ms = int.parse(m[4]!);
  final totalMs = ((h * 60 + min) * 60 + sec) * 1000 + ms;
  return Q(BigInt.from(totalMs), BigInt.from(1000));
}

Q _parseAssTimestamp(String raw) {
  final m = RegExp(r'^(\d+):(\d{2}):(\d{2})\.(\d{2})$').firstMatch(raw);
  if (m == null) throw const StudioException('SUBTITLE_PARSE_FAILED');
  final h = int.parse(m[1]!);
  final min = int.parse(m[2]!);
  final sec = int.parse(m[3]!);
  final cs = int.parse(m[4]!);
  final totalCs = ((h * 60 + min) * 60 + sec) * 100 + cs;
  return Q(BigInt.from(totalCs), BigInt.from(100));
}

/// Best-effort non-throwing raw cue extractor used solely when
/// [CaptionFormats.decode] rejects an input with `CAPTION_OVERLAP`, so callers
/// still receive exact rational [Q] [CaptionOverlapDiagnostic] entries without
/// weakening [CaptionStore] fail-closed admission.
List<CaptionCue> _extractRawCuesForOverlapDiagnosis(
  String input,
  CaptionFormat format,
) {
  final normalized = input
      .replaceFirst(RegExp('^\ufeff'), '')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  final out = <CaptionCue>[];
  if (format == CaptionFormat.ass) {
    var inEvents = false;
    for (final line in normalized.split('\n')) {
      final t = line.trim();
      if (t.startsWith('[') && t.endsWith(']')) {
        inEvents = t.toLowerCase() == '[events]';
        continue;
      }
      if (!inEvents || !t.startsWith('Dialogue:')) continue;
      final fields = t.substring('Dialogue:'.length).trim().split(',');
      if (fields.length < 10) continue;
      final start = _parseAssTimestamp(fields[1].trim());
      final end = _parseAssTimestamp(fields[2].trim());
      if (end <= start) continue;
      final rawText = fields.sublist(9).join(',').replaceAll(r'\N', '\n');
      out.add(CaptionCue('cap_${out.length + 1}', TimeRange(start, end - start), rawText));
    }
    return out;
  }

  final tsRe = RegExp(
    r'^((?:\d+:)?\d{2}:\d{2}[.,]\d{3})\s+-->\s+((?:\d+:)?\d{2}:\d{2}[.,]\d{3})',
  );
  for (final block in normalized.split(RegExp(r'\n[ \t]*\n+'))) {
    final lines = block.split('\n');
    final timeLine = lines.indexWhere(tsRe.hasMatch);
    if (timeLine < 0) continue;
    final m = tsRe.firstMatch(lines[timeLine].trim())!;
    final start = _parseSrtVttTimestamp(m[1]!);
    final end = _parseSrtVttTimestamp(m[2]!);
    if (end <= start) continue;
    final rawText = lines.skip(timeLine + 1).join('\n');
    out.add(CaptionCue('cap_${out.length + 1}', TimeRange(start, end - start), rawText));
  }
  return out;
}

/// Non-destructively inspects an external SRT / WebVTT / ASS sidecar [text]
/// before committing it to a project.
///
/// - Parses via [CaptionFormats.decode] without mutating [targetDocument] or
///   weakening [CaptionStore] fail-closed `CAPTION_OVERLAP` admission.
/// - Diagnoses internal overlaps within the imported file (`internalOverlaps`).
/// - When [targetDocument] is provided, checks strict rational [Q] overlaps
///   against existing cues (optionally scoped to [targetTrackId]) and records
///   [CaptionImportManualConflict] whenever an imported cue collides with an
///   existing cue that has non-empty [CaptionCue.manualFields] or resides on a
///   locked caption track (`kind == 'caption' && locked == true`).
CaptionSidecarImportReport inspectCaptionSidecarImport(
  String text,
  CaptionFormat format, {
  AssFontLayoutPolicy? fontPolicy,
  ProjectDocument? targetDocument,
  String? targetTrackId,
}) {
  List<CaptionCue> cues;
  Set<String> warnings;
  try {
    final imported = CaptionFormats.decode(text, format, fontPolicy: fontPolicy);
    cues = List<CaptionCue>.unmodifiable(imported.captions.cues);
    warnings = imported.warnings;
  } on StudioException catch (e) {
    if (e.code != 'CAPTION_OVERLAP') rethrow;
    cues = List<CaptionCue>.unmodifiable(
      _extractRawCuesForOverlapDiagnosis(text, format),
    );
    warnings = const <String>{};
  }

  final internalOverlaps = List<CaptionOverlapDiagnostic>.unmodifiable(
    diagnoseCaptionOverlaps(cues),
  );

  final documentOverlaps = <CaptionOverlapDiagnostic>[];
  final manualConflicts = <CaptionImportManualConflict>[];

  if (targetDocument != null) {
    final docJson = targetDocument.toJson();
    final lockedTrackIds = <String>{
      for (final seq in ((docJson['sequences'] as List?) ?? const <dynamic>[]))
        for (final rawTrack in (((seq as Map)['tracks'] as List?) ?? const <dynamic>[]))
        if ((rawTrack as Map)['kind'] == 'caption' && rawTrack['locked'] == true)
          rawTrack['id'] as String,
    };
    final existingEntries = <({CaptionCue cue, String? trackId})>[];
    for (final raw in (docJson['captions'] as List)) {
      final map = raw as Map<String, dynamic>;
      final trackId = map['trackId'] as String?;
      if (targetTrackId != null && trackId != targetTrackId) continue;
      existingEntries.add((
        cue: CaptionCue.fromProjectJson(map),
        trackId: trackId,
      ));
    }

    for (var i = 0; i < cues.length; i++) {
      final imp = cues[i];
      for (final existing in existingEntries) {
        final ex = existing.cue;
        final overlapStart =
            imp.range.start >= ex.range.start ? imp.range.start : ex.range.start;
        final overlapEnd =
            imp.range.end <= ex.range.end ? imp.range.end : ex.range.end;
        if (overlapStart < overlapEnd) {
          documentOverlaps.add(
            CaptionOverlapDiagnostic(
              firstCueId: imp.id,
              secondCueId: ex.id,
              overlapRange: TimeRange(overlapStart, overlapEnd - overlapStart),
            ),
          );
          final isTrackLocked =
              existing.trackId != null && lockedTrackIds.contains(existing.trackId);
          if (ex.manualFields.isNotEmpty || isTrackLocked) {
            final sortedManualFields = ex.manualFields.toList()..sort();
            manualConflicts.add(
              CaptionImportManualConflict(
                importedCueIndex: i,
                existingCueId: ex.id,
                manualFields: List<String>.unmodifiable(sortedManualFields),
                trackLocked: isTrackLocked,
                overlapStart: overlapStart,
                overlapEnd: overlapEnd,
              ),
            );
          }
        }
      }
    }
  }

  final scripts = <String>{};
  var hasMultiline = false;
  var hasNonIntegerTimecodes = false;
  for (final cue in cues) {
    scripts.addAll(assDeclaredScriptsIn(cue.text));
    if (cue.text.contains('\n')) hasMultiline = true;
    if (_isNonIntegerSecondOrMs(cue.range.start) ||
        _isNonIntegerSecondOrMs(cue.range.end)) {
      hasNonIntegerTimecodes = true;
    }
  }
  final detectedScripts = List<String>.unmodifiable(scripts.toList()..sort());
  final hasRtl = scripts.contains('Arab') || scripts.contains('Hebr');
  final hasEmoji = scripts.contains('Zsye');

  final warningDescriptions = List<String>.unmodifiable(
    describeCaptionImportWarnings(warnings),
  );
  final importReady =
      internalOverlaps.isEmpty &&
      documentOverlaps.isEmpty &&
      manualConflicts.isEmpty;

  return CaptionSidecarImportReport(
    format: format,
    cues: cues,
    importReady: importReady,
    internalOverlaps: internalOverlaps,
    documentOverlaps: List<CaptionOverlapDiagnostic>.unmodifiable(documentOverlaps),
    manualConflicts: List<CaptionImportManualConflict>.unmodifiable(manualConflicts),
    warnings: warnings,
    warningDescriptions: warningDescriptions,
    detectedScripts: detectedScripts,
    hasRtl: hasRtl,
    hasEmoji: hasEmoji,
    hasMultiline: hasMultiline,
    hasNonIntegerTimecodes: hasNonIntegerTimecodes,
  );
}
