import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ProjectDocument _makeTrimProject() {
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final raw = ProjectDocument.empty(
    namespace: Namespace('test', 'local', 'shelltrim'),
    projectId: 'proj-shell-trim',
    title: 'Shell Touch Trim Test',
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
      ],
      'version': '1',
    },
  ];

  Map<String, Object?> makeClip({
    required String id,
    required Q start,
    required Q duration,
    required Q sourceStart,
  }) => {
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': id,
    'linkGroupId': null,
    'lockedFields': <Object?>[],
    'name': id,
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': 'asset-v',
      'kind': 'asset',
      'streamId': 'asset-v:stream-0',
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
    'trackId': 'V1',
    'version': '1',
  };

  final seq = (raw['sequences'] as List).first as Map<String, Object?>;
  seq['version'] = '1';
  seq['frameRate'] = {'d': 1, 'n': 30};
  seq['canvas'] = {'height': 180, 'pixelAspect': Q.of(1).toJson(), 'width': 320};
  seq['duration'] = Q.of(6).toJson();
  seq['tracks'] = [
    {
      'busId': null,
      'id': 'V1',
      'items': [
        makeClip(
          id: 'clip-a',
          start: Q.of(0),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
        makeClip(
          id: 'clip-b',
          start: Q.of(2),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
        makeClip(
          id: 'clip-c',
          start: Q.of(4),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
      ],
      'kind': 'video',
      'locked': false,
      'muted': false,
      'name': 'V1',
      'order': 0,
      'sequenceId': seq['id'] as String,
      'solo': false,
      'syncLock': false,
      'targeted': true,
    },
  ];
  return ProjectDocument.fromJson(raw);
}

Q _clipSourceStart(ProjectDocument document, String clipId) {
  final tracks = (document.toJson()['sequences'] as List)[0]['tracks'] as List;
  for (final t in tracks) {
    for (final item in t['items'] as List) {
      if (item['id'] == clipId) {
        return Q.fromJson(
          Map<String, dynamic>.from(item['sourceRange']['start'] as Map),
        );
      }
    }
  }
  throw StateError('Clip $clipId not found');
}

void main() {
  group('StudioDesktopShellApp TouchTrimPreview wiring (P0 UI Batch 5 Slice 1)', () {
    testWidgets(
      'default shell instantiates TouchTrimPreviewController, renders >=48dp overlay, and commits SlipClip into nleDocument',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        session.professional.bindNleDocument(_makeTrimProject());

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1440,
          ),
        );
        await tester.pumpAndSettle();

        final state = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        final controller = state.touchTrimPreviewController;

        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);
        expect(
          _clipSourceStart(session.professional.nleDocument, 'clip-b'),
          Q.of(2),
        );

        final started = controller.beginTrimPreview(
          document: session.professional.nleDocument,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        expect(started, isTrue);
        controller.updateTrimDelta(Q.of(1));
        await tester.pump();

        expect(
          find.byKey(const Key('touch-trim-preview-overlay')),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);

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
        await tester.pumpAndSettle();

        expect(controller.snapshot.status, TouchTrimPreviewStatus.idle);
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);
        expect(
          _clipSourceStart(session.professional.nleDocument, 'clip-b'),
          Q.of(3),
        );
        expect(session.canUndo, isTrue);
      },
    );

    testWidgets(
      'shell overlay surfaces refusal codes honestly without mutating document and closes cleanly on cancel',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        session.professional.bindNleDocument(_makeTrimProject());
        final beforeJson = session.professional.nleDocument.canonicalJson;

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1440,
          ),
        );
        await tester.pumpAndSettle();

        final state = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        final controller = state.touchTrimPreviewController;

        // Invalid target (missing clipId for slip) -> INVALID_TRIM_TARGET refusal.
        final ok = controller.beginTrimPreview(
          document: session.professional.nleDocument,
          mode: TouchTrimMode.slip,
        );
        expect(ok, isFalse);
        await tester.pump();

        expect(find.byKey(const Key('touch-trim-refusal-chip')), findsOneWidget);
        expect(find.textContaining('INVALID_TRIM_TARGET'), findsOneWidget);
        expect(session.professional.nleDocument.canonicalJson, beforeJson);

        await tester.tap(find.byKey(const Key('touch-trim-cancel-button')));
        await tester.pump();
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);
      },
    );

    testWidgets(
      'supports injected TouchTrimPreviewController + onCommitTouchTrim and disposes safely without disposing caller-owned controller',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        session.professional.bindNleDocument(_makeTrimProject());
        final gesture = TimelineTouchGestureCoordinator();
        final injected = TouchTrimPreviewController(gestureCoordinator: gesture);
        addTearDown(() {
          injected.dispose();
          gesture.dispose();
        });
        final committed = <EditOperation>[];

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1440,
            touchTrimPreviewController: injected,
            onCommitTouchTrim: committed.add,
          ),
        );
        await tester.pumpAndSettle();

        injected.beginTrimPreview(
          document: session.professional.nleDocument,
          mode: TouchTrimMode.roll,
          leftId: 'clip-a',
          rightId: 'clip-b',
        );
        injected.updateTrimDelta(Q.of(1));
        await tester.pump();

        await tester.tap(find.byKey(const Key('touch-trim-commit-button')));
        await tester.pump();

        expect(committed, hasLength(1));
        expect(committed.single, isA<RollCut>());

        // Unmount shell: must NOT dispose caller-owned injected controller.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(
          () => injected.cancelTrimPreview(),
          returnsNormally,
        );
      },
    );
  });
}
