import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_timeline.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/touch_trim_preview_overlay.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ProjectDocument _makeThreeClipProject({
  bool lockVideo = false,
  Q? audioActualStart,
}) {
  final aStart = audioActualStart ?? Q.of(0);
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final raw = ProjectDocument.empty(
    namespace: Namespace('test', 'local', 'slice3'),
    projectId: 'proj-slice3',
    title: 'Batch 2 Slice 3 Overlay Test',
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

Future<void> _pumpHost(WidgetTester tester, Widget child) async {
  const size = Size(1440, 960);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}

void main() {
  group('TouchTrimPreviewOverlay (Batch 2 Slice 3)', () {
    testWidgets(
      'idle renders empty; active drag preview shows mode, delta, and +1.20s out-of-sync badge with zero document writes',
      (tester) async {
        final driftedDoc = _makeThreeClipProject(audioActualStart: Q.of(6, 5));
        final beforeJson = jsonEncode(driftedDoc.toJson());
        final gesture = TimelineTouchGestureCoordinator();
        final controller = TouchTrimPreviewController(
          gestureCoordinator: gesture,
        );
        final committed = <EditOperation>[];

        await _pumpHost(
          tester,
          TouchTrimPreviewOverlay(
            controller: controller,
            onCommitOperation: committed.add,
          ),
        );

        // Idle: nothing rendered.
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        // Begin drag preview and update delta.
        expect(
          controller.beginTrimPreview(
            document: driftedDoc,
            mode: TouchTrimMode.slip,
            clipId: 'clip-b',
          ),
          isTrue,
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();

        expect(
          find.byKey(const Key('touch-trim-preview-overlay')),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byKey(const Key('touch-trim-mode-badge')), findsOneWidget);
        expect(find.textContaining('Slip'), findsOneWidget);
        expect(find.byKey(const Key('touch-trim-delta-label')), findsOneWidget);
        expect(find.textContaining('+0.50s'), findsOneWidget);
        expect(
          find.byKey(const Key('touch-trim-out-of-sync-badges')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('touch-trim-out-of-sync-badge-0')),
          findsOneWidget,
        );
        expect(find.textContaining('+1.20s'), findsOneWidget);

        // Zero document writes & zero commits during drag.
        expect(committed, isEmpty);
        expect(jsonEncode(driftedDoc.toJson()), beforeJson);
      },
    );

    testWidgets(
      'surfaces structured refusal chips for SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE, TRACK_LOCKED, and GESTURE_IN_PROGRESS',
      (tester) async {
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
        final lockedDoc = _makeThreeClipProject(lockVideo: true);
        final gesture = TimelineTouchGestureCoordinator();
        final controller = TouchTrimPreviewController(
          gestureCoordinator: gesture,
        );
        final committed = <EditOperation>[];

        await _pumpHost(
          tester,
          TouchTrimPreviewOverlay(
            controller: controller,
            onCommitOperation: committed.add,
          ),
        );

        // 1) Speed curve refusal.
        controller.beginTrimPreview(
          document: withCurve,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();

        expect(find.byKey(const Key('touch-trim-refusal-chip')), findsOneWidget);
        expect(
          find.textContaining('SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('touch-trim-commit-button')));
        await tester.pump();
        expect(committed, isEmpty);
        controller.cancelTrimPreview();
        await tester.pump();

        // 2) Locked track refusal.
        controller.beginTrimPreview(
          document: lockedDoc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1));
        await tester.pump();

        final lockedCode = controller.snapshot.refusalCode!;
        expect(find.byKey(const Key('touch-trim-refusal-chip')), findsOneWidget);
        expect(find.textContaining(lockedCode), findsOneWidget);
        controller.cancelTrimPreview();
        await tester.pump();

        // 3) Concurrent touch gesture refusal (GESTURE_IN_PROGRESS) while idle.
        gesture.pointerDown(1);
        gesture.pointerDown(2);
        expect(
          controller.beginTrimPreview(
            document: base,
            mode: TouchTrimMode.slip,
            clipId: 'clip-b',
          ),
          isFalse,
        );
        await tester.pump();

        expect(find.byKey(const Key('touch-trim-refusal-chip')), findsOneWidget);
        expect(
          find.textContaining('GESTURE_IN_PROGRESS'),
          findsOneWidget,
        );

        // Dismiss via cancel button (>= 48x48 dp).
        final dismissSize = tester.getSize(
          find.byKey(const Key('touch-trim-cancel-button')),
        );
        expect(dismissSize.width, greaterThanOrEqualTo(48));
        expect(dismissSize.height, greaterThanOrEqualTo(48));
        await tester.tap(find.byKey(const Key('touch-trim-cancel-button')));
        await tester.pump();
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);
      },
    );

    testWidgets(
      'confirm and cancel buttons satisfy >= 48x48 dp; confirm commits single op and cancel discards cleanly',
      (tester) async {
        final doc = _makeThreeClipProject();
        final gesture = TimelineTouchGestureCoordinator();
        final controller = TouchTrimPreviewController(
          gestureCoordinator: gesture,
        );
        final committed = <EditOperation>[];

        await _pumpHost(
          tester,
          TouchTrimPreviewOverlay(
            controller: controller,
            onCommitOperation: committed.add,
          ),
        );

        // Legal Slip preview -> Confirm commits single SlipClip.
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1));
        await tester.pump();

        final commitSize = tester.getSize(
          find.byKey(const Key('touch-trim-commit-button')),
        );
        final cancelSize = tester.getSize(
          find.byKey(const Key('touch-trim-cancel-button')),
        );
        expect(commitSize.width, greaterThanOrEqualTo(48));
        expect(commitSize.height, greaterThanOrEqualTo(48));
        expect(cancelSize.width, greaterThanOrEqualTo(48));
        expect(cancelSize.height, greaterThanOrEqualTo(48));

        await tester.tap(find.byKey(const Key('touch-trim-commit-button')));
        await tester.pump();

        expect(committed, hasLength(1));
        expect(committed.single, isA<SlipClip>());
        expect((committed.single as SlipClip).sourceDelta, Q.of(1));
        expect(controller.snapshot.status, TouchTrimPreviewStatus.idle);
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        // Legal Roll preview -> Cancel discards cleanly.
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.roll,
          leftId: 'clip-b',
          rightId: 'clip-c',
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();
        expect(find.textContaining('Roll'), findsOneWidget);

        await tester.tap(find.byKey(const Key('touch-trim-cancel-button')));
        await tester.pump();

        expect(committed, hasLength(1));
        expect(controller.snapshot.status, TouchTrimPreviewStatus.idle);
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);
      },
    );

    testWidgets(
      'optional mounting in WorkbenchTimeline works both when omitted and when provided',
      (tester) async {
        final wbController = StudioWorkbenchController();

        // 1) Omitted (null): existing layout unchanged, no overlay.
        await _pumpHost(
          tester,
          SizedBox(
            height: 360,
            child: WorkbenchTimeline(controller: wbController),
          ),
        );
        expect(find.byKey(const Key('workbench-timeline')), findsOneWidget);
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        // 2) Provided: renders inline and commits via onCommitTouchTrim.
        final doc = _makeThreeClipProject();
        final gesture = TimelineTouchGestureCoordinator();
        final trimController = TouchTrimPreviewController(
          gestureCoordinator: gesture,
        );
        final committed = <EditOperation>[];

        await _pumpHost(
          tester,
          SizedBox(
            height: 420,
            child: WorkbenchTimeline(
              controller: wbController,
              touchTrimPreviewController: trimController,
              onCommitTouchTrim: committed.add,
            ),
          ),
        );
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        trimController.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        trimController.updateTrimDelta(Q.of(1));
        await tester.pump();

        expect(
          find.byKey(const Key('touch-trim-preview-overlay')),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
        await tester.tap(find.byKey(const Key('touch-trim-commit-button')));
        await tester.pump();
        expect(committed, hasLength(1));
        expect(committed.single, isA<SlipClip>());
      },
    );

    testWidgets(
      'optional mounting in DesktopWorkbenchShell works both when omitted and when provided',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final drafts = CreationDraftsController();
        final profile = StudioPlatformUxProfile.resolve(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
        );
        final controllers = ShellPanelControllers();

        // 1) Omitted (null): shell renders normally, no overlay.
        await _pumpHost(
          tester,
          DesktopWorkbenchShell(
            session: session,
            drafts: drafts,
            profile: profile,
            controllers: controllers,
            onBackToHub: () {},
            onOpenSettings: () {},
          ),
        );
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        // 2) Provided: Slide preview renders inline in _TimelineDock and commits single SlideClip.
        final doc = _makeThreeClipProject();
        final gesture = TimelineTouchGestureCoordinator();
        final trimController = TouchTrimPreviewController(
          gestureCoordinator: gesture,
        );
        final committed = <EditOperation>[];

        await _pumpHost(
          tester,
          DesktopWorkbenchShell(
            session: session,
            drafts: drafts,
            profile: profile,
            controllers: controllers,
            onBackToHub: () {},
            onOpenSettings: () {},
            touchTrimPreviewController: trimController,
            onCommitTouchTrim: committed.add,
          ),
        );
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        trimController.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slide,
          leftId: 'clip-b',
          clipId: 'clip-c',
          rightId: 'clip-d',
        );
        trimController.updateTrimDelta(Q.of(1, 2));
        await tester.pump();

        expect(
          find.byKey(const Key('touch-trim-preview-overlay')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('touch-trim-mode-badge')),
            matching: find.textContaining('Slide'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('+0.50s'), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);

        await tester.tap(find.byKey(const Key('touch-trim-commit-button')));
        await tester.pump();
        expect(committed, hasLength(1));
        expect(committed.single, isA<SlideClip>());
      },
    );
  });
}
