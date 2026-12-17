import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Read-only preview of a clip's before/after rational ranges for a planned
/// Slip, Roll, or Slide trim operation.
final class PlannedClipRange {
  const PlannedClipRange({
    required this.clipId,
    required this.trackId,
    required this.beforeTimelineStart,
    required this.beforeTimelineDuration,
    required this.afterTimelineStart,
    required this.afterTimelineDuration,
    required this.beforeSourceStart,
    required this.beforeSourceDuration,
    required this.afterSourceStart,
    required this.afterSourceDuration,
  });

  final String clipId;
  final String trackId;
  final Q beforeTimelineStart;
  final Q beforeTimelineDuration;
  final Q afterTimelineStart;
  final Q afterTimelineDuration;
  final Q beforeSourceStart;
  final Q beforeSourceDuration;
  final Q afterSourceStart;
  final Q afterSourceDuration;
}

/// Result of a read-only [TrimPlanner] evaluation. Never mutates the document
/// or history.
final class TrimPlanResult {
  const TrimPlanResult._({
    required this.isLegal,
    this.refusalCode,
    this.affectedClips = const [],
  });

  const TrimPlanResult.legal(List<PlannedClipRange> affectedClips)
      : this._(isLegal: true, affectedClips: affectedClips);

  const TrimPlanResult.refused(String refusalCode)
      : this._(isLegal: false, refusalCode: refusalCode);

  final bool isLegal;
  final String? refusalCode;
  final List<PlannedClipRange> affectedClips;
}

/// Result of checking whether a prior `SlipClip`, `RollCut`, or `SlideClip`
/// command can be locally field-inverted on [current] without falling back to
/// `restoreSnapshot`.
final class FieldInvertEligibility {
  const FieldInvertEligibility({
    required this.canFieldInvert,
    required this.conflictCodes,
  });

  final bool canFieldInvert;
  final List<String> conflictCodes;
}

/// Pure-Dart read-only planner for `SlipClip`, `RollCut`, and `SlideClip`.
///
/// Shares the exact rational `Q` boundary formulas and validation rules of
/// [applyEdit], refuses speed-curve clips honestly with
/// `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`, and never writes to the document
/// or command history.
abstract final class TrimPlanner {
  static const String speedCurveEffectKind = 'studio.fx/speedCurve@1.0.0';
  static const String speedCurveRefusalCode =
      'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE';

  static TrimPlanResult planSlip(
    ProjectDocument document, {
    required String clipId,
    required Q sourceDelta,
  }) {
    return _plan(document, SlipClip(clipId, sourceDelta), [clipId]);
  }

  static TrimPlanResult planRoll(
    ProjectDocument document, {
    required String leftId,
    required String rightId,
    required Q delta,
  }) {
    return _plan(document, RollCut(leftId, rightId, delta), [leftId, rightId]);
  }

  static TrimPlanResult planSlide(
    ProjectDocument document, {
    required String leftId,
    required String clipId,
    required String rightId,
    required Q delta,
  }) {
    return _plan(
      document,
      SlideClip(leftId, clipId, rightId, delta),
      [leftId, clipId, rightId],
    );
  }

  static bool _hasSpeedCurve(ProjectDocument document, Set<String> clipIds) {
    final json = document.toJson();
    final speedCurveEffectIds = <String>{};
    final effects = (json['effects'] as List?) ?? const [];
    for (final raw in effects) {
      if (raw is! Map) continue;
      final kind = raw['type'] ?? raw['kind'] ?? raw['definitionId'];
      if (kind != speedCurveEffectType && kind != speedCurveEffectKind) continue;
      final id = raw['id'];
      if (id is String) speedCurveEffectIds.add(id);
      final owner = raw['owner'];
      if (owner is Map &&
          owner['kind'] == 'clip' &&
          clipIds.contains(owner['id'])) {
        return true;
      }
      final targetClipId = raw['clipId'];
      if (targetClipId is String && clipIds.contains(targetClipId)) {
        return true;
      }
    }
    final tracks = (json['sequences'][0]['tracks'] as List?) ?? const [];
    for (final track in tracks) {
      for (final item in (track['items'] as List?) ?? const []) {
        if (item is! Map || !clipIds.contains(item['id'])) continue;
        final effectIds = (item['effectIds'] as List?) ?? const [];
        for (final eid in effectIds) {
          if (eid is String && speedCurveEffectIds.contains(eid)) {
            return true;
          }
        }
        final timeMap = item['timeMap'];
        if (timeMap is Map && timeMap['kind'] != 'linear') {
          return true;
        }
      }
    }
    return false;
  }

  static Map<String, ({String trackId, Map<String, dynamic> clip})>
      _indexClips(ProjectDocument document) {
    final result = <String, ({String trackId, Map<String, dynamic> clip})>{};
    final tracks = document.toJson()['sequences'][0]['tracks'] as List;
    for (final track in tracks) {
      final trackId = track['id'] as String;
      for (final item in track['items'] as List) {
        if (item is Map<String, dynamic> && item['source'] != null) {
          result[item['id'] as String] = (trackId: trackId, clip: item);
        }
      }
    }
    return result;
  }

  static TrimPlanResult _plan(
    ProjectDocument document,
    EditOperation operation,
    List<String> targetClipIds,
  ) {
    if (_hasSpeedCurve(document, targetClipIds.toSet())) {
      return const TrimPlanResult.refused(speedCurveRefusalCode);
    }
    final beforeIndex = _indexClips(document);
    var counter = 0;
    String nextVersion(String id) {
      final s = document.toJson()['sequences'][0];
      if (id == s['id']) {
        return (int.parse(s['version'] as String) + 1).toString();
      }
      final existing = beforeIndex[id]?.clip;
      if (existing != null && existing['version'] is String) {
        return (int.parse(existing['version'] as String) + 1).toString();
      }
      return '1';
    }

    try {
      final preview = applyEdit(
        document,
        operation,
        nextVersion: nextVersion,
        newId: () => 'plan-${counter++}',
      );
      final afterIndex = _indexClips(preview);
      final planned = <PlannedClipRange>[];
      for (final id in targetClipIds) {
        final before = beforeIndex[id];
        final after = afterIndex[id];
        if (before == null || after == null) continue;
        planned.add(
          PlannedClipRange(
            clipId: id,
            trackId: after.trackId,
            beforeTimelineStart: Q.fromJson(before.clip['timelineRange']['start']),
            beforeTimelineDuration:
                Q.fromJson(before.clip['timelineRange']['duration']),
            afterTimelineStart: Q.fromJson(after.clip['timelineRange']['start']),
            afterTimelineDuration:
                Q.fromJson(after.clip['timelineRange']['duration']),
            beforeSourceStart: Q.fromJson(before.clip['sourceRange']['start']),
            beforeSourceDuration:
                Q.fromJson(before.clip['sourceRange']['duration']),
            afterSourceStart: Q.fromJson(after.clip['sourceRange']['start']),
            afterSourceDuration:
                Q.fromJson(after.clip['sourceRange']['duration']),
          ),
        );
      }
      return TrimPlanResult.legal(List.unmodifiable(planned));
    } on StudioException catch (e) {
      return TrimPlanResult.refused(e.code);
    }
  }

  /// Evaluates whether a prior `SlipClip`, `RollCut`, or `SlideClip` can be
  /// locally field-inverted on [current] (preserving `InversePatch` kind).
  static FieldInvertEligibility evaluateFieldInvertEligibility({
    required ProjectDocument current,
    required ProjectDocument beforeOperation,
    required ProjectDocument afterOperation,
    required EditOperation operation,
  }) {
    final targetIds = switch (operation) {
      SlipClip(:final clipId) => <String>{clipId},
      RollCut(:final leftId, :final rightId) => <String>{leftId, rightId},
      SlideClip(:final leftId, :final clipId, :final rightId) => <String>{
          leftId,
          clipId,
          rightId,
        },
      _ => const <String>{},
    };
    if (targetIds.isEmpty) {
      return const FieldInvertEligibility(
        canFieldInvert: false,
        conflictCodes: ['UNSUPPORTED_OPERATION'],
      );
    }
    final conflicts = <String>[];
    if (_hasSpeedCurve(current, targetIds)) {
      conflicts.add(speedCurveRefusalCode);
    }
    final currentIndex = _indexClips(current);
    final tracks = current.toJson()['sequences'][0]['tracks'] as List;
    final lockedTrackIds = {
      for (final t in tracks)
        if (t['locked'] == true) t['id'] as String,
    };
    for (final id in targetIds) {
      final entry = currentIndex[id];
      if (entry == null) {
        conflicts.add('REF_NOT_FOUND');
      } else if (lockedTrackIds.contains(entry.trackId)) {
        conflicts.add('TRACK_LOCKED');
      }
    }
    final changes = documentFieldChanges(
      beforeOperation.toJson(),
      afterOperation.toJson(),
    );
    if (fieldInvertConflicts(current.toJson(), changes)) {
      conflicts.add('FIELD_INVERT_CONFLICT');
    }
    final unique = conflicts.toSet().toList(growable: false);
    return FieldInvertEligibility(
      canFieldInvert: unique.isEmpty,
      conflictCodes: List.unmodifiable(unique),
    );
  }
}

/// Read-only out-of-sync offset indicator for a linked clip whose actual
/// timeline start drifted from `anchorStart + expectedOffset`.
final class LinkOutOfSyncOffset {
  const LinkOutOfSyncOffset({
    required this.linkGroupId,
    required this.anchorClipId,
    required this.clipId,
    required this.drift,
  });

  final String linkGroupId;
  final String anchorClipId;
  final String clipId;
  final Q drift;

  String get formattedBadge {
    final seconds = drift.n.toDouble() / drift.d.toDouble();
    final sign = seconds >= 0 ? '+' : '-';
    return '$sign${seconds.abs().toStringAsFixed(2)}s';
  }
}

/// Result of evaluating the `syncLock × locked × link × allowOutOfSync` matrix.
final class SyncLockInteractionDecision {
  const SyncLockInteractionDecision({
    required this.allowed,
    this.refusalCode,
    this.syncParticipatingTrackIds = const [],
    this.skippedLockedSyncTrackIds = const [],
  });

  final bool allowed;
  final String? refusalCode;
  final List<String> syncParticipatingTrackIds;
  final List<String> skippedLockedSyncTrackIds;
}

/// Pure-Dart read-only inspector for the `syncLock × locked × link × allowOutOfSync`
/// interaction matrix and out-of-sync link offset badges (no schema v9 change).
abstract final class SyncLockOutOfSyncInspector {
  static SyncLockInteractionDecision evaluateSyncLockInteraction(
    ProjectDocument document, {
    required String targetTrackId,
    bool allowOutOfSync = false,
  }) {
    final tracks = document.toJson()['sequences'][0]['tracks'] as List;
    Map<String, dynamic>? targetTrack;
    for (final t in tracks) {
      if (t['id'] == targetTrackId) {
        targetTrack = t as Map<String, dynamic>;
        break;
      }
    }
    if (targetTrack == null) {
      return const SyncLockInteractionDecision(
        allowed: false,
        refusalCode: 'REF_NOT_FOUND',
      );
    }
    if (targetTrack['locked'] == true) {
      return const SyncLockInteractionDecision(
        allowed: false,
        refusalCode: 'TRACK_LOCKED',
      );
    }

    final participating = <String>[targetTrackId];
    final skippedLocked = <String>[];
    for (final t in tracks) {
      final id = t['id'] as String;
      if (id == targetTrackId) continue;
      final isSyncLocked = t['syncLock'] == true;
      final isLocked = t['locked'] == true;
      if (!isSyncLocked) continue;

      if (isLocked) {
        if (!allowOutOfSync) {
          return const SyncLockInteractionDecision(
            allowed: false,
            refusalCode: 'SYNC_LOCKED',
          );
        }
        skippedLocked.add(id);
      } else if (!allowOutOfSync) {
        participating.add(id);
      }
    }

    return SyncLockInteractionDecision(
      allowed: true,
      syncParticipatingTrackIds: List.unmodifiable(participating),
      skippedLockedSyncTrackIds: List.unmodifiable(skippedLocked),
    );
  }

  static List<LinkOutOfSyncOffset> computeLinkOutOfSyncOffsets(
    ProjectDocument document,
  ) {
    final json = document.toJson();
    final clipStarts = <String, Q>{};
    for (final t in json['sequences'][0]['tracks'] as List) {
      for (final item in t['items'] as List) {
        if (item is Map && item['source'] != null) {
          clipStarts[item['id'] as String] =
              Q.fromJson(item['timelineRange']['start']);
        }
      }
    }
    final result = <LinkOutOfSyncOffset>[];
    final linkGroups = (json['linkGroups'] as List?) ?? const [];
    for (final g in linkGroups) {
      final groupId = g['id'] as String;
      final anchorId = g['anchorClipId'] as String;
      final anchorStart = clipStarts[anchorId];
      if (anchorStart == null) continue;
      for (final m in (g['members'] as List?) ?? const []) {
        final memberId = m['clipId'] as String;
        final memberStart = clipStarts[memberId];
        if (memberStart == null) continue;
        final expectedOffset = Q.fromJson(m['offset']);
        final drift = (memberStart - anchorStart) - expectedOffset;
        if (drift != Q.of(0)) {
          result.add(
            LinkOutOfSyncOffset(
              linkGroupId: groupId,
              anchorClipId: anchorId,
              clipId: memberId,
              drift: drift,
            ),
          );
        }
      }
    }
    return List.unmodifiable(result);
  }
}
