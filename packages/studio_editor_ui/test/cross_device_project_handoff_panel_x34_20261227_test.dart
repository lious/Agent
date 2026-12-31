import 'dart:io';
import 'dart:ui' as ui;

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

final class _UnpackArchivePort implements WorkbenchArchivePort {
  _UnpackArchivePort({this.unpackedJson});

  Map<String, dynamic>? unpackedJson;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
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
    projectJson: unpackedJson,
  );
}

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) => MediaQuery(
  data: MediaQueryData(size: size),
  child: MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: size.width, child: child),
      ),
    ),
  ),
);

bool _hasLiveRegionAncestorOrSelf(WidgetTester tester, Finder finder) {
  final node = tester.getSemantics(finder);
  if (node.flagsCollection.isLiveRegion) return true;
  var current = node.parent;
  while (current != null) {
    if (current.flagsCollection.isLiveRegion) return true;
    current = current.parent;
  }
  return false;
}

void main() {
  group(
    'Slice X34: CrossDeviceProjectHandoffPanel CapCut dark wizard & a11y polish',
    () {
      testWidgets(
        'T1: 14 legacy keys & 3 honestyLocks preserved, outer antiAlias Material, and liveRegion on 5 status surfaces',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final handle = tester.ensureSemantics();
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

          final sourceSession = DesktopWorkbenchSession()
            ..projectRoot = '/projects/src'
            ..putMedia(
              _sampleMedia(
                id: 'm-off',
                name: 'offline.mp4',
                uri: '/missing/offline.mp4',
                offline: true,
              ),
            );
          final validProjectJson = sourceSession.toProjectJson();
          sourceSession.dispose();

          final session = DesktopWorkbenchSession()
            ..projectRoot = '/projects/dst';
          addTearDown(session.dispose);

          final port = _UnpackArchivePort(
            unpackedJson: <String, dynamic>{'schemaVersion': 999},
          );

          await tester.pumpWidget(
            _wrap(
              CrossDeviceProjectHandoffPanel(
                session: session,
                archivePort: port,
                defaultArchivePath: '/tmp/handoff.studioarchive',
                defaultUnpackDirectory: '/tmp/unpacked',
                initialStep: CrossDeviceHandoffStep.archive,
              ),
              size: const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          // Outer Material(clipBehavior: Clip.antiAlias)
          final panelFinder = find.byKey(
            CrossDeviceProjectHandoffPanel.panelKey,
          );
          expect(panelFinder, findsOneWidget);
          final outerMaterial = tester.widget<Material>(
            find.descendant(
              of: panelFinder,
              matching: find.byType(Material),
            ).first,
          );
          expect(outerMaterial.clipBehavior, Clip.antiAlias);

          // All 3 Chinese honesty locks remain visible
          for (final lock in CrossDeviceProjectHandoffPanel.honestyLocks) {
            expect(find.textContaining(lock), findsOneWidget);
          }

          // liveRegion on statusBadgeKey and readinessBannerKey
          expect(
            _hasLiveRegionAncestorOrSelf(
              tester,
              find.byKey(CrossDeviceProjectHandoffPanel.statusBadgeKey),
            ),
            isTrue,
          );
          expect(
            _hasLiveRegionAncestorOrSelf(
              tester,
              find.byKey(CrossDeviceProjectHandoffPanel.readinessBannerKey),
            ),
            isTrue,
          );

          // Copy summary -> copiedBadgeKey liveRegion
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(copiedText, isNotNull);
          expect(
            _hasLiveRegionAncestorOrSelf(
              tester,
              find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
            ),
            isTrue,
          );

          // Trigger unpack with invalid JSON -> apply -> applyUnpackedErrorKey liveRegion
          await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedErrorKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestorOrSelf(
              tester,
              find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedErrorKey),
            ),
            isTrue,
          );

          // Trigger unpack with valid JSON -> apply -> applyUnpackedSuccessKey liveRegion
          port.unpackedJson = validProjectJson;
          await tester.ensureVisible(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestorOrSelf(
              tester,
              find.byKey(
                CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey,
              ),
            ),
            isTrue,
          );

          handle.dispose();
        },
      );

      testWidgets(
        'T2: step tabs, refreshKey (enabled & disabled), quickJumpKey, copySummaryKey & unpacked buttons expose MergeSemantics + button/enabled/selected',
        (tester) async {
          tester.view.physicalSize = const Size(800, 1400);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final handle = tester.ensureSemantics();
          final offlineSession = DesktopWorkbenchSession()
            ..putMedia(
              _sampleMedia(
                id: 'm1',
                name: 'clip.mp4',
                uri: '/missing/clip.mp4',
                offline: true,
              ),
            );
          addTearDown(offlineSession.dispose);

          // Mount without onRefreshComputeSchedule -> refreshKey visible with enabled: false
          await tester.pumpWidget(
            _wrap(
              CrossDeviceProjectHandoffPanel(
                session: offlineSession,
                archivePort: _UnpackArchivePort(),
                initialStep: CrossDeviceHandoffStep.compute,
              ),
              size: const Size(390, 844),
            ),
          );
          await tester.pumpAndSettle();

          final disabledRefresh = find.byKey(
            CrossDeviceProjectHandoffPanel.refreshKey,
          );
          expect(disabledRefresh, findsOneWidget);
          final disabledRefreshNode = tester.getSemantics(disabledRefresh);
          expect(disabledRefreshNode.flagsCollection.isButton, isTrue);
          expect(
            disabledRefreshNode.flagsCollection.isEnabled,
            ui.Tristate.isFalse,
          );

          // Step tabs selected semantics
          final computeTab = find.byKey(
            CrossDeviceProjectHandoffPanel.stepTabKey(
              CrossDeviceHandoffStep.compute,
            ),
          );
          final relinkTab = find.byKey(
            CrossDeviceProjectHandoffPanel.stepTabKey(
              CrossDeviceHandoffStep.relink,
            ),
          );
          expect(
            tester.getSemantics(computeTab).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(computeTab).flagsCollection.isSelected,
            ui.Tristate.isTrue,
          );
          expect(
            tester.getSemantics(relinkTab).flagsCollection.isSelected,
            ui.Tristate.isFalse,
          );

          // quickJumpKey and copySummaryKey semantics
          final quickJump = find.byKey(
            CrossDeviceProjectHandoffPanel.quickJumpKey,
          );
          expect(tester.getSemantics(quickJump).flagsCollection.isButton, isTrue);
          expect(
            tester.getSemantics(quickJump).flagsCollection.isEnabled,
            ui.Tristate.isTrue,
          );
          final copyBtn = find.byKey(
            CrossDeviceProjectHandoffPanel.copySummaryKey,
          );
          expect(tester.getSemantics(copyBtn).flagsCollection.isButton, isTrue);
          expect(
            tester.getSemantics(copyBtn).flagsCollection.isEnabled,
            ui.Tristate.isTrue,
          );

          // Mount with onRefreshComputeSchedule -> enabled: true
          var refreshed = 0;
          final port = _UnpackArchivePort(
            unpackedJson: offlineSession.toProjectJson(),
          );
          await tester.pumpWidget(
            _wrap(
              CrossDeviceProjectHandoffPanel(
                session: offlineSession,
                archivePort: port,
                defaultArchivePath: '/tmp/a.studioarchive',
                defaultUnpackDirectory: '/tmp/out',
                onRefreshComputeSchedule: () => refreshed++,
                initialStep: CrossDeviceHandoffStep.archive,
              ),
              size: const Size(390, 844),
            ),
          );
          await tester.pumpAndSettle();

          final enabledRefresh = find.byKey(
            CrossDeviceProjectHandoffPanel.refreshKey,
          );
          expect(
            tester.getSemantics(enabledRefresh).flagsCollection.isEnabled,
            ui.Tristate.isTrue,
          );
          await tester.tap(enabledRefresh);
          await tester.pump();
          expect(refreshed, 1);

          // Unpack -> verify apply & dismiss buttons semantics -> apply -> verify jumpToRelinkButtonKey semantics
          await tester.tap(
            find.byKey(
              CrossDeviceProjectHandoffPanel.stepTabKey(
                CrossDeviceHandoffStep.archive,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          final applyBtn = find.byKey(
            CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
          );
          final dismissBtn = find.byKey(
            CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey,
          );
          expect(tester.getSemantics(applyBtn).flagsCollection.isButton, isTrue);
          expect(
            tester.getSemantics(dismissBtn).flagsCollection.isButton,
            isTrue,
          );
          await tester.tap(applyBtn);
          await tester.pumpAndSettle();
          final jumpBtn = find.byKey(
            CrossDeviceProjectHandoffPanel.jumpToRelinkButtonKey,
          );
          expect(jumpBtn, findsOneWidget);
          expect(tester.getSemantics(jumpBtn).flagsCollection.isButton, isTrue);

          handle.dispose();
        },
      );

      testWidgets(
        'T3: 6 permanentHonestyLocks, zero-clock summary idempotence, onSummaryCopied & timer-free multi-route reset',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 1400);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          expect(
            CrossDeviceProjectHandoffPanel.permanentHonestyLocks,
            equals(const <String>[
              'directRtcAvailable=false',
              'verifiedOnCloudLinuxOnly=true',
              'sixPlatformVerified=false',
              'previewExportConsistent=false',
              'i023Closed=false',
              'physicalDeviceVerified=false',
            ]),
          );

          final schedule = ComputeSessionScheduleSnapshot.fromJobs(
            sessionId: 'sess-x34',
            localRole: ComputeSessionRole.coordinator,
            connectedPeerCount: 2,
            jobs: const [],
          );
          final s1 =
              CrossDeviceProjectHandoffPanel.buildDeterministicHandoffSummary(
                activeStep: CrossDeviceHandoffStep.compute,
                schedule: schedule,
                offlineMediaCount: 1,
                offlineCaptionCount: 0,
                missingFontCount: 1,
                hasArchivePort: true,
                hasPendingUnpacked: false,
              );
          final s2 =
              CrossDeviceProjectHandoffPanel.buildDeterministicHandoffSummary(
                activeStep: CrossDeviceHandoffStep.compute,
                schedule: schedule,
                offlineMediaCount: 1,
                offlineCaptionCount: 0,
                missingFontCount: 1,
                hasArchivePort: true,
                hasPendingUnpacked: false,
              );
          expect(s1, equals(s2));
          for (final lock
              in CrossDeviceProjectHandoffPanel.permanentHonestyLocks) {
            expect(s1, contains(lock));
          }

          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
                SystemChannels.platform,
                (call) async => null,
              );
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null);
          });

          var copyCallbacks = 0;
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final port = _UnpackArchivePort(
            unpackedJson: session.toProjectJson(),
          );

          await tester.pumpWidget(
            _wrap(
              CrossDeviceProjectHandoffPanel(
                session: session,
                computeSchedule: schedule,
                archivePort: port,
                defaultArchivePath: '/tmp/a.studioarchive',
                defaultUnpackDirectory: '/tmp/out',
                onSummaryCopied: () => copyCallbacks++,
                initialStep: CrossDeviceHandoffStep.archive,
              ),
              size: const Size(390, 844),
            ),
          );
          await tester.pumpAndSettle();

          // Copy -> callback fires & copiedBadgeKey appears
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(copyCallbacks, 1);
          expect(
            find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
            findsOneWidget,
          );

          // Unpack + dismiss resets copiedBadgeKey without Timer
          await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
            findsNothing,
          );

          // Re-copy -> unpack + apply resets copiedBadgeKey without Timer
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(copyCallbacks, 2);
          await tester.ensureVisible(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CrossDeviceProjectHandoffPanel.copiedBadgeKey),
            findsNothing,
          );
        },
      );

      testWidgets(
        'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs, >=48x48dp touch targets',
        (tester) async {
          final session = DesktopWorkbenchSession()
            ..putMedia(
              _sampleMedia(
                id: 'm1',
                name: 'clip.mp4',
                uri: '/missing/clip.mp4',
                offline: true,
              ),
            );
          addTearDown(session.dispose);

          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            await tester.pumpWidget(
              _wrap(
                CrossDeviceProjectHandoffPanel(
                  session: session,
                  archivePort: _UnpackArchivePort(),
                  onRefreshComputeSchedule: () {},
                  initialStep: CrossDeviceHandoffStep.compute,
                ),
                size: size,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byType(AlertDialog), findsNothing);
            expect(find.byType(Dialog), findsNothing);
            expect(find.byType(SimpleDialog), findsNothing);

            for (final key in <Key>[
              CrossDeviceProjectHandoffPanel.copySummaryKey,
              CrossDeviceProjectHandoffPanel.refreshKey,
              if (size.width < 960) ...[
                CrossDeviceProjectHandoffPanel.quickJumpKey,
                for (final step in CrossDeviceHandoffStep.values)
                  CrossDeviceProjectHandoffPanel.stepTabKey(step),
              ],
            ]) {
              final s = tester.getSize(find.byKey(key));
              expect(
                s.width,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: '$key width at $size',
              );
              expect(
                s.height,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: '$key height at $size',
              );
            }
          }
        },
      );

      test(
        'T5: static Web-safe, zero new imports, redlines, Clip.antiAlias & 6 permanentHonestyLocks guard',
        () {
          final src = File(
            'lib/cross_device_project_handoff_panel.dart',
          ).readAsStringSync();

          final importLines = src
              .split('\n')
              .where((line) => line.trimLeft().startsWith('import '))
              .toList();
          expect(importLines.length, equals(10));

          for (final forbidden in const <String>[
            'dart:io',
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'package:flutter/material.dart',
            'package:studio_sdk/studio_sdk.dart',
            'Color(0x',
            'DateTime.now',
            'Timer.',
            'showDialog',
            'AlertDialog',
            'SimpleDialog',
            'showModalBottomSheet',
          ]) {
            expect(src.contains(forbidden), isFalse, reason: forbidden);
          }

          expect(src, contains('Clip.antiAlias'));
          expect(src, contains('MergeSemantics'));
          expect(src, contains('liveRegion: true'));
          expect(src, contains('permanentHonestyLocks'));
          expect(src, contains('verifiedOnCloudLinuxOnly=true'));
        },
      );
    },
  );
}
