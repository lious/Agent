import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_dispatcher.dart';

void main() {
  group('ComputeSessionDispatcher (XD10 batch & offline rebalance)', () {
    test(
      'dispatchBatch prevents peer over-subscription and honestly falls back once slots fill',
      () {
        const peers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-hw-1',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 1,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-cpu-1',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: false,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 1,
          ),
        ];

        const requirements = [
          ComputeJobRequirement(jobId: 'job-1'),
          ComputeJobRequirement(jobId: 'job-2'),
          ComputeJobRequirement(jobId: 'job-3'),
          ComputeJobRequirement(jobId: 'job-4'),
        ];

        final plan = ComputeSessionDispatcher.dispatchBatch(
          sessionId: 'sess-batch-1',
          localRole: ComputeSessionRole.coordinator,
          requirements: requirements,
          peers: peers,
        );

        expect(plan.directRtcAvailable, isFalse);
        expect(plan.jobs, hasLength(4));

        // Job 1 takes peer-hw-1 (lgplHardware), Job 2 takes peer-cpu-1 (lgplCpuFallback).
        expect(plan.jobs[0].decision.executionMode, ComputeExecutionMode.peerOffload);
        expect(plan.jobs[0].decision.selectedPeerId, 'peer-hw-1');
        expect(plan.jobs[0].decision.selectedLane, 'lgplHardware');

        expect(plan.jobs[1].decision.executionMode, ComputeExecutionMode.peerOffload);
        expect(plan.jobs[1].decision.selectedPeerId, 'peer-cpu-1');
        expect(plan.jobs[1].decision.selectedLane, 'lgplCpuFallback');

        // Jobs 3 and 4 must not over-subscribe saturated peers; fall back to localCpu.
        expect(plan.jobs[2].decision.executionMode, ComputeExecutionMode.localFallback);
        expect(plan.jobs[2].decision.fallbackCode, ComputeFallbackCode.noOnlineWorker);
        expect(plan.jobs[3].decision.executionMode, ComputeExecutionMode.localFallback);
        expect(plan.jobs[3].decision.fallbackCode, ComputeFallbackCode.noOnlineWorker);

        // Updated peer activeJobs never exceed maxConcurrentJobs.
        for (final peer in plan.updatedPeers) {
          expect(peer.activeJobs, lessThanOrEqualTo(peer.maxConcurrentJobs));
        }

        expect(
          () => ComputeSessionDispatcher.dispatchBatch(
            sessionId: '   ',
            localRole: ComputeSessionRole.coordinator,
            requirements: const [],
            peers: const [],
          ),
          throwsArgumentError,
        );
      },
    );

    test(
      'rebalanceOnPeerOffline migrates queued/running jobs to backup LGPL peer or falls back locally',
      () {
        const peers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-a',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 2,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-b',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: false,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 1,
          ),
        ];

        final initial = ComputeSessionDispatcher.dispatchBatch(
          sessionId: 'sess-rebalance',
          localRole: ComputeSessionRole.coordinator,
          requirements: const [
            ComputeJobRequirement(jobId: 'job-a1'),
            ComputeJobRequirement(jobId: 'job-a2'),
          ],
          peers: peers,
        );
        expect(initial.jobs[0].decision.selectedPeerId, 'peer-a');
        expect(initial.jobs[1].decision.selectedPeerId, 'peer-a');

        final rebalanced = ComputeSessionDispatcher.rebalanceOnPeerOffline(
          currentPlan: initial,
          offlinePeerId: 'peer-a',
        );

        expect(rebalanced.directRtcAvailable, isFalse);
        // First job moves to peer-b (capacity 1); second job honestly falls back to localCpu.
        expect(rebalanced.jobs[0].decision.executionMode, ComputeExecutionMode.peerOffload);
        expect(rebalanced.jobs[0].decision.selectedPeerId, 'peer-b');
        expect(rebalanced.jobs[0].decision.selectedLane, 'lgplCpuFallback');
        expect(rebalanced.jobs[0].reroutedFromPeerId, 'peer-a');

        expect(rebalanced.jobs[1].decision.executionMode, ComputeExecutionMode.localFallback);
        expect(rebalanced.jobs[1].decision.selectedPeerId, isNull);
        expect(rebalanced.jobs[1].decision.fallbackCode, ComputeFallbackCode.noOnlineWorker);
        expect(rebalanced.jobs[1].reroutedFromPeerId, 'peer-a');

        final offlinePeer = rebalanced.updatedPeers.firstWhere(
          (p) => p.peerId == 'peer-a',
        );
        expect(offlinePeer.online, isFalse);
        expect(offlinePeer.activeJobs, 0);
      },
    );

    test(
      'rebalanceOnPeerOffline preserves completed and cancelled jobs unchanged',
      () {
        final plan = ComputeDispatchPlan(
          sessionId: 'sess-history',
          localRole: ComputeSessionRole.coordinator,
          jobs: const [
            ComputeDispatchedJob(
              requirement: ComputeJobRequirement(jobId: 'job-done'),
              decision: ComputeRoutingDecision.peerOffload(
                jobId: 'job-done',
                selectedPeerId: 'peer-a',
                selectedLane: 'lgplHardware',
              ),
              state: ComputeJobState.completed,
            ),
            ComputeDispatchedJob(
              requirement: ComputeJobRequirement(jobId: 'job-cancelled'),
              decision: ComputeRoutingDecision.peerOffload(
                jobId: 'job-cancelled',
                selectedPeerId: 'peer-a',
                selectedLane: 'lgplHardware',
              ),
              state: ComputeJobState.cancelled,
            ),
            ComputeDispatchedJob(
              requirement: ComputeJobRequirement(jobId: 'job-running'),
              decision: ComputeRoutingDecision.peerOffload(
                jobId: 'job-running',
                selectedPeerId: 'peer-a',
                selectedLane: 'lgplHardware',
              ),
              state: ComputeJobState.running,
            ),
          ],
          updatedPeers: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-a',
              online: true,
              acceptsRemoteJobs: true,
              hasLgplHardwareLane: true,
              hasLgplCpuLane: true,
              activeJobs: 1,
              maxConcurrentJobs: 2,
            ),
          ],
        );

        final rebalanced = ComputeSessionDispatcher.rebalanceOnPeerOffline(
          currentPlan: plan,
          offlinePeerId: 'peer-a',
        );

        expect(rebalanced.jobs[0].state, ComputeJobState.completed);
        expect(rebalanced.jobs[0].decision.selectedPeerId, 'peer-a');
        expect(rebalanced.jobs[0].reroutedFromPeerId, isNull);

        expect(rebalanced.jobs[1].state, ComputeJobState.cancelled);
        expect(rebalanced.jobs[1].decision.selectedPeerId, 'peer-a');
        expect(rebalanced.jobs[1].reroutedFromPeerId, isNull);

        expect(rebalanced.jobs[2].decision.executionMode, ComputeExecutionMode.localFallback);
        expect(rebalanced.jobs[2].reroutedFromPeerId, 'peer-a');
      },
    );

    test(
      'rebalanceOnPeerOffline blocks GPL-tainted backup peer with lgplPolicyBlocked',
      () {
        const peers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-clean',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 1,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-gpl',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            gplBlocked: true,
            activeJobs: 0,
            maxConcurrentJobs: 2,
          ),
        ];

        final initial = ComputeSessionDispatcher.dispatchBatch(
          sessionId: 'sess-gpl-rebalance',
          localRole: ComputeSessionRole.coordinator,
          requirements: const [ComputeJobRequirement(jobId: 'job-1')],
          peers: peers,
        );
        expect(initial.jobs.single.decision.selectedPeerId, 'peer-clean');

        final rebalanced = ComputeSessionDispatcher.rebalanceOnPeerOffline(
          currentPlan: initial,
          offlinePeerId: 'peer-clean',
        );

        expect(
          rebalanced.jobs.single.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(
          rebalanced.jobs.single.decision.fallbackCode,
          ComputeFallbackCode.lgplPolicyBlocked,
        );
        expect(rebalanced.jobs.single.reroutedFromPeerId, 'peer-clean');
      },
    );

    test(
      'toScheduleSnapshot projects accurate ComputeSessionScheduleSnapshot with directRtcAvailable==false',
      () {
        const peers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-1',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 2,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-offline',
            online: false,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
          ),
        ];

        final plan = ComputeSessionDispatcher.dispatchBatch(
          sessionId: 'sess-snap',
          localRole: ComputeSessionRole.coordinator,
          requirements: const [
            ComputeJobRequirement(jobId: 'job-1'),
            ComputeJobRequirement(jobId: 'job-2'),
          ],
          peers: peers,
        );

        final snapshot = plan.toScheduleSnapshot();
        expect(snapshot.sessionId, 'sess-snap');
        expect(snapshot.localRole, ComputeSessionRole.coordinator);
        expect(snapshot.connectedPeerCount, 1);
        expect(snapshot.availableRemoteWorkerCount, 1);
        expect(snapshot.queuedJobs, 2);
        expect(snapshot.totalJobs, 2);
        expect(snapshot.executionMode, ComputeExecutionMode.peerOffload);
        expect(snapshot.directRtcAvailable, isFalse);

        final afterOffline = ComputeSessionDispatcher.rebalanceOnPeerOffline(
          currentPlan: plan,
          offlinePeerId: 'peer-1',
        );
        final fallbackSnapshot = afterOffline.toScheduleSnapshot();
        expect(fallbackSnapshot.connectedPeerCount, 0);
        expect(fallbackSnapshot.availableRemoteWorkerCount, 0);
        expect(fallbackSnapshot.executionMode, ComputeExecutionMode.localFallback);
        expect(fallbackSnapshot.directRtcAvailable, isFalse);
      },
    );
  });
}
