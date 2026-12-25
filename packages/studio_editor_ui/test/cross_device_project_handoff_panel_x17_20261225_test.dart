import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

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
    durationUs: 4000000,
  ),
  offline: offline,
);

final class _FakeArchivePort implements WorkbenchArchivePort {
  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async => WorkbenchArchiveUiOutcome(
    ok: true,
    outputPath: destinationPath,
    deduplicatedCount: 1,
  );

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async => WorkbenchArchiveUiOutcome(
    ok: true,
    outputPath: destinationDirectory,
  );
}

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) => MediaQuery(
  data: MediaQueryData(size: size),
  child: MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: size.width, child: child),
      ),
    ),
  ),
);

void main() {
  group('Slice X17: CrossDeviceProjectHandoffPanel desktop/mobile polish TDD', () {
    testWidgets(
      'T1: live 4-state status badge, legacy Keys & 3 non-dismissible honesty locks preserved',
      (tester) async {
        final offlineSession = DesktopWorkbenchSession();
        offlineSession.putMedia(
          _sampleMedia(
            id: 'm1',
            name: 'clip.mp4',
            uri: '/missing/clip.mp4',
            offline: true,
          ),
        );

        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: offlineSession,
              archivePort: _FakeArchivePort(),
            ),
          ),
        );

        expect(find.byKey(CrossDeviceProjectHandoffPanel.panelKey), findsOneWidget);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.readinessBannerKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.textContaining('待重连 1 项'), findsOneWidget);
        for (final lock in CrossDeviceProjectHandoffPanel.honestyLocks) {
          expect(find.textContaining(lock), findsOneWidget);
        }

        // Local-only check (no archivePort, all online)
        final localSession = DesktopWorkbenchSession();
        await tester.pumpWidget(
          _wrap(CrossDeviceProjectHandoffPanel(session: localSession)),
        );
        expect(find.textContaining('仅本地检查'), findsOneWidget);

        // Ready for handoff (all online + archivePort)
        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: localSession,
              archivePort: _FakeArchivePort(),
            ),
          ),
        );
        expect(find.textContaining('就绪可交接'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: compact readiness banner quick-jump routes to relink or archive in 1 tap',
      (tester) async {
        final offlineSession = DesktopWorkbenchSession();
        offlineSession.putMedia(
          _sampleMedia(
            id: 'm1',
            name: 'clip.mp4',
            uri: '/missing/clip.mp4',
            offline: true,
          ),
        );

        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: offlineSession,
              archivePort: _FakeArchivePort(),
              initialStep: CrossDeviceHandoffStep.compute,
            ),
            size: const Size(390, 844),
          ),
        );

        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.quickJumpKey),
          findsOneWidget,
        );
        expect(find.text('前往重连'), findsOneWidget);

        await tester.tap(find.byKey(CrossDeviceProjectHandoffPanel.quickJumpKey));
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            CrossDeviceProjectHandoffPanel.stepCardKey(
              CrossDeviceHandoffStep.relink,
            ),
          ),
          findsOneWidget,
        );

        // Ready state -> quick-jump routes to archive
        final readySession = DesktopWorkbenchSession();
        await tester.pumpWidget(
          _wrap(
            CrossDeviceProjectHandoffPanel(
              session: readySession,
              archivePort: _FakeArchivePort(),
              initialStep: CrossDeviceHandoffStep.compute,
            ),
            size: const Size(390, 844),
          ),
        );

        expect(find.text('前往归档'), findsOneWidget);
        await tester.tap(find.byKey(CrossDeviceProjectHandoffPanel.quickJumpKey));
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            CrossDeviceProjectHandoffPanel.stepCardKey(
              CrossDeviceHandoffStep.archive,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic summary, clipboard copy & 3-way auto-reset receipt with zero dialogs',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<Object?, Object?>;
                copiedText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final scheduleA = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-x17',
          localRole: ComputeSessionRole.coordinator,
          connectedPeerCount: 2,
          jobs: const [],
        );
        final scheduleB = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-x17',
          localRole: ComputeSessionRole.worker,
          connectedPeerCount: 1,
          jobs: const [],
        );

        final s1 = CrossDeviceProjectHandoffPanel.buildDeterministicHandoffSummary(
          activeStep: CrossDeviceHandoffStep.compute,
          schedule: scheduleA,
          offlineMediaCount: 1,
          offlineCaptionCount: 0,
          missingFontCount: 2,
          hasArchivePort: true,
          hasPendingUnpacked: false,
        );
        final s2 = CrossDeviceProjectHandoffPanel.buildDeterministicHandoffSummary(
          activeStep: CrossDeviceHandoffStep.compute,
          schedule: scheduleA,
          offlineMediaCount: 1,
          offlineCaptionCount: 0,
          missingFontCount: 2,
          hasArchivePort: true,
          hasPendingUnpacked: false,
        );
        expect(s1, equals(s2));
        expect(s1, contains('directRtcAvailable=false'));
        expect(s1, contains('sixPlatformVerified=false'));
        expect(s1, contains('previewExportConsistent=false'));
        expect(s1, contains('i023Closed=false'));
        expect(s1, contains('physicalDeviceVerified=false'));

        var refreshCount = 0;
        final session = DesktopWorkbenchSession();
        Widget buildWidget(ComputeSessionScheduleSnapshot sched) => _wrap(
          CrossDeviceProjectHandoffPanel(
            session: session,
            computeSchedule: sched,
            archivePort: _FakeArchivePort(),
            onRefreshComputeSchedule: () => refreshCount++,
          ),
          size: const Size(390, 844),
        );

        await tester.pumpWidget(buildWidget(scheduleA));
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.copySummaryKey),
        );
        await tester.pumpAndSettle();

        expect(copiedText, isNotNull);
        expect(copiedText, contains('directRtcAvailable=false'));
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);

        // Reset 1: switch step
        await tester.tap(
          find.byKey(
            CrossDeviceProjectHandoffPanel.stepTabKey(
              CrossDeviceHandoffStep.relink,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
          findsNothing,
        );

        // Re-copy, then Reset 2: tap refresh
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.tap(find.byKey(CrossDeviceProjectHandoffPanel.refreshKey));
        await tester.pumpAndSettle();
        expect(refreshCount, 1);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
          findsNothing,
        );

        // Re-copy, then Reset 3: didUpdateWidget with new schedule
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.copySummaryKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.pumpWidget(buildWidget(scheduleB));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (tester) async {
        final session = DesktopWorkbenchSession();
        session.putMedia(
          _sampleMedia(
            id: 'm1',
            name: 'clip.mp4',
            uri: '/missing/clip.mp4',
            offline: true,
          ),
        );

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrap(
              CrossDeviceProjectHandoffPanel(
                session: session,
                archivePort: _FakeArchivePort(),
                onRefreshComputeSchedule: () {},
              ),
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in [
            CrossDeviceProjectHandoffPanel.refreshKey,
            CrossDeviceProjectHandoffPanel.copySummaryKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
          if (size.width < 960) {
            final quickRect = tester.getRect(
              find.byKey(CrossDeviceProjectHandoffPanel.quickJumpKey),
            );
            expect(
              quickRect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
            expect(
              quickRect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
            for (final step in CrossDeviceHandoffStep.values) {
              final tabRect = tester.getRect(
                find.byKey(CrossDeviceProjectHandoffPanel.stepTabKey(step)),
              );
              expect(
                tabRect.width,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
              );
              expect(
                tabRect.height,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
              );
            }
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard', () {
      final src = File(
        'lib/cross_device_project_handoff_panel.dart',
      ).readAsStringSync();
      final codeOnly = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(codeOnly, isNot(contains(forbidden)), reason: 'Found $forbidden');
      }

      for (final lock in const [
        'directRtcAvailable=false',
        'sixPlatformVerified=false',
        'previewExportConsistent=false',
        'i023Closed=false',
        'physicalDeviceVerified=false',
      ]) {
        expect(codeOnly, contains(lock));
      }
    });
  });
}
