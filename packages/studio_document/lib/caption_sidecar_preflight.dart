/// Pure-Dart pre-export preflight report and bilingual/RTL sidecar export
/// bridge for SRT / WebVTT / ASS sidecars.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero `package:flutter`.
/// Never burns subtitles into MP4 or preview frames; S4 compositor remains the
/// sole frame renderer. Never weakens [CaptionStore] fail-closed admission.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Warning prefix emitted when a [BilingualSubtitleTrack] is exported to a
/// sidecar format (`srt`, `vtt`, or `ass`) where dual-language stack layout
/// is flattened into line breaks rather than independent rendered boxes.
const String kBilingualStyleFlattenedPrefix =
    'BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:';

/// One structured issue produced by [preflightCaptionSidecarExport].
final class CaptionSidecarPreflightIssue {
  const CaptionSidecarPreflightIssue({
    required this.code,
    required this.blocking,
    required this.description,
    this.cueIds = const <String>[],
  });

  final String code;
  final bool blocking;
  final String description;
  final List<String> cueIds;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code,
    'blocking': blocking,
    'description': description,
    'cueIds': cueIds,
  };
}

/// Deterministic, non-mutating pre-export preflight report for SRT / VTT / ASS
/// sidecar export.
final class CaptionSidecarPreflightReport {
  const CaptionSidecarPreflightReport({
    required this.format,
    required this.includeMotion,
    required this.exportReady,
    required this.blockingIssues,
    required this.warnings,
    required this.warningDescriptions,
    required this.overlaps,
    required this.detectedScripts,
    required this.hasRtl,
    required this.hasEmoji,
    required this.hasMultiline,
    required this.hasNonIntegerTimecodes,
  });

  final CaptionFormat format;
  final bool includeMotion;
  final bool exportReady;
  final List<CaptionSidecarPreflightIssue> blockingIssues;
  final Set<String> warnings;
  final List<String> warningDescriptions;
  final List<CaptionOverlapDiagnostic> overlaps;
  final List<String> detectedScripts;
  final bool hasRtl;
  final bool hasEmoji;
  final bool hasMultiline;
  final bool hasNonIntegerTimecodes;

  Map<String, Object?> toJson() {
    final sortedWarnings = warnings.toList()..sort();
    return <String, Object?>{
      'format': format.name,
      'includeMotion': includeMotion,
      'exportReady': exportReady,
      'blockingIssues': [for (final i in blockingIssues) i.toJson()],
      'warnings': sortedWarnings,
      'warningDescriptions': warningDescriptions,
      'overlapCount': overlaps.length,
      'detectedScripts': detectedScripts,
      'hasRtl': hasRtl,
      'hasEmoji': hasEmoji,
      'hasMultiline': hasMultiline,
      'hasNonIntegerTimecodes': hasNonIntegerTimecodes,
    };
  }
}

bool _isNonIntegerMs(Q timeSeconds) {
  // Exact check: timeSeconds * 1000 is an integer iff (n * 1000) % d == 0.
  return (timeSeconds.n * BigInt.from(1000)) % timeSeconds.d != BigInt.zero;
}

/// Runs a non-mutating pre-export preflight check for [format] on [document]
/// (or on [candidateCues] when supplied) without throwing on overlap or ASS
/// font policy failures.
///
/// Separates blocking issues (`CAPTION_OVERLAP`,
/// `ASS_EXPORT_FONT_POLICY_REQUIRED`, `ASS_FONT_UNAVAILABLE`,
/// `ASS_FONT_COVERAGE_UNAVAILABLE`) from non-blocking degradation warnings,
/// and reports script/RTL/Emoji/multiline/non-integer-timecode inventory.
CaptionSidecarPreflightReport preflightCaptionSidecarExport(
  ProjectDocument document,
  CaptionFormat format, {
  AssFontLayoutPolicy? fontPolicy,
  bool includeMotion = true,
  Iterable<CaptionCue>? candidateCues,
}) {
  final docJson = document.toJson();
  final cues = candidateCues != null
      ? candidateCues.toList(growable: false)
      : (docJson['captions'] as List)
          .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
          .toList(growable: false);

  final scripts = <String>{};
  var hasMultiline = false;
  var hasNonIntegerTimecodes = false;
  for (final cue in cues) {
    scripts.addAll(assDeclaredScriptsIn(cue.text));
    if (cue.text.contains('\n')) {
      hasMultiline = true;
    }
    if (_isNonIntegerMs(cue.range.start) || _isNonIntegerMs(cue.range.end)) {
      hasNonIntegerTimecodes = true;
    }
  }
  final detectedScripts = scripts.toList()..sort();
  final hasRtl = scripts.contains('Arab') || scripts.contains('Hebr');
  final hasEmoji = scripts.contains('Zsye');

  final overlaps = diagnoseCaptionOverlaps(cues);
  final blockingIssues = <CaptionSidecarPreflightIssue>[];

  if (overlaps.isNotEmpty) {
    for (final ov in overlaps) {
      blockingIssues.add(
        CaptionSidecarPreflightIssue(
          code: 'CAPTION_OVERLAP',
          blocking: true,
          description:
              '字幕 ${ov.firstCueId} 与 ${ov.secondCueId} 存在时间重叠，CaptionStore 拒绝导轨准入（CAPTION_OVERLAP）',
          cueIds: <String>[ov.firstCueId, ov.secondCueId],
        ),
      );
    }
  }

  if (format == CaptionFormat.ass) {
    if (fontPolicy == null) {
      blockingIssues.add(
        const CaptionSidecarPreflightIssue(
          code: 'ASS_EXPORT_FONT_POLICY_REQUIRED',
          blocking: true,
          description: '导出 ASS 边车必须显式提供 AssFontLayoutPolicy（ASS_EXPORT_FONT_POLICY_REQUIRED）',
        ),
      );
    } else {
      try {
        fontPolicy.resolve(texts: [for (final c in cues) c.text]);
      } on StudioException catch (e) {
        blockingIssues.add(
          CaptionSidecarPreflightIssue(
            code: e.code,
            blocking: true,
            description: describeCaptionSidecarWarnings({e.code}).first,
          ),
        );
      }
    }
  }

  final warnings = <String>{};
  if (blockingIssues.isEmpty) {
    if (candidateCues == null) {
      final previewExport = exportCaptionSidecar(
        document,
        format,
        fontPolicy: fontPolicy,
        includeMotion: includeMotion,
      );
      warnings.addAll(previewExport.warnings);
    } else {
      final store = CaptionStore(cues);
      final base = format == CaptionFormat.ass
          ? CaptionFormats.export(store, CaptionFormat.ass, fontPolicy: fontPolicy)
          : CaptionFormats.export(store, format);
      warnings.addAll(base.warnings);
      if (format != CaptionFormat.ass && fontPolicy != null) {
        warnings.add('$kCaptionStyleFontDroppedForFormatPrefix${format.name}');
      }
    }
  }

  final warningDescriptions = describeCaptionSidecarWarnings(warnings);
  return CaptionSidecarPreflightReport(
    format: format,
    includeMotion: includeMotion,
    exportReady: blockingIssues.isEmpty,
    blockingIssues: List<CaptionSidecarPreflightIssue>.unmodifiable(
      blockingIssues,
    ),
    warnings: Set<String>.unmodifiable(warnings),
    warningDescriptions: warningDescriptions,
    overlaps: overlaps,
    detectedScripts: List<String>.unmodifiable(detectedScripts),
    hasRtl: hasRtl,
    hasEmoji: hasEmoji,
    hasMultiline: hasMultiline,
    hasNonIntegerTimecodes: hasNonIntegerTimecodes,
  );
}

/// Exports a [BilingualSubtitleTrack] to an SRT / WebVTT / ASS sidecar.
///
/// Combines primary and secondary lines according to [stack], optionally
/// wrapping mixed LTR/RTL runs with [BidiIsolates] when [isolateBidi] is
/// `true`, enforces [CaptionStore] fail-closed overlap validation, and emits
/// honest flattening warnings (`BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:<fmt>`).
CaptionExport exportBilingualCaptionSidecar(
  BilingualSubtitleTrack track,
  CaptionFormat format, {
  BilingualStack stack = BilingualStack.secondaryBelow,
  AssFontLayoutPolicy? fontPolicy,
  bool isolateBidi = true,
}) {
  final cues = <CaptionCue>[];
  for (final cue in track.cues) {
    final primary = isolateBidi ? cue.isolatedPrimaryText : cue.primaryText;
    final secondary =
        isolateBidi ? cue.isolatedSecondaryText : cue.secondaryText;
    final combined = switch (stack) {
      BilingualStack.secondaryBelow => '$primary\n$secondary',
      BilingualStack.primaryBelow => '$secondary\n$primary',
    };
    cues.add(
      CaptionCue(
        cue.id,
        TimeRange(
          Q.of(cue.startMs, 1000),
          Q.of(cue.endMs - cue.startMs, 1000),
        ),
        combined,
      ),
    );
  }

  final store = CaptionStore(cues);
  final base = format == CaptionFormat.ass
      ? CaptionFormats.export(store, CaptionFormat.ass, fontPolicy: fontPolicy)
      : CaptionFormats.export(store, format);

  final warnings = <String>{
    ...base.warnings,
    '$kBilingualStyleFlattenedPrefix${format.name}',
    if (format != CaptionFormat.ass && fontPolicy != null)
      '$kCaptionStyleFontDroppedForFormatPrefix${format.name}',
  };
  return CaptionExport(base.text, warnings);
}
