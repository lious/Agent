/// Pure-Dart safe SRT / WebVTT / ASS sidecar import merge planner.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero `package:flutter`.
/// Never burns subtitles into MP4 or preview frames; S4 compositor remains the
/// sole frame renderer. Never weakens [CaptionStore] fail-closed admission or
/// silently overwrites manually edited cues or locked caption tracks.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Warning prefix emitted when one or more imported cues are skipped due to
/// overlapping existing protected cues in `replaceUnlocked` or
/// `appendNonOverlapping` mode.
const String kCaptionImportConflictingCuesSkippedPrefix =
    'CAPTION_IMPORT_CONFLICTING_CUES_SKIPPED:';

/// Strategy for merging an external SRT / WebVTT / ASS sidecar into an
/// existing [ProjectDocument].
enum CaptionSidecarImportMergeMode {
  /// Preserve all manually edited cues (`manualFields.isNotEmpty`), replace
  /// unlocked existing cues, and skip imported cues that overlap preserved
  /// manual cues.
  replaceUnlocked,

  /// Preserve every existing cue and append only imported cues that do not
  /// overlap any existing cue.
  appendNonOverlapping,

  /// Fail closed if any imported cue overlaps an existing cue or conflicts
  /// with a manually edited cue.
  strictNonOverlapping,
}

/// Immutable, deterministic merge plan (`studio.captionSidecarImportMerge.v1`).
final class CaptionSidecarImportMergePlan {
  const CaptionSidecarImportMergePlan._({
    required this.ok,
    required this.format,
    required this.mode,
    required this.importReport,
    required this.blockingIssues,
    required this.warnings,
    required this.warningDescriptions,
    required this.preservedManualCueIds,
    required this.importedCueIds,
    required this.skippedCueIds,
    required this.droppedUnlockedCueIds,
    required this.merged,
  });

  final bool ok;
  final CaptionFormat format;
  final CaptionSidecarImportMergeMode mode;
  final CaptionSidecarImportReport importReport;
  final List<CaptionSidecarPreflightIssue> blockingIssues;
  final Set<String> warnings;
  final List<String> warningDescriptions;
  final List<String> preservedManualCueIds;
  final List<String> importedCueIds;
  final List<String> skippedCueIds;
  final List<String> droppedUnlockedCueIds;
  final CaptionStore? merged;

  /// Builds an undoable [SetCaptions] command (`automatic: true` so the edit
  /// algebra's manual-field guard stays active). Fails closed when [ok] is
  /// `false` or [merged] is `null`.
  SetCaptions toSetCaptions() {
    if (!ok || merged == null) {
      throw const StudioException('CAPTION_IMPORT_MERGE_REFUSED');
    }
    return SetCaptions(merged!, automatic: true);
  }

  Map<String, Object?> toJson() {
    final sortedWarnings = warnings.toList()..sort();
    return <String, Object?>{
      'schema': 'studio.captionSidecarImportMerge.v1',
      'ok': ok,
      'format': format.name,
      'mode': mode.name,
      'blockingIssues': [for (final i in blockingIssues) i.toJson()],
      'warnings': sortedWarnings,
      'warningDescriptions': warningDescriptions,
      'preservedManualCueIds': preservedManualCueIds,
      'importedCueIds': importedCueIds,
      'skippedCueIds': skippedCueIds,
      'droppedUnlockedCueIds': droppedUnlockedCueIds,
      'importReport': importReport.toJson(),
      if (merged != null)
        'mergedCueIds': [for (final c in merged!.cues) c.id],
    };
  }
}

List<String> _describeMergeWarnings(Set<String> warnings) {
  final sorted = warnings.toList()..sort();
  return <String>[
    for (final code in sorted)
      if (code.startsWith(kCaptionImportConflictingCuesSkippedPrefix))
        '已跳过 ${code.substring(kCaptionImportConflictingCuesSkippedPrefix.length)} 条与既有受保护字幕冲突的导入条目，未覆盖手改内容。'
      else
        describeCaptionImportWarnings(<String>{code}).single,
  ];
}

CaptionSidecarImportReport _emptyFailedReport(CaptionFormat format) =>
    CaptionSidecarImportReport(
      format: format,
      cues: const <CaptionCue>[],
      importReady: false,
      internalOverlaps: const <CaptionOverlapDiagnostic>[],
      documentOverlaps: const <CaptionOverlapDiagnostic>[],
      manualConflicts: const <CaptionImportManualConflict>[],
      warnings: const <String>{},
      warningDescriptions: const <String>[],
      detectedScripts: const <String>[],
      hasRtl: false,
      hasEmoji: false,
      hasMultiline: false,
      hasNonIntegerTimecodes: false,
    );

List<String> _lockedCaptionTrackIds(Map<String, dynamic> docJson) {
  final out = <String>[];
  final sequences = (docJson['sequences'] as List?) ?? const <dynamic>[];
  for (final rawSeq in sequences) {
    final tracks = ((rawSeq as Map)['tracks'] as List?) ?? const <dynamic>[];
    for (final rawTrack in tracks) {
      final track = rawTrack as Map;
      if (track['kind'] == 'caption' && track['locked'] == true) {
        out.add(track['id'] as String);
      }
    }
  }
  out.sort();
  return out;
}

/// Non-destructively plans merging an external SRT / WebVTT / ASS sidecar
/// [sourceText] into [document] without mutating [document] or weakening
/// [CaptionStore] fail-closed validation.
CaptionSidecarImportMergePlan planCaptionSidecarImportMerge(
  ProjectDocument document,
  CaptionFormat format,
  String sourceText, {
  CaptionSidecarImportMergeMode mode =
      CaptionSidecarImportMergeMode.replaceUnlocked,
  AssFontLayoutPolicy? fontPolicy,
  String idPrefix = 'import',
}) {
  final docJson = document.toJson();
  final existingCues = (docJson['captions'] as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList(growable: false);
  final existingStore = CaptionStore(existingCues);
  final lockedTrackIds = _lockedCaptionTrackIds(docJson);

  CaptionSidecarImportReport report;
  final blockingIssues = <CaptionSidecarPreflightIssue>[];

  try {
    report = inspectCaptionSidecarImport(
      sourceText,
      format,
      fontPolicy: fontPolicy,
      targetDocument: document,
    );
  } on StudioException catch (e) {
    report = _emptyFailedReport(format);
    blockingIssues.add(
      CaptionSidecarPreflightIssue(
        code: e.code,
        blocking: true,
        description: '导入边车解析失败（${e.code}），已拒绝合入。',
      ),
    );
  }

  if (lockedTrackIds.isNotEmpty) {
    blockingIssues.add(
      CaptionSidecarPreflightIssue(
        code: 'CAPTION_TRACK_LOCKED',
        blocking: true,
        description:
            '工程存在已锁定的字幕轨（${lockedTrackIds.join(', ')}），拒绝合入外部边车（CAPTION_TRACK_LOCKED）。',
        cueIds: lockedTrackIds,
      ),
    );
  }

  if (report.internalOverlaps.isNotEmpty) {
    for (final ov in report.internalOverlaps) {
      blockingIssues.add(
        CaptionSidecarPreflightIssue(
          code: 'CAPTION_OVERLAP',
          blocking: true,
          description:
              '导入边车内部条目 ${ov.firstCueId} 与 ${ov.secondCueId} 存在时间重叠（CAPTION_OVERLAP），拒绝合入。',
          cueIds: <String>[ov.firstCueId, ov.secondCueId],
        ),
      );
    }
  }

  if (mode == CaptionSidecarImportMergeMode.strictNonOverlapping) {
    for (final ov in report.documentOverlaps) {
      blockingIssues.add(
        CaptionSidecarPreflightIssue(
          code: 'CAPTION_OVERLAP',
          blocking: true,
          description:
              '严格模式下导入条目 ${ov.firstCueId} 与工程既有字幕 ${ov.secondCueId} 存在时间重叠（CAPTION_OVERLAP），拒绝合入。',
          cueIds: <String>[ov.firstCueId, ov.secondCueId],
        ),
      );
    }
    for (final mc in report.manualConflicts) {
      if (mc.manualFields.isNotEmpty) {
        blockingIssues.add(
          CaptionSidecarPreflightIssue(
            code: 'MANUAL_FIELD_LOCKED',
            blocking: true,
            description:
                '严格模式下导入条目 #${mc.importedCueIndex + 1} 与手改字幕 ${mc.existingCueId} 冲突（MANUAL_FIELD_LOCKED），拒绝合入。',
            cueIds: <String>[mc.existingCueId],
          ),
        );
      }
    }
  }

  if (blockingIssues.isNotEmpty) {
    final warnings = Set<String>.unmodifiable(report.warnings);
    return CaptionSidecarImportMergePlan._(
      ok: false,
      format: format,
      mode: mode,
      importReport: report,
      blockingIssues: List<CaptionSidecarPreflightIssue>.unmodifiable(
        blockingIssues,
      ),
      warnings: warnings,
      warningDescriptions: List<String>.unmodifiable(
        _describeMergeWarnings(warnings),
      ),
      preservedManualCueIds: const <String>[],
      importedCueIds: const <String>[],
      skippedCueIds: const <String>[],
      droppedUnlockedCueIds: const <String>[],
      merged: null,
    );
  }

  // Assign deterministic non-colliding IDs for imported cues before invoking
  // CaptionAsrReapplyPlanner so non-overlapping cues are never dropped merely
  // because CaptionFormats.decode reused `cap_1`.
  final usedIds = <String>{for (final c in existingCues) c.id};
  final normalizedPrefix = idPrefix.trim().isEmpty ? 'import' : idPrefix.trim();
  final proposedCues = <CaptionCue>[];
  var seq = 1;
  for (final cue in report.cues) {
    var candidateId = '${normalizedPrefix}_$seq';
    while (usedIds.contains(candidateId)) {
      seq++;
      candidateId = '${normalizedPrefix}_$seq';
    }
    usedIds.add(candidateId);
    seq++;
    proposedCues.add(CaptionCue(candidateId, cue.range, cue.text));
  }

  final reapplyMode = mode == CaptionSidecarImportMergeMode.replaceUnlocked
      ? CaptionAsrReapplyMode.replaceUnlocked
      : CaptionAsrReapplyMode.appendNonOverlapping;

  final reapplyPlan = CaptionAsrReapplyPlanner.plan(
    CaptionAsrReapplyRequest(
      existing: existingStore,
      proposed: proposedCues,
      mode: reapplyMode,
    ),
  );

  if (!reapplyPlan.ok || reapplyPlan.merged == null) {
    final issues = <CaptionSidecarPreflightIssue>[
      for (final code in reapplyPlan.issues)
        CaptionSidecarPreflightIssue(
          code: code,
          blocking: true,
          description: '边车合入规划失败（$code），已拒绝生成命令。',
        ),
    ];
    final warnings = Set<String>.unmodifiable(report.warnings);
    return CaptionSidecarImportMergePlan._(
      ok: false,
      format: format,
      mode: mode,
      importReport: report,
      blockingIssues: List<CaptionSidecarPreflightIssue>.unmodifiable(issues),
      warnings: warnings,
      warningDescriptions: List<String>.unmodifiable(
        _describeMergeWarnings(warnings),
      ),
      preservedManualCueIds: reapplyPlan.preservedLockedCueIds,
      importedCueIds: const <String>[],
      skippedCueIds: reapplyPlan.skippedProposedCueIds,
      droppedUnlockedCueIds: reapplyPlan.droppedUnlockedCueIds,
      merged: null,
    );
  }

  final warnings = <String>{
    ...report.warnings,
    if (reapplyPlan.skippedProposedCueIds.isNotEmpty)
      '$kCaptionImportConflictingCuesSkippedPrefix${reapplyPlan.skippedProposedCueIds.length}',
  };
  final immutableWarnings = Set<String>.unmodifiable(warnings);

  return CaptionSidecarImportMergePlan._(
    ok: true,
    format: format,
    mode: mode,
    importReport: report,
    blockingIssues: const <CaptionSidecarPreflightIssue>[],
    warnings: immutableWarnings,
    warningDescriptions: List<String>.unmodifiable(
      _describeMergeWarnings(immutableWarnings),
    ),
    preservedManualCueIds: reapplyPlan.preservedLockedCueIds,
    importedCueIds: reapplyPlan.appendedCueIds,
    skippedCueIds: reapplyPlan.skippedProposedCueIds,
    droppedUnlockedCueIds: reapplyPlan.droppedUnlockedCueIds,
    merged: reapplyPlan.merged,
  );
}
