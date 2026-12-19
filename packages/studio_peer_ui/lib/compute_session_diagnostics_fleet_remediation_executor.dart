import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_session_diagnostics_fleet_remediation_planner.dart';
import 'compute_session_diagnostics_remote_receiver.dart';

/// Deterministic local execution outcome for a single
/// [ComputeFleetRemediationAction].
enum ComputeRemediationActionOutcome {
  applied,
  skippedAlreadyApplied,
  deferred,
  advisoryOnly,
  requiresSessionRebuild,
}

/// Immutable per-action execution record inside a
/// [ComputeSessionFleetRemediationExecutionReport].
final class ComputeFleetRemediationExecutionRecord {
  const ComputeFleetRemediationExecutionRecord({
    required this.actionKind,
    required this.severity,
    required this.reasonCode,
    required this.targetPeerId,
    required this.outcome,
    required this.evictedFromReceiver,
    required this.replayWatermarkPreserved,
    required this.quarantined,
  });

  final ComputeFleetRemediationActionKind actionKind;
  final ComputeFleetRemediationSeverity severity;
  final String reasonCode;
  final String? targetPeerId;
  final ComputeRemediationActionOutcome outcome;
  final bool evictedFromReceiver;
  final bool replayWatermarkPreserved;
  final bool quarantined;

  Map<String, Object?> toJson() => <String, Object?>{
        'actionKind': actionKind.name,
        'severity': severity.name,
        'reasonCode': reasonCode,
        'targetPeerId': targetPeerId,
        'outcome': outcome.name,
        'evictedFromReceiver': evictedFromReceiver,
        'replayWatermarkPreserved': replayWatermarkPreserved,
        'quarantined': quarantined,
      };
}

/// Immutable, SHA-256 tamper-evident execution report emitted by
/// [ComputeSessionDiagnosticsFleetRemediationExecutor].
final class ComputeSessionFleetRemediationExecutionReport {
  static const String schemaId =
      'studio.computeSessionFleetRemediationExecutionReport.v1';

  ComputeSessionFleetRemediationExecutionReport._({
    required this.schemaVersion,
    required this.sessionId,
    required this.sourcePlanDigest,
    required this.sourceSummaryDigest,
    required this.executedAtMs,
    required this.allowAutoEvictStale,
    required this.appliedCount,
    required this.skippedCount,
    required this.deferredCount,
    required this.advisoryCount,
    required this.requiresRebuildCount,
    required List<String> quarantinedPeerIds,
    required List<ComputeFleetRemediationExecutionRecord> records,
    required this.reportDigest,
  })  : quarantinedPeerIds = List<String>.unmodifiable(quarantinedPeerIds),
        records =
            List<ComputeFleetRemediationExecutionRecord>.unmodifiable(records);

  final String schemaVersion;
  final String sessionId;
  final String sourcePlanDigest;
  final String sourceSummaryDigest;
  final int executedAtMs;
  final bool allowAutoEvictStale;

  /// Hard-locked policy invariant: direct RTC candidates remain unavailable
  /// under managed network policy.
  bool get directRtcAvailable => false;

  final int appliedCount;
  final int skippedCount;
  final int deferredCount;
  final int advisoryCount;
  final int requiresRebuildCount;
  final List<String> quarantinedPeerIds;
  final List<ComputeFleetRemediationExecutionRecord> records;
  final String reportDigest;

  Map<String, Object?> _canonicalBodyJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'sourcePlanDigest': sourcePlanDigest,
        'sourceSummaryDigest': sourceSummaryDigest,
        'executedAtMs': executedAtMs,
        'allowAutoEvictStale': allowAutoEvictStale,
        'directRtcAvailable': directRtcAvailable,
        'appliedCount': appliedCount,
        'skippedCount': skippedCount,
        'deferredCount': deferredCount,
        'advisoryCount': advisoryCount,
        'requiresRebuildCount': requiresRebuildCount,
        'quarantinedPeerIds': quarantinedPeerIds,
        'records': records.map((record) => record.toJson()).toList(
              growable: false,
            ),
      };

  Map<String, Object?> toJson() => <String, Object?>{
        ..._canonicalBodyJson(),
        'reportDigest': reportDigest,
      };
}

/// Pure-Dart Web-safe local non-I/O remediation executor applying safe local
/// actions from [ComputeSessionFleetRemediationPlan] onto
/// [ComputeSessionDiagnosticsRemoteReceiver] and recording honest outcomes for
/// external/advisory actions.
final class ComputeSessionDiagnosticsFleetRemediationExecutor {
  final Set<String> _quarantinedPeers = <String>{};

  /// Lexicographically sorted read-only snapshot of locally quarantined peers.
  List<String> get quarantinedPeerIds {
    final sorted = _quarantinedPeers.toList(growable: false)..sort();
    return List<String>.unmodifiable(sorted);
  }

  /// Explicitly removes [peerId] from local quarantine. Quarantine is never
  /// cleared implicitly.
  bool releaseQuarantine(String peerId) {
    final key = peerId.trim();
    if (key.isEmpty) {
      return false;
    }
    return _quarantinedPeers.remove(key);
  }

  /// Executes [plan] against [receiver] at explicitly injected [executedAtMs].
  ///
  /// Throws [ArgumentError] with zero state mutation when [executedAtMs] < 0
  /// or [plan.sessionId] != [receiver.sessionId].
  ComputeSessionFleetRemediationExecutionReport execute({
    required ComputeSessionFleetRemediationPlan plan,
    required ComputeSessionDiagnosticsRemoteReceiver receiver,
    required int executedAtMs,
    bool allowAutoEvictStale = false,
  }) {
    if (executedAtMs < 0) {
      throw ArgumentError.value(
        executedAtMs,
        'executedAtMs',
        'executedAtMs must be non-negative.',
      );
    }
    if (plan.sessionId != receiver.sessionId) {
      throw ArgumentError(
        'Plan sessionId (${plan.sessionId}) does not match receiver sessionId '
        '(${receiver.sessionId}).',
      );
    }

    final records = <ComputeFleetRemediationExecutionRecord>[];
    var appliedCount = 0;
    var skippedCount = 0;
    var deferredCount = 0;
    var advisoryCount = 0;
    var requiresRebuildCount = 0;

    for (final action in plan.actions) {
      final record = _executeSingleAction(
        action: action,
        receiver: receiver,
        allowAutoEvictStale: allowAutoEvictStale,
      );
      records.add(record);
      switch (record.outcome) {
        case ComputeRemediationActionOutcome.applied:
          appliedCount += 1;
        case ComputeRemediationActionOutcome.skippedAlreadyApplied:
          skippedCount += 1;
        case ComputeRemediationActionOutcome.deferred:
          deferredCount += 1;
        case ComputeRemediationActionOutcome.advisoryOnly:
          advisoryCount += 1;
        case ComputeRemediationActionOutcome.requiresSessionRebuild:
          requiresRebuildCount += 1;
      }
    }

    final sortedQuarantined = quarantinedPeerIds;
    final bodyJson = <String, Object?>{
      'schemaVersion': ComputeSessionFleetRemediationExecutionReport.schemaId,
      'sessionId': plan.sessionId,
      'sourcePlanDigest': plan.planDigest,
      'sourceSummaryDigest': plan.sourceSummaryDigest,
      'executedAtMs': executedAtMs,
      'allowAutoEvictStale': allowAutoEvictStale,
      'directRtcAvailable': false,
      'appliedCount': appliedCount,
      'skippedCount': skippedCount,
      'deferredCount': deferredCount,
      'advisoryCount': advisoryCount,
      'requiresRebuildCount': requiresRebuildCount,
      'quarantinedPeerIds': sortedQuarantined,
      'records': records.map((record) => record.toJson()).toList(
            growable: false,
          ),
    };
    final reportDigest =
        crypto.sha256.convert(utf8.encode(jsonEncode(bodyJson))).toString();

    return ComputeSessionFleetRemediationExecutionReport._(
      schemaVersion: ComputeSessionFleetRemediationExecutionReport.schemaId,
      sessionId: plan.sessionId,
      sourcePlanDigest: plan.planDigest,
      sourceSummaryDigest: plan.sourceSummaryDigest,
      executedAtMs: executedAtMs,
      allowAutoEvictStale: allowAutoEvictStale,
      appliedCount: appliedCount,
      skippedCount: skippedCount,
      deferredCount: deferredCount,
      advisoryCount: advisoryCount,
      requiresRebuildCount: requiresRebuildCount,
      quarantinedPeerIds: sortedQuarantined,
      records: records,
      reportDigest: reportDigest,
    );
  }

  ComputeFleetRemediationExecutionRecord _executeSingleAction({
    required ComputeFleetRemediationAction action,
    required ComputeSessionDiagnosticsRemoteReceiver receiver,
    required bool allowAutoEvictStale,
  }) {
    switch (action.actionKind) {
      case ComputeFleetRemediationActionKind.quarantinePolicyViolator:
        final peerId = action.targetPeerId?.trim();
        if (peerId == null || peerId.isEmpty) {
          return ComputeFleetRemediationExecutionRecord(
            actionKind: action.actionKind,
            severity: action.severity,
            reasonCode: action.reasonCode,
            targetPeerId: action.targetPeerId,
            outcome: ComputeRemediationActionOutcome.skippedAlreadyApplied,
            evictedFromReceiver: false,
            replayWatermarkPreserved: true,
            quarantined: false,
          );
        }
        final wasQuarantined = _quarantinedPeers.contains(peerId);
        final evicted = receiver.evictSender(
          peerId,
          preserveReplayWatermark: true,
        );
        _quarantinedPeers.add(peerId);
        final outcome = wasQuarantined && !evicted
            ? ComputeRemediationActionOutcome.skippedAlreadyApplied
            : ComputeRemediationActionOutcome.applied;
        return ComputeFleetRemediationExecutionRecord(
          actionKind: action.actionKind,
          severity: action.severity,
          reasonCode: action.reasonCode,
          targetPeerId: peerId,
          outcome: outcome,
          evictedFromReceiver: evicted,
          replayWatermarkPreserved: true,
          quarantined: true,
        );

      case ComputeFleetRemediationActionKind.evictOrProbeStalePeer:
        final peerId = action.targetPeerId?.trim();
        if (peerId == null || peerId.isEmpty) {
          return ComputeFleetRemediationExecutionRecord(
            actionKind: action.actionKind,
            severity: action.severity,
            reasonCode: action.reasonCode,
            targetPeerId: action.targetPeerId,
            outcome: ComputeRemediationActionOutcome.skippedAlreadyApplied,
            evictedFromReceiver: false,
            replayWatermarkPreserved: true,
            quarantined: false,
          );
        }
        if (_quarantinedPeers.contains(peerId)) {
          return ComputeFleetRemediationExecutionRecord(
            actionKind: action.actionKind,
            severity: action.severity,
            reasonCode: action.reasonCode,
            targetPeerId: peerId,
            outcome: ComputeRemediationActionOutcome.skippedAlreadyApplied,
            evictedFromReceiver: false,
            replayWatermarkPreserved: true,
            quarantined: true,
          );
        }
        if (!allowAutoEvictStale) {
          return ComputeFleetRemediationExecutionRecord(
            actionKind: action.actionKind,
            severity: action.severity,
            reasonCode: action.reasonCode,
            targetPeerId: peerId,
            outcome: ComputeRemediationActionOutcome.deferred,
            evictedFromReceiver: false,
            replayWatermarkPreserved: true,
            quarantined: false,
          );
        }
        final evicted = receiver.evictSender(
          peerId,
          preserveReplayWatermark: true,
        );
        return ComputeFleetRemediationExecutionRecord(
          actionKind: action.actionKind,
          severity: action.severity,
          reasonCode: action.reasonCode,
          targetPeerId: peerId,
          outcome: evicted
              ? ComputeRemediationActionOutcome.applied
              : ComputeRemediationActionOutcome.skippedAlreadyApplied,
          evictedFromReceiver: evicted,
          replayWatermarkPreserved: true,
          quarantined: false,
        );

      case ComputeFleetRemediationActionKind.resyncPeerClock:
        return ComputeFleetRemediationExecutionRecord(
          actionKind: action.actionKind,
          severity: action.severity,
          reasonCode: action.reasonCode,
          targetPeerId: action.targetPeerId,
          outcome: ComputeRemediationActionOutcome.advisoryOnly,
          evictedFromReceiver: false,
          replayWatermarkPreserved: true,
          quarantined: action.targetPeerId != null &&
              _quarantinedPeers.contains(action.targetPeerId!.trim()),
        );

      case ComputeFleetRemediationActionKind.rebuildReceiver:
        return ComputeFleetRemediationExecutionRecord(
          actionKind: action.actionKind,
          severity: action.severity,
          reasonCode: action.reasonCode,
          targetPeerId: action.targetPeerId,
          outcome: ComputeRemediationActionOutcome.requiresSessionRebuild,
          evictedFromReceiver: false,
          replayWatermarkPreserved: true,
          quarantined: false,
        );
    }
  }
}
