import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

ProjectDocument _makeThreeClipProject({
  bool lockVideo = false,
  bool lockAudio = false,
  bool syncLockVideo = true,
  bool syncLockAudio = true,
  bool addSpeedCurveToB = false,
  Q? audioActualStart,
}) {
  final aStart = audioActualStart ?? Q.of(0);
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final raw = ProjectDocument.empty(
    namespace: Namespace('test', 'local', 'batch2'),
    projectId: 'proj-batch2',
    title: 'Batch 2 Test',
  ).toJson();

  raw['blobs'] = [
    {
      'bytes': '91961',
      'hash': blobHash,
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
  ];
  raw['rightsRecords'] = [
    {
      'allowedUses': <Object?>[],
      'assetIds': ['asset-v'],
      'consentId': null,
      'evidenceBlobHash': null,
      'expiresAt': null,
      'holder': 'unknown',
      'id': 'rights-1',
      'kind': 'license',
      'providerTermsRef': null,
      'statement': 'Test fixture',
      'territories': <Object?>[],
      'verified': false,
    },
  ];
  raw['assets'] = [
    {
      'contentFingerprint': blobHash,
      'externalLocator': null,
      'id': 'asset-v',
      'kind': 'video',
      'name': 'input.mp4',
      'originalBlobHash': blobHash,
      'proxyRefs': <Object?>[],
      'rightsId': 'rights-1',
      'status': 'ready',
      'streams': [
        {
          'channelLayout': null,
          'channels': null,
          'codec': 'h264',
          'color': {
            'alpha': 'none',
            'bitDepth': 8,
            'matrix': 'bt709',
            'primaries': 'bt709',
            'range': 'limited',
            'transfer': 'bt709',
          },
          'duration': Q.of(10).toJson(),
          'height': 180,
          'id': 'asset-v:stream-0',
          'nominalFrameRate': {'d': 1, 'n': 30},
          'pixelFormat': 'yuv420p',
          'profile': null,
          'rotationDeg': 0,
          'sampleRate': null,
          'startPTS': '0',
          'timeBase': {'d': 15360, 'n': '1'},
          'type': 'video',
          'variableFrameRate': false,
          'width': 320,
        },
        {
          'channelLayout': 'stereo',
          'channels': 2,
          'codec': 'aac',
          'color': null,
          'duration': Q.of(10).toJson(),
          'height': null,
          'id': 'asset-v:stream-1',
          'nominalFrameRate': null,
          'pixelFormat': null,
          'profile': 'LC',
          'rotationDeg': 0,
          'sampleRate': 48000,
          'startPTS': '0',
          'timeBase': {'d': 48000, 'n': '1'},
          'type': 'audio',
          'variableFrameRate': false,
          'width': null,
        },
      ],
      'version': '1',
    },
  ];

  Map<String, Object?> makeClip({
    required String id,
    required String trackId,
    required String streamId,
    required Q start,
    required Q duration,
    required Q sourceStart,
    String? linkGroupId,
    List<String> effectIds = const [],
  }) =>
      {
        'candidateId': null,
        'effectIds': effectIds,
        'enabled': true,
        'id': id,
        'linkGroupId': linkGroupId,
        'lockedFields': <Object?>[],
        'name': id,
        'provenanceId': null,
        'selectionGroupId': null,
        'shotId': null,
        'source': {
          'id': 'asset-v',
          'kind': 'asset',
          'streamId': streamId,
          'version': '1',
        },
        'sourceRange': {
          'duration': duration.toJson(),
          'start': sourceStart.toJson(),
        },
        'timeMap': id == 'clip-b' && addSpeedCurveToB ? {'kind': 'piecewise', 'knots': [{'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()}, {'u': Q.of(1).toJson(), 'v': Q.of(2).toJson()}, {'u': Q.of(3).toJson(), 'v': Q.of(3).toJson()}], 'interpolation': 'linear'} : {'kind': 'linear', 'rate': Q.of(1).toJson()},
        'timelineRange': {
          'duration': duration.toJson(),
          'start': start.toJson(),
        },
        'trackId': trackId,
        'version': '1',
      };

  final seq = (raw['sequences'] as List)[0] as Map<String, dynamic>;
  seq['version'] = '1';
  seq['frameRate'] = {'d': 1, 'n': 30};
  seq['canvas'] = {'height': 180, 'pixelAspect': Q.of(1).toJson(), 'width': 320};
  seq['duration'] = Q.of(12).toJson();
  seq['tracks'] = [
    {
      'busId': null,
      'id': 'track-v1',
      'items': [
        makeClip(
          id: 'clip-a',
          trackId: 'track-v1',
          streamId: 'asset-v:stream-0',
          start: Q.of(0),
          duration: Q.of(3),
          sourceStart: Q.of(1),
          linkGroupId: 'link-1',
        ),
        makeClip(
          id: 'clip-b',
          trackId: 'track-v1',
          streamId: 'asset-v:stream-0',
          start: Q.of(3),
          duration: Q.of(3),
          sourceStart: Q.of(2),
          effectIds: const [],
        ),
        makeClip(
          id: 'clip-c',
          trackId: 'track-v1',
          streamId: 'asset-v:stream-0',
          start: Q.of(6),
          duration: Q.of(3),
          sourceStart: Q.of(3),
        ),
        makeClip(
          id: 'clip-d',
          trackId: 'track-v1',
          streamId: 'asset-v:stream-0',
          start: Q.of(9),
          duration: Q.of(3),
          sourceStart: Q.of(4),
        ),
      ],
      'kind': 'video',
      'locked': lockVideo,
      'muted': false,
      'name': 'Video 1',
      'order': 0,
      'sequenceId': 'sequence-main',
      'solo': false,
      'syncLock': syncLockVideo,
      'targeted': true,
    },
    {
      'busId': 'bus-master',
      'id': 'track-a1',
      'items': [
        if (aStart > Q.of(0))
          {
            'id': 'gap-audio-0',
            'trackId': 'track-a1',
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': aStart.toJson(),
            },
          },
        makeClip(
          id: 'clip-audio-a',
          trackId: 'track-a1',
          streamId: 'asset-v:stream-1',
          start: aStart,
          duration: Q.of(3),
          sourceStart: Q.of(0),
          linkGroupId: 'link-1',
        ),
      ],
      'kind': 'audio',
      'locked': lockAudio,
      'muted': false,
      'name': 'Audio 1',
      'order': 1,
      'sequenceId': 'sequence-main',
      'solo': false,
      'syncLock': syncLockAudio,
      'targeted': false,
    },
  ];

  raw['effects'] = <Object?>[];

  raw['linkGroups'] = [
    {
      'id': 'link-1',
      'anchorClipId': 'clip-a',
      'syncPolicy': aStart == Q.of(0) ? 'preserve' : 'allowOutOfSync',
      'members': [
        {'clipId': 'clip-a', 'offset': Q.of(0).toJson()},
        {'clipId': 'clip-audio-a', 'offset': Q.of(0).toJson()},
      ],
    },
  ];

  return ProjectDocument.fromJson(raw);
}

ProjectDocument _apply(ProjectDocument p, EditOperation op) {
  var id = 0;
  String version(String targetId) {
    final s = p.toJson()['sequences'][0];
    if (targetId == s['id']) {
      return (int.parse(s['version'] as String) + 1).toString();
    }
    for (final track in s['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['id'] == targetId) {
          return (int.parse(item['version'] as String) + 1).toString();
        }
      }
    }
    return '1';
  }

  return applyEdit(
    p,
    op,
    nextVersion: version,
    newId: () => 't-${id++}',
  );
}

void main() {
  group('TrimPlanner read-only Q planning for Slip/Roll/Slide', () {
    test('planSlip matches formal SlipClip Q boundaries and never mutates document', () {
      final doc = _makeThreeClipProject();
      final beforeHash = doc.hash;

      final plan = TrimPlanner.planSlip(
        doc,
        clipId: 'clip-b',
        sourceDelta: Q.of(1, 2),
      );
      expect(doc.hash, beforeHash);
      expect(plan.isLegal, isTrue);
      expect(plan.refusalCode, isNull);
      expect(plan.affectedClips.length, 1);
      final change = plan.affectedClips.single;
      expect(change.clipId, 'clip-b');
      expect(change.afterSourceStart, Q.of(5, 2));
      expect(change.afterTimelineStart, Q.of(3));
      expect(change.afterTimelineDuration, Q.of(3));

      final formal = _apply(doc, SlipClip('clip-b', Q.of(1, 2)));
      final formalB = (formal.toJson()['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == 'clip-b');
      expect(Q.fromJson(formalB['sourceRange']['start']), change.afterSourceStart);
    });

    test('planRoll and planSlide match formal RollCut / SlideClip Q boundaries and refuse non-adjacent', () {
      final doc = _makeThreeClipProject();

      final roll = TrimPlanner.planRoll(
        doc,
        leftId: 'clip-b',
        rightId: 'clip-c',
        delta: Q.of(1, 3),
      );
      expect(roll.isLegal, isTrue, reason: 'refusal=${roll.refusalCode}');
      expect(roll.affectedClips.length, 2);
      expect(roll.affectedClips[0].afterTimelineDuration, Q.of(10, 3));
      expect(roll.affectedClips[1].afterTimelineStart, Q.of(19, 3));
      expect(roll.affectedClips[1].afterTimelineDuration, Q.of(8, 3));

      final badRoll = TrimPlanner.planRoll(
        doc,
        leftId: 'clip-a',
        rightId: 'clip-c',
        delta: Q.of(1, 3),
      );
      expect(badRoll.isLegal, isFalse);
      expect(badRoll.refusalCode, 'NOT_ADJACENT');

      final slide = TrimPlanner.planSlide(
        doc,
        leftId: 'clip-b',
        clipId: 'clip-c',
        rightId: 'clip-d',
        delta: Q.of(1, 2),
      );
      expect(slide.isLegal, isTrue, reason: 'refusal=${slide.refusalCode}');
      expect(slide.affectedClips.length, 3);
      expect(slide.affectedClips[0].afterTimelineDuration, Q.of(7, 2));
      expect(slide.affectedClips[1].afterTimelineStart, Q.of(13, 2));
      expect(slide.affectedClips[2].afterTimelineStart, Q.of(19, 2));
      expect(slide.affectedClips[2].afterTimelineDuration, Q.of(5, 2));
    });

    test('planSlip/planRoll/planSlide honestly refuse speed-curve clips with SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE', () {
      final doc = _makeThreeClipProject(addSpeedCurveToB: true);

      final slip = TrimPlanner.planSlip(doc, clipId: 'clip-b', sourceDelta: Q.of(1, 2));
      expect(slip.isLegal, isFalse);
      expect(slip.refusalCode, 'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE');

      final roll = TrimPlanner.planRoll(doc, leftId: 'clip-a', rightId: 'clip-b', delta: Q.of(1, 2));
      expect(roll.isLegal, isFalse);
      expect(roll.refusalCode, 'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE');

      final slide = TrimPlanner.planSlide(
        doc,
        leftId: 'clip-a',
        clipId: 'clip-b',
        rightId: 'clip-c',
        delta: Q.of(1, 2),
      );
      expect(slide.isLegal, isFalse);
      expect(slide.refusalCode, 'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE');
    });

    test('planSlip/planRoll/planSlide refuse clips with real SetSpeedCurve (studio.fx/speedCurve)', () {
      final base = _makeThreeClipProject();
      final withCurve = _apply(
        base,
        SetSpeedCurve('clip-b', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(3), Q.of(2)),
        ]),
      );

      final slip = TrimPlanner.planSlip(withCurve, clipId: 'clip-b', sourceDelta: Q.of(1, 2));
      expect(slip.isLegal, isFalse);
      expect(slip.refusalCode, 'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE');

      final roll = TrimPlanner.planRoll(withCurve, leftId: 'clip-b', rightId: 'clip-c', delta: Q.of(1, 3));
      expect(roll.isLegal, isFalse);
      expect(roll.refusalCode, 'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE');

      final slide = TrimPlanner.planSlide(
        withCurve,
        leftId: 'clip-b',
        clipId: 'clip-c',
        rightId: 'clip-d',
        delta: Q.of(1, 2),
      );
      expect(slide.isLegal, isFalse);
      expect(slide.refusalCode, 'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE');
    });

    test('field-invert conflict evaluation reports clean local invert vs conflict fallback on locked track', () {
      final before = _makeThreeClipProject();
      final op = SlipClip('clip-b', Q.of(1, 2));
      final after = _apply(before, op);

      final clean = TrimPlanner.evaluateFieldInvertEligibility(
        current: after,
        beforeOperation: before,
        afterOperation: after,
        operation: op,
      );
      expect(clean.canFieldInvert, isTrue);
      expect(clean.conflictCodes, isEmpty);

      final lockedAfter = _apply(
        after,
        const SetTrackState('track-v1', locked: true),
      );
      final lockedEval = TrimPlanner.evaluateFieldInvertEligibility(
        current: lockedAfter,
        beforeOperation: before,
        afterOperation: after,
        operation: op,
      );
      expect(lockedEval.canFieldInvert, isFalse);
      expect(lockedEval.conflictCodes, contains('TRACK_LOCKED'));
    });
  });

  group('SyncLockOutOfSyncInspector — syncLock x locked x link x allowOutOfSync matrix', () {
    test('enforces all 5 matrix cases without schema changes', () {
      final doc1 = _makeThreeClipProject(syncLockAudio: true, lockAudio: false);
      final r1 = SyncLockOutOfSyncInspector.evaluateSyncLockInteraction(
        doc1,
        targetTrackId: 'track-v1',
        allowOutOfSync: false,
      );
      expect(r1.allowed, isTrue);
      expect(r1.syncParticipatingTrackIds, contains('track-a1'));

      final doc2 = _makeThreeClipProject(syncLockAudio: true, lockAudio: true);
      final r2 = SyncLockOutOfSyncInspector.evaluateSyncLockInteraction(
        doc2,
        targetTrackId: 'track-v1',
        allowOutOfSync: false,
      );
      expect(r2.allowed, isFalse);
      expect(r2.refusalCode, 'SYNC_LOCKED');

      final r3 = SyncLockOutOfSyncInspector.evaluateSyncLockInteraction(
        doc1,
        targetTrackId: 'track-v1',
        allowOutOfSync: true,
      );
      expect(r3.allowed, isTrue);
      expect(r3.syncParticipatingTrackIds, isNot(contains('track-a1')));

      final doc4a = _makeThreeClipProject(lockVideo: true, syncLockAudio: true, lockAudio: true);
      final r4a = SyncLockOutOfSyncInspector.evaluateSyncLockInteraction(
        doc4a,
        targetTrackId: 'track-v1',
        allowOutOfSync: true,
      );
      expect(r4a.allowed, isFalse);
      expect(r4a.refusalCode, 'TRACK_LOCKED');

      final r4b = SyncLockOutOfSyncInspector.evaluateSyncLockInteraction(
        doc2,
        targetTrackId: 'track-v1',
        allowOutOfSync: true,
      );
      expect(r4b.allowed, isTrue);
      expect(r4b.skippedLockedSyncTrackIds, contains('track-a1'));

      final doc5 = _makeThreeClipProject(syncLockAudio: false, lockAudio: false);
      final r5 = SyncLockOutOfSyncInspector.evaluateSyncLockInteraction(
        doc5,
        targetTrackId: 'track-v1',
        allowOutOfSync: false,
      );
      expect(r5.allowed, isTrue);
      expect(r5.syncParticipatingTrackIds, isNot(contains('track-a1')));
    });

    test('computes exact Q read-only out-of-sync offset badge for drifted linked clips', () {
      final inSync = _makeThreeClipProject(audioActualStart: Q.of(0));
      expect(SyncLockOutOfSyncInspector.computeLinkOutOfSyncOffsets(inSync), isEmpty);

      final drifted = _makeThreeClipProject(audioActualStart: Q.of(6, 5));
      final offsets = SyncLockOutOfSyncInspector.computeLinkOutOfSyncOffsets(drifted);
      expect(offsets.length, 1);
      expect(offsets.single.clipId, 'clip-audio-a');
      expect(offsets.single.anchorClipId, 'clip-a');
      expect(offsets.single.drift, Q.of(6, 5));
      expect(offsets.single.formattedBadge, '+1.20s');
    });
  });
}
