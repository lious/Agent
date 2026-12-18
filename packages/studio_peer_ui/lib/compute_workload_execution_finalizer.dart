/// Pure-Dart (Web-safe, zero platform I/O, zero FFI, zero Flutter UI) XD10
/// same-session cross-device workload execution finalizer and deterministic
/// SHA-256 manifest gate.
///
/// Cross-checks a Batch 14 [ComputeWorkloadPartitionPlan], a Batch 15
/// [ComputeWorkloadAssemblyReport], and an optional Batch 16
/// [ComputeChunkRetryPlan] to produce an immutable
/// [ComputeWorkloadFinalizationReceipt] while preserving
/// `directRtcAvailable == false`, `verifiedOnLinuxOnly == true`, and
/// `sixPlatformHardwareVerified == false`.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'compute_chunk_retry_orchestrator.dart';
import 'compute_schedule_view_model.dart';
import 'compute_workload_chunk_assembler.dart';
import 'compute_workload_partition_planner.dart';

/// Finalization gate verdict for an XD10 partitioned compute workload.
enum ComputeWorkloadFinalizationStatus {
  readyToCommit,
  awaitingPending,
  retryablePartial,
  blockedRequiresIntervention,
}

/// Immutable ordered delivery entry for one completed workload chunk.
final class ComputeWorkloadFinalizationEntry {
  const ComputeWorkloadFinalizationEntry({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.artifactDigest,
    required this.attemptCount,
    this.producedByPeerId,
    this.executedViaLocalFallback = false,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final String artifactDigest;
  final int attemptCount;
  final String? producedByPeerId;
  final bool executedViaLocalFallback;

  int get durationUs => endUs - startUs;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'jobId': jobId,
    'startUs': startUs,
    'endUs': endUs,
    'durationUs': durationUs,
    'artifactDigest': artifactDigest,
    'attemptCount': attemptCount,
    'producedByPeerId': producedByPeerId,
    'executedViaLocalFallback': executedViaLocalFallback,
  };
}

/// Immutable XD10 workload finalization receipt and deterministic manifest seal.
final class ComputeWorkloadFinalizationReceipt {
  ComputeWorkloadFinalizationReceipt({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.localRole,
    required this.status,
    required this.totalDurationUs,
    required this.completedDurationUs,
    required this.totalChunkCount,
    required this.completedChunkCount,
    required this.failedChunkCount,
    required this.pendingChunkCount,
    required this.remoteCompletedChunkCount,
    required this.localFallbackCompletedChunkCount,
    required Map<String, int> peerContributionCounts,
    required List<ComputeWorkloadFinalizationEntry> orderedEntries,
    required this.manifestSha256,
    required List<String> blockingReasons,
    required this.scheduledRetryChunkCount,
    required List<String> permanentlyBlockedChunkIds,
  }) : peerContributionCounts = Map<String, int>.unmodifiable(
         peerContributionCounts,
       ),
       orderedEntries = List<ComputeWorkloadFinalizationEntry>.unmodifiable(
         orderedEntries,
       ),
       blockingReasons = List<String>.unmodifiable(blockingReasons),
       permanentlyBlockedChunkIds = List<String>.unmodifiable(
         permanentlyBlockedChunkIds,
       ),
       canCommitOutput = status == ComputeWorkloadFinalizationStatus.readyToCommit,
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true,
       sixPlatformHardwareVerified = false;

  static const String schemaId = 'studio.computeWorkloadFinalizationReceipt.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeSessionRole localRole;
  final ComputeWorkloadFinalizationStatus status;
  final bool canCommitOutput;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  /// Always `true`: current verification is strictly cloud Linux local only.
  final bool verifiedOnLinuxOnly;

  /// Always `false`: Linux-only tests never prove six-platform hardware pass.
  final bool sixPlatformHardwareVerified;

  final int totalDurationUs;
  final int completedDurationUs;
  final int totalChunkCount;
  final int completedChunkCount;
  final int failedChunkCount;
  final int pendingChunkCount;
  final int remoteCompletedChunkCount;
  final int localFallbackCompletedChunkCount;
  final Map<String, int> peerContributionCounts;
  final List<ComputeWorkloadFinalizationEntry> orderedEntries;
  final String? manifestSha256;
  final List<String> blockingReasons;
  final int scheduledRetryChunkCount;
  final List<String> permanentlyBlockedChunkIds;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'localRole': localRole.name,
    'status': status.name,
    'canCommitOutput': canCommitOutput,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
    'totalDurationUs': totalDurationUs,
    'completedDurationUs': completedDurationUs,
    'totalChunkCount': totalChunkCount,
    'completedChunkCount': completedChunkCount,
    'failedChunkCount': failedChunkCount,
    'pendingChunkCount': pendingChunkCount,
    'remoteCompletedChunkCount': remoteCompletedChunkCount,
    'localFallbackCompletedChunkCount': localFallbackCompletedChunkCount,
    'peerContributionCounts': peerContributionCounts,
    'orderedEntries': <Map<String, Object?>>[
      for (final entry in orderedEntries) entry.toJson(),
    ],
    'manifestSha256': manifestSha256,
    'blockingReasons': blockingReasons,
    'scheduledRetryChunkCount': scheduledRetryChunkCount,
    'permanentlyBlockedChunkIds': permanentlyBlockedChunkIds,
  };
}

/// Stateless XD10 workload finalization gate and deterministic SHA-256 sealer.
abstract final class ComputeWorkloadExecutionFinalizer {
  static ComputeWorkloadFinalizationReceipt finalize({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required ComputeWorkloadAssemblyReport assemblyReport,
    ComputeChunkRetryPlan? retryPlan,
  }) {
    _validateConsistency(
      partitionPlan: partitionPlan,
      assemblyReport: assemblyReport,
      retryPlan: retryPlan,
    );

    final peerCountsRaw = <String, int>{};
    var remoteCompleted = 0;
    var localFallbackCompleted = 0;
    var actualCompleted = 0;
    var actualFailed = 0;
    var actualPending = 0;
    var actualCompletedDurationUs = 0;

    final completedEntries = <ComputeWorkloadFinalizationEntry>[];
    for (final chunk in assemblyReport.chunks) {
      switch (chunk.state) {
        case ComputeChunkAssemblyState.completed:
          final digest = chunk.artifactDigest?.trim() ?? '';
          if (digest.isEmpty) {
            throw ArgumentError.value(
              chunk.artifactDigest,
              'assemblyReport.chunks[${chunk.chunkIndex}].artifactDigest',
              'Completed chunk must carry a non-empty artifactDigest',
            );
          }
          if (chunk.attemptCount <= 0) {
            throw ArgumentError.value(
              chunk.attemptCount,
              'assemblyReport.chunks[${chunk.chunkIndex}].attemptCount',
              'Completed chunk must have attemptCount > 0',
            );
          }
          actualCompleted++;
          actualCompletedDurationUs += chunk.durationUs;
          if (chunk.executedViaLocalFallback) {
            localFallbackCompleted++;
          } else {
            remoteCompleted++;
            final peerId = chunk.producedByPeerId?.trim() ?? '';
            if (peerId.isNotEmpty) {
              peerCountsRaw[peerId] = (peerCountsRaw[peerId] ?? 0) + 1;
            }
          }
          completedEntries.add(
            ComputeWorkloadFinalizationEntry(
              chunkIndex: chunk.chunkIndex,
              jobId: chunk.jobId,
              startUs: chunk.startUs,
              endUs: chunk.endUs,
              artifactDigest: digest,
              attemptCount: chunk.attemptCount,
              producedByPeerId: chunk.producedByPeerId,
              executedViaLocalFallback: chunk.executedViaLocalFallback,
            ),
          );
        case ComputeChunkAssemblyState.failed:
          actualFailed++;
        case ComputeChunkAssemblyState.pending:
          actualPending++;
      }
    }

    if (actualCompleted != assemblyReport.completedChunkCount ||
        actualFailed != assemblyReport.failedChunkCount ||
        actualPending != assemblyReport.pendingChunkCount ||
        actualCompletedDurationUs != assemblyReport.completedDurationUs) {
      throw ArgumentError(
        'assemblyReport summary counts/duration contradict chunk records',
      );
    }

    if (assemblyReport.assemblyReady &&
        (actualFailed > 0 ||
            actualPending > 0 ||
            actualCompleted != assemblyReport.totalChunkCount ||
            actualCompletedDurationUs != assemblyReport.totalDurationUs)) {
      throw ArgumentError(
        'assemblyReport.assemblyReady == true contradicts incomplete chunks',
      );
    }

    final sortedPeerIds = peerCountsRaw.keys.toList()..sort();
    final peerContributionCounts = <String, int>{
      for (final peerId in sortedPeerIds) peerId: peerCountsRaw[peerId]!,
    };

    final scheduledRetryCount = retryPlan?.retryAssignments.length ?? 0;
    final permanentlyBlocked =
        retryPlan?.permanentlyBlockedChunkIds ?? const <String>[];

    final reasons = <String>[];
    void addReason(String code) {
      if (code.isNotEmpty && !reasons.contains(code)) {
        reasons.add(code);
      }
    }

    for (final r in assemblyReport.blockingReasons) {
      addReason(r);
    }

    final ComputeWorkloadFinalizationStatus status;
    if (assemblyReport.assemblyReady &&
        actualFailed == 0 &&
        actualPending == 0 &&
        permanentlyBlocked.isEmpty &&
        _isContiguousCoverage(completedEntries, partitionPlan.totalDurationUs)) {
      status = ComputeWorkloadFinalizationStatus.readyToCommit;
    } else if (permanentlyBlocked.isNotEmpty) {
      addReason('PERMANENTLY_BLOCKED_CHUNKS_PRESENT');
      status = ComputeWorkloadFinalizationStatus.blockedRequiresIntervention;
    } else if (actualFailed > 0 &&
        (retryPlan == null || retryPlan.retryAssignments.isEmpty)) {
      addReason('FAILED_CHUNKS_WITHOUT_RETRY_PLAN');
      status = ComputeWorkloadFinalizationStatus.blockedRequiresIntervention;
    } else if (actualFailed > 0) {
      addReason('FAILED_CHUNKS_SCHEDULED_FOR_RETRY');
      status = ComputeWorkloadFinalizationStatus.retryablePartial;
    } else {
      addReason('PENDING_CHUNKS_REMAINING');
      status = ComputeWorkloadFinalizationStatus.awaitingPending;
    }

    final isReady = status == ComputeWorkloadFinalizationStatus.readyToCommit;
    final orderedEntries = isReady
        ? completedEntries
        : const <ComputeWorkloadFinalizationEntry>[];
    final manifestSha256 = isReady
        ? _computeManifestSha256(
            partitionPlan: partitionPlan,
            orderedEntries: orderedEntries,
          )
        : null;

    return ComputeWorkloadFinalizationReceipt(
      sessionId: partitionPlan.sessionId,
      workloadId: partitionPlan.workloadId,
      kind: partitionPlan.kind,
      localRole: partitionPlan.localRole,
      status: status,
      totalDurationUs: partitionPlan.totalDurationUs,
      completedDurationUs: assemblyReport.completedDurationUs,
      totalChunkCount: assemblyReport.totalChunkCount,
      completedChunkCount: assemblyReport.completedChunkCount,
      failedChunkCount: assemblyReport.failedChunkCount,
      pendingChunkCount: assemblyReport.pendingChunkCount,
      remoteCompletedChunkCount: remoteCompleted,
      localFallbackCompletedChunkCount: localFallbackCompleted,
      peerContributionCounts: peerContributionCounts,
      orderedEntries: orderedEntries,
      manifestSha256: manifestSha256,
      blockingReasons: isReady ? const <String>[] : reasons,
      scheduledRetryChunkCount: scheduledRetryCount,
      permanentlyBlockedChunkIds: permanentlyBlocked,
    );
  }

  static void _validateConsistency({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required ComputeWorkloadAssemblyReport assemblyReport,
    ComputeChunkRetryPlan? retryPlan,
  }) {
    if (partitionPlan.sessionId != assemblyReport.sessionId) {
      throw ArgumentError(
        'sessionId mismatch: partitionPlan=${partitionPlan.sessionId}, '
        'assemblyReport=${assemblyReport.sessionId}',
      );
    }
    if (partitionPlan.workloadId != assemblyReport.workloadId) {
      throw ArgumentError(
        'workloadId mismatch: partitionPlan=${partitionPlan.workloadId}, '
        'assemblyReport=${assemblyReport.workloadId}',
      );
    }
    if (partitionPlan.kind != assemblyReport.kind) {
      throw ArgumentError(
        'kind mismatch: partitionPlan=${partitionPlan.kind.name}, '
        'assemblyReport=${assemblyReport.kind.name}',
      );
    }
    if (partitionPlan.totalDurationUs != assemblyReport.totalDurationUs) {
      throw ArgumentError(
        'totalDurationUs mismatch: partitionPlan=${partitionPlan.totalDurationUs}, '
        'assemblyReport=${assemblyReport.totalDurationUs}',
      );
    }
    if (partitionPlan.chunks.length != assemblyReport.totalChunkCount ||
        assemblyReport.chunks.length != assemblyReport.totalChunkCount) {
      throw ArgumentError(
        'chunk count mismatch between partitionPlan and assemblyReport',
      );
    }
    for (var i = 0; i < partitionPlan.chunks.length; i++) {
      final expected = partitionPlan.chunks[i];
      final actual = assemblyReport.chunks[i];
      if (expected.chunkIndex != actual.chunkIndex ||
          expected.jobId != actual.jobId ||
          expected.startUs != actual.startUs ||
          expected.endUs != actual.endUs) {
        throw ArgumentError(
          'chunk[$i] identity or range mismatch between partitionPlan and assemblyReport',
        );
      }
    }
    if (retryPlan != null) {
      if (retryPlan.sessionId != partitionPlan.sessionId ||
          retryPlan.workloadId != partitionPlan.workloadId ||
          retryPlan.kind != partitionPlan.kind ||
          retryPlan.localRole != partitionPlan.localRole) {
        throw ArgumentError(
          'retryPlan identity/role mismatch with partitionPlan',
        );
      }
    }
  }

  static bool _isContiguousCoverage(
    List<ComputeWorkloadFinalizationEntry> entries,
    int totalDurationUs,
  ) {
    if (entries.isEmpty) {
      return false;
    }
    var cursor = 0;
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (entry.chunkIndex != i || entry.startUs != cursor) {
        return false;
      }
      cursor = entry.endUs;
    }
    return cursor == totalDurationUs;
  }

  static String _computeManifestSha256({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required List<ComputeWorkloadFinalizationEntry> orderedEntries,
  }) {
    final canonicalPayload = <String, Object?>{
      'schema': ComputeWorkloadFinalizationReceipt.schemaId,
      'sessionId': partitionPlan.sessionId,
      'workloadId': partitionPlan.workloadId,
      'kind': partitionPlan.kind.name,
      'localRole': partitionPlan.localRole.name,
      'totalDurationUs': partitionPlan.totalDurationUs,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
      'entries': <Map<String, Object?>>[
        for (final entry in orderedEntries) entry.toJson(),
      ],
    };
    return sha256.convert(utf8.encode(jsonEncode(canonicalPayload))).toString();
  }
}
