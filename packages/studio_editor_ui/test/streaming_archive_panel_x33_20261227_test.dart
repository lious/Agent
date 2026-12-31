import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

final class _ControllableArchivePort implements WorkbenchArchivePort {
  _ControllableArchivePort({
    this.packOutcome,
    this.completer,
  });

  final WorkbenchArchiveUiOutcome? packOutcome;
  final Completer<WorkbenchArchiveUiOutcome>? completer;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) async {
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'writing',
        entriesCompleted: 1,
        entriesTotal: 2,
      ),
    );
    if (completer != null) {
      return completer!.future;
    }
    return packOutcome ??
        WorkbenchArchiveUiOutcome(
          ok: true,
          outputPath: destinationPath.isEmpty
              ? '/tmp/x33.zip'
              : destinationPath,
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
    if (completer != null) {
      return completer!.future;
    }
    return WorkbenchArchiveUiOutcome(
          ok: true,
          outputPath: destinationDirectory.isEmpty
              ? '/tmp/x33_out'
              : destinationDirectory,
        );
  }
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('Slice X33: StreamingArchivePanel dark workbench & a11y polish', () {
    testWidgets(
      'T1: preserves all 20 Keys via static public constants, Material(Clip.antiAlias), and statusBadge liveRegion',
      (tester) async {
        final handle = tester.ensureSemantics();

        expect(
          StreamingArchivePanel.panelKey,
          const Key('streaming-archive-panel'),
        );
        expect(
          StreamingArchivePanel.toggleKey,
          const Key('streaming-archive-toggle'),
        );
        expect(
          StreamingArchivePanel.statusBadgeKey,
          const Key('streaming-archive-status-badge'),
        );
        expect(
          StreamingArchivePanel.unavailableKey,
          const Key('streaming-archive-unavailable'),
        );
        expect(
          StreamingArchivePanel.modeKey(WorkbenchArchiveUiMode.originals),
          const Key('streaming-archive-mode-originals'),
        );
        expect(
          StreamingArchivePanel.modeHintKey,
          const Key('streaming-archive-mode-hint'),
        );
        expect(
          StreamingArchivePanel.pathFieldKey,
          const Key('streaming-archive-path-field'),
        );
        expect(
          StreamingArchivePanel.unpackDirFieldKey,
          const Key('streaming-archive-unpack-dir-field'),
        );
        expect(
          StreamingArchivePanel.offlineWarningKey,
          const Key('streaming-archive-offline-warning'),
        );
        expect(
          StreamingArchivePanel.packButtonKey,
          const Key('streaming-archive-pack'),
        );
        expect(
          StreamingArchivePanel.unpackButtonKey,
          const Key('streaming-archive-unpack'),
        );
        expect(
          StreamingArchivePanel.copySummaryButtonKey,
          const Key('streaming-archive-copy-summary'),
        );
        expect(
          StreamingArchivePanel.cancelButtonKey,
          const Key('streaming-archive-cancel'),
        );
        expect(
          StreamingArchivePanel.copiedBadgeKey,
          const Key('streaming-archive-copied-badge'),
        );
        expect(
          StreamingArchivePanel.progressKey,
          const Key('streaming-archive-progress'),
        );
        expect(
          StreamingArchivePanel.progressTextKey,
          const Key('streaming-archive-progress-text'),
        );
        expect(
          StreamingArchivePanel.cancelledKey,
          const Key('streaming-archive-cancelled'),
        );
        expect(
          StreamingArchivePanel.errorKey,
          const Key('streaming-archive-error'),
        );
        expect(
          StreamingArchivePanel.resultKey,
          const Key('streaming-archive-result'),
        );
        expect(
          StreamingArchivePanel.missingListKey,
          const Key('streaming-archive-missing-list'),
        );
        expect(
          StreamingArchivePanel.missingItemKey('clip.mov'),
          const Key('streaming-archive-missing-clip.mov'),
        );

        final session = DesktopWorkbenchSession();
        await tester.pumpWidget(
          _host(StreamingArchivePanel(session: session)),
        );

        final panelMaterial = tester.widget<Material>(
          find.byKey(StreamingArchivePanel.panelKey),
        );
        expect(panelMaterial.clipBehavior, Clip.antiAlias);

        final statusBadgeSemantics = tester.getSemantics(
          find.byKey(StreamingArchivePanel.statusBadgeKey),
        );
        expect(statusBadgeSemantics.flagsCollection.isLiveRegion, isTrue);

        // Expand with port == null to check unavailable state card.
        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();
        expect(find.byKey(StreamingArchivePanel.unavailableKey), findsOneWidget);
        final statusAfterUnavailable = tester.getSemantics(
          find.byKey(StreamingArchivePanel.statusBadgeKey),
        );
        expect(statusAfterUnavailable.flagsCollection.isLiveRegion, isTrue);
        handle.dispose();
      },
    );

    testWidgets(
      'T2: toggle, mode chips, and 4 actions expose MergeSemantics + button/enabled/selected; status cards expose liveRegion',
      (tester) async {
        final handle = tester.ensureSemantics();

        final session = DesktopWorkbenchSession();
        final completer = Completer<WorkbenchArchiveUiOutcome>();
        final port = _ControllableArchivePort(completer: completer);

        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: port,
              defaultArchivePath: '/tmp/x33.zip',
              defaultUnpackDirectory: '/tmp/x33_out',
            ),
          ),
        );

        final toggleBefore = tester.getSemantics(
          find.byKey(StreamingArchivePanel.toggleKey),
        );
        expect(toggleBefore.flagsCollection.isButton, isTrue);
        expect(toggleBefore.flagsCollection.isSelected, Tristate.isFalse);

        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();

        final toggleAfter = tester.getSemantics(
          find.byKey(StreamingArchivePanel.toggleKey),
        );
        expect(toggleAfter.flagsCollection.isButton, isTrue);
        expect(toggleAfter.flagsCollection.isSelected, Tristate.isTrue);

        final origSem = tester.getSemantics(
          find.byKey(
            StreamingArchivePanel.modeKey(WorkbenchArchiveUiMode.originals),
          ),
        );
        final proxySem = tester.getSemantics(
          find.byKey(
            StreamingArchivePanel.modeKey(WorkbenchArchiveUiMode.proxies),
          ),
        );
        expect(origSem.flagsCollection.isButton, isTrue);
        expect(origSem.flagsCollection.isSelected, Tristate.isTrue);
        expect(proxySem.flagsCollection.isButton, isTrue);
        expect(proxySem.flagsCollection.isSelected, Tristate.isFalse);

        final packIdle = tester.getSemantics(
          find.byKey(StreamingArchivePanel.packButtonKey),
        );
        expect(packIdle.flagsCollection.isButton, isTrue);
        expect(packIdle.flagsCollection.isEnabled, Tristate.isTrue);

        // Start pack -> running state: pack disabled, cancel enabled.
        await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
        await tester.pump();

        final packRunning = tester.getSemantics(
          find.byKey(StreamingArchivePanel.packButtonKey),
        );
        expect(packRunning.flagsCollection.isEnabled, Tristate.isFalse);

        final cancelRunning = tester.getSemantics(
          find.byKey(StreamingArchivePanel.cancelButtonKey),
        );
        expect(cancelRunning.flagsCollection.isButton, isTrue);
        expect(cancelRunning.flagsCollection.isEnabled, Tristate.isTrue);

        // Cancel -> cancelling -> cancelled card has liveRegion.
        await tester.tap(find.byKey(StreamingArchivePanel.cancelButtonKey));
        await tester.pump();
        final cancelDisabling = tester.getSemantics(
          find.byKey(StreamingArchivePanel.cancelButtonKey),
        );
        expect(cancelDisabling.flagsCollection.isEnabled, Tristate.isFalse);

        completer.complete(
          const WorkbenchArchiveUiOutcome(
            ok: false,
            errorCode: 'ARCHIVE_CANCELLED',
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester
              .getSemantics(find.byKey(StreamingArchivePanel.cancelledKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Failed outcome -> errorKey has liveRegion.
        final failPort = _ControllableArchivePort(
          packOutcome: const WorkbenchArchiveUiOutcome(
            ok: false,
            errorCode: 'ARCHIVE_CHECKSUM_MISMATCH',
          ),
        );
        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: failPort,
              defaultArchivePath: '/tmp/x33.zip',
            ),
          ),
        );
        await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
        await tester.pumpAndSettle();
        expect(
          tester
              .getSemantics(find.byKey(StreamingArchivePanel.errorKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Done outcome -> resultKey has liveRegion.
        final okPort = _ControllableArchivePort(
          packOutcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/x33_ok.zip',
          ),
        );
        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: okPort,
              defaultArchivePath: '/tmp/x33_ok.zip',
            ),
          ),
        );
        await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
        await tester.pumpAndSettle();
        expect(
          tester
              .getSemantics(find.byKey(StreamingArchivePanel.resultKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Copy summary -> copiedBadgeKey has liveRegion.
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => null,
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });
        await tester.tap(find.byKey(StreamingArchivePanel.copySummaryButtonKey));
        await tester.pumpAndSettle();
        expect(
          tester
              .getSemantics(find.byKey(StreamingArchivePanel.copiedBadgeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );
        handle.dispose();
      },
    );

    testWidgets(
      'T3: zero-clock summary with 6 permanentHonestyLocks, onSummaryCopied callback, and multi-route timer-free _copied reset',
      (tester) async {
        expect(
          StreamingArchivePanel.permanentHonestyLocks,
          equals(const [
            'partialArchiveReportedComplete=false',
            'cloudSyncClaimed=false',
            'directRtcAvailable=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final s1 = StreamingArchivePanel.buildDeterministicSummaryText(
          mode: WorkbenchArchiveUiMode.proxies,
          archivePath: '/tmp/p.zip',
          unpackDirectory: '/tmp/u',
          offlineCount: 0,
          phase: 'idle',
        );
        final s2 = StreamingArchivePanel.buildDeterministicSummaryText(
          mode: WorkbenchArchiveUiMode.proxies,
          archivePath: '/tmp/p.zip',
          unpackDirectory: '/tmp/u',
          offlineCount: 0,
          phase: 'idle',
        );
        expect(s1, equals(s2));
        for (final lock in StreamingArchivePanel.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedText = args['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        var copyCallbacks = 0;
        final sessionA = DesktopWorkbenchSession();
        final sessionB = DesktopWorkbenchSession();
        final portA = _ControllableArchivePort();
        final portB = _ControllableArchivePort();

        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: sessionA,
              port: portA,
              defaultArchivePath: '/tmp/p.zip',
              onSummaryCopied: () => copyCallbacks++,
            ),
          ),
        );

        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(StreamingArchivePanel.copySummaryButtonKey));
        await tester.pumpAndSettle();

        expect(copyCallbacks, 1);
        expect(copiedText, isNotNull);
        for (final lock in StreamingArchivePanel.permanentHonestyLocks) {
          expect(copiedText, contains(lock));
        }
        expect(find.byKey(StreamingArchivePanel.copiedBadgeKey), findsOneWidget);

        // Route 1: collapse + re-expand resets _copied.
        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();
        expect(find.byKey(StreamingArchivePanel.copiedBadgeKey), findsNothing);

        // Route 2: didUpdateWidget with new port resets _copied.
        await tester.tap(find.byKey(StreamingArchivePanel.copySummaryButtonKey));
        await tester.pumpAndSettle();
        expect(copyCallbacks, 2);
        expect(find.byKey(StreamingArchivePanel.copiedBadgeKey), findsOneWidget);

        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: sessionA,
              port: portB,
              defaultArchivePath: '/tmp/p.zip',
              onSummaryCopied: () => copyCallbacks++,
            ),
          ),
        );
        expect(find.byKey(StreamingArchivePanel.copiedBadgeKey), findsNothing);

        // Route 3: didUpdateWidget with new session resets _copied.
        await tester.tap(find.byKey(StreamingArchivePanel.copySummaryButtonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(StreamingArchivePanel.copiedBadgeKey), findsOneWidget);

        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: sessionB,
              port: portB,
              defaultArchivePath: '/tmp/p.zip',
              onSummaryCopied: () => copyCallbacks++,
            ),
          ),
        );
        expect(find.byKey(StreamingArchivePanel.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs, and >=48x48dp touch targets across 3 viewports',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final viewport in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          final port = _ControllableArchivePort(
            packOutcome: const WorkbenchArchiveUiOutcome(
              ok: true,
              outputPath: '/tmp/x33_long_path_viewport_check.zip',
              deduplicatedCount: 2,
              missingExternalRefs: ['ext_clip_01.mov', 'ext_audio_02.wav'],
            ),
          );
          await tester.pumpWidget(
            _host(
              StreamingArchivePanel(
                key: ValueKey(viewport),
                session: session,
                port: port,
                defaultArchivePath: '/tmp/x33_long_path_viewport_check.zip',
                defaultUnpackDirectory: '/tmp/x33_unpack',
              ),
            ),
          );

          await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
          await tester.pumpAndSettle();

          for (final key in [
            StreamingArchivePanel.toggleKey,
            StreamingArchivePanel.modeKey(WorkbenchArchiveUiMode.originals),
            StreamingArchivePanel.modeKey(WorkbenchArchiveUiMode.proxies),
            StreamingArchivePanel.modeKey(WorkbenchArchiveUiMode.linked),
            StreamingArchivePanel.packButtonKey,
            StreamingArchivePanel.unpackButtonKey,
            StreamingArchivePanel.copySummaryButtonKey,
          ]) {
            final size = tester.getSize(find.byKey(key));
            expect(
              size.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width >= 48dp at $viewport',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height >= 48dp at $viewport',
            );
          }

          await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
        }
      },
    );

    test(
      'T5: static Web-safe, zero-new-import, redline, Clip.antiAlias, and 6-lock guard',
      () {
        final source = File(
          'lib/streaming_archive_panel.dart',
        ).readAsStringSync();
        final nonComment = source
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        final imports = source
            .split('\n')
            .where((line) => line.startsWith('import '))
            .toList();
        expect(
          imports,
          equals(const [
            "import 'dart:async';",
            "import 'package:flutter/services.dart';",
            "import 'package:material_ui/material_ui.dart';",
            "import 'workbench_editing_bay_theme.dart';",
            "import 'package:studio_media_cache/studio_media_cache.dart';",
            "import 'workbench_session.dart';",
          ]),
        );

        for (final forbidden in const [
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog(',
          'AlertDialog(',
          'SimpleDialog(',
          'showModalBottomSheet(',
          'DateTime.now(',
          'Timer.',
        ]) {
          expect(
            nonComment.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found: $forbidden',
          );
        }

        expect(nonComment.contains('Clip.antiAlias'), isTrue);
        for (final lock in StreamingArchivePanel.permanentHonestyLocks) {
          expect(nonComment.contains(lock), isTrue);
        }
      },
    );
  });
}
