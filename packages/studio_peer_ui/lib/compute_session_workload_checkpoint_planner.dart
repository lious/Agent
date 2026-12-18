/// Pure-Dart Web-safe XD10 same-session workload checkpoint serializer &
/// resume planner (`studio.computeSessionWorkloadCheckpoint.v1` /
/// `studio.computeSessionWorkloadResumePlan.v1`).
///
/// Captures a tamper-evident checkpoint snapshot from a Batch 14
/// [ComputeWorkloadPartitionPlan] and Batch 15 [ComputeWorkloadAssemblyReport],
/// verifies JSON round-trip integrity fail-closed, and produces a deterministic
/// resume plan that preserves all completed chunks (zero duplicate work) while
/// re-routing pending and failed chunks across healthy LGPL peers (or
/// `localFallback` when peers are saturated or `localRole == standalone`).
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

/// Immutable per-chunk checkpoint record.
final class ComputeCheckpointChunkRecord {
  const ComputeCheckpointChunkRecord({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.state,
    required this.executionMode,
    required this.assignedPeerId,
    required this.artifactDigest,
    required this.failureReason,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeChunkAssemblyState state;
  final ComputeExecutionMode executionMode;
  final String? assignedPeerId;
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
    'executionMode': executionMode.name,
    'assignedPeerId': assignedPeerId,
    'artifactDigest': artifactDigest,
    'failureReason': failureReason,
  };

  static ComputeCheckpointChunkRecord fromJson(Map<String, Object?> json) {
    final chunkIndex = _requireInt(json, 'chunkIndex');
    final jobId = _requireNonEmptyString(json, 'jobId');
    final startUs = _requireInt(json, 'startUs');
    final endUs = _requireInt(json, 'endUs');
    if (chunkIndex < 0 || startUs < 0 || endUs <= startUs) {
      throw FormatException(
        'Invalid chunk bounds for chunkIndex=$chunkIndex: [$startUs, $endUs)',
      );
    }
    final stateName = _requireNonEmptyString(json, 'state');
    final state = ComputeChunkAssemblyState.values.firstWhere(
      (v) => v.name == stateName,
      orElse: () => throw FormatException('Unknown state: $stateName'),
    );
    final modeName = _requireNonEmptyString(json, 'executionMode');
    final executionMode = ComputeExecutionMode.values.firstWhere(
      (v) => v.name == modeName,
      orElse: () => throw FormatException('Unknown executionMode: $modeName'),
    );
    final assignedPeerId = _optionalString(json, 'assignedPeerId');
    final artifactDigest = _optionalString(json, 'artifactDigest');
    final failureReason = _optionalString(json, 'failureReason');
    if (state == ComputeChunkAssemblyState.completed &&
        (artifactDigest == null || artifactDigest.trim().isEmpty)) {
      throw const FormatException(
        'Completed chunk record must contain a non-empty artifactDigest',
      );
    }
    return ComputeCheckpointChunkRecord(
      chunkIndex: chunkIndex,
      jobId: jobId,
      startUs: startUs,
      endUs: endUs,
      state: state,
      executionMode: executionMode,
      assignedPeerId: assignedPeerId,
      artifactDigest: artifactDigest,
      failureReason: failureReason,
    );
  }
}

/// Immutable tamper-evident XD10 workload checkpoint snapshot
/// (`studio.computeSessionWorkloadCheckpoint.v1`).
final class ComputeSessionWorkloadCheckpoint {
  ComputeSessionWorkloadCheckpoint({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.totalDurationUs,
    required List<ComputeCheckpointChunkRecord> chunks,
    required this.completedChunkCount,
    required this.pendingChunkCount,
    required this.failedChunkCount,
    required this.checkpointSha256,
  }) : chunks = List<ComputeCheckpointChunkRecord>.unmodifiable(chunks),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true,
       sixPlatformHardwareVerified = false;

  static const String schemaId = 'studio.computeSessionWorkloadCheckpoint.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final int totalDurationUs;
  final List<ComputeCheckpointChunkRecord> chunks;
  final int completedChunkCount;
  final int pendingChunkCount;
  final int failedChunkCount;
  final String checkpointSha256;

  /// Hard-locked honesty invariants.
  final bool directRtcAvailable;
  final bool verifiedOnLinuxOnly;
  final bool sixPlatformHardwareVerified;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaId': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'totalDurationUs': totalDurationUs,
    'chunks': chunks.map((c) => c.toJson()).toList(growable: false),
    'completedChunkCount': completedChunkCount,
    'pendingChunkCount': pendingChunkCount,
    'failedChunkCount': failedChunkCount,
    'checkpointSha256': checkpointSha256,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
  };

  static ComputeSessionWorkloadCheckpoint fromJson(Map<String, Object?> json) {
    final parsedSchema = _requireNonEmptyString(json, 'schemaId');
    if (parsedSchema != schemaId) {
      throw FormatException('Unexpected schemaId: $parsedSchema');
    }
    if (json['directRtcAvailable'] != false) {
      throw const FormatException(
        'Honesty invariant violated: directRtcAvailable must be false',
      );
    }
    if (json['verifiedOnLinuxOnly'] != true) {
      throw const FormatException(
        'Honesty invariant violated: verifiedOnLinuxOnly must be true',
      );
    }
    if (json['sixPlatformHardwareVerified'] != false) {
      throw const FormatException(
        'Honesty invariant violated: sixPlatformHardwareVerified must be false',
      );
    }

    final sessionId = _requireNonEmptyString(json, 'sessionId');
    final workloadId = _requireNonEmptyString(json, 'workloadId');
    final kindName = _requireNonEmptyString(json, 'kind');
    final kind = ComputeWorkloadKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => throw FormatException('Unknown kind: $kindName'),
    );
    final totalDurationUs = _requireInt(json, 'totalDurationUs');
    if (totalDurationUs <= 0) {
      throw FormatException('totalDurationUs must be > 0: $totalDurationUs');
    }
    final rawChunks = json['chunks'];
    if (rawChunks is! List<Object?> || rawChunks.isEmpty) {
      throw const FormatException('chunks must be a non-empty list');
    }

    final chunks = <ComputeCheckpointChunkRecord>[];
    var completed = 0;
    var pending = 0;
    var failed = 0;
    for (var i = 0; i < rawChunks.length; i++) {
      final raw = rawChunks[i];
      if (raw is! Map<Object?, Object?>) {
        throw FormatException('chunks[$i] must be an object');
      }
      final record = ComputeCheckpointChunkRecord.fromJson(
        raw.map((k, v) => MapEntry(k.toString(), v)),
      );
      if (record.chunkIndex != i) {
        throw FormatException(
          'chunks[$i] has non-contiguous chunkIndex=${record.chunkIndex}',
        );
      }
      switch (record.state) {
        case ComputeChunkAssemblyState.completed:
          completed += 1;
        case ComputeChunkAssemblyState.pending:
          pending += 1;
        case ComputeChunkAssemblyState.failed:
          failed += 1;
      }
      chunks.add(record);
    }

    final completedCount = _requireInt(json, 'completedChunkCount');
    final pendingCount = _requireInt(json, 'pendingChunkCount');
    final failedCount = _requireInt(json, 'failedChunkCount');
    if (completedCount != completed ||
        pendingCount != pending ||
        failedCount != failed) {
      throw const FormatException('Chunk state counts do not match chunks');
    }

    final claimedSha = _requireNonEmptyString(json, 'checkpointSha256');
    final expectedSha = _computeCheckpointSha256(
      sessionId: sessionId,
      workloadId: workloadId,
      kind: kind,
      totalDurationUs: totalDurationUs,
      chunks: chunks,
      completedChunkCount: completedCount,
      pendingChunkCount: pendingCount,
      failedChunkCount: failedCount,
    );
    if (claimedSha != expectedSha) {
      throw const FormatException(
        'checkpointSha256 mismatch: checkpoint payload was tampered with',
      );
    }

    return ComputeSessionWorkloadCheckpoint(
      sessionId: sessionId,
      workloadId: workloadId,
      kind: kind,
      totalDurationUs: totalDurationUs,
      chunks: chunks,
      completedChunkCount: completedCount,
      pendingChunkCount: pendingCount,
      failedChunkCount: failedCount,
      checkpointSha256: expectedSha,
    );
  }
}

/// Immutable re-dispatch entry for an unfinished chunk during resume.
final class ComputeResumedChunkDispatch {
  const ComputeResumedChunkDispatch({
    required this.chunkIndex,
    required this.jobId,
    required this.startUs,
    required this.endUs,
    required this.previousState,
    required this.decision,
  });

  final int chunkIndex;
  final String jobId;
  final int startUs;
  final int endUs;
  final ComputeChunkAssemblyState previousState;
  final ComputeRoutingDecision decision;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'jobId': jobId,
    'startUs': startUs,
    'endUs': endUs,
    'previousState': previousState.name,
    'decision': decision.toJson(),
  };
}

/// Immutable XD10 workload resume plan
/// (`studio.computeSessionWorkloadResumePlan.v1`).
final class ComputeSessionWorkloadResumePlan {
  ComputeSessionWorkloadResumePlan({
    required this.sessionId,
    required this.workloadId,
    required this.kind,
    required this.localRole,
    required this.sourceCheckpointSha256,
    required List<int> preservedCompletedChunkIndices,
    required List<ComputeResumedChunkDispatch> resumedDispatches,
    required this.preservedCompletedCount,
    required this.resumedRemoteCount,
    required this.resumedLocalFallbackCount,
    required this.resumePlanSha256,
  }) : preservedCompletedChunkIndices = List<int>.unmodifiable(
         preservedCompletedChunkIndices,
       ),
       resumedDispatches = List<ComputeResumedChunkDispatch>.unmodifiable(
         resumedDispatches,
       ),
       directRtcAvailable = false,
       verifiedOnLinuxOnly = true,
       sixPlatformHardwareVerified = false;

  static const String schemaId = 'studio.computeSessionWorkloadResumePlan.v1';

  final String sessionId;
  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeSessionRole localRole;
  final String sourceCheckpointSha256;
  final List<int> preservedCompletedChunkIndices;
  final List<ComputeResumedChunkDispatch> resumedDispatches;
  final int preservedCompletedCount;
  final int resumedRemoteCount;
  final int resumedLocalFallbackCount;
  final String resumePlanSha256;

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
    'sourceCheckpointSha256': sourceCheckpointSha256,
    'preservedCompletedChunkIndices': preservedCompletedChunkIndices,
    'resumedDispatches': resumedDispatches
        .map((e) => e.toJson())
        .toList(growable: false),
    'preservedCompletedCount': preservedCompletedCount,
    'resumedRemoteCount': resumedRemoteCount,
    'resumedLocalFallbackCount': resumedLocalFallbackCount,
    'resumePlanSha256': resumePlanSha256,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
  };
}

/// Deterministic XD10 checkpoint capture & resume planner.
abstract final class ComputeSessionWorkloadCheckpointPlanner {
  static ComputeSessionWorkloadCheckpoint capture({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required ComputeWorkloadAssemblyReport assemblyReport,
  }) {
    if (partitionPlan.sessionId != assemblyReport.sessionId ||
        partitionPlan.workloadId != assemblyReport.workloadId ||
        partitionPlan.kind != assemblyReport.kind) {
      throw ArgumentError(
        'partitionPlan (${partitionPlan.sessionId}/${partitionPlan.workloadId}/${partitionPlan.kind.name}) '
        'does not match assemblyReport '
        '(${assemblyReport.sessionId}/${assemblyReport.workloadId}/${assemblyReport.kind.name})',
      );
    }
    if (partitionPlan.chunks.isEmpty ||
        partitionPlan.chunks.length != assemblyReport.chunks.length) {
      throw ArgumentError(
        'partitionPlan chunk count (${partitionPlan.chunks.length}) does not '
        'match assemblyReport chunk count (${assemblyReport.chunks.length})',
      );
    }

    final planByIndex = <int, ComputeWorkloadChunkAssignment>{
      for (final c in partitionPlan.chunks) c.chunkIndex: c,
    };
    final reportByIndex = <int, ComputeChunkArtifactRecord>{
      for (final c in assemblyReport.chunks) c.chunkIndex: c,
    };

    final records = <ComputeCheckpointChunkRecord>[];
    var completed = 0;
    var pending = 0;
    var failed = 0;

    for (var i = 0; i < partitionPlan.chunks.length; i++) {
      final planned = planByIndex[i];
      final reported = reportByIndex[i];
      if (planned == null || reported == null) {
        throw ArgumentError('Missing chunkIndex=$i in plan or assemblyReport');
      }
      if (planned.jobId != reported.jobId ||
          planned.startUs != reported.startUs ||
          planned.endUs != reported.endUs) {
        throw ArgumentError(
          'Chunk $i mismatch between plan and assemblyReport',
        );
      }

      if (reported.state == ComputeChunkAssemblyState.completed) {
        final digest = reported.artifactDigest?.trim();
        if (digest == null || digest.isEmpty) {
          throw ArgumentError(
            'Completed chunk $i is missing a non-empty artifactDigest',
          );
        }
        completed += 1;
      } else if (reported.state == ComputeChunkAssemblyState.pending) {
        pending += 1;
      } else {
        failed += 1;
      }

      final mode = reported.state == ComputeChunkAssemblyState.completed
          ? (reported.executedViaLocalFallback
                ? ComputeExecutionMode.localFallback
                : ComputeExecutionMode.peerOffload)
          : planned.decision.executionMode;
      final peerId = reported.state == ComputeChunkAssemblyState.completed
          ? reported.producedByPeerId
          : planned.decision.selectedPeerId;

      records.add(
        ComputeCheckpointChunkRecord(
          chunkIndex: i,
          jobId: planned.jobId,
          startUs: planned.startUs,
          endUs: planned.endUs,
          state: reported.state,
          executionMode: mode,
          assignedPeerId: peerId,
          artifactDigest: reported.artifactDigest,
          failureReason: reported.failureReason,
        ),
      );
    }

    final sha = _computeCheckpointSha256(
      sessionId: partitionPlan.sessionId,
      workloadId: partitionPlan.workloadId,
      kind: partitionPlan.kind,
      totalDurationUs: partitionPlan.totalDurationUs,
      chunks: records,
      completedChunkCount: completed,
      pendingChunkCount: pending,
      failedChunkCount: failed,
    );

    return ComputeSessionWorkloadCheckpoint(
      sessionId: partitionPlan.sessionId,
      workloadId: partitionPlan.workloadId,
      kind: partitionPlan.kind,
      totalDurationUs: partitionPlan.totalDurationUs,
      chunks: records,
      completedChunkCount: completed,
      pendingChunkCount: pending,
      failedChunkCount: failed,
      checkpointSha256: sha,
    );
  }

  static ComputeSessionWorkloadResumePlan planResume({
    required ComputeSessionWorkloadCheckpoint checkpoint,
    required ComputeSessionRole localRole,
    required List<ComputePeerCapabilityProfile> availablePeers,
  }) {
    final expectedSha = _computeCheckpointSha256(
      sessionId: checkpoint.sessionId,
      workloadId: checkpoint.workloadId,
      kind: checkpoint.kind,
      totalDurationUs: checkpoint.totalDurationUs,
      chunks: checkpoint.chunks,
      completedChunkCount: checkpoint.completedChunkCount,
      pendingChunkCount: checkpoint.pendingChunkCount,
      failedChunkCount: checkpoint.failedChunkCount,
    );
    if (checkpoint.checkpointSha256 != expectedSha) {
      throw ArgumentError(
        'checkpointSha256 does not match checkpoint contents',
      );
    }

    final seenPeerIds = <String>{};
    final activeLoadByPeerId = <String, int>{};
    for (final peer in availablePeers) {
      final pid = peer.peerId.trim();
      if (pid.isEmpty) {
        throw ArgumentError.value(
          peer.peerId,
          'availablePeers',
          'peerId must not be empty',
        );
      }
      if (!seenPeerIds.add(pid)) {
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
          'invalid slot bounds for peer ${peer.peerId}',
        );
      }
      activeLoadByPeerId[pid] = peer.activeJobs;
    }

    final preservedIndices = <int>[];
    final resumedDispatches = <ComputeResumedChunkDispatch>[];
    var resumedRemoteCount = 0;
    var resumedLocalFallbackCount = 0;

    final sortedChunks = List<ComputeCheckpointChunkRecord>.of(
      checkpoint.chunks,
    )..sort((a, b) => a.chunkIndex.compareTo(b.chunkIndex));

    for (final chunk in sortedChunks) {
      if (chunk.state == ComputeChunkAssemblyState.completed) {
        preservedIndices.add(chunk.chunkIndex);
        continue;
      }

      final currentPeers = <ComputePeerCapabilityProfile>[
        for (final peer in availablePeers)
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
        requirement: ComputeJobRequirement(
          jobId: chunk.jobId,
          preferHardwareLane:
              checkpoint.kind != ComputeWorkloadKind.audioWaveform,
        ),
        peers: currentPeers,
      );

      if (decision.executionMode == ComputeExecutionMode.peerOffload &&
          decision.selectedPeerId != null) {
        final pid = decision.selectedPeerId!.trim();
        activeLoadByPeerId[pid] = (activeLoadByPeerId[pid] ?? 0) + 1;
        resumedRemoteCount += 1;
      } else {
        resumedLocalFallbackCount += 1;
      }

      resumedDispatches.add(
        ComputeResumedChunkDispatch(
          chunkIndex: chunk.chunkIndex,
          jobId: chunk.jobId,
          startUs: chunk.startUs,
          endUs: chunk.endUs,
          previousState: chunk.state,
          decision: decision,
        ),
      );
    }

    final canonicalResumePayload = <String, Object?>{
      'schemaId': ComputeSessionWorkloadResumePlan.schemaId,
      'sessionId': checkpoint.sessionId,
      'workloadId': checkpoint.workloadId,
      'kind': checkpoint.kind.name,
      'localRole': localRole.name,
      'sourceCheckpointSha256': checkpoint.checkpointSha256,
      'preservedCompletedChunkIndices': preservedIndices,
      'resumedDispatches': resumedDispatches
          .map((e) => e.toJson())
          .toList(growable: false),
      'preservedCompletedCount': preservedIndices.length,
      'resumedRemoteCount': resumedRemoteCount,
      'resumedLocalFallbackCount': resumedLocalFallbackCount,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final resumePlanSha256 = crypto.sha256
        .convert(utf8.encode(jsonEncode(canonicalResumePayload)))
        .toString();

    return ComputeSessionWorkloadResumePlan(
      sessionId: checkpoint.sessionId,
      workloadId: checkpoint.workloadId,
      kind: checkpoint.kind,
      localRole: localRole,
      sourceCheckpointSha256: checkpoint.checkpointSha256,
      preservedCompletedChunkIndices: preservedIndices,
      resumedDispatches: resumedDispatches,
      preservedCompletedCount: preservedIndices.length,
      resumedRemoteCount: resumedRemoteCount,
      resumedLocalFallbackCount: resumedLocalFallbackCount,
      resumePlanSha256: resumePlanSha256,
    );
  }
}

String _computeCheckpointSha256({
  required String sessionId,
  required String workloadId,
  required ComputeWorkloadKind kind,
  required int totalDurationUs,
  required List<ComputeCheckpointChunkRecord> chunks,
  required int completedChunkCount,
  required int pendingChunkCount,
  required int failedChunkCount,
}) {
  final payload = <String, Object?>{
    'schemaId': ComputeSessionWorkloadCheckpoint.schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'kind': kind.name,
    'totalDurationUs': totalDurationUs,
    'chunks': chunks.map((c) => c.toJson()).toList(growable: false),
    'completedChunkCount': completedChunkCount,
    'pendingChunkCount': pendingChunkCount,
    'failedChunkCount': failedChunkCount,
    'directRtcAvailable': false,
    'verifiedOnLinuxOnly': true,
    'sixPlatformHardwareVerified': false,
  };
  return crypto.sha256.convert(utf8.encode(jsonEncode(payload))).toString();
}

String _requireNonEmptyString(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is! String || v.trim().isEmpty) {
    throw FormatException('Missing or empty string field: $key');
  }
  return v.trim();
}

String? _optionalString(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v == null) {
    return null;
  }
  if (v is! String) {
    throw FormatException('Expected nullable string for field: $key');
  }
  return v;
}

int _requireInt(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is! int) {
    throw FormatException('Missing or non-int field: $key');
  }
  return v;
}
