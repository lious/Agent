import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_remote_receiver.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_wire_codec.dart';
import 'package:studio_peer_ui/compute_session_fleet_remediation_coordinator_bridge.dart';

Map<String, Object?> _peerAdv(String peerId) => <String, Object?>{
      'schema': 'studio.hwCodecCapability.v1',
      'deviceId': peerId,
      'directRtcAvailable': false,
      'hasAnyRealDeviceVerification': false,
      'platforms': const <Map<String, Object?>>[
        <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
        <String, Object?>{'lgplPolicyVerdict': 'lgplCpuFallback'},
      ],
    };

ComputePeerCapabilityProfile _makePeer(
  String peerId, {
  bool online = true,
  int maxConcurrentJobs = 2,
}) =>
    ComputePeerCapabilityProfile(
      peerId: peerId,
      online: online,
      acceptsRemoteJobs: true,
      hasLgplHardwareLane: true,
      hasLgplCpuLane: true,
      gplBlocked: false,
      activeJobs: 0,
      maxConcurrentJobs: maxConcurrentJobs,
      realDeviceVerified: false,
    );

ComputeJobRequirement _makeJob(String jobId) => ComputeJobRequirement(
      jobId: jobId,
      preferHardwareLane: true,
      allowCpuFallback: true,
    );

Map<String, Object?> _wireEnvelope({
  required String sessionId,
  required String senderPeerId,
  required int sequenceNumber,
  required int emittedAtMs,
  int snapshotAtMs = 1766112000000,
}) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
  );
  coordinator.ingestPeerAdvertisement(
    _peerAdv(senderPeerId),
    online: true,
    acceptsRemoteJobs: true,
    maxConcurrentJobs: 2,
  );
  final snapshot = ComputeSessionDiagnosticsAdapter.project(
    coordinator: coordinator,
    telemetry: ComputeSessionTelemetryInputs(snapshotAtMs: snapshotAtMs),
  );
  final envelope = ComputeSessionDiagnosticsWireCodec.encode(
    snapshot: snapshot,
    senderPeerId: senderPeerId,
    sequenceNumber: sequenceNumber,
    emittedAtMs: emittedAtMs,
  );
  return Map<String, Object?>.from(
    jsonDecode(jsonEncode(envelope.toJson())) as Map,
  );
}

ComputeSessionDiagnosticsFleetSummary _syntheticFleetSummary({
  required String sessionId,
  required List<ComputePeerDiagnosticsSummary> peers,
  required int evaluatedAtMs,
  bool receiverClosed = false,
}) =>
    ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
      sessionId: sessionId,
      peers: peers,
      acceptedEnvelopeCount: peers.length,
      rejectedEnvelopeCount: 0,
      receiverClosed: receiverClosed,
      nowMs: evaluatedAtMs,
    );

void main() async {
  const planner = ComputeSessionDiagnosticsFleetRemediationPlanner();

  group('XD10 Batch 35: ComputeSessionFleetRemediationCoordinatorBridge', () {
    test(
      'T1: end-to-end quarantine + stale eviction offlines peers, rebalances active jobs to healthy peer or localFallback, preserves terminal jobs, and locks directRtcAvailable=false',
      () async {
        const sessionId = 'sess-bridge-t1';
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: sessionId,
        );
        // Register peer-a (fresh), peer-b (violator), peer-c (stale) in receiver
        expect(
          receiver
              .ingestWireMap(
                _wireEnvelope(
                  sessionId: sessionId,
                  senderPeerId: 'peer-z',
                  sequenceNumber: 1,
                  emittedAtMs: 50000,
                ),
              )
              .isValid,
          isTrue,
        );
        expect(
          receiver
              .ingestWireMap(
                _wireEnvelope(
                  sessionId: sessionId,
                  senderPeerId: 'peer-b',
                  sequenceNumber: 1,
                  emittedAtMs: 50000,
                ),
              )
              .isValid,
          isTrue,
        );
        expect(
          receiver
              .ingestWireMap(
                _wireEnvelope(
                  sessionId: sessionId,
                  senderPeerId: 'peer-c',
                  sequenceNumber: 1,
                  emittedAtMs: 1000,
                ),
              )
              .isValid,
          isTrue,
        );

        final summary = _syntheticFleetSummary(
          sessionId: sessionId,
          evaluatedAtMs: 50200,
          peers: <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-z',
              sequenceNumber: 1,
              emittedAtMs: 50000,
              ageMs: 200,
              liveness: ComputePeerDiagnosticsLiveness.fresh,
              snapshotDigest: 'a' * 64,
              directRtcAvailable: false,
              hasPolicyViolation: false,
            ),
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-b',
              sequenceNumber: 1,
              emittedAtMs: 50000,
              ageMs: 200,
              liveness: ComputePeerDiagnosticsLiveness.fresh,
              snapshotDigest: 'b' * 64,
              directRtcAvailable: true,
              hasPolicyViolation: true,
            ),
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-c',
              sequenceNumber: 1,
              emittedAtMs: 1000,
              ageMs: 49200,
              liveness: ComputePeerDiagnosticsLiveness.stale,
              snapshotDigest: 'c' * 64,
              directRtcAvailable: false,
              hasPolicyViolation: false,
            ),
          ],
        );
        final plan = planner.plan(summary);
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final execReport = executor.execute(
          plan: plan,
          receiver: receiver,
          executedAtMs: 50250,
          allowAutoEvictStale: true,
        );

        final coordinator = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
          initialPeers: <ComputePeerCapabilityProfile>[
            _makePeer('peer-b', maxConcurrentJobs: 2),
            _makePeer('peer-c', maxConcurrentJobs: 1),
            _makePeer('peer-z', maxConcurrentJobs: 1),
          ],
        );

        coordinator.submitJobs(<ComputeJobRequirement>[
          _makeJob('job-1'), // peer-b (active, running)
          _makeJob('job-2'), // peer-c (active, queued)
          _makeJob('job-3'), // peer-z (will complete to free peer-z slot)
          _makeJob('job-4'), // peer-b (will complete on peer-b to verify terminal preservation)
        ]);
        coordinator.transitionJobState(
          jobId: 'job-3',
          nextState: ComputeJobState.completed,
        );
        coordinator.transitionJobState(
          jobId: 'job-4',
          nextState: ComputeJobState.completed,
        );
        coordinator.transitionJobState(
          jobId: 'job-1',
          nextState: ComputeJobState.running,
        );

        final syncReport =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: execReport,
          coordinator: coordinator,
          appliedAtMs: 50300,
        );

        expect(
          syncReport.schemaVersion,
          ComputeSessionFleetCoordinatorSyncReport.schemaId,
        );
        expect(syncReport.directRtcAvailable, isFalse);
        expect(syncReport.toJson()['directRtcAvailable'], isFalse);
        expect(syncReport.sessionId, sessionId);
        expect(syncReport.sourceReportDigest, execReport.reportDigest);
        expect(syncReport.sourcePlanDigest, execReport.sourcePlanDigest);
        expect(syncReport.sourceSummaryDigest, execReport.sourceSummaryDigest);
        expect(syncReport.sessionRebuildRequired, isFalse);
        expect(syncReport.offlinedPeerCount, 2);
        expect(syncReport.alreadyOfflinePeerCount, 0);
        expect(syncReport.unknownPeerCount, 0);
        expect(syncReport.activeQuarantinedPeerIds, <String>['peer-b']);
        expect(syncReport.records.length, 2);
        expect(syncReport.records[0].peerId, 'peer-b');
        expect(
          syncReport.records[0].trigger,
          ComputeCoordinatorOfflineTrigger.quarantined,
        );
        expect(
          syncReport.records[0].outcome,
          ComputeCoordinatorSyncOutcome.markedOfflineAndRebalanced,
        );
        expect(syncReport.records[0].rebalancedJobIds, <String>['job-1']);
        expect(syncReport.records[0].fallbackToLocalJobIds, isEmpty);

        // peer-a now at full capacity (1/1), so job-3 from stale peer-c falls back locally
        expect(syncReport.records[1].peerId, 'peer-c');
        expect(
          syncReport.records[1].trigger,
          ComputeCoordinatorOfflineTrigger.evictedStale,
        );
        expect(
          syncReport.records[1].outcome,
          ComputeCoordinatorSyncOutcome.markedOfflineAndRebalanced,
        );
        expect(syncReport.records[1].rebalancedJobIds, isEmpty);
        expect(syncReport.records[1].fallbackToLocalJobIds, <String>['job-2']);
        expect(syncReport.totalRebalancedJobCount, 1);
        expect(syncReport.totalLocalFallbackJobCount, 1);
        expect(syncReport.syncDigest.length, 64);

        // Completed job-4 preserved untouched on peer-b
        final job4 = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-4',
        );
        expect(job4.state, ComputeJobState.completed);
        expect(job4.decision.selectedPeerId, 'peer-b');

        // peer-b and peer-c are now offline; peer-a remains online
        final peerA = coordinator.peers.firstWhere((p) => p.peerId == 'peer-z');
        final peerB = coordinator.peers.firstWhere((p) => p.peerId == 'peer-b');
        final peerC = coordinator.peers.firstWhere((p) => p.peerId == 'peer-c');
        expect(peerA.online, isTrue);
        expect(peerB.online, isFalse);
        expect(peerC.online, isFalse);
      },
    );

    test(
      'T2: idempotent alreadyOffline, unknown peerNotInCoordinator, same-peer deduplication, and honest sessionRebuildRequired without wiping coordinator',
      () async {
        const sessionId = 'sess-bridge-t2';
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: sessionId,
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: sessionId,
            senderPeerId: 'peer-unknown',
            sequenceNumber: 1,
            emittedAtMs: 1000,
          ),
        );
        await receiver.close();

        final summary = _syntheticFleetSummary(
          sessionId: sessionId,
          evaluatedAtMs: 50000,
          receiverClosed: true,
          peers: <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-unknown',
              sequenceNumber: 1,
              emittedAtMs: 1000,
              ageMs: 49000,
              liveness: ComputePeerDiagnosticsLiveness.stale,
              snapshotDigest: 'd' * 64,
              directRtcAvailable: true,
              hasPolicyViolation: true,
            ),
          ],
        );
        final plan = planner.plan(summary);
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final execReport = executor.execute(
          plan: plan,
          receiver: receiver,
          executedAtMs: 50050,
          allowAutoEvictStale: true,
        );

        final coordinator = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
          initialPeers: <ComputePeerCapabilityProfile>[
            _makePeer('peer-healthy', online: true),
            _makePeer('peer-offline', online: false),
          ],
        );
        coordinator.submitJobs(<ComputeJobRequirement>[_makeJob('job-keep')]);

        final first =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: execReport,
          coordinator: coordinator,
          appliedAtMs: 50100,
        );
        expect(first.sessionRebuildRequired, isTrue);
        expect(first.unknownPeerCount, 1);
        expect(first.records.length, 1); // deduplicated single record
        expect(first.records.single.peerId, 'peer-unknown');
        expect(
          first.records.single.trigger,
          ComputeCoordinatorOfflineTrigger.quarantined,
        );
        expect(
          first.records.single.outcome,
          ComputeCoordinatorSyncOutcome.peerNotInCoordinator,
        );
        // Coordinator live healthy peer & job not silently wiped
        expect(coordinator.peers.length, 2);
        expect(coordinator.jobs.length, 1);
        expect(coordinator.jobs.single.decision.selectedPeerId, 'peer-healthy');

        // Idempotent alreadyOffline on known offline peer
        final receiver2 = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: sessionId,
        );
        final summary2 = _syntheticFleetSummary(
          sessionId: sessionId,
          evaluatedAtMs: 50250,
          peers: <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-offline',
              sequenceNumber: 1,
              emittedAtMs: 50200,
              ageMs: 50,
              liveness: ComputePeerDiagnosticsLiveness.fresh,
              snapshotDigest: 'e' * 64,
              directRtcAvailable: true,
              hasPolicyViolation: true,
            ),
          ],
        );
        final exec2 = executor.execute(
          plan: planner.plan(summary2),
          receiver: receiver2,
          executedAtMs: 50260,
        );
        final second =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: exec2,
          coordinator: coordinator,
          appliedAtMs: 50300,
        );
        final offlineRec = second.records.firstWhere(
          (r) => r.peerId == 'peer-offline',
        );
        expect(offlineRec.outcome, ComputeCoordinatorSyncOutcome.alreadyOffline);
        expect(second.alreadyOfflinePeerCount, 1);
      },
    );

    test(
      'T3: ingestPeerAdvertisementGuarded blocks quarantined online re-admission fail-closed, allows offline notices, and admits after releaseQuarantine',
      () async {
        const sessionId = 'sess-bridge-t3';
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: sessionId,
        );
        final summary = _syntheticFleetSummary(
          sessionId: sessionId,
          evaluatedAtMs: 1100,
          peers: <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-bad',
              sequenceNumber: 1,
              emittedAtMs: 1000,
              ageMs: 100,
              liveness: ComputePeerDiagnosticsLiveness.fresh,
              snapshotDigest: 'f' * 64,
              directRtcAvailable: true,
              hasPolicyViolation: true,
            ),
          ],
        );
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final execReport = executor.execute(
          plan: planner.plan(summary),
          receiver: receiver,
          executedAtMs: 1150,
        );
        final coordinator = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
          initialPeers: <ComputePeerCapabilityProfile>[
            _makePeer('peer-bad', online: true),
          ],
        );

        final syncReport =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: execReport,
          coordinator: coordinator,
          appliedAtMs: 1200,
        );
        expect(
          syncReport.records.single.outcome,
          ComputeCoordinatorSyncOutcome.markedOfflineNoActiveJobs,
        );
        expect(coordinator.peers.single.online, isFalse);

        // Attempt to bring quarantined peer back online -> blocked fail-closed
        final blocked = ComputeSessionFleetRemediationCoordinatorBridge
            .ingestPeerAdvertisementGuarded(
          coordinator: coordinator,
          executor: executor,
          advertisement: _peerAdv('peer-bad'),
          online: true,
          acceptsRemoteJobs: true,
        );
        expect(blocked.admitted, isFalse);
        expect(blocked.blockedByQuarantine, isTrue);
        expect(blocked.peerId, 'peer-bad');
        expect(blocked.profile, isNull);
        expect(blocked.reasonCode, 'peer_quarantined_fail_closed');
        expect(coordinator.peers.single.online, isFalse);

        // Offline notice for quarantined peer is allowed through
        final offlineNotice = ComputeSessionFleetRemediationCoordinatorBridge
            .ingestPeerAdvertisementGuarded(
          coordinator: coordinator,
          executor: executor,
          advertisement: _peerAdv('peer-bad'),
          online: false,
          acceptsRemoteJobs: false,
        );
        expect(offlineNotice.admitted, isTrue);
        expect(offlineNotice.blockedByQuarantine, isFalse);
        expect(coordinator.peers.single.online, isFalse);

        // Explicit releaseQuarantine allows re-admission
        expect(executor.releaseQuarantine('peer-bad'), isTrue);
        final readmitted = ComputeSessionFleetRemediationCoordinatorBridge
            .ingestPeerAdvertisementGuarded(
          coordinator: coordinator,
          executor: executor,
          advertisement: _peerAdv('peer-bad'),
          online: true,
          acceptsRemoteJobs: true,
        );
        expect(readmitted.admitted, isTrue);
        expect(readmitted.blockedByQuarantine, isFalse);
        expect(readmitted.reasonCode, 'admitted');
        expect(readmitted.profile?.online, isTrue);
        expect(coordinator.peers.single.online, isTrue);
      },
    );

    test(
      'T4: cross-session and negative timestamp throw ArgumentError with zero mutation; syncDigest is deterministic',
      () async {
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-alpha',
        );
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final report = executor.execute(
          plan: planner.plan(
            ComputeSessionDiagnosticsFleetAggregator.aggregate(
              receiver.state,
              nowMs: 100,
            ),
          ),
          receiver: receiver,
          executedAtMs: 120,
        );

        final wrongCoordinator = ComputeSessionCoordinator(
          sessionId: 'sess-beta',
          localRole: ComputeSessionRole.coordinator,
          initialPeers: <ComputePeerCapabilityProfile>[_makePeer('peer-1')],
        );
        expect(
          () => ComputeSessionFleetRemediationCoordinatorBridge
              .applyExecutionReport(
            report: report,
            coordinator: wrongCoordinator,
            appliedAtMs: 200,
          ),
          throwsArgumentError,
        );
        expect(wrongCoordinator.peers.single.online, isTrue);

        final rightCoordinator = ComputeSessionCoordinator(
          sessionId: 'sess-alpha',
          localRole: ComputeSessionRole.coordinator,
          initialPeers: <ComputePeerCapabilityProfile>[_makePeer('peer-1')],
        );
        expect(
          () => ComputeSessionFleetRemediationCoordinatorBridge
              .applyExecutionReport(
            report: report,
            coordinator: rightCoordinator,
            appliedAtMs: -1,
          ),
          throwsArgumentError,
        );
        expect(rightCoordinator.peers.single.online, isTrue);

        final r1 =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: report,
          coordinator: rightCoordinator,
          appliedAtMs: 200,
        );
        final r2 =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: report,
          coordinator: rightCoordinator,
          appliedAtMs: 200,
        );
        final r3 =
            ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
          report: report,
          coordinator: rightCoordinator,
          appliedAtMs: 201,
        );
        expect(r1.syncDigest, r2.syncDigest);
        expect(r1.syncDigest, isNot(r3.syncDigest));
      },
    );
  });
}
