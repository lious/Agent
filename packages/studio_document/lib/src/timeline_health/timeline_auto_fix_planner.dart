part of 'timeline_health.dart';

/// Builds a scored [TimelineHealthReport] and lossless auto-fix actions.
final class TimelineAutoFixPlanner {
  const TimelineAutoFixPlanner();

  /// Analyze [snapshot] (or reuse [issues]) and produce a scored report.
  TimelineHealthReport plan(
    TimelineHealthSnapshot snapshot, {
    TimelineHealthConfig? config,
    List<TimelineHealthIssue>? issues,
  }) {
    final resolved = config ?? TimelineHealthConfig.defaults;
    final analyzed =
        issues ??
        const TimelineHealthAnalyzer().analyze(snapshot, config: resolved);
    final sorted = [...analyzed]..sort(_compareIssues);

    var errorCount = 0;
    var warningCount = 0;
    var infoCount = 0;
    final categoryCounts = <String, int>{
      for (final category in TimelineHealthCategory.values) category.name: 0,
    };
    for (final issue in sorted) {
      switch (issue.severity) {
        case TimelineHealthSeverity.error:
          errorCount++;
        case TimelineHealthSeverity.warning:
          warningCount++;
        case TimelineHealthSeverity.info:
          infoCount++;
      }
      categoryCounts[issue.category.name] =
          (categoryCounts[issue.category.name] ?? 0) + 1;
    }

    final healthScore = _computeHealthScore(
      errorCount: errorCount,
      warningCount: warningCount,
      infoCount: infoCount,
      config: resolved,
    );
    final grade = _gradeFor(
      healthScore: healthScore,
      issueCount: sorted.length,
      errorCount: errorCount,
    );

    final fixActions = <TimelineFixAction>[];
    final manualReview = <String>[];
    for (final issue in sorted) {
      final action = _actionFor(snapshot, resolved, issue);
      if (action != null) {
        fixActions.add(action);
      } else {
        manualReview.add(issue.issueId);
      }
    }

    return TimelineHealthReport(
      projectId: snapshot.projectId,
      timelineId: snapshot.timelineId,
      programDurationMs: snapshot.resolvedProgramDurationMs,
      snapshotHash: snapshot.canonicalHash,
      configHash: resolved.canonicalHash,
      healthScore: healthScore,
      grade: grade,
      stats: TimelineHealthStats(
        issueCount: sorted.length,
        errorCount: errorCount,
        warningCount: warningCount,
        infoCount: infoCount,
        fixActionCount: fixActions.length,
        manualReviewCount: manualReview.length,
        categoryCounts: Map<String, int>.unmodifiable(categoryCounts),
      ),
      issues: sorted,
      fixActions: fixActions,
      manualReviewIssueIds: manualReview,
    );
  }

  /// Apply safe, reversible fixes. Never mutates [snapshot].
  TimelineFixPreview applySafeFixes(
    TimelineHealthSnapshot snapshot,
    TimelineHealthReport plan,
  ) {
    final before = TimelineHealthSnapshot.fromJson(snapshot.toJson());
    var current = TimelineHealthSnapshot.fromJson(snapshot.toJson());
    final applied = <TimelineFixAction>[];
    for (final action in plan.fixActions) {
      final next = _applyAction(current, action);
      if (next == null) continue;
      current = next;
      applied.add(action);
    }
    return TimelineFixPreview(
      before: before,
      after: current,
      appliedActions: applied,
    );
  }

  int _computeHealthScore({
    required int errorCount,
    required int warningCount,
    required int infoCount,
    required TimelineHealthConfig config,
  }) {
    final deduction = _saturatingAdd(
      _saturatingAdd(
        _saturatingMul(errorCount, config.errorPenalty),
        _saturatingMul(warningCount, config.warningPenalty),
      ),
      _saturatingMul(infoCount, config.infoPenalty),
    );
    return _clampInt(100 - deduction, 0, 100);
  }

  TimelineHealthGrade _gradeFor({
    required int healthScore,
    required int issueCount,
    required int errorCount,
  }) {
    if (issueCount == 0) return TimelineHealthGrade.healthy;
    if (errorCount == 0 &&
        healthScore >= timelineHealthNeedsAttentionMinScore) {
      return TimelineHealthGrade.needsAttention;
    }
    return TimelineHealthGrade.critical;
  }

  bool _trackLocked(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    String? trackId,
  ) {
    if (config.autoFixLockedTracks) return false;
    if (trackId == null) return false;
    return snapshot.trackById(trackId)?.locked ?? false;
  }

  TimelineFixAction? _actionFor(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    TimelineHealthIssue issue,
  ) {
    switch (issue.code) {
      case TimelineHealthCodes.microGap:
        return _planSnapCloseMicroGap(snapshot, config, issue);
      case TimelineHealthCodes.orphanKeyframe:
        return _planKeyframeFix(snapshot, config, issue);
      case TimelineHealthCodes.captionExceedsProgramEnd:
        return _planTrimCaption(snapshot, config, issue);
      case TimelineHealthCodes.emptyCaption:
        return _planRemoveEmptyCaption(snapshot, config, issue);
      case TimelineHealthCodes.emptyTrack:
        return _planRemoveEmptyTrack(snapshot, config, issue);
      default:
        return null;
    }
  }

  TimelineFixAction? _planSnapCloseMicroGap(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    TimelineHealthIssue issue,
  ) {
    if (issue.relatedIds.length < 2 ||
        issue.gapMs == null ||
        issue.gapMs! <= 0) {
      return null;
    }
    if (_trackLocked(snapshot, config, issue.trackId)) return null;
    final prev = snapshot.clipById(issue.relatedIds[0]);
    final next = snapshot.clipById(issue.relatedIds[1]);
    if (prev == null || next == null) return null;

    final gapMs = issue.gapMs!;
    final asset = prev.assetId.isEmpty
        ? null
        : snapshot.assetById(prev.assetId);
    final canExtendPrevious =
        asset == null || (prev.sourceOutMs + gapMs) <= asset.durationMs;

    if (canExtendPrevious) {
      final after = prev.copyWith(
        endMs: prev.endMs + gapMs,
        sourceOutMs: prev.sourceOutMs + gapMs,
      );
      return TimelineFixAction(
        actionId: 'snapCloseMicroGap:${issue.issueId}',
        issueId: issue.issueId,
        kind: TimelineFixActionKind.snapCloseMicroGap,
        targetId: prev.clipId,
        previewDescription:
            'Extend clip "${prev.clipId}" end from ${prev.endMs} ms to '
            '${after.endMs} ms to close a $gapMs ms micro-gap before '
            '"${next.clipId}".',
        beforeState: {
          'clipId': prev.clipId,
          'endMs': prev.endMs,
          'sourceOutMs': prev.sourceOutMs,
        },
        afterState: {
          'clipId': prev.clipId,
          'endMs': after.endMs,
          'sourceOutMs': after.sourceOutMs,
        },
        undoHint:
            'Restore clip "${prev.clipId}" endMs=${prev.endMs}, '
            'sourceOutMs=${prev.sourceOutMs}.',
        strategy: TimelineMicroGapFixStrategy.extendPrevious,
      );
    }

    final after = next.copyWith(
      startMs: next.startMs - gapMs,
      endMs: next.endMs - gapMs,
    );
    return TimelineFixAction(
      actionId: 'snapCloseMicroGap:${issue.issueId}',
      issueId: issue.issueId,
      kind: TimelineFixActionKind.snapCloseMicroGap,
      targetId: next.clipId,
      previewDescription:
          'Shift clip "${next.clipId}" left by $gapMs ms to close the '
          'micro-gap after "${prev.clipId}" (previous source is exhausted).',
      beforeState: {
        'clipId': next.clipId,
        'endMs': next.endMs,
        'startMs': next.startMs,
      },
      afterState: {
        'clipId': after.clipId,
        'endMs': after.endMs,
        'startMs': after.startMs,
      },
      undoHint:
          'Restore clip "${next.clipId}" startMs=${next.startMs}, '
          'endMs=${next.endMs}.',
      strategy: TimelineMicroGapFixStrategy.shiftNext,
    );
  }

  TimelineFixAction? _planKeyframeFix(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    TimelineHealthIssue issue,
  ) {
    final keyframeId = issue.keyframeId;
    if (keyframeId == null) return null;
    TimelineHealthKeyframe? keyframe;
    for (final item in snapshot.keyframes) {
      if (item.keyframeId == keyframeId) {
        keyframe = item;
        break;
      }
    }
    if (keyframe == null) return null;

    final clip = snapshot.clipById(keyframe.clipId);
    if (clip == null) {
      final trackId = issue.trackId;
      if (_trackLocked(snapshot, config, trackId)) return null;
      return TimelineFixAction(
        actionId: 'pruneOrphanKeyframe:${issue.issueId}',
        issueId: issue.issueId,
        kind: TimelineFixActionKind.pruneOrphanKeyframe,
        targetId: keyframe.keyframeId,
        previewDescription:
            'Remove orphan keyframe "${keyframe.keyframeId}" whose clip '
            '"${keyframe.clipId}" does not exist.',
        beforeState: keyframe.toJson(),
        afterState: {'removed': true, 'keyframeId': keyframe.keyframeId},
        undoHint:
            'Re-insert keyframe "${keyframe.keyframeId}" at the same time.',
      );
    }
    if (_trackLocked(snapshot, config, clip.trackId)) return null;
    if (clip.endMs < clip.startMs) {
      return TimelineFixAction(
        actionId: 'pruneOrphanKeyframe:${issue.issueId}',
        issueId: issue.issueId,
        kind: TimelineFixActionKind.pruneOrphanKeyframe,
        targetId: keyframe.keyframeId,
        previewDescription:
            'Remove keyframe "${keyframe.keyframeId}" because clip '
            '"${clip.clipId}" has an invalid range.',
        beforeState: keyframe.toJson(),
        afterState: {'removed': true, 'keyframeId': keyframe.keyframeId},
        undoHint:
            'Re-insert keyframe "${keyframe.keyframeId}" at the same time.',
      );
    }
    final clamped = _clampInt(keyframe.timeMs, clip.startMs, clip.endMs);
    if (clamped == keyframe.timeMs) return null;
    return TimelineFixAction(
      actionId: 'clampKeyframeToClip:${issue.issueId}',
      issueId: issue.issueId,
      kind: TimelineFixActionKind.clampKeyframeToClip,
      targetId: keyframe.keyframeId,
      previewDescription:
          'Clamp keyframe "${keyframe.keyframeId}" from ${keyframe.timeMs} ms '
          'to $clamped ms so it stays inside clip "${clip.clipId}".',
      beforeState: {
        'keyframeId': keyframe.keyframeId,
        'timeMs': keyframe.timeMs,
      },
      afterState: {'keyframeId': keyframe.keyframeId, 'timeMs': clamped},
      undoHint:
          'Restore keyframe "${keyframe.keyframeId}" timeMs=${keyframe.timeMs}.',
    );
  }

  TimelineFixAction? _planTrimCaption(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    TimelineHealthIssue issue,
  ) {
    final caption = _captionById(snapshot, issue.captionId);
    if (caption == null) return null;
    if (_trackLocked(snapshot, config, caption.trackId)) return null;
    if (config.protectUserEditedCaptions && caption.userEdited) return null;
    final programEnd = snapshot.resolvedProgramDurationMs;
    if (caption.endMs <= programEnd) return null;
    if (caption.startMs >= programEnd) return null;
    return TimelineFixAction(
      actionId: 'trimCaptionToProgramEnd:${issue.issueId}',
      issueId: issue.issueId,
      kind: TimelineFixActionKind.trimCaptionToProgramEnd,
      targetId: caption.captionId,
      previewDescription:
          'Trim caption "${caption.captionId}" end from ${caption.endMs} ms '
          'to the program end of $programEnd ms.',
      beforeState: {'captionId': caption.captionId, 'endMs': caption.endMs},
      afterState: {'captionId': caption.captionId, 'endMs': programEnd},
      undoHint:
          'Restore caption "${caption.captionId}" endMs=${caption.endMs}.',
    );
  }

  TimelineFixAction? _planRemoveEmptyCaption(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    TimelineHealthIssue issue,
  ) {
    final caption = _captionById(snapshot, issue.captionId);
    if (caption == null || !caption.isBlank) return null;
    if (_trackLocked(snapshot, config, caption.trackId)) return null;
    if (config.protectUserEditedCaptions && caption.userEdited) return null;
    return TimelineFixAction(
      actionId: 'removeEmptyCaption:${issue.issueId}',
      issueId: issue.issueId,
      kind: TimelineFixActionKind.removeEmptyCaption,
      targetId: caption.captionId,
      previewDescription:
          'Remove empty caption "${caption.captionId}" from track '
          '"${caption.trackId}".',
      beforeState: caption.toJson(),
      afterState: {'removed': true, 'captionId': caption.captionId},
      undoHint:
          'Re-insert caption "${caption.captionId}" with the same timing.',
    );
  }

  TimelineFixAction? _planRemoveEmptyTrack(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
    TimelineHealthIssue issue,
  ) {
    final trackId = issue.trackId;
    if (trackId == null) return null;
    final track = snapshot.trackById(trackId);
    if (track == null) return null;
    if (_trackLocked(snapshot, config, trackId)) return null;
    return TimelineFixAction(
      actionId: 'removeEmptyTrack:${issue.issueId}',
      issueId: issue.issueId,
      kind: TimelineFixActionKind.removeEmptyTrack,
      targetId: track.trackId,
      previewDescription: 'Remove empty track "${track.trackId}".',
      beforeState: track.toJson(),
      afterState: {'removed': true, 'trackId': track.trackId},
      undoHint: 'Re-insert empty track "${track.trackId}".',
    );
  }

  TimelineHealthCaption? _captionById(
    TimelineHealthSnapshot snapshot,
    String? captionId,
  ) {
    if (captionId == null) return null;
    for (final caption in snapshot.captions) {
      if (caption.captionId == captionId) return caption;
    }
    return null;
  }

  TimelineHealthSnapshot? _applyAction(
    TimelineHealthSnapshot snapshot,
    TimelineFixAction action,
  ) {
    switch (action.kind) {
      case TimelineFixActionKind.snapCloseMicroGap:
        return _mapClips(snapshot, (clip) {
          if (clip.clipId != action.targetId) return clip;
          return clip.copyWith(
            startMs: _asInt(
              action.afterState['startMs'],
              defaultValue: clip.startMs,
              field: 'afterState.startMs',
            ),
            endMs: _asInt(
              action.afterState['endMs'],
              defaultValue: clip.endMs,
              field: 'afterState.endMs',
            ),
            sourceOutMs: _asInt(
              action.afterState['sourceOutMs'],
              defaultValue: clip.sourceOutMs,
              field: 'afterState.sourceOutMs',
            ),
          );
        });
      case TimelineFixActionKind.clampKeyframeToClip:
        return snapshot.copyWith(
          keyframes: [
            for (final keyframe in snapshot.keyframes)
              if (keyframe.keyframeId == action.targetId)
                keyframe.copyWith(
                  timeMs: _asInt(
                    action.afterState['timeMs'],
                    field: 'afterState.timeMs',
                  ),
                )
              else
                keyframe,
          ],
        );
      case TimelineFixActionKind.pruneOrphanKeyframe:
        return snapshot.copyWith(
          keyframes: [
            for (final keyframe in snapshot.keyframes)
              if (keyframe.keyframeId != action.targetId) keyframe,
          ],
        );
      case TimelineFixActionKind.trimCaptionToProgramEnd:
        return snapshot.copyWith(
          captions: [
            for (final caption in snapshot.captions)
              if (caption.captionId == action.targetId)
                caption.copyWith(
                  endMs: _asInt(
                    action.afterState['endMs'],
                    field: 'afterState.endMs',
                  ),
                )
              else
                caption,
          ],
        );
      case TimelineFixActionKind.removeEmptyCaption:
        return snapshot.copyWith(
          captions: [
            for (final caption in snapshot.captions)
              if (caption.captionId != action.targetId) caption,
          ],
        );
      case TimelineFixActionKind.removeEmptyTrack:
        return snapshot.copyWith(
          tracks: [
            for (final track in snapshot.tracks)
              if (track.trackId != action.targetId) track,
          ],
        );
    }
  }

  TimelineHealthSnapshot _mapClips(
    TimelineHealthSnapshot snapshot,
    TimelineHealthClip Function(TimelineHealthClip clip) map,
  ) {
    return snapshot.copyWith(
      tracks: [
        for (final track in snapshot.tracks)
          track.copyWith(clips: [for (final clip in track.clips) map(clip)]),
      ],
    );
  }
}
