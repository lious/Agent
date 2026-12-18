/// Pure-Dart (Web-safe, zero platform I/O, zero FFI, zero Flutter UI) XD10
/// same-session cross-device timeline compute workload partitioner and
/// slot-balanced routing planner.
///
/// Splits a continuous `[0, totalDurationUs)` timeline workload into gap-free,
/// overlap-free microsecond chunks with deterministic short-tail merging and
/// `maxChunks` step expansion, then delegates slot-balanced routing to
/// [ComputeSessionDispatcher.dispatchBatch] while preserving the
/// `directRtcAvailable == false` and `verifiedOnLinuxOnly == true` invariants.
library;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_session_dispatcher.dart';

/// Category of continuous timeline compute workload partitioned across peers.
enum ComputeWorkloadKind { proxyTranscode, renderSegment, audioWaveform }

/// Immutable input specification for partitioning a timeline compute workload.
final class ComputeWorkloadPartitionRequest {
  const ComputeWorkloadPartitionRequest({
    required this.workloadId,
    required this.kind,
    required this.totalDurationUs,
    required this.targetChunkDurationUs,
    this.minChunkDurationUs = 1000000,
    this.maxChunks = 64,
    this.preferHardwareLane = true,
    this.allowCpuFallback = true,
  });

  final String workloadId;
  final ComputeWorkloadKind kind;
  final int totalDurationUs;
  final int targetChunkDurationUs;
  final int minChunkDurationUs;
  final int maxChunks;
  final bool preferHardwareLane;
  final bool allowCpuFallback;
}

/// Immutable microsecond chunk paired with its routing decision.
final class ComputeWorkloadChunkAssignment {
  const ComputeWorkloadChunkAssignment({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.requirement,
    required this.decision,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeJobRequirement requirement;
  final ComputeRoutingDecision decision;

  int get durationUs => endUs - startUs;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'jobId': jobId,
    'startUs': startUs,
    'endUs': endUs,
    'durationUs': durationUs,
    'preferHardwareLane': requirement.preferHardwareLane,
    'allowCpuFallback': requirement.allowCpuFallback,
    'decision': decision.toJson(),
  };
}

/// Immutable XD10 timeline workload partition and slot-balanced routing plan.
final class ComputeWorkloadPartitionPlan {
  ComputeWorkloadPartitionPlan({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.localRole,
    required this.totalDurationUs,
    required this.coveredDurationUs,
    required this.peerOffloadChunkCount,
    required this.localFallbackChunkCount,
    required List<ComputeWorkloadChunkAssignment> chunks,
  }) : chunks = List<ComputeWorkloadChunkAssignment>.unmodifiable(chunks),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true;

  static const String schemaId = 'studio.computeWorkloadPartition.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeSessionRole localRole;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;

  /// Always `true`: current verification is strictly cloud Linux local only.
  final bool verifiedOnLinuxOnly;

  final int totalDurationUs;
  final int coveredDurationUs;
  final int peerOffloadChunkCount;
  final int localFallbackChunkCount;
  final List<ComputeWorkloadChunkAssignment> chunks;

  /// Returns an unmodifiable list of [ComputeJobRequirement] entries ready to
  /// pass directly into `ComputeSessionCoordinator.submitJobs`.
  List<ComputeJobRequirement> toJobRequirements() =>
      List<ComputeJobRequirement>.unmodifiable([
        for (final chunk in chunks) chunk.requirement,
      ]);

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'localRole': localRole.name,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'totalDurationUs': totalDurationUs,
    'coveredDurationUs': coveredDurationUs,
    'chunkCount': chunks.length,
    'peerOffloadChunkCount': peerOffloadChunkCount,
    'localFallbackChunkCount': localFallbackChunkCount,
    'chunks': [for (final chunk in chunks) chunk.toJson()],
  };
}

/// Pure-Dart deterministic XD10 timeline compute workload partition planner.
abstract final class ComputeWorkloadPartitionPlanner {
  static ComputeWorkloadPartitionPlan plan({
    required String sessionId,
    required ComputeSessionRole localRole,
    required ComputeWorkloadPartitionRequest request,
    required List<ComputePeerCapabilityProfile> peers,
  }) {
    final trimmedSessionId = sessionId.trim();
    if (trimmedSessionId.isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must not be empty',
      );
    }

    final trimmedWorkloadId = request.workloadId.trim();
    if (trimmedWorkloadId.isEmpty) {
      throw ArgumentError.value(
        request.workloadId,
        'request.workloadId',
        'workloadId must not be empty',
      );
    }
    if (request.totalDurationUs <= 0) {
      throw ArgumentError.value(
        request.totalDurationUs,
        'request.totalDurationUs',
        'totalDurationUs must be > 0',
      );
    }
    if (request.targetChunkDurationUs <= 0) {
      throw ArgumentError.value(
        request.targetChunkDurationUs,
        'request.targetChunkDurationUs',
        'targetChunkDurationUs must be > 0',
      );
    }
    if (request.minChunkDurationUs <= 0) {
      throw ArgumentError.value(
        request.minChunkDurationUs,
        'request.minChunkDurationUs',
        'minChunkDurationUs must be > 0',
      );
    }
    if (request.minChunkDurationUs > request.targetChunkDurationUs) {
      throw ArgumentError.value(
        request.minChunkDurationUs,
        'request.minChunkDurationUs',
        'minChunkDurationUs must be <= targetChunkDurationUs',
      );
    }
    if (request.maxChunks <= 0) {
      throw ArgumentError.value(
        request.maxChunks,
        'request.maxChunks',
        'maxChunks must be > 0',
      );
    }

    final minRequiredStepUs =
        (request.totalDurationUs + request.maxChunks - 1) ~/ request.maxChunks;
    final effectiveStepUs =
        request.targetChunkDurationUs >= minRequiredStepUs
            ? request.targetChunkDurationUs
            : minRequiredStepUs;

    final ranges = <(int, int)>[];
    var cursorUs = 0;
    while (cursorUs < request.totalDurationUs) {
      final remainingUs = request.totalDurationUs - cursorUs;
      final nextEndUs =
          remainingUs <= effectiveStepUs
              ? request.totalDurationUs
              : cursorUs + effectiveStepUs;
      final chunkDurationUs = nextEndUs - cursorUs;
      if (ranges.isNotEmpty &&
          nextEndUs == request.totalDurationUs &&
          chunkDurationUs < request.minChunkDurationUs) {
        final (prevStartUs, _) = ranges.removeLast();
        ranges.add((prevStartUs, request.totalDurationUs));
      } else {
        ranges.add((cursorUs, nextEndUs));
      }
      cursorUs = nextEndUs;
    }

    final requirements = <ComputeJobRequirement>[
      for (var i = 0; i < ranges.length; i++)
        ComputeJobRequirement(
          jobId: '$trimmedWorkloadId-chunk-${i.toString().padLeft(4, '0')}',
          preferHardwareLane: request.preferHardwareLane,
          allowCpuFallback: request.allowCpuFallback,
        ),
    ];

    final dispatchPlan = ComputeSessionDispatcher.dispatchBatch(
      sessionId: trimmedSessionId,
      localRole: localRole,
      requirements: requirements,
      peers: peers,
    );

    final chunks = <ComputeWorkloadChunkAssignment>[];
    var coveredDurationUs = 0;
    var peerOffloadChunkCount = 0;
    var localFallbackChunkCount = 0;

    for (var i = 0; i < ranges.length; i++) {
      final (startUs, endUs) = ranges[i];
      final dispatched = dispatchPlan.jobs[i];
      coveredDurationUs += endUs - startUs;
      if (dispatched.decision.executionMode ==
          ComputeExecutionMode.peerOffload) {
        peerOffloadChunkCount++;
      } else {
        localFallbackChunkCount++;
      }
      chunks.add(
        ComputeWorkloadChunkAssignment(
          chunkIndex: i,
          jobId: requirements[i].jobId,
          startUs: startUs,
          endUs: endUs,
          requirement: requirements[i],
          decision: dispatched.decision,
        ),
      );
    }

    return ComputeWorkloadPartitionPlan(
      sessionId: trimmedSessionId,
      workloadId: trimmedWorkloadId,
      kind: request.kind,
      localRole: localRole,
      totalDurationUs: request.totalDurationUs,
      coveredDurationUs: coveredDurationUs,
      peerOffloadChunkCount: peerOffloadChunkCount,
      localFallbackChunkCount: localFallbackChunkCount,
      chunks: chunks,
    );
  }
}
