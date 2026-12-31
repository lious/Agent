import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/touch_trim_preview_overlay.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

ProjectDocument _makeM27Project({
  bool lockVideo = false,
  Q? audioActualStart,
}) {
  final aStart = audioActualStart ?? Q.of(0);
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final raw = ProjectDocument.empty(
    namespace: Namespace('test', 'local', 'm27'),
    projectId: 'proj-m27',
    title: 'Slice M27 TouchTrimPreviewOverlay Test',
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
      'statement': 'M27 test fixture',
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
  seq['duration'] = Q.of(6).toJson();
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

Future<void> _pumpOverlay(
  WidgetTester tester, {
  required TouchTrimPreviewController controller,
  ValueChanged<EditOperation>? onCommitOperation,
  Size viewport = const Size(1280, 800),
  double? maxWidth,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: maxWidth ?? viewport.width,
            child: SingleChildScrollView(
              child: TouchTrimPreviewOverlay(
                controller: controller,
                onCommitOperation: onCommitOperation,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('Slice M27: TouchTrimPreviewOverlay dark bay & >=48dp touch polish', () {
    testWidgets(
      'T1: dark editing bay Material(surface, antiAlias) + legal 3-state status badge + legacy keys',
      (tester) async {
        final doc = _makeM27Project();
        final controller = TouchTrimPreviewController(
          gestureCoordinator: TimelineTouchGestureCoordinator(),
        );
        await _pumpOverlay(tester, controller: controller);

        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        expect(
          controller.beginTrimPreview(
            document: doc,
            mode: TouchTrimMode.slip,
            clipId: 'clip-b',
          ),
          isTrue,
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();

        final overlayFinder = find.byKey(const Key('touch-trim-preview-overlay'));
        expect(overlayFinder, findsOneWidget);
        final mat = tester.widget<Material>(overlayFinder);
        expect(mat.color, const Color(EditingBayTokens.surface));
        expect(mat.clipBehavior, Clip.antiAlias);

        final statusFinder = find.byKey(const Key('touch-trim-status-badge'));
        expect(statusFinder, findsOneWidget);
        expect(
          find.descendant(of: statusFinder, matching: find.textContaining('预览合法')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('touch-trim-mode-badge')), findsOneWidget);
        expect(find.byKey(const Key('touch-trim-delta-label')), findsOneWidget);
        expect(find.textContaining('+0.50s'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: blocked preview, pure refusal state & out-of-sync badges render accurately',
      (tester) async {
        final lockedDoc = _makeM27Project(
          lockVideo: true,
          audioActualStart: Q.of(6, 5),
        );
        final gesture = TimelineTouchGestureCoordinator();
        final controller = TouchTrimPreviewController(
          gestureCoordinator: gesture,
        );
        await _pumpOverlay(tester, controller: controller);

        // Blocked preview state (locked track + out-of-sync drift).
        controller.beginTrimPreview(
          document: lockedDoc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();

        final statusFinder = find.byKey(const Key('touch-trim-status-badge'));
        expect(statusFinder, findsOneWidget);
        expect(
          find.descendant(of: statusFinder, matching: find.textContaining('预览受阻')),
          findsOneWidget,
        );
        final commitBtn = tester.widget<FilledButton>(
          find.byKey(const Key('touch-trim-commit-button')),
        );
        expect(commitBtn.onPressed, isNull);
        expect(find.byKey(const Key('touch-trim-refusal-chip')), findsOneWidget);
        final lockedCode = controller.snapshot.refusalCode;
        expect(lockedCode, isNotNull);
        expect(find.textContaining(lockedCode!), findsOneWidget);
        expect(
          find.byKey(const Key('touch-trim-out-of-sync-badges')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('touch-trim-out-of-sync-badge-0')),
          findsOneWidget,
        );

        // Cancel then trigger pure refusal (GESTURE_IN_PROGRESS without previewing).
        controller.cancelTrimPreview();
        await tester.pump();
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        gesture.pointerDown(1);
        gesture.pointerDown(2);
        expect(
          controller.beginTrimPreview(
            document: _makeM27Project(),
            mode: TouchTrimMode.slip,
            clipId: 'clip-b',
          ),
          isFalse,
        );
        await tester.pump();

        expect(statusFinder, findsOneWidget);
        expect(
          find.descendant(of: statusFinder, matching: find.textContaining('操作已拒')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('touch-trim-commit-button')), findsNothing);
        expect(find.byKey(const Key('touch-trim-refusal-chip')), findsOneWidget);
        expect(find.textContaining('GESTURE_IN_PROGRESS'), findsOneWidget);
        gesture.pointerUp(2);
        gesture.pointerUp(1);
      },
    );

    testWidgets(
      'T3: >=48x48dp touch targets, Semantics(button: true) & commit/cancel lifecycle',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {

        final doc = _makeM27Project();
        final controller = TouchTrimPreviewController(
          gestureCoordinator: TimelineTouchGestureCoordinator(),
        );
        final committed = <EditOperation>[];
        await _pumpOverlay(
          tester,
          controller: controller,
          onCommitOperation: committed.add,
        );

        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();

        final commitFinder = find.byKey(const Key('touch-trim-commit-button'));
        final cancelFinder = find.byKey(const Key('touch-trim-cancel-button'));
        final commitSize = tester.getSize(commitFinder);
        final cancelSize = tester.getSize(cancelFinder);
        expect(commitSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(commitSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(cancelSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(cancelSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        expect(
          tester.getSemantics(commitFinder),
          matchesSemantics(
            isButton: true,
            isEnabled: true,
            hasEnabledState: true,
            hasTapAction: true,
            isFocusable: true,
            hasFocusAction: true,
          ),
        );
        expect(
          tester.getSemantics(cancelFinder),
          matchesSemantics(
            isButton: true,
            isEnabled: true,
            hasEnabledState: true,
            hasTapAction: true,
            isFocusable: true,
            hasFocusAction: true,
          ),
        );

        await tester.tap(commitFinder);
        await tester.pump();
        expect(committed.length, 1);
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);

        // Start again and cancel.
        controller.beginTrimPreview(
          document: doc,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1, 2));
        await tester.pump();
        await tester.tap(cancelFinder);
        await tester.pump();
        expect(find.byKey(const Key('touch-trim-preview-overlay')), findsNothing);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 240dp narrow, 390x844, 844x390 & 1280x800',
      (tester) async {
        final lockedDrifted = _makeM27Project(
          lockVideo: true,
          audioActualStart: Q.of(6, 5),
        );
        final controller = TouchTrimPreviewController(
          gestureCoordinator: TimelineTouchGestureCoordinator(),
        );
        controller.beginTrimPreview(
          document: lockedDrifted,
          mode: TouchTrimMode.slip,
          clipId: 'clip-b',
        );
        controller.updateTrimDelta(Q.of(1, 2));

        final cases = <(Size, double?)>[
          (const Size(320, 640), 240),
          (const Size(390, 844), null),
          (const Size(844, 390), null),
          (const Size(1280, 800), null),
        ];

        for (final (viewport, maxW) in cases) {
          await _pumpOverlay(
            tester,
            controller: controller,
            viewport: viewport,
            maxWidth: maxW,
          );
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('touch-trim-preview-overlay')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('touch-trim-status-badge')), findsOneWidget);
        }
      },
    );

    test(
      'T5: static Web-safe, EditingBayTokens & zero-modal redline guard',
      () {
        final src = File('lib/touch_trim_preview_overlay.dart').readAsStringSync();
        expect(src, contains("import 'package:material_ui/material_ui.dart';"));
        expect(src, contains('workbench_editing_bay_theme.dart'));
        expect(src, contains('EditingBayPalette.of(context)'));
        expect(src, contains('palette.surface'));
        expect(src, contains('EditingBayTokens.minTouch'));
        expect(src, isNot(contains('package:flutter/material.dart')));
        expect(src, isNot(contains('dart:io')));
        expect(src, isNot(contains('dart:ffi')));
        expect(src, isNot(contains('dart:isolate')));
        expect(src, isNot(contains('dart:html')));
        expect(src, isNot(contains('Color(0x')));
        expect(src, isNot(contains('showDialog')));
        expect(src, isNot(contains('AlertDialog')));
        expect(src, isNot(contains('SimpleDialog')));
        expect(src, isNot(contains('showModalBottomSheet')));
        expect(src, isNot(contains('DateTime.now')));
        expect(src, isNot(contains('Timer.')));
      },
    );
  });
}
