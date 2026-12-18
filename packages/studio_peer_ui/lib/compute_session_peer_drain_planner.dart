/// Pure-Dart Web-safe XD10 same-session peer drain & pending-chunk evacuation
/// planner (`studio.computeSessionPeerDrainPlan.v1`).
///
/// Orthogonal to [ComputeChunkRetryOrchestrator] (which retries failed chunks)
/// and [ComputeWorkloadExecutionFinalizer] (which seals completed receipts),
/// this planner safely evacuates in-flight `pending` chunks assigned to
/// explicitly draining, offline, non-accepting, GPL-blocked, or missing peers
/// while preserving completed chunks and healthy-peer pending slot budgets.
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
import 'compute_workload_chunk_assembler.dart';
import 'compute_workload_partition_planner.dart';

/// Reason why a peer's in-flight `pending` chunks are being evacuated.
enum ComputePeerDrainReason {
  explicitDrain,
  peerOffline,
  peerNotAcceptingJobs,
  peerGplBlocked,
  peerMissingFromSnapshot,
}

/// Immutable evacuation decision for a single `pending` chunk.
final class ComputePeerDrainEvacuation {
  const ComputePeerDrainEvacuation({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.sourcePeerId,
    required this.drainReason,
    required this.decision,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final String sourcePeerId;
  final ComputePeerDrainReason drainReason;
  final ComputeRoutingDecision decision;

  int get durationUs => endUs - startUs;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'jobId': jobId,
    'startUs': startUs,
    'endUs': endUs,
    'durationUs': durationUs,
    'sourcePeerId': sourcePeerId,
    'drainReason': drainReason.name,
    'decision': decision.toJson(),
  };
}

/// Immutable XD10 peer drain & pending-chunk evacuation plan
/// (`studio.computeSessionPeerDrainPlan.v1`).
final class ComputeSessionPeerDrainPlan {
  ComputeSessionPeerDrainPlan({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.localRole,
    required List<String> drainedPeerIds,
    required List<ComputePeerDrainEvacuation> evacuatedAssignments,
    required this.reassignedToHealthyPeerCount,
    required this.evacuatedToLocalFallbackCount,
    required this.preservedCompletedChunkCount,
    required this.unaffectedPendingChunkCount,
    required this.skippedFailedChunkCount,
    required this.planSha256,
  }) : drainedPeerIds = List<String>.unmodifiable(drainedPeerIds),
       evacuatedAssignments = List<ComputePeerDrainEvacuation>.unmodifiable(
         evacuatedAssignments,
       ),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true,
       sixPlatformHardwareVerified = false;

  static const String schemaId = 'studio.computeSessionPeerDrainPlan.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeSessionRole localRole;
  final List<String> drainedPeerIds;
  final List<ComputePeerDrainEvacuation> evacuatedAssignments;
  final int reassignedToHealthyPeerCount;
  final int evacuatedToLocalFallbackCount;
  final int preservedCompletedChunkCount;
  final int unaffectedPendingChunkCount;
  final int skippedFailedChunkCount;
  final String planSha256;

  /// Hard-locked honesty invariants.
  final bool directRtcAvailable;
  final bool verifiedOnLinuxOnly;
  final bool sixPlatformHardwareVerified;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaId': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'localRole': localRole.name,
    'drainedPeerIds': drainedPeerIds,
    'evacuatedAssignments': evacuatedAssignments
        .map((e) => e.toJson())
        .toList(growable: false),
    'reassignedToHealthyPeerCount': reassignedToHealthyPeerCount,
    'evacuatedToLocalFallbackCount': evacuatedToLocalFallbackCount,
    'preservedCompletedChunkCount': preservedCompletedChunkCount,
    'unaffectedPendingChunkCount': unaffectedPendingChunkCount,
    'skippedFailedChunkCount': skippedFailedChunkCount,
    'planSha256': planSha256,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
  };
}

/// Deterministic planner for evacuating in-flight `pending` chunks from
/// draining, offline, non-accepting, GPL-blocked, or missing peers.
abstract final class ComputeSessionPeerDrainPlanner {
  static ComputeSessionPeerDrainPlan planDrain({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required ComputeWorkloadAssemblyReport assemblyReport,
    required List<ComputePeerCapabilityProfile> availablePeers,
    Set<String> explicitDrainPeerIds = const <String>{},
    bool evacuateOfflineOrIneligiblePeers = true,
    ComputeSessionRole? localRoleOverride,
  }) {
    _validateCrossArtifactAlignment(partitionPlan, assemblyReport);

    final normalizedExplicitDrains = <String>{};
    for (final rawId in explicitDrainPeerIds) {
      final trimmed = rawId.trim();
      if (trimmed.isEmpty) {
        throw ArgumentError.value(
          rawId,
          'explicitDrainPeerIds',
          'explicit drain peerId must not be empty',
        );
      }
      normalizedExplicitDrains.add(trimmed);
    }

    final peersById = <String, ComputePeerCapabilityProfile>{};
    final baseActiveLoadByPeerId = <String, int>{};
    for (final peer in availablePeers) {
      final trimmedId = peer.peerId.trim();
      if (trimmedId.isEmpty) {
        throw ArgumentError.value(
          peer.peerId,
          'availablePeers',
          'peerId must not be empty',
        );
      }
      if (peersById.containsKey(trimmedId)) {
        throw ArgumentError.value(
          peer.peerId,
          'availablePeers',
          'duplicate peerId in availablePeers',
        );
      }
      if (peer.activeJobs < 0 || peer.maxConcurrentJobs <= 0) {
        throw ArgumentError.value(
          peer.peerId,
          'availablePeers',
          'invalid slot bounds for peer ${peer.peerId}: '
              'activeJobs=${peer.activeJobs}, '
              'maxConcurrentJobs=${peer.maxConcurrentJobs}',
        );
      }
      peersById[trimmedId] = peer;
      baseActiveLoadByPeerId[trimmedId] = peer.activeJobs;
    }

    final plannedByJobId = <String, ComputeWorkloadChunkAssignment>{};
    for (final chunk in partitionPlan.chunks) {
      if (plannedByJobId.containsKey(chunk.jobId)) {
        throw ArgumentError.value(
          chunk.jobId,
          'partitionPlan.chunks',
          'duplicate jobId in partitionPlan',
        );
      }
      plannedByJobId[chunk.jobId] = chunk;
    }

    final orderedRecords = List<ComputeChunkArtifactRecord>.of(
      assemblyReport.chunks,
    )..sort((a, b) => a.chunkIndex.compareTo(b.chunkIndex));

    // Pass 1: classify each chunk and determine which peers are draining,
    // while reserving existing pending slots on healthy non-draining peers.
    final activeLoadByPeerId = Map<String, int>.of(baseActiveLoadByPeerId);
    final drainedPeerSet = <String>{...normalizedExplicitDrains};
    final pendingToEvacuate =
        <
          ({
            ComputeChunkArtifactRecord record,
            ComputeWorkloadChunkAssignment planned,
            String sourcePeerId,
            ComputePeerDrainReason reason,
          })
        >[];

    var preservedCompletedChunkCount = 0;
    var unaffectedPendingChunkCount = 0;
    var skippedFailedChunkCount = 0;

    for (final record in orderedRecords) {
      final planned = plannedByJobId[record.jobId];
      if (planned == null) {
        throw ArgumentError.value(
          record.jobId,
          'assemblyReport.chunks',
          'unregistered chunk jobId in assemblyReport',
        );
      }
      if (record.chunkIndex != planned.chunkIndex ||
          record.startUs != planned.startUs ||
          record.endUs != planned.endUs) {
        throw ArgumentError(
          'chunk range mismatch for ${record.jobId}: '
          'plan=[${planned.chunkIndex}:${planned.startUs}..${planned.endUs}] vs '
          'report=[${record.chunkIndex}:${record.startUs}..${record.endUs}]',
        );
      }

      if (record.state == ComputeChunkAssemblyState.completed) {
        preservedCompletedChunkCount += 1;
        continue;
      }
      if (record.state == ComputeChunkAssemblyState.failed) {
        skippedFailedChunkCount += 1;
        continue;
      }

      // Pending chunk: check assigned peer.
      final assignedPeerId = planned.decision.selectedPeerId?.trim();
      if (assignedPeerId == null || assignedPeerId.isEmpty) {
        // Already localFallback pending; unaffected.
        unaffectedPendingChunkCount += 1;
        continue;
      }

      final drainReason = _classifyDrainReason(
        peerId: assignedPeerId,
        explicitDrainPeerIds: normalizedExplicitDrains,
        peersById: peersById,
        evacuateOfflineOrIneligiblePeers: evacuateOfflineOrIneligiblePeers,
      );

      if (drainReason != null) {
        drainedPeerSet.add(assignedPeerId);
        pendingToEvacuate.add((
          record: record,
          planned: planned,
          sourcePeerId: assignedPeerId,
          reason: drainReason,
        ));
      } else {
        unaffectedPendingChunkCount += 1;
        // Reserve this in-flight pending slot on the healthy peer so evacuations
        // never overload its maxConcurrentJobs budget.
        final current = activeLoadByPeerId[assignedPeerId] ?? 0;
        activeLoadByPeerId[assignedPeerId] = current + 1;
      }
    }

    // Pass 2: route evacuated pending chunks across healthy non-draining peers.
    final effectiveRole = localRoleOverride ?? partitionPlan.localRole;
    final evacuatedAssignments = <ComputePeerDrainEvacuation>[];
    var reassignedToHealthyPeerCount = 0;
    var evacuatedToLocalFallbackCount = 0;

    for (final item in pendingToEvacuate) {
      final candidatePeers = <ComputePeerCapabilityProfile>[
        for (final peer in availablePeers)
          if (!drainedPeerSet.contains(peer.peerId.trim()))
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

      final decision = ComputeCapabilityRouter.routeJob(
        localRole: effectiveRole,
        requirement: item.planned.requirement,
        peers: candidatePeers,
      );

      if (decision.executionMode == ComputeExecutionMode.peerOffload &&
          decision.selectedPeerId != null) {
        final targetId = decision.selectedPeerId!.trim();
        activeLoadByPeerId[targetId] = (activeLoadByPeerId[targetId] ?? 0) + 1;
        reassignedToHealthyPeerCount += 1;
      } else {
        evacuatedToLocalFallbackCount += 1;
      }

      evacuatedAssignments.add(
        ComputePeerDrainEvacuation(
          chunkIndex: item.record.chunkIndex,
          jobId: item.record.jobId,
          startUs: item.record.startUs,
          endUs: item.record.endUs,
          sourcePeerId: item.sourcePeerId,
          drainReason: item.reason,
          decision: decision,
        ),
      );
    }

    final sortedDrainedPeers = drainedPeerSet.toList(growable: false)..sort();

    final canonicalPayload = <String, Object?>{
      'schemaId': ComputeSessionPeerDrainPlan.schemaId,
      'sessionId': partitionPlan.sessionId,
      'workloadId': partitionPlan.workloadId,
      'kind': partitionPlan.kind.name,
      'localRole': effectiveRole.name,
      'drainedPeerIds': sortedDrainedPeers,
      'evacuatedAssignments': evacuatedAssignments
          .map((e) => e.toJson())
          .toList(growable: false),
      'reassignedToHealthyPeerCount': reassignedToHealthyPeerCount,
      'evacuatedToLocalFallbackCount': evacuatedToLocalFallbackCount,
      'preservedCompletedChunkCount': preservedCompletedChunkCount,
      'unaffectedPendingChunkCount': unaffectedPendingChunkCount,
      'skippedFailedChunkCount': skippedFailedChunkCount,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final planSha256 = crypto.sha256
        .convert(utf8.encode(jsonEncode(canonicalPayload)))
        .toString();

    return ComputeSessionPeerDrainPlan(
      sessionId: partitionPlan.sessionId,
      workloadId: partitionPlan.workloadId,
      kind: partitionPlan.kind,
      localRole: effectiveRole,
      drainedPeerIds: sortedDrainedPeers,
      evacuatedAssignments: evacuatedAssignments,
      reassignedToHealthyPeerCount: reassignedToHealthyPeerCount,
      evacuatedToLocalFallbackCount: evacuatedToLocalFallbackCount,
      preservedCompletedChunkCount: preservedCompletedChunkCount,
      unaffectedPendingChunkCount: unaffectedPendingChunkCount,
      skippedFailedChunkCount: skippedFailedChunkCount,
      planSha256: planSha256,
    );
  }

  static ComputePeerDrainReason? _classifyDrainReason({
    required String peerId,
    required Set<String> explicitDrainPeerIds,
    required Map<String, ComputePeerCapabilityProfile> peersById,
    required bool evacuateOfflineOrIneligiblePeers,
  }) {
    if (explicitDrainPeerIds.contains(peerId)) {
      return ComputePeerDrainReason.explicitDrain;
    }
    if (!evacuateOfflineOrIneligiblePeers) {
      return null;
    }
    final peer = peersById[peerId];
    if (peer == null) {
      return ComputePeerDrainReason.peerMissingFromSnapshot;
    }
    if (!peer.online) {
      return ComputePeerDrainReason.peerOffline;
    }
    if (!peer.acceptsRemoteJobs) {
      return ComputePeerDrainReason.peerNotAcceptingJobs;
    }
    if (peer.gplBlocked) {
      return ComputePeerDrainReason.peerGplBlocked;
    }
    return null;
  }

  static void _validateCrossArtifactAlignment(
    ComputeWorkloadPartitionPlan partitionPlan,
    ComputeWorkloadAssemblyReport assemblyReport,
  ) {
    if (partitionPlan.sessionId != assemblyReport.sessionId) {
      throw ArgumentError(
        'sessionId mismatch: partitionPlan=${partitionPlan.sessionId} '
        'vs assemblyReport=${assemblyReport.sessionId}',
      );
    }
    if (partitionPlan.workloadId != assemblyReport.workloadId) {
      throw ArgumentError(
        'workloadId mismatch: partitionPlan=${partitionPlan.workloadId} '
        'vs assemblyReport=${assemblyReport.workloadId}',
      );
    }
    if (partitionPlan.kind != assemblyReport.kind) {
      throw ArgumentError(
        'kind mismatch: partitionPlan=${partitionPlan.kind.name} '
        'vs assemblyReport=${assemblyReport.kind.name}',
      );
    }
    if (partitionPlan.totalDurationUs != assemblyReport.totalDurationUs) {
      throw ArgumentError(
        'totalDurationUs mismatch: '
        'partitionPlan=${partitionPlan.totalDurationUs} '
        'vs assemblyReport=${assemblyReport.totalDurationUs}',
      );
    }
    if (partitionPlan.chunks.length != assemblyReport.chunks.length ||
        partitionPlan.chunks.length != assemblyReport.totalChunkCount) {
      throw ArgumentError(
        'chunk count mismatch: partitionPlan=${partitionPlan.chunks.length} '
        'vs assemblyReport=${assemblyReport.chunks.length}',
      );
    }
  }
}
