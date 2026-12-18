/// Pure-Dart (zero `dart:io`, zero `dart:ffi`, zero Flutter UI) XD10
/// same-session batch compute dispatcher and peer-offline rebalancer.
///
/// Prevents peer over-subscription during batch dispatch, honestly rebalances
/// queued/running jobs when a peer goes offline without touching completed or
/// cancelled history, and projects directly to [ComputeSessionScheduleSnapshot]
/// while preserving the `directRtcAvailable == false` invariant.
library;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';

/// Immutable dispatched job entry inside a [ComputeDispatchPlan].
final class ComputeDispatchedJob {
  const ComputeDispatchedJob({
    required this.requirement,
    required this.decision,
    this.state = ComputeJobState.queued,
    this.reroutedFromPeerId,
  });

  final ComputeJobRequirement requirement;
  final ComputeRoutingDecision decision;
  final ComputeJobState state;
  final String? reroutedFromPeerId;

  ComputeScheduledJobView toScheduledJobView() => ComputeScheduledJobView(
    jobId: requirement.jobId,
    state: state,
    assignedPeerId: decision.selectedPeerId,
    lane: decision.selectedLane,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'jobId': requirement.jobId,
    'state': state.name,
    'reroutedFromPeerId': reroutedFromPeerId,
    'decision': decision.toJson(),
  };
}

/// Immutable result of XD10 batch compute dispatch or offline rebalancing.
final class ComputeDispatchPlan {
  ComputeDispatchPlan({
    required this.sessionId,
    required this.localRole,
    required List<ComputeDispatchedJob> jobs,
    required List<ComputePeerCapabilityProfile> updatedPeers,
  }) : jobs = List<ComputeDispatchedJob>.unmodifiable(jobs),
       updatedPeers = List<ComputePeerCapabilityProfile>.unmodifiable(
         updatedPeers,
       ),
       directRtcAvailable = false;

  final String sessionId;
  final ComputeSessionRole localRole;
  final List<ComputeDispatchedJob> jobs;
  final List<ComputePeerCapabilityProfile> updatedPeers;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  /// Projects this dispatch plan into a read-only
  /// [ComputeSessionScheduleSnapshot] consumable by `ComputeScheduleStatusCard`.
  ComputeSessionScheduleSnapshot toScheduleSnapshot({
    String? customFallbackReason,
  }) {
    final connectedPeers = updatedPeers.where((p) => p.online).length;
    final availableWorkers = updatedPeers
        .where((p) => p.online && p.acceptsRemoteJobs && !p.gplBlocked)
        .length;
    return ComputeSessionScheduleSnapshot.fromJobs(
      sessionId: sessionId,
      localRole: localRole,
      connectedPeerCount: connectedPeers,
      availableRemoteWorkerCount: availableWorkers,
      jobs: [for (final job in jobs) job.toScheduledJobView()],
      customFallbackReason: customFallbackReason,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'sessionId': sessionId,
    'localRole': localRole.name,
    'directRtcAvailable': directRtcAvailable,
    'jobs': [for (final job in jobs) job.toJson()],
    'snapshot': toScheduleSnapshot().toJson(),
  };
}

/// Pure-Dart XD10 same-session batch compute dispatcher and offline rebalancer.
final class ComputeSessionDispatcher {
  const ComputeSessionDispatcher._();

  /// Sequentially routes [requirements] while incrementing the selected peer's
  /// `activeJobs` in a local copy so no peer ever exceeds `maxConcurrentJobs`.
  static ComputeDispatchPlan dispatchBatch({
    required String sessionId,
    required ComputeSessionRole localRole,
    required List<ComputeJobRequirement> requirements,
    required List<ComputePeerCapabilityProfile> peers,
  }) {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must not be empty',
      );
    }

    final workingPeers = List<ComputePeerCapabilityProfile>.of(peers);
    final dispatched = <ComputeDispatchedJob>[];

    for (final req in requirements) {
      final decision = ComputeCapabilityRouter.routeJob(
        localRole: localRole,
        requirement: req,
        peers: workingPeers,
      );
      if (decision.executionMode == ComputeExecutionMode.peerOffload &&
          decision.selectedPeerId != null) {
        _incrementPeerLoad(workingPeers, decision.selectedPeerId!);
      }
      dispatched.add(
        ComputeDispatchedJob(
          requirement: req,
          decision: decision,
          state: ComputeJobState.queued,
        ),
      );
    }

    return ComputeDispatchPlan(
      sessionId: sessionId,
      localRole: localRole,
      jobs: dispatched,
      updatedPeers: workingPeers,
    );
  }

  /// Marks [offlinePeerId] offline and re-routes its `queued` / `running` jobs
  /// onto remaining online LGPL-compliant peers (or honestly falls back to
  /// `localCpu`), leaving `completed` / `cancelled` jobs untouched.
  static ComputeDispatchPlan rebalanceOnPeerOffline({
    required ComputeDispatchPlan currentPlan,
    required String offlinePeerId,
  }) {
    if (offlinePeerId.trim().isEmpty) {
      throw ArgumentError.value(
        offlinePeerId,
        'offlinePeerId',
        'offlinePeerId must not be empty',
      );
    }

    final workingPeers = [
      for (final peer in currentPlan.updatedPeers)
        peer.peerId == offlinePeerId
            ? ComputePeerCapabilityProfile(
                peerId: peer.peerId,
                online: false,
                acceptsRemoteJobs: peer.acceptsRemoteJobs,
                hasLgplHardwareLane: peer.hasLgplHardwareLane,
                hasLgplCpuLane: peer.hasLgplCpuLane,
                gplBlocked: peer.gplBlocked,
                activeJobs: 0,
                maxConcurrentJobs: peer.maxConcurrentJobs,
                realDeviceVerified: peer.realDeviceVerified,
              )
            : peer,
    ];

    final rebalancedJobs = <ComputeDispatchedJob>[];

    for (final job in currentPlan.jobs) {
      final isTerminal =
          job.state == ComputeJobState.completed ||
          job.state == ComputeJobState.cancelled;
      final assignedToOffline = job.decision.selectedPeerId == offlinePeerId;

      if (isTerminal || !assignedToOffline) {
        rebalancedJobs.add(job);
        continue;
      }

      final decision = ComputeCapabilityRouter.routeJob(
        localRole: currentPlan.localRole,
        requirement: job.requirement,
        peers: workingPeers,
      );
      if (decision.executionMode == ComputeExecutionMode.peerOffload &&
          decision.selectedPeerId != null) {
        _incrementPeerLoad(workingPeers, decision.selectedPeerId!);
      }
      rebalancedJobs.add(
        ComputeDispatchedJob(
          requirement: job.requirement,
          decision: decision,
          state: ComputeJobState.queued,
          reroutedFromPeerId: offlinePeerId,
        ),
      );
    }

    return ComputeDispatchPlan(
      sessionId: currentPlan.sessionId,
      localRole: currentPlan.localRole,
      jobs: rebalancedJobs,
      updatedPeers: workingPeers,
    );
  }

  static void _incrementPeerLoad(
    List<ComputePeerCapabilityProfile> peers,
    String peerId,
  ) {
    for (var i = 0; i < peers.length; i++) {
      final peer = peers[i];
      if (peer.peerId == peerId) {
        peers[i] = ComputePeerCapabilityProfile(
          peerId: peer.peerId,
          online: peer.online,
          acceptsRemoteJobs: peer.acceptsRemoteJobs,
          hasLgplHardwareLane: peer.hasLgplHardwareLane,
          hasLgplCpuLane: peer.hasLgplCpuLane,
          gplBlocked: peer.gplBlocked,
          activeJobs: peer.activeJobs + 1,
          maxConcurrentJobs: peer.maxConcurrentJobs,
          realDeviceVerified: peer.realDeviceVerified,
        );
        return;
      }
    }
  }
}
