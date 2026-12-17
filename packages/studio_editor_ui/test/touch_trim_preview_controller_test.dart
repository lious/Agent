import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';

ProjectDocument _makeThreeClipProject({
  bool lockVideo = false,
  Q? audioActualStart,
}) {
  final aStart = audioActualStart ?? Q.of(0);
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final raw = ProjectDocument.empty(
    namespace: Namespace('test', 'local', 'batch3b'),
    projectId: 'proj-batch3b',
    title: 'Batch 3B Test',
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
  }) => {
    'candidateId': null,
    'effectIds': <String>[],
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
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {
      'duration': duration.toJson(),
      'start': start.toJson(),
    },
    'trackId': trackId,
    'version': '1',
  };

  final seq = (raw['sequences'] as List).first as Map<String, Object?>;
  final seqId = seq['id'] as String;
  seq['version'] = '1';
  seq['frameRate'] = {'d': 1, 'n': 30};
  seq['canvas'] = {'height': 180, 'pixelAspect': Q.of(1).toJson(), 'width': 320};
  seq['duration'] = Q.of(8).toJson();
  seq['tracks'] = [
    {
      'busId': null,
      'id': 'V1',
      'items': [
        makeClip(
          id: 'clip-a',
          trackId: 'V1',
          streamId: 'asset-v:stream-0',
          start: Q.of(0),
          duration: Q.of(2),
          sourceStart: Q.of(2),
          linkGroupId: 'lg-1',
        ),
        makeClip(
          id: 'clip-b',
          trackId: 'V1',
          streamId: 'asset-v:stream-0',
          start: Q.of(2),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
        makeClip(
          id: 'clip-c',
          trackId: 'V1',
          streamId: 'asset-v:stream-0',
          start: Q.of(4),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
        makeClip(
          id: 'clip-d',
          trackId: 'V1',
          streamId: 'asset-v:stream-0',
          start: Q.of(6),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
      ],
      'kind': 'video',
      'locked': lockVideo,
      'muted': false,
      'name': 'V1',
      'order': 0,
      'sequenceId': seqId,
      'solo': false,
      'syncLock': true,
      'targeted': true,
    },
    {
      'busId': 'bus-master',
      'id': 'A1',
      'items': [
        if (aStart > Q.of(0))
          {
            'id': 'gap-audio-0',
            'trackId': 'A1',
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': aStart.toJson(),
            },
          },
        makeClip(
          id: 'audio-a',
          trackId: 'A1',
          streamId: 'asset-v:stream-1',
          start: aStart,
          duration: Q.of(2),
          sourceStart: Q.of(2),
          linkGroupId: 'lg-1',
        ),
      ],
      'kind': 'audio',
      'locked': false,
      'muted': false,
      'name': 'A1',
      'order': 1,
      'sequenceId': seqId,
      'solo': false,
      'syncLock': true,
      'targeted': false,
    },
  ];
  raw['effects'] = <Object?>[];
  raw['linkGroups'] = [
    {
      'anchorClipId': 'clip-a',
      'id': 'lg-1',
      'syncPolicy': aStart == Q.of(0) ? 'preserve' : 'allowOutOfSync',
      'members': [
        {'clipId': 'clip-a', 'offset': Q.of(0).toJson()},
        {'clipId': 'audio-a', 'offset': Q.of(0).toJson()},
      ],
    },
  ];

  return ProjectDocument.fromJson(raw);
}

void main() {
  group('TouchTrimPreviewController read-only preview & single-op commit', () {
    test('Slip, Roll, and Slide preview without mutating doc and commit single EditOperation', () {
      final doc = _makeThreeClipProject();
      final beforeJson = jsonEncode(doc.toJson());
      final gesture = TimelineTouchGestureCoordinator();
      final controller = TouchTrimPreviewController(gestureCoordinator: gesture);

      // 1) Slip
      expect(
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        ),
        isTrue,
      );
      final slipPlan = controller.updateTrimDelta(Q.of(1));
      expect(slipPlan?.isLegal, isTrue);
      expect(controller.snapshot.isLegal, isTrue);
      expect(jsonEncode(doc.toJson()), beforeJson);
      final slipOp = controller.commitTrimPreview();
      expect(slipOp, isA<SlipClip>());
      expect((slipOp as SlipClip).clipId, 'clip-b');
      expect(slipOp.sourceDelta, Q.of(1));
      expect(controller.snapshot.status, TouchTrimPreviewStatus.idle);

      // 2) Roll
      expect(
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.roll,
          leftId: 'clip-b',
          rightId: 'clip-c',
        ),
        isTrue,
      );
      final rollPlan = controller.updateTrimDelta(Q.of(1, 2));
      expect(rollPlan?.isLegal, isTrue);
      final rollOp = controller.commitTrimPreview();
      expect(rollOp, isA<RollCut>());
      expect((rollOp as RollCut).delta, Q.of(1, 2));

      // 3) Slide
      expect(
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slide,
          leftId: 'clip-b',
          clipId: 'clip-c',
          rightId: 'clip-d',
        ),
        isTrue,
      );
      final slidePlan = controller.updateTrimDelta(Q.of(1, 2));
      expect(slidePlan?.isLegal, isTrue);
      final slideOp = controller.commitTrimPreview();
      expect(slideOp, isA<SlideClip>());
      expect((slideOp as SlideClip).delta, Q.of(1, 2));
      expect(jsonEncode(doc.toJson()), beforeJson);
    });

    test('cancelTrimPreview discards preview with zero side effects', () {
      final doc = _makeThreeClipProject();
      final beforeJson = jsonEncode(doc.toJson());
      final gesture = TimelineTouchGestureCoordinator();
      final controller = TouchTrimPreviewController(gestureCoordinator: gesture);

      controller.beginTrimPreview(
        document: doc,
        mode: TouchTrimMode.slip,
        clipId: 'clip-b',
      );
      controller.updateTrimDelta(Q.of(1));
      controller.cancelTrimPreview();

      expect(controller.snapshot.status, TouchTrimPreviewStatus.idle);
      expect(controller.commitTrimPreview(), isNull);
      expect(jsonEncode(doc.toJson()), beforeJson);
    });

    test('real SetSpeedCurve clip refuses with SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE and commits null', () {
      final base = _makeThreeClipProject();
      var v = 2;
      final withCurve = applyEdit(
        base,
        SetSpeedCurve('clip-b', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1), Q.of(2)),
          SpeedCurvePoint(Q.of(2), Q.of(1)),
        ]),
        nextVersion: (_) => '${v++}',
        newId: () => 'fx-speed-1',
      );
      final beforeJson = jsonEncode(withCurve.toJson());

      final gesture = TimelineTouchGestureCoordinator();
      final controller = TouchTrimPreviewController(gestureCoordinator: gesture);
      controller.beginTrimPreview(
        document: withCurve,
        mode: TouchTrimMode.slip,
        clipId: 'clip-b',
      );
      final plan = controller.updateTrimDelta(Q.of(1, 2));

      expect(plan?.isLegal, isFalse);
      expect(
        controller.snapshot.refusalCode,
        TrimPlanner.speedCurveRefusalCode,
      );
      expect(controller.commitTrimPreview(), isNull);
      expect(jsonEncode(withCurve.toJson()), beforeJson);
    });

    test('locked track surfaces TRACK_LOCKED / FIELD_LOCKED and commits null', () {
      final lockedDoc = _makeThreeClipProject(lockVideo: true);
      final gesture = TimelineTouchGestureCoordinator();
      final controller = TouchTrimPreviewController(gestureCoordinator: gesture);

      controller.beginTrimPreview(
        document: lockedDoc,
        mode: TouchTrimMode.slip,
        clipId: 'clip-b',
      );
      controller.updateTrimDelta(Q.of(1));

      expect(controller.snapshot.isLegal, isFalse);
      expect(controller.snapshot.refusalCode, isNotNull);
      expect(controller.commitTrimPreview(), isNull);
    });

    test('surfaces read-only link out-of-sync drift badge (+1.20s)', () {
      final driftedDoc = _makeThreeClipProject(audioActualStart: Q.of(6, 5));
      final gesture = TimelineTouchGestureCoordinator();
      final controller = TouchTrimPreviewController(gestureCoordinator: gesture);

      controller.beginTrimPreview(
        document: driftedDoc,
        mode: TouchTrimMode.slip,
        clipId: 'clip-b',
      );
      controller.updateTrimDelta(Q.of(1, 2));

      expect(controller.snapshot.outOfSyncOffsets, hasLength(1));
      expect(controller.snapshot.outOfSyncBadgeLabels, ['+1.20s']);
      controller.cancelTrimPreview();
    });

    test('concurrent active touch gesture refuses begin and preempts in-flight preview with GESTURE_IN_PROGRESS', () {
      final doc = _makeThreeClipProject();
      final gesture = TimelineTouchGestureCoordinator();
      final controller = TouchTrimPreviewController(gestureCoordinator: gesture);

      // Pinch zoom active blocks starting trim preview.
      gesture.pointerDown(1);
      gesture.pointerDown(2);
      expect(gesture.isGestureActive, isTrue);
      expect(
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        ),
        isFalse,
      );
      expect(
        controller.snapshot.refusalCode,
        TouchTrimPreviewController.gestureInProgressCode,
      );

      // Lift pointers -> idle, now preview can start.
      gesture.pointerUp(1);
      gesture.pointerUp(2);
      expect(gesture.isGestureActive, isFalse);
      expect(
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        ),
        isTrue,
      );

      // Mid-preview pinch zoom preempts and cancels cleanly.
      gesture.pointerDown(3);
      gesture.pointerDown(4);
      expect(controller.updateTrimDelta(Q.of(1)), isNull);
      expect(controller.snapshot.status, TouchTrimPreviewStatus.idle);
      expect(
        controller.snapshot.refusalCode,
        TouchTrimPreviewController.gestureInProgressCode,
      );
      expect(controller.commitTrimPreview(), isNull);
    });
  });
}
