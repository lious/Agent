/// Deterministic dialogue-driven B-roll / insert placement planner.
/// Web-safe: no dart:io.
library;

import 'broll_insert_config.dart';
import 'broll_insert_json.dart';
import 'broll_insert_models.dart';
import 'broll_insert_plan.dart';

/// Matches dialogue cues against a B-roll library, suppresses hook /
/// gap / coverage / duplicate violations, and compiles a
/// [BrollInsertPlan] with a deterministic FFmpeg overlay graph.
///
/// This planner does not run FFmpeg.
final class BrollInsertPlanner {
  const BrollInsertPlanner();

  /// Plan V2 B-roll inserts for [cues] against [candidates].
  ///
  /// [sourceDurationMs] must be `> 0`. Cue ids and clip ids must be
  /// unique. Illegal windows or non-finite inputs are rejected.
  BrollInsertPlan plan({
    required BrollInsertConfig config,
    required int sourceDurationMs,
    required List<DialogueCue> cues,
    required List<BrollCandidate> candidates,
  }) {
    requirePositiveInt(sourceDurationMs, 'sourceDurationMs');
    _validateUniqueIds(cues, candidates);

    final hookProtectMs = config.hookProtectMs > sourceDurationMs
        ? sourceDurationMs
        : config.hookProtectMs;

    final suppressed = <SuppressedBrollCandidate>[];
    final drafts = <_MatchDraft>[];

    for (final cue in cues) {
      for (final candidate in candidates) {
        final matchedTags = _intersection(cue.matchTags, candidate.tags);
        if (matchedTags.isEmpty) {
          suppressed.add(
            SuppressedBrollCandidate(
              clipId: candidate.clipId,
              cueId: cue.cueId,
              reason: BrollSuppressedReason.noTagOverlap,
              timestampMs: cue.startMs,
            ),
          );
          continue;
        }
        drafts.add(
          _MatchDraft(
            cue: cue,
            candidate: candidate,
            matchedTags: matchedTags,
            matchScore: _matchScore(
              overlapCount: matchedTags.length,
              priority: candidate.priority,
            ),
          ),
        );
      }
    }

    drafts.sort(_compareDrafts);

    final acceptedDrafts = <_PlacedDraft>[];
    final usedClipIds = <String>{};

    for (final draft in drafts) {
      final cue = draft.cue;
      final candidate = draft.candidate;
      final stamp = cue.startMs;

      if (usedClipIds.contains(candidate.clipId)) {
        suppressed.add(
          SuppressedBrollCandidate(
            clipId: candidate.clipId,
            cueId: cue.cueId,
            reason: BrollSuppressedReason.duplicateClip,
            timestampMs: stamp,
          ),
        );
        continue;
      }

      if (cue.startMs >= sourceDurationMs || cue.endMs <= 0) {
        suppressed.add(
          SuppressedBrollCandidate(
            clipId: candidate.clipId,
            cueId: cue.cueId,
            reason: BrollSuppressedReason.outsideTimeline,
            timestampMs: stamp,
          ),
        );
        continue;
      }

      if (candidate.durationMs < config.minClipDurationMs) {
        suppressed.add(
          SuppressedBrollCandidate(
            clipId: candidate.clipId,
            cueId: cue.cueId,
            reason: BrollSuppressedReason.clipTooShort,
            timestampMs: stamp,
          ),
        );
        continue;
      }

      final placement = _tryPlace(
        config: config,
        sourceDurationMs: sourceDurationMs,
        hookProtectMs: hookProtectMs,
        draft: draft,
        accepted: acceptedDrafts,
      );
      if (placement.reason != null) {
        suppressed.add(
          SuppressedBrollCandidate(
            clipId: candidate.clipId,
            cueId: cue.cueId,
            reason: placement.reason!,
            timestampMs: placement.timestampMs,
          ),
        );
        continue;
      }

      acceptedDrafts.add(placement.draft!);
      usedClipIds.add(candidate.clipId);
    }

    acceptedDrafts.sort((a, b) => a.videoStartMs.compareTo(b.videoStartMs));

    final inserts = <BrollInsertPlacement>[
      for (var i = 0; i < acceptedDrafts.length; i++)
        acceptedDrafts[i].toPlacement(insertIndex: i),
    ];

    suppressed.sort(_compareSuppressed);

    final coverage = buildBrollCoverageStats(
      sourceDurationMs: sourceDurationMs,
      hookProtectedMs: hookProtectMs,
      cuesTotal: cues.length,
      inserts: inserts,
      suppressed: suppressed,
    );

    return BrollInsertPlan(
      config: config,
      sourceDurationMs: sourceDurationMs,
      inserts: inserts,
      coverage: coverage,
      suppressed: suppressed,
    );
  }

  static void _validateUniqueIds(
    List<DialogueCue> cues,
    List<BrollCandidate> candidates,
  ) {
    final cueIds = <String>{};
    for (var i = 0; i < cues.length; i++) {
      final id = cues[i].cueId;
      if (!cueIds.add(id)) {
        throw ArgumentError.value(id, 'cues[$i].cueId', 'must be unique');
      }
    }
    final clipIds = <String>{};
    for (var i = 0; i < candidates.length; i++) {
      final id = candidates[i].clipId;
      if (!clipIds.add(id)) {
        throw ArgumentError.value(
          id,
          'candidates[$i].clipId',
          'must be unique',
        );
      }
    }
  }

  /// Deterministic score: tag-overlap count plus a bounded contribution
  /// from [priority] in `(-0.5, 0.5)`. A larger intersection always
  /// ranks above any finite integer priority difference.
  static double _matchScore({
    required int overlapCount,
    required int priority,
  }) {
    requirePositiveInt(overlapCount, 'overlapCount');
    final priorityUnit = priority.toDouble();
    final bounded = priorityUnit / (1.0 + priorityUnit.abs()) * 0.5;
    return canonicalDouble(overlapCount + bounded, 'matchScore');
  }

  static List<String> _intersection(List<String> left, List<String> right) {
    if (left.isEmpty || right.isEmpty) return const <String>[];
    final rightSet = right.toSet();
    final out = <String>[];
    final seen = <String>{};
    for (final tag in left) {
      if (rightSet.contains(tag) && seen.add(tag)) {
        out.add(tag);
      }
    }
    out.sort();
    return unmodifiableList(out);
  }

  static int _compareDrafts(_MatchDraft a, _MatchDraft b) {
    final scoreCmp = b.matchScore.compareTo(a.matchScore);
    if (scoreCmp != 0) return scoreCmp;
    final priorityCmp = b.candidate.priority.compareTo(a.candidate.priority);
    if (priorityCmp != 0) return priorityCmp;
    final cueCmp = a.cue.startMs.compareTo(b.cue.startMs);
    if (cueCmp != 0) return cueCmp;
    final clipCmp = a.candidate.clipId.compareTo(b.candidate.clipId);
    if (clipCmp != 0) return clipCmp;
    return a.cue.cueId.compareTo(b.cue.cueId);
  }

  static int _compareSuppressed(
    SuppressedBrollCandidate a,
    SuppressedBrollCandidate b,
  ) {
    final timeCmp = a.timestampMs.compareTo(b.timestampMs);
    if (timeCmp != 0) return timeCmp;
    final reasonCmp = a.reason.id.compareTo(b.reason.id);
    if (reasonCmp != 0) return reasonCmp;
    final cueCmp = a.cueId.compareTo(b.cueId);
    if (cueCmp != 0) return cueCmp;
    return a.clipId.compareTo(b.clipId);
  }

  static _PlacementAttempt _tryPlace({
    required BrollInsertConfig config,
    required int sourceDurationMs,
    required int hookProtectMs,
    required _MatchDraft draft,
    required List<_PlacedDraft> accepted,
  }) {
    final cue = draft.cue;
    final candidate = draft.candidate;
    final fps = config.fps;

    var rawStart = cue.startMs;
    var shiftedForHook = false;
    if (rawStart < hookProtectMs) {
      rawStart = hookProtectMs;
      shiftedForHook = true;
    }
    if (rawStart >= sourceDurationMs) {
      return _PlacementAttempt(
        reason: shiftedForHook
            ? BrollSuppressedReason.hookProtect
            : BrollSuppressedReason.outsideTimeline,
        timestampMs: cue.startMs,
      );
    }

    // After a hook shift the window must still overlap the original cue.
    if (rawStart >= cue.endMs) {
      return _PlacementAttempt(
        reason: shiftedForHook
            ? BrollSuppressedReason.hookProtect
            : BrollSuppressedReason.outsideTimeline,
        timestampMs: cue.startMs,
      );
    }

    final start = alignTimestampMsAtOrAfter(rawStart, hookProtectMs, fps);
    if (start >= sourceDurationMs || start >= cue.endMs) {
      return _PlacementAttempt(
        reason: shiftedForHook
            ? BrollSuppressedReason.hookProtect
            : BrollSuppressedReason.outsideTimeline,
        timestampMs: start < sourceDurationMs ? start : cue.startMs,
      );
    }
    if (start < hookProtectMs) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.hookProtect,
        timestampMs: start,
      );
    }

    final maxEndByNeighbors = _maxEndLimitedByAccepted(
      start: start,
      sourceDurationMs: sourceDurationMs,
      minGapMs: config.minGapMs,
      accepted: accepted,
    );
    if (maxEndByNeighbors == null) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.minGap,
        timestampMs: start,
      );
    }

    final remaining = maxEndByNeighbors - start;
    final cueDuration = cue.durationMs;
    final maxAllowed = _minPositive([
      config.maxClipDurationMs,
      candidate.durationMs,
      remaining,
    ]);
    if (maxAllowed < config.minClipDurationMs) {
      final reason = remaining < config.minClipDurationMs
          ? (remaining <= 0
                ? BrollSuppressedReason.minGap
                : BrollSuppressedReason.clipTooShort)
          : BrollSuppressedReason.clipTooShort;
      return _PlacementAttempt(reason: reason, timestampMs: start);
    }

    var desired = cueDuration;
    if (desired < config.minClipDurationMs) {
      desired = config.minClipDurationMs;
    }
    if (desired > maxAllowed) {
      desired = maxAllowed;
    }

    var end = alignTimestampMsAtOrBefore(start + desired, maxEndByNeighbors, fps);
    if (end - start < config.minClipDurationMs) {
      final needed = start + config.minClipDurationMs;
      end = alignTimestampMsAtOrAfter(needed, start + 1, fps);
      if (end > maxEndByNeighbors) {
        end = alignTimestampMsAtOrBefore(
          maxEndByNeighbors,
          maxEndByNeighbors,
          fps,
        );
      }
    }
    if (end <= start) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.clipTooShort,
        timestampMs: start,
      );
    }
    if (end - start < config.minClipDurationMs) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.clipTooShort,
        timestampMs: start,
      );
    }
    if (end - start > config.maxClipDurationMs) {
      end = alignTimestampMsAtOrBefore(
        start + config.maxClipDurationMs,
        maxEndByNeighbors,
        fps,
      );
    }
    if (end <= start || end - start < config.minClipDurationMs) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.clipTooShort,
        timestampMs: start,
      );
    }
    if (end > sourceDurationMs) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.outsideTimeline,
        timestampMs: start,
      );
    }

    // Must still overlap the original cue after alignment.
    if (end <= cue.startMs || start >= cue.endMs) {
      return _PlacementAttempt(
        reason: shiftedForHook
            ? BrollSuppressedReason.hookProtect
            : BrollSuppressedReason.outsideTimeline,
        timestampMs: start,
      );
    }

    final durationMs = end - start;
    final acceptedDuration = accepted.fold<int>(
      0,
      (sum, item) => sum + item.durationMs,
    );
    final nextRatio = canonicalDouble(
      (acceptedDuration + durationMs) / sourceDurationMs,
      'coverageRatio',
    );
    if (nextRatio > config.maxCoverageRatio) {
      return _PlacementAttempt(
        reason: BrollSuppressedReason.maxCoverage,
        timestampMs: start,
      );
    }

    final audio = _audioWindow(
      config: config,
      sourceDurationMs: sourceDurationMs,
      fps: fps,
      videoStartMs: start,
      videoEndMs: end,
    );

    return _PlacementAttempt(
      draft: _PlacedDraft(
        cue: cue,
        candidate: candidate,
        matchedTags: draft.matchedTags,
        matchScore: draft.matchScore,
        videoStartMs: start,
        videoEndMs: end,
        durationMs: durationMs,
        sourceInMs: 0,
        sourceOutMs: durationMs,
        audioStartMs: audio.startMs,
        audioEndMs: audio.endMs,
        jCutLeadMs: audio.jCutLeadMs,
        lCutTrailMs: audio.lCutTrailMs,
        audioLeadKind: audio.kind,
      ),
      timestampMs: start,
    );
  }

  /// Returns the latest exclusive end the new insert may use, or
  /// `null` when [start] itself collides with an accepted window or
  /// its min-gap padding.
  static int? _maxEndLimitedByAccepted({
    required int start,
    required int sourceDurationMs,
    required int minGapMs,
    required List<_PlacedDraft> accepted,
  }) {
    var maxEnd = sourceDurationMs;
    for (final other in accepted) {
      final paddedStart = other.videoStartMs - minGapMs;
      final paddedEnd = other.videoEndMs + minGapMs;
      if (start < other.videoEndMs && start + 1 > other.videoStartMs) {
        return null;
      }
      if (start >= paddedStart && start < paddedEnd) {
        return null;
      }
      if (other.videoStartMs >= start && other.videoStartMs < maxEnd) {
        final limited = other.videoStartMs - minGapMs;
        if (limited < maxEnd) maxEnd = limited;
      }
    }
    if (maxEnd <= start) return null;
    return maxEnd;
  }

  static int _minPositive(List<int> values) {
    var best = values.first;
    for (final value in values) {
      if (value < best) best = value;
    }
    return best;
  }

  static _AudioWindow _audioWindow({
    required BrollInsertConfig config,
    required int sourceDurationMs,
    required double fps,
    required int videoStartMs,
    required int videoEndMs,
  }) {
    var audioStart = videoStartMs - config.jCutLeadMs;
    if (audioStart < 0) audioStart = 0;
    audioStart = alignTimestampMsToFps(audioStart, fps);
    if (audioStart > videoStartMs) audioStart = videoStartMs;
    if (audioStart < 0) audioStart = 0;

    var audioEnd = videoEndMs + config.lCutTrailMs;
    if (audioEnd > sourceDurationMs) audioEnd = sourceDurationMs;
    audioEnd = alignTimestampMsToFps(audioEnd, fps);
    if (audioEnd < videoEndMs) audioEnd = videoEndMs;
    if (audioEnd > sourceDurationMs) {
      audioEnd = alignTimestampMsAtOrBefore(
        sourceDurationMs,
        sourceDurationMs,
        fps,
      );
      if (audioEnd < videoEndMs) audioEnd = videoEndMs;
      if (audioEnd > sourceDurationMs) audioEnd = sourceDurationMs;
    }

    final jCutLeadMs = videoStartMs - audioStart;
    final lCutTrailMs = audioEnd - videoEndMs;
    return _AudioWindow(
      startMs: audioStart,
      endMs: audioEnd,
      jCutLeadMs: jCutLeadMs,
      lCutTrailMs: lCutTrailMs,
      kind: audioLeadKindFor(jCutLeadMs: jCutLeadMs, lCutTrailMs: lCutTrailMs),
    );
  }
}

class _MatchDraft {
  const _MatchDraft({
    required this.cue,
    required this.candidate,
    required this.matchedTags,
    required this.matchScore,
  });

  final DialogueCue cue;
  final BrollCandidate candidate;
  final List<String> matchedTags;
  final double matchScore;
}

class _PlacedDraft {
  const _PlacedDraft({
    required this.cue,
    required this.candidate,
    required this.matchedTags,
    required this.matchScore,
    required this.videoStartMs,
    required this.videoEndMs,
    required this.durationMs,
    required this.sourceInMs,
    required this.sourceOutMs,
    required this.audioStartMs,
    required this.audioEndMs,
    required this.jCutLeadMs,
    required this.lCutTrailMs,
    required this.audioLeadKind,
  });

  final DialogueCue cue;
  final BrollCandidate candidate;
  final List<String> matchedTags;
  final double matchScore;
  final int videoStartMs;
  final int videoEndMs;
  final int durationMs;
  final int sourceInMs;
  final int sourceOutMs;
  final int audioStartMs;
  final int audioEndMs;
  final int jCutLeadMs;
  final int lCutTrailMs;
  final AudioLeadKind audioLeadKind;

  BrollInsertPlacement toPlacement({required int insertIndex}) {
    return BrollInsertPlacement(
      insertIndex: insertIndex,
      insertId: insertIdForIndex(insertIndex),
      clipId: candidate.clipId,
      cueId: cue.cueId,
      videoStartMs: videoStartMs,
      videoEndMs: videoEndMs,
      durationMs: durationMs,
      sourceInMs: sourceInMs,
      sourceOutMs: sourceOutMs,
      audioStartMs: audioStartMs,
      audioEndMs: audioEndMs,
      jCutLeadMs: jCutLeadMs,
      lCutTrailMs: lCutTrailMs,
      audioLeadKind: audioLeadKind,
      matchScore: matchScore,
      matchedTags: matchedTags,
    );
  }
}

class _PlacementAttempt {
  const _PlacementAttempt({
    this.draft,
    this.reason,
    required this.timestampMs,
  });

  final _PlacedDraft? draft;
  final BrollSuppressedReason? reason;
  final int timestampMs;
}

class _AudioWindow {
  const _AudioWindow({
    required this.startMs,
    required this.endMs,
    required this.jCutLeadMs,
    required this.lCutTrailMs,
    required this.kind,
  });

  final int startMs;
  final int endMs;
  final int jCutLeadMs;
  final int lCutTrailMs;
  final AudioLeadKind kind;
}
