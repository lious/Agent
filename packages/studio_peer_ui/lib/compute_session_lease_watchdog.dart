import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

/// Heartbeat timestamp snapshot for a single peer inside a compute session.
final class ComputePeerHeartbeatSample {
  const ComputePeerHeartbeatSample({
    required this.peerId,
    required this.lastHeartbeatMs,
  });

  final String peerId;
  final int lastHeartbeatMs;
}

/// Active chunk lease snapshot assigned to a peer at [leasedAtMs].
final class ComputeChunkLeaseSample {
  const ComputeChunkLeaseSample({
    required this.jobId,
    required this.assignedPeerId,
    required this.leasedAtMs,
  });

  final String jobId;
  final String assignedPeerId;
  final int leasedAtMs;
}

/// Deterministic watchdog health classification for one peer.
enum ComputePeerLeaseHealth {
  healthy,
  staleHeartbeat,
  leaseExpired,
  staleAndLeaseExpired,
}

/// Per-peer watchdog verdict ordered by [peerId].
final class ComputePeerWatchdogVerdict {
  ComputePeerWatchdogVerdict({
    required this.peerId,
    required this.health,
    required this.heartbeatAgeMs,
    required List<String> expiredJobIds,
    required this.shouldEvacuate,
  }) : expiredJobIds = List<String>.unmodifiable(expiredJobIds);

  final String peerId;
  final ComputePeerLeaseHealth health;
  final int? heartbeatAgeMs;
  final List<String> expiredJobIds;
  final bool shouldEvacuate;

  Map<String, Object?> toJson() => <String, Object?>{
    'peerId': peerId,
    'health': health.name,
    'heartbeatAgeMs': heartbeatAgeMs,
    'expiredJobIds': expiredJobIds,
    'shouldEvacuate': shouldEvacuate,
  };
}

/// Deterministic pure-Dart Web-safe watchdog report linking heartbeat/lease
/// expiration verdicts with [ComputeSessionPeerDrainPlan].
///
/// Carries three non-negotiable honesty locks: direct RTC remains unavailable,
/// verification is limited to cloud Linux local runs, and six-platform
/// real-device verification has not happened.
final class ComputeSessionLeaseWatchdogReport {
  ComputeSessionLeaseWatchdogReport({
    required this.sessionId,
    required this.workloadId,
    required this.nowMs,
    required this.heartbeatTimeoutMs,
    required this.chunkLeaseTtlMs,
    required List<ComputePeerWatchdogVerdict> peerVerdicts,
    required List<String> evacuatedPeerIds,
    required List<String> expiredLeaseJobIds,
    required this.drainPlan,
    required this.watchdogSha256,
  }) : peerVerdicts = List<ComputePeerWatchdogVerdict>.unmodifiable(peerVerdicts),
       evacuatedPeerIds = List<String>.unmodifiable(evacuatedPeerIds),
       expiredLeaseJobIds = List<String>.unmodifiable(expiredLeaseJobIds);

  static const String schemaId = 'studio.computeSessionLeaseWatchdogReport.v1';

  final String sessionId;
  final String workloadId;
  final int nowMs;
  final int heartbeatTimeoutMs;
  final int chunkLeaseTtlMs;
  final List<ComputePeerWatchdogVerdict> peerVerdicts;
  final List<String> evacuatedPeerIds;
  final List<String> expiredLeaseJobIds;
  final ComputeSessionPeerDrainPlan drainPlan;
  final String watchdogSha256;

  bool get directRtcAvailable => false;
  bool get verifiedOnLinuxOnly => true;
  bool get sixPlatformHardwareVerified => false;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'sessionId': sessionId,
    'workloadId': workloadId,
    'nowMs': nowMs,
    'heartbeatTimeoutMs': heartbeatTimeoutMs,
    'chunkLeaseTtlMs': chunkLeaseTtlMs,
    'peerVerdicts': <Map<String, Object?>>[
      for (final verdict in peerVerdicts) verdict.toJson(),
    ],
    'evacuatedPeerIds': evacuatedPeerIds,
    'expiredLeaseJobIds': expiredLeaseJobIds,
    'drainPlan': drainPlan.toJson(),
    'watchdogSha256': watchdogSha256,
    'directRtcAvailable': directRtcAvailable,
    'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
  };
}

/// Stateless, deterministic watchdog evaluating peer heartbeats and pending
/// chunk leases against an explicit monotonic clock [nowMs].
class ComputeSessionLeaseWatchdog {
  const ComputeSessionLeaseWatchdog._();

  static ComputeSessionLeaseWatchdogReport evaluate({
    required ComputeWorkloadPartitionPlan partitionPlan,
    required ComputeWorkloadAssemblyReport assemblyReport,
    required List<ComputePeerCapabilityProfile> peers,
    required List<ComputePeerHeartbeatSample> heartbeats,
    required List<ComputeChunkLeaseSample> activeLeases,
    required int nowMs,
    required int heartbeatTimeoutMs,
    required int chunkLeaseTtlMs,
    ComputeSessionRole? localRoleOverride,
  }) {
    if (nowMs < 0) {
      throw ArgumentError.value(nowMs, 'nowMs', 'nowMs must be non-negative');
    }
    if (heartbeatTimeoutMs <= 0) {
      throw ArgumentError.value(
        heartbeatTimeoutMs,
        'heartbeatTimeoutMs',
        'heartbeatTimeoutMs must be positive',
      );
    }
    if (chunkLeaseTtlMs <= 0) {
      throw ArgumentError.value(
        chunkLeaseTtlMs,
        'chunkLeaseTtlMs',
        'chunkLeaseTtlMs must be positive',
      );
    }

    final plannedJobIds = <String>{
      for (final chunk in partitionPlan.chunks) chunk.jobId,
    };
    final statusByJobId = <String, ComputeChunkAssemblyState>{
      for (final chunk in assemblyReport.chunks) chunk.jobId: chunk.state,
    };

    final peerIds = <String>{};
    for (final peer in peers) {
      final id = peer.peerId.trim();
      if (id.isEmpty) {
        throw ArgumentError.value(peer.peerId, 'peers', 'peerId must not be empty');
      }
      if (!peerIds.add(id)) {
        throw ArgumentError.value(peer.peerId, 'peers', 'duplicate peerId');
      }
    }

    final heartbeatByPeerId = <String, int>{};
    for (final sample in heartbeats) {
      final id = sample.peerId.trim();
      if (id.isEmpty) {
        throw ArgumentError.value(
          sample.peerId,
          'heartbeats',
          'heartbeat peerId must not be empty',
        );
      }
      if (heartbeatByPeerId.containsKey(id)) {
        throw ArgumentError.value(
          sample.peerId,
          'heartbeats',
          'duplicate heartbeat sample for peerId',
        );
      }
      if (sample.lastHeartbeatMs < 0 || sample.lastHeartbeatMs > nowMs) {
        throw ArgumentError.value(
          sample.lastHeartbeatMs,
          'heartbeats',
          'lastHeartbeatMs must be in [0, nowMs]',
        );
      }
      heartbeatByPeerId[id] = sample.lastHeartbeatMs;
    }

    final seenLeaseJobs = <String>{};
    final expiredJobsByPeerId = <String, List<String>>{};
    final expiredLeaseJobIds = <String>[];

    for (final lease in activeLeases) {
      final jobId = lease.jobId.trim();
      final peerId = lease.assignedPeerId.trim();
      if (jobId.isEmpty) {
        throw ArgumentError.value(
          lease.jobId,
          'activeLeases',
          'lease jobId must not be empty',
        );
      }
      if (peerId.isEmpty) {
        throw ArgumentError.value(
          lease.assignedPeerId,
          'activeLeases',
          'lease assignedPeerId must not be empty',
        );
      }
      if (!seenLeaseJobs.add(jobId)) {
        throw ArgumentError.value(
          lease.jobId,
          'activeLeases',
          'duplicate active lease for jobId',
        );
      }
      if (!plannedJobIds.contains(jobId)) {
        throw ArgumentError.value(
          lease.jobId,
          'activeLeases',
          'lease jobId does not belong to partitionPlan',
        );
      }
      if (lease.leasedAtMs < 0 || lease.leasedAtMs > nowMs) {
        throw ArgumentError.value(
          lease.leasedAtMs,
          'activeLeases',
          'leasedAtMs must be in [0, nowMs]',
        );
      }

      // Only pending chunks are subject to lease expiration; completed or
      // failed chunks are ignored idempotently.
      final chunkStatus = statusByJobId[jobId];
      if (chunkStatus == ComputeChunkAssemblyState.pending &&
          (nowMs - lease.leasedAtMs) > chunkLeaseTtlMs) {
        expiredLeaseJobIds.add(jobId);
        expiredJobsByPeerId.putIfAbsent(peerId, () => <String>[]).add(jobId);
      }
    }

    expiredLeaseJobIds.sort();

    final sortedPeerIds = peerIds.toList()..sort();
    final peerVerdicts = <ComputePeerWatchdogVerdict>[];
    final evacuatedPeerIds = <String>[];

    for (final peerId in sortedPeerIds) {
      final lastHb = heartbeatByPeerId[peerId];
      final int? heartbeatAgeMs = lastHb == null ? null : (nowMs - lastHb);
      final bool isStale =
          heartbeatAgeMs == null || heartbeatAgeMs > heartbeatTimeoutMs;

      final expiredForPeer =
          List<String>.of(expiredJobsByPeerId[peerId] ?? const <String>[])
            ..sort();
      final bool hasExpiredLease = expiredForPeer.isNotEmpty;

      final ComputePeerLeaseHealth health;
      if (isStale && hasExpiredLease) {
        health = ComputePeerLeaseHealth.staleAndLeaseExpired;
      } else if (isStale) {
        health = ComputePeerLeaseHealth.staleHeartbeat;
      } else if (hasExpiredLease) {
        health = ComputePeerLeaseHealth.leaseExpired;
      } else {
        health = ComputePeerLeaseHealth.healthy;
      }

      final shouldEvacuate = health != ComputePeerLeaseHealth.healthy;
      if (shouldEvacuate) {
        evacuatedPeerIds.add(peerId);
      }

      peerVerdicts.add(
        ComputePeerWatchdogVerdict(
          peerId: peerId,
          health: health,
          heartbeatAgeMs: heartbeatAgeMs,
          expiredJobIds: expiredForPeer,
          shouldEvacuate: shouldEvacuate,
        ),
      );
    }

    final drainPlan = ComputeSessionPeerDrainPlanner.planDrain(
      partitionPlan: partitionPlan,
      assemblyReport: assemblyReport,
      availablePeers: peers,
      explicitDrainPeerIds: evacuatedPeerIds.toSet(),
      evacuateOfflineOrIneligiblePeers: true,
      localRoleOverride: localRoleOverride,
    );

    final canonical = <String, Object?>{
      'schema': ComputeSessionLeaseWatchdogReport.schemaId,
      'sessionId': partitionPlan.sessionId,
      'workloadId': partitionPlan.workloadId,
      'nowMs': nowMs,
      'heartbeatTimeoutMs': heartbeatTimeoutMs,
      'chunkLeaseTtlMs': chunkLeaseTtlMs,
      'peerVerdicts': <Map<String, Object?>>[
        for (final verdict in peerVerdicts) verdict.toJson(),
      ],
      'evacuatedPeerIds': evacuatedPeerIds,
      'expiredLeaseJobIds': expiredLeaseJobIds,
      'drainPlanSha256': drainPlan.planSha256,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final watchdogSha256 = sha256
        .convert(utf8.encode(jsonEncode(canonical)))
        .toString();

    return ComputeSessionLeaseWatchdogReport(
      sessionId: partitionPlan.sessionId,
      workloadId: partitionPlan.workloadId,
      nowMs: nowMs,
      heartbeatTimeoutMs: heartbeatTimeoutMs,
      chunkLeaseTtlMs: chunkLeaseTtlMs,
      peerVerdicts: peerVerdicts,
      evacuatedPeerIds: evacuatedPeerIds,
      expiredLeaseJobIds: expiredLeaseJobIds,
      drainPlan: drainPlan,
      watchdogSha256: watchdogSha256,
    );
  }
}
