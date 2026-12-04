import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<TimelineHealthException>().having((error) => error.code, 'code', code),
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));
  expect(restored, equals(original));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
  expect(hashOf(original), startsWith('sha256:'));
  expect(hashOf(original).length, 7 + 64);
}

TimelineHealthClip clip({
  required String id,
  String trackId = 'v1',
  String assetId = 'asset-a',
  int startMs = 0,
  int endMs = 1000,
  int? sourceInMs,
  int? sourceOutMs,
}) => TimelineHealthClip(
  clipId: id,
  trackId: trackId,
  assetId: assetId,
  startMs: startMs,
  endMs: endMs,
  sourceInMs: sourceInMs ?? 0,
  sourceOutMs: sourceOutMs ?? (endMs - startMs),
);

TimelineHealthTrack track({
  String id = 'v1',
  TimelineHealthTrackKind kind = TimelineHealthTrackKind.video,
  bool muted = false,
  bool locked = false,
  List<TimelineHealthClip> clips = const [],
}) => TimelineHealthTrack(
  trackId: id,
  kind: kind,
  muted: muted,
  locked: locked,
  clips: clips,
);

TimelineHealthCaption caption({
  required String id,
  String trackId = 's1',
  int startMs = 0,
  int endMs = 1000,
  String text = 'Hello',
  bool userEdited = false,
}) => TimelineHealthCaption(
  captionId: id,
  trackId: trackId,
  startMs: startMs,
  endMs: endMs,
  text: text,
  userEdited: userEdited,
);

TimelineHealthKeyframe keyframe({
  required String id,
  required String clipId,
  String property = 'opacity',
  int timeMs = 0,
  Object? value = 1,
}) => TimelineHealthKeyframe(
  keyframeId: id,
  clipId: clipId,
  property: property,
  timeMs: timeMs,
  value: value,
);

TimelineHealthAsset asset({
  required String id,
  bool isOnline = true,
  int durationMs = 10000,
}) => TimelineHealthAsset(
  assetId: id,
  isOnline: isOnline,
  durationMs: durationMs,
);

TimelineHealthSnapshot snapshot({
  String projectId = 'project-1',
  String timelineId = 'timeline-1',
  int? programDurationMs,
  List<TimelineHealthTrack> tracks = const [],
  List<TimelineHealthCaption> captions = const [],
  List<TimelineHealthKeyframe> keyframes = const [],
  List<TimelineHealthAsset> assets = const [],
}) => TimelineHealthSnapshot(
  projectId: projectId,
  timelineId: timelineId,
  programDurationMs: programDurationMs,
  tracks: tracks,
  captions: captions,
  keyframes: keyframes,
  assets: assets,
);

TimelineHealthSnapshot healthySnapshot() => snapshot(
  programDurationMs: 4000,
  tracks: [
    track(
      id: 'v1',
      clips: [
        clip(id: 'c1', startMs: 0, endMs: 2000, sourceOutMs: 2000),
        clip(
          id: 'c2',
          startMs: 2000,
          endMs: 4000,
          sourceInMs: 0,
          sourceOutMs: 2000,
        ),
      ],
    ),
    track(
      id: 'a1',
      kind: TimelineHealthTrackKind.audio,
      clips: [
        clip(
          id: 'c-audio',
          trackId: 'a1',
          assetId: 'asset-b',
          startMs: 0,
          endMs: 4000,
          sourceOutMs: 4000,
        ),
      ],
    ),
    track(id: 's1', kind: TimelineHealthTrackKind.subtitle),
  ],
  captions: [caption(id: 'cap1', startMs: 0, endMs: 2000, text: 'Intro')],
  keyframes: [keyframe(id: 'kf1', clipId: 'c1', timeMs: 500, value: 0.5)],
  assets: [
    asset(id: 'asset-a', durationMs: 8000),
    asset(id: 'asset-b', durationMs: 8000),
  ],
);

List<TimelineHealthIssue> analyze(
  TimelineHealthSnapshot input, {
  TimelineHealthConfig? config,
}) => const TimelineHealthAnalyzer().analyze(input, config: config);

TimelineHealthReport plan(
  TimelineHealthSnapshot input, {
  TimelineHealthConfig? config,
}) => const TimelineAutoFixPlanner().plan(input, config: config);

void main() {
  group('healthy timeline', () {
    test('scores 100 with zero issues', () {
      final report = plan(healthySnapshot());
      expect(report.healthScore, 100);
      expect(report.grade, TimelineHealthGrade.healthy);
      expect(report.issues, isEmpty);
      expect(report.fixActions, isEmpty);
      expect(report.manualReviewIssueIds, isEmpty);
      expect(report.stats.issueCount, 0);
      expect(report.stats.errorCount, 0);
      expect(report.programDurationMs, 4000);
      expect(report.canonicalHash, startsWith('sha256:'));
    });

    test('derives program duration from max video/audio endMs', () {
      final input = healthySnapshot().copyWith(clearProgramDurationMs: true);
      expect(input.resolvedProgramDurationMs, 4000);
      expect(plan(input).programDurationMs, 4000);
    });
  });

  group('micro-gaps', () {
    test('warns when 0 < gapMs < 100 and ignores 100ms or larger', () {
      final tight = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1099, endMs: 2000, sourceOutMs: 901),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final issues = analyze(tight);
      expect(issues, hasLength(1));
      expect(issues.single.code, TimelineHealthCodes.microGap);
      expect(issues.single.severity, TimelineHealthSeverity.warning);
      expect(issues.single.gapMs, 99);

      final abut = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1100, endMs: 2000, sourceOutMs: 900),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      expect(analyze(abut), isEmpty);

      final wide = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1500, endMs: 2000, sourceOutMs: 500),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      expect(analyze(wide), isEmpty);
    });

    test('does not flag micro-gaps on subtitle tracks', () {
      final input = snapshot(
        tracks: [
          track(
            id: 's1',
            kind: TimelineHealthTrackKind.subtitle,
            clips: [
              clip(id: 'c1', trackId: 's1', startMs: 0, endMs: 1000),
              clip(id: 'c2', trackId: 's1', startMs: 1050, endMs: 2000),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      expect(
        analyze(input)
            .where((issue) => issue.code == TimelineHealthCodes.microGap),
        isEmpty,
      );
    });
  });

  group('clip conflicts', () {
    test('flags same-track overlaps as errors', () {
      final input = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 800, endMs: 2000, sourceOutMs: 1200),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final issues = analyze(input);
      expect(issues.single.code, TimelineHealthCodes.clipOverlap);
      expect(issues.single.severity, TimelineHealthSeverity.error);
      expect(plan(input).fixActions, isEmpty);
      expect(plan(input).manualReviewIssueIds, [issues.single.issueId]);
    });

    test('flags zero, negative duration, and negative start as errors', () {
      final input = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'zero', startMs: 1000, endMs: 1000, sourceOutMs: 0),
              clip(id: 'neg-dur', startMs: 4000, endMs: 2000, sourceOutMs: 0),
              clip(id: 'neg-start', startMs: -20, endMs: 50, sourceOutMs: 70),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final issues = analyze(input);
      expect(issues, hasLength(3));
      expect(
        issues.every(
          (issue) =>
              issue.code == TimelineHealthCodes.nonPositiveClipDuration &&
              issue.severity == TimelineHealthSeverity.error,
        ),
        isTrue,
      );
    });
  });

  group('media references', () {
    test('flags offline assets, missing refs, and source out-of-bounds', () {
      final input = snapshot(
        tracks: [
          track(
            clips: [
              clip(
                id: 'offline',
                assetId: 'asset-offline',
                startMs: 0,
                endMs: 1000,
                sourceOutMs: 1000,
              ),
              clip(
                id: 'oob',
                assetId: 'asset-a',
                startMs: 1000,
                endMs: 2000,
                sourceInMs: 0,
                sourceOutMs: 9000,
              ),
              clip(
                id: 'missing',
                assetId: 'asset-gone',
                startMs: 2000,
                endMs: 3000,
                sourceOutMs: 1000,
              ),
              clip(
                id: 'empty-ref',
                assetId: '',
                startMs: 3000,
                endMs: 4000,
                sourceOutMs: 1000,
              ),
              clip(
                id: 'neg-in',
                assetId: 'asset-a',
                startMs: 4000,
                endMs: 5000,
                sourceInMs: -5,
                sourceOutMs: 995,
              ),
            ],
          ),
        ],
        assets: [
          asset(id: 'asset-offline', isOnline: false, durationMs: 8000),
          asset(id: 'asset-a', durationMs: 2000),
        ],
      );
      final issues = analyze(input);
      expect(
        issues.map((issue) => issue.code),
        containsAll([
          TimelineHealthCodes.offlineAsset,
          TimelineHealthCodes.sourceOutOfBounds,
          TimelineHealthCodes.missingAssetRef,
        ]),
      );
      expect(
        issues.where(
          (issue) => issue.code == TimelineHealthCodes.missingAssetRef,
        ),
        hasLength(2),
      );
      expect(
        issues.where(
          (issue) => issue.code == TimelineHealthCodes.sourceOutOfBounds,
        ),
        hasLength(2),
      );
      final report = plan(input);
      expect(
        report.fixActions,
        isEmpty,
        reason:
            'offline / overlap-class media issues must not be auto-destroyed',
      );
      expect(report.manualReviewIssueIds, isNotEmpty);
      expect(report.grade, TimelineHealthGrade.critical);
    });
  });

  group('captions', () {
    test('flags overlap, blank text, and exceeding program end', () {
      final input = snapshot(
        programDurationMs: 2000,
        tracks: [
          track(
            clips: [clip(id: 'c1', startMs: 0, endMs: 2000, sourceOutMs: 2000)],
          ),
          track(id: 's1', kind: TimelineHealthTrackKind.subtitle),
        ],
        captions: [
          caption(id: 'cap-a', startMs: 0, endMs: 1200, text: 'First'),
          caption(id: 'cap-b', startMs: 1000, endMs: 1800, text: 'Second'),
          caption(id: 'cap-blank', startMs: 1800, endMs: 1900, text: '   '),
          caption(id: 'cap-over', startMs: 1500, endMs: 2500, text: 'Late'),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final issues = analyze(input);
      expect(
        issues.map((issue) => issue.code),
        containsAll([
          TimelineHealthCodes.captionOverlap,
          TimelineHealthCodes.emptyCaption,
          TimelineHealthCodes.captionExceedsProgramEnd,
        ]),
      );
      expect(
        issues
            .where((issue) => issue.code == TimelineHealthCodes.captionOverlap)
            .length,
        greaterThanOrEqualTo(1),
      );
      final report = plan(input);
      expect(
        report.fixActions.map((action) => action.kind),
        containsAll([
          TimelineFixActionKind.removeEmptyCaption,
          TimelineFixActionKind.trimCaptionToProgramEnd,
        ]),
      );
      expect(
        report.fixActions.any(
          (action) => action.kind == TimelineFixActionKind.snapCloseMicroGap,
        ),
        isFalse,
      );
    });

    test('protects user-edited captions from auto trim and removal', () {
      final input = snapshot(
        programDurationMs: 1000,
        tracks: [
          track(
            clips: [clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000)],
          ),
          track(id: 's1', kind: TimelineHealthTrackKind.subtitle),
        ],
        captions: [
          caption(
            id: 'cap-blank',
            startMs: 0,
            endMs: 200,
            text: ' ',
            userEdited: true,
          ),
          caption(
            id: 'cap-over',
            startMs: 200,
            endMs: 1500,
            text: 'Keep me',
            userEdited: true,
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final report = plan(input);
      expect(
        report.issues.map((issue) => issue.code),
        containsAll([
          TimelineHealthCodes.emptyCaption,
          TimelineHealthCodes.captionExceedsProgramEnd,
        ]),
      );
      expect(report.fixActions, isEmpty);
      expect(report.manualReviewIssueIds, hasLength(2));
    });
  });

  group('orphan keyframes', () {
    test('flags missing clip and time out of range', () {
      final input = snapshot(
        tracks: [
          track(
            clips: [clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000)],
          ),
        ],
        keyframes: [
          keyframe(id: 'kf-missing', clipId: 'no-such-clip', timeMs: 10),
          keyframe(id: 'kf-early', clipId: 'c1', timeMs: -5),
          keyframe(id: 'kf-late', clipId: 'c1', timeMs: 1500),
          keyframe(id: 'kf-ok', clipId: 'c1', timeMs: 0),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final issues = analyze(input)
          .where((issue) => issue.code == TimelineHealthCodes.orphanKeyframe)
          .toList();
      expect(issues, hasLength(3));
      final report = plan(input);
      expect(
        report.fixActions.map((action) => action.kind),
        containsAll([
          TimelineFixActionKind.pruneOrphanKeyframe,
          TimelineFixActionKind.clampKeyframeToClip,
        ]),
      );
      final preview = const TimelineAutoFixPlanner().applySafeFixes(
        input,
        report,
      );
      expect(
        preview.after.keyframes.map((item) => item.keyframeId),
        isNot(contains('kf-missing')),
      );
      expect(
        preview.after.keyframes
            .firstWhere((item) => item.keyframeId == 'kf-early')
            .timeMs,
        0,
      );
      expect(
        preview.after.keyframes
            .firstWhere((item) => item.keyframeId == 'kf-late')
            .timeMs,
        1000,
      );
      expect(
        analyze(preview.after)
            .where((issue) => issue.code == TimelineHealthCodes.orphanKeyframe),
        isEmpty,
      );
    });
  });

  group('empty, muted, and orphan assets', () {
    test(
      'flags empty tracks, muted occupied A/V tracks, and orphan assets',
      () {
        final input = snapshot(
          tracks: [
            track(
              id: 'v1',
              muted: true,
              clips: [
                clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              ],
            ),
            track(id: 'empty-a', kind: TimelineHealthTrackKind.audio),
            track(id: 's1', kind: TimelineHealthTrackKind.subtitle),
          ],
          assets: [
            asset(id: 'asset-a'),
            asset(id: 'asset-orphan'),
          ],
        );
        final issues = analyze(input);
        expect(
          issues.map((issue) => issue.code),
          containsAll([
            TimelineHealthCodes.mutedTrack,
            TimelineHealthCodes.emptyTrack,
            TimelineHealthCodes.orphanAsset,
          ]),
        );
        expect(
          issues
              .where((issue) => issue.code == TimelineHealthCodes.emptyTrack)
              .map((issue) => issue.trackId),
          containsAll(['empty-a', 's1']),
        );
        expect(
          issues
              .where((issue) => issue.code == TimelineHealthCodes.orphanAsset)
              .single
              .assetId,
          'asset-orphan',
        );
        expect(
          issues
              .where((issue) => issue.severity == TimelineHealthSeverity.info)
              .length,
          greaterThanOrEqualTo(4),
        );
        final report = plan(input);
        expect(
          report.fixActions.map((action) => action.kind),
          everyElement(TimelineFixActionKind.removeEmptyTrack),
        );
        expect(
          report.manualReviewIssueIds,
          containsAll(['mutedTrack:v1', 'orphanAsset:asset-orphan']),
        );
      },
    );
  });

  group('auto-fix planner', () {
    test('computes scores with clamping and grades', () {
      expect(plan(healthySnapshot()).healthScore, 100);
      final oneWarning = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1050, endMs: 2000, sourceOutMs: 950),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final warningReport = plan(oneWarning);
      expect(
        warningReport.healthScore,
        100 - timelineHealthDefaultWarningPenalty,
      );
      expect(warningReport.grade, TimelineHealthGrade.needsAttention);

      final manyErrors = snapshot(
        tracks: [
          track(
            clips: [
              for (var i = 0; i < 8; i++)
                clip(
                  id: 'bad$i',
                  startMs: i * 10,
                  endMs: i * 10,
                  sourceOutMs: 0,
                ),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final critical = plan(manyErrors);
      expect(critical.healthScore, 0);
      expect(critical.grade, TimelineHealthGrade.critical);
      expect(critical.stats.errorCount, 8);
    });

    test('closes micro-gaps, skips locked tracks, and stays reversible', () {
      final unlocked = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1040, endMs: 2000, sourceOutMs: 960),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a', durationMs: 10000)],
      );
      final unlockedPlan = plan(unlocked);
      expect(unlockedPlan.fixActions, hasLength(1));
      expect(
        unlockedPlan.fixActions.single.kind,
        TimelineFixActionKind.snapCloseMicroGap,
      );
      expect(unlockedPlan.fixActions.single.reversible, isTrue);
      expect(unlockedPlan.fixActions.single.previewDescription, isNotEmpty);
      expect(unlockedPlan.fixActions.single.undoHint, isNotEmpty);
      expect(
        unlockedPlan.fixActions.single.strategy,
        TimelineMicroGapFixStrategy.extendPrevious,
      );

      final originalHash = unlocked.canonicalHash;
      final preview = const TimelineAutoFixPlanner().applySafeFixes(
        unlocked,
        unlockedPlan,
      );
      expect(unlocked.canonicalHash, originalHash);
      expect(preview.before.canonicalHash, originalHash);
      expect(preview.after.canonicalHash, isNot(originalHash));
      expect(preview.after.clipById('c1')!.endMs, 1040);
      expect(analyze(preview.after), isEmpty);
      expect(preview.revert().canonicalHash, originalHash);

      final locked = snapshot(
        tracks: [
          track(
            locked: true,
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1040, endMs: 2000, sourceOutMs: 960),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a', durationMs: 10000)],
      );
      final lockedPlan = plan(locked);
      expect(lockedPlan.issues, hasLength(1));
      expect(lockedPlan.fixActions, isEmpty);
      expect(lockedPlan.manualReviewIssueIds, [
        lockedPlan.issues.single.issueId,
      ]);

      final allowLocked = plan(
        locked,
        config: TimelineHealthConfig(autoFixLockedTracks: true),
      );
      expect(allowLocked.fixActions, hasLength(1));
    });

    test('shifts the next clip when previous source cannot extend', () {
      final input = snapshot(
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1040, endMs: 2000, sourceOutMs: 960),
            ],
          ),
        ],
        assets: [asset(id: 'asset-a', durationMs: 1000)],
      );
      final report = plan(input);
      expect(
        report.fixActions.single.strategy,
        TimelineMicroGapFixStrategy.shiftNext,
      );
      final preview = const TimelineAutoFixPlanner().applySafeFixes(
        input,
        report,
      );
      expect(preview.after.clipById('c2')!.startMs, 1000);
      expect(preview.after.clipById('c2')!.endMs, 1960);
      expect(preview.after.clipById('c1')!.endMs, 1000);
      expect(analyze(preview.after), isEmpty);
    });

    test('does not auto-remove locked empty tracks', () {
      final input = snapshot(
        tracks: [
          track(
            clips: [clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000)],
          ),
          track(id: 'empty-locked', locked: true),
        ],
        assets: [asset(id: 'asset-a')],
      );
      final report = plan(input);
      expect(report.issues.single.code, TimelineHealthCodes.emptyTrack);
      expect(report.fixActions, isEmpty);
      expect(report.manualReviewIssueIds, ['emptyTrack:empty-locked']);
    });
  });

  group('canonical JSON round-trips', () {
    test('snapshot, config, issue, action, report, and preview', () {
      final input = snapshot(
        programDurationMs: 3000,
        tracks: [
          track(
            clips: [
              clip(id: 'c1', startMs: 0, endMs: 1000, sourceOutMs: 1000),
              clip(id: 'c2', startMs: 1040, endMs: 2000, sourceOutMs: 960),
            ],
          ),
          track(id: 'empty-a', kind: TimelineHealthTrackKind.audio),
        ],
        captions: [
          caption(id: 'cap-blank', startMs: 0, endMs: 200, text: ' '),
          caption(id: 'cap-over', startMs: 200, endMs: 3500, text: 'Late'),
        ],
        keyframes: [
          keyframe(id: 'kf-late', clipId: 'c1', timeMs: 1800, value: 0.25),
        ],
        assets: [
          asset(id: 'asset-a'),
          asset(id: 'asset-orphan'),
        ],
      );
      final report = plan(input);
      final preview = const TimelineAutoFixPlanner().applySafeFixes(
        input,
        report,
      );

      expectCanonicalRoundtrip(
        input,
        TimelineHealthSnapshot.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        TimelineHealthConfig(
          microGapThresholdMs: 80,
          errorPenalty: 30,
          warningPenalty: 5,
          infoPenalty: 1,
          autoFixLockedTracks: true,
          protectUserEditedCaptions: false,
        ),
        TimelineHealthConfig.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        report.issues.first,
        TimelineHealthIssue.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        report.fixActions.first,
        TimelineFixAction.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        report,
        TimelineHealthReport.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        preview,
        TimelineFixPreview.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expect(
        TimelineHealthReport.fromJson(report.toJson()).canonicalJson,
        report.canonicalJson,
      );
      expect(report.canonicalHash, report.canonicalHash);
    });

    test('rejects invalid identifiers and duplicate ids', () {
      expect(
        () => TimelineHealthSnapshot(projectId: 'bad id', timelineId: 't'),
        throwsCode(TimelineHealthCodes.invalidId),
      );
      expect(
        () => snapshot(
          tracks: [
            track(id: 'v1'),
            track(id: 'v1', kind: TimelineHealthTrackKind.audio),
          ],
        ),
        throwsCode(TimelineHealthCodes.duplicateId),
      );
    });
  });
}
