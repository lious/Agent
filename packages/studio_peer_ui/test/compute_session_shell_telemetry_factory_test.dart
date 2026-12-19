import 'dart:convert';

import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_regression_suite.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('XD10 Batch 42: ComputeSessionShellTelemetryFactory & Inputs', () {
    test(
      'T2: ComputeSessionDiagnosticsAdapter.project keeps byte-identical JSON and digest when fleet fields are omitted',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b42-t2',
          localRole: ComputeSessionRole.coordinator,
        );
        const baselineInputs = ComputeSessionTelemetryInputs(
          snapshotAtMs: 1766123000000,
        );
        const explicitNullFleetInputs = ComputeSessionTelemetryInputs(
          snapshotAtMs: 1766123000000,
          fleetSummary: null,
          fleetRemediationPlan: null,
          fleetExecutionReport: null,
          fleetCoordinatorSyncReport: null,
          controlLoopSnapshot: null,
          liveTransportBridge: null,
          auditTrail: null,
          wireMesh: null,
          chaosReport: null,
          chaosSuiteReport: null,
          chaosSuiteDiff: null,
        );

        final baseline = ComputeSessionDiagnosticsAdapter.project(
          coordinator: coordinator,
          telemetry: baselineInputs,
        );
        final explicitNull = ComputeSessionDiagnosticsAdapter.project(
          coordinator: coordinator,
          telemetry: explicitNullFleetInputs,
        );

        expect(
          jsonEncode(explicitNull.toJson()),
          equals(jsonEncode(baseline.toJson())),
        );
        expect(explicitNull.snapshotDigest, equals(baseline.snapshotDigest));
      },
    );

    test(
      'T3a: buildForHost returns honest standalone/empty telemetry when no peers or artifacts exist and never fabricates peers',
      () {
        final desktopBundle = ComputeSessionShellTelemetryFactory.buildForHost(
          hostKind: ComputeShellHostKind.desktopDemo,
          pairedPeerIds: const <String>[],
        );
        final webBundle = ComputeSessionShellTelemetryFactory.buildForHost(
          hostKind: ComputeShellHostKind.webShell,
          pairedPeerIds: const <String>[],
        );

        for (final bundle in [desktopBundle, webBundle]) {
          expect(bundle.hasPairedRemotePeers, isFalse);
          expect(bundle.pairedPeerIds, isEmpty);
          expect(bundle.hasAnyFleetArtifact, isFalse);
          expect(bundle.telemetry, isNull);
          expect(bundle.directRtcAvailable, isFalse);
          expect(bundle.sixPlatformVerified, isFalse);
          expect(bundle.previewExportConsistent, isFalse);
          expect(bundle.verifiedOnLinuxOnly, isTrue);
        }
      },
    );

    test(
      'T3b: buildForHost passes through real fleet/chaos/suite artifacts with honesty locks intact and fails closed on negative snapshotAtMs',
      () async {
        final scenario = ComputeSessionFleetChaosScenario(
          scenarioId: 'b42-t3-chaos',
          sessionId: 'sess-b42-t3',
          peerIds: const ['node-a', 'node-b'],
          steps: [
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 1766123100000,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-b',
              atMs: 1766123101000,
            ),
          ],
        );
        final chaosReport = await ComputeSessionFleetChaosScenarioRunner.run(
          scenario,
        );
        final suiteReport = await ComputeSessionFleetChaosRegressionSuite.run(
          ComputeSessionFleetChaosSuiteManifest(
            suiteId: 'b42-suite',
            scenarios: [scenario],
          ),
        );
        final summary = ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
          sessionId: 'sess-b42-t3',
          peers: const <ComputePeerDiagnosticsSummary>[],
          acceptedEnvelopeCount: 0,
          rejectedEnvelopeCount: 0,
          receiverClosed: false,
          nowMs: 1766123102000,
        );

        final bundle = ComputeSessionShellTelemetryFactory.buildForHost(
          hostKind: ComputeShellHostKind.desktopDemo,
          pairedPeerIds: const <String>['node-a', 'node-b'],
          fleetSummary: summary,
          chaosReport: chaosReport,
          chaosSuiteReport: suiteReport,
          snapshotAtMs: 1766123102000,
        );

        expect(bundle.hasPairedRemotePeers, isTrue);
        expect(bundle.pairedPeerIds, equals(const <String>['node-a', 'node-b']));
        expect(bundle.hasAnyFleetArtifact, isTrue);
        expect(bundle.telemetry, isNotNull);
        expect(bundle.telemetry!.fleetSummary, same(summary));
        expect(bundle.telemetry!.chaosReport, same(chaosReport));
        expect(bundle.telemetry!.chaosSuiteReport, same(suiteReport));
        expect(bundle.telemetry!.snapshotAtMs, equals(1766123102000));
        expect(bundle.directRtcAvailable, isFalse);
        expect(bundle.sixPlatformVerified, isFalse);
        expect(bundle.previewExportConsistent, isFalse);

        expect(
          () => ComputeSessionShellTelemetryFactory.buildForHost(
            hostKind: ComputeShellHostKind.webShell,
            pairedPeerIds: const <String>[],
            snapshotAtMs: -1,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
