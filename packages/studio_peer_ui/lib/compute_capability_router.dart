/// Pure-Dart (zero `dart:io`, zero Flutter UI) XD10 same-session cross-device
/// compute capability matcher and honest local-fallback router.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant). Never simulates remote
/// acceleration or bypasses LGPL/GPL commercial distribution guards.
library;

import 'compute_schedule_view_model.dart';

/// Deterministic machine-readable reason when a job falls back to local CPU.
enum ComputeFallbackCode {
  standaloneRole,
  noOnlineWorker,
  lgplPolicyBlocked,
  noEligibleCapability,
}

/// Immutable peer compute capability profile for XD10 routing.
final class ComputePeerCapabilityProfile {
  const ComputePeerCapabilityProfile({
    required this.peerId,
    required this.online,
    required this.acceptsRemoteJobs,
    required this.hasLgplHardwareLane,
    required this.hasLgplCpuLane,
    this.gplBlocked = false,
    this.activeJobs = 0,
    this.maxConcurrentJobs = 1,
    this.realDeviceVerified = false,
  });

  final String peerId;
  final bool online;
  final bool acceptsRemoteJobs;
  final bool hasLgplHardwareLane;
  final bool hasLgplCpuLane;
  final bool gplBlocked;
  final int activeJobs;
  final int maxConcurrentJobs;
  final bool realDeviceVerified;

  bool get hasAvailableCapacity =>
      online &&
      acceptsRemoteJobs &&
      activeJobs >= 0 &&
      maxConcurrentJobs > 0 &&
      activeJobs < maxConcurrentJobs;

  /// Parses a `studio.hwCodecCapability.v1` advertisement map produced by
  /// `HwPortDiagnosticsReport.toPeerCapabilityAdvertisement`.
  ///
  /// Rejects invalid schemas, empty `deviceId`, forged `directRtcAvailable == true`,
  /// or malformed `platforms` lists with [FormatException].
  factory ComputePeerCapabilityProfile.fromCapabilityAdvertisement(
    Map<String, Object?> ad, {
    required bool online,
    required bool acceptsRemoteJobs,
    int activeJobs = 0,
    int maxConcurrentJobs = 1,
  }) {
    final schema = ad['schema'];
    if (schema != 'studio.hwCodecCapability.v1') {
      throw FormatException('Unsupported capability schema: $schema');
    }
    final deviceId = ad['deviceId'];
    if (deviceId is! String || deviceId.trim().isEmpty) {
      throw const FormatException('deviceId must be a non-empty string');
    }
    final directRtcAvailable = ad['directRtcAvailable'];
    if (directRtcAvailable is! bool || directRtcAvailable) {
      throw const FormatException('DIRECT_RTC_POLICY_VIOLATION');
    }
    final hasRealDevice = ad['hasAnyRealDeviceVerification'];
    if (hasRealDevice is! bool) {
      throw const FormatException(
        'hasAnyRealDeviceVerification must be a boolean',
      );
    }
    final rawPlatforms = ad['platforms'];
    if (rawPlatforms is! List) {
      throw const FormatException('platforms must be a JSON list');
    }

    var hasLgplHardwareLane = false;
    var hasLgplCpuLane = false;
    var gplBlocked = false;

    for (final entry in rawPlatforms) {
      if (entry is! Map) {
        throw const FormatException('each platform entry must be a JSON map');
      }
      final verdict = entry['lgplPolicyVerdict'];
      if (verdict is! String) {
        throw const FormatException('lgplPolicyVerdict must be a string');
      }
      switch (verdict) {
        case 'gplForbidden':
          gplBlocked = true;
        case 'lgplHardware':
          hasLgplHardwareLane = true;
        case 'lgplCpuFallback':
          hasLgplCpuLane = true;
        case 'codecNotAvailable':
        case 'notProbed':
          break;
        default:
          throw FormatException('Unknown lgplPolicyVerdict: $verdict');
      }
    }

    return ComputePeerCapabilityProfile(
      peerId: deviceId,
      online: online,
      acceptsRemoteJobs: acceptsRemoteJobs,
      hasLgplHardwareLane: hasLgplHardwareLane,
      hasLgplCpuLane: hasLgplCpuLane,
      gplBlocked: gplBlocked,
      activeJobs: activeJobs,
      maxConcurrentJobs: maxConcurrentJobs,
      realDeviceVerified: hasRealDevice,
    );
  }
}

/// Capability requirement for a single scheduled XD10 compute job.
final class ComputeJobRequirement {
  const ComputeJobRequirement({
    required this.jobId,
    this.preferHardwareLane = true,
    this.allowCpuFallback = true,
  });

  final String jobId;
  final bool preferHardwareLane;
  final bool allowCpuFallback;
}

/// Immutable deterministic routing decision for an XD10 compute job.
final class ComputeRoutingDecision {
  const ComputeRoutingDecision._({
    required this.jobId,
    required this.executionMode,
    required this.selectedPeerId,
    required this.selectedLane,
    required this.fallbackCode,
    required this.fallbackReason,
  }) : directRtcAvailable = false;

  const ComputeRoutingDecision.peerOffload({
    required String jobId,
    required String selectedPeerId,
    required String selectedLane,
  }) : this._(
         jobId: jobId,
         executionMode: ComputeExecutionMode.peerOffload,
         selectedPeerId: selectedPeerId,
         selectedLane: selectedLane,
         fallbackCode: null,
         fallbackReason: null,
       );

  const ComputeRoutingDecision.localFallback({
    required String jobId,
    required ComputeFallbackCode fallbackCode,
    required String fallbackReason,
  }) : this._(
         jobId: jobId,
         executionMode: ComputeExecutionMode.localFallback,
         selectedPeerId: null,
         selectedLane: 'localCpu',
         fallbackCode: fallbackCode,
         fallbackReason: fallbackReason,
       );

  final String jobId;
  final ComputeExecutionMode executionMode;
  final String? selectedPeerId;
  final String selectedLane;

  /// Always `false`: direct RTC candidates remain unavailable under hosted
  /// network policy and must never be retried or bypassed.
  final bool directRtcAvailable;
  final ComputeFallbackCode? fallbackCode;
  final String? fallbackReason;

  Map<String, Object?> toJson() => <String, Object?>{
    'jobId': jobId,
    'executionMode': executionMode.name,
    'selectedPeerId': selectedPeerId,
    'selectedLane': selectedLane,
    'directRtcAvailable': directRtcAvailable,
    'fallbackCode': fallbackCode?.name,
    'fallbackReason': fallbackReason,
  };
}

/// Pure-Dart deterministic XD10 compute capability router.
final class ComputeCapabilityRouter {
  const ComputeCapabilityRouter._();

  static ComputeRoutingDecision routeJob({
    required ComputeSessionRole localRole,
    required ComputeJobRequirement requirement,
    required List<ComputePeerCapabilityProfile> peers,
  }) {
    if (localRole == ComputeSessionRole.standalone) {
      return ComputeRoutingDecision.localFallback(
        jobId: requirement.jobId,
        fallbackCode: ComputeFallbackCode.standaloneRole,
        fallbackReason:
            'Local session role is standalone; executing on local CPU.',
      );
    }

    final availableWorkers = [
      for (final peer in peers)
        if (peer.hasAvailableCapacity) peer,
    ];
    if (availableWorkers.isEmpty) {
      return ComputeRoutingDecision.localFallback(
        jobId: requirement.jobId,
        fallbackCode: ComputeFallbackCode.noOnlineWorker,
        fallbackReason:
            'No online peer worker with free capacity; falling back to local CPU.',
      );
    }

    final lgplCompliant = [
      for (final peer in availableWorkers)
        if (!peer.gplBlocked) peer,
    ];
    if (lgplCompliant.isEmpty) {
      return ComputeRoutingDecision.localFallback(
        jobId: requirement.jobId,
        fallbackCode: ComputeFallbackCode.lgplPolicyBlocked,
        fallbackReason:
            'All online peer workers are blocked by LGPL/GPL commercial policy; falling back to local CPU.',
      );
    }

    int comparePeers(
      ComputePeerCapabilityProfile a,
      ComputePeerCapabilityProfile b,
    ) {
      final byLoad = a.activeJobs.compareTo(b.activeJobs);
      if (byLoad != 0) return byLoad;
      return a.peerId.compareTo(b.peerId);
    }

    final hwCandidates = [
      for (final peer in lgplCompliant)
        if (peer.hasLgplHardwareLane) peer,
    ]..sort(comparePeers);

    final cpuCandidates = [
      for (final peer in lgplCompliant)
        if (peer.hasLgplCpuLane) peer,
    ]..sort(comparePeers);

    if (requirement.preferHardwareLane) {
      if (hwCandidates.isNotEmpty) {
        return ComputeRoutingDecision.peerOffload(
          jobId: requirement.jobId,
          selectedPeerId: hwCandidates.first.peerId,
          selectedLane: 'lgplHardware',
        );
      }
      if (requirement.allowCpuFallback && cpuCandidates.isNotEmpty) {
        return ComputeRoutingDecision.peerOffload(
          jobId: requirement.jobId,
          selectedPeerId: cpuCandidates.first.peerId,
          selectedLane: 'lgplCpuFallback',
        );
      }
    } else {
      if (cpuCandidates.isNotEmpty) {
        return ComputeRoutingDecision.peerOffload(
          jobId: requirement.jobId,
          selectedPeerId: cpuCandidates.first.peerId,
          selectedLane: 'lgplCpuFallback',
        );
      }
      if (hwCandidates.isNotEmpty) {
        return ComputeRoutingDecision.peerOffload(
          jobId: requirement.jobId,
          selectedPeerId: hwCandidates.first.peerId,
          selectedLane: 'lgplHardware',
        );
      }
    }

    return ComputeRoutingDecision.localFallback(
      jobId: requirement.jobId,
      fallbackCode: ComputeFallbackCode.noEligibleCapability,
      fallbackReason:
          'No online LGPL-compliant peer satisfies requested compute lane; falling back to local CPU.',
    );
  }
}
