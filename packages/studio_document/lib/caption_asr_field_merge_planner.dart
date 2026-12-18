/// Field-level ASR re-run differential merge planner with strict manual-edit
/// protection (`studio.captionAsrFieldMergePlan.v1`).
///
/// Pure Dart, Web-safe: zero platform I/O, FFI, or Flutter dependencies.
/// Note: `styleId` and `speakerId` on [CaptionAsrFieldCueSnapshot] and
/// [CaptionAsrCandidateCue] are caller-supplied snapshot fields for diffing
/// only; they are NOT deserialized from persisted `CaptionCue.fromProjectJson`
/// (which continues to reject non-empty `styleEffectId`/`speakerId` with
/// `CAPTION_RICH_EDIT_NOT_IMPLEMENTED`).
library;

/// Exact set of manual-protected field tags matching `CaptionCue.manualFields`.
const Set<String> kCaptionProtectedFieldNames = {
  'text',
  'timing',
  'style',
  'speaker',
};

/// Action decided for a single cue during field-level ASR re-run merge.
enum CaptionAsrCueMergeAction {
  keepUnchanged,
  partialFieldUpdate,
  fullAsrUpdate,
  appendNewAsrCue,
  keepManualDeleteBlocked,
  removeUnprotectedAsrCue,
}

/// Read-only snapshot of an existing cue on the timeline.
///
/// `styleId` and `speakerId` are caller-supplied snapshot fields (not loaded
/// via `CaptionCue.fromProjectJson`).
final class CaptionAsrFieldCueSnapshot {
  const CaptionAsrFieldCueSnapshot({
    required this.cueId,
    required this.startUs,
    required this.endUs,
    required this.text,
    this.styleId,
    this.speakerId,
    this.manualFields = const {},
  });

  final String cueId;
  final int startUs;
  final int endUs;
  final String text;
  final String? styleId;
  final String? speakerId;
  final Set<String> manualFields;

  bool get hasManualProtection => manualFields.isNotEmpty;
}

/// Read-only ASR candidate cue produced by a re-transcription or diarization run.
final class CaptionAsrCandidateCue {
  const CaptionAsrCandidateCue({
    required this.cueId,
    required this.startUs,
    required this.endUs,
    required this.text,
    this.styleId,
    this.speakerId,
  });

  final String cueId;
  final int startUs;
  final int endUs;
  final String text;
  final String? styleId;
  final String? speakerId;
}

/// Immutable per-cue merge decision.
final class CaptionAsrCueMergeDecision {
  CaptionAsrCueMergeDecision({
    required this.cueId,
    required this.action,
    required this.mergedStartUs,
    required this.mergedEndUs,
    required this.mergedText,
    required this.mergedStyleId,
    required this.mergedSpeakerId,
    required List<String> preservedManualFields,
    required List<String> appliedAsrFields,
    required List<String> blockedAsrOverrideFields,
    required List<String> blockingIssues,
  }) : preservedManualFields = List.unmodifiable(preservedManualFields),
       appliedAsrFields = List.unmodifiable(appliedAsrFields),
       blockedAsrOverrideFields = List.unmodifiable(blockedAsrOverrideFields),
       blockingIssues = List.unmodifiable(blockingIssues);

  final String cueId;
  final CaptionAsrCueMergeAction action;
  final int mergedStartUs;
  final int mergedEndUs;
  final String mergedText;
  final String? mergedStyleId;
  final String? mergedSpeakerId;
  final List<String> preservedManualFields;
  final List<String> appliedAsrFields;
  final List<String> blockedAsrOverrideFields;
  final List<String> blockingIssues;

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'action': action.name,
    'mergedStartUs': mergedStartUs,
    'mergedEndUs': mergedEndUs,
    'mergedText': mergedText,
    'mergedStyleId': mergedStyleId,
    'mergedSpeakerId': mergedSpeakerId,
    'preservedManualFields': preservedManualFields,
    'appliedAsrFields': appliedAsrFields,
    'blockedAsrOverrideFields': blockedAsrOverrideFields,
    'blockingIssues': blockingIssues,
  };
}

/// Deterministic field-level ASR re-run differential merge plan.
///
/// Standalone read-only plan: ASR never overwrites manual edits, captions are
/// never burned into MP4 or preview frames, and arbitrary ASS roundtrip is
/// never claimed lossless.
final class CaptionAsrFieldMergePlan {
  CaptionAsrFieldMergePlan({
    required this.ready,
    required List<CaptionAsrCueMergeDecision> decisions,
    required this.protectedManualFieldCount,
    required this.appliedAsrFieldCount,
    required this.blockedOverrideCount,
    required List<String> blockedManualDeleteCueIds,
    required List<String> overlapConflictPairs,
    required List<String> blockingIssues,
  }) : decisions = List.unmodifiable(decisions),
       blockedManualDeleteCueIds = List.unmodifiable(blockedManualDeleteCueIds),
       overlapConflictPairs = List.unmodifiable(overlapConflictPairs),
       blockingIssues = List.unmodifiable(blockingIssues);

  static const String schemaVersion = 'studio.captionAsrFieldMergePlan.v1';

  String get schema => schemaVersion;
  final bool ready;
  final List<CaptionAsrCueMergeDecision> decisions;
  final int protectedManualFieldCount;
  final int appliedAsrFieldCount;
  final int blockedOverrideCount;
  final List<String> blockedManualDeleteCueIds;
  final List<String> overlapConflictPairs;
  final List<String> blockingIssues;

  bool get asrNeverOverwritesManual => true;
  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get verifiedOnLinuxOnly => true;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'ready': ready,
    'decisions': [for (final d in decisions) d.toJson()],
    'protectedManualFieldCount': protectedManualFieldCount,
    'appliedAsrFieldCount': appliedAsrFieldCount,
    'blockedOverrideCount': blockedOverrideCount,
    'blockedManualDeleteCueIds': blockedManualDeleteCueIds,
    'overlapConflictPairs': overlapConflictPairs,
    'blockingIssues': blockingIssues,
    'asrNeverOverwritesManual': asrNeverOverwritesManual,
    'neverBurnsInCaptions': neverBurnsInCaptions,
    'arbitraryAssLosslessClaimed': arbitraryAssLosslessClaimed,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
  };
}

/// Computes a deterministic, fail-closed field-level merge plan for an ASR
/// re-run against existing timeline cues without mutating any state.
CaptionAsrFieldMergePlan planCaptionAsrFieldMerge({
  required List<CaptionAsrFieldCueSnapshot> existingCues,
  required List<CaptionAsrCandidateCue> asrCandidates,
  bool allowRemoveMissingUnprotected = false,
}) {
  final existingById = <String, CaptionAsrFieldCueSnapshot>{};
  for (final cue in existingCues) {
    final id = _validateCueId(cue.cueId, 'existingCues.cueId');
    if (existingById.containsKey(id)) {
      throw ArgumentError.value(cue.cueId, 'existingCues.cueId', 'duplicate');
    }
    _validateRange(cue.startUs, cue.endUs, 'existingCues[$id]');
    for (final field in cue.manualFields) {
      if (!kCaptionProtectedFieldNames.contains(field)) {
        throw ArgumentError.value(
          field,
          'existingCues[$id].manualFields',
          'unknown manual field tag',
        );
      }
    }
    existingById[id] = cue;
  }

  final candidateById = <String, CaptionAsrCandidateCue>{};
  for (final cand in asrCandidates) {
    final id = _validateCueId(cand.cueId, 'asrCandidates.cueId');
    if (candidateById.containsKey(id)) {
      throw ArgumentError.value(cand.cueId, 'asrCandidates.cueId', 'duplicate');
    }
    _validateRange(cand.startUs, cand.endUs, 'asrCandidates[$id]');
    candidateById[id] = cand;
  }

  final manualProtectedCues = [
    for (final c in existingById.values)
      if (c.hasManualProtection) c,
  ]..sort((a, b) => a.cueId.compareTo(b.cueId));

  final allCueIds = <String>{...existingById.keys, ...candidateById.keys}
      .toList()
    ..sort();

  final decisions = <CaptionAsrCueMergeDecision>[];
  final blockedManualDeleteCueIds = <String>[];
  final overlapConflictPairs = <String>[];
  final blockingIssues = <String>[];

  var protectedManualFieldCount = 0;
  var appliedAsrFieldCount = 0;
  var blockedOverrideCount = 0;

  for (final id in allCueIds) {
    final existing = existingById[id];
    final cand = candidateById[id];

    if (existing != null && cand == null) {
      final preserved = existing.manualFields.toList()..sort();
      protectedManualFieldCount += preserved.length;
      if (allowRemoveMissingUnprotected) {
        if (existing.hasManualProtection) {
          final issue = 'CAPTION_ASR_MANUAL_DELETE_BLOCKED:$id';
          blockedManualDeleteCueIds.add(id);
          blockingIssues.add(issue);
          decisions.add(
            CaptionAsrCueMergeDecision(
              cueId: id,
              action: CaptionAsrCueMergeAction.keepManualDeleteBlocked,
              mergedStartUs: existing.startUs,
              mergedEndUs: existing.endUs,
              mergedText: existing.text,
              mergedStyleId: existing.styleId,
              mergedSpeakerId: existing.speakerId,
              preservedManualFields: preserved,
              appliedAsrFields: const [],
              blockedAsrOverrideFields: const [],
              blockingIssues: [issue],
            ),
          );
        } else {
          decisions.add(
            CaptionAsrCueMergeDecision(
              cueId: id,
              action: CaptionAsrCueMergeAction.removeUnprotectedAsrCue,
              mergedStartUs: existing.startUs,
              mergedEndUs: existing.endUs,
              mergedText: existing.text,
              mergedStyleId: existing.styleId,
              mergedSpeakerId: existing.speakerId,
              preservedManualFields: const [],
              appliedAsrFields: const [],
              blockedAsrOverrideFields: const [],
              blockingIssues: const [],
            ),
          );
        }
      } else {
        decisions.add(
          CaptionAsrCueMergeDecision(
            cueId: id,
            action: CaptionAsrCueMergeAction.keepUnchanged,
            mergedStartUs: existing.startUs,
            mergedEndUs: existing.endUs,
            mergedText: existing.text,
            mergedStyleId: existing.styleId,
            mergedSpeakerId: existing.speakerId,
            preservedManualFields: preserved,
            appliedAsrFields: const [],
            blockedAsrOverrideFields: const [],
            blockingIssues: const [],
          ),
        );
      }
      continue;
    }

    if (existing == null && cand != null) {
      final cueIssues = <String>[];
      for (final manual in manualProtectedCues) {
        if (_overlaps(cand.startUs, cand.endUs, manual.startUs, manual.endUs)) {
          final pair = '$id->${manual.cueId}';
          final issue = 'CAPTION_ASR_TIMING_COLLIDES_MANUAL:$pair';
          overlapConflictPairs.add(pair);
          cueIssues.add(issue);
          blockingIssues.add(issue);
        }
      }
      decisions.add(
        CaptionAsrCueMergeDecision(
          cueId: id,
          action: CaptionAsrCueMergeAction.appendNewAsrCue,
          mergedStartUs: cand.startUs,
          mergedEndUs: cand.endUs,
          mergedText: cand.text,
          mergedStyleId: cand.styleId,
          mergedSpeakerId: cand.speakerId,
          preservedManualFields: const [],
          appliedAsrFields: const ['speaker', 'style', 'text', 'timing'],
          blockedAsrOverrideFields: const [],
          blockingIssues: cueIssues,
        ),
      );
      appliedAsrFieldCount += 4;
      continue;
    }

    // Both existing and candidate present: field-level diff with strict manual protection.
    final ex = existing!;
    final ca = cand!;
    final preserved = ex.manualFields.toList()..sort();
    protectedManualFieldCount += preserved.length;

    final applied = <String>[];
    final blockedOverrides = <String>[];
    final cueIssues = <String>[];

    // 1. text
    var mergedText = ex.text;
    if (ca.text != ex.text) {
      if (ex.manualFields.contains('text')) {
        blockedOverrides.add('text');
      } else {
        mergedText = ca.text;
        applied.add('text');
      }
    }

    // 2. style
    var mergedStyleId = ex.styleId;
    if (ca.styleId != ex.styleId) {
      if (ex.manualFields.contains('style')) {
        blockedOverrides.add('style');
      } else {
        mergedStyleId = ca.styleId;
        applied.add('style');
      }
    }

    // 3. speaker
    var mergedSpeakerId = ex.speakerId;
    if (ca.speakerId != ex.speakerId) {
      if (ex.manualFields.contains('speaker')) {
        blockedOverrides.add('speaker');
      } else {
        mergedSpeakerId = ca.speakerId;
        applied.add('speaker');
      }
    }

    // 4. timing (also checked against collisions with any OTHER manual-protected cue)
    var mergedStartUs = ex.startUs;
    var mergedEndUs = ex.endUs;
    if (ca.startUs != ex.startUs || ca.endUs != ex.endUs) {
      if (ex.manualFields.contains('timing')) {
        blockedOverrides.add('timing');
      } else {
        final collidingManualIds = <String>[];
        for (final manual in manualProtectedCues) {
          if (manual.cueId == id) continue;
          if (_overlaps(ca.startUs, ca.endUs, manual.startUs, manual.endUs)) {
            collidingManualIds.add(manual.cueId);
          }
        }
        if (collidingManualIds.isNotEmpty) {
          blockedOverrides.add('timing');
          for (final manualId in collidingManualIds) {
            final pair = '$id->$manualId';
            final issue = 'CAPTION_ASR_TIMING_COLLIDES_MANUAL:$pair';
            overlapConflictPairs.add(pair);
            cueIssues.add(issue);
            blockingIssues.add(issue);
          }
        } else {
          mergedStartUs = ca.startUs;
          mergedEndUs = ca.endUs;
          applied.add('timing');
        }
      }
    }

    applied.sort();
    blockedOverrides.sort();
    cueIssues.sort();

    appliedAsrFieldCount += applied.length;
    blockedOverrideCount += blockedOverrides.length;

    final action = applied.isEmpty
        ? CaptionAsrCueMergeAction.keepUnchanged
        : (ex.hasManualProtection || blockedOverrides.isNotEmpty)
        ? CaptionAsrCueMergeAction.partialFieldUpdate
        : CaptionAsrCueMergeAction.fullAsrUpdate;

    decisions.add(
      CaptionAsrCueMergeDecision(
        cueId: id,
        action: action,
        mergedStartUs: mergedStartUs,
        mergedEndUs: mergedEndUs,
        mergedText: mergedText,
        mergedStyleId: mergedStyleId,
        mergedSpeakerId: mergedSpeakerId,
        preservedManualFields: preserved,
        appliedAsrFields: applied,
        blockedAsrOverrideFields: blockedOverrides,
        blockingIssues: cueIssues,
      ),
    );
  }

  blockedManualDeleteCueIds.sort();
  overlapConflictPairs.sort();
  blockingIssues.sort();

  return CaptionAsrFieldMergePlan(
    ready: blockingIssues.isEmpty,
    decisions: decisions,
    protectedManualFieldCount: protectedManualFieldCount,
    appliedAsrFieldCount: appliedAsrFieldCount,
    blockedOverrideCount: blockedOverrideCount,
    blockedManualDeleteCueIds: blockedManualDeleteCueIds,
    overlapConflictPairs: overlapConflictPairs,
    blockingIssues: blockingIssues,
  );
}

String _validateCueId(String cueId, String name) {
  final trimmed = cueId.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(cueId, name, 'must not be blank');
  }
  return trimmed;
}

void _validateRange(int startUs, int endUs, String label) {
  if (startUs < 0) {
    throw ArgumentError.value(startUs, '$label.startUs', 'must be >= 0');
  }
  if (endUs <= startUs) {
    throw ArgumentError.value(
      endUs,
      '$label.endUs',
      'must be strictly greater than startUs',
    );
  }
}

bool _overlaps(int aStart, int aEnd, int bStart, int bEnd) =>
    aStart < bEnd && bStart < aEnd;
