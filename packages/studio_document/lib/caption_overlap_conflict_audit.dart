// Pre-admission read-only caption overlap conflict classification, ASR/manual
// collision protection audit, and non-mutating remediation advisor.
// Pure Dart, Web-safe; never weakens CaptionStore fail-closed admission
// and never burns captions into MP4 or preview frames.
import 'caption.dart';
import 'time.dart';

enum CaptionOverlapConflictKind {
  sameTrackOverlap,
  manualProtectedCollision,
  invalidTiming,
}

enum CaptionOverlapRemediationAction {
  trimIncomingEnd,
  splitToSecondaryTrack,
  skipIncomingProtected,
  rejectInvalidTiming,
}

final class CaptionOverlapCueInput {
  const CaptionOverlapCueInput({
    required this.cueId,
    required this.startUs,
    required this.endUs,
    required this.text,
    this.isManualProtected = false,
  });

  factory CaptionOverlapCueInput.fromCaptionCue(
    CaptionCue cue, {
    bool? isManualProtected,
  }) {
    return CaptionOverlapCueInput(
      cueId: cue.id,
      startUs: _rationalToMicros(cue.range.start),
      endUs: _rationalToMicros(cue.range.end),
      text: cue.text,
      isManualProtected: isManualProtected ?? cue.manualFields.isNotEmpty,
    );
  }

  final String cueId;
  final int startUs;
  final int endUs;
  final String text;
  final bool isManualProtected;
}

final class CaptionOverlapConflictItem {
  const CaptionOverlapConflictItem({
    required this.conflictId,
    required this.kind,
    required this.incomingCueId,
    required this.conflictingCueId,
    required this.overlapStartUs,
    required this.overlapEndUs,
    required this.overlapUs,
    required this.suggestedAction,
    required this.reason,
  });

  final String conflictId;
  final CaptionOverlapConflictKind kind;
  final String incomingCueId;
  final String? conflictingCueId;
  final int overlapStartUs;
  final int overlapEndUs;
  final int overlapUs;
  final CaptionOverlapRemediationAction suggestedAction;
  final String reason;

  Map<String, Object?> toJson() => <String, Object?>{
    'conflictId': conflictId,
    'kind': kind.name,
    'incomingCueId': incomingCueId,
    'conflictingCueId': conflictingCueId,
    'overlapStartUs': overlapStartUs,
    'overlapEndUs': overlapEndUs,
    'overlapUs': overlapUs,
    'suggestedAction': suggestedAction.name,
    'reason': reason,
  };
}

final class CaptionOverlapConflictAuditReport {
  const CaptionOverlapConflictAuditReport({
    required this.incomingCueCount,
    required this.existingManualCueCount,
    required this.maxAutoTrimOverlapUs,
    required this.admissibleToCaptionStore,
    required this.conflicts,
    required this.sameTrackOverlapCount,
    required this.manualCollisionCount,
    required this.invalidTimingCount,
  });

  final String schema = 'studio.captionOverlapConflictAudit.v1';
  final int incomingCueCount;
  final int existingManualCueCount;
  final int maxAutoTrimOverlapUs;
  final bool admissibleToCaptionStore;
  final List<CaptionOverlapConflictItem> conflicts;
  final int sameTrackOverlapCount;
  final int manualCollisionCount;
  final int invalidTimingCount;

  // Fixed honesty invariants.
  final bool neverWeakensCaptionStoreAdmission = true;
  final bool asrNeverOverwritesManual = true;
  final bool neverBurnsInCaptions = true;
  final bool verifiedOnLinuxOnly = true;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schema,
    'incomingCueCount': incomingCueCount,
    'existingManualCueCount': existingManualCueCount,
    'maxAutoTrimOverlapUs': maxAutoTrimOverlapUs,
    'admissibleToCaptionStore': admissibleToCaptionStore,
    'sameTrackOverlapCount': sameTrackOverlapCount,
    'manualCollisionCount': manualCollisionCount,
    'invalidTimingCount': invalidTimingCount,
    'neverWeakensCaptionStoreAdmission': neverWeakensCaptionStoreAdmission,
    'asrNeverOverwritesManual': asrNeverOverwritesManual,
    'neverBurnsInCaptions': neverBurnsInCaptions,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'conflicts': conflicts.map((c) => c.toJson()).toList(growable: false),
  };
}

CaptionOverlapConflictAuditReport auditCaptionOverlapConflicts({
  required List<CaptionOverlapCueInput> incomingCues,
  List<CaptionOverlapCueInput> existingManualCues = const [],
  int maxAutoTrimOverlapUs = 50000,
}) {
  if (maxAutoTrimOverlapUs < 0) {
    throw ArgumentError.value(
      maxAutoTrimOverlapUs,
      'maxAutoTrimOverlapUs',
      'Must be >= 0',
    );
  }

  _validateUniqueCueIds(incomingCues, 'incomingCues');
  _validateUniqueCueIds(existingManualCues, 'existingManualCues');

  final conflicts = <CaptionOverlapConflictItem>[];
  final validIncoming = <CaptionOverlapCueInput>[];

  for (final cue in incomingCues) {
    if (cue.startUs < 0 || cue.endUs <= cue.startUs) {
      conflicts.add(
        CaptionOverlapConflictItem(
          conflictId: 'invalid:${cue.cueId}',
          kind: CaptionOverlapConflictKind.invalidTiming,
          incomingCueId: cue.cueId,
          conflictingCueId: null,
          overlapStartUs: cue.startUs,
          overlapEndUs: cue.endUs,
          overlapUs: 0,
          suggestedAction: CaptionOverlapRemediationAction.rejectInvalidTiming,
          reason:
              'Cue "${cue.cueId}" has invalid timing (startUs=${cue.startUs}, endUs=${cue.endUs}); must satisfy 0 <= startUs < endUs.',
        ),
      );
    } else {
      validIncoming.add(cue);
    }
  }

  // Deterministic ordering by (startUs, endUs, cueId) without mutating caller's list.
  validIncoming.sort((a, b) {
    final s = a.startUs.compareTo(b.startUs);
    if (s != 0) return s;
    final e = a.endUs.compareTo(b.endUs);
    if (e != 0) return e;
    return a.cueId.compareTo(b.cueId);
  });

  // 1. Same-track incoming overlap checks.
  for (var i = 0; i < validIncoming.length; i++) {
    final earlier = validIncoming[i];
    for (var j = i + 1; j < validIncoming.length; j++) {
      final later = validIncoming[j];
      if (later.startUs >= earlier.endUs) {
        break;
      }
      final overlapStartUs = later.startUs;
      final overlapEndUs = earlier.endUs < later.endUs
          ? earlier.endUs
          : later.endUs;
      final overlapUs = overlapEndUs - overlapStartUs;
      if (overlapUs <= 0) {
        continue;
      }
      final canTrim = overlapUs <= maxAutoTrimOverlapUs;
      conflicts.add(
        CaptionOverlapConflictItem(
          conflictId: 'same:${earlier.cueId}:${later.cueId}',
          kind: CaptionOverlapConflictKind.sameTrackOverlap,
          incomingCueId: earlier.cueId,
          conflictingCueId: later.cueId,
          overlapStartUs: overlapStartUs,
          overlapEndUs: overlapEndUs,
          overlapUs: overlapUs,
          suggestedAction: canTrim
              ? CaptionOverlapRemediationAction.trimIncomingEnd
              : CaptionOverlapRemediationAction.splitToSecondaryTrack,
          reason: canTrim
              ? 'Same-track overlap of ${overlapUs}us (<= ${maxAutoTrimOverlapUs}us); read-only suggestion: trim end of "${earlier.cueId}" before CaptionStore admission.'
              : 'Same-track overlap of ${overlapUs}us (> ${maxAutoTrimOverlapUs}us); read-only suggestion: split "${later.cueId}" to a secondary caption track.',
        ),
      );
    }
  }

  // 2. Incoming vs protected manual cues (ASR must never overwrite manual edits).
  final sortedManual = List<CaptionOverlapCueInput>.of(existingManualCues)
    ..sort((a, b) {
      final s = a.startUs.compareTo(b.startUs);
      if (s != 0) return s;
      return a.cueId.compareTo(b.cueId);
    });

  for (final incoming in validIncoming) {
    for (final manual in sortedManual) {
      if (manual.startUs < 0 || manual.endUs <= manual.startUs) {
        continue;
      }
      final overlapStartUs = incoming.startUs > manual.startUs
          ? incoming.startUs
          : manual.startUs;
      final overlapEndUs = incoming.endUs < manual.endUs
          ? incoming.endUs
          : manual.endUs;
      final overlapUs = overlapEndUs - overlapStartUs;
      if (overlapUs > 0) {
        conflicts.add(
          CaptionOverlapConflictItem(
            conflictId: 'manual:${incoming.cueId}:${manual.cueId}',
            kind: CaptionOverlapConflictKind.manualProtectedCollision,
            incomingCueId: incoming.cueId,
            conflictingCueId: manual.cueId,
            overlapStartUs: overlapStartUs,
            overlapEndUs: overlapEndUs,
            overlapUs: overlapUs,
            suggestedAction:
                CaptionOverlapRemediationAction.skipIncomingProtected,
            reason:
                'Incoming cue "${incoming.cueId}" overlaps protected manual cue "${manual.cueId}" by ${overlapUs}us; ASR/import must never overwrite hand-edited captions.',
          ),
        );
      }
    }
  }

  conflicts.sort((a, b) {
    final s = a.overlapStartUs.compareTo(b.overlapStartUs);
    if (s != 0) return s;
    return a.conflictId.compareTo(b.conflictId);
  });

  var sameTrackOverlapCount = 0;
  var manualCollisionCount = 0;
  var invalidTimingCount = 0;
  for (final item in conflicts) {
    switch (item.kind) {
      case CaptionOverlapConflictKind.sameTrackOverlap:
        sameTrackOverlapCount++;
      case CaptionOverlapConflictKind.manualProtectedCollision:
        manualCollisionCount++;
      case CaptionOverlapConflictKind.invalidTiming:
        invalidTimingCount++;
    }
  }

  return CaptionOverlapConflictAuditReport(
    incomingCueCount: incomingCues.length,
    existingManualCueCount: existingManualCues.length,
    maxAutoTrimOverlapUs: maxAutoTrimOverlapUs,
    admissibleToCaptionStore: conflicts.isEmpty,
    conflicts: List<CaptionOverlapConflictItem>.unmodifiable(conflicts),
    sameTrackOverlapCount: sameTrackOverlapCount,
    manualCollisionCount: manualCollisionCount,
    invalidTimingCount: invalidTimingCount,
  );
}

void _validateUniqueCueIds(List<CaptionOverlapCueInput> cues, String param) {
  final seen = <String>{};
  for (final cue in cues) {
    if (cue.cueId.trim().isEmpty) {
      throw ArgumentError.value(cue.cueId, param, 'cueId must not be empty');
    }
    if (!seen.add(cue.cueId)) {
      throw ArgumentError.value(
        cue.cueId,
        param,
        'Duplicate cueId "${cue.cueId}"',
      );
    }
  }
}

int _rationalToMicros(Q q) {
  return ((q.n.toDouble() / q.d.toDouble()) * 1000000.0).round();
}
