import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';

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

Future<ComputeSessionFleetChaosReport> _buildChaosReport() {
  return ComputeSessionFleetChaosScenarioRunner.run(
    ComputeSessionFleetChaosScenario(
      scenarioId: 'b42-dock-drill',
      sessionId: 'sess-b42-dock',
      peerIds: const ['node-alpha', 'node-beta'],
      steps: [
        ComputeSessionFleetChaosStep.publishDiagnostics(
          peerId: 'node-alpha',
          atMs: 1766123200000,
        ),
        ComputeSessionFleetChaosStep.runControlCycle(
          peerId: 'node-beta',
          atMs: 1766123201000,
        ),
      ],
    ),
  );
}

void main() {
  group('XD10 Batch 42: fromSessionTelemetry fleet projection & dock wiring', () {
    test(
      'T1: fromSessionTelemetry projects fleetSummary & chaosReport, returns null on empty telemetry, and preserves supportedStripCount == 11',
      () async {
        expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, equals(11));

        final empty = CrossDeviceDiagnosticsData.fromSessionTelemetry(
          sessionId: 'sess-empty',
          localRole: ComputeSessionRole.standalone,
          peers: const <ComputePeerCapabilityProfile>[],
          telemetry: const ComputeSessionTelemetryInputs(),
        );
        expect(empty, isNull);

        final chaosReport = await _buildChaosReport();
        final fleetSummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
              sessionId: 'sess-b42-t1',
              peers: const <ComputePeerDiagnosticsSummary>[],
              acceptedEnvelopeCount: 0,
              rejectedEnvelopeCount: 0,
              receiverClosed: false,
              nowMs: 1766123202000,
            );

        final projected = CrossDeviceDiagnosticsData.fromSessionTelemetry(
          sessionId: 'sess-b42-t1',
          localRole: ComputeSessionRole.coordinator,
          peers: const <ComputePeerCapabilityProfile>[],
          telemetry: ComputeSessionTelemetryInputs(
            fleetSummary: fleetSummary,
            chaosReport: chaosReport,
          ),
        );

        expect(projected, isNotNull);
        expect(projected!.hasAnyArtifact, isTrue);
        expect(projected.fleetSummary, same(fleetSummary));
        expect(projected.chaosReport, same(chaosReport));
      },
    );

    testWidgets(
      'T4: dock renders projected fleet/chaos artifacts at 390x844 and 1280x800 with zero overflow and zero Dialog',
      (tester) async {
        final chaosReport = (await tester.runAsync(_buildChaosReport))!;
        final bundle = ComputeSessionShellTelemetryFactory.buildForHost(
          hostKind: ComputeShellHostKind.webShell,
          pairedPeerIds: const <String>['node-alpha', 'node-beta'],
          chaosReport: chaosReport,
        );
        final projected = CrossDeviceDiagnosticsData.fromSessionTelemetry(
          sessionId: 'sess-b42-t4',
          localRole: ComputeSessionRole.coordinator,
          peers: const <ComputePeerCapabilityProfile>[],
          telemetry: bundle.telemetry,
        );
        expect(projected, isNotNull);

        for (final size in const <Size>[Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-b42-t4',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 2,
                data: projected,
                initiallyExpanded: true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
            findsOneWidget,
          );
        }
      },
    );
  });
}
