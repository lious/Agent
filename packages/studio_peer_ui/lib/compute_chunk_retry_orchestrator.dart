/// Pure-Dart (Web-safe, zero platform I/O, zero FFI, zero Flutter UI) XD10
/// same-session cross-device failed-chunk retry and peer-avoidance orchestrator.
///
/// Consumes a Batch 14 [ComputeWorkloadPartitionPlan] and a Batch 15
/// [ComputeWorkloadAssemblyReport], retries only failed chunks while strictly
/// preserving completed and pending chunks, avoids previously failed peers when
/// configured, tracks remaining peer slot capacity via
/// [ComputeCapabilityRouter.routeJob], and enforces `maxAttemptsPerChunk` and
/// `directRtcAvailable == false` / `verifiedOnLinuxOnly == true` invariants.
library;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_workload_chunk_assembler.dart';
import 'compute_workload_partition_planner.dart';

/// Immutable retry policy for XD10 failed-chunk orchestration.
final class ComputeChunkRetryPolicy {
  const ComputeChunkRetryPolicy({
    this.maxAttemptsPerChunk = 3,
    this.excludeFailedPeers = true,
    this.fallbackToLocalOnExhausted = false,
  });

  final int maxAttemptsPerChunk;
  final bool excludeFailedPeers;
  final bool fallbackToLocalOnExhausted;
}

/// Immutable retry routing assignment for one failed microsecond chunk.
final class ComputeChunkRetryAssignment {
  ComputeChunkRetryAssignment({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.nextAttemptNumber,
    required this.previousPeerId,
    required List<String> excludedPeerIds,
    required this.previousFailureReason,
    required this.decision,
    required this.isFinalLocalFallbackEscalation,
  }) : excludedPeerIds = List<String>.unmodifiable(excludedPeerIds);

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final int nextAttemptNumber;
  final String? previousPeerId;
  final List<String> excludedPeerIds;
  final String? previousFailureReason;
  final ComputeRoutingDecision decision;
  final bool isFinalLocalFallbackEscalation;

  int get durationUs => endUs - startUs;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'jobId': jobId,
    'startUs': startUs,
    'endUs': endUs,
    'durationUs': durationUs,
    'nextAttemptNumber': nextAttemptNumber,
    'previousPeerId': previousPeerId,
    'excludedPeerIds': excludedPeerIds,
    'previousFailureReason': previousFailureReason,
    'decision': decision.toJson(),
    'isFinalLocalFallbackEscalation': isFinalLocalFallbackEscalation,
  };
}

/// Immutable deterministic XD10 failed-chunk retry orchestration plan.
final class ComputeChunkRetryPlan {
  ComputeChunkRetryPlan({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.localRole,
    required this.skippedCompletedChunkCount,
    required this.skippedPendingChunkCount,
    required List<ComputeChunkRetryAssignment> retryAssignments,
    required List<String> permanentlyBlockedChunkIds,
    required this.reassignedPeerCount,
    required this.localFallbackRetryCount,
  }) : retryAssignments = List<ComputeChunkRetryAssignment>.unmodifiable(
         retryAssignments,
       ),
       permanentlyBlockedChunkIds = List<String>.unmodifiable(
         permanentlyBlockedChunkIds,
       ),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true;

  static const String schemaId = 'studio.computeChunkRetryPlan.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeSessionRole localRole;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  /// Always `true`: current verification is strictly cloud Linux local only.
  final bool verifiedOnLinuxOnly;

  final int skippedCompletedChunkCount;
  final int skippedPendingChunkCount;
  final List<ComputeChunkRetryAssignment> retryAssignments;
  final List<String> permanentlyBlockedChunkIds;
  final int reassignedPeerCount;
  final int localFallbackRetryCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'localRole': localRole.name,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'skippedCompletedChunkCount': skippedCompletedChunkCount,
    'skippedPendingChunkCount': skippedPendingChunkCount,
    'retryAssignments': [for (final item in retryAssignments) item.toJson()],
    'permanentlyBlockedChunkIds': permanentlyBlockedChunkIds,
    'reassignedPeerCount': reassignedPeerCount,
    'localFallbackRetryCount': localFallbackRetryCount,
  };
}

/// Pure-Dart XD10 failed-chunk retry and peer-avoidance orchestrator.
final class ComputeChunkRetryOrchestrator {
  const ComputeChunkRetryOrchestrator._();

  static ComputeChunkRetryPlan planRetries({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required ComputeWorkloadAssemblyReport assemblyReport,
    required ComputeSessionRole localRole,
    required List<ComputePeerCapabilityProfile> availablePeers,
    ComputeChunkRetryPolicy policy = const ComputeChunkRetryPolicy(),
  }) {
    if (policy.maxAttemptsPerChunk <= 0) {
      throw ArgumentError.value(
        policy.maxAttemptsPerChunk,
        'policy.maxAttemptsPerChunk',
        'maxAttemptsPerChunk must be > 0',
      );
    }
    if (partitionPlan.sessionId != assemblyReport.sessionId) {
      throw ArgumentError(
        'sessionId mismatch between partitionPlan (${partitionPlan.sessionId}) '
        'and assemblyReport (${assemblyReport.sessionId})',
      );
    }
    if (partitionPlan.workloadId != assemblyReport.workloadId) {
      throw ArgumentError(
        'workloadId mismatch between partitionPlan (${partitionPlan.workloadId}) '
        'and assemblyReport (${assemblyReport.workloadId})',
      );
    }
    if (partitionPlan.kind != assemblyReport.kind) {
      throw ArgumentError(
        'kind mismatch between partitionPlan (${partitionPlan.kind.name}) '
        'and assemblyReport (${assemblyReport.kind.name})',
      );
    }
    if (partitionPlan.chunks.length != assemblyReport.chunks.length) {
      throw ArgumentError(
        'chunk count mismatch between partitionPlan '
        '(${partitionPlan.chunks.length}) and assemblyReport '
        '(${assemblyReport.chunks.length})',
      );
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

    final seenPeerIds = <String>{};
    final activeLoadByPeerId = <String, int>{};
    for (final peer in availablePeers) {
      final trimmedId = peer.peerId.trim();
      if (trimmedId.isEmpty) {
        throw ArgumentError.value(
          peer.peerId,
          'availablePeers',
          'peerId must not be empty',
        );
      }
      if (!seenPeerIds.add(trimmedId)) {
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
      activeLoadByPeerId[trimmedId] = peer.activeJobs;
    }

    final orderedRecords = List<ComputeChunkArtifactRecord>.of(
      assemblyReport.chunks,
    )..sort((a, b) => a.chunkIndex.compareTo(b.chunkIndex));

    var skippedCompletedChunkCount = 0;
    var skippedPendingChunkCount = 0;
    var reassignedPeerCount = 0;
    var localFallbackRetryCount = 0;
    final retryAssignments = <ComputeChunkRetryAssignment>[];
    final permanentlyBlockedChunkIds = <String>[];

    for (final record in orderedRecords) {
      final planned = plannedByJobId[record.jobId];
      if (planned == null) {
        throw ArgumentError.value(
          record.jobId,
          'assemblyReport.chunks',
          'unregistered chunk jobId in assemblyReport',
        );
      }
      if (record.state == ComputeChunkAssemblyState.completed) {
        skippedCompletedChunkCount += 1;
        continue;
      }
      if (record.state == ComputeChunkAssemblyState.pending) {
        skippedPendingChunkCount += 1;
        continue;
      }

      final previousPeerId =
          record.producedByPeerId ?? planned.decision.selectedPeerId;
      final excludedPeerIds = <String>[
        if (policy.excludeFailedPeers &&
            previousPeerId != null &&
            previousPeerId.trim().isNotEmpty)
          previousPeerId.trim(),
      ]..sort();

      final attemptedLocally =
          record.executedViaLocalFallback ||
          (record.producedByPeerId == null &&
              planned.decision.executionMode ==
                  ComputeExecutionMode.localFallback);

      if (record.attemptCount >= policy.maxAttemptsPerChunk) {
        if (policy.fallbackToLocalOnExhausted && !attemptedLocally) {
          final escalationDecision = ComputeRoutingDecision.localFallback(
            jobId: record.jobId,
            fallbackCode: ComputeFallbackCode.noOnlineWorker,
            fallbackReason:
                'Remote retry budget exhausted (${record.attemptCount}/'
                '${policy.maxAttemptsPerChunk}); escalating once to local CPU.',
          );
          retryAssignments.add(
            ComputeChunkRetryAssignment(
              chunkIndex: record.chunkIndex,
              jobId: record.jobId,
              startUs: record.startUs,
              endUs: record.endUs,
              nextAttemptNumber: record.attemptCount + 1,
              previousPeerId: previousPeerId,
              excludedPeerIds: excludedPeerIds,
              previousFailureReason: record.failureReason,
              decision: escalationDecision,
              isFinalLocalFallbackEscalation: true,
            ),
          );
          localFallbackRetryCount += 1;
        } else {
          permanentlyBlockedChunkIds.add(record.jobId);
        }
        continue;
      }

      final excludedSet = excludedPeerIds.toSet();
      final candidatePeers = <ComputePeerCapabilityProfile>[
        for (final peer in availablePeers)
          if (!excludedSet.contains(peer.peerId.trim()))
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
        localRole: localRole,
        requirement: planned.requirement,
        peers: candidatePeers,
      );

      if (decision.executionMode == ComputeExecutionMode.peerOffload &&
          decision.selectedPeerId != null) {
        final targetId = decision.selectedPeerId!.trim();
        activeLoadByPeerId[targetId] = (activeLoadByPeerId[targetId] ?? 0) + 1;
        reassignedPeerCount += 1;
      } else {
        localFallbackRetryCount += 1;
      }

      retryAssignments.add(
        ComputeChunkRetryAssignment(
          chunkIndex: record.chunkIndex,
          jobId: record.jobId,
          startUs: record.startUs,
          endUs: record.endUs,
          nextAttemptNumber: record.attemptCount + 1,
          previousPeerId: previousPeerId,
          excludedPeerIds: excludedPeerIds,
          previousFailureReason: record.failureReason,
          decision: decision,
          isFinalLocalFallbackEscalation: false,
        ),
      );
    }

    return ComputeChunkRetryPlan(
      sessionId: partitionPlan.sessionId,
      workloadId: partitionPlan.workloadId,
      kind: partitionPlan.kind,
      localRole: localRole,
      skippedCompletedChunkCount: skippedCompletedChunkCount,
      skippedPendingChunkCount: skippedPendingChunkCount,
      retryAssignments: retryAssignments,
      permanentlyBlockedChunkIds: permanentlyBlockedChunkIds,
      reassignedPeerCount: reassignedPeerCount,
      localFallbackRetryCount: localFallbackRetryCount,
    );
  }
}
