import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

MediaBinEntry _sampleMedia({
  required String id,
  required String name,
  required String uri,
  bool offline = false,
  String sourceHash = _hashA,
  int durationUs = 4000000,
}) => MediaBinEntry(
  name: name,
  type: MediaBinType.video,
  source: MediaCacheSource(
    assetId: id,
    sourceHash: sourceHash,
    uri: uri,
    durationUs: durationUs,
  ),
  offline: offline,
);

final class _FakeArchivePort implements WorkbenchArchivePort {
  _FakeArchivePort({this.failChecksum = false});

  final bool failChecksum;
  int packCalls = 0;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    packCalls++;
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'packing',
        entriesCompleted: 1,
        entriesTotal: 2,
      ),
    );
    if (failChecksum) {
      return const WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_CHECKSUM_MISMATCH',
        errorDetail: 'asset-1 sha256 mismatch',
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
    return WorkbenchArchiveUiOutcome(
      ok: !failChecksum,
      outputPath: destinationDirectory,
      errorCode: failChecksum ? 'ARCHIVE_CHECKSUM_MISMATCH' : null,
      errorDetail: failChecksum ? 'manifest checksum mismatch' : null,
    );
  }
}

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) => MediaQuery(
  data: MediaQueryData(size: size),
  child: MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  ),
);

void main() {
  group('Slice X2: CrossDeviceProjectHandoffPanel', () {
    testWidgets(
      'X2-T1: honest standalone default, 3 permanent honesty locks, and refresh callback',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession()..projectRoot = '/projects/demo';
        addTearDown(session.dispose);

        var refreshed = 0;
        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: session,
              onRefreshComputeSchedule: () => refreshed++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.panelKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.readinessBannerKey),
          findsOneWidget,
        );
        expect(find.textContaining('单机本地'), findsWidgets);
        for (final lock in CrossDeviceProjectHandoffPanel.honestyLocks) {
          expect(find.textContaining(lock), findsOneWidget);
        }

        final refreshBtn = find.byKey(CrossDeviceProjectHandoffPanel.refreshKey);
        expect(refreshBtn, findsOneWidget);
        final refreshSize = tester.getSize(refreshBtn);
        expect(refreshSize.width, greaterThanOrEqualTo(48));
        expect(refreshSize.height, greaterThanOrEqualTo(48));

        await tester.tap(refreshBtn);
        await tester.pump();
        expect(refreshed, 1);
      },
    );

    testWidgets(
      'X2-T2: migration report & offline media relink updates readiness inline',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final offlineClip = _sampleMedia(
          id: 'm1',
          name: 'interview.mp4',
          uri: '/old/interview.mp4',
          offline: true,
        );
        final session = DesktopWorkbenchSession()
          ..projectRoot = '/projects/demo'
          ..putMedia(offlineClip)
          ..putCaptionSidecar(
            const WorkbenchCaptionSidecar(
              id: 'cap-1',
              uri: 'captions/en.srt',
              format: 'srt',
              hash: _hashB,
              offline: true,
            ),
          )
          ..lastMigrationReport = const ProjectAssetMigrationReport(
            hadLegacyAbsolutePaths: true,
            migratedCount: 2,
            offlineEntryIds: ['m1'],
            missingFontRefs: ['font-missing'],
            droppedUnresolvedProxies: 1,
          );
        addTearDown(session.dispose);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: session,
              mediaProbe: (path) async => _sampleMedia(
                id: 'm1',
                name: 'interview.mp4',
                uri: path,
                offline: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('需先重连'), findsOneWidget);
        expect(find.textContaining('font-missing'), findsOneWidget);
        expect(find.byKey(const Key('offline-relink-panel')), findsOneWidget);

        // Relink m1 inline via reused OfflineMediaRelinkPanel.
        await tester.ensureVisible(find.byKey(const Key('offline-relink-m1')));
        await tester.tap(find.byKey(const Key('offline-relink-m1')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('offline-relink-path-field')),
          '/projects/demo/media/interview.mp4',
        );
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pumpAndSettle();

        expect(session.offlineMediaIds, isEmpty);
        expect(find.textContaining('已重新链接 interview.mp4'), findsOneWidget);
      },
    );

    testWidgets(
      'X2-T3: streaming archive pack and checksum failure fail-closed inline without dialogs',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession()..projectRoot = '/projects/demo';
        addTearDown(session.dispose);

        final port = _FakeArchivePort(failChecksum: true);
        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: session,
              archivePort: port,
              defaultArchivePath: '/tmp/demo.studioarchive',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggle = find.byKey(const Key('streaming-archive-toggle'));
        expect(toggle, findsOneWidget);
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        final packBtn = find.byKey(const Key('streaming-archive-pack'));
        await tester.ensureVisible(packBtn);
        await tester.tap(packBtn);
        await tester.pumpAndSettle();

        expect(port.packCalls, 1);
        expect(find.byKey(const Key('streaming-archive-error')), findsOneWidget);
        expect(find.textContaining('ARCHIVE_CHECKSUM_MISMATCH'), findsOneWidget);
      },
    );

    testWidgets(
      'X2-T4: responsive 390x844 portrait, 844x390 landscape, and 1280x800 desktop have >=48dp targets and zero overflow',
      (tester) async {
        final session = DesktopWorkbenchSession()..projectRoot = '/projects/demo';
        addTearDown(session.dispose);

        final snapshot = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-x2',
          localRole: ComputeSessionRole.coordinator,
          connectedPeerCount: 1,
          availableRemoteWorkerCount: 1,
          jobs: const [
            ComputeScheduledJobView(
              jobId: 'job-1',
              state: ComputeJobState.running,
              assignedPeerId: 'peer-mac',
              lane: 'remoteGpu',
            ),
          ],
        );

        for (final size in const [
          Size(390, 844),
          Size(844, 390),
          Size(1280, 800),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrap(
              CrossDeviceProjectHandoffPanel(
                session: session,
                computeSchedule: snapshot,
                onRefreshComputeSchedule: () {},
              ),
              size: size,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'overflow at $size');

          if (size.width < 960) {
            for (final step in CrossDeviceHandoffStep.values) {
              final tab = find.byKey(
                CrossDeviceProjectHandoffPanel.stepTabKey(step),
              );
              expect(tab, findsOneWidget, reason: 'missing tab $step at $size');
              final tabSize = tester.getSize(tab);
              expect(tabSize.width, greaterThanOrEqualTo(48));
              expect(tabSize.height, greaterThanOrEqualTo(48));
            }

            // Switch step tabs on compact/landscape viewports.
            await tester.tap(
              find.byKey(
                CrossDeviceProjectHandoffPanel.stepTabKey(
                  CrossDeviceHandoffStep.archive,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('streaming-archive-panel')), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'step switch at $size');
          } else {
            // Desktop shows all 3 step cards simultaneously.
            for (final step in CrossDeviceHandoffStep.values) {
              expect(
                find.byKey(CrossDeviceProjectHandoffPanel.stepCardKey(step)),
                findsOneWidget,
              );
            }
          }
        }
        tester.view.reset();
      },
    );

    testWidgets(
      'X2-T5: DevicePairingPanel optional projectHandoffPanel mount is backward compatible and reachable',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Legacy call without projectHandoffPanel continues working unchanged.
        await tester.pumpWidget(_wrap(const DevicePairingPanel()));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.panelKey),
          findsNothing,
        );

        // Option A mount renders the inline handoff wizard inside DevicePairingPanel.
        final session = DesktopWorkbenchSession()..projectRoot = '/projects/demo';
        addTearDown(session.dispose);
        await tester.pumpWidget(
          _wrap(
            DevicePairingPanel(
              projectHandoffPanel: CrossDeviceProjectHandoffPanel(
                session: session,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.panelKey),
          findsOneWidget,
        );
      },
    );

    test('X2-T6: static Web-safe and design-token redline guard', () {
      final source = File(
        'lib/cross_device_project_handoff_panel.dart',
      ).readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('///') && !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'Color(0x',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(
          codeLines.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found in X2 library: $forbidden',
        );
      }
      expect(source.contains('EditingBayTokens'), isTrue);
      expect(source.contains('directRtcAvailable == false'), isTrue);
    });
  });
}
