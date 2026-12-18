/// Pure-Dart standalone XD10 same-session compute peer lease TTL evictor and
/// read-only queued `localFallback` promotion planner.
///
/// Direct RTC candidates remain disabled under hosted network policy
/// (`directRtcAvailable == false` invariant). Never mutates running/terminal
/// jobs during promotion planning.
library;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_session_coordinator.dart';

/// Immutable lease snapshot for a single peer in the compute session.
final class ComputePeerLeaseEntry {
  const ComputePeerLeaseEntry({
    required this.peerId,
    required this.lastSeenMs,
    required this.expiresAtMs,
    required this.expired,
  });

  final String peerId;
  final int lastSeenMs;
  final int expiresAtMs;
  final bool expired;

  Map<String, Object?> toJson() => <String, Object?>{
    'peerId': peerId,
    'lastSeenMs': lastSeenMs,
    'expiresAtMs': expiresAtMs,
    'expired': expired,
  };
}

/// Deterministic result of a single TTL lease sweep.
final class ComputeLeaseSweepResult {
  const ComputeLeaseSweepResult({
    required this.sweptAtMs,
    required this.evictedPeerIds,
    required this.rebalancedJobIds,
    required this.remainingOnlinePeerCount,
  });

  final int sweptAtMs;
  final List<String> evictedPeerIds;
  final List<String> rebalancedJobIds;
  final int remainingOnlinePeerCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'sweptAtMs': sweptAtMs,
    'evictedPeerIds': List<String>.unmodifiable(evictedPeerIds),
    'rebalancedJobIds': List<String>.unmodifiable(rebalancedJobIds),
    'remainingOnlinePeerCount': remainingOnlinePeerCount,
  };
}

/// Read-only promotion plan for queued `localFallback` jobs when remote slots
/// become available.
final class ComputePromotionPlan {
  const ComputePromotionPlan({
    required this.evaluatedAtMs,
    required this.promotableJobIds,
    required this.targetPeerByJobId,
    required this.skippedReasonByJobId,
  });

  final int evaluatedAtMs;
  final List<String> promotableJobIds;
  final Map<String, String> targetPeerByJobId;
  final Map<String, String> skippedReasonByJobId;

  Map<String, Object?> toJson() {
    final sortedTargets = <String, String>{
      for (final key in targetPeerByJobId.keys.toList()..sort())
        key: targetPeerByJobId[key]!,
    };
    final sortedSkipped = <String, String>{
      for (final key in skippedReasonByJobId.keys.toList()..sort())
        key: skippedReasonByJobId[key]!,
    };
    return <String, Object?>{
      'evaluatedAtMs': evaluatedAtMs,
      'promotableJobIds': List<String>.unmodifiable(promotableJobIds),
      'targetPeerByJobId': sortedTargets,
      'skippedReasonByJobId': sortedSkipped,
    };
  }
}

/// Deterministic XD10 peer lease and promotion audit report.
final class ComputePeerLeaseReport {
  const ComputePeerLeaseReport({
    required this.sessionId,
    required this.allPeersRealDeviceVerified,
    required this.leaseTtlMs,
    required this.nowMs,
    required this.activeLeaseCount,
    required this.expiredEvictionCount,
    required this.totalRebalancedJobs,
    required this.leases,
    required this.promotionPlan,
  }) : directRtcAvailable = false,
       verifiedOnLinuxOnly = true;

  static const String schemaId = 'studio.computePeerLease.v1';

  final String sessionId;
  final bool directRtcAvailable;
  final bool verifiedOnLinuxOnly;
  final bool allPeersRealDeviceVerified;
  final int leaseTtlMs;
  final int nowMs;
  final int activeLeaseCount;
  final int expiredEvictionCount;
  final int totalRebalancedJobs;
  final List<ComputePeerLeaseEntry> leases;
  final ComputePromotionPlan promotionPlan;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'allPeersRealDeviceVerified': allPeersRealDeviceVerified,
    'leaseTtlMs': leaseTtlMs,
    'nowMs': nowMs,
    'activeLeaseCount': activeLeaseCount,
    'expiredEvictionCount': expiredEvictionCount,
    'totalRebalancedJobs': totalRebalancedJobs,
    'leases': <Map<String, Object?>>[for (final e in leases) e.toJson()],
    'promotionPlan': promotionPlan.toJson(),
  };
}

/// Pure-Dart XD10 peer lease TTL evictor & read-only queued job promotion
/// planner composed over [ComputeSessionCoordinator].
final class ComputePeerLeaseRebalancer {
  ComputePeerLeaseRebalancer({
    required this.coordinator,
    required this.leaseTtlMs,
    required this.nowMs,
  }) {
    if (leaseTtlMs <= 0) {
      throw ArgumentError.value(
        leaseTtlMs,
        'leaseTtlMs',
        'leaseTtlMs must be positive',
      );
    }
  }

  final ComputeSessionCoordinator coordinator;
  final int leaseTtlMs;
  final int Function() nowMs;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  bool get directRtcAvailable => false;

  final Map<String, int> _lastSeenByPeerId = <String, int>{};
  int _expiredEvictionCount = 0;
  int _totalRebalancedJobs = 0;

  /// Ingests a `studio.hwCodecCapability.v1` advertisement through
  /// [coordinator] and refreshes or clears the peer's lease timestamp.
  ComputePeerCapabilityProfile ingestAdvertisementWithLease(
    Map<String, Object?> advertisement, {
    required bool online,
    required bool acceptsRemoteJobs,
    int maxConcurrentJobs = 1,
  }) {
    final profile = coordinator.ingestPeerAdvertisement(
      advertisement,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      maxConcurrentJobs: maxConcurrentJobs,
    );
    if (profile.online) {
      _lastSeenByPeerId[profile.peerId] = nowMs();
    } else {
      _lastSeenByPeerId.remove(profile.peerId);
    }
    return profile;
  }

  /// Refreshes the lease timestamp for an existing registered peer.
  /// Throws [ArgumentError] on empty or unknown [peerId].
  void recordPeerHeartbeat(String peerId) {
    final normalized = peerId.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(peerId, 'peerId', 'peerId must not be empty');
    }
    final exists = coordinator.peers.any((p) => p.peerId == normalized);
    if (!exists) {
      throw ArgumentError.value(
        peerId,
        'peerId',
        'Unknown peerId in compute session: $normalized',
      );
    }
    final currentNow = nowMs();
    final previous = _lastSeenByPeerId[normalized];
    _lastSeenByPeerId[normalized] =
        previous != null && currentNow < previous ? previous : currentNow;
  }

  /// Evicts all online peers whose lease has strictly exceeded [leaseTtlMs],
  /// delegating job rebalancing to [ComputeSessionCoordinator.markPeerOffline].
  ComputeLeaseSweepResult sweepExpiredPeers() {
    final now = nowMs();
    final onlinePeerIds = <String>[
      for (final peer in coordinator.peers)
        if (peer.online && _lastSeenByPeerId.containsKey(peer.peerId))
          peer.peerId,
    ]..sort();

    final evicted = <String>[];
    final rebalanced = <String>{};

    for (final peerId in onlinePeerIds) {
      final lastSeen = _lastSeenByPeerId[peerId]!;
      final elapsed = now >= lastSeen ? now - lastSeen : 0;
      if (elapsed <= leaseTtlMs) {
        continue;
      }

      final preAffectedIds = <String>{
        for (final job in coordinator.jobs)
          if (job.decision.executionMode == ComputeExecutionMode.peerOffload &&
              job.decision.selectedPeerId == peerId &&
              (job.state == ComputeJobState.queued ||
                  job.state == ComputeJobState.running))
            job.requirement.jobId,
      };

      coordinator.markPeerOffline(peerId);
      _lastSeenByPeerId.remove(peerId);
      evicted.add(peerId);
      _expiredEvictionCount += 1;

      for (final job in coordinator.jobs) {
        if (preAffectedIds.contains(job.requirement.jobId) &&
            job.reroutedFromPeerId == peerId) {
          rebalanced.add(job.requirement.jobId);
        }
      }
    }

    final sortedRebalanced = rebalanced.toList()..sort();
    _totalRebalancedJobs += sortedRebalanced.length;

    final remainingOnline = coordinator.peers.where((p) => p.online).length;
    return ComputeLeaseSweepResult(
      sweptAtMs: now,
      evictedPeerIds: List<String>.unmodifiable(evicted),
      rebalancedJobIds: List<String>.unmodifiable(sortedRebalanced),
      remainingOnlinePeerCount: remainingOnline,
    );
  }

  /// Computes a read-only, non-disruptive promotion plan for `queued` jobs
  /// currently in `localFallback` without mutating [coordinator].
  ComputePromotionPlan computePromotionPlan() {
    final now = nowMs();
    final virtualPeers = <ComputePeerCapabilityProfile>[
      for (final p in coordinator.peers) p,
    ];

    final promotable = <String>[];
    final targetByJob = <String, String>{};
    final skippedByJob = <String, String>{};

    for (final job in coordinator.jobs) {
      final jobId = job.requirement.jobId;
      if (job.state != ComputeJobState.queued) {
        skippedByJob[jobId] = 'job_state_${job.state.name}_not_interruptible';
        continue;
      }
      if (job.decision.executionMode != ComputeExecutionMode.localFallback) {
        skippedByJob[jobId] = 'already_peer_offload';
        continue;
      }

      final decision = ComputeCapabilityRouter.routeJob(
        localRole: coordinator.localRole,
        requirement: job.requirement,
        peers: virtualPeers,
      );

      if (decision.executionMode == ComputeExecutionMode.peerOffload &&
          decision.selectedPeerId != null) {
        final targetId = decision.selectedPeerId!;
        promotable.add(jobId);
        targetByJob[jobId] = targetId;
        final idx = virtualPeers.indexWhere((p) => p.peerId == targetId);
        if (idx >= 0) {
          final peer = virtualPeers[idx];
          virtualPeers[idx] = ComputePeerCapabilityProfile(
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
        }
      } else {
        skippedByJob[jobId] =
            decision.fallbackCode?.name ?? 'no_available_remote_slot';
      }
    }

    return ComputePromotionPlan(
      evaluatedAtMs: now,
      promotableJobIds: List<String>.unmodifiable(promotable),
      targetPeerByJobId: Map<String, String>.unmodifiable(targetByJob),
      skippedReasonByJobId: Map<String, String>.unmodifiable(skippedByJob),
    );
  }

  /// Builds a deterministic audit report of active leases and promotion plan.
  ComputePeerLeaseReport buildReport() {
    final now = nowMs();
    final sortedPeerIds = _lastSeenByPeerId.keys.toList()..sort();
    final leaseEntries = <ComputePeerLeaseEntry>[];
    for (final peerId in sortedPeerIds) {
      final lastSeen = _lastSeenByPeerId[peerId]!;
      final elapsed = now >= lastSeen ? now - lastSeen : 0;
      leaseEntries.add(
        ComputePeerLeaseEntry(
          peerId: peerId,
          lastSeenMs: lastSeen,
          expiresAtMs: lastSeen + leaseTtlMs,
          expired: elapsed > leaseTtlMs,
        ),
      );
    }

    final onlinePeers = coordinator.peers.where((p) => p.online).toList();
    final allVerified =
        onlinePeers.isNotEmpty &&
        onlinePeers.every((p) => p.realDeviceVerified);

    return ComputePeerLeaseReport(
      sessionId: coordinator.sessionId,
      allPeersRealDeviceVerified: allVerified,
      leaseTtlMs: leaseTtlMs,
      nowMs: now,
      activeLeaseCount: leaseEntries.where((e) => !e.expired).length,
      expiredEvictionCount: _expiredEvictionCount,
      totalRebalancedJobs: _totalRebalancedJobs,
      leases: List<ComputePeerLeaseEntry>.unmodifiable(leaseEntries),
      promotionPlan: computePromotionPlan(),
    );
  }
}
