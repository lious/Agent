import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_stream_bridge.dart';

Future<ComputeSessionFleetChaosReport> _buildChaosReport() {
  return ComputeSessionFleetChaosScenarioRunner.run(
    ComputeSessionFleetChaosScenario(
      scenarioId: 'b43-bridge-chaos',
      sessionId: 'sess-b43-bridge',
      peerIds: const ['node-a', 'node-b'],
      steps: [
        ComputeSessionFleetChaosStep.publishDiagnostics(
          peerId: 'node-a',
          atMs: 1766124000000,
        ),
        ComputeSessionFleetChaosStep.runControlCycle(
          peerId: 'node-b',
          atMs: 1766124001000,
        ),
      ],
    ),
  );
}

void main() {
  group('XD10 Batch 43: ComputeSessionShellTelemetryStreamBridge', () {
    test(
      'T1: passive startup stays empty for desktopDemo and webShell with hard-locked honesty invariants',
      () async {
        final desktopBridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.desktopDemo,
        );
        final webBridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.webShell,
        );
        addTearDown(() async {
          await desktopBridge.dispose();
          await webBridge.dispose();
        });

        for (final entry in [
          (desktopBridge, ComputeShellHostKind.desktopDemo),
          (webBridge, ComputeShellHostKind.webShell),
        ]) {
          final bridge = entry.$1;
          expect(bridge.hostKind, equals(entry.$2));
          expect(bridge.latestTelemetry, isNull);
          expect(bridge.currentBundle.telemetry, isNull);
          expect(bridge.currentBundle.hasPairedRemotePeers, isFalse);
          expect(bridge.currentBundle.hasAnyFleetArtifact, isFalse);
          expect(bridge.emittedCount, equals(0));
          expect(bridge.isDisposed, isFalse);
          expect(bridge.directRtcAvailable, isFalse);
          expect(bridge.sixPlatformVerified, isFalse);
          expect(bridge.previewExportConsistent, isFalse);
          expect(bridge.verifiedOnLinuxOnly, isTrue);
        }
      },
    );

    test(
      'T2: publishSnapshot emits real fleet/chaos telemetry and resetToStandalone emits honest null',
      () async {
        final bridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.webShell,
        );
        addTearDown(bridge.dispose);

        final received = <ComputeSessionTelemetryInputs?>[];
        final sub = bridge.events.listen(received.add);
        addTearDown(sub.cancel);

        final chaosReport = await _buildChaosReport();
        final fleetSummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
              sessionId: 'sess-b43-bridge',
              peers: const <ComputePeerDiagnosticsSummary>[],
              acceptedEnvelopeCount: 0,
              rejectedEnvelopeCount: 0,
              receiverClosed: false,
              nowMs: 1766124002000,
            );

        final published = bridge.publishSnapshot(
          pairedPeerIds: const <String>[' node-a ', '', 'node-b'],
          fleetSummary: fleetSummary,
          chaosReport: chaosReport,
          snapshotAtMs: 1766124002000,
        );
        await Future<void>.delayed(Duration.zero);

        expect(published.hasPairedRemotePeers, isTrue);
        expect(published.pairedPeerIds, equals(const <String>['node-a', 'node-b']));
        expect(published.hasAnyFleetArtifact, isTrue);
        expect(bridge.currentBundle, same(published));
        expect(bridge.latestTelemetry, isNotNull);
        expect(bridge.latestTelemetry!.fleetSummary, same(fleetSummary));
        expect(bridge.latestTelemetry!.chaosReport, same(chaosReport));
        expect(bridge.emittedCount, equals(1));
        expect(received, hasLength(1));
        expect(received.first, same(bridge.latestTelemetry));

        final resetBundle = bridge.resetToStandalone();
        await Future<void>.delayed(Duration.zero);

        expect(resetBundle.hasPairedRemotePeers, isFalse);
        expect(resetBundle.pairedPeerIds, isEmpty);
        expect(resetBundle.telemetry, isNull);
        expect(bridge.currentBundle, same(resetBundle));
        expect(bridge.latestTelemetry, isNull);
        expect(bridge.emittedCount, equals(2));
        expect(received, hasLength(2));
        expect(received.last, isNull);
      },
    );

    test(
      'T3: negative snapshotAtMs fails closed without mutating state and dispose is idempotent & fail-closed',
      () async {
        final bridge = ComputeSessionShellTelemetryStreamBridge(
          hostKind: ComputeShellHostKind.desktopDemo,
        );
        final initialBundle = bridge.currentBundle;

        expect(
          () => bridge.publishSnapshot(
            pairedPeerIds: const <String>['node-a'],
            snapshotAtMs: -1,
          ),
          throwsArgumentError,
        );
        expect(bridge.emittedCount, equals(0));
        expect(bridge.currentBundle, same(initialBundle));

        await bridge.dispose();
        expect(bridge.isDisposed, isTrue);
        // Idempotent second dispose call.
        await bridge.dispose();
        expect(bridge.isDisposed, isTrue);

        expect(
          () => bridge.publishSnapshot(pairedPeerIds: const <String>[]),
          throwsStateError,
        );
        expect(() => bridge.resetToStandalone(), throwsStateError);
      },
    );
  });
}
