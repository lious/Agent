part of 'timeline_health.dart';

/// Deterministic full-pass analyzer for timeline health issues.
final class TimelineHealthAnalyzer {
  const TimelineHealthAnalyzer();

  /// Inspect [snapshot] and return issues in deterministic sort order.
  List<TimelineHealthIssue> analyze(
    TimelineHealthSnapshot snapshot, {
    TimelineHealthConfig? config,
  }) {
    final resolved = config ?? TimelineHealthConfig.defaults;
    final issues = <TimelineHealthIssue>[
      ..._analyzeClipConflictsAndGaps(snapshot, resolved),
      ..._analyzeMediaReferences(snapshot),
      ..._analyzeCaptions(snapshot),
      ..._analyzeKeyframes(snapshot),
      ..._analyzeTracksAndAssets(snapshot),
    ];
    issues.sort(_compareIssues);
    return List.unmodifiable(issues);
  }

  /// Analyze and immediately produce a scored report with auto-fix actions.
  TimelineHealthReport inspect(
    TimelineHealthSnapshot snapshot, {
    TimelineHealthConfig? config,
  }) => const TimelineAutoFixPlanner().plan(snapshot, config: config);

  List<TimelineHealthIssue> _analyzeClipConflictsAndGaps(
    TimelineHealthSnapshot snapshot,
    TimelineHealthConfig config,
  ) {
    final issues = <TimelineHealthIssue>[];
    for (final track in snapshot.tracks) {
      for (final clip in track.clips) {
        if (clip.endMs <= clip.startMs || clip.startMs < 0) {
          issues.add(
            TimelineHealthIssue(
              issueId: 'nonPositiveClipDuration:${clip.clipId}',
              code: TimelineHealthCodes.nonPositiveClipDuration,
              category: TimelineHealthCategory.clipConflict,
              severity: TimelineHealthSeverity.error,
              description: _nonPositiveDescription(clip),
              trackId: track.trackId,
              clipId: clip.clipId,
              startMs: clip.startMs,
              endMs: clip.endMs,
            ),
          );
        }
      }

      final ordered = [...track.clips]
        ..sort((a, b) {
          final start = a.startMs.compareTo(b.startMs);
          if (start != 0) return start;
          final end = a.endMs.compareTo(b.endMs);
          if (end != 0) return end;
          return a.clipId.compareTo(b.clipId);
        });

      for (var i = 0; i + 1 < ordered.length; i++) {
        final prev = ordered[i];
        final next = ordered[i + 1];
        if (next.startMs < prev.endMs) {
          final overlapEnd = prev.endMs < next.endMs ? prev.endMs : next.endMs;
          issues.add(
            TimelineHealthIssue(
              issueId:
                  'clipOverlap:${track.trackId}:${prev.clipId}:${next.clipId}',
              code: TimelineHealthCodes.clipOverlap,
              category: TimelineHealthCategory.clipConflict,
              severity: TimelineHealthSeverity.error,
              description:
                  'Clips "${prev.clipId}" and "${next.clipId}" overlap by '
                  '${prev.endMs - next.startMs} ms on track "${track.trackId}".',
              trackId: track.trackId,
              clipId: prev.clipId,
              relatedIds: [prev.clipId, next.clipId],
              startMs: next.startMs,
              endMs: overlapEnd,
              gapMs: next.startMs - prev.endMs,
            ),
          );
          continue;
        }

        if (track.kind == TimelineHealthTrackKind.subtitle) continue;
        final gapMs = next.startMs - prev.endMs;
        if (gapMs > 0 && gapMs < config.microGapThresholdMs) {
          issues.add(
            TimelineHealthIssue(
              issueId:
                  'microGap:${track.trackId}:${prev.clipId}:${next.clipId}',
              code: TimelineHealthCodes.microGap,
              category: TimelineHealthCategory.microGap,
              severity: TimelineHealthSeverity.warning,
              description:
                  'Unexpected $gapMs ms micro-gap between "${prev.clipId}" '
                  'and "${next.clipId}" on track "${track.trackId}" '
                  '(threshold ${config.microGapThresholdMs} ms).',
              trackId: track.trackId,
              clipId: prev.clipId,
              relatedIds: [prev.clipId, next.clipId],
              startMs: prev.endMs,
              endMs: next.startMs,
              gapMs: gapMs,
            ),
          );
        }
      }
    }
    return issues;
  }

  List<TimelineHealthIssue> _analyzeMediaReferences(
    TimelineHealthSnapshot snapshot,
  ) {
    final issues = <TimelineHealthIssue>[];
    final assets = <String, TimelineHealthAsset>{
      for (final asset in snapshot.assets) asset.assetId: asset,
    };
    for (final track in snapshot.tracks) {
      for (final clip in track.clips) {
        if (clip.assetId.isEmpty || !assets.containsKey(clip.assetId)) {
          issues.add(
            TimelineHealthIssue(
              issueId: 'missingAssetRef:${clip.clipId}',
              code: TimelineHealthCodes.missingAssetRef,
              category: TimelineHealthCategory.mediaReference,
              severity: TimelineHealthSeverity.error,
              description: clip.assetId.isEmpty
                  ? 'Clip "${clip.clipId}" has no asset reference.'
                  : 'Clip "${clip.clipId}" references missing asset '
                        '"${clip.assetId}".',
              trackId: track.trackId,
              clipId: clip.clipId,
              assetId: clip.assetId.isEmpty ? null : clip.assetId,
              startMs: clip.startMs,
              endMs: clip.endMs,
            ),
          );
          continue;
        }

        final asset = assets[clip.assetId]!;
        if (!asset.isOnline) {
          issues.add(
            TimelineHealthIssue(
              issueId: 'offlineAsset:${clip.clipId}:${asset.assetId}',
              code: TimelineHealthCodes.offlineAsset,
              category: TimelineHealthCategory.mediaReference,
              severity: TimelineHealthSeverity.error,
              description:
                  'Clip "${clip.clipId}" references offline asset '
                  '"${asset.assetId}".',
              trackId: track.trackId,
              clipId: clip.clipId,
              assetId: asset.assetId,
              startMs: clip.startMs,
              endMs: clip.endMs,
            ),
          );
        }

        if (clip.sourceInMs < 0 ||
            clip.sourceOutMs > asset.durationMs ||
            clip.sourceOutMs < clip.sourceInMs) {
          issues.add(
            TimelineHealthIssue(
              issueId: 'sourceOutOfBounds:${clip.clipId}',
              code: TimelineHealthCodes.sourceOutOfBounds,
              category: TimelineHealthCategory.mediaReference,
              severity: TimelineHealthSeverity.error,
              description: _sourceBoundsDescription(clip, asset),
              trackId: track.trackId,
              clipId: clip.clipId,
              assetId: asset.assetId,
              startMs: clip.startMs,
              endMs: clip.endMs,
            ),
          );
        }
      }
    }
    return issues;
  }

  List<TimelineHealthIssue> _analyzeCaptions(TimelineHealthSnapshot snapshot) {
    final issues = <TimelineHealthIssue>[];
    final programEnd = snapshot.resolvedProgramDurationMs;
    final byTrack = <String, List<TimelineHealthCaption>>{};
    for (final caption in snapshot.captions) {
      byTrack.putIfAbsent(caption.trackId, () => []).add(caption);
      if (caption.isBlank) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'emptyCaption:${caption.captionId}',
            code: TimelineHealthCodes.emptyCaption,
            category: TimelineHealthCategory.caption,
            severity: TimelineHealthSeverity.warning,
            description:
                'Caption "${caption.captionId}" is empty or whitespace only.',
            trackId: caption.trackId,
            captionId: caption.captionId,
            startMs: caption.startMs,
            endMs: caption.endMs,
          ),
        );
      }
      if (caption.endMs > programEnd) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'captionExceedsProgramEnd:${caption.captionId}',
            code: TimelineHealthCodes.captionExceedsProgramEnd,
            category: TimelineHealthCategory.caption,
            severity: TimelineHealthSeverity.warning,
            description:
                'Caption "${caption.captionId}" ends at ${caption.endMs} ms, '
                'past the program end of $programEnd ms.',
            trackId: caption.trackId,
            captionId: caption.captionId,
            startMs: caption.startMs,
            endMs: caption.endMs,
          ),
        );
      }
    }

    for (final entry in byTrack.entries) {
      final ordered = [...entry.value]
        ..sort((a, b) {
          final start = a.startMs.compareTo(b.startMs);
          if (start != 0) return start;
          final end = a.endMs.compareTo(b.endMs);
          if (end != 0) return end;
          return a.captionId.compareTo(b.captionId);
        });
      for (var i = 0; i + 1 < ordered.length; i++) {
        final prev = ordered[i];
        final next = ordered[i + 1];
        if (next.startMs < prev.endMs) {
          final overlapEnd = prev.endMs < next.endMs ? prev.endMs : next.endMs;
          issues.add(
            TimelineHealthIssue(
              issueId:
                  'captionOverlap:${entry.key}:${prev.captionId}:${next.captionId}',
              code: TimelineHealthCodes.captionOverlap,
              category: TimelineHealthCategory.caption,
              severity: TimelineHealthSeverity.warning,
              description:
                  'Captions "${prev.captionId}" and "${next.captionId}" overlap '
                  'on track "${entry.key}".',
              trackId: entry.key,
              captionId: prev.captionId,
              relatedIds: [prev.captionId, next.captionId],
              startMs: next.startMs,
              endMs: overlapEnd,
              gapMs: next.startMs - prev.endMs,
            ),
          );
        }
      }
    }
    return issues;
  }

  List<TimelineHealthIssue> _analyzeKeyframes(TimelineHealthSnapshot snapshot) {
    final issues = <TimelineHealthIssue>[];
    final clips = <String, TimelineHealthClip>{};
    for (final track in snapshot.tracks) {
      for (final clip in track.clips) {
        clips[clip.clipId] = clip;
      }
    }
    for (final keyframe in snapshot.keyframes) {
      final clip = clips[keyframe.clipId];
      if (clip == null) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'orphanKeyframe:${keyframe.keyframeId}',
            code: TimelineHealthCodes.orphanKeyframe,
            category: TimelineHealthCategory.orphanKeyframe,
            severity: TimelineHealthSeverity.warning,
            description:
                'Keyframe "${keyframe.keyframeId}" references missing clip '
                '"${keyframe.clipId}".',
            clipId: keyframe.clipId,
            keyframeId: keyframe.keyframeId,
            startMs: keyframe.timeMs,
            endMs: keyframe.timeMs,
            relatedIds: [keyframe.clipId],
          ),
        );
        continue;
      }
      if (keyframe.timeMs < clip.startMs || keyframe.timeMs > clip.endMs) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'orphanKeyframe:${keyframe.keyframeId}',
            code: TimelineHealthCodes.orphanKeyframe,
            category: TimelineHealthCategory.orphanKeyframe,
            severity: TimelineHealthSeverity.warning,
            description:
                'Keyframe "${keyframe.keyframeId}" at ${keyframe.timeMs} ms '
                'falls outside clip "${clip.clipId}" range '
                '[${clip.startMs}, ${clip.endMs}].',
            trackId: clip.trackId,
            clipId: clip.clipId,
            keyframeId: keyframe.keyframeId,
            startMs: keyframe.timeMs,
            endMs: keyframe.timeMs,
          ),
        );
      }
    }
    return issues;
  }

  List<TimelineHealthIssue> _analyzeTracksAndAssets(
    TimelineHealthSnapshot snapshot,
  ) {
    final issues = <TimelineHealthIssue>[];
    final captionTrackIds = <String>{
      for (final caption in snapshot.captions) caption.trackId,
    };
    final referencedAssets = <String>{};
    for (final track in snapshot.tracks) {
      for (final clip in track.clips) {
        if (clip.assetId.isNotEmpty) referencedAssets.add(clip.assetId);
      }
      final hasClips = track.clips.isNotEmpty;
      final hasCaptions = captionTrackIds.contains(track.trackId);
      if (!hasClips && !hasCaptions) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'emptyTrack:${track.trackId}',
            code: TimelineHealthCodes.emptyTrack,
            category: TimelineHealthCategory.trackOrAsset,
            severity: TimelineHealthSeverity.info,
            description: 'Track "${track.trackId}" has no clips or captions.',
            trackId: track.trackId,
          ),
        );
      }
      if (track.muted &&
          hasClips &&
          (track.kind == TimelineHealthTrackKind.audio ||
              track.kind == TimelineHealthTrackKind.video)) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'mutedTrack:${track.trackId}',
            code: TimelineHealthCodes.mutedTrack,
            category: TimelineHealthCategory.trackOrAsset,
            severity: TimelineHealthSeverity.info,
            description:
                'Track "${track.trackId}" is muted but still contains '
                '${track.clips.length} clip(s).',
            trackId: track.trackId,
          ),
        );
      }
    }
    for (final asset in snapshot.assets) {
      if (!referencedAssets.contains(asset.assetId)) {
        issues.add(
          TimelineHealthIssue(
            issueId: 'orphanAsset:${asset.assetId}',
            code: TimelineHealthCodes.orphanAsset,
            category: TimelineHealthCategory.trackOrAsset,
            severity: TimelineHealthSeverity.info,
            description:
                'Asset "${asset.assetId}" is not referenced by any clip.',
            assetId: asset.assetId,
          ),
        );
      }
    }
    return issues;
  }

  String _nonPositiveDescription(TimelineHealthClip clip) {
    if (clip.startMs < 0 && clip.endMs <= clip.startMs) {
      return 'Clip "${clip.clipId}" has a negative start (${clip.startMs} ms) '
          'and non-positive duration (${clip.durationMs} ms).';
    }
    if (clip.startMs < 0) {
      return 'Clip "${clip.clipId}" starts at ${clip.startMs} ms (negative).';
    }
    return 'Clip "${clip.clipId}" has a non-positive duration of '
        '${clip.durationMs} ms (${clip.startMs}..${clip.endMs}).';
  }

  String _sourceBoundsDescription(
    TimelineHealthClip clip,
    TimelineHealthAsset asset,
  ) {
    if (clip.sourceInMs < 0) {
      return 'Clip "${clip.clipId}" source in-point ${clip.sourceInMs} ms is '
          'negative.';
    }
    if (clip.sourceOutMs < clip.sourceInMs) {
      return 'Clip "${clip.clipId}" source window '
          '${clip.sourceInMs}..${clip.sourceOutMs} ms is inverted.';
    }
    return 'Clip "${clip.clipId}" source out-point ${clip.sourceOutMs} ms '
        'exceeds asset "${asset.assetId}" duration of ${asset.durationMs} ms.';
  }
}
