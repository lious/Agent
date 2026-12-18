import 'dart:convert';
import 'dart:math' show min;

import 'package:crypto/crypto.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';

/// Deterministic scheduling admission state for a same-session compute peer.
enum ComputePeerAdmissionState {
  eligible,
  probation,
  quarantined,
  manualHold,
}

/// Immutable policy governing exponential backoff cooldown, probation capacity
/// capping, and manual-hold thresholds for flapping compute peers.
final class ComputePeerQuarantinePolicy {
  const ComputePeerQuarantinePolicy({
    required this.baseCooldownMs,
    required this.maxCooldownMs,
    required this.requiredHealthyHeartbeatsForReadmission,
    required this.maxEvacuationsBeforeManualHold,
    required this.probationMaxConcurrentJobs,
  });

  final int baseCooldownMs;
  final int maxCooldownMs;
  final int requiredHealthyHeartbeatsForReadmission;
  final int maxEvacuationsBeforeManualHold;
  final int probationMaxConcurrentJobs;

  Map<String, Object?> toJson() => <String, Object?>{
    'baseCooldownMs': baseCooldownMs,
    'maxCooldownMs': maxCooldownMs,
    'requiredHealthyHeartbeatsForReadmission':
        requiredHealthyHeartbeatsForReadmission,
    'maxEvacuationsBeforeManualHold': maxEvacuationsBeforeManualHold,
    'probationMaxConcurrentJobs': probationMaxConcurrentJobs,
  };
}

/// Pure functional cross-tick quarantine history carrier for one peer.
final class ComputePeerQuarantineHistory {
  const ComputePeerQuarantineHistory({
    required this.peerId,
    required this.consecutiveEvacuations,
    required this.consecutiveHealthyHeartbeats,
    required this.quarantinedUntilMs,
    required this.lastEvacuatedAtMs,
  });

  final String peerId;
  final int consecutiveEvacuations;
  final int consecutiveHealthyHeartbeats;
  final int? quarantinedUntilMs;
  final int? lastEvacuatedAtMs;

  Map<String, Object?> toJson() => <String, Object?>{
    'peerId': peerId,
    'consecutiveEvacuations': consecutiveEvacuations,
    'consecutiveHealthyHeartbeats': consecutiveHealthyHeartbeats,
    'quarantinedUntilMs': quarantinedUntilMs,
    'lastEvacuatedAtMs': lastEvacuatedAtMs,
  };
}

/// Per-peer admission verdict ordered ascending by [peerId].
final class ComputePeerAdmissionDecision {
  const ComputePeerAdmissionDecision({
    required this.peerId,
    required this.state,
    required this.consecutiveEvacuations,
    required this.consecutiveHealthyHeartbeats,
    required this.quarantinedUntilMs,
    required this.remainingCooldownMs,
    required this.effectiveMaxConcurrentJobs,
  });

  final String peerId;
  final ComputePeerAdmissionState state;
  final int consecutiveEvacuations;
  final int consecutiveHealthyHeartbeats;
  final int? quarantinedUntilMs;
  final int remainingCooldownMs;
  final int effectiveMaxConcurrentJobs;

  Map<String, Object?> toJson() => <String, Object?>{
    'peerId': peerId,
    'state': state.name,
    'consecutiveEvacuations': consecutiveEvacuations,
    'consecutiveHealthyHeartbeats': consecutiveHealthyHeartbeats,
    'quarantinedUntilMs': quarantinedUntilMs,
    'remainingCooldownMs': remainingCooldownMs,
    'effectiveMaxConcurrentJobs': effectiveMaxConcurrentJobs,
  };
}

/// Deterministic pure-Dart Web-safe peer quarantine & re-admission report.
///
/// Carries three non-negotiable honesty locks: direct RTC remains unavailable,
/// verification is limited to cloud Linux local runs, and six-platform
/// real-device verification has not happened.
final class ComputeSessionPeerQuarantineReport {
  ComputeSessionPeerQuarantineReport({
    required this.sessionId,
    required this.workloadId,
    required this.nowMs,
    required this.sourceWatchdogSha256,
    required this.policy,
    required List<ComputePeerAdmissionDecision> decisions,
    required List<ComputePeerQuarantineHistory> nextHistories,
    required List<String> eligiblePeerIds,
    required List<String> probationPeerIds,
    required List<String> quarantinedPeerIds,
    required List<String> manualHoldPeerIds,
    required List<ComputePeerCapabilityProfile> schedulablePeers,
    required this.quarantineSha256,
  }) : decisions = List<ComputePeerAdmissionDecision>.unmodifiable(decisions),
       nextHistories = List<ComputePeerQuarantineHistory>.unmodifiable(
         nextHistories,
       ),
       eligiblePeerIds = List<String>.unmodifiable(eligiblePeerIds),
       probationPeerIds = List<String>.unmodifiable(probationPeerIds),
       quarantinedPeerIds = List<String>.unmodifiable(quarantinedPeerIds),
       manualHoldPeerIds = List<String>.unmodifiable(manualHoldPeerIds),
       schedulablePeers = List<ComputePeerCapabilityProfile>.unmodifiable(
         schedulablePeers,
       );

  static const String schemaId =
      'studio.computeSessionPeerQuarantineReport.v1';

  final String sessionId;
  final String workloadId;
  final int nowMs;
  final String sourceWatchdogSha256;
  final ComputePeerQuarantinePolicy policy;
  final List<ComputePeerAdmissionDecision> decisions;
  final List<ComputePeerQuarantineHistory> nextHistories;
  final List<String> eligiblePeerIds;
  final List<String> probationPeerIds;
  final List<String> quarantinedPeerIds;
  final List<String> manualHoldPeerIds;
  final List<ComputePeerCapabilityProfile> schedulablePeers;
  final String quarantineSha256;

  bool get directRtcAvailable => false;
  bool get verifiedOnLinuxOnly => true;
  bool get sixPlatformHardwareVerified => false;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'nowMs': nowMs,
    'sourceWatchdogSha256': sourceWatchdogSha256,
    'policy': policy.toJson(),
    'decisions': <Map<String, Object?>>[
      for (final decision in decisions) decision.toJson(),
    ],
    'nextHistories': <Map<String, Object?>>[
      for (final history in nextHistories) history.toJson(),
    ],
    'eligiblePeerIds': eligiblePeerIds,
    'probationPeerIds': probationPeerIds,
    'quarantinedPeerIds': quarantinedPeerIds,
    'manualHoldPeerIds': manualHoldPeerIds,
    'quarantineSha256': quarantineSha256,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
  };
}

/// Stateless, deterministic planner computing peer quarantine backoff,
/// probation concurrency capping, and manual-hold locks from a Batch 23
/// [ComputeSessionLeaseWatchdogReport].
class ComputeSessionPeerQuarantinePlanner {
  const ComputeSessionPeerQuarantinePlanner._();

  static ComputeSessionPeerQuarantineReport evaluate({
    required ComputeSessionLeaseWatchdogReport watchdogReport,
    required List<ComputePeerCapabilityProfile> peers,
    List<ComputePeerQuarantineHistory> priorHistories =
        const <ComputePeerQuarantineHistory>[],
    required ComputePeerQuarantinePolicy policy,
  }) {
    _validatePolicy(policy);

    if (peers.isEmpty) {
      throw ArgumentError.value(peers, 'peers', 'peers must not be empty');
    }

    final peerById = <String, ComputePeerCapabilityProfile>{};
    for (final peer in peers) {
      if (peer.peerId.trim().isEmpty) {
        throw ArgumentError.value(
          peer.peerId,
          'peers',
          'peerId must not be empty',
        );
      }
      if (peer.maxConcurrentJobs < 0) {
        throw ArgumentError.value(
          peer.maxConcurrentJobs,
          'peers',
          'maxConcurrentJobs must be non-negative for ${peer.peerId}',
        );
      }
      if (peerById.containsKey(peer.peerId)) {
        throw ArgumentError.value(
          peer.peerId,
          'peers',
          'Duplicate peerId: ${peer.peerId}',
        );
      }
      peerById[peer.peerId] = peer;
    }

    final verdictByPeerId = <String, ComputePeerWatchdogVerdict>{};
    for (final verdict in watchdogReport.peerVerdicts) {
      if (!peerById.containsKey(verdict.peerId)) {
        throw ArgumentError.value(
          verdict.peerId,
          'watchdogReport',
          'Unknown peerId in watchdogReport.peerVerdicts: ${verdict.peerId}',
        );
      }
      verdictByPeerId[verdict.peerId] = verdict;
    }

    final nowMs = watchdogReport.nowMs;
    final historyByPeerId = <String, ComputePeerQuarantineHistory>{};
    for (final history in priorHistories) {
      if (history.peerId.trim().isEmpty) {
        throw ArgumentError.value(
          history.peerId,
          'priorHistories',
          'priorHistory peerId must not be empty',
        );
      }
      if (!peerById.containsKey(history.peerId)) {
        throw ArgumentError.value(
          history.peerId,
          'priorHistories',
          'Unknown peerId in priorHistories: ${history.peerId}',
        );
      }
      if (historyByPeerId.containsKey(history.peerId)) {
        throw ArgumentError.value(
          history.peerId,
          'priorHistories',
          'Duplicate peerId in priorHistories: ${history.peerId}',
        );
      }
      if (history.consecutiveEvacuations < 0) {
        throw ArgumentError.value(
          history.consecutiveEvacuations,
          'priorHistories',
          'consecutiveEvacuations must be non-negative for ${history.peerId}',
        );
      }
      if (history.consecutiveHealthyHeartbeats < 0) {
        throw ArgumentError.value(
          history.consecutiveHealthyHeartbeats,
          'priorHistories',
          'consecutiveHealthyHeartbeats must be non-negative for '
              '${history.peerId}',
        );
      }
      if (history.quarantinedUntilMs != null &&
          history.quarantinedUntilMs! < 0) {
        throw ArgumentError.value(
          history.quarantinedUntilMs,
          'priorHistories',
          'quarantinedUntilMs must be non-negative for ${history.peerId}',
        );
      }
      if (history.lastEvacuatedAtMs != null &&
          (history.lastEvacuatedAtMs! < 0 ||
              history.lastEvacuatedAtMs! > nowMs)) {
        throw ArgumentError.value(
          history.lastEvacuatedAtMs,
          'priorHistories',
          'lastEvacuatedAtMs must be in [0, nowMs] for ${history.peerId}',
        );
      }
      historyByPeerId[history.peerId] = history;
    }

    final sortedPeerIds = peerById.keys.toList()..sort();
    final decisions = <ComputePeerAdmissionDecision>[];
    final nextHistories = <ComputePeerQuarantineHistory>[];
    final eligiblePeerIds = <String>[];
    final probationPeerIds = <String>[];
    final quarantinedPeerIds = <String>[];
    final manualHoldPeerIds = <String>[];
    final schedulablePeers = <ComputePeerCapabilityProfile>[];

    for (final peerId in sortedPeerIds) {
      final peer = peerById[peerId]!;
      final verdict = verdictByPeerId[peerId];
      final prior =
          historyByPeerId[peerId] ??
          ComputePeerQuarantineHistory(
            peerId: peerId,
            consecutiveEvacuations: 0,
            consecutiveHealthyHeartbeats: 0,
            quarantinedUntilMs: null,
            lastEvacuatedAtMs: null,
          );

      final evacuatedThisTick = verdict?.shouldEvacuate ?? false;
      final healthyThisTick = verdict?.health == ComputePeerLeaseHealth.healthy;

      late final ComputePeerAdmissionState state;
      late final int nextEvacuations;
      late final int nextHealthy;
      late final int? nextQuarantinedUntilMs;
      late final int? nextLastEvacuatedAtMs;
      late final int remainingCooldownMs;
      late final int effectiveMaxConcurrentJobs;

      if (prior.consecutiveEvacuations >=
          policy.maxEvacuationsBeforeManualHold) {
        state = ComputePeerAdmissionState.manualHold;
        nextEvacuations =
            evacuatedThisTick
                ? prior.consecutiveEvacuations + 1
                : prior.consecutiveEvacuations;
        nextHealthy = 0;
        nextQuarantinedUntilMs = null;
        nextLastEvacuatedAtMs =
            evacuatedThisTick ? nowMs : prior.lastEvacuatedAtMs;
        remainingCooldownMs = 0;
        effectiveMaxConcurrentJobs = 0;
      } else if (evacuatedThisTick) {
        nextEvacuations = prior.consecutiveEvacuations + 1;
        nextHealthy = 0;
        nextLastEvacuatedAtMs = nowMs;
        if (nextEvacuations >= policy.maxEvacuationsBeforeManualHold) {
          state = ComputePeerAdmissionState.manualHold;
          nextQuarantinedUntilMs = null;
          remainingCooldownMs = 0;
          effectiveMaxConcurrentJobs = 0;
        } else {
          final cooldownMs = _computeCappedCooldownMs(
            baseCooldownMs: policy.baseCooldownMs,
            maxCooldownMs: policy.maxCooldownMs,
            evacuationCount: nextEvacuations,
          );
          state = ComputePeerAdmissionState.quarantined;
          nextQuarantinedUntilMs = nowMs + cooldownMs;
          remainingCooldownMs = cooldownMs;
          effectiveMaxConcurrentJobs = 0;
        }
      } else if (prior.quarantinedUntilMs != null &&
          nowMs < prior.quarantinedUntilMs!) {
        state = ComputePeerAdmissionState.quarantined;
        nextEvacuations = prior.consecutiveEvacuations;
        nextHealthy = 0;
        nextQuarantinedUntilMs = prior.quarantinedUntilMs;
        nextLastEvacuatedAtMs = prior.lastEvacuatedAtMs;
        remainingCooldownMs = prior.quarantinedUntilMs! - nowMs;
        effectiveMaxConcurrentJobs = 0;
      } else if (prior.consecutiveEvacuations == 0) {
        state = ComputePeerAdmissionState.eligible;
        nextEvacuations = 0;
        nextHealthy =
            healthyThisTick
                ? prior.consecutiveHealthyHeartbeats + 1
                : prior.consecutiveHealthyHeartbeats;
        nextQuarantinedUntilMs = null;
        nextLastEvacuatedAtMs = prior.lastEvacuatedAtMs;
        remainingCooldownMs = 0;
        effectiveMaxConcurrentJobs = peer.maxConcurrentJobs;
      } else {
        final candidateHealthy =
            healthyThisTick
                ? prior.consecutiveHealthyHeartbeats + 1
                : prior.consecutiveHealthyHeartbeats;
        if (candidateHealthy >=
            policy.requiredHealthyHeartbeatsForReadmission) {
          state = ComputePeerAdmissionState.eligible;
          nextEvacuations = 0;
          nextHealthy = 0;
          nextQuarantinedUntilMs = null;
          nextLastEvacuatedAtMs = prior.lastEvacuatedAtMs;
          remainingCooldownMs = 0;
          effectiveMaxConcurrentJobs = peer.maxConcurrentJobs;
        } else {
          state = ComputePeerAdmissionState.probation;
          nextEvacuations = prior.consecutiveEvacuations;
          nextHealthy = candidateHealthy;
          nextQuarantinedUntilMs = null;
          nextLastEvacuatedAtMs = prior.lastEvacuatedAtMs;
          remainingCooldownMs = 0;
          effectiveMaxConcurrentJobs = min(
            peer.maxConcurrentJobs,
            policy.probationMaxConcurrentJobs,
          );
        }
      }

      decisions.add(
        ComputePeerAdmissionDecision(
          peerId: peerId,
          state: state,
          consecutiveEvacuations: nextEvacuations,
          consecutiveHealthyHeartbeats: nextHealthy,
          quarantinedUntilMs: nextQuarantinedUntilMs,
          remainingCooldownMs: remainingCooldownMs,
          effectiveMaxConcurrentJobs: effectiveMaxConcurrentJobs,
        ),
      );
      nextHistories.add(
        ComputePeerQuarantineHistory(
          peerId: peerId,
          consecutiveEvacuations: nextEvacuations,
          consecutiveHealthyHeartbeats: nextHealthy,
          quarantinedUntilMs: nextQuarantinedUntilMs,
          lastEvacuatedAtMs: nextLastEvacuatedAtMs,
        ),
      );

      switch (state) {
        case ComputePeerAdmissionState.eligible:
          eligiblePeerIds.add(peerId);
          schedulablePeers.add(peer);
        case ComputePeerAdmissionState.probation:
          probationPeerIds.add(peerId);
          schedulablePeers.add(
            ComputePeerCapabilityProfile(
              peerId: peer.peerId,
              online: peer.online,
              acceptsRemoteJobs: peer.acceptsRemoteJobs,
              hasLgplHardwareLane: peer.hasLgplHardwareLane,
              hasLgplCpuLane: peer.hasLgplCpuLane,
              gplBlocked: peer.gplBlocked,
              activeJobs: peer.activeJobs,
              maxConcurrentJobs: effectiveMaxConcurrentJobs,
              realDeviceVerified: peer.realDeviceVerified,
            ),
          );
        case ComputePeerAdmissionState.quarantined:
          quarantinedPeerIds.add(peerId);
        case ComputePeerAdmissionState.manualHold:
          manualHoldPeerIds.add(peerId);
      }
    }

    final canonicalPayload = <String, Object?>{
      'schema': ComputeSessionPeerQuarantineReport.schemaId,
      'sessionId': watchdogReport.sessionId,
      'workloadId': watchdogReport.workloadId,
      'nowMs': nowMs,
      'sourceWatchdogSha256': watchdogReport.watchdogSha256,
      'policy': policy.toJson(),
      'decisions': <Map<String, Object?>>[
        for (final decision in decisions) decision.toJson(),
      ],
      'nextHistories': <Map<String, Object?>>[
        for (final history in nextHistories) history.toJson(),
      ],
      'eligiblePeerIds': eligiblePeerIds,
      'probationPeerIds': probationPeerIds,
      'quarantinedPeerIds': quarantinedPeerIds,
      'manualHoldPeerIds': manualHoldPeerIds,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final quarantineSha256 =
        sha256.convert(utf8.encode(jsonEncode(canonicalPayload))).toString();

    return ComputeSessionPeerQuarantineReport(
      sessionId: watchdogReport.sessionId,
      workloadId: watchdogReport.workloadId,
      nowMs: nowMs,
      sourceWatchdogSha256: watchdogReport.watchdogSha256,
      policy: policy,
      decisions: decisions,
      nextHistories: nextHistories,
      eligiblePeerIds: eligiblePeerIds,
      probationPeerIds: probationPeerIds,
      quarantinedPeerIds: quarantinedPeerIds,
      manualHoldPeerIds: manualHoldPeerIds,
      schedulablePeers: schedulablePeers,
      quarantineSha256: quarantineSha256,
    );
  }

  static void _validatePolicy(ComputePeerQuarantinePolicy policy) {
    if (policy.baseCooldownMs <= 0) {
      throw ArgumentError.value(
        policy.baseCooldownMs,
        'policy.baseCooldownMs',
        'baseCooldownMs must be positive',
      );
    }
    if (policy.maxCooldownMs < policy.baseCooldownMs) {
      throw ArgumentError.value(
        policy.maxCooldownMs,
        'policy.maxCooldownMs',
        'maxCooldownMs must be >= baseCooldownMs',
      );
    }
    if (policy.requiredHealthyHeartbeatsForReadmission < 1) {
      throw ArgumentError.value(
        policy.requiredHealthyHeartbeatsForReadmission,
        'policy.requiredHealthyHeartbeatsForReadmission',
        'requiredHealthyHeartbeatsForReadmission must be >= 1',
      );
    }
    if (policy.maxEvacuationsBeforeManualHold < 1) {
      throw ArgumentError.value(
        policy.maxEvacuationsBeforeManualHold,
        'policy.maxEvacuationsBeforeManualHold',
        'maxEvacuationsBeforeManualHold must be >= 1',
      );
    }
    if (policy.probationMaxConcurrentJobs < 1) {
      throw ArgumentError.value(
        policy.probationMaxConcurrentJobs,
        'policy.probationMaxConcurrentJobs',
        'probationMaxConcurrentJobs must be >= 1',
      );
    }
  }

  static int _computeCappedCooldownMs({
    required int baseCooldownMs,
    required int maxCooldownMs,
    required int evacuationCount,
  }) {
    var cooldown = baseCooldownMs;
    for (var i = 1; i < evacuationCount; i++) {
      if (cooldown >= maxCooldownMs ~/ 2) {
        return maxCooldownMs;
      }
      cooldown *= 2;
    }
    return min(cooldown, maxCooldownMs);
  }
}
