import 'package:studio_contracts/studio_contracts.dart';

import '../caption.dart';
import '../time.dart';
import '../edit_algebra.dart';

/// How proposed automatic ASR cues merge into an existing [CaptionStore].
enum CaptionAsrReapplyMode {
  /// Keep every cue with non-empty [CaptionCue.manualFields]; drop unlocked
  /// existing cues; take proposed cues that do not overlap a locked cue.
  replaceUnlocked,

  /// Keep every existing cue; append proposed cues that overlap none of them.
  appendNonOverlapping,
}

/// Timeline-domain re-ASR merge request (`studio.captionAsrReapply.v1`).
final class CaptionAsrReapplyRequest {
  CaptionAsrReapplyRequest({
    required this.existing,
    required List<CaptionCue> proposed,
    this.mode = CaptionAsrReapplyMode.replaceUnlocked,
  }) : proposed = List.unmodifiable(proposed);
  final CaptionStore existing;
  final List<CaptionCue> proposed;
  final CaptionAsrReapplyMode mode;
}

/// Result of [CaptionAsrReapplyPlanner.plan]. On failure [merged] is null and
/// [toSetCaptions] throws — never treat a partial store as success.
final class CaptionAsrReapplyPlan {
  CaptionAsrReapplyPlan._({
    required this.ok,
    required this.mode,
    required this.issues,
    required this.coverageNotes,
    required this.preservedLockedCueIds,
    required this.appendedCueIds,
    required this.skippedProposedCueIds,
    required this.droppedUnlockedCueIds,
    this.merged,
  });

  final bool ok;
  final CaptionAsrReapplyMode mode;
  final CaptionStore? merged;
  final List<String> issues;
  final List<String> coverageNotes;
  final List<String> preservedLockedCueIds;
  final List<String> appendedCueIds;
  final List<String> skippedProposedCueIds;
  final List<String> droppedUnlockedCueIds;

  /// Builds [SetCaptions] with `automatic: true`. Refuses when [ok] is false.
  SetCaptions toSetCaptions() {
    if (!ok || merged == null) {
      throw const StudioException('CAPTION_ASR_REAPPLY_FAILED');
    }
    return SetCaptions(merged!, automatic: true);
  }

  Map<String, Object?> toJson() => {
    'schema': 'studio.captionAsrReapply.v1',
    'ok': ok,
    'mode': mode.name,
    'issues': issues,
    'coverageNotes': coverageNotes,
    'preservedLockedCueIds': preservedLockedCueIds,
    'appendedCueIds': appendedCueIds,
    'skippedProposedCueIds': skippedProposedCueIds,
    'droppedUnlockedCueIds': droppedUnlockedCueIds,
    if (merged != null)
      'mergedCueIds': [for (final c in merged!.cues) c.id],
  };
}

/// Pure Dart planner: merge automatic ASR cues without overwriting hand-edits.
final class CaptionAsrReapplyPlanner {
  CaptionAsrReapplyPlanner._();

  static CaptionAsrReapplyPlan plan(CaptionAsrReapplyRequest request) =>
      planGraphs(
        existing: request.existing,
        proposed: request.proposed,
        mode: request.mode,
      );

  static CaptionAsrReapplyPlan planGraphs({
    required CaptionStore existing,
    required List<CaptionCue> proposed,
    CaptionAsrReapplyMode mode = CaptionAsrReapplyMode.replaceUnlocked,
  }) {
    final issues = <String>[];
    final notes = <String>{};
    final preservedIds = <String>[];
    final appendedIds = <String>[];
    final skippedIds = <String>[];
    final droppedIds = <String>[];

    final locked = <CaptionCue>[];
    final unlocked = <CaptionCue>[];
    for (final cue in existing.cues) {
      if (cue.manualFields.isNotEmpty) {
        locked.add(cue);
        preservedIds.add(cue.id);
        notes.add('preservedLocked');
      } else {
        unlocked.add(cue);
      }
    }

    final accepted = <CaptionCue>[];
    final lockedById = {for (final c in locked) c.id: c};

    for (final cue in proposed) {
      if (cue.manualFields.isNotEmpty) {
        issues.add('rejectedProposedManualFields');
        skippedIds.add(cue.id);
        notes.add('rejectedProposedManualFields');
        continue;
      }
      final prior = lockedById[cue.id];
      if (prior != null) {
        if (prior.text != cue.text ||
            prior.range.start != cue.range.start ||
            prior.range.end != cue.range.end) {
          issues.add('rejectedProposedIdCollision');
          skippedIds.add(cue.id);
          notes.add('rejectedProposedIdCollision');
          continue;
        }
        // Identical locked payload — already preserved; do not duplicate.
        skippedIds.add(cue.id);
        notes.add('skippedIdenticalLocked');
        continue;
      }
      if (mode == CaptionAsrReapplyMode.appendNonOverlapping) {
        if (existing.cues.any((c) => c.id == cue.id)) {
          skippedIds.add(cue.id);
          notes.add('skippedExistingId');
          continue;
        }
        if (_overlapsAny(cue.range, existing.cues)) {
          skippedIds.add(cue.id);
          notes.add(
            _overlapsAny(cue.range, locked)
                ? 'skippedOverlappingLocked'
                : 'skippedOverlappingExisting',
          );
          // Always record the append-mode umbrella note when anything existing blocks.
          notes.add('skippedOverlappingExisting');
          continue;
        }
      } else if (_overlapsAny(cue.range, locked)) {
        skippedIds.add(cue.id);
        notes.add('skippedOverlappingLocked');
        continue;
      }
      accepted.add(cue);
      appendedIds.add(cue.id);
      notes.add(
        mode == CaptionAsrReapplyMode.replaceUnlocked
            ? 'replacedUnlocked'
            : 'appendedProposed',
      );
    }

    if (issues.contains('rejectedProposedManualFields') ||
        issues.contains('rejectedProposedIdCollision')) {
      // Soft-skip individual bad proposed rows; only fail the plan when the
      // merge itself cannot form a store. Collision/manualFields are coverage.
    }

    if (_selfOverlaps(accepted)) {
      return _fail(
        mode: mode,
        issues: [...issues, 'proposedSelfOverlap'],
        coverageNotes: notes.toList()..sort(),
        preservedLockedCueIds: preservedIds,
        appendedCueIds: const [],
        skippedProposedCueIds: skippedIds,
        droppedUnlockedCueIds: droppedIds,
      );
    }

    final List<CaptionCue> mergedCues;
    switch (mode) {
      case CaptionAsrReapplyMode.replaceUnlocked:
        for (final cue in unlocked) {
          droppedIds.add(cue.id);
          notes.add('droppedUnlocked');
        }
        mergedCues = [...locked, ...accepted];
      case CaptionAsrReapplyMode.appendNonOverlapping:
        mergedCues = [...existing.cues, ...accepted];
    }

    if (_selfOverlaps(mergedCues)) {
      return _fail(
        mode: mode,
        issues: [...issues, 'mergedOverlap'],
        coverageNotes: notes.toList()..sort(),
        preservedLockedCueIds: preservedIds,
        appendedCueIds: const [],
        skippedProposedCueIds: skippedIds,
        droppedUnlockedCueIds: droppedIds,
      );
    }

    final CaptionStore store;
    try {
      store = CaptionStore(mergedCues);
    } on StudioException catch (e) {
      return _fail(
        mode: mode,
        issues: [...issues, e.code],
        coverageNotes: notes.toList()..sort(),
        preservedLockedCueIds: preservedIds,
        appendedCueIds: const [],
        skippedProposedCueIds: skippedIds,
        droppedUnlockedCueIds: droppedIds,
      );
    }

    preservedIds.sort();
    appendedIds.sort();
    skippedIds.sort();
    droppedIds.sort();
    final noteList = notes.toList()..sort();

    return CaptionAsrReapplyPlan._(
      ok: true,
      mode: mode,
      merged: store,
      issues: List.unmodifiable(issues),
      coverageNotes: List.unmodifiable(noteList),
      preservedLockedCueIds: List.unmodifiable(preservedIds),
      appendedCueIds: List.unmodifiable(appendedIds),
      skippedProposedCueIds: List.unmodifiable(skippedIds),
      droppedUnlockedCueIds: List.unmodifiable(droppedIds),
    );
  }

  static CaptionAsrReapplyPlan _fail({
    required CaptionAsrReapplyMode mode,
    required List<String> issues,
    required List<String> coverageNotes,
    required List<String> preservedLockedCueIds,
    required List<String> appendedCueIds,
    required List<String> skippedProposedCueIds,
    required List<String> droppedUnlockedCueIds,
  }) => CaptionAsrReapplyPlan._(
    ok: false,
    mode: mode,
    merged: null,
    issues: List.unmodifiable(issues),
    coverageNotes: List.unmodifiable(coverageNotes),
    preservedLockedCueIds: List.unmodifiable(preservedLockedCueIds),
    appendedCueIds: List.unmodifiable(appendedCueIds),
    skippedProposedCueIds: List.unmodifiable(skippedProposedCueIds),
    droppedUnlockedCueIds: List.unmodifiable(droppedUnlockedCueIds),
  );

  static bool _overlapsAny(TimeRange range, Iterable<CaptionCue> cues) {
    for (final cue in cues) {
      if (range.overlaps(cue.range)) return true;
    }
    return false;
  }

  static bool _selfOverlaps(List<CaptionCue> cues) {
    final sorted = [...cues]
      ..sort((a, b) {
        final n = a.range.start.compareTo(b.range.start);
        return n == 0 ? a.id.compareTo(b.id) : n;
      });
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i - 1].range.overlaps(sorted[i].range)) return true;
    }
    return false;
  }
}
