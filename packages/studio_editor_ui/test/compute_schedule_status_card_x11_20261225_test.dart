import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

ComputeSessionScheduleSnapshot _sampleSnapshot({
  ComputeSessionRole role = ComputeSessionRole.coordinator,
  int connectedPeerCount = 2,
  int availableRemoteWorkerCount = 2,
}) {
  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: 'sess-x11',
    localRole: role,
    connectedPeerCount: connectedPeerCount,
    availableRemoteWorkerCount: availableRemoteWorkerCount,
    jobs: const [],
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('Slice X11: ComputeScheduleStatusCard desktop/mobile ergonomics', () {
    testWidgets(
      'T1: manual refresh reachable in healthy normal state and unique under alert state',
      (WidgetTester tester) async {
        var refreshes = 0;
        await tester.pumpWidget(
          _wrap(
            ComputeScheduleStatusCard(
              snapshot: _sampleSnapshot(),
              onManualRefresh: () => refreshes++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final refreshFinder = find.byKey(
          const Key('compute-live-refresh-button'),
        );
        expect(refreshFinder, findsOneWidget);
        expect(find.byKey(const Key('compute-live-alert-banner')), findsNothing);

        await tester.tap(refreshFinder);
        await tester.pumpAndSettle();
        expect(refreshes, 1);

        var cleared = 0;
        await tester.pumpWidget(
          _wrap(
            ComputeScheduleStatusCard(
              snapshot: _sampleSnapshot(),
              liveDiagnostics: const ComputeLiveDiagnosticsState(
                lastErrorCode: 'UNAUTHORIZED_PEER',
                lastErrorMessage: 'invalid signature',
                rejectedEventCount: 3,
              ),
              onClearLiveError: () => cleared++,
              onManualRefresh: () => refreshes++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('compute-live-alert-banner')), findsOneWidget);
        expect(refreshFinder, findsOneWidget);
        final clearFinder = find.byKey(
          const Key('compute-live-clear-error-button'),
        );
        expect(clearFinder, findsOneWidget);
        await tester.tap(clearFinder);
        await tester.pumpAndSettle();
        expect(cleared, 1);
      },
    );

    testWidgets(
      'T2: deterministic summary text, one-click clipboard copy, inline badge, zero dialogs',
      (WidgetTester tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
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

        final snap = _sampleSnapshot();
        final expected1 = ComputeScheduleStatusCard.buildDeterministicSummaryText(snap);
        final expected2 = ComputeScheduleStatusCard.buildDeterministicSummaryText(snap);
        expect(expected1, equals(expected2));
        expect(expected1, contains('sess-x11'));
        expect(expected1, contains('directRtcAvailable: false'));

        await tester.pumpWidget(
          _wrap(
            ComputeScheduleStatusCard(
              snapshot: snap,
              onManualRefresh: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('compute-schedule-copied-badge')),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const Key('compute-schedule-copy-summary-button')),
        );
        await tester.pumpAndSettle();

        expect(copied, equals(expected1));
        expect(
          find.byKey(const Key('compute-schedule-copied-badge')),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T3: permanent directRtcAvailable==false honesty lock & all 8 legacy keys preserved',
      (WidgetTester tester) async {
        final fallbackSnap = _sampleSnapshot(
          role: ComputeSessionRole.standalone,
          connectedPeerCount: 0,
          availableRemoteWorkerCount: 0,
        );

        await tester.pumpWidget(
          _wrap(
            ComputeScheduleStatusCard(
              snapshot: fallbackSnap,
              liveDiagnostics: const ComputeLiveDiagnosticsState(
                lastErrorCode: 'STALE_EVENT',
                rejectedEventCount: 1,
              ),
              onClearLiveError: () {},
              onManualRefresh: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final keyName in const [
          'compute-schedule-status-card',
          'compute-schedule-execution-mode',
          'compute-schedule-job-counts',
          'compute-schedule-fallback-reason',
          'compute-live-alert-banner',
          'compute-live-clear-error-button',
          'compute-live-refresh-button',
          'compute-schedule-rtc-policy',
        ]) {
          expect(find.byKey(Key(keyName)), findsOneWidget, reason: 'Missing $keyName');
        }
        expect(find.textContaining('directRtcAvailable: false'), findsOneWidget);
        expect(find.textContaining('重试直连'), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final snap = _sampleSnapshot();
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrap(
              ComputeScheduleStatusCard(
                snapshot: snap,
                liveDiagnostics: const ComputeLiveDiagnosticsState(
                  lastErrorCode: 'REJECTED_EVENT',
                  rejectedEventCount: 2,
                ),
                onClearLiveError: () {},
                onManualRefresh: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final keyName in const [
            'compute-live-clear-error-button',
            'compute-live-refresh-button',
            'compute-schedule-copy-summary-button',
          ]) {
            final sz = tester.getSize(find.byKey(Key(keyName)));
            expect(sz.width, greaterThanOrEqualTo(48), reason: '$keyName width at $size');
            expect(sz.height, greaterThanOrEqualTo(48), reason: '$keyName height at $size');
          }
          expect(tester.takeException(), isNull);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test('T5: static Web-safe and cross-device redline guard', () {
      final src = File('lib/compute_schedule_status_card.dart').readAsStringSync();
      for (final forbidden in const [
        "import 'dart:io'",
        "import 'dart:ffi'",
        "import 'dart:isolate'",
        "import 'dart:html'",
        'package:flutter/material.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'Timer.',
        'DateTime.now',
        'syncLock',
      ]) {
        expect(src.contains(forbidden), isFalse, reason: 'Found forbidden $forbidden');
      }
    });
  });
}
