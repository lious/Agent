/// Multi-format sidecar export readiness & warning aggregation gate
/// (`studio.captionExportReadinessGate.v1`).
///
/// Pure Dart, Web-safe: zero platform I/O, FFI, or Flutter dependencies.
/// Reuses existing `crypto` and `json_canonicalizer` packages. Never burns
/// captions into MP4 or preview frames and never claims arbitrary ASS lossless
/// roundtrip.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'caption.dart';
import 'caption_fps_quantization_audit.dart';
import 'caption_overlap_conflict_audit.dart';
import 'caption_style_subset_audit.dart';

/// Per-format export readiness verdict.
enum CaptionExportFormatVerdict { ready, readyWithWarnings, blocked }

/// Aggregated per-format sidecar export readiness result.
final class CaptionExportFormatReadiness {
  CaptionExportFormatReadiness({
    required this.format,
    required this.verdict,
    required this.canExport,
    required this.styleReady,
    required this.quantizationReady,
    required this.overlapClean,
    required List<String> warnings,
    required List<String> blockingIssues,
  }) : warnings = List.unmodifiable(warnings),
       blockingIssues = List.unmodifiable(blockingIssues);

  final CaptionFormat format;
  final CaptionExportFormatVerdict verdict;
  final bool canExport;
  final bool styleReady;
  final bool quantizationReady;
  final bool overlapClean;
  final List<String> warnings;
  final List<String> blockingIssues;

  Map<String, Object?> toJson() => {
    'format': format.name,
    'verdict': verdict.name,
    'canExport': canExport,
    'styleReady': styleReady,
    'quantizationReady': quantizationReady,
    'overlapClean': overlapClean,
    'warnings': warnings,
    'blockingIssues': blockingIssues,
  };
}

/// Deterministic multi-format sidecar export readiness gate report.
final class CaptionExportReadinessGateReport {
  CaptionExportReadinessGateReport({
    required this.label,
    required List<CaptionExportFormatReadiness> formats,
    required List<CaptionFormat> readyFormats,
    required List<CaptionFormat> warningFormats,
    required List<CaptionFormat> blockedFormats,
    required this.allRequestedFormatsExportable,
    required this.readinessSha256,
  }) : formats = List.unmodifiable(formats),
       readyFormats = List.unmodifiable(readyFormats),
       warningFormats = List.unmodifiable(warningFormats),
       blockedFormats = List.unmodifiable(blockedFormats);

  static const String schemaVersion = 'studio.captionExportReadinessGate.v1';

  String get schema => schemaVersion;
  final String label;
  final List<CaptionExportFormatReadiness> formats;
  final List<CaptionFormat> readyFormats;
  final List<CaptionFormat> warningFormats;
  final List<CaptionFormat> blockedFormats;
  final bool allRequestedFormatsExportable;
  final String readinessSha256;

  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get asrNeverOverwritesManual => true;
  bool get verifiedOnLinuxOnly => true;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'label': label,
    'formats': [for (final f in formats) f.toJson()],
    'readyFormats': [for (final f in readyFormats) f.name],
    'warningFormats': [for (final f in warningFormats) f.name],
    'blockedFormats': [for (final f in blockedFormats) f.name],
    'allRequestedFormatsExportable': allRequestedFormatsExportable,
    'readinessSha256': readinessSha256,
    'neverBurnsInCaptions': neverBurnsInCaptions,
    'arbitraryAssLosslessClaimed': arbitraryAssLosslessClaimed,
    'asrNeverOverwritesManual': asrNeverOverwritesManual,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
  };
}

/// Evaluates per-format SRT / WebVTT / ASS sidecar export readiness by
/// aggregating style subset, non-integer fps quantization, and optional
/// overlap/manual-collision audit reports without cross-format contamination.
CaptionExportReadinessGateReport evaluateCaptionExportReadinessGate({
  required String label,
  required CaptionStyleSubsetAuditReport styleAudit,
  required CaptionFpsQuantizationAuditReport fpsAudit,
  CaptionOverlapConflictAuditReport? overlapAudit,
  bool blockOnOverlapConflicts = true,
}) {
  final trimmedLabel = label.trim();
  if (trimmedLabel.isEmpty) {
    throw ArgumentError.value(label, 'label', 'must not be blank');
  }
  if (!styleAudit.neverBurnsInCaptions ||
      styleAudit.arbitraryAssLosslessClaimed ||
      !fpsAudit.neverBurnsInCaptions ||
      fpsAudit.arbitraryAssLosslessClaimed) {
    throw ArgumentError('input audit report violated honesty invariants');
  }
  if (overlapAudit != null &&
      (!overlapAudit.neverBurnsInCaptions ||
          !overlapAudit.asrNeverOverwritesManual)) {
    throw ArgumentError('overlapAudit violated honesty invariants');
  }

  final styleByFormat = <CaptionFormat, CaptionFormatSubsetAudit>{
    for (final f in styleAudit.formats) f.format: f,
  };
  final fpsByFormat = <CaptionFormat, CaptionFormatQuantizationAudit>{
    for (final f in fpsAudit.formats) f.format: f,
  };

  if (styleByFormat.isEmpty ||
      styleByFormat.length != fpsByFormat.length ||
      !styleByFormat.keys.every(fpsByFormat.containsKey)) {
    throw ArgumentError(
      'styleAudit and fpsAudit must cover the exact same non-empty CaptionFormat set',
    );
  }

  final orderedFormats = styleByFormat.keys.toList()
    ..sort((a, b) => a.index.compareTo(b.index));

  final overlapIssueCodes = <String>[];
  if (overlapAudit != null && overlapAudit.conflicts.isNotEmpty) {
    for (final conflict in overlapAudit.conflicts) {
      overlapIssueCodes.add(
        'CAPTION_OVERLAP_${conflict.kind.name.toUpperCase()}:${conflict.incomingCueId}->${conflict.conflictingCueId ?? 'none'}',
      );
    }
    overlapIssueCodes.sort();
  }
  final overlapClean = overlapIssueCodes.isEmpty;

  final formatResults = <CaptionExportFormatReadiness>[];
  final readyFormats = <CaptionFormat>[];
  final warningFormats = <CaptionFormat>[];
  final blockedFormats = <CaptionFormat>[];

  for (final format in orderedFormats) {
    final style = styleByFormat[format]!;
    final fps = fpsByFormat[format]!;

    final warnings = <String>{...style.warningCodes};
    final blocking = <String>{...style.blockingIssues, ...fps.blockingIssues};

    if (!overlapClean) {
      if (blockOnOverlapConflicts) {
        blocking.addAll(overlapIssueCodes);
      } else {
        warnings.addAll(overlapIssueCodes);
      }
    }

    final sortedWarnings = warnings.toList()..sort();
    final sortedBlocking = blocking.toList()..sort();

    final canExport = sortedBlocking.isEmpty;
    final verdict = !canExport
        ? CaptionExportFormatVerdict.blocked
        : sortedWarnings.isNotEmpty
        ? CaptionExportFormatVerdict.readyWithWarnings
        : CaptionExportFormatVerdict.ready;

    switch (verdict) {
      case CaptionExportFormatVerdict.ready:
        readyFormats.add(format);
      case CaptionExportFormatVerdict.readyWithWarnings:
        warningFormats.add(format);
      case CaptionExportFormatVerdict.blocked:
        blockedFormats.add(format);
    }

    formatResults.add(
      CaptionExportFormatReadiness(
        format: format,
        verdict: verdict,
        canExport: canExport,
        styleReady: style.ready,
        quantizationReady: fps.ready,
        overlapClean: overlapClean,
        warnings: sortedWarnings,
        blockingIssues: sortedBlocking,
      ),
    );
  }

  final allExportable = blockedFormats.isEmpty;
  final canonicalPayload = canonicalize({
    'schema': CaptionExportReadinessGateReport.schemaVersion,
    'label': trimmedLabel,
    'formats': [for (final f in formatResults) f.toJson()],
    'allRequestedFormatsExportable': allExportable,
    'neverBurnsInCaptions': true,
    'arbitraryAssLosslessClaimed': false,
    'asrNeverOverwritesManual': true,
    'verifiedOnLinuxOnly': true,
  });
  final digest = sha256.convert(utf8.encode(canonicalPayload)).toString();

  return CaptionExportReadinessGateReport(
    label: trimmedLabel,
    formats: formatResults,
    readyFormats: readyFormats,
    warningFormats: warningFormats,
    blockedFormats: blockedFormats,
    allRequestedFormatsExportable: allExportable,
    readinessSha256: digest,
  );
}
