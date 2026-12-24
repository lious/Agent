import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_stream_bridge.dart';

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
      scenarioId: 'b43-shell-wiring-drill',
      sessionId: 'sess-b43-shell',
      peerIds: const ['node-alpha', 'node-beta'],
      steps: [
        ComputeSessionFleetChaosStep.publishDiagnostics(
          peerId: 'node-alpha',
          atMs: 1766124100000,
        ),
        ComputeSessionFleetChaosStep.runControlCycle(
          peerId: 'node-beta',
          atMs: 1766124101000,
        ),
      ],
    ),
  );
}

void _expectAllHonestyLocksPresent() {
  for (final lock in CrossDeviceDispatchDiagnosticsDock.honestyLocks) {
    expect(find.textContaining(lock), findsAtLeastNWidgets(1));
  }
}

void main() {
  group('XD10 Batch 43: Shell telemetry stream bridge end-to-end wiring', () {
    testWidgets(
      'T4: ShellPanelControllers + Dock reactively update from standalone empty to fleet/chaos and back to standalone',
      (tester) async {
        final bridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.webShell,
        );
        final controllers = ShellPanelControllers(
          computeTelemetry: bridge.latestTelemetry,
          computeTelemetryEvents: bridge.events,
        );
        addTearDown(() async {
          controllers.dispose();
          await bridge.dispose();
        });

        await tester.pumpWidget(
          _wrap(
            ValueListenableBuilder<CrossDeviceDiagnosticsData?>(
              valueListenable: controllers.crossDeviceDiagnosticsNotifier,
              builder: (context, data, _) {
                return CrossDeviceDispatchDiagnosticsDock(
                  sessionId: 'sess-b43-shell',
                  localRole: ComputeSessionRole.coordinator,
                  connectedPeerCount: bridge.currentBundle.pairedPeerIds.length,
                  data: data,
                  initiallyExpanded: true,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(controllers.crossDeviceDiagnosticsNotifier.value, isNull);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        _expectAllHonestyLocksPresent();
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
          findsNothing,
        );

        final chaosReport = (await tester.runAsync(_buildChaosReport))!;
        final fleetSummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
              sessionId: 'sess-b43-shell',
              peers: const <ComputePeerDiagnosticsSummary>[],
              acceptedEnvelopeCount: 0,
              rejectedEnvelopeCount: 0,
              receiverClosed: false,
              nowMs: 1766124102000,
            );

        bridge.publishSnapshot(
          pairedPeerIds: const <String>['node-alpha', 'node-beta'],
          fleetSummary: fleetSummary,
          chaosReport: chaosReport,
          snapshotAtMs: 1766124102000,
        );
        await tester.pumpAndSettle();

        expect(controllers.crossDeviceDiagnosticsNotifier.value, isNotNull);
        expect(
          controllers.crossDeviceDiagnosticsNotifier.value!.chaosReport,
          same(chaosReport),
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsNothing,
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
          findsOneWidget,
        );
        _expectAllHonestyLocksPresent();

        bridge.resetToStandalone();
        await tester.pumpAndSettle();

        expect(controllers.crossDeviceDiagnosticsNotifier.value, isNull);
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
          findsNothing,
        );
        _expectAllHonestyLocksPresent();
      },
    );

    testWidgets(
      'T5: reactive stream updates render cleanly at 390x844 and 1280x800 with zero overflow and zero Dialog',
      (tester) async {
        final chaosReport = (await tester.runAsync(_buildChaosReport))!;

        for (final size in const <Size>[Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final bridge = ComputeSessionShellTelemetryStreamBridge(
            hostKind: ComputeShellHostKind.desktopDemo,
          );
          final controllers = ShellPanelControllers(
            computeTelemetry: bridge.latestTelemetry,
            computeTelemetryEvents: bridge.events,
          );
          addTearDown(() async {
            controllers.dispose();
            await bridge.dispose();
          });

          await tester.pumpWidget(
            _wrap(
              ValueListenableBuilder<CrossDeviceDiagnosticsData?>(
                valueListenable: controllers.crossDeviceDiagnosticsNotifier,
                builder: (context, data, _) {
                  return CrossDeviceDispatchDiagnosticsDock(
                    sessionId: 'sess-b43-layout',
                    localRole: ComputeSessionRole.coordinator,
                    connectedPeerCount: bridge.currentBundle.pairedPeerIds.length,
                    data: data,
                    initiallyExpanded: true,
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          bridge.publishSnapshot(
            pairedPeerIds: const <String>['node-alpha', 'node-beta'],
            chaosReport: chaosReport,
            snapshotAtMs: 1766124103000,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.chaosReportSectionKey),
            findsOneWidget,
          );

          bridge.resetToStandalone();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );
  });
}
