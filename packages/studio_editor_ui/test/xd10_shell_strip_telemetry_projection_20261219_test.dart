import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_editor_ui/cross_device_multi_workload_scheduler_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_drain_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_editor_ui/cross_device_session_audit_bundle_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_checkpoint_resume_strip.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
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

({
  ComputeWorkloadPartitionPlan plan,
  ComputeWorkloadAssemblyReport assembly,
  ComputeWorkloadFinalizationReceipt receipt,
}) _buildRealWorkloadArtifacts({
  required String sessionId,
  required List<ComputePeerCapabilityProfile> peers,
}) {
  const request = ComputeWorkloadPartitionRequest(
    workloadId: 'wl-batch27-1',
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
  final receipt = ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: plan,
    assemblyReport: assembly,
  );
  return (plan: plan, assembly: assembly, receipt: receipt);
}

void main() {
  testWidgets(
    'T1: null computeTelemetry keeps crossDeviceDiagnosticsNotifier null and shows honest empty state & 3 locks',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      expect(controllers.crossDeviceDiagnosticsNotifier.value, isNull);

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
      expect(find.byType(CrossDeviceLeaseWatchdogStrip), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: updateComputeTelemetry projects real partition/assembly/watchdog/quarantine strips without manual crossDeviceDiagnostics',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-b27-t2',
        localRole: ComputeSessionRole.coordinator,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-linux-a'),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );
      final artifacts = _buildRealWorkloadArtifacts(
        sessionId: 'sess-b27-t2',
        peers: coordinator.peers,
      );

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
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

      final firstJobId = artifacts.plan.chunks.first.jobId;
      controllers.updateComputeTelemetry(
        ComputeSessionTelemetryInputs(
          activePartitionPlan: artifacts.plan,
          activeAssemblyReport: artifacts.assembly,
          peerHeartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(
              peerId: 'peer-linux-a',
              lastHeartbeatMs: 9500,
            ),
          ],
          activeLeases: <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: firstJobId,
              assignedPeerId: 'peer-linux-a',
              leasedAtMs: 9000,
            ),
          ],
          snapshotAtMs: 10000,
        ),
      );
      await tester.pumpAndSettle();

      expect(controllers.crossDeviceDiagnosticsNotifier.value, isNotNull);
      expect(
        find.byKey(CrossDeviceDispatchDiagnosticsDock.emptyStateKey),
        findsNothing,
      );
      expect(
        find.byType(CrossDeviceChunkRetryOrchestratorStrip),
        findsOneWidget,
      );
      expect(
        find.byType(CrossDeviceWorkloadCheckpointResumeStrip),
        findsOneWidget,
      );
      expect(find.byType(CrossDeviceExecutionFinalizerStrip), findsOneWidget);
      expect(find.byType(CrossDevicePeerDrainStrip), findsOneWidget);
      expect(find.byType(CrossDeviceLeaseWatchdogStrip), findsOneWidget);
      expect(find.byType(CrossDevicePeerQuarantineStrip), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: prioritizedWorkloads + finalizationReceipts + baselineAuditBundle auto-project scheduler, audit bundle & handoff comparator strips',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-b27-t3',
        localRole: ComputeSessionRole.coordinator,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-linux-b'),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );
      final artifacts = _buildRealWorkloadArtifacts(
        sessionId: 'sess-b27-t3',
        peers: coordinator.peers,
      );
      final baselineBundle = ComputeSessionAuditBundleBuilder.build(
        sessionId: 'sess-b27-t3',
        finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
          artifacts.receipt,
        ],
      );

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeTelemetry: ComputeSessionTelemetryInputs(
          prioritizedWorkloads: const <ComputePrioritizedWorkloadSpec>[
            ComputePrioritizedWorkloadSpec(
              priority: ComputeWorkloadPriority.high,
              submissionOrder: 0,
              request: ComputeWorkloadPartitionRequest(
                workloadId: 'wl-priority-1',
                kind: ComputeWorkloadKind.proxyTranscode,
                totalDurationUs: 10000000,
                targetChunkDurationUs: 5000000,
              ),
            ),
          ],
          finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
            artifacts.receipt,
          ],
          baselineAuditBundle: baselineBundle,
        ),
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
        findsNothing,
      );
      expect(
        find.byType(CrossDeviceMultiWorkloadSchedulerStrip),
        findsOneWidget,
      );
      expect(
        find.byType(CrossDeviceSessionAuditBundleStrip),
        findsOneWidget,
      );
      expect(
        find.byType(CrossDeviceAuditHandoffComparatorStrip),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: explicit crossDeviceDiagnostics takes precedence, invalid negative snapshotAtMs fails closed, and dispose is safe',
    (tester) async {
      final coordinator = ComputeSessionCoordinator(
        sessionId: 'sess-b27-t4',
        localRole: ComputeSessionRole.coordinator,
      );
      coordinator.ingestPeerAdvertisement(
        _peerAdv(peerId: 'peer-linux-c'),
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );
      final artifacts = _buildRealWorkloadArtifacts(
        sessionId: 'sess-b27-t4',
        peers: coordinator.peers,
      );

      final explicitData = CrossDeviceDiagnosticsData(
        initialRole: ComputeSessionRole.coordinator,
        peers: coordinator.peers,
        partitionRequest: const ComputeWorkloadPartitionRequest(
          workloadId: 'wl-explicit',
          kind: ComputeWorkloadKind.proxyTranscode,
          totalDurationUs: 10000000,
          targetChunkDurationUs: 5000000,
        ),
      );

      final explicitControllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        crossDeviceDiagnostics: explicitData,
      );
      expect(
        identical(
          explicitControllers.crossDeviceDiagnosticsNotifier.value,
          explicitData,
        ),
        isTrue,
      );
      explicitControllers.updateComputeTelemetry(
        ComputeSessionTelemetryInputs(
          activePartitionPlan: artifacts.plan,
          activeAssemblyReport: artifacts.assembly,
        ),
      );
      expect(
        identical(
          explicitControllers.crossDeviceDiagnosticsNotifier.value,
          explicitData,
        ),
        isTrue,
      );
      explicitControllers.dispose();

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
      );
      controllers.updateComputeTelemetry(
        ComputeSessionTelemetryInputs(
          activePartitionPlan: artifacts.plan,
          activeAssemblyReport: artifacts.assembly,
          snapshotAtMs: 5000,
        ),
      );
      final previousValid = controllers.crossDeviceDiagnosticsNotifier.value;
      expect(previousValid, isNotNull);

      controllers.updateComputeTelemetry(
        ComputeSessionTelemetryInputs(
          activePartitionPlan: artifacts.plan,
          activeAssemblyReport: artifacts.assembly,
          peerHeartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(
              peerId: 'peer-linux-c',
              lastHeartbeatMs: 1000,
            ),
          ],
          activeLeases: <ComputeChunkLeaseSample>[
            ComputeChunkLeaseSample(
              jobId: artifacts.plan.chunks.first.jobId,
              assignedPeerId: 'peer-linux-c',
              leasedAtMs: 1000,
            ),
          ],
          snapshotAtMs: -1,
        ),
      );
      expect(
        identical(
          controllers.crossDeviceDiagnosticsNotifier.value,
          previousValid,
        ),
        isTrue,
      );

      controllers.dispose();
      controllers.updateComputeTelemetry(null);
    },
  );
}
