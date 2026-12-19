import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

Map<String, Object?> _peerAdv({required String peerId}) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'deviceId': peerId,
  'directRtcAvailable': false,
  'hasAnyRealDeviceVerification': false,
  'platforms': const <Map<String, Object?>>[
    <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
    <String, Object?>{'lgplPolicyVerdict': 'lgplCpuFallback'},
  ],
};

ComputeSessionCoordinator _buildCoordinator(String sessionId, String peerId) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
  );
  coordinator.ingestPeerAdvertisement(
    _peerAdv(peerId: peerId),
    online: true,
    acceptsRemoteJobs: true,
    maxConcurrentJobs: 2,
  );
  return coordinator;
}

ComputeSessionTelemetryInputs _buildRealTelemetry({
  required String sessionId,
  required List<ComputePeerCapabilityProfile> peers,
  int snapshotAtMs = 10000,
}) {
  const request = ComputeWorkloadPartitionRequest(
    workloadId: 'wl-batch28-1',
    kind: ComputeWorkloadKind.proxyTranscode,
    totalDurationUs: 10000000,
    targetChunkDurationUs: 5000000,
  );
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    request: request,
    peers: peers,
  );
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  for (final chunk in plan.chunks) {
    assembler.recordChunkSuccess(
      jobId: chunk.jobId,
      startUs: chunk.startUs,
      endUs: chunk.endUs,
      artifactDigest: 'sha256:chunk-${chunk.chunkIndex}',
      producedByPeerId: chunk.decision.selectedPeerId,
      executedViaLocalFallback: chunk.decision.selectedPeerId == null,
    );
  }
  final assembly = assembler.buildReport();
  final firstJobId = plan.chunks.first.jobId;
  final peerId = peers.first.peerId;
  return ComputeSessionTelemetryInputs(
    activePartitionPlan: plan,
    activeAssemblyReport: assembly,
    peerHeartbeats: <ComputePeerHeartbeatSample>[
      ComputePeerHeartbeatSample(
        peerId: peerId,
        lastHeartbeatMs: snapshotAtMs - 500,
      ),
    ],
    activeLeases: <ComputeChunkLeaseSample>[
      ComputeChunkLeaseSample(
        jobId: firstJobId,
        assignedPeerId: peerId,
        leasedAtMs: snapshotAtMs - 1000,
      ),
    ],
    snapshotAtMs: snapshotAtMs,
  );
}

void main() {
  testWidgets(
    'T1: StudioDesktopShellApp forwards computeTelemetryEvents and DevicePairingPanel updates strips live and returns to empty state on null',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final coordinator = _buildCoordinator('sess-batch28-t1', 'peer-gpu-1');
      final telemetryStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(telemetryStream.close);

      await tester.pumpWidget(
        StudioDesktopShellApp(
          initialRoute: StudioDesktopRoute.workbench,
          computeCoordinator: coordinator,
          computeTelemetryEvents: telemetryStream.stream,
        ),
      );
      await tester.pumpAndSettle();

      final shellState = tester.state<StudioDesktopShellAppState>(
        find.byType(StudioDesktopShellApp),
      );
      expect(telemetryStream.hasListener, isTrue);
      expect(
        shellState.controllers.crossDeviceDiagnosticsNotifier.value,
        isNull,
      );

      final telemetry = _buildRealTelemetry(
        sessionId: coordinator.sessionId,
        peers: coordinator.peers,
      );
      telemetryStream.add(telemetry);
      await tester.pumpAndSettle();

      expect(
        shellState.controllers.crossDeviceDiagnosticsNotifier.value,
        isNotNull,
      );
      expect(
        shellState.controllers.crossDeviceDiagnosticsNotifier.value!
            .partitionPlan,
        isNotNull,
      );
      expect(
        shellState.controllers.crossDeviceDiagnosticsNotifier.value!
            .watchdogReport,
        isNotNull,
      );

      telemetryStream.add(null);
      await tester.pumpAndSettle();
      expect(
        shellState.controllers.crossDeviceDiagnosticsNotifier.value,
        isNull,
      );

      // Verify live UI rendering in DevicePairingPanel with honest empty state,
      // 3 non-dismissable locks, strip projection on stream push, and null reset.
      final panelStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(panelStream.close);
      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeTelemetryEvents: panelStream.stream,
      );
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: controllers.buildPanel(StudioFeatureEntry.devicePairing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.tap(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsOneWidget,
      );
      expect(find.text('直接 RTC 不可用（托管网络策略）'), findsWidgets);
      expect(find.text('仅限云端 Linux 本机验证'), findsWidgets);
      expect(find.text('未完成六端真机验收'), findsWidgets);

      panelStream.add(telemetry);
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsNothing,
      );
      expect(find.byType(CrossDeviceLeaseWatchdogStrip), findsOneWidget);
      expect(find.byType(CrossDeviceExecutionFinalizerStrip), findsOneWidget);

      panelStream.add(null);
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: stream addError fails closed with COMPUTE_TELEMETRY_STREAM_ERROR and preserves last valid diagnostics snapshots',
    (tester) async {
      final coordinator = _buildCoordinator('sess-batch28-t2', 'peer-gpu-2');
      final telemetryStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(telemetryStream.close);

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeTelemetryEvents: telemetryStream.stream,
      );
      addTearDown(controllers.dispose);

      final valid = _buildRealTelemetry(
        sessionId: coordinator.sessionId,
        peers: coordinator.peers,
      );
      telemetryStream.add(valid);
      await tester.pump();

      final lastCrossDevice = controllers.crossDeviceDiagnosticsNotifier.value;
      final lastCompute = controllers.computeDiagnosticsNotifier.value;
      expect(lastCrossDevice, isNotNull);
      expect(lastCrossDevice!.partitionPlan, isNotNull);
      expect(controllers.rejectedComputeEventCount, 0);

      telemetryStream.addError(StateError('telemetry-bus-drop'));
      await tester.pump();

      expect(controllers.rejectedComputeEventCount, 1);
      expect(
        controllers.lastComputeLiveError?.code,
        'COMPUTE_TELEMETRY_STREAM_ERROR',
      );
      expect(
        controllers.computeLiveDiagnosticsNotifier.value.lastErrorCode,
        'COMPUTE_TELEMETRY_STREAM_ERROR',
      );
      expect(
        controllers.computeLiveDiagnosticsNotifier.value.rejectedEventCount,
        1,
      );
      expect(
        controllers.crossDeviceDiagnosticsNotifier.value?.partitionPlan,
        isNotNull,
      );
      expect(
        controllers.crossDeviceDiagnosticsNotifier.value?.watchdogReport,
        isNotNull,
      );
      expect(
        controllers.computeDiagnosticsNotifier.value.domainReadiness.length,
        lastCompute.domainReadiness.length,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: invalid telemetry event fails closed preserving last valid snapshots and explicit crossDeviceDiagnostics still takes precedence',
    (tester) async {
      final coordinator = _buildCoordinator('sess-batch28-t3', 'peer-gpu-3');
      final telemetryStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(telemetryStream.close);

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeTelemetryEvents: telemetryStream.stream,
      );
      addTearDown(controllers.dispose);

      final valid = _buildRealTelemetry(
        sessionId: coordinator.sessionId,
        peers: coordinator.peers,
      );
      telemetryStream.add(valid);
      await tester.pump();

      final validCrossDevice = controllers.crossDeviceDiagnosticsNotifier.value;
      final validCompute = controllers.computeDiagnosticsNotifier.value;
      expect(validCrossDevice, isNotNull);

      telemetryStream.add(const ComputeSessionTelemetryInputs(snapshotAtMs: -1));
      await tester.pump();

      expect(
        controllers.lastComputeLiveError?.code,
        'COMPUTE_DIAGNOSTICS_PROJECTION_REJECTED',
      );
      expect(controllers.rejectedComputeEventCount, greaterThan(0));
      expect(
        controllers.crossDeviceDiagnosticsNotifier.value,
        same(validCrossDevice),
      );
      expect(
        controllers.computeDiagnosticsNotifier.value,
        same(validCompute),
      );

      // Explicit crossDeviceDiagnostics still wins over streamed telemetry.
      const explicit = CrossDeviceDiagnosticsData();
      final explicitStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(explicitStream.close);
      final explicitControllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        crossDeviceDiagnostics: explicit,
        computeTelemetryEvents: explicitStream.stream,
      );
      addTearDown(explicitControllers.dispose);

      explicitStream.add(valid);
      await tester.pump();

      expect(
        explicitControllers.crossDeviceDiagnosticsNotifier.value,
        same(explicit),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: dispose() cancels computeTelemetryEvents subscription and post-dispose events/errors are safe no-ops',
    (tester) async {
      final coordinator = _buildCoordinator('sess-batch28-t4', 'peer-gpu-4');
      final telemetryStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(telemetryStream.close);

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeTelemetryEvents: telemetryStream.stream,
      );
      expect(telemetryStream.hasListener, isTrue);

      controllers.dispose();
      await tester.pump();

      expect(telemetryStream.hasListener, isFalse);

      final valid = _buildRealTelemetry(
        sessionId: coordinator.sessionId,
        peers: coordinator.peers,
      );
      telemetryStream.add(valid);
      telemetryStream.addError(StateError('post-dispose-error'));
      await tester.pump();

      expect(tester.takeException(), isNull);

      // Also verify StudioDesktopShellApp unmount cancels subscription.
      final appStream =
          StreamController<ComputeSessionTelemetryInputs?>.broadcast();
      addTearDown(appStream.close);

      await tester.pumpWidget(
        StudioDesktopShellApp(
          initialRoute: StudioDesktopRoute.workbench,
          computeCoordinator: coordinator,
          computeTelemetryEvents: appStream.stream,
        ),
      );
      await tester.pumpAndSettle();
      expect(appStream.hasListener, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(appStream.hasListener, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
