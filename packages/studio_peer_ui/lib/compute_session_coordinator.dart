/// Pure-Dart (zero `dart:io`, zero `dart:ffi`, zero Flutter UI) XD10
/// same-session compute lifecycle coordinator.
///
/// Bridges `studio.hwCodecCapability.v1` peer capability advertisements,
/// incremental batch dispatch without over-subscription, monotonic job state
/// transitions with automatic remote slot reclamation, and peer-offline
/// rebalancing while preserving the `directRtcAvailable == false` invariant.
library;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_session_dispatcher.dart';

/// Pure-Dart XD10 same-session compute lifecycle coordinator.
final class ComputeSessionCoordinator {
  ComputeSessionCoordinator({
    required this.sessionId,
    required this.localRole,
    List<ComputePeerCapabilityProfile> initialPeers =
        const <ComputePeerCapabilityProfile>[],
  }) : directRtcAvailable = false {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must not be empty',
      );
    }
    _peers.addAll(initialPeers);
  }

  final String sessionId;
  final ComputeSessionRole localRole;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  final List<ComputePeerCapabilityProfile> _peers =
      <ComputePeerCapabilityProfile>[];
  final List<ComputeDispatchedJob> _jobs = <ComputeDispatchedJob>[];

  List<ComputePeerCapabilityProfile> get peers =>
      List<ComputePeerCapabilityProfile>.unmodifiable(_peers);

  List<ComputeDispatchedJob> get jobs =>
      List<ComputeDispatchedJob>.unmodifiable(_jobs);

  /// Parses and upserts a `studio.hwCodecCapability.v1` advertisement into the
  /// live peer table while preserving the peer's existing in-flight `activeJobs`
  /// count (or clamping to 0 if the peer is marked offline).
  ComputePeerCapabilityProfile ingestPeerAdvertisement(
    Map<String, Object?> advertisement, {
    required bool online,
    required bool acceptsRemoteJobs,
    int maxConcurrentJobs = 1,
  }) {
    final parsed = ComputePeerCapabilityProfile.fromCapabilityAdvertisement(
      advertisement,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      activeJobs: 0,
      maxConcurrentJobs: maxConcurrentJobs,
    );

    final existingIdx = _peers.indexWhere((p) => p.peerId == parsed.peerId);
    final preservedActiveJobs = existingIdx >= 0 && online
        ? _peers[existingIdx].activeJobs
        : 0;

    final updated = ComputePeerCapabilityProfile(
      peerId: parsed.peerId,
      online: parsed.online,
      acceptsRemoteJobs: parsed.acceptsRemoteJobs,
      hasLgplHardwareLane: parsed.hasLgplHardwareLane,
      hasLgplCpuLane: parsed.hasLgplCpuLane,
      gplBlocked: parsed.gplBlocked,
      activeJobs: preservedActiveJobs,
      maxConcurrentJobs: parsed.maxConcurrentJobs,
      realDeviceVerified: parsed.realDeviceVerified,
    );

    if (existingIdx >= 0) {
      _peers[existingIdx] = updated;
    } else {
      _peers.add(updated);
    }
    return updated;
  }

  /// Incrementally dispatches [requirements] on top of current session load,
  /// rejecting duplicate `jobId`s before mutating any state.
  ComputeDispatchPlan submitJobs(List<ComputeJobRequirement> requirements) {
    final seenIds = <String>{for (final j in _jobs) j.requirement.jobId};
    for (final req in requirements) {
      if (req.jobId.trim().isEmpty) {
        throw ArgumentError.value(req.jobId, 'jobId', 'jobId must not be empty');
      }
      if (!seenIds.add(req.jobId)) {
        throw ArgumentError.value(
          req.jobId,
          'jobId',
          'Duplicate jobId in compute session: ${req.jobId}',
        );
      }
    }

    final batchPlan = ComputeSessionDispatcher.dispatchBatch(
      sessionId: sessionId,
      localRole: localRole,
      requirements: requirements,
      peers: _peers,
    );

    _peers
      ..clear()
      ..addAll(batchPlan.updatedPeers);
    _jobs.addAll(batchPlan.jobs);

    return ComputeDispatchPlan(
      sessionId: sessionId,
      localRole: localRole,
      jobs: _jobs,
      updatedPeers: _peers,
    );
  }

  /// Transitions [jobId] monotonically along the job lifecycle and reclaims
  /// one remote peer slot when a `peerOffload` job enters a terminal state.
  ComputeDispatchedJob transitionJobState({
    required String jobId,
    required ComputeJobState nextState,
  }) {
    final idx = _jobs.indexWhere((j) => j.requirement.jobId == jobId);
    if (idx < 0) {
      throw ArgumentError.value(jobId, 'jobId', 'Unknown jobId: $jobId');
    }

    final current = _jobs[idx];
    if (!_isAllowedTransition(current.state, nextState)) {
      throw StateError(
        'Illegal job state transition for $jobId: '
        '${current.state.name} -> ${nextState.name}',
      );
    }

    final updatedJob = ComputeDispatchedJob(
      requirement: current.requirement,
      decision: current.decision,
      state: nextState,
      reroutedFromPeerId: current.reroutedFromPeerId,
    );
    _jobs[idx] = updatedJob;

    final enteringTerminal =
        nextState == ComputeJobState.completed ||
        nextState == ComputeJobState.cancelled;
    if (enteringTerminal &&
        current.decision.executionMode == ComputeExecutionMode.peerOffload &&
        current.decision.selectedPeerId != null) {
      _decrementPeerLoad(current.decision.selectedPeerId!);
    }

    return updatedJob;
  }

  /// Marks [peerId] offline and delegates rebalancing of its queued/running
  /// jobs to [ComputeSessionDispatcher.rebalanceOnPeerOffline], preserving
  /// completed/cancelled history.
  ComputeDispatchPlan markPeerOffline(String peerId) {
    final currentPlan = ComputeDispatchPlan(
      sessionId: sessionId,
      localRole: localRole,
      jobs: _jobs,
      updatedPeers: _peers,
    );
    final rebalanced = ComputeSessionDispatcher.rebalanceOnPeerOffline(
      currentPlan: currentPlan,
      offlinePeerId: peerId,
    );

    _peers
      ..clear()
      ..addAll(rebalanced.updatedPeers);
    _jobs
      ..clear()
      ..addAll(rebalanced.jobs);
    return rebalanced;
  }

  /// Projects the current session state into a read-only
  /// [ComputeSessionScheduleSnapshot] for `ComputeScheduleStatusCard`.
  ComputeSessionScheduleSnapshot toScheduleSnapshot({
    String? customFallbackReason,
  }) => ComputeDispatchPlan(
    sessionId: sessionId,
    localRole: localRole,
    jobs: _jobs,
    updatedPeers: _peers,
  ).toScheduleSnapshot(customFallbackReason: customFallbackReason);

  Map<String, Object?> toJson() => ComputeDispatchPlan(
    sessionId: sessionId,
    localRole: localRole,
    jobs: _jobs,
    updatedPeers: _peers,
  ).toJson();

  static bool _isAllowedTransition(ComputeJobState from, ComputeJobState to) =>
      switch (from) {
        ComputeJobState.queued =>
          to == ComputeJobState.running ||
              to == ComputeJobState.completed ||
              to == ComputeJobState.cancelled,
        ComputeJobState.running =>
          to == ComputeJobState.completed || to == ComputeJobState.cancelled,
        ComputeJobState.completed => false,
        ComputeJobState.cancelled => false,
      };

  void _decrementPeerLoad(String peerId) {
    for (var i = 0; i < _peers.length; i++) {
      final peer = _peers[i];
      if (peer.peerId == peerId) {
        final nextLoad = peer.activeJobs > 0 ? peer.activeJobs - 1 : 0;
        _peers[i] = ComputePeerCapabilityProfile(
          peerId: peer.peerId,
          online: peer.online,
          acceptsRemoteJobs: peer.acceptsRemoteJobs,
          hasLgplHardwareLane: peer.hasLgplHardwareLane,
          hasLgplCpuLane: peer.hasLgplCpuLane,
          gplBlocked: peer.gplBlocked,
          activeJobs: nextLoad,
          maxConcurrentJobs: peer.maxConcurrentJobs,
          realDeviceVerified: peer.realDeviceVerified,
        );
        return;
      }
    }
  }
}
