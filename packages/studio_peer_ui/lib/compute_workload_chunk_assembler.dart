/// Pure-Dart (Web-safe, zero platform I/O, zero FFI, zero Flutter UI) XD10
/// same-session cross-device chunk result assembler and retry coordinator.
///
/// Consumes a Batch 14 [ComputeWorkloadPartitionPlan], accepts out-of-order
/// chunk success/failure records from remote peers or `localFallback`, rejects
/// conflicting artifact digests and regressions from completed history, and
/// only reports `assemblyReady == true` once `[0, totalDurationUs)` is 100%
/// contiguous and complete, while preserving `directRtcAvailable == false`.
library;

import 'compute_capability_router.dart';
import 'compute_workload_partition_planner.dart';

/// Lifecycle state of one microsecond workload chunk during assembly.
enum ComputeChunkAssemblyState { pending, completed, failed }

final class _ChunkRecordBuilder {
  _ChunkRecordBuilder({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.requirement,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeJobRequirement requirement;

  ComputeChunkAssemblyState state = ComputeChunkAssemblyState.pending;
  int attemptCount = 0;
  String? producedByPeerId;
  bool executedViaLocalFallback = false;
  String? artifactDigest;
  String? failureReason;

  ComputeChunkArtifactRecord snapshot() => ComputeChunkArtifactRecord(
    chunkIndex: chunkIndex,
    jobId: jobId,
    startUs: startUs,
    endUs: endUs,
    state: state,
    attemptCount: attemptCount,
    producedByPeerId: producedByPeerId,
    executedViaLocalFallback: executedViaLocalFallback,
    artifactDigest: artifactDigest,
    failureReason: failureReason,
  );
}

/// Immutable snapshot of one chunk artifact record inside an assembly report.
final class ComputeChunkArtifactRecord {
  const ComputeChunkArtifactRecord({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.state,
    required this.attemptCount,
    this.producedByPeerId,
    this.executedViaLocalFallback = false,
    this.artifactDigest,
    this.failureReason,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeChunkAssemblyState state;
  final int attemptCount;
  final String? producedByPeerId;
  final bool executedViaLocalFallback;
  final String? artifactDigest;
  final String? failureReason;

  int get durationUs => endUs - startUs;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'jobId': jobId,
    'startUs': startUs,
    'endUs': endUs,
    'durationUs': durationUs,
    'state': state.name,
    'attemptCount': attemptCount,
    'producedByPeerId': producedByPeerId,
    'executedViaLocalFallback': executedViaLocalFallback,
    'artifactDigest': artifactDigest,
    'failureReason': failureReason,
  };
}

/// Immutable XD10 workload chunk assembly and retry readiness report.
final class ComputeWorkloadAssemblyReport {
  ComputeWorkloadAssemblyReport({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.totalDurationUs,
    required this.completedDurationUs,
    required this.totalChunkCount,
    required this.completedChunkCount,
    required this.failedChunkCount,
    required this.pendingChunkCount,
    required this.assemblyReady,
    required List<String> blockingReasons,
    required List<ComputeChunkArtifactRecord> chunks,
  }) : blockingReasons = List<String>.unmodifiable(blockingReasons),
       chunks = List<ComputeChunkArtifactRecord>.unmodifiable(chunks),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true;

  static const String schemaId = 'studio.computeWorkloadAssembly.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  /// Always `true`: current verification is strictly cloud Linux local only.
  final bool verifiedOnLinuxOnly;

  final int totalDurationUs;
  final int completedDurationUs;
  final int totalChunkCount;
  final int completedChunkCount;
  final int failedChunkCount;
  final int pendingChunkCount;
  final bool assemblyReady;
  final List<String> blockingReasons;
  final List<ComputeChunkArtifactRecord> chunks;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'totalDurationUs': totalDurationUs,
    'completedDurationUs': completedDurationUs,
    'totalChunkCount': totalChunkCount,
    'completedChunkCount': completedChunkCount,
    'failedChunkCount': failedChunkCount,
    'pendingChunkCount': pendingChunkCount,
    'assemblyReady': assemblyReady,
    'blockingReasons': blockingReasons,
    'chunks': [for (final chunk in chunks) chunk.toJson()],
  };
}

/// Pure-Dart XD10 same-session chunk result assembler and retry coordinator.
final class ComputeWorkloadChunkAssembler {
  ComputeWorkloadChunkAssembler.fromPlan(
    ComputeWorkloadPartitionPlan plan, {
    this.maxAttemptsPerChunk = 3,
  }) : _sessionId = plan.sessionId,
       _workloadId = plan.workloadId,
       _kind = plan.kind,
       _totalDurationUs = plan.totalDurationUs,
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true {
    if (maxAttemptsPerChunk <= 0) {
      throw ArgumentError.value(
        maxAttemptsPerChunk,
        'maxAttemptsPerChunk',
        'maxAttemptsPerChunk must be > 0',
      );
    }
    if (plan.chunks.isEmpty) {
      throw ArgumentError.value(
        plan.chunks,
        'plan.chunks',
        'plan.chunks must not be empty',
      );
    }
    for (final chunk in plan.chunks) {
      _records[chunk.jobId] = _ChunkRecordBuilder(
        chunkIndex: chunk.chunkIndex,
        jobId: chunk.jobId,
        startUs: chunk.startUs,
        endUs: chunk.endUs,
        requirement: chunk.requirement,
      );
    }
  }

  final String _sessionId;
  final String _workloadId;
  final ComputeWorkloadKind _kind;
  final int _totalDurationUs;
  final int maxAttemptsPerChunk;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  /// Always `true`: current verification is strictly cloud Linux local only.
  final bool verifiedOnLinuxOnly;

  final Map<String, _ChunkRecordBuilder> _records =
      <String, _ChunkRecordBuilder>{};

  _ChunkRecordBuilder _requireRecord(String jobId) {
    final record = _records[jobId];
    if (record == null) {
      throw ArgumentError.value(jobId, 'jobId', 'unknown chunk jobId');
    }
    return record;
  }

  /// Records a successful chunk artifact.
  ///
  /// Replaying the exact same [artifactDigest] is idempotent. Reporting a
  /// different digest for an already completed chunk throws [StateError].
  ComputeChunkArtifactRecord recordChunkSuccess({
    required String jobId,
    required int startUs,
    required int endUs,
    required String artifactDigest,
    String? producedByPeerId,
    bool executedViaLocalFallback = false,
  }) {
    final record = _requireRecord(jobId);
    if (startUs != record.startUs || endUs != record.endUs) {
      throw ArgumentError(
        'chunk bounds [$startUs, $endUs) do not match planned '
        '[${record.startUs}, ${record.endUs}) for $jobId',
      );
    }
    final trimmedDigest = artifactDigest.trim();
    if (trimmedDigest.isEmpty) {
      throw ArgumentError.value(
        artifactDigest,
        'artifactDigest',
        'artifactDigest must not be empty',
      );
    }

    final trimmedPeerId = producedByPeerId?.trim();
    if (!executedViaLocalFallback &&
        (trimmedPeerId == null || trimmedPeerId.isEmpty)) {
      throw ArgumentError.value(
        producedByPeerId,
        'producedByPeerId',
        'producedByPeerId is required unless executedViaLocalFallback is true',
      );
    }
    if (executedViaLocalFallback && producedByPeerId != null) {
      throw ArgumentError.value(
        producedByPeerId,
        'producedByPeerId',
        'producedByPeerId must be null when executedViaLocalFallback is true',
      );
    }

    if (record.state == ComputeChunkAssemblyState.completed) {
      if (record.artifactDigest == trimmedDigest) {
        return record.snapshot();
      }
      throw StateError(
        'conflicting artifactDigest for completed chunk $jobId: '
        '${record.artifactDigest} vs $trimmedDigest',
      );
    }

    record.attemptCount += 1;
    record.state = ComputeChunkAssemblyState.completed;
    record.artifactDigest = trimmedDigest;
    record.producedByPeerId = executedViaLocalFallback ? null : trimmedPeerId;
    record.executedViaLocalFallback = executedViaLocalFallback;
    record.failureReason = null;
    return record.snapshot();
  }

  /// Records a chunk failure without discarding already completed chunks.
  ComputeChunkArtifactRecord recordChunkFailure({
    required String jobId,
    required String failureReason,
    String? failedPeerId,
  }) {
    final record = _requireRecord(jobId);
    final trimmedReason = failureReason.trim();
    if (trimmedReason.isEmpty) {
      throw ArgumentError.value(
        failureReason,
        'failureReason',
        'failureReason must not be empty',
      );
    }
    if (record.state == ComputeChunkAssemblyState.completed) {
      throw StateError(
        'cannot regress completed chunk $jobId back to failed',
      );
    }

    record.attemptCount += 1;
    record.state = ComputeChunkAssemblyState.failed;
    record.failureReason = trimmedReason;
    final trimmedPeerId = failedPeerId?.trim();
    if (trimmedPeerId != null && trimmedPeerId.isNotEmpty) {
      record.producedByPeerId = trimmedPeerId;
    }
    return record.snapshot();
  }

  /// Returns retry requirements only for pending or failed chunks, ordered by
  /// `chunkIndex`. Completed chunks are preserved and never reissued.
  List<ComputeJobRequirement> collectRetryRequirements() {
    final pending = _sortedRecords().where(
      (record) => record.state != ComputeChunkAssemblyState.completed,
    );
    return List<ComputeJobRequirement>.unmodifiable([
      for (final record in pending) record.requirement,
    ]);
  }

  List<_ChunkRecordBuilder> _sortedRecords() {
    final records = _records.values.toList()
      ..sort((a, b) => a.chunkIndex.compareTo(b.chunkIndex));
    return records;
  }

  /// Builds a read-only assembly report. `assemblyReady` is true only when
  /// every chunk is completed and `[0, totalDurationUs)` is gap-free.
  ComputeWorkloadAssemblyReport buildReport() {
    final records = _sortedRecords();
    var completedChunkCount = 0;
    var failedChunkCount = 0;
    var pendingChunkCount = 0;
    var completedDurationUs = 0;

    for (final record in records) {
      switch (record.state) {
        case ComputeChunkAssemblyState.completed:
          completedChunkCount++;
          completedDurationUs += record.endUs - record.startUs;
        case ComputeChunkAssemblyState.failed:
          failedChunkCount++;
        case ComputeChunkAssemblyState.pending:
          pendingChunkCount++;
      }
    }

    final blockingReasons = <String>[];
    if (failedChunkCount > 0) {
      blockingReasons.add('FAILED_CHUNKS_REQUIRING_RETRY');
    }
    if (pendingChunkCount > 0) {
      blockingReasons.add('INCOMPLETE_CHUNKS_PENDING');
    }

    var contiguous = records.isNotEmpty && records.first.startUs == 0;
    if (contiguous) {
      for (var i = 1; i < records.length; i++) {
        if (records[i - 1].endUs != records[i].startUs) {
          contiguous = false;
          break;
        }
      }
    }
    if (contiguous && records.last.endUs != _totalDurationUs) {
      contiguous = false;
    }

    final assemblyReady =
        completedChunkCount == records.length &&
        failedChunkCount == 0 &&
        pendingChunkCount == 0 &&
        contiguous &&
        completedDurationUs == _totalDurationUs;

    if (!assemblyReady &&
        !contiguous &&
        !blockingReasons.contains('NON_CONTIGUOUS_CHUNK_COVERAGE')) {
      blockingReasons.add('NON_CONTIGUOUS_CHUNK_COVERAGE');
    }

    return ComputeWorkloadAssemblyReport(
      sessionId: _sessionId,
      workloadId: _workloadId,
      kind: _kind,
      totalDurationUs: _totalDurationUs,
      completedDurationUs: completedDurationUs,
      totalChunkCount: records.length,
      completedChunkCount: completedChunkCount,
      failedChunkCount: failedChunkCount,
      pendingChunkCount: pendingChunkCount,
      assemblyReady: assemblyReady,
      blockingReasons: assemblyReady ? const <String>[] : blockingReasons,
      chunks: [for (final record in records) record.snapshot()],
    );
  }
}
