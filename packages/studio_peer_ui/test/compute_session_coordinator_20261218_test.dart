import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';

Map<String, Object?> _lgplHwAdvertisement({
  required String deviceId,
  bool gplBlocked = false,
  bool directRtcAvailable = false,
}) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'deviceId': deviceId,
  'directRtcAvailable': directRtcAvailable,
  'hasAnyRealDeviceVerification': false,
  'platforms': <Map<String, Object?>>[
    <String, Object?>{
      'platform': 'linux',
      'lgplPolicyVerdict': gplBlocked ? 'gplForbidden' : 'lgplHardware',
    },
  ],
};

void main() {
  group('ComputeSessionCoordinator (XD10 pure-Dart lifecycle coordinator)', () {
    test(
      'ingestPeerAdvertisement upserts LGPL/GPL profiles, rejects directRtcAvailable=true, and rejects duplicate jobId',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b6-1',
          localRole: ComputeSessionRole.coordinator,
        );

        expect(coordinator.directRtcAvailable, isFalse);

        // Forged directRtcAvailable=true must be rejected honestly.
        expect(
          () => coordinator.ingestPeerAdvertisement(
            _lgplHwAdvertisement(deviceId: 'peer-forged', directRtcAvailable: true),
            online: true,
            acceptsRemoteJobs: true,
          ),
          throwsA(isA<FormatException>()),
        );
        expect(coordinator.peers, isEmpty);

        // GPL-tainted peer is recorded as gplBlocked and never receives offload.
        coordinator.ingestPeerAdvertisement(
          _lgplHwAdvertisement(deviceId: 'peer-gpl', gplBlocked: true),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );

        final gplPlan = coordinator.submitJobs(const [
          ComputeJobRequirement(
            jobId: 'job-gpl-check',
            preferHardwareLane: true,
            allowCpuFallback: true,
          ),
        ]);
        expect(
          gplPlan.jobs.single.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(
          gplPlan.jobs.single.decision.fallbackCode,
          ComputeFallbackCode.lgplPolicyBlocked,
        );

        // Duplicate jobId must throw ArgumentError without mutating state.
        expect(
          () => coordinator.submitJobs(const [
            ComputeJobRequirement(
              jobId: 'job-gpl-check',
              preferHardwareLane: true,
            ),
          ]),
          throwsArgumentError,
        );
        expect(coordinator.jobs.length, 1);
      },
    );

    test(
      'peer slot saturation falls back locally and terminal job transitions reclaim remote capacity',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b6-2',
          localRole: ComputeSessionRole.coordinator,
        );

        coordinator.ingestPeerAdvertisement(
          _lgplHwAdvertisement(deviceId: 'peer-gpu-1'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );

        // First batch fills the single remote slot with job-1; job-2 falls back locally.
        coordinator.submitJobs(const [
          ComputeJobRequirement(jobId: 'job-1', preferHardwareLane: true),
          ComputeJobRequirement(jobId: 'job-2', preferHardwareLane: true),
        ]);

        expect(coordinator.jobs[0].decision.selectedPeerId, 'peer-gpu-1');
        expect(
          coordinator.jobs[0].decision.executionMode,
          ComputeExecutionMode.peerOffload,
        );
        expect(
          coordinator.jobs[1].decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(coordinator.peers.single.activeJobs, 1);

        // Re-ingesting updated advertisement preserves activeJobs count.
        coordinator.ingestPeerAdvertisement(
          _lgplHwAdvertisement(deviceId: 'peer-gpu-1'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );
        expect(coordinator.peers.single.activeJobs, 1);

        // Move job-1 queued -> running (slot still held), then running -> completed (slot released!).
        coordinator.transitionJobState(
          jobId: 'job-1',
          nextState: ComputeJobState.running,
        );
        expect(coordinator.peers.single.activeJobs, 1);

        coordinator.transitionJobState(
          jobId: 'job-1',
          nextState: ComputeJobState.completed,
        );
        expect(coordinator.peers.single.activeJobs, 0);

        // Submitting job-3 now reuses the reclaimed remote slot.
        coordinator.submitJobs(const [
          ComputeJobRequirement(jobId: 'job-3', preferHardwareLane: true),
        ]);
        expect(coordinator.jobs[2].decision.selectedPeerId, 'peer-gpu-1');
        expect(
          coordinator.jobs[2].decision.executionMode,
          ComputeExecutionMode.peerOffload,
        );
        expect(coordinator.peers.single.activeJobs, 1);

        // Cancelling job-3 also reclaims the slot back to 0.
        coordinator.transitionJobState(
          jobId: 'job-3',
          nextState: ComputeJobState.cancelled,
        );
        expect(coordinator.peers.single.activeJobs, 0);
      },
    );

    test(
      'transitionJobState rejects unknown jobId and illegal backward or terminal transitions without side effects',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b6-3',
          localRole: ComputeSessionRole.coordinator,
        );

        coordinator.ingestPeerAdvertisement(
          _lgplHwAdvertisement(deviceId: 'peer-a'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );
        coordinator.submitJobs(const [
          ComputeJobRequirement(jobId: 'job-1', preferHardwareLane: true),
        ]);

        // Unknown jobId throws ArgumentError.
        expect(
          () => coordinator.transitionJobState(
            jobId: 'missing-job',
            nextState: ComputeJobState.running,
          ),
          throwsArgumentError,
        );

        // running -> queued is illegal.
        coordinator.transitionJobState(
          jobId: 'job-1',
          nextState: ComputeJobState.running,
        );
        expect(
          () => coordinator.transitionJobState(
            jobId: 'job-1',
            nextState: ComputeJobState.queued,
          ),
          throwsStateError,
        );
        expect(coordinator.jobs.single.state, ComputeJobState.running);
        expect(coordinator.peers.single.activeJobs, 1);

        // completed -> running / cancelled is illegal.
        coordinator.transitionJobState(
          jobId: 'job-1',
          nextState: ComputeJobState.completed,
        );
        expect(coordinator.peers.single.activeJobs, 0);
        expect(
          () => coordinator.transitionJobState(
            jobId: 'job-1',
            nextState: ComputeJobState.running,
          ),
          throwsStateError,
        );
        expect(
          () => coordinator.transitionJobState(
            jobId: 'job-1',
            nextState: ComputeJobState.cancelled,
          ),
          throwsStateError,
        );
        expect(coordinator.jobs.single.state, ComputeJobState.completed);
        expect(coordinator.peers.single.activeJobs, 0);
      },
    );

    test(
      'markPeerOffline rebalances queued/running jobs, preserves terminal history, and projects accurate snapshot',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-b6-4',
          localRole: ComputeSessionRole.coordinator,
        );

        coordinator.ingestPeerAdvertisement(
          _lgplHwAdvertisement(deviceId: 'peer-a'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );
        coordinator.ingestPeerAdvertisement(
          _lgplHwAdvertisement(deviceId: 'peer-b'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );

        coordinator.submitJobs(const [
          ComputeJobRequirement(jobId: 'job-done', preferHardwareLane: true),
          ComputeJobRequirement(jobId: 'job-run', preferHardwareLane: true),
        ]);
        // Tie-breaker picks peer-a for job-done (activeJobs 0->1), peer-b for job-run (activeJobs 0->1).
        // Let's finish job-done on peer-a, then submit job-live onto peer-a (now activeJobs=0).
        expect(coordinator.jobs[0].decision.selectedPeerId, 'peer-a');
        coordinator.transitionJobState(
          jobId: 'job-done',
          nextState: ComputeJobState.completed,
        );
        coordinator.submitJobs(const [
          ComputeJobRequirement(jobId: 'job-live', preferHardwareLane: true),
        ]);
        expect(coordinator.jobs[2].decision.selectedPeerId, 'peer-a');
        coordinator.transitionJobState(
          jobId: 'job-live',
          nextState: ComputeJobState.running,
        );

        // Mark peer-a offline: job-done stays completed on peer-a; job-live falls back locally (peer-b is full).
        final plan = coordinator.markPeerOffline('peer-a');
        expect(plan.directRtcAvailable, isFalse);

        final doneJob = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-done',
        );
        expect(doneJob.state, ComputeJobState.completed);
        expect(doneJob.decision.selectedPeerId, 'peer-a');
        expect(doneJob.reroutedFromPeerId, isNull);

        final liveJob = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-live',
        );
        expect(liveJob.state, ComputeJobState.queued);
        expect(liveJob.reroutedFromPeerId, 'peer-a');
        expect(
          liveJob.decision.executionMode,
          ComputeExecutionMode.localFallback,
        );
        expect(liveJob.decision.selectedLane, 'localCpu');

        final snapshot = coordinator.toScheduleSnapshot();
        expect(snapshot.sessionId, 'sess-b6-4');
        expect(snapshot.directRtcAvailable, isFalse);
        expect(snapshot.connectedPeerCount, 1);
        expect(snapshot.availableRemoteWorkerCount, 1);
        expect(snapshot.completedJobs, 1);
        expect(snapshot.queuedJobs, 2);
        expect(coordinator.toJson()['directRtcAvailable'], isFalse);
      },
    );
  });
}
