import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_session_telemetry_emitter.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

Map<String, Object?> _peerAdv(String peerId) => <String, Object?>{
      'schema': 'studio.hwCodecCapability.v1',
      'deviceId': peerId,
      'directRtcAvailable': false,
      'hasAnyRealDeviceVerification': false,
      'platforms': const <Map<String, Object?>>[
        <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
      ],
    };

void main() {
  group('XD10 Batch 29 ComputeSessionTelemetryEmitter (2026-12-19)', () {
    test(
      'T1: initial honest empty state, incremental merge, defensive immutable copies & diagnostics projection',
      () async {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b29',
          localRole: ComputeSessionRole.coordinator,
        );
        coordinator.ingestPeerAdvertisement(
          _peerAdv('peer-1'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );

        final plan = ComputeWorkloadPartitionPlanner.plan(
          sessionId: 'sess-b29',
          localRole: ComputeSessionRole.coordinator,
          request: const ComputeWorkloadPartitionRequest(
            workloadId: 'wl-b29',
            kind: ComputeWorkloadKind.proxyTranscode,
            totalDurationUs: 4000000,
            targetChunkDurationUs: 2000000,
          ),
          peers: coordinator.peers,
        );
        final report = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();
        final receipt = ComputeWorkloadExecutionFinalizer.finalize(
          partitionPlan: plan,
          assemblyReport: report,
        );

        final emitter = ComputeSessionTelemetryEmitter();
        expect(emitter.latestTelemetry, isNull);
        expect(emitter.emittedCount, 0);
        expect(emitter.isClosed, isFalse);

        final received = <ComputeSessionTelemetryInputs?>[];
        final sub = emitter.telemetryEvents.listen(received.add);

        // Step 1: workload progress
        final s1 = emitter.updateWorkloadProgress(
          activePartitionPlan: plan,
          activeAssemblyReport: report,
          snapshotAtMs: 1000,
        );
        expect(s1, isNotNull);
        expect(emitter.emittedCount, 1);

        // Step 2: heartbeats & leases with mutable input lists
        final mutableHeartbeats = <ComputePeerHeartbeatSample>[
          const ComputePeerHeartbeatSample(
            peerId: 'peer-1',
            lastHeartbeatMs: 1900,
          ),
        ];
        final mutableLeases = <ComputeChunkLeaseSample>[
          const ComputeChunkLeaseSample(
            jobId: 'wl-b29#chunk-0',
            assignedPeerId: 'peer-1',
            leasedAtMs: 1800,
          ),
        ];
        final s2 = emitter.updateLeaseAndHeartbeats(
          peerHeartbeats: mutableHeartbeats,
          activeLeases: mutableLeases,
          snapshotAtMs: 2000,
        );
        // Mutating caller lists after publish must NOT affect emitted snapshot.
        mutableHeartbeats.clear();
        mutableLeases.clear();
        expect(s2!.activePartitionPlan, same(plan));
        expect(s2.activeAssemblyReport, same(report));
        expect(s2.peerHeartbeats, hasLength(1));
        expect(s2.activeLeases, hasLength(1));
        expect(s2.snapshotAtMs, 2000);
        expect(emitter.emittedCount, 2);

        // Step 3: multi-workload & receipts preserve prior fields
        final mutableWorkloads = <ComputePrioritizedWorkloadSpec>[
          const ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.normal,
            submissionOrder: 0,
            request: ComputeWorkloadPartitionRequest(
              workloadId: 'wl-b29',
              kind: ComputeWorkloadKind.proxyTranscode,
              totalDurationUs: 4000000,
              targetChunkDurationUs: 2000000,
            ),
          ),
        ];
        final mutableReceipts = <ComputeWorkloadFinalizationReceipt>[receipt];
        final s3 = emitter.updateMultiWorkloadAndReceipts(
          prioritizedWorkloads: mutableWorkloads,
          finalizationReceipts: mutableReceipts,
          snapshotAtMs: 3000,
        );
        mutableWorkloads.clear();
        mutableReceipts.clear();
        expect(s3!.activePartitionPlan, same(plan));
        expect(s3.peerHeartbeats, hasLength(1));
        expect(s3.activeLeases, hasLength(1));
        expect(s3.prioritizedWorkloads, hasLength(1));
        expect(s3.finalizationReceipts, hasLength(1));
        expect(s3.snapshotAtMs, 3000);
        expect(emitter.emittedCount, 3);

        await Future<void>.delayed(Duration.zero);
        expect(received, hasLength(3));
        expect(received.last, same(s3));

        // Verify diagnostics projection and 3 honesty locks remain intact.
        final projected = ComputeSessionDiagnosticsAdapter.project(
          coordinator: coordinator,
          telemetry: emitter.latestTelemetry!,
        );
        expect(projected.directRtcAvailable, isFalse);
        expect(projected.verifiedOnLinuxOnly, isTrue);
        expect(projected.sixPlatformHardwareVerified, isFalse);
        expect(
          projected
              .readinessFor(ComputeDiagnosticsDomain.workloadPartition)
              .state,
          ComputeDiagnosticsDataState.live,
        );
        expect(
          projected
              .readinessFor(ComputeDiagnosticsDomain.leaseWatchdogAndQuarantine)
              .state,
          ComputeDiagnosticsDataState.live,
        );
        expect(
          projected
              .readinessFor(ComputeDiagnosticsDomain.auditBundleAndHandoff)
              .state,
          ComputeDiagnosticsDataState.live,
        );

        await sub.cancel();
        await emitter.close();
      },
    );

    test(
      'T2: fail-closed negative snapshotAtMs throws ArgumentError without mutating latestTelemetry or emitting',
      () async {
        expect(
          () => ComputeSessionTelemetryEmitter(
            initialTelemetry: const ComputeSessionTelemetryInputs(
              snapshotAtMs: -1,
            ),
          ),
          throwsArgumentError,
        );

        final emitter = ComputeSessionTelemetryEmitter();
        final received = <ComputeSessionTelemetryInputs?>[];
        final sub = emitter.telemetryEvents.listen(received.add);

        final valid = emitter.emitTelemetry(const ComputeSessionTelemetryInputs(snapshotAtMs: 500))!;
        expect(emitter.latestTelemetry, same(valid));
        expect(emitter.emittedCount, 1);

        expect(
          () => emitter.emitTelemetry(
            const ComputeSessionTelemetryInputs(snapshotAtMs: -5),
          ),
          throwsArgumentError,
        );
        expect(
          () => emitter.updateLeaseAndHeartbeats(
            peerHeartbeats: const <ComputePeerHeartbeatSample>[],
            snapshotAtMs: -10,
          ),
          throwsArgumentError,
        );
        expect(
          () => emitter.updateWorkloadProgress(snapshotAtMs: -2),
          throwsArgumentError,
        );
        expect(
          () => emitter.updateMultiWorkloadAndReceipts(snapshotAtMs: -3),
          throwsArgumentError,
        );

        await Future<void>.delayed(Duration.zero);
        expect(emitter.latestTelemetry, same(valid));
        expect(emitter.emittedCount, 1);
        expect(received, hasLength(1));

        await sub.cancel();
        await emitter.close();
      },
    );

    test(
      'T3: clearTelemetry resets to honest null and emitStreamError forwards error without mutating latestTelemetry (and is safe without listeners)',
      () async {
        final emitter = ComputeSessionTelemetryEmitter();

        // No listener yet: emitStreamError must NOT leak an uncaught Zone error.
        emitter.emitStreamError(StateError('no-listener-drop'));

        final received = <ComputeSessionTelemetryInputs?>[];
        final errors = <Object>[];
        final sub = emitter.telemetryEvents.listen(
          received.add,
          onError: errors.add,
        );

        final valid = emitter.emitTelemetry(const ComputeSessionTelemetryInputs(snapshotAtMs: 1200))!;
        emitter.emitStreamError(StateError('lan-relay-drop'));

        await Future<void>.delayed(Duration.zero);
        expect(errors, hasLength(1));
        expect(errors.single, isA<StateError>());
        expect(emitter.latestTelemetry, same(valid));
        expect(emitter.emittedCount, 1);

        emitter.clearTelemetry();
        await Future<void>.delayed(Duration.zero);
        expect(emitter.latestTelemetry, isNull);
        expect(emitter.emittedCount, 2);
        expect(received, <ComputeSessionTelemetryInputs?>[valid, null]);

        await sub.cancel();
        await emitter.close();
      },
    );

    test(
      'T4: idempotent close() turns subsequent publish, clear, and error calls into safe no-ops',
      () async {
        final emitter = ComputeSessionTelemetryEmitter();
        final received = <ComputeSessionTelemetryInputs?>[];
        final errors = <Object>[];
        final sub = emitter.telemetryEvents.listen(
          received.add,
          onError: errors.add,
        );

        final valid = emitter.emitTelemetry(const ComputeSessionTelemetryInputs(snapshotAtMs: 42))!;
        await Future<void>.delayed(Duration.zero);

        await emitter.close();
        await emitter.close();
        expect(emitter.isClosed, isTrue);

        expect(
          emitter.emitTelemetry(
            const ComputeSessionTelemetryInputs(snapshotAtMs: 99),
          ),
          same(valid),
        );
        expect(emitter.updateWorkloadProgress(snapshotAtMs: 100), same(valid));
        emitter.clearTelemetry();
        emitter.emitStreamError(StateError('after-close'));

        await Future<void>.delayed(Duration.zero);
        expect(emitter.latestTelemetry, same(valid));
        expect(emitter.emittedCount, 1);
        expect(received, <ComputeSessionTelemetryInputs?>[valid]);
        expect(errors, isEmpty);

        await sub.cancel();
      },
    );
  });
}
