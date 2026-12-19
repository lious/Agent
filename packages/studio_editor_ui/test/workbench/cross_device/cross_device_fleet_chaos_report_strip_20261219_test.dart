import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    ),
  );
}

Future<ComputeSessionFleetChaosReport> _runPassingScenario() {
  final scenario = ComputeSessionFleetChaosScenario(
    scenarioId: 'ui44-passing-drill',
    sessionId: 'sess-ui44-pass',
    peerIds: const ['node-alpha', 'node-beta'],
    steps: [
      ComputeSessionFleetChaosStep.setRouteHoldQueue(
        fromPeerId: 'node-alpha',
        toPeerId: 'node-beta',
        hold: true,
      ),
      ComputeSessionFleetChaosStep.publishDiagnostics(
        peerId: 'node-alpha',
        atMs: 1766120001000,
      ),
      ComputeSessionFleetChaosStep.publishDiagnostics(
        peerId: 'node-alpha',
        atMs: 1766120002000,
      ),
      ComputeSessionFleetChaosStep.flushHeldRoute(
        fromPeerId: 'node-alpha',
        toPeerId: 'node-beta',
        reverseOrder: true,
      ),
      ComputeSessionFleetChaosStep.runControlCycle(
        peerId: 'node-beta',
        atMs: 1766120003000,
      ),
    ],
  );
  return ComputeSessionFleetChaosScenarioRunner.run(scenario);
}

Future<ComputeSessionFleetChaosReport> _runFailingStepScenario() {
  final scenario = ComputeSessionFleetChaosScenario(
    scenarioId: 'ui44-failing-step-drill',
    sessionId: 'sess-ui44-fail',
    peerIds: const ['node-a', 'node-b', 'node-c'],
    steps: [
      ComputeSessionFleetChaosStep.publishDiagnostics(
        peerId: 'node-a',
        atMs: 1766120010000,
      ),
      ComputeSessionFleetChaosStep.detachPeer(peerId: 'node-c'),
      // Second detach on same peer deterministically yields succeeded=false, note='peer_not_attached'
      ComputeSessionFleetChaosStep.detachPeer(peerId: 'node-c'),
      ComputeSessionFleetChaosStep.runControlCycle(
        peerId: 'node-b',
        atMs: 1766120011000,
      ),
    ],
  );
  return ComputeSessionFleetChaosScenarioRunner.run(scenario);
}

void main() {
  group('UI Batch 44: ComputeSessionFleetChaosReport inline strip & dock', () {
    testWidgets(
      'T1: renders passing chaosReport inline with >=48dp toggle, reportDigest prefix, meshClosedAfterRun badge, peer summaries, step results, and zero Dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final report = (await tester.runAsync(_runPassingScenario))!;
        expect(report.meshClosedAfterRun, isTrue);
        expect(report.stepResults.every((s) => s.succeeded), isTrue);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              chaosReport: report,
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(find.textContaining('演练通过'), findsOneWidget);
        expect(find.textContaining('ui44-passing-drill'), findsOneWidget);
        expect(find.textContaining('网已回收'), findsOneWidget);
        expect(
          find.textContaining(report.reportDigest.substring(0, 12)),
          findsOneWidget,
        );

        final toggleFinder = find.byKey(
          CrossDeviceFleetDiagnosticsStrip.chaosReportToggleKey,
        );
        expect(toggleFinder, findsOneWidget);
        final toggleSize = tester.getSize(toggleFinder);
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(find.textContaining('node-alpha'), findsAtLeastNWidgets(1));
        expect(find.textContaining('node-beta'), findsAtLeastNWidgets(1));
        expect(
          find.textContaining(
            report.peerSummaries.first.auditTrailDigest.substring(0, 12),
          ),
          findsAtLeastNWidgets(1),
        );
        expect(find.textContaining('flushHeldRoute'), findsAtLeastNWidgets(1));
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T2: renders failing step badge, failed step note, peer audit digest prefix, and permanent honesty locks',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final report = (await tester.runAsync(_runFailingStepScenario))!;
        expect(report.stepResults.any((s) => !s.succeeded), isTrue);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              chaosReport: report,
              initiallyChaosReportExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('存在失败步进'), findsOneWidget);
        expect(find.textContaining('peer_not_attached'), findsOneWidget);
        expect(
          find.textContaining(
            report.peerSummaries.first.auditTrailDigest.substring(0, 12),
          ),
          findsAtLeastNWidgets(1),
        );
        expect(report.directRtcAvailable, isFalse);
        expect(report.sixPlatformVerified, isFalse);
        expect(report.previewExportConsistent, isFalse);
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsAtLeastNWidgets(1));
        expect(find.text('仅限云端 Linux 本机验证'), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Dock wires chaosReport standalone while keeping honest empty state, supportedStripCount == 11, and 3 honesty locks',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);

        await tester.pumpWidget(
          _wrap(
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-ui44-t3',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(),
            ),
          ),
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
          findsNothing,
        );

        final report = (await tester.runAsync(_runPassingScenario))!;

        await tester.pumpWidget(
          _wrap(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: report.sessionId,
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 2,
              initiallyExpanded: true,
              data: CrossDeviceDiagnosticsData(chaosReport: report),
            ),
          ),
        );

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsAtLeastNWidgets(1));
        expect(find.text('仅限云端 Linux 本机验证'), findsAtLeastNWidgets(1));
        expect(find.text('未完成六端真机验收'), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'T4: compact phone viewport (390x844) has zero overflow and >=48dp toggle target',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final report = (await tester.runAsync(_runFailingStepScenario))!;

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: null,
              chaosReport: report,
              initiallyChaosReportExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggleSize = tester.getSize(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportToggleKey),
        );
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
