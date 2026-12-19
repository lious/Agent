/// Pure-Dart (zero `dart:io`, zero `dart:ffi`, zero Flutter UI) XD10 bridge
/// applying [ComputeSessionFleetRemediationExecutionReport] outcomes onto
/// [ComputeSessionCoordinator] and guarding quarantined peer re-admission
/// fail-closed.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_capability_router.dart';
import 'compute_schedule_view_model.dart';
import 'compute_session_coordinator.dart';
import 'compute_session_diagnostics_fleet_remediation_executor.dart';
import 'compute_session_diagnostics_fleet_remediation_planner.dart';

/// Deterministic per-peer coordinator synchronization outcome.
enum ComputeCoordinatorSyncOutcome {
  markedOfflineAndRebalanced,
  markedOfflineNoActiveJobs,
  alreadyOffline,
  peerNotInCoordinator,
}

/// Reason a peer was selected for coordinator offline synchronization.
enum ComputeCoordinatorOfflineTrigger {
  quarantined,
  evictedStale,
}

/// Immutable per-peer synchronization record emitted by
/// [ComputeSessionFleetRemediationCoordinatorBridge].
final class ComputeCoordinatorPeerSyncRecord {
  ComputeCoordinatorPeerSyncRecord({
    required this.peerId,
    required this.trigger,
    required this.outcome,
    required List<String> rebalancedJobIds,
    required List<String> fallbackToLocalJobIds,
  })  : rebalancedJobIds = List<String>.unmodifiable(rebalancedJobIds),
        fallbackToLocalJobIds =
            List<String>.unmodifiable(fallbackToLocalJobIds);

  final String peerId;
  final ComputeCoordinatorOfflineTrigger trigger;
  final ComputeCoordinatorSyncOutcome outcome;
  final List<String> rebalancedJobIds;
  final List<String> fallbackToLocalJobIds;

  Map<String, Object?> toJson() => <String, Object?>{
        'peerId': peerId,
        'trigger': trigger.name,
        'outcome': outcome.name,
        'rebalancedJobIds': rebalancedJobIds,
        'fallbackToLocalJobIds': fallbackToLocalJobIds,
      };
}

/// Immutable, SHA-256 tamper-evident report capturing how a
/// [ComputeSessionFleetRemediationExecutionReport] was synchronized into
/// [ComputeSessionCoordinator].
final class ComputeSessionFleetCoordinatorSyncReport {
  static const String schemaId =
      'studio.computeSessionFleetCoordinatorSyncReport.v1';

  ComputeSessionFleetCoordinatorSyncReport._({
    required this.schemaVersion,
    required this.sessionId,
    required this.sourceReportDigest,
    required this.sourcePlanDigest,
    required this.sourceSummaryDigest,
    required this.appliedAtMs,
    required this.sessionRebuildRequired,
    required this.offlinedPeerCount,
    required this.alreadyOfflinePeerCount,
    required this.unknownPeerCount,
    required this.totalRebalancedJobCount,
    required this.totalLocalFallbackJobCount,
    required List<String> activeQuarantinedPeerIds,
    required List<ComputeCoordinatorPeerSyncRecord> records,
    required this.syncDigest,
  })  : activeQuarantinedPeerIds =
            List<String>.unmodifiable(activeQuarantinedPeerIds),
        records =
            List<ComputeCoordinatorPeerSyncRecord>.unmodifiable(records);

  final String schemaVersion;
  final String sessionId;
  final String sourceReportDigest;
  final String sourcePlanDigest;
  final String sourceSummaryDigest;
  final int appliedAtMs;

  /// Hard-locked policy invariant: direct RTC candidates remain unavailable
  /// under hosted network policy.
  bool get directRtcAvailable => false;

  final bool sessionRebuildRequired;
  final int offlinedPeerCount;
  final int alreadyOfflinePeerCount;
  final int unknownPeerCount;
  final int totalRebalancedJobCount;
  final int totalLocalFallbackJobCount;
  final List<String> activeQuarantinedPeerIds;
  final List<ComputeCoordinatorPeerSyncRecord> records;
  final String syncDigest;

  Map<String, Object?> _canonicalBodyJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'sourceReportDigest': sourceReportDigest,
        'sourcePlanDigest': sourcePlanDigest,
        'sourceSummaryDigest': sourceSummaryDigest,
        'appliedAtMs': appliedAtMs,
        'directRtcAvailable': directRtcAvailable,
        'sessionRebuildRequired': sessionRebuildRequired,
        'offlinedPeerCount': offlinedPeerCount,
        'alreadyOfflinePeerCount': alreadyOfflinePeerCount,
        'unknownPeerCount': unknownPeerCount,
        'totalRebalancedJobCount': totalRebalancedJobCount,
        'totalLocalFallbackJobCount': totalLocalFallbackJobCount,
        'activeQuarantinedPeerIds': activeQuarantinedPeerIds,
        'records': records.map((record) => record.toJson()).toList(
              growable: false,
            ),
      };

  Map<String, Object?> toJson() => <String, Object?>{
        ..._canonicalBodyJson(),
        'syncDigest': syncDigest,
      };
}

/// Result of a fail-closed guarded capability advertisement ingestion.
final class ComputeGuardedAdvertisementResult {
  const ComputeGuardedAdvertisementResult({
    required this.admitted,
    required this.blockedByQuarantine,
    required this.peerId,
    required this.profile,
    required this.reasonCode,
  });

  final bool admitted;
  final bool blockedByQuarantine;
  final String peerId;
  final ComputePeerCapabilityProfile? profile;
  final String reasonCode;

  Map<String, Object?> toJson() => <String, Object?>{
        'admitted': admitted,
        'blockedByQuarantine': blockedByQuarantine,
        'peerId': peerId,
        'reasonCode': reasonCode,
        'online': profile?.online,
      };
}

/// Pure-Dart Web-safe bridge closing the loop between Batch 34
/// [ComputeSessionFleetRemediationExecutionReport] and
/// [ComputeSessionCoordinator].
final class ComputeSessionFleetRemediationCoordinatorBridge {
  const ComputeSessionFleetRemediationCoordinatorBridge._();

  /// Deterministically synchronizes quarantined and evicted peers from [report]
  /// into [coordinator], rebalancing active jobs and returning a SHA-256
  /// tamper-evident [ComputeSessionFleetCoordinatorSyncReport].
  ///
  /// Throws [ArgumentError] with zero state mutation when [appliedAtMs] < 0 or
  /// [report.sessionId] != [coordinator.sessionId].
  static ComputeSessionFleetCoordinatorSyncReport applyExecutionReport({
    required ComputeSessionFleetRemediationExecutionReport report,
    required ComputeSessionCoordinator coordinator,
    required int appliedAtMs,
  }) {
    if (appliedAtMs < 0) {
      throw ArgumentError.value(
        appliedAtMs,
        'appliedAtMs',
        'appliedAtMs must be non-negative.',
      );
    }
    if (report.sessionId != coordinator.sessionId) {
      throw ArgumentError(
        'Session mismatch between report (${report.sessionId}) and '
        'coordinator (${coordinator.sessionId}).',
      );
    }

    final triggersByPeer = <String, ComputeCoordinatorOfflineTrigger>{};
    final activeQuarantined = <String>{};

    for (final rawPeer in report.quarantinedPeerIds) {
      final peerId = rawPeer.trim();
      if (peerId.isEmpty) {
        continue;
      }
      activeQuarantined.add(peerId);
      triggersByPeer[peerId] = ComputeCoordinatorOfflineTrigger.quarantined;
    }

    for (final record in report.records) {
      if (record.outcome != ComputeRemediationActionOutcome.applied ||
          !record.evictedFromReceiver) {
        continue;
      }
      final rawPeer = record.targetPeerId?.trim();
      if (rawPeer == null || rawPeer.isEmpty) {
        continue;
      }
      if (triggersByPeer.containsKey(rawPeer)) {
        continue;
      }
      triggersByPeer[rawPeer] =
          record.actionKind == ComputeFleetRemediationActionKind.evictOrProbeStalePeer
              ? ComputeCoordinatorOfflineTrigger.evictedStale
              : ComputeCoordinatorOfflineTrigger.quarantined;
    }

    final sortedPeerIds = triggersByPeer.keys.toList(growable: false)..sort();
    final sortedQuarantined = activeQuarantined.toList(growable: false)..sort();

    final syncRecords = <ComputeCoordinatorPeerSyncRecord>[];
    var offlinedPeerCount = 0;
    var alreadyOfflinePeerCount = 0;
    var unknownPeerCount = 0;
    var totalRebalancedJobCount = 0;
    var totalLocalFallbackJobCount = 0;

    for (final peerId in sortedPeerIds) {
      final trigger = triggersByPeer[peerId]!;
      final peerIdx = coordinator.peers.indexWhere((p) => p.peerId == peerId);
      if (peerIdx < 0) {
        unknownPeerCount++;
        syncRecords.add(
          ComputeCoordinatorPeerSyncRecord(
            peerId: peerId,
            trigger: trigger,
            outcome: ComputeCoordinatorSyncOutcome.peerNotInCoordinator,
            rebalancedJobIds: const <String>[],
            fallbackToLocalJobIds: const <String>[],
          ),
        );
        continue;
      }

      final peer = coordinator.peers[peerIdx];
      final assignedActiveJobIds = <String>[
        for (final job in coordinator.jobs)
          if (job.state != ComputeJobState.completed &&
              job.state != ComputeJobState.cancelled &&
              job.decision.selectedPeerId == peerId)
            job.requirement.jobId,
      ];

      if (!peer.online && assignedActiveJobIds.isEmpty) {
        alreadyOfflinePeerCount++;
        syncRecords.add(
          ComputeCoordinatorPeerSyncRecord(
            peerId: peerId,
            trigger: trigger,
            outcome: ComputeCoordinatorSyncOutcome.alreadyOffline,
            rebalancedJobIds: const <String>[],
            fallbackToLocalJobIds: const <String>[],
          ),
        );
        continue;
      }

      coordinator.markPeerOffline(peerId);
      offlinedPeerCount++;

      final activeSet = assignedActiveJobIds.toSet();
      final rebalancedJobIds = <String>[];
      final fallbackToLocalJobIds = <String>[];
      for (final job in coordinator.jobs) {
        if (!activeSet.contains(job.requirement.jobId)) {
          continue;
        }
        if (job.decision.executionMode == ComputeExecutionMode.peerOffload &&
            job.decision.selectedPeerId != peerId) {
          rebalancedJobIds.add(job.requirement.jobId);
        } else if (job.decision.executionMode ==
            ComputeExecutionMode.localFallback) {
          fallbackToLocalJobIds.add(job.requirement.jobId);
        }
      }
      rebalancedJobIds.sort();
      fallbackToLocalJobIds.sort();

      totalRebalancedJobCount += rebalancedJobIds.length;
      totalLocalFallbackJobCount += fallbackToLocalJobIds.length;

      final outcome =
          (rebalancedJobIds.isNotEmpty || fallbackToLocalJobIds.isNotEmpty)
              ? ComputeCoordinatorSyncOutcome.markedOfflineAndRebalanced
              : ComputeCoordinatorSyncOutcome.markedOfflineNoActiveJobs;

      syncRecords.add(
        ComputeCoordinatorPeerSyncRecord(
          peerId: peerId,
          trigger: trigger,
          outcome: outcome,
          rebalancedJobIds: rebalancedJobIds,
          fallbackToLocalJobIds: fallbackToLocalJobIds,
        ),
      );
    }

    final sessionRebuildRequired = report.requiresRebuildCount > 0;

    final provisional = ComputeSessionFleetCoordinatorSyncReport._(
      schemaVersion: ComputeSessionFleetCoordinatorSyncReport.schemaId,
      sessionId: coordinator.sessionId,
      sourceReportDigest: report.reportDigest,
      sourcePlanDigest: report.sourcePlanDigest,
      sourceSummaryDigest: report.sourceSummaryDigest,
      appliedAtMs: appliedAtMs,
      sessionRebuildRequired: sessionRebuildRequired,
      offlinedPeerCount: offlinedPeerCount,
      alreadyOfflinePeerCount: alreadyOfflinePeerCount,
      unknownPeerCount: unknownPeerCount,
      totalRebalancedJobCount: totalRebalancedJobCount,
      totalLocalFallbackJobCount: totalLocalFallbackJobCount,
      activeQuarantinedPeerIds: sortedQuarantined,
      records: syncRecords,
      syncDigest: '',
    );

    final digest = crypto.sha256
        .convert(utf8.encode(jsonEncode(provisional._canonicalBodyJson())))
        .toString();

    return ComputeSessionFleetCoordinatorSyncReport._(
      schemaVersion: provisional.schemaVersion,
      sessionId: provisional.sessionId,
      sourceReportDigest: provisional.sourceReportDigest,
      sourcePlanDigest: provisional.sourcePlanDigest,
      sourceSummaryDigest: provisional.sourceSummaryDigest,
      appliedAtMs: provisional.appliedAtMs,
      sessionRebuildRequired: provisional.sessionRebuildRequired,
      offlinedPeerCount: provisional.offlinedPeerCount,
      alreadyOfflinePeerCount: provisional.alreadyOfflinePeerCount,
      unknownPeerCount: provisional.unknownPeerCount,
      totalRebalancedJobCount: provisional.totalRebalancedJobCount,
      totalLocalFallbackJobCount: provisional.totalLocalFallbackJobCount,
      activeQuarantinedPeerIds: provisional.activeQuarantinedPeerIds,
      records: provisional.records,
      syncDigest: digest,
    );
  }

  /// Fail-closed guarded peer capability advertisement ingestion.
  ///
  /// Blocks `online == true` re-admission for any peer currently listed in
  /// [executor.quarantinedPeerIds] until [executor.releaseQuarantine] is
  /// called explicitly. Offline notices (`online == false`) pass through.
  static ComputeGuardedAdvertisementResult ingestPeerAdvertisementGuarded({
    required ComputeSessionCoordinator coordinator,
    required ComputeSessionDiagnosticsFleetRemediationExecutor executor,
    required Map<String, Object?> advertisement,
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

    if (online && executor.quarantinedPeerIds.contains(parsed.peerId)) {
      return ComputeGuardedAdvertisementResult(
        admitted: false,
        blockedByQuarantine: true,
        peerId: parsed.peerId,
        profile: null,
        reasonCode: 'peer_quarantined_fail_closed',
      );
    }

    final updated = coordinator.ingestPeerAdvertisement(
      advertisement,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      maxConcurrentJobs: maxConcurrentJobs,
    );
    return ComputeGuardedAdvertisementResult(
      admitted: true,
      blockedByQuarantine: false,
      peerId: updated.peerId,
      profile: updated,
      reasonCode: 'admitted',
    );
  }
}
