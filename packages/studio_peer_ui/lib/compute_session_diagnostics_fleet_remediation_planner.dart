import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_session_diagnostics_fleet_aggregator.dart';

/// Overall remediation readiness of a same-session cross-device compute fleet.
enum ComputeFleetRemediationReadiness {
  idle,
  ready,
  actionRequired,
  blockedByPolicy,
}

/// Deterministic severity tier for a fleet remediation action.
enum ComputeFleetRemediationSeverity {
  info(1),
  warning(2),
  critical(3);

  const ComputeFleetRemediationSeverity(this.weight);

  final int weight;
}

/// Deterministic remediation action kind emitted by
/// [ComputeSessionDiagnosticsFleetRemediationPlanner].
enum ComputeFleetRemediationActionKind {
  quarantinePolicyViolator,
  rebuildReceiver,
  resyncPeerClock,
  evictOrProbeStalePeer,
}

/// Immutable, side-effect-free remediation action targeting either the session
/// (`targetPeerId == null`) or a specific remote peer.
final class ComputeFleetRemediationAction {
  const ComputeFleetRemediationAction({
    required this.actionKind,
    required this.severity,
    required this.reasonCode,
    required this.targetPeerId,
    required this.observedSequenceNumber,
    required this.observedAgeMs,
    required this.recommendedDirective,
  });

  final ComputeFleetRemediationActionKind actionKind;
  final ComputeFleetRemediationSeverity severity;
  final String reasonCode;
  final String? targetPeerId;
  final int? observedSequenceNumber;
  final int? observedAgeMs;
  final String recommendedDirective;

  Map<String, Object?> toJson() => <String, Object?>{
        'actionKind': actionKind.name,
        'severity': severity.name,
        'reasonCode': reasonCode,
        'targetPeerId': targetPeerId,
        'observedSequenceNumber': observedSequenceNumber,
        'observedAgeMs': observedAgeMs,
        'recommendedDirective': recommendedDirective,
      };
}

/// Immutable, deterministically ordered, SHA-256 tamper-evident remediation
/// plan derived from a [ComputeSessionDiagnosticsFleetSummary].
final class ComputeSessionFleetRemediationPlan {
  static const String schemaId =
      'studio.computeSessionFleetRemediationPlan.v1';

  ComputeSessionFleetRemediationPlan._({
    required this.schemaVersion,
    required this.sessionId,
    required this.sourceSummaryDigest,
    required this.evaluatedAtMs,
    required this.readiness,
    required this.criticalActionCount,
    required this.warningActionCount,
    required this.totalActionCount,
    required List<ComputeFleetRemediationAction> actions,
    required this.planDigest,
  }) : actions = List<ComputeFleetRemediationAction>.unmodifiable(actions);

  final String schemaVersion;
  final String sessionId;
  final String sourceSummaryDigest;
  final int evaluatedAtMs;
  final ComputeFleetRemediationReadiness readiness;

  /// Hard-locked policy invariant: direct RTC candidates remain unavailable
  /// under managed network policy.
  bool get directRtcAvailable => false;

  final int criticalActionCount;
  final int warningActionCount;
  final int totalActionCount;
  final List<ComputeFleetRemediationAction> actions;
  final String planDigest;

  Map<String, Object?> _canonicalBodyJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'sourceSummaryDigest': sourceSummaryDigest,
        'evaluatedAtMs': evaluatedAtMs,
        'readiness': readiness.name,
        'directRtcAvailable': directRtcAvailable,
        'criticalActionCount': criticalActionCount,
        'warningActionCount': warningActionCount,
        'totalActionCount': totalActionCount,
        'actions': actions.map((action) => action.toJson()).toList(
              growable: false,
            ),
      };

  Map<String, Object?> toJson() => <String, Object?>{
        ..._canonicalBodyJson(),
        'planDigest': planDigest,
      };
}

/// Pure-Dart Web-safe stateless remediation planner consuming
/// [ComputeSessionDiagnosticsFleetSummary].
final class ComputeSessionDiagnosticsFleetRemediationPlanner {
  const ComputeSessionDiagnosticsFleetRemediationPlanner();

  /// Produces a deterministic, fail-closed [ComputeSessionFleetRemediationPlan]
  /// from [summary] with zero side effects and zero system-clock reads.
  ComputeSessionFleetRemediationPlan plan(
    ComputeSessionDiagnosticsFleetSummary summary,
  ) {
    final actions = <ComputeFleetRemediationAction>[];
    var hasPolicyViolation = summary.policyViolationCount > 0;

    if (summary.receiverClosed) {
      actions.add(
        const ComputeFleetRemediationAction(
          actionKind: ComputeFleetRemediationActionKind.rebuildReceiver,
          severity: ComputeFleetRemediationSeverity.critical,
          reasonCode: 'RECEIVER_CLOSED',
          targetPeerId: null,
          observedSequenceNumber: null,
          observedAgeMs: null,
          recommendedDirective: 'REBUILD_REMOTE_RECEIVER',
        ),
      );
    }

    for (final peer in summary.peers) {
      if (peer.hasPolicyViolation || peer.directRtcAvailable) {
        hasPolicyViolation = true;
        actions.add(
          ComputeFleetRemediationAction(
            actionKind:
                ComputeFleetRemediationActionKind.quarantinePolicyViolator,
            severity: ComputeFleetRemediationSeverity.critical,
            reasonCode: 'POLICY_VIOLATION',
            targetPeerId: peer.senderPeerId,
            observedSequenceNumber: peer.sequenceNumber,
            observedAgeMs: peer.ageMs,
            recommendedDirective: 'QUARANTINE_AND_REJECT_DISPATCH',
          ),
        );
      }

      switch (peer.liveness) {
        case ComputePeerDiagnosticsLiveness.fresh:
          break;
        case ComputePeerDiagnosticsLiveness.clockSkewed:
          actions.add(
            ComputeFleetRemediationAction(
              actionKind: ComputeFleetRemediationActionKind.resyncPeerClock,
              severity: ComputeFleetRemediationSeverity.warning,
              reasonCode: 'CLOCK_SKEWED',
              targetPeerId: peer.senderPeerId,
              observedSequenceNumber: peer.sequenceNumber,
              observedAgeMs: peer.ageMs,
              recommendedDirective: 'RECALIBRATE_MONOTONIC_CLOCK',
            ),
          );
        case ComputePeerDiagnosticsLiveness.stale:
          actions.add(
            ComputeFleetRemediationAction(
              actionKind:
                  ComputeFleetRemediationActionKind.evictOrProbeStalePeer,
              severity: ComputeFleetRemediationSeverity.warning,
              reasonCode: 'PEER_STALE',
              targetPeerId: peer.senderPeerId,
              observedSequenceNumber: peer.sequenceNumber,
              observedAgeMs: peer.ageMs,
              recommendedDirective: 'PROBE_OR_EVICT_STALE_SENDER',
            ),
          );
      }
    }

    actions.sort(_compareActions);

    var criticalCount = 0;
    var warningCount = 0;
    for (final action in actions) {
      switch (action.severity) {
        case ComputeFleetRemediationSeverity.critical:
          criticalCount += 1;
        case ComputeFleetRemediationSeverity.warning:
          warningCount += 1;
        case ComputeFleetRemediationSeverity.info:
          break;
      }
    }

    final ComputeFleetRemediationReadiness readiness;
    if (hasPolicyViolation) {
      readiness = ComputeFleetRemediationReadiness.blockedByPolicy;
    } else if (actions.isNotEmpty) {
      readiness = ComputeFleetRemediationReadiness.actionRequired;
    } else if (summary.fleetHealth == ComputeSessionFleetHealth.empty) {
      readiness = ComputeFleetRemediationReadiness.idle;
    } else {
      readiness = ComputeFleetRemediationReadiness.ready;
    }

    final bodyJson = <String, Object?>{
      'schemaVersion': ComputeSessionFleetRemediationPlan.schemaId,
      'sessionId': summary.sessionId,
      'sourceSummaryDigest': summary.summaryDigest,
      'evaluatedAtMs': summary.evaluatedAtMs,
      'readiness': readiness.name,
      'directRtcAvailable': false,
      'criticalActionCount': criticalCount,
      'warningActionCount': warningCount,
      'totalActionCount': actions.length,
      'actions': actions.map((action) => action.toJson()).toList(
            growable: false,
          ),
    };
    final digest =
        crypto.sha256.convert(utf8.encode(jsonEncode(bodyJson))).toString();

    return ComputeSessionFleetRemediationPlan._(
      schemaVersion: ComputeSessionFleetRemediationPlan.schemaId,
      sessionId: summary.sessionId,
      sourceSummaryDigest: summary.summaryDigest,
      evaluatedAtMs: summary.evaluatedAtMs,
      readiness: readiness,
      criticalActionCount: criticalCount,
      warningActionCount: warningCount,
      totalActionCount: actions.length,
      actions: actions,
      planDigest: digest,
    );
  }

  static int _compareActions(
    ComputeFleetRemediationAction a,
    ComputeFleetRemediationAction b,
  ) {
    final severityDiff = b.severity.weight.compareTo(a.severity.weight);
    if (severityDiff != 0) {
      return severityDiff;
    }
    final peerA = a.targetPeerId;
    final peerB = b.targetPeerId;
    if (peerA == null && peerB != null) {
      return -1;
    }
    if (peerA != null && peerB == null) {
      return 1;
    }
    if (peerA != null && peerB != null) {
      final peerDiff = peerA.compareTo(peerB);
      if (peerDiff != 0) {
        return peerDiff;
      }
    }
    return a.actionKind.name.compareTo(b.actionKind.name);
  }
}
