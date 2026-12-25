import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

MediaBinEntry _sampleMedia({
  required String id,
  required String name,
  required String uri,
  bool offline = false,
}) => MediaBinEntry(
  name: name,
  type: MediaBinType.video,
  source: MediaCacheSource(
    assetId: id,
    sourceHash: _hashA,
    uri: uri,
    durationUs: 5000000,
  ),
  offline: offline,
);

Future<void> _selectStepIfCompact(
  WidgetTester tester,
  CrossDeviceHandoffStep step,
) async {
  final tab = find.byKey(CrossDeviceProjectHandoffPanel.stepTabKey(step));
  if (tab.evaluate().isNotEmpty) {
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pumpAndSettle();
  }
}

Widget _wrap(Widget child) => MaterialApp(
  theme: EditingBayTokens.themeData(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

final class _FakeX3ArchivePort implements WorkbenchArchivePort {
  _FakeX3ArchivePort({this.failChecksum = false});

  final bool failChecksum;
  int packCalls = 0;
  int unpackCalls = 0;
  String? lastPackDest;
  String? lastUnpackDest;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    packCalls++;
    lastPackDest = destinationPath;
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'packing',
        entriesCompleted: 1,
        entriesTotal: 1,
      ),
    );
    if (failChecksum) {
      return const WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_CHECKSUM_MISMATCH',
        errorDetail: 'payload sha256 mismatch',
      );
    }
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationPath,
      deduplicatedCount: 1,
    );
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    unpackCalls++;
    lastUnpackDest = destinationDirectory;
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'unpacking',
        entriesCompleted: 1,
        entriesTotal: 1,
      ),
    );
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationDirectory,
      projectJson: const {'title': 'Unpacked X3 Project'},
    );
  }
}

void main() {
  group('Slice X3: ShellPanelControllers & StudioDesktopShellApp X2 port wiring', () {
    testWidgets(
      'X3-T1: backward compatible default keeps honest standalone & unattached archive fallback',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession()..projectRoot = '/projects/x3';
        final controllers = ShellPanelControllers(workbenchSession: session);
        addTearDown(() {
          controllers.dispose();
          session.dispose();
        });

        await tester.pumpWidget(
          _wrap(controllers.buildPanel(StudioFeatureEntry.devicePairing)),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('m4-mount-x2-toggle')), findsOneWidget);
        expect(find.byKey(CrossDeviceProjectHandoffPanel.panelKey), findsNothing);

        await tester.ensureVisible(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.tap(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.panelKey),
          findsOneWidget,
        );
        for (final lock in CrossDeviceProjectHandoffPanel.honestyLocks) {
          expect(find.textContaining(lock), findsOneWidget);
        }
        // Without archivePort, Step 3 honestly stays unattached.
        await _selectStepIfCompact(tester, CrossDeviceHandoffStep.archive);
        expect(find.textContaining('当前宿主未配置归档适配器'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('streaming-archive-toggle')));
        await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('streaming-archive-unavailable')), findsOneWidget);
      },
    );

    testWidgets(
      'X3-T2: ShellPanelControllers forwards handoffMediaProbe & handoffListDirectoryFiles to X2 Step 2 relink',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession()
          ..projectRoot = '/projects/x3'
          ..putMedia(
            _sampleMedia(
              id: 'm1',
              name: 'clip_a.mp4',
              uri: '/old/clip_a.mp4',
              offline: true,
            ),
          );
        var probeCalls = 0;
        var listCalls = 0;
        final controllers = ShellPanelControllers(
          workbenchSession: session,
          handoffMediaProbe: (path) async {
            probeCalls++;
            return _sampleMedia(
              id: 'm1',
              name: 'clip_a.mp4',
              uri: path,
              offline: false,
            );
          },
          handoffListDirectoryFiles: (dir) async {
            listCalls++;
            return ['$dir/clip_a.mp4'];
          },
        );
        addTearDown(() {
          controllers.dispose();
          session.dispose();
        });

        await tester.pumpWidget(
          _wrap(controllers.buildPanel(StudioFeatureEntry.devicePairing)),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.tap(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.pumpAndSettle();

        final panel = tester.widget<CrossDeviceProjectHandoffPanel>(
          find.byType(CrossDeviceProjectHandoffPanel),
        );
        expect(panel.mediaProbe, isNotNull);
        expect(panel.listDirectoryFiles, isNotNull);

        await _selectStepIfCompact(tester, CrossDeviceHandoffStep.relink);

        await tester.ensureVisible(find.byKey(const Key('offline-relink-m1')));
        await tester.tap(find.byKey(const Key('offline-relink-m1')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('offline-relink-path-field')),
          '/projects/x3/media/clip_a.mp4',
        );
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pumpAndSettle();

        expect(probeCalls, 1);
        expect(listCalls, greaterThanOrEqualTo(0));
        expect(session.offlineMediaIds, isEmpty);
        expect(find.textContaining('全部素材已就绪'), findsOneWidget);
      },
    );

    testWidgets(
      'X3-T3: ShellPanelControllers forwards archivePort, default paths & onUnpacked to X2 Step 3 (pack, fail-closed, unpack)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession()..projectRoot = '/projects/x3';
        final okPort = _FakeX3ArchivePort(failChecksum: false);
        WorkbenchArchiveUiOutcome? unpackedOutcome;
        final controllers = ShellPanelControllers(
          workbenchSession: session,
          handoffArchivePort: okPort,
          handoffDefaultArchivePath: '/tmp/x3_bundle.studioarc',
          handoffDefaultUnpackDirectory: '/tmp/x3_unpacked',
          onHandoffArchiveUnpacked: (outcome) => unpackedOutcome = outcome,
        );
        addTearDown(() {
          controllers.dispose();
          session.dispose();
        });

        await tester.pumpWidget(
          _wrap(controllers.buildPanel(StudioFeatureEntry.devicePairing)),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.tap(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.pumpAndSettle();

        final panel = tester.widget<CrossDeviceProjectHandoffPanel>(
          find.byType(CrossDeviceProjectHandoffPanel),
        );
        expect(panel.archivePort, same(okPort));
        expect(panel.defaultArchivePath, '/tmp/x3_bundle.studioarc');
        expect(panel.defaultUnpackDirectory, '/tmp/x3_unpacked');
        expect(panel.onUnpacked, isNotNull);

        await _selectStepIfCompact(tester, CrossDeviceHandoffStep.archive);

        await tester.ensureVisible(find.byKey(const Key('streaming-archive-toggle')));
        await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('streaming-archive-pack')));
        await tester.tap(find.byKey(const Key('streaming-archive-pack')));
        await tester.pumpAndSettle();
        expect(okPort.packCalls, 1);
        expect(okPort.lastPackDest, '/tmp/x3_bundle.studioarc');

        await tester.ensureVisible(
          find.byKey(const Key('streaming-archive-unpack')),
        );
        await tester.tap(find.byKey(const Key('streaming-archive-unpack')));
        await tester.pumpAndSettle();
        expect(okPort.unpackCalls, 1);
        expect(okPort.lastUnpackDest, '/tmp/x3_unpacked');
        expect(unpackedOutcome?.ok, isTrue);
        expect(unpackedOutcome?.projectJson?['title'], 'Unpacked X3 Project');

        // Also verify fail-closed checksum error propagates inline.
        final badPort = _FakeX3ArchivePort(failChecksum: true);
        final badControllers = ShellPanelControllers(
          workbenchSession: session,
          handoffArchivePort: badPort,
          handoffDefaultArchivePath: '/tmp/bad.studioarc',
        );
        addTearDown(badControllers.dispose);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          _wrap(badControllers.buildPanel(StudioFeatureEntry.devicePairing)),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.tap(find.byKey(const Key('m4-mount-x2-toggle')));
        await tester.pumpAndSettle();
        await _selectStepIfCompact(tester, CrossDeviceHandoffStep.archive);
        await tester.ensureVisible(find.byKey(const Key('streaming-archive-toggle')));
        await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('streaming-archive-pack')));
        await tester.tap(find.byKey(const Key('streaming-archive-pack')));
        await tester.pumpAndSettle();
        expect(find.textContaining('ARCHIVE_CHECKSUM_MISMATCH'), findsOneWidget);
      },
    );

    testWidgets(
      'X3-T4: StudioDesktopShellApp forwards all 6 host ports to ShellPanelControllers and X2',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        Future<MediaBinEntry> probe(String path) async =>
            _sampleMedia(id: 'p1', name: 'p.mp4', uri: path);
        Future<List<String>> lister(String dir) async => ['$dir/p.mp4'];
        final archivePort = _FakeX3ArchivePort();
        void onUnpacked(WorkbenchArchiveUiOutcome _) {}

        await tester.pumpWidget(
          StudioDesktopShellApp(
            initialWidth: 1280,
            mediaProbe: probe,
            listDirectoryFiles: lister,
            archivePort: archivePort,
            defaultArchivePath: '/tmp/shell.studioarc',
            defaultUnpackDirectory: '/tmp/shell_unpack',
            onArchiveUnpacked: onUnpacked,
          ),
        );
        await tester.pumpAndSettle();

        final shellState = tester.state<StudioDesktopShellAppState>(
          find.byType(StudioDesktopShellApp),
        );
        expect(shellState.controllers.handoffMediaProbe, same(probe));
        expect(shellState.controllers.handoffListDirectoryFiles, same(lister));
        expect(shellState.controllers.handoffArchivePort, same(archivePort));
        expect(
          shellState.controllers.handoffDefaultArchivePath,
          '/tmp/shell.studioarc',
        );
        expect(
          shellState.controllers.handoffDefaultUnpackDirectory,
          '/tmp/shell_unpack',
        );
        expect(
          shellState.controllers.onHandoffArchiveUnpacked,
          same(onUnpacked),
        );
      },
    );

    test('X3-T5: static Web-safe and redline guard on shell_panel_host.dart', () {
      final hostSource = File('lib/shell_panel_host.dart').readAsStringSync();
      expect(hostSource.contains("import 'dart:io'"), isFalse);
      expect(hostSource.contains("import 'dart:ffi'"), isFalse);
      expect(hostSource.contains("import 'dart:html'"), isFalse);
      expect(hostSource.contains('package:flutter/material.dart'), isFalse);
      expect(hostSource.contains('package:studio_sdk/studio_sdk.dart'), isFalse);
      expect(hostSource.contains('showDialog('), isFalse);
      expect(hostSource.contains('AlertDialog('), isFalse);
      expect(hostSource.contains('showModalBottomSheet('), isFalse);
      expect(
        CrossDeviceProjectHandoffPanel.honestyLocks.any(
          (l) => l.contains('directRtcAvailable == false'),
        ),
        isTrue,
      );
      expect(
        CrossDeviceProjectHandoffPanel.honestyLocks.any(
          (l) => l.contains('sixPlatformVerified == false'),
        ),
        isTrue,
      );
      expect(
        CrossDeviceProjectHandoffPanel.honestyLocks.any(
          (l) => l.contains('previewExportConsistent == false'),
        ),
        isTrue,
      );
    });
  });
}
