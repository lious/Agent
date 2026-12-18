/// Pure-Dart SRT / WebVTT / ASS caption sidecar roundtrip fidelity and
/// non-integer frame timecode drift auditor.
///
/// Pure Dart, Web-safe: no native I/O, FFI, or Flutter dependencies.
/// Never burns subtitles into MP4 or preview frames; S4 compositor remains the
/// sole frame renderer. Never weakens [CaptionStore] or [AssFontLayoutPolicy]
/// fail-closed admission, and never claims arbitrary ASS lossless roundtrip.
library;

import 'studio_document.dart';

/// Exact per-cue comparison result across one export -> import roundtrip.
final class CaptionRoundtripCueDiff {
  const CaptionRoundtripCueDiff({
    required this.cueId,
    required this.textExact,
    required this.timingExact,
    required this.startDriftMs,
    required this.endDriftMs,
  });

  final String cueId;
  final bool textExact;
  final bool timingExact;
  final double startDriftMs;
  final double endDriftMs;

  Map<String, Object?> toJson() => <String, Object?>{
    'cueId': cueId,
    'textExact': textExact,
    'timingExact': timingExact,
    'startDriftMs': startDriftMs,
    'endDriftMs': endDriftMs,
  };
}

/// Immutable, non-throwing sidecar roundtrip fidelity audit report
/// (`studio.captionRoundtripAudit.v1`).
final class CaptionSidecarRoundtripAuditReport {
  const CaptionSidecarRoundtripAuditReport({
    required this.format,
    required this.ready,
    required this.blockingIssues,
    required this.sourceCueCount,
    required this.roundtrippedCueCount,
    required this.exactTextMatch,
    required this.exactTimingMatch,
    required this.lossless,
    required this.maxStartDriftMs,
    required this.maxEndDriftMs,
    required this.quantizedCueIds,
    required this.cueDiffs,
    required this.exportWarnings,
    required this.importWarnings,
    required this.warningDescriptions,
  });

  final CaptionFormat format;
  final bool ready;
  final List<CaptionSidecarPreflightIssue> blockingIssues;
  final int sourceCueCount;
  final int roundtrippedCueCount;
  final bool exactTextMatch;
  final bool exactTimingMatch;
  final bool lossless;
  final double maxStartDriftMs;
  final double maxEndDriftMs;
  final List<String> quantizedCueIds;
  final List<CaptionRoundtripCueDiff> cueDiffs;
  final Set<String> exportWarnings;
  final Set<String> importWarnings;
  final List<String> warningDescriptions;

  Map<String, Object?> toJson() {
    final sortedExportWarnings = exportWarnings.toList()..sort();
    final sortedImportWarnings = importWarnings.toList()..sort();
    return <String, Object?>{
      'schema': 'studio.captionRoundtripAudit.v1',
      'format': format.name,
      'ready': ready,
      'blockingIssues': [for (final i in blockingIssues) i.toJson()],
      'sourceCueCount': sourceCueCount,
      'roundtrippedCueCount': roundtrippedCueCount,
      'exactTextMatch': exactTextMatch,
      'exactTimingMatch': exactTimingMatch,
      'lossless': lossless,
      'maxStartDriftMs': maxStartDriftMs,
      'maxEndDriftMs': maxEndDriftMs,
      'quantizedCueIds': quantizedCueIds,
      'cueDiffs': [for (final d in cueDiffs) d.toJson()],
      'exportWarnings': sortedExportWarnings,
      'importWarnings': sortedImportWarnings,
      'warningDescriptions': warningDescriptions,
    };
  }
}

double _rationalDriftMs(Q source, Q roundtripped) {
  final diff = roundtripped - source;
  final absN = diff.n.abs();
  return (absN.toDouble() / diff.d.toDouble()) * 1000.0;
}

/// Audits a deterministic, non-destructive export -> import roundtrip of
/// [document]'s captions in [format].
///
/// Runs [preflightCaptionSidecarExport] first and passes through all
/// fail-closed blocking issues (`CAPTION_OVERLAP`,
/// `ASS_EXPORT_FONT_POLICY_REQUIRED`, `ASS_FONT_UNAVAILABLE`,
/// `ASS_FONT_COVERAGE_UNAVAILABLE`) with `ready: false` and `lossless: false`.
CaptionSidecarRoundtripAuditReport auditCaptionSidecarRoundtrip(
  ProjectDocument document,
  CaptionFormat format, {
  AssFontLayoutPolicy? fontPolicy,
  bool includeMotion = true,
}) {
  final docJson = document.toJson();
  final sourceCues = (docJson['captions'] as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList(growable: false);

  final preflight = preflightCaptionSidecarExport(
    document,
    format,
    fontPolicy: fontPolicy,
    includeMotion: includeMotion,
  );
  if (!preflight.exportReady) {
    final preflightWarnings = Set<String>.unmodifiable(preflight.warnings);
    return CaptionSidecarRoundtripAuditReport(
      format: format,
      ready: false,
      blockingIssues: List<CaptionSidecarPreflightIssue>.unmodifiable(
        preflight.blockingIssues,
      ),
      sourceCueCount: sourceCues.length,
      roundtrippedCueCount: 0,
      exactTextMatch: false,
      exactTimingMatch: false,
      lossless: false,
      maxStartDriftMs: 0.0,
      maxEndDriftMs: 0.0,
      quantizedCueIds: const <String>[],
      cueDiffs: const <CaptionRoundtripCueDiff>[],
      exportWarnings: preflightWarnings,
      importWarnings: const <String>{},
      warningDescriptions: List<String>.unmodifiable(
        describeCaptionSidecarWarnings(preflightWarnings),
      ),
    );
  }

  final exported = exportCaptionSidecar(
    document,
    format,
    fontPolicy: fontPolicy,
    includeMotion: includeMotion,
  );
  final imported = CaptionFormats.decode(
    exported.text,
    format,
    fontPolicy: fontPolicy,
  );

  final rtCues = imported.captions.cues;
  final countMatches = sourceCues.length == rtCues.length;
  final comparedCount = sourceCues.length < rtCues.length
      ? sourceCues.length
      : rtCues.length;

  var exactTextMatch = countMatches;
  var exactTimingMatch = countMatches;
  var maxStartDriftMs = 0.0;
  var maxEndDriftMs = 0.0;
  final quantizedCueIds = <String>[];
  final cueDiffs = <CaptionRoundtripCueDiff>[];

  for (var i = 0; i < comparedCount; i++) {
    final src = sourceCues[i];
    final rt = rtCues[i];
    final textExact = src.text == rt.text;
    final timingExact =
        src.range.start == rt.range.start && src.range.end == rt.range.end;
    final startDriftMs = timingExact
        ? 0.0
        : _rationalDriftMs(src.range.start, rt.range.start);
    final endDriftMs = timingExact
        ? 0.0
        : _rationalDriftMs(src.range.end, rt.range.end);

    if (!textExact) exactTextMatch = false;
    if (!timingExact) {
      exactTimingMatch = false;
      quantizedCueIds.add(src.id);
    }
    if (startDriftMs > maxStartDriftMs) maxStartDriftMs = startDriftMs;
    if (endDriftMs > maxEndDriftMs) maxEndDriftMs = endDriftMs;

    cueDiffs.add(
      CaptionRoundtripCueDiff(
        cueId: src.id,
        textExact: textExact,
        timingExact: timingExact,
        startDriftMs: startDriftMs,
        endDriftMs: endDriftMs,
      ),
    );
  }

  final exportWarnings = Set<String>.unmodifiable(exported.warnings);
  final importWarnings = Set<String>.unmodifiable(imported.warnings);
  final mergedDescriptions = <String>{
    ...describeCaptionSidecarWarnings(exportWarnings),
    ...describeCaptionImportWarnings(importWarnings),
  }.toList()
    ..sort();

  final lossless =
      countMatches &&
      exactTextMatch &&
      exactTimingMatch &&
      exportWarnings.isEmpty &&
      importWarnings.isEmpty;

  return CaptionSidecarRoundtripAuditReport(
    format: format,
    ready: true,
    blockingIssues: const <CaptionSidecarPreflightIssue>[],
    sourceCueCount: sourceCues.length,
    roundtrippedCueCount: rtCues.length,
    exactTextMatch: exactTextMatch,
    exactTimingMatch: exactTimingMatch,
    lossless: lossless,
    maxStartDriftMs: maxStartDriftMs,
    maxEndDriftMs: maxEndDriftMs,
    quantizedCueIds: List<String>.unmodifiable(quantizedCueIds),
    cueDiffs: List<CaptionRoundtripCueDiff>.unmodifiable(cueDiffs),
    exportWarnings: exportWarnings,
    importWarnings: importWarnings,
    warningDescriptions: List<String>.unmodifiable(mergedDescriptions),
  );
}
