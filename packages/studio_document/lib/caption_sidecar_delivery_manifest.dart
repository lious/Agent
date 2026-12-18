import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'caption_asr_field_merge_planner.dart';
import 'caption_bilingual_sidecar_audit.dart';
import 'caption_export_readiness_gate.dart';
import 'caption.dart';

/// Per-format delivery verdict produced by [buildCaptionSidecarDeliveryManifest].
enum CaptionSidecarDeliveryVerdict { ready, readyWithWarnings, blocked }

/// Read-only delivery decision for a single sidecar format (SRT, WebVTT, or ASS).
final class CaptionSidecarDeliveryEntry {
  CaptionSidecarDeliveryEntry({
    required this.format,
    required this.verdict,
    required List<String> warningCodes,
    required List<String> blockingIssues,
    required this.bilingualAudited,
    required this.hasRtl,
    required this.hasEmoji,
    required this.fallbackFontUsed,
    required this.asrProtectionApplied,
    required this.protectedManualFieldCount,
  }) : warningCodes = List.unmodifiable(warningCodes),
       blockingIssues = List.unmodifiable(blockingIssues);

  final CaptionFormat format;
  final CaptionSidecarDeliveryVerdict verdict;
  final List<String> warningCodes;
  final List<String> blockingIssues;
  final bool bilingualAudited;
  final bool hasRtl;
  final bool hasEmoji;
  final bool fallbackFontUsed;
  final bool asrProtectionApplied;
  final int protectedManualFieldCount;

  bool get deliverable => verdict != CaptionSidecarDeliveryVerdict.blocked;

  Map<String, Object?> toJson() => {
    'format': format.name,
    'verdict': verdict.name,
    'deliverable': deliverable,
    'warningCodes': warningCodes,
    'blockingIssues': blockingIssues,
    'bilingualAudited': bilingualAudited,
    'hasRtl': hasRtl,
    'hasEmoji': hasEmoji,
    'fallbackFontUsed': fallbackFontUsed,
    'asrProtectionApplied': asrProtectionApplied,
    'protectedManualFieldCount': protectedManualFieldCount,
  };
}

/// Deterministic, read-only multi-format sidecar delivery manifest combining
/// Batch 14 readiness gate, optional Batch 12 bilingual audits, and optional
/// Batch 13 ASR manual-protection plan.
///
/// Pure Dart Web-safe; never mutates [CaptionStore] and never burns captions
/// into MP4 or preview frames.
final class CaptionSidecarDeliveryManifest {
  CaptionSidecarDeliveryManifest({
    required this.deliveryLabel,
    required this.sourceReadinessSha256,
    required List<CaptionSidecarDeliveryEntry> entries,
    required this.manifestSha256,
  }) : entries = List.unmodifiable(entries);

  static const String schemaVersion = 'studio.captionSidecarDeliveryManifest.v1';

  String get schema => schemaVersion;
  final String deliveryLabel;
  final String sourceReadinessSha256;
  final List<CaptionSidecarDeliveryEntry> entries;

  /// Deterministic 64-hex SHA-256 over canonical manifest payload when at least
  /// one format is deliverable; `null` when every format is blocked.
  final String? manifestSha256;

  List<CaptionFormat> get deliverableFormats => List.unmodifiable(
    entries.where((e) => e.deliverable).map((e) => e.format),
  );

  List<CaptionFormat> get blockedFormats => List.unmodifiable(
    entries.where((e) => !e.deliverable).map((e) => e.format),
  );

  bool get allRequestedDeliverable =>
      entries.isNotEmpty && blockedFormats.isEmpty;

  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get asrNeverOverwritesManual => true;
  bool get verifiedOnLinuxOnly => true;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'deliveryLabel': deliveryLabel,
    'sourceReadinessSha256': sourceReadinessSha256,
    'allRequestedDeliverable': allRequestedDeliverable,
    'deliverableFormats': [for (final f in deliverableFormats) f.name],
    'blockedFormats': [for (final f in blockedFormats) f.name],
    'entries': [for (final e in entries) e.toJson()],
    'manifestSha256': manifestSha256,
    'neverBurnsInCaptions': neverBurnsInCaptions,
    'arbitraryAssLosslessClaimed': arbitraryAssLosslessClaimed,
    'asrNeverOverwritesManual': asrNeverOverwritesManual,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
  };
}

final RegExp _sha256HexPattern = RegExp(r'^[0-9a-f]{64}$');

const List<CaptionFormat> _canonicalFormatOrder = [
  CaptionFormat.srt,
  CaptionFormat.vtt,
  CaptionFormat.ass,
];

/// Builds a deterministic [CaptionSidecarDeliveryManifest] isolating per-format
/// bilingual/script/font blockers while enforcing global ASR manual-protection
/// blocking when [asrMergePlan] is not ready.
CaptionSidecarDeliveryManifest buildCaptionSidecarDeliveryManifest({
  required String deliveryLabel,
  required CaptionExportReadinessGateReport readinessGate,
  List<BilingualCaptionSidecarAuditReport> bilingualAudits = const [],
  CaptionAsrFieldMergePlan? asrMergePlan,
}) {
  final normalizedLabel = deliveryLabel.trim();
  if (normalizedLabel.isEmpty) {
    throw ArgumentError.value(
      deliveryLabel,
      'deliveryLabel',
      'Delivery label must not be blank.',
    );
  }
  if (readinessGate.formats.isEmpty) {
    throw ArgumentError.value(
      readinessGate,
      'readinessGate',
      'Readiness gate must contain at least one format.',
    );
  }
  if (!_sha256HexPattern.hasMatch(readinessGate.readinessSha256)) {
    throw ArgumentError.value(
      readinessGate.readinessSha256,
      'readinessGate.readinessSha256',
      'Source readinessSha256 must be a 64-character lowercase hex string.',
    );
  }

  final gateByFormat = <CaptionFormat, CaptionExportFormatReadiness>{};
  for (final item in readinessGate.formats) {
    if (gateByFormat.containsKey(item.format)) {
      throw ArgumentError.value(
        readinessGate,
        'readinessGate',
        'Duplicate format ${item.format.name} in readinessGate.',
      );
    }
    gateByFormat[item.format] = item;
  }

  final bilingualByFormat = <CaptionFormat, BilingualCaptionSidecarAuditReport>{};
  for (final audit in bilingualAudits) {
    if (bilingualByFormat.containsKey(audit.format)) {
      throw ArgumentError.value(
        bilingualAudits,
        'bilingualAudits',
        'Duplicate bilingual audit for format ${audit.format.name}.',
      );
    }
    if (!gateByFormat.containsKey(audit.format)) {
      throw ArgumentError.value(
        bilingualAudits,
        'bilingualAudits',
        'Bilingual audit format ${audit.format.name} is not declared in readinessGate.',
      );
    }
    bilingualByFormat[audit.format] = audit;
  }

  final asrHasBlock =
      asrMergePlan != null &&
      (!asrMergePlan.ready || asrMergePlan.blockingIssues.isNotEmpty);
  final protectedManualFieldCount =
      asrMergePlan?.protectedManualFieldCount ?? 0;

  final entries = <CaptionSidecarDeliveryEntry>[];
  for (final format in _canonicalFormatOrder) {
    final gateItem = gateByFormat[format];
    if (gateItem == null) {
      continue;
    }
    final bilingual = bilingualByFormat[format];

    final warnings = <String>{...gateItem.warnings};
    final blockers = <String>{...gateItem.blockingIssues};

    if (bilingual != null) {
      warnings.addAll(bilingual.exportWarnings);
      warnings.addAll(bilingual.importWarnings);
      if (bilingual.fallbackFontUsed) {
        warnings.add('BILINGUAL_FALLBACK_FONT_USED');
      }
      if (!bilingual.ready) {
        blockers.add('BILINGUAL_AUDIT_NOT_READY');
      }
      for (final issue in bilingual.blockingIssues) {
        blockers.add(issue.code);
      }
      if (bilingual.missingScripts.isNotEmpty) {
        blockers.add(
          'BILINGUAL_MISSING_SCRIPTS:${([...bilingual.missingScripts]..sort()).join(',')}',
        );
      }
    }

    if (asrHasBlock) {
      blockers.add('ASR_MERGE_BLOCKING_ISSUES');
      blockers.addAll(asrMergePlan.blockingIssues);
    }

    final sortedWarnings = warnings.toList()..sort();
    final sortedBlockers = blockers.toList()..sort();

    final CaptionSidecarDeliveryVerdict verdict;
    if (sortedBlockers.isNotEmpty) {
      verdict = CaptionSidecarDeliveryVerdict.blocked;
    } else if (sortedWarnings.isNotEmpty) {
      verdict = CaptionSidecarDeliveryVerdict.readyWithWarnings;
    } else {
      verdict = CaptionSidecarDeliveryVerdict.ready;
    }

    entries.add(
      CaptionSidecarDeliveryEntry(
        format: format,
        verdict: verdict,
        warningCodes: sortedWarnings,
        blockingIssues: sortedBlockers,
        bilingualAudited: bilingual != null,
        hasRtl: bilingual?.hasRtl ?? false,
        hasEmoji: bilingual?.hasEmoji ?? false,
        fallbackFontUsed: bilingual?.fallbackFontUsed ?? false,
        asrProtectionApplied: asrMergePlan != null,
        protectedManualFieldCount: protectedManualFieldCount,
      ),
    );
  }

  final hasAnyDeliverable = entries.any((e) => e.deliverable);
  String? manifestSha256;
  if (hasAnyDeliverable) {
    final canonicalPayload = canonicalize({
      'schema': CaptionSidecarDeliveryManifest.schemaVersion,
      'deliveryLabel': normalizedLabel,
      'sourceReadinessSha256': readinessGate.readinessSha256,
      'entries': [for (final e in entries) e.toJson()],
      'neverBurnsInCaptions': true,
      'arbitraryAssLosslessClaimed': false,
      'asrNeverOverwritesManual': true,
      'verifiedOnLinuxOnly': true,
    });
    manifestSha256 = sha256.convert(utf8.encode(canonicalPayload)).toString();
  }

  return CaptionSidecarDeliveryManifest(
    deliveryLabel: normalizedLabel,
    sourceReadinessSha256: readinessGate.readinessSha256,
    entries: entries,
    manifestSha256: manifestSha256,
  );
}
