import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Widget _wrapHost(Widget child, {Size size = const Size(1280, 800)}) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
}

ComputeSessionScheduleSnapshot _snapshot({
  String sessionId = 'sess-x32',
  ComputeSessionRole role = ComputeSessionRole.standalone,
  int connectedPeers = 0,
  int? availableRemoteWorkers,
  List<ComputeScheduledJobView> jobs = const [],
  String? customFallbackReason,
}) {
  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: sessionId,
    localRole: role,
    connectedPeerCount: connectedPeers,
    availableRemoteWorkerCount: availableRemoteWorkers,
    jobs: jobs,
    customFallbackReason: customFallbackReason,
  );
}

void main() {
  group('Slice X32: ComputeScheduleStatusCard CapCut polish', () {
    testWidgets(
      'T1: preserves all legacy Keys & renders 5-state liveRegion statusBadgeKey',
      (WidgetTester tester) async {
        // State 5: 单机待命 (standalone)
        await tester.pumpWidget(
          _wrapHost(ComputeScheduleStatusCard(snapshot: _snapshot())),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(ComputeScheduleStatusCard.cardKey), findsOneWidget);
        expect(
          find.byKey(ComputeScheduleStatusCard.executionModeKey),
          findsOneWidget,
        );
        expect(
          find.byKey(ComputeScheduleStatusCard.statusBadgeKey),
          findsOneWidget,
        );
        expect(
          find.byKey(ComputeScheduleStatusCard.copySummaryButtonKey),
          findsOneWidget,
        );
        expect(
          find.byKey(ComputeScheduleStatusCard.rtcPolicyKey),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(ComputeScheduleStatusCard.statusBadgeKey),
            matching: find.text('调度状态：单机待命'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(find.byKey(ComputeScheduleStatusCard.statusBadgeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // State 4: 本机回退 (coordinator without remote workers)
        await tester.pumpWidget(
          _wrapHost(
            ComputeScheduleStatusCard(
              snapshot: _snapshot(
                role: ComputeSessionRole.coordinator,
                connectedPeers: 0,
                customFallbackReason: 'NO_REMOTE_WORKERS',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ComputeScheduleStatusCard.statusBadgeKey),
            matching: find.text('调度状态：本机回退'),
          ),
          findsOneWidget,
        );

        // State 3: 协同就绪
        await tester.pumpWidget(
          _wrapHost(
            ComputeScheduleStatusCard(
              snapshot: _snapshot(
                role: ComputeSessionRole.coordinator,
                connectedPeers: 1,
                availableRemoteWorkers: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ComputeScheduleStatusCard.statusBadgeKey),
            matching: find.text('调度状态：协同就绪'),
          ),
          findsOneWidget,
        );

        // State 2: 跨端计算中
        await tester.pumpWidget(
          _wrapHost(
            ComputeScheduleStatusCard(
              snapshot: _snapshot(
                role: ComputeSessionRole.coordinator,
                connectedPeers: 1,
                availableRemoteWorkers: 1,
                jobs: const [
                  ComputeScheduledJobView(
                    jobId: 'job-1',
                    state: ComputeJobState.running,
                    assignedPeerId: 'peer-1',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ComputeScheduleStatusCard.statusBadgeKey),
            matching: find.text('调度状态：跨端计算中'),
          ),
          findsOneWidget,
        );

        // State 1: 实时告警
        await tester.pumpWidget(
          _wrapHost(
            ComputeScheduleStatusCard(
              snapshot: _snapshot(
                role: ComputeSessionRole.coordinator,
                connectedPeers: 1,
                availableRemoteWorkers: 1,
              ),
              liveDiagnostics: const ComputeLiveDiagnosticsState(
                lastErrorCode: 'PEER_OFFLINE',
                rejectedEventCount: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ComputeScheduleStatusCard.statusBadgeKey),
            matching: find.text('调度状态：实时告警'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: MergeSemantics + Semantics(button, enabled, selected) on all 3 buttons & liveRegion banners',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapHost(
              ComputeScheduleStatusCard(
                snapshot: _snapshot(),
                liveDiagnostics: const ComputeLiveDiagnosticsState(
                  lastErrorCode: 'ERR_CODE',
                  rejectedEventCount: 2,
                ),
                onManualRefresh: () {},
                onClearLiveError: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester
                .getSemantics(
                  find.byKey(ComputeScheduleStatusCard.executionModeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(ComputeScheduleStatusCard.alertBannerKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          final refreshFlags = tester
              .getSemantics(
                find.byKey(ComputeScheduleStatusCard.refreshButtonKey),
              )
              .flagsCollection;
          expect(refreshFlags.isButton, isTrue);
          expect(refreshFlags.isEnabled, Tristate.isTrue);

          final copyFlags = tester
              .getSemantics(
                find.byKey(ComputeScheduleStatusCard.copySummaryButtonKey),
              )
              .flagsCollection;
          expect(copyFlags.isButton, isTrue);
          expect(copyFlags.isSelected, Tristate.isFalse);

          final clearFlags = tester
              .getSemantics(
                find.byKey(ComputeScheduleStatusCard.clearErrorButtonKey),
              )
              .flagsCollection;
          expect(clearFlags.isButton, isTrue);
          expect(clearFlags.isEnabled, Tristate.isTrue);

          // Disabled clearErrorButton when no active alert (rejectedEventCount > 0 only)
          await tester.pumpWidget(
            _wrapHost(
              ComputeScheduleStatusCard(
                snapshot: _snapshot(),
                liveDiagnostics: const ComputeLiveDiagnosticsState(
                  rejectedEventCount: 2,
                ),
                onClearLiveError: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(ComputeScheduleStatusCard.clearErrorButtonKey),
                )
                .flagsCollection
                .isEnabled,
            Tristate.isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, 5 honesty locks, clipboard copy & 3-route timer-free reset',
      (WidgetTester tester) async {
        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                clipboardText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final snap = _snapshot(
          sessionId: 'sess-x32-det',
          role: ComputeSessionRole.coordinator,
          connectedPeers: 1,
          availableRemoteWorkers: 1,
        );
        final a = ComputeScheduleStatusCard.buildDeterministicSummaryText(snap);
        final b = ComputeScheduleStatusCard.buildDeterministicSummaryText(snap);
        expect(a, equals(b));
        for (final lock in ComputeScheduleStatusCard.permanentHonestyLocks) {
          expect(a, contains(lock));
        }

        int copyCallbacks = 0;
        int refreshes = 0;
        int clears = 0;
        const alertDiag = ComputeLiveDiagnosticsState(
          lastErrorCode: 'NET_DROP',
          rejectedEventCount: 1,
        );

        await tester.pumpWidget(
          _wrapHost(
            ComputeScheduleStatusCard(
              snapshot: snap,
              liveDiagnostics: alertDiag,
              onManualRefresh: () => refreshes++,
              onClearLiveError: () => clears++,
              onSummaryCopied: () => copyCallbacks++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Copy summary -> badge appears with liveRegion & selected=true
        await tester.tap(
          find.byKey(ComputeScheduleStatusCard.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(copyCallbacks, 1);
        expect(clipboardText, contains('verifiedOnCloudLinuxOnly=true'));
        expect(clipboardText, contains('previewExportConsistent=false'));
        expect(
          find.byKey(ComputeScheduleStatusCard.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(find.byKey(ComputeScheduleStatusCard.copiedBadgeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Route 1: manual refresh resets _copied
        await tester.tap(
          find.byKey(ComputeScheduleStatusCard.refreshButtonKey),
        );
        await tester.pumpAndSettle();
        expect(refreshes, 1);
        expect(
          find.byKey(ComputeScheduleStatusCard.copiedBadgeKey),
          findsNothing,
        );

        // Route 2: clear live error resets _copied
        await tester.tap(
          find.byKey(ComputeScheduleStatusCard.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ComputeScheduleStatusCard.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(ComputeScheduleStatusCard.clearErrorButtonKey),
        );
        await tester.pumpAndSettle();
        expect(clears, 1);
        expect(
          find.byKey(ComputeScheduleStatusCard.copiedBadgeKey),
          findsNothing,
        );

        // Route 3: didUpdateWidget snapshot/diagnostics change resets _copied
        await tester.tap(
          find.byKey(ComputeScheduleStatusCard.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ComputeScheduleStatusCard.copiedBadgeKey),
          findsOneWidget,
        );
        await tester.pumpWidget(
          _wrapHost(
            ComputeScheduleStatusCard(
              snapshot: _snapshot(sessionId: 'sess-x32-det-2'),
              liveDiagnostics: alertDiag,
              onManualRefresh: () => refreshes++,
              onClearLiveError: () => clears++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ComputeScheduleStatusCard.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapHost(
              ComputeScheduleStatusCard(
                snapshot: _snapshot(
                  role: ComputeSessionRole.coordinator,
                  customFallbackReason: 'NO_PEERS',
                ),
                liveDiagnostics: const ComputeLiveDiagnosticsState(
                  lastErrorCode: 'TIMEOUT',
                  rejectedEventCount: 1,
                ),
                onManualRefresh: () {},
                onClearLiveError: () {},
              ),
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            ComputeScheduleStatusCard.refreshButtonKey,
            ComputeScheduleStatusCard.copySummaryButtonKey,
            ComputeScheduleStatusCard.clearErrorButtonKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }
        }
      },
    );

    test('T5: static Web-safe, redline & 5 permanentHonestyLocks guard', () {
      expect(
        ComputeScheduleStatusCard.permanentHonestyLocks,
        containsAll(<String>[
          'directRtcAvailable=false',
          'verifiedOnCloudLinuxOnly=true',
          'sixPlatformVerified=false',
          'physicalPresentationVerified=false',
          'previewExportConsistent=false',
        ]),
      );

      final src = File('lib/compute_schedule_status_card.dart').readAsStringSync();
      final nonComment = src
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in <RegExp>[
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        RegExp(r'Color\(0x'),
        RegExp(r'showDialog'),
        RegExp(r'AlertDialog'),
        RegExp(r'SimpleDialog'),
        RegExp(r'\bDialog\b'),
        RegExp(r'showModalBottomSheet'),
        RegExp(r'DateTime\.now'),
        RegExp(r'Timer\.'),
      ]) {
        expect(
          forbidden.hasMatch(nonComment),
          isFalse,
          reason: 'Forbidden pattern matched: ${forbidden.pattern}',
        );
      }
    });
  });
}
