/// XD10 Batch 21: Same-session cross-device compute audit evidence bundle
/// assembler & stateless integrity verifier.
///
/// Pure Dart Web-safe sub-library with zero platform I/O or UI framework
/// dependencies. Aggregates deterministic SHA-256
/// artifacts from Batch 17–20 under a single `sessionId` and seals them with a
/// canonical `bundleSha256` while locking non-dismissible honesty invariants:
/// - `directRtcAvailable == false` (managed network policy; never bypassed)
/// - `verifiedOnLinuxOnly == true`
/// - `sixPlatformHardwareVerified == false`
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'compute_workload_partition_planner.dart';
import 'compute_session_multi_workload_scheduler.dart';
import 'compute_session_peer_drain_planner.dart';
import 'compute_session_workload_checkpoint_planner.dart';
import 'compute_workload_execution_finalizer.dart';

final RegExp _sha256HexPattern = RegExp(r'^[0-9a-f]{64}$');

/// Session-level aggregate audit status derived from workload finalization receipts.
enum ComputeSessionAuditStatus {
  allReadyToCommit,
  inProgressOrRetryable,
  blockedRequiresIntervention,
}

/// Deterministic immutable per-workload audit summary ordered by `workloadId`.
final class ComputeSessionAuditWorkloadSummary {
  const ComputeSessionAuditWorkloadSummary({
    required this.workloadId,
    required this.kind,
    required this.status,
    required this.canCommitOutput,
    required this.totalChunkCount,
    required this.completedChunkCount,
    required this.remoteCompletedChunkCount,
    required this.localFallbackCompletedChunkCount,
    required this.manifestSha256,
  });

  final String workloadId;
  final ComputeWorkloadKind kind;
  final ComputeWorkloadFinalizationStatus status;
  final bool canCommitOutput;
  final int totalChunkCount;
  final int completedChunkCount;
  final int remoteCompletedChunkCount;
  final int localFallbackCompletedChunkCount;
  final String? manifestSha256;

  Map<String, Object?> toJson() => <String, Object?>{
    'workloadId': workloadId,
    'kind': kind.name,
    'status': status.name,
    'canCommitOutput': canCommitOutput,
    'totalChunkCount': totalChunkCount,
    'completedChunkCount': completedChunkCount,
    'remoteCompletedChunkCount': remoteCompletedChunkCount,
    'localFallbackCompletedChunkCount': localFallbackCompletedChunkCount,
    'manifestSha256': manifestSha256,
  };

  factory ComputeSessionAuditWorkloadSummary.fromJson(
    Map<String, Object?> json,
  ) {
    final workloadId = _requireNonEmptyString(json, 'workloadId');
    final kind = _parseEnum(
      json,
      'kind',
      ComputeWorkloadKind.values,
    );
    final status = _parseEnum(
      json,
      'status',
      ComputeWorkloadFinalizationStatus.values,
    );
    final canCommitOutput = _requireBool(json, 'canCommitOutput');
    final totalChunkCount = _requireNonNegativeInt(json, 'totalChunkCount');
    final completedChunkCount = _requireNonNegativeInt(
      json,
      'completedChunkCount',
    );
    final remoteCompletedChunkCount = _requireNonNegativeInt(
      json,
      'remoteCompletedChunkCount',
    );
    final localFallbackCompletedChunkCount = _requireNonNegativeInt(
      json,
      'localFallbackCompletedChunkCount',
    );
    final rawManifest = json['manifestSha256'];
    String? manifestSha256;
    if (rawManifest != null) {
      if (rawManifest is! String || !_sha256HexPattern.hasMatch(rawManifest)) {
        throw const FormatException(
          'manifestSha256 must be null or a 64-character lowercase hex string',
        );
      }
      manifestSha256 = rawManifest;
    }

    if (completedChunkCount > totalChunkCount) {
      throw const FormatException(
        'completedChunkCount cannot exceed totalChunkCount',
      );
    }
    if (remoteCompletedChunkCount + localFallbackCompletedChunkCount !=
        completedChunkCount) {
      throw const FormatException(
        'remoteCompletedChunkCount + localFallbackCompletedChunkCount must equal completedChunkCount',
      );
    }

    return ComputeSessionAuditWorkloadSummary(
      workloadId: workloadId,
      kind: kind,
      status: status,
      canCommitOutput: canCommitOutput,
      totalChunkCount: totalChunkCount,
      completedChunkCount: completedChunkCount,
      remoteCompletedChunkCount: remoteCompletedChunkCount,
      localFallbackCompletedChunkCount: localFallbackCompletedChunkCount,
      manifestSha256: manifestSha256,
    );
  }
}

/// Immutable, tamper-evident same-session XD10 compute audit evidence bundle.
final class ComputeSessionAuditBundle {
  static const String schemaId = 'studio.computeSessionAuditBundle.v1';

  const ComputeSessionAuditBundle({
    required this.sessionId,
    required this.auditStatus,
    required this.scheduleSha256,
    required this.workloadSummaries,
    required this.drainPlanSha256List,
    required this.checkpointSha256List,
    required this.resumePlanSha256List,
    required this.totalWorkloadCount,
    required this.readyWorkloadCount,
    required this.blockedWorkloadCount,
    required this.totalRemoteCompletedChunks,
    required this.totalLocalFallbackCompletedChunks,
    required this.totalDrainedPeerCount,
    required this.totalResumedChunkCount,
    required this.bundleSha256,
    this.directRtcAvailable = false,
    this.verifiedOnLinuxOnly = true,
    this.sixPlatformHardwareVerified = false,
  });

  final String sessionId;
  final ComputeSessionAuditStatus auditStatus;
  final String? scheduleSha256;
  final List<ComputeSessionAuditWorkloadSummary> workloadSummaries;
  final List<String> drainPlanSha256List;
  final List<String> checkpointSha256List;
  final List<String> resumePlanSha256List;
  final int totalWorkloadCount;
  final int readyWorkloadCount;
  final int blockedWorkloadCount;
  final int totalRemoteCompletedChunks;
  final int totalLocalFallbackCompletedChunks;
  final int totalDrainedPeerCount;
  final int totalResumedChunkCount;
  final String bundleSha256;

  /// Non-dismissible honesty locks.
  final bool directRtcAvailable;
  final bool verifiedOnLinuxOnly;
  final bool sixPlatformHardwareVerified;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'auditStatus': auditStatus.name,
    'scheduleSha256': scheduleSha256,
    'workloadSummaries': <Map<String, Object?>>[
      for (final summary in workloadSummaries) summary.toJson(),
    ],
    'drainPlanSha256List': drainPlanSha256List,
    'checkpointSha256List': checkpointSha256List,
    'resumePlanSha256List': resumePlanSha256List,
    'totalWorkloadCount': totalWorkloadCount,
    'readyWorkloadCount': readyWorkloadCount,
    'blockedWorkloadCount': blockedWorkloadCount,
    'totalRemoteCompletedChunks': totalRemoteCompletedChunks,
    'totalLocalFallbackCompletedChunks': totalLocalFallbackCompletedChunks,
    'totalDrainedPeerCount': totalDrainedPeerCount,
    'totalResumedChunkCount': totalResumedChunkCount,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
    'bundleSha256': bundleSha256,
  };

  /// Fail-closed deserialization verifying schema, honesty locks, digest format,
  /// aggregate counts, canonical ordering, and sealed `bundleSha256`.
  factory ComputeSessionAuditBundle.fromJson(Map<String, Object?> json) {
    final schema = json['schema'];
    if (schema != schemaId) {
      throw FormatException(
        'Unsupported ComputeSessionAuditBundle schema: $schema',
      );
    }

    final sessionId = _requireNonEmptyString(json, 'sessionId');
    final auditStatus = _parseEnum(
      json,
      'auditStatus',
      ComputeSessionAuditStatus.values,
    );

    final rawScheduleSha = json['scheduleSha256'];
    String? scheduleSha256;
    if (rawScheduleSha != null) {
      if (rawScheduleSha is! String ||
          !_sha256HexPattern.hasMatch(rawScheduleSha)) {
        throw const FormatException(
          'scheduleSha256 must be null or a 64-character lowercase hex string',
        );
      }
      scheduleSha256 = rawScheduleSha;
    }

    final rawSummaries = json['workloadSummaries'];
    if (rawSummaries is! List || rawSummaries.isEmpty) {
      throw const FormatException(
        'workloadSummaries must be a non-empty list',
      );
    }
    final summaries = <ComputeSessionAuditWorkloadSummary>[];
    for (final entry in rawSummaries) {
      if (entry is! Map<String, Object?>) {
        if (entry is Map) {
          summaries.add(
            ComputeSessionAuditWorkloadSummary.fromJson(
              entry.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        } else {
          throw const FormatException('Each workload summary must be a Map');
        }
      } else {
        summaries.add(ComputeSessionAuditWorkloadSummary.fromJson(entry));
      }
    }

    final drainPlanSha256List = _requireSha256List(json, 'drainPlanSha256List');
    final checkpointSha256List = _requireSha256List(
      json,
      'checkpointSha256List',
    );
    final resumePlanSha256List = _requireSha256List(
      json,
      'resumePlanSha256List',
    );

    final totalWorkloadCount = _requireNonNegativeInt(
      json,
      'totalWorkloadCount',
    );
    final readyWorkloadCount = _requireNonNegativeInt(
      json,
      'readyWorkloadCount',
    );
    final blockedWorkloadCount = _requireNonNegativeInt(
      json,
      'blockedWorkloadCount',
    );
    final totalRemoteCompletedChunks = _requireNonNegativeInt(
      json,
      'totalRemoteCompletedChunks',
    );
    final totalLocalFallbackCompletedChunks = _requireNonNegativeInt(
      json,
      'totalLocalFallbackCompletedChunks',
    );
    final totalDrainedPeerCount = _requireNonNegativeInt(
      json,
      'totalDrainedPeerCount',
    );
    final totalResumedChunkCount = _requireNonNegativeInt(
      json,
      'totalResumedChunkCount',
    );

    final directRtcAvailable = _requireBool(json, 'directRtcAvailable');
    final verifiedOnLinuxOnly = _requireBool(json, 'verifiedOnLinuxOnly');
    final sixPlatformHardwareVerified = _requireBool(
      json,
      'sixPlatformHardwareVerified',
    );
    if (directRtcAvailable != false ||
        verifiedOnLinuxOnly != true ||
        sixPlatformHardwareVerified != false) {
      throw const FormatException(
        'Honesty locks cannot be forged: directRtcAvailable must be false, '
        'verifiedOnLinuxOnly must be true, sixPlatformHardwareVerified must be false',
      );
    }

    final bundleSha256 = _requireSha256(json, 'bundleSha256');

    final candidate = ComputeSessionAuditBundle(
      sessionId: sessionId,
      auditStatus: auditStatus,
      scheduleSha256: scheduleSha256,
      workloadSummaries: List<ComputeSessionAuditWorkloadSummary>.unmodifiable(
        summaries,
      ),
      drainPlanSha256List: List<String>.unmodifiable(drainPlanSha256List),
      checkpointSha256List: List<String>.unmodifiable(checkpointSha256List),
      resumePlanSha256List: List<String>.unmodifiable(resumePlanSha256List),
      totalWorkloadCount: totalWorkloadCount,
      readyWorkloadCount: readyWorkloadCount,
      blockedWorkloadCount: blockedWorkloadCount,
      totalRemoteCompletedChunks: totalRemoteCompletedChunks,
      totalLocalFallbackCompletedChunks: totalLocalFallbackCompletedChunks,
      totalDrainedPeerCount: totalDrainedPeerCount,
      totalResumedChunkCount: totalResumedChunkCount,
      bundleSha256: bundleSha256,
      directRtcAvailable: directRtcAvailable,
      verifiedOnLinuxOnly: verifiedOnLinuxOnly,
      sixPlatformHardwareVerified: sixPlatformHardwareVerified,
    );

    final verification = ComputeSessionAuditBundleBuilder.verify(candidate);
    if (!verification.valid) {
      throw FormatException(
        'ComputeSessionAuditBundle integrity check failed: '
        '${verification.mismatchReasons.join(', ')}',
      );
    }
    return candidate;
  }
}

/// Stateless verification result for a [ComputeSessionAuditBundle].
final class ComputeSessionAuditVerificationResult {
  static const String schemaId = 'studio.computeSessionAuditVerification.v1';

  const ComputeSessionAuditVerificationResult({
    required this.valid,
    required this.expectedBundleSha256,
    required this.mismatchReasons,
  });

  final bool valid;
  final String expectedBundleSha256;
  final List<String> mismatchReasons;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'valid': valid,
    'expectedBundleSha256': expectedBundleSha256,
    'mismatchReasons': mismatchReasons,
  };
}

/// Stateless assembler and verifier for same-session XD10 audit evidence bundles.
abstract final class ComputeSessionAuditBundleBuilder {
  static ComputeSessionAuditBundle build({
    required String sessionId,
    ComputeSessionMultiWorkloadSchedule? multiWorkloadSchedule,
    required List<ComputeWorkloadFinalizationReceipt> finalizationReceipts,
    List<ComputeSessionPeerDrainPlan> drainPlans =
        const <ComputeSessionPeerDrainPlan>[],
    List<ComputeSessionWorkloadCheckpoint> checkpoints =
        const <ComputeSessionWorkloadCheckpoint>[],
    List<ComputeSessionWorkloadResumePlan> resumePlans =
        const <ComputeSessionWorkloadResumePlan>[],
  }) {
    final normalizedSessionId = sessionId.trim();
    if (normalizedSessionId.isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must not be empty or blank',
      );
    }
    if (finalizationReceipts.isEmpty) {
      throw ArgumentError.value(
        finalizationReceipts,
        'finalizationReceipts',
        'finalizationReceipts must contain at least one receipt',
      );
    }

    if (multiWorkloadSchedule != null &&
        multiWorkloadSchedule.sessionId != normalizedSessionId) {
      throw ArgumentError(
        'multiWorkloadSchedule sessionId (${multiWorkloadSchedule.sessionId}) '
        'does not match target sessionId ($normalizedSessionId)',
      );
    }

    final seenWorkloadIds = <String>{};
    final summaries = <ComputeSessionAuditWorkloadSummary>[];
    for (final receipt in finalizationReceipts) {
      if (receipt.sessionId != normalizedSessionId) {
        throw ArgumentError(
          'finalizationReceipt workload ${receipt.workloadId} sessionId '
          '(${receipt.sessionId}) does not match target sessionId '
          '($normalizedSessionId)',
        );
      }
      if (!seenWorkloadIds.add(receipt.workloadId)) {
        throw ArgumentError(
          'Duplicate workloadId in finalizationReceipts: ${receipt.workloadId}',
        );
      }
      summaries.add(
        ComputeSessionAuditWorkloadSummary(
          workloadId: receipt.workloadId,
          kind: receipt.kind,
          status: receipt.status,
          canCommitOutput: receipt.canCommitOutput,
          totalChunkCount: receipt.totalChunkCount,
          completedChunkCount: receipt.completedChunkCount,
          remoteCompletedChunkCount: receipt.remoteCompletedChunkCount,
          localFallbackCompletedChunkCount:
              receipt.localFallbackCompletedChunkCount,
          manifestSha256: receipt.manifestSha256,
        ),
      );
    }
    summaries.sort((a, b) => a.workloadId.compareTo(b.workloadId));

    final drainShaList = <String>[];
    var totalDrainedPeerCount = 0;
    for (final drainPlan in drainPlans) {
      if (drainPlan.sessionId != normalizedSessionId) {
        throw ArgumentError(
          'drainPlan sessionId (${drainPlan.sessionId}) does not match target '
          'sessionId ($normalizedSessionId)',
        );
      }
      drainShaList.add(drainPlan.planSha256);
      totalDrainedPeerCount += drainPlan.drainedPeerIds.length;
    }
    drainShaList.sort();

    final checkpointShaList = <String>[];
    for (final checkpoint in checkpoints) {
      if (checkpoint.sessionId != normalizedSessionId) {
        throw ArgumentError(
          'checkpoint sessionId (${checkpoint.sessionId}) does not match '
          'target sessionId ($normalizedSessionId)',
        );
      }
      checkpointShaList.add(checkpoint.checkpointSha256);
    }
    checkpointShaList.sort();

    final resumeShaList = <String>[];
    var totalResumedChunkCount = 0;
    for (final resumePlan in resumePlans) {
      if (resumePlan.sessionId != normalizedSessionId) {
        throw ArgumentError(
          'resumePlan sessionId (${resumePlan.sessionId}) does not match '
          'target sessionId ($normalizedSessionId)',
        );
      }
      resumeShaList.add(resumePlan.resumePlanSha256);
      totalResumedChunkCount +=
          resumePlan.resumedRemoteCount + resumePlan.resumedLocalFallbackCount;
    }
    resumeShaList.sort();

    final readyWorkloadCount = summaries
        .where((s) => s.status == ComputeWorkloadFinalizationStatus.readyToCommit)
        .length;
    final blockedWorkloadCount = summaries
        .where(
          (s) =>
              s.status ==
              ComputeWorkloadFinalizationStatus.blockedRequiresIntervention,
        )
        .length;
    final auditStatus = _deriveAuditStatus(
      totalWorkloadCount: summaries.length,
      readyWorkloadCount: readyWorkloadCount,
      blockedWorkloadCount: blockedWorkloadCount,
    );

    var totalRemoteCompletedChunks = 0;
    var totalLocalFallbackCompletedChunks = 0;
    for (final summary in summaries) {
      totalRemoteCompletedChunks += summary.remoteCompletedChunkCount;
      totalLocalFallbackCompletedChunks +=
          summary.localFallbackCompletedChunkCount;
    }

    final scheduleSha256 = multiWorkloadSchedule?.scheduleSha256;
    final bundleSha256 = _computeBundleSha256(
      sessionId: normalizedSessionId,
      auditStatus: auditStatus,
      scheduleSha256: scheduleSha256,
      workloadSummaries: summaries,
      drainPlanSha256List: drainShaList,
      checkpointSha256List: checkpointShaList,
      resumePlanSha256List: resumeShaList,
      totalWorkloadCount: summaries.length,
      readyWorkloadCount: readyWorkloadCount,
      blockedWorkloadCount: blockedWorkloadCount,
      totalRemoteCompletedChunks: totalRemoteCompletedChunks,
      totalLocalFallbackCompletedChunks: totalLocalFallbackCompletedChunks,
      totalDrainedPeerCount: totalDrainedPeerCount,
      totalResumedChunkCount: totalResumedChunkCount,
    );

    return ComputeSessionAuditBundle(
      sessionId: normalizedSessionId,
      auditStatus: auditStatus,
      scheduleSha256: scheduleSha256,
      workloadSummaries: List<ComputeSessionAuditWorkloadSummary>.unmodifiable(
        summaries,
      ),
      drainPlanSha256List: List<String>.unmodifiable(drainShaList),
      checkpointSha256List: List<String>.unmodifiable(checkpointShaList),
      resumePlanSha256List: List<String>.unmodifiable(resumeShaList),
      totalWorkloadCount: summaries.length,
      readyWorkloadCount: readyWorkloadCount,
      blockedWorkloadCount: blockedWorkloadCount,
      totalRemoteCompletedChunks: totalRemoteCompletedChunks,
      totalLocalFallbackCompletedChunks: totalLocalFallbackCompletedChunks,
      totalDrainedPeerCount: totalDrainedPeerCount,
      totalResumedChunkCount: totalResumedChunkCount,
      bundleSha256: bundleSha256,
    );
  }

  /// Stateless integrity verifier returning exact mismatch reasons without
  /// side effects.
  static ComputeSessionAuditVerificationResult verify(
    ComputeSessionAuditBundle bundle,
  ) {
    final reasons = <String>[];

    if (bundle.sessionId.trim().isEmpty) {
      reasons.add('SESSION_ID_EMPTY');
    }
    if (bundle.directRtcAvailable != false) {
      reasons.add('HONESTY_LOCK_DIRECT_RTC_FORGED');
    }
    if (bundle.verifiedOnLinuxOnly != true) {
      reasons.add('HONESTY_LOCK_LINUX_ONLY_FORGED');
    }
    if (bundle.sixPlatformHardwareVerified != false) {
      reasons.add('HONESTY_LOCK_SIX_PLATFORM_FORGED');
    }

    if (bundle.workloadSummaries.isEmpty) {
      reasons.add('WORKLOAD_SUMMARIES_EMPTY');
    }

    final seenIds = <String>{};
    for (var i = 0; i < bundle.workloadSummaries.length; i++) {
      final current = bundle.workloadSummaries[i];
      if (!seenIds.add(current.workloadId)) {
        reasons.add('DUPLICATE_WORKLOAD_ID:${current.workloadId}');
      }
      if (i > 0 &&
          bundle.workloadSummaries[i - 1].workloadId.compareTo(
                current.workloadId,
              ) >
              0) {
        reasons.add('WORKLOAD_SUMMARIES_NOT_SORTED');
      }
    }

    if (!_isLexicographicallySorted(bundle.drainPlanSha256List)) {
      reasons.add('DRAIN_PLAN_SHA256_NOT_SORTED');
    }
    if (!_isLexicographicallySorted(bundle.checkpointSha256List)) {
      reasons.add('CHECKPOINT_SHA256_NOT_SORTED');
    }
    if (!_isLexicographicallySorted(bundle.resumePlanSha256List)) {
      reasons.add('RESUME_PLAN_SHA256_NOT_SORTED');
    }

    final expectedReady = bundle.workloadSummaries
        .where((s) => s.status == ComputeWorkloadFinalizationStatus.readyToCommit)
        .length;
    final expectedBlocked = bundle.workloadSummaries
        .where(
          (s) =>
              s.status ==
              ComputeWorkloadFinalizationStatus.blockedRequiresIntervention,
        )
        .length;
    final expectedStatus = _deriveAuditStatus(
      totalWorkloadCount: bundle.workloadSummaries.length,
      readyWorkloadCount: expectedReady,
      blockedWorkloadCount: expectedBlocked,
    );

    if (bundle.totalWorkloadCount != bundle.workloadSummaries.length) {
      reasons.add('TOTAL_WORKLOAD_COUNT_MISMATCH');
    }
    if (bundle.readyWorkloadCount != expectedReady) {
      reasons.add('READY_WORKLOAD_COUNT_MISMATCH');
    }
    if (bundle.blockedWorkloadCount != expectedBlocked) {
      reasons.add('BLOCKED_WORKLOAD_COUNT_MISMATCH');
    }
    if (bundle.auditStatus != expectedStatus) {
      reasons.add('AUDIT_STATUS_MISMATCH');
    }

    var expectedRemote = 0;
    var expectedLocal = 0;
    for (final summary in bundle.workloadSummaries) {
      expectedRemote += summary.remoteCompletedChunkCount;
      expectedLocal += summary.localFallbackCompletedChunkCount;
    }
    if (bundle.totalRemoteCompletedChunks != expectedRemote) {
      reasons.add('TOTAL_REMOTE_CHUNKS_MISMATCH');
    }
    if (bundle.totalLocalFallbackCompletedChunks != expectedLocal) {
      reasons.add('TOTAL_LOCAL_FALLBACK_CHUNKS_MISMATCH');
    }

    final expectedBundleSha256 = _computeBundleSha256(
      sessionId: bundle.sessionId,
      auditStatus: bundle.auditStatus,
      scheduleSha256: bundle.scheduleSha256,
      workloadSummaries: bundle.workloadSummaries,
      drainPlanSha256List: bundle.drainPlanSha256List,
      checkpointSha256List: bundle.checkpointSha256List,
      resumePlanSha256List: bundle.resumePlanSha256List,
      totalWorkloadCount: bundle.totalWorkloadCount,
      readyWorkloadCount: bundle.readyWorkloadCount,
      blockedWorkloadCount: bundle.blockedWorkloadCount,
      totalRemoteCompletedChunks: bundle.totalRemoteCompletedChunks,
      totalLocalFallbackCompletedChunks:
          bundle.totalLocalFallbackCompletedChunks,
      totalDrainedPeerCount: bundle.totalDrainedPeerCount,
      totalResumedChunkCount: bundle.totalResumedChunkCount,
    );

    if (!_sha256HexPattern.hasMatch(bundle.bundleSha256) ||
        bundle.bundleSha256 != expectedBundleSha256) {
      reasons.add('BUNDLE_SHA256_MISMATCH');
    }

    return ComputeSessionAuditVerificationResult(
      valid: reasons.isEmpty,
      expectedBundleSha256: expectedBundleSha256,
      mismatchReasons: List<String>.unmodifiable(reasons),
    );
  }

  static ComputeSessionAuditStatus _deriveAuditStatus({
    required int totalWorkloadCount,
    required int readyWorkloadCount,
    required int blockedWorkloadCount,
  }) {
    if (blockedWorkloadCount > 0) {
      return ComputeSessionAuditStatus.blockedRequiresIntervention;
    }
    if (totalWorkloadCount > 0 && readyWorkloadCount == totalWorkloadCount) {
      return ComputeSessionAuditStatus.allReadyToCommit;
    }
    return ComputeSessionAuditStatus.inProgressOrRetryable;
  }

  static String _computeBundleSha256({
    required String sessionId,
    required ComputeSessionAuditStatus auditStatus,
    required String? scheduleSha256,
    required List<ComputeSessionAuditWorkloadSummary> workloadSummaries,
    required List<String> drainPlanSha256List,
    required List<String> checkpointSha256List,
    required List<String> resumePlanSha256List,
    required int totalWorkloadCount,
    required int readyWorkloadCount,
    required int blockedWorkloadCount,
    required int totalRemoteCompletedChunks,
    required int totalLocalFallbackCompletedChunks,
    required int totalDrainedPeerCount,
    required int totalResumedChunkCount,
  }) {
    final canonicalPayload = <String, Object?>{
      'schema': ComputeSessionAuditBundle.schemaId,
      'sessionId': sessionId,
      'auditStatus': auditStatus.name,
      'scheduleSha256': scheduleSha256,
      'workloadSummaries': <Map<String, Object?>>[
        for (final summary in workloadSummaries) summary.toJson(),
      ],
      'drainPlanSha256List': drainPlanSha256List,
      'checkpointSha256List': checkpointSha256List,
      'resumePlanSha256List': resumePlanSha256List,
      'totalWorkloadCount': totalWorkloadCount,
      'readyWorkloadCount': readyWorkloadCount,
      'blockedWorkloadCount': blockedWorkloadCount,
      'totalRemoteCompletedChunks': totalRemoteCompletedChunks,
      'totalLocalFallbackCompletedChunks': totalLocalFallbackCompletedChunks,
      'totalDrainedPeerCount': totalDrainedPeerCount,
      'totalResumedChunkCount': totalResumedChunkCount,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    return sha256.convert(utf8.encode(jsonEncode(canonicalPayload))).toString();
  }
}

bool _isLexicographicallySorted(List<String> values) {
  for (var i = 1; i < values.length; i++) {
    if (values[i - 1].compareTo(values[i]) > 0) {
      return false;
    }
  }
  return true;
}

String _requireNonEmptyString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$key must be a non-empty string');
  }
  return value;
}

bool _requireBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw FormatException('$key must be a bool');
  }
  return value;
}

int _requireNonNegativeInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! int || value < 0) {
    throw FormatException('$key must be a non-negative int');
  }
  return value;
}

String _requireSha256(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || !_sha256HexPattern.hasMatch(value)) {
    throw FormatException(
      '$key must be a 64-character lowercase hex string',
    );
  }
  return value;
}

List<String> _requireSha256List(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! List) {
    throw FormatException('$key must be a list of SHA-256 hex strings');
  }
  final result = <String>[];
  for (final item in value) {
    if (item is! String || !_sha256HexPattern.hasMatch(item)) {
      throw FormatException(
        '$key contains invalid SHA-256 hex entry: $item',
      );
    }
    result.add(item);
  }
  return result;
}

T _parseEnum<T extends Enum>(
  Map<String, Object?> json,
  String key,
  List<T> values,
) {
  final raw = json[key];
  if (raw is! String) {
    throw FormatException('$key must be a string enum name');
  }
  for (final candidate in values) {
    if (candidate.name == raw) {
      return candidate;
    }
  }
  throw FormatException('Unknown enum value for $key: $raw');
}
