/// Pure-Dart Web-safe XD10 same-session multi-workload priority & global slot
/// scheduler (`studio.computeSessionMultiWorkloadSchedule.v1`).
///
/// Sorts concurrent workloads deterministically by
/// `(priority, submissionOrder, workloadId)`, delegates per-workload chunking
/// and routing to [ComputeWorkloadPartitionPlanner.plan], and carries forward
/// cumulative remote peer slot consumption (`activeJobs`) across workloads so
/// higher-priority workloads claim healthy LGPL peers first without ever
/// oversubscribing any peer's `maxConcurrentJobs` budget.
///
/// Honesty invariants:
/// - `directRtcAvailable == false` (direct RTC candidates remain unavailable
///   under hosted network policy; never retried or bypassed).
/// - `verifiedOnLinuxOnly == true`
/// - `sixPlatformHardwareVerified == false`
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_workload_partition_planner.dart';

/// Priority tiers for concurrent XD10 compute workloads in a single session.
enum ComputeWorkloadPriority { critical, high, normal, background }

/// Immutable prioritized workload specification for multi-workload scheduling.
final class ComputePrioritizedWorkloadSpec {
  const ComputePrioritizedWorkloadSpec({
    required this.priority,
    required this.submissionOrder,
    required this.request,
  });

  final ComputeWorkloadPriority priority;
  final int submissionOrder;
  final ComputeWorkloadPartitionRequest request;

  Map<String, Object?> toJson() => <String, Object?>{
    'priority': priority.name,
    'submissionOrder': submissionOrder,
    'workloadId': request.workloadId,
    'kind': request.kind.name,
    'totalDurationUs': request.totalDurationUs,
    'targetChunkDurationUs': request.targetChunkDurationUs,
    'minChunkDurationUs': request.minChunkDurationUs,
    'maxChunks': request.maxChunks,
  };
}

/// Immutable scheduled entry for a single workload within a session schedule.
final class ComputeScheduledWorkloadEntry {
  const ComputeScheduledWorkloadEntry({
    required this.dispatchRank,
    required this.priority,
    required this.submissionOrder,
    required this.partitionPlan,
    required this.remoteChunkCount,
    required this.localFallbackChunkCount,
  });

  final int dispatchRank;
  final ComputeWorkloadPriority priority;
  final int submissionOrder;
  final ComputeWorkloadPartitionPlan partitionPlan;
  final int remoteChunkCount;
  final int localFallbackChunkCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'dispatchRank': dispatchRank,
    'priority': priority.name,
    'submissionOrder': submissionOrder,
    'remoteChunkCount': remoteChunkCount,
    'localFallbackChunkCount': localFallbackChunkCount,
    'partitionPlan': partitionPlan.toJson(),
  };
}

/// Immutable XD10 multi-workload priority & global slot schedule
/// (`studio.computeSessionMultiWorkloadSchedule.v1`).
final class ComputeSessionMultiWorkloadSchedule {
  ComputeSessionMultiWorkloadSchedule({
    required this.sessionId,
    required this.localRole,
    required List<ComputeScheduledWorkloadEntry> scheduledWorkloads,
    required Map<String, int> peerSlotUsageByPeerId,
    required this.totalWorkloadCount,
    required this.totalChunkCount,
    required this.totalRemoteChunkCount,
    required this.totalLocalFallbackChunkCount,
    required this.scheduleSha256,
  }) : scheduledWorkloads = List<ComputeScheduledWorkloadEntry>.unmodifiable(
         scheduledWorkloads,
       ),
       peerSlotUsageByPeerId = Map<String, int>.unmodifiable(
         peerSlotUsageByPeerId,
       ),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true,
       sixPlatformHardwareVerified = false;

  static const String schemaId =
      'studio.computeSessionMultiWorkloadSchedule.v1';

  final String sessionId;
  final ComputeSessionRole localRole;
  final List<ComputeScheduledWorkloadEntry> scheduledWorkloads;
  final Map<String, int> peerSlotUsageByPeerId;
  final int totalWorkloadCount;
  final int totalChunkCount;
  final int totalRemoteChunkCount;
  final int totalLocalFallbackChunkCount;
  final String scheduleSha256;

  /// Hard-locked honesty invariants.
  final bool directRtcAvailable;
  final bool verifiedOnLinuxOnly;
  final bool sixPlatformHardwareVerified;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaId': schemaId,
    'sessionId': sessionId,
    'localRole': localRole.name,
    'scheduledWorkloads': scheduledWorkloads
        .map((e) => e.toJson())
        .toList(growable: false),
    'peerSlotUsageByPeerId': peerSlotUsageByPeerId,
    'totalWorkloadCount': totalWorkloadCount,
    'totalChunkCount': totalChunkCount,
    'totalRemoteChunkCount': totalRemoteChunkCount,
    'totalLocalFallbackChunkCount': totalLocalFallbackChunkCount,
    'scheduleSha256': scheduleSha256,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
  };
}

/// Deterministic multi-workload priority & global slot scheduler for XD10.
abstract final class ComputeSessionMultiWorkloadScheduler {
  static ComputeSessionMultiWorkloadSchedule schedule({
    required String sessionId,
    required ComputeSessionRole localRole,
    required List<ComputePeerCapabilityProfile> peers,
    required List<ComputePrioritizedWorkloadSpec> workloads,
  }) {
    final trimmedSessionId = sessionId.trim();
    if (trimmedSessionId.isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must not be empty',
      );
    }
    if (workloads.isEmpty) {
      throw ArgumentError.value(
        workloads,
        'workloads',
        'workloads must not be empty',
      );
    }

    final seenWorkloadIds = <String>{};
    for (final spec in workloads) {
      final wid = spec.request.workloadId.trim();
      if (wid.isEmpty) {
        throw ArgumentError.value(
          spec.request.workloadId,
          'workloads',
          'workloadId must not be empty',
        );
      }
      if (!seenWorkloadIds.add(wid)) {
        throw ArgumentError.value(
          spec.request.workloadId,
          'workloads',
          'duplicate workloadId in workloads',
        );
      }
      if (spec.submissionOrder < 0) {
        throw ArgumentError.value(
          spec.submissionOrder,
          'workloads',
          'submissionOrder must be >= 0 for workload $wid',
        );
      }
    }

    final seenPeerIds = <String>{};
    final activeLoadByPeerId = <String, int>{};
    for (final peer in peers) {
      final pid = peer.peerId.trim();
      if (pid.isEmpty) {
        throw ArgumentError.value(
          peer.peerId,
          'peers',
          'peerId must not be empty',
        );
      }
      if (!seenPeerIds.add(pid)) {
        throw ArgumentError.value(
          peer.peerId,
          'peers',
          'duplicate peerId in peers',
        );
      }
      if (peer.activeJobs < 0 || peer.maxConcurrentJobs <= 0) {
        throw ArgumentError.value(
          peer.peerId,
          'peers',
          'invalid slot bounds for peer ${peer.peerId}: '
              'activeJobs=${peer.activeJobs}, '
              'maxConcurrentJobs=${peer.maxConcurrentJobs}',
        );
      }
      activeLoadByPeerId[pid] = peer.activeJobs;
    }

    final orderedSpecs = List<ComputePrioritizedWorkloadSpec>.of(workloads)
      ..sort((a, b) {
        final byPriority = a.priority.index.compareTo(b.priority.index);
        if (byPriority != 0) {
          return byPriority;
        }
        final byOrder = a.submissionOrder.compareTo(b.submissionOrder);
        if (byOrder != 0) {
          return byOrder;
        }
        return a.request.workloadId.trim().compareTo(
          b.request.workloadId.trim(),
        );
      });

    final scheduledEntries = <ComputeScheduledWorkloadEntry>[];
    var totalChunkCount = 0;
    var totalRemoteChunkCount = 0;
    var totalLocalFallbackChunkCount = 0;

    for (var rank = 0; rank < orderedSpecs.length; rank++) {
      final spec = orderedSpecs[rank];
      final currentPeers = <ComputePeerCapabilityProfile>[
        for (final peer in peers)
          ComputePeerCapabilityProfile(
            peerId: peer.peerId,
            online: peer.online,
            acceptsRemoteJobs: peer.acceptsRemoteJobs,
            hasLgplHardwareLane: peer.hasLgplHardwareLane,
            hasLgplCpuLane: peer.hasLgplCpuLane,
            gplBlocked: peer.gplBlocked,
            activeJobs: activeLoadByPeerId[peer.peerId.trim()]!,
            maxConcurrentJobs: peer.maxConcurrentJobs,
            realDeviceVerified: peer.realDeviceVerified,
          ),
      ];

      final plan = ComputeWorkloadPartitionPlanner.plan(
        sessionId: trimmedSessionId,
        localRole: localRole,
        peers: currentPeers,
        request: spec.request,
      );

      var remoteChunks = 0;
      var localFallbackChunks = 0;
      for (final chunk in plan.chunks) {
        if (chunk.decision.executionMode == ComputeExecutionMode.peerOffload &&
            chunk.decision.selectedPeerId != null) {
          final targetId = chunk.decision.selectedPeerId!.trim();
          activeLoadByPeerId[targetId] =
              (activeLoadByPeerId[targetId] ?? 0) + 1;
          remoteChunks += 1;
        } else {
          localFallbackChunks += 1;
        }
      }

      totalChunkCount += plan.chunks.length;
      totalRemoteChunkCount += remoteChunks;
      totalLocalFallbackChunkCount += localFallbackChunks;

      scheduledEntries.add(
        ComputeScheduledWorkloadEntry(
          dispatchRank: rank,
          priority: spec.priority,
          submissionOrder: spec.submissionOrder,
          partitionPlan: plan,
          remoteChunkCount: remoteChunks,
          localFallbackChunkCount: localFallbackChunks,
        ),
      );
    }

    final sortedPeerIds = activeLoadByPeerId.keys.toList(growable: false)
      ..sort();
    final orderedPeerUsage = <String, int>{
      for (final pid in sortedPeerIds) pid: activeLoadByPeerId[pid]!,
    };

    final canonicalPayload = <String, Object?>{
      'schemaId': ComputeSessionMultiWorkloadSchedule.schemaId,
      'sessionId': trimmedSessionId,
      'localRole': localRole.name,
      'scheduledWorkloads': scheduledEntries
          .map((e) => e.toJson())
          .toList(growable: false),
      'peerSlotUsageByPeerId': orderedPeerUsage,
      'totalWorkloadCount': scheduledEntries.length,
      'totalChunkCount': totalChunkCount,
      'totalRemoteChunkCount': totalRemoteChunkCount,
      'totalLocalFallbackChunkCount': totalLocalFallbackChunkCount,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final scheduleSha256 = crypto.sha256
        .convert(utf8.encode(jsonEncode(canonicalPayload)))
        .toString();

    return ComputeSessionMultiWorkloadSchedule(
      sessionId: trimmedSessionId,
      localRole: localRole,
      scheduledWorkloads: scheduledEntries,
      peerSlotUsageByPeerId: orderedPeerUsage,
      totalWorkloadCount: scheduledEntries.length,
      totalChunkCount: totalChunkCount,
      totalRemoteChunkCount: totalRemoteChunkCount,
      totalLocalFallbackChunkCount: totalLocalFallbackChunkCount,
      scheduleSha256: scheduleSha256,
    );
  }
}
