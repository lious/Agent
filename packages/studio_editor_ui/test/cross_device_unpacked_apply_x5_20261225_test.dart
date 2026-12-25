import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _x5Hash =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

final class _FakeArchivePort implements WorkbenchArchivePort {
  _FakeArchivePort({required this.unpackOutcome});

  WorkbenchArchiveUiOutcome unpackOutcome;
  int unpackCalls = 0;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    return WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationPath);
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    unpackCalls++;
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'unpack',
        entriesCompleted: 1,
        entriesTotal: 1,
      ),
    );
    return unpackOutcome;
  }
}

Map<String, dynamic> _buildPortableProjectJson({
  required String clipId,
  required String clipLabel,
  required String projectRoot,
  bool includeOfflineMedia = false,
}) {
  final sourceSession = DesktopWorkbenchSession()..projectRoot = projectRoot;
  if (includeOfflineMedia) {
    sourceSession.putMedia(
      MediaBinEntry(
        name: '缺失素材A',
        type: MediaBinType.video,
        source: MediaCacheSource(
          assetId: 'asset-offline-1',
          sourceHash: _x5Hash,
          uri: '/nonexistent/x5_missing_clip_20261225.mp4',
          durationUs: 5000000,
        ),
        offline: true,
      ),
    );
  }
  final json = Map<String, dynamic>.from(sourceSession.toProjectJson());
  json['clips'] = <Map<String, dynamic>>[
    <String, dynamic>{
      'id': clipId,
      'assetId': includeOfflineMedia ? 'asset-offline-1' : null,
      'trackId': 'video-main',
      'label': clipLabel,
      'startUs': 0,
      'durationUs': 5000000,
      'sourceInUs': 0,
      'rate': 1.0,
      'gainDb': 0.0,
      'muted': false,
      'selected': false,
    },
  ];
  return json;
}

Future<void> _pumpHandoffPanel(
  WidgetTester tester, {
  required DesktopWorkbenchSession session,
  required WorkbenchArchivePort archivePort,
  Size surfaceSize = const Size(390, 844),
  CrossDeviceHandoffStep initialStep = CrossDeviceHandoffStep.archive,
  void Function(WorkbenchArchiveUiOutcome outcome)? onUnpacked,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey('x5-app-${surfaceSize.width}x${surfaceSize.height}'),
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: CrossDeviceProjectHandoffPanel(
            session: session,
            archivePort: archivePort,
            defaultArchivePath: '/tmp/x5-handoff.zip',
            defaultUnpackDirectory: '/tmp/x5-unpacked-root',
            initialStep: initialStep,
            onUnpacked: onUnpacked,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _triggerUnpack(WidgetTester tester) async {
  final toggle = find.byKey(const Key('streaming-archive-toggle'));
  expect(toggle, findsOneWidget);
  await tester.ensureVisible(toggle);
  await tester.tap(toggle);
  await tester.pumpAndSettle();

  final unpackBtn = find.byKey(const Key('streaming-archive-unpack'));
  expect(unpackBtn, findsOneWidget);
  await tester.ensureVisible(unpackBtn);
  await tester.tap(unpackBtn);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice X5: CrossDeviceProjectHandoffPanel unpacked project apply', () {
    testWidgets(
      'T1: unpack forwards onUnpacked, shows inline ready card, and dismiss leaves session untouched',
      (tester) async {
        final session = DesktopWorkbenchSession()
          ..projectRoot = '/tmp/original-root';
        final originalClipCount = session.clips.length;
        final originalFirstClipId = session.clips.first.id;
        final receivedOutcomes = <WorkbenchArchiveUiOutcome>[];

        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/x5-unpacked-root',
            projectJson: _buildPortableProjectJson(
              clipId: 'clip-unpacked-t1',
              clipLabel: '解包测试片段T1',
              projectRoot: '/tmp/x5-unpacked-root',
            ),
          ),
        );

        await _pumpHandoffPanel(
          tester,
          session: session,
          archivePort: port,
          onUnpacked: receivedOutcomes.add,
        );

        await _triggerUnpack(tester);

        expect(receivedOutcomes, hasLength(1));
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey),
          findsOneWidget,
        );

        final dismissBtn = find.byKey(
          CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey,
        );
        await tester.ensureVisible(dismissBtn);
        await tester.tap(dismissBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          findsNothing,
        );
        expect(session.projectRoot, '/tmp/original-root');
        expect(session.clips.length, originalClipCount);
        expect(session.clips.first.id, originalFirstClipId);
      },
    );

    testWidgets(
      'T2: apply unpacked project updates projectRoot, restores session, and clears stale state on next unpack',
      (tester) async {
        final session = DesktopWorkbenchSession()
          ..projectRoot = '/tmp/original-root';
        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/x5-unpacked-t2',
            projectJson: _buildPortableProjectJson(
              clipId: 'clip-unpacked-t2',
              clipLabel: '跨端解包片段T2',
              projectRoot: '/tmp/x5-unpacked-t2',
            ),
          ),
        );

        await _pumpHandoffPanel(tester, session: session, archivePort: port);
        await _triggerUnpack(tester);

        final applyBtn = find.byKey(
          CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
        );
        await tester.ensureVisible(applyBtn);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(session.projectRoot, '/tmp/x5-unpacked-t2');
        expect(session.clips.length, 1);
        expect(session.clips.first.id, 'clip-unpacked-t2');
        expect(session.clips.first.label, '跨端解包片段T2');
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          findsNothing,
        );

        // Next unpack clears previous success summary before showing new ready card.
        port.unpackOutcome = WorkbenchArchiveUiOutcome(
          ok: true,
          outputPath: '/tmp/x5-unpacked-t2-second',
          projectJson: _buildPortableProjectJson(
            clipId: 'clip-unpacked-t2-b',
            clipLabel: '二次解包片段',
            projectRoot: '/tmp/x5-unpacked-t2-second',
          ),
        );
        final unpackBtn = find.byKey(const Key('streaming-archive-unpack'));
        await tester.ensureVisible(unpackBtn);
        await tester.tap(unpackBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
          findsNothing,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: applied project with offline media offers >=48x48dp shortcut that jumps to Step 2 relink',
      (tester) async {
        final session = DesktopWorkbenchSession()
          ..projectRoot = '/tmp/original-root';
        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/x5-unpacked-t3',
            projectJson: _buildPortableProjectJson(
              clipId: 'clip-unpacked-t3',
              clipLabel: '含离线素材片段T3',
              projectRoot: '/tmp/x5-unpacked-t3',
              includeOfflineMedia: true,
            ),
          ),
        );

        await _pumpHandoffPanel(
          tester,
          session: session,
          archivePort: port,
          surfaceSize: const Size(390, 844),
        );
        await _triggerUnpack(tester);

        final applyBtn = find.byKey(
          CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
        );
        await tester.ensureVisible(applyBtn);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(session.offlineMediaIds, contains('asset-offline-1'));
        final jumpBtn = find.byKey(
          CrossDeviceProjectHandoffPanel.jumpToRelinkButtonKey,
        );
        expect(jumpBtn, findsOneWidget);
        final jumpSize = tester.getSize(jumpBtn);
        expect(jumpSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(jumpSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.ensureVisible(jumpBtn);
        await tester.tap(jumpBtn);
        await tester.pumpAndSettle();

        expect(find.byType(OfflineMediaRelinkPanel), findsOneWidget);
      },
    );

    testWidgets(
      'T4: invalid unpacked projectJson fails closed, rolls back projectRoot, and shows inline error',
      (tester) async {
        final session = DesktopWorkbenchSession()
          ..projectRoot = '/tmp/original-root-t4';
        final originalClipCount = session.clips.length;
        final originalFirstClipId = session.clips.first.id;

        final port = _FakeArchivePort(
          unpackOutcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/corrupted-unpacked-t4',
            projectJson: <String, dynamic>{
              'clips': <dynamic>[
                <String, dynamic>{
                  'id': 'bad-clip',
                  'trackId': 'video-main',
                  'label': '非法时长',
                  'startUs': -100,
                  'durationUs': 0,
                },
              ],
            },
          ),
        );

        await _pumpHandoffPanel(tester, session: session, archivePort: port);
        await _triggerUnpack(tester);

        final applyBtn = find.byKey(
          CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
        );
        await tester.ensureVisible(applyBtn);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(session.projectRoot, '/tmp/original-root-t4');
        expect(session.clips.length, originalClipCount);
        expect(session.clips.first.id, originalFirstClipId);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedErrorKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T5: three viewports zero overflow, >=48x48dp touch targets, and static Web-safe redline guard',
      (tester) async {
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          final session = DesktopWorkbenchSession()
            ..projectRoot = '/tmp/original-root-t5';
          final port = _FakeArchivePort(
            unpackOutcome: WorkbenchArchiveUiOutcome(
              ok: true,
              outputPath: '/tmp/x5-unpacked-t5',
              projectJson: _buildPortableProjectJson(
                clipId: 'clip-unpacked-t5',
                clipLabel: '三视口检查片段',
                projectRoot: '/tmp/x5-unpacked-t5',
                includeOfflineMedia: true,
              ),
            ),
          );

          await _pumpHandoffPanel(
            tester,
            session: session,
            archivePort: port,
            surfaceSize: size,
          );
          await _triggerUnpack(tester);

          final applyBtn = find.byKey(
            CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
          );
          final dismissBtn = find.byKey(
            CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey,
          );
          expect(applyBtn, findsOneWidget);
          expect(dismissBtn, findsOneWidget);

          final applySize = tester.getSize(applyBtn);
          final dismissSize = tester.getSize(dismissBtn);
          expect(
            applySize.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(
            applySize.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(
            dismissSize.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(
            dismissSize.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(tester.takeException(), isNull);
        }

        // Static redline guard on cross_device_project_handoff_panel.dart
        final source = File(
          'lib/cross_device_project_handoff_panel.dart',
        ).readAsStringSync();
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'syncLock',
          'package:studio_sdk/studio_sdk.dart',
        ]) {
          expect(
            source.contains(forbidden),
            isFalse,
            reason:
                'Forbidden token $forbidden in cross_device_project_handoff_panel.dart',
          );
        }
        expect(source.contains('directRtcAvailable == false'), isTrue);
        expect(source.contains('sixPlatformVerified == false'), isTrue);
        expect(source.contains('previewExportConsistent == false'), isTrue);
      },
    );
  });
}
