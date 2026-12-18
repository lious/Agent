import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_peer_lease_rebalancer.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';

Map<String, Object?> _lgplHwAdvertisement({
  required String deviceId,
  bool realDeviceVerified = false,
  bool gplBlocked = false,
}) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'deviceId': deviceId,
  'directRtcAvailable': false,
  'hasAnyRealDeviceVerification': realDeviceVerified,
  'platforms': <Map<String, Object?>>[
    <String, Object?>{
      'platform': 'linux',
      'lgplPolicyVerdict': gplBlocked ? 'gplForbidden' : 'lgplHardware',
    },
  ],
};

void main() {
  group('ComputePeerLeaseRebalancer (XD10 Batch 13 pure-Dart lease & promotion)', () {
    test(
      'T1: heartbeat renewal keeps healthy peer alive while TTL-expired peer is evicted and rebalanced idempotently',
      () {
        var clockMs = 1000;
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b13-t1',
          localRole: ComputeSessionRole.coordinator,
        );
        final rebalancer = ComputePeerLeaseRebalancer(
          coordinator: coordinator,
          leaseTtlMs: 5000,
          nowMs: () => clockMs,
        );

        expect(rebalancer.directRtcAvailable, isFalse);

        rebalancer.ingestAdvertisementWithLease(
          _lgplHwAdvertisement(deviceId: 'peer-a'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );
        rebalancer.ingestAdvertisementWithLease(
          _lgplHwAdvertisement(deviceId: 'peer-b'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );

        coordinator.submitJobs(const <ComputeJobRequirement>[
          ComputeJobRequirement(jobId: 'job-1'),
          ComputeJobRequirement(jobId: 'job-2'),
        ]);

        // Advance to T + 4000ms and renew only peer-b.
        clockMs = 5000;
        rebalancer.recordPeerHeartbeat('peer-b');

        // At T + 5000ms (exactly leaseTtlMs since 1000), peer-a is not yet expired.
        clockMs = 6000;
        final boundarySweep = rebalancer.sweepExpiredPeers();
        expect(boundarySweep.evictedPeerIds, isEmpty);
        expect(boundarySweep.rebalancedJobIds, isEmpty);
        expect(boundarySweep.remainingOnlinePeerCount, 2);

        // At T + 5001ms, peer-a expires while peer-b remains active.
        clockMs = 6001;
        final sweep = rebalancer.sweepExpiredPeers();
        expect(sweep.evictedPeerIds, equals(<String>['peer-a']));
        expect(sweep.rebalancedJobIds, isNotEmpty);
        expect(sweep.remainingOnlinePeerCount, 1);

        final peerA = coordinator.peers.firstWhere((p) => p.peerId == 'peer-a');
        expect(peerA.online, isFalse);
        for (final job in coordinator.jobs) {
          if (sweep.rebalancedJobIds.contains(job.requirement.jobId)) {
            expect(job.reroutedFromPeerId, 'peer-a');
            expect(job.decision.selectedPeerId, 'peer-b');
            expect(job.decision.executionMode, ComputeExecutionMode.peerOffload);
          }
        }

        // Repeating sweep is idempotent and does not double-count evictions.
        final secondSweep = rebalancer.sweepExpiredPeers();
        expect(secondSweep.evictedPeerIds, isEmpty);
        expect(secondSweep.rebalancedJobIds, isEmpty);

        final report = rebalancer.buildReport();
        expect(report.expiredEvictionCount, 1);
        expect(report.totalRebalancedJobs, sweep.rebalancedJobIds.length);
        expect(report.activeLeaseCount, 1);
      },
    );

    test(
      'T2: computePromotionPlan promotes only queued localFallback jobs up to free slots without interrupting running jobs',
      () {
        var clockMs = 2000;
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b13-t2',
          localRole: ComputeSessionRole.coordinator,
        );
        final rebalancer = ComputePeerLeaseRebalancer(
          coordinator: coordinator,
          leaseTtlMs: 10000,
          nowMs: () => clockMs,
        );

        // No remote peers online: all 3 jobs land in localFallback.
        coordinator.submitJobs(const <ComputeJobRequirement>[
          ComputeJobRequirement(jobId: 'job-running'),
          ComputeJobRequirement(jobId: 'job-queued-1'),
          ComputeJobRequirement(jobId: 'job-queued-2'),
        ]);
        coordinator.transitionJobState(
          jobId: 'job-running',
          nextState: ComputeJobState.running,
        );

        // A worker peer comes online with capacity for only 1 concurrent job.
        clockMs = 3000;
        rebalancer.ingestAdvertisementWithLease(
          _lgplHwAdvertisement(deviceId: 'peer-recovered'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );

        final plan = rebalancer.computePromotionPlan();
        expect(plan.evaluatedAtMs, 3000);
        expect(plan.promotableJobIds, equals(<String>['job-queued-1']));
        expect(
          plan.targetPeerByJobId,
          equals(<String, String>{'job-queued-1': 'peer-recovered'}),
        );
        expect(plan.skippedReasonByJobId.containsKey('job-running'), isTrue);
        expect(plan.skippedReasonByJobId.containsKey('job-queued-2'), isTrue);

        // Read-only invariant: coordinator state must remain untouched.
        final runningJob = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-running',
        );
        expect(runningJob.state, ComputeJobState.running);
        expect(runningJob.decision.executionMode, ComputeExecutionMode.localFallback);
        final peer = coordinator.peers.firstWhere(
          (p) => p.peerId == 'peer-recovered',
        );
        expect(peer.activeJobs, 0);
      },
    );

    test(
      'T3: fail-closed argument validation rejects non-positive TTL, empty peerId, and unknown peerId without mutating state',
      () {
        var clockMs = 1000;
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b13-t3',
          localRole: ComputeSessionRole.coordinator,
        );

        expect(
          () => ComputePeerLeaseRebalancer(
            coordinator: coordinator,
            leaseTtlMs: 0,
            nowMs: () => clockMs,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputePeerLeaseRebalancer(
            coordinator: coordinator,
            leaseTtlMs: -100,
            nowMs: () => clockMs,
          ),
          throwsArgumentError,
        );

        final rebalancer = ComputePeerLeaseRebalancer(
          coordinator: coordinator,
          leaseTtlMs: 3000,
          nowMs: () => clockMs,
        );

        expect(() => rebalancer.recordPeerHeartbeat(''), throwsArgumentError);
        expect(() => rebalancer.recordPeerHeartbeat('   '), throwsArgumentError);
        expect(
          () => rebalancer.recordPeerHeartbeat('peer-unknown'),
          throwsArgumentError,
        );
        expect(coordinator.peers, isEmpty);
      },
    );

    test(
      'T4: deterministic toJson() serialization and honesty invariants (directRtcAvailable=false, verifiedOnLinuxOnly=true)',
      () {
        var clockMs = 4000;
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b13-t4',
          localRole: ComputeSessionRole.coordinator,
        );
        final rebalancer = ComputePeerLeaseRebalancer(
          coordinator: coordinator,
          leaseTtlMs: 8000,
          nowMs: () => clockMs,
        );

        rebalancer.ingestAdvertisementWithLease(
          _lgplHwAdvertisement(deviceId: 'peer-z', realDeviceVerified: false),
          online: true,
          acceptsRemoteJobs: true,
        );
        rebalancer.ingestAdvertisementWithLease(
          _lgplHwAdvertisement(deviceId: 'peer-a', realDeviceVerified: true),
          online: true,
          acceptsRemoteJobs: true,
        );

        // Defend against clock rollback without false eviction.
        clockMs = 3500;
        final rollbackSweep = rebalancer.sweepExpiredPeers();
        expect(rollbackSweep.evictedPeerIds, isEmpty);

        final report = rebalancer.buildReport();
        expect(report.directRtcAvailable, isFalse);
        expect(report.verifiedOnLinuxOnly, isTrue);
        expect(report.allPeersRealDeviceVerified, isFalse);
        expect(
          report.leases.map((e) => e.peerId).toList(),
          equals(<String>['peer-a', 'peer-z']),
        );

        final encoded1 = jsonEncode(report.toJson());
        final encoded2 = jsonEncode(rebalancer.buildReport().toJson());
        expect(encoded1, equals(encoded2));
        final decoded = jsonDecode(encoded1) as Map<String, Object?>;
        expect(decoded['schema'], equals('studio.computePeerLease.v1'));
        expect(decoded['directRtcAvailable'], isFalse);
        expect(decoded['verifiedOnLinuxOnly'], isTrue);
        expect(decoded['allPeersRealDeviceVerified'], isFalse);
      },
    );
  });
}
