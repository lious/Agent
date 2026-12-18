/// Live projection bridge from `studio_peer_io` [ComputeSessionCoordinator]
/// execution (`runLocalNode` / loopback TLS `runPeerDigest`) to canonical
/// XD10 compute scheduling snapshots.
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and are never retried or bypassed.
/// This bridge does not alter any TLS wire protocol, `HarnessPlan` fields, or
/// shared project schema.
library;

import 'package:studio_store/studio_store.dart';

import 'compute_session.dart';
import 'studio_peer_io.dart';

/// Canonical schema tag for hardware codec capability advertisements.
const String kHwCodecCapabilityAdvertisementSchema =
    'studio.hwCodecCapability.v1';

/// Immutable projection of a single live compute node in the session.
final class ComputeLiveJobProjection {
  const ComputeLiveJobProjection({
    required this.jobId,
    required this.state,
    required this.rawHarnessStatus,
    this.assignedPeerId,
    this.lane = 'localCpu',
  });

  final String jobId;

  /// One of `'queued'`, `'running'`, `'completed'`, `'cancelled'`.
  final String state;

  /// Raw status string reported by `ComputeSessionCoordinator.statuses`.
  final String rawHarnessStatus;

  final String? assignedPeerId;

  /// `'localCpu'` or `'peerOffload'`.
  final String lane;

  Map<String, Object?> toJson() => <String, Object?>{
    'jobId': jobId,
    'state': state,
    'rawHarnessStatus': rawHarnessStatus,
    'assignedPeerId': assignedPeerId,
    'lane': lane,
  };
}

/// Validated peer hardware capability record ingested from
/// `studio.hwCodecCapability.v1`.
final class ComputeLivePeerCapability {
  const ComputeLivePeerCapability._({
    required this.peerId,
    required this.platform,
    required this.gplBlocked,
    required this.availableHardwareCodecs,
    required this.online,
  }) : directRtcAvailable = false;

  final String peerId;
  final String platform;
  final bool gplBlocked;

  /// Always `false`: direct RTC candidates remain disabled under hosted policy.
  final bool directRtcAvailable;
  final List<String> availableHardwareCodecs;
  final bool online;

  bool get isEligibleRemoteWorker => online && !gplBlocked;

  ComputeLivePeerCapability copyWith({bool? online}) =>
      ComputeLivePeerCapability._(
        peerId: peerId,
        platform: platform,
        gplBlocked: gplBlocked,
        availableHardwareCodecs: availableHardwareCodecs,
        online: online ?? this.online,
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': kHwCodecCapabilityAdvertisementSchema,
    'peerId': peerId,
    'platform': platform,
    'gplBlocked': gplBlocked,
    'directRtcAvailable': directRtcAvailable,
    'availableHardwareCodecs': availableHardwareCodecs,
    'online': online,
  };
}

/// Immutable live scheduling snapshot whose top-level `toJson()` fields match
/// `studio_peer_ui`'s `ComputeSessionScheduleSnapshot` 1:1.
final class ComputeLiveScheduleSnapshot {
  const ComputeLiveScheduleSnapshot._({
    required this.sessionId,
    required this.localRole,
    required this.connectedPeerCount,
    required this.availableRemoteWorkerCount,
    required this.directRtcPolicyReason,
    required this.queuedJobs,
    required this.runningJobs,
    required this.completedJobs,
    required this.cancelledJobs,
    required this.executionMode,
    required this.fallbackReason,
    required this.jobs,
    required this.peerCapabilities,
  }) : directRtcAvailable = false;

  static const String directRtcUnavailableReason =
      'Direct RTC candidates are unavailable under hosted network policy.';

  final String sessionId;

  /// `'coordinator'` or `'standalone'`.
  final String localRole;

  final int connectedPeerCount;
  final int availableRemoteWorkerCount;

  /// Always `false`: direct RTC candidates are disabled under hosted network
  /// policy and must not be retried or bypassed.
  final bool directRtcAvailable;
  final String directRtcPolicyReason;

  final int queuedJobs;
  final int runningJobs;
  final int completedJobs;
  final int cancelledJobs;

  /// `'peerOffload'` or `'localFallback'`.
  final String executionMode;
  final String? fallbackReason;

  final List<ComputeLiveJobProjection> jobs;
  final Map<String, ComputeLivePeerCapability> peerCapabilities;

  int get totalJobs => queuedJobs + runningJobs + completedJobs + cancelledJobs;
  bool get isLocalFallback => executionMode == 'localFallback';
  bool get isPeerOffload => executionMode == 'peerOffload';

  Map<String, Object?> toJson() => <String, Object?>{
    'sessionId': sessionId,
    'localRole': localRole,
    'connectedPeerCount': connectedPeerCount,
    'availableRemoteWorkerCount': availableRemoteWorkerCount,
    'directRtcAvailable': directRtcAvailable,
    'directRtcPolicyReason': directRtcPolicyReason,
    'queuedJobs': queuedJobs,
    'runningJobs': runningJobs,
    'completedJobs': completedJobs,
    'cancelledJobs': cancelledJobs,
    'totalJobs': totalJobs,
    'executionMode': executionMode,
    'fallbackReason': fallbackReason,
    'jobs': <Map<String, Object?>>[for (final job in jobs) job.toJson()],
  };
}

/// Bridges a live `studio_peer_io` [ComputeSessionCoordinator] to immutable
/// [ComputeLiveScheduleSnapshot] updates without modifying any wire protocol.
final class ComputeScheduleLiveBridge {
  ComputeScheduleLiveBridge(this.coordinator, {this.onSnapshot}) {
    _snapshot = _buildSnapshot();
  }

  final ComputeSessionCoordinator coordinator;
  final void Function(ComputeLiveScheduleSnapshot snapshot)? onSnapshot;

  final Map<String, ComputeLivePeerCapability> _peers =
      <String, ComputeLivePeerCapability>{};
  final Set<String> _inFlightNodes = <String>{};
  final Map<String, String> _nodeLane = <String, String>{};
  final Map<String, String?> _nodeAssignedPeer = <String, String?>{};

  late ComputeLiveScheduleSnapshot _snapshot;

  ComputeLiveScheduleSnapshot get snapshot => _snapshot;

  /// Re-reads [coordinator.statuses] and connectivity state, updates [snapshot],
  /// and notifies [onSnapshot].
  ComputeLiveScheduleSnapshot refresh() {
    _snapshot = _buildSnapshot();
    onSnapshot?.call(_snapshot);
    return _snapshot;
  }

  /// Validates and ingests a `studio.hwCodecCapability.v1` advertisement.
  /// Rejects forged `directRtcAvailable: true` with `DIRECT_RTC_POLICY_DISABLED`.
  ComputeLiveScheduleSnapshot ingestPeerCapabilityAdvertisement(
    Map<String, Object?> advertisement,
  ) {
    final schema = advertisement['schema'];
    if (schema != kHwCodecCapabilityAdvertisementSchema) {
      throw const StudioException('PEER_CAPABILITY_SCHEMA_INVALID');
    }
    final directRtc = advertisement['directRtcAvailable'];
    if (directRtc == true) {
      throw const StudioException('DIRECT_RTC_POLICY_DISABLED');
    }
    if (directRtc != null && directRtc is! bool) {
      throw const StudioException('PEER_CAPABILITY_SCHEMA_INVALID');
    }
    final rawPeerId = advertisement['peerId'];
    if (rawPeerId is! String || rawPeerId.trim().isEmpty) {
      throw const StudioException('PEER_ID_REQUIRED');
    }
    final peerId = rawPeerId.trim();
    final rawPlatform = advertisement['platform'];
    final platform = rawPlatform is String && rawPlatform.trim().isNotEmpty
        ? rawPlatform.trim()
        : 'unknown';
    final gplBlocked = advertisement['gplBlocked'] == true;
    final rawCodecs = advertisement['availableHardwareCodecs'];
    final codecs = <String>[];
    if (rawCodecs is List) {
      for (final item in rawCodecs) {
        if (item is String && item.trim().isNotEmpty) {
          codecs.add(item.trim());
        }
      }
    }
    codecs.sort();

    _peers[peerId] = ComputeLivePeerCapability._(
      peerId: peerId,
      platform: platform,
      gplBlocked: gplBlocked,
      availableHardwareCodecs: List<String>.unmodifiable(codecs),
      online: true,
    );
    return refresh();
  }

  /// Marks an ingested peer offline and refreshes the live scheduling snapshot.
  ComputeLiveScheduleSnapshot markPeerOffline(String peerId) {
    final trimmed = peerId.trim();
    final existing = _peers[trimmed];
    if (existing != null && existing.online) {
      _peers[trimmed] = existing.copyWith(online: false);
    }
    return refresh();
  }

  /// Executes [coordinator.runLocalNode] while emitting live `running` and final
  /// snapshots on the `localCpu` lane.
  Future<String> runLocalNodeAndRefresh(String nodeId) async {
    _inFlightNodes.add(nodeId);
    _nodeLane[nodeId] = 'localCpu';
    _nodeAssignedPeer[nodeId] = null;
    refresh();
    try {
      return await coordinator.runLocalNode(nodeId);
    } finally {
      _inFlightNodes.remove(nodeId);
      refresh();
    }
  }

  /// Executes [runPeerDigest] over loopback/LAN TLS while emitting live
  /// `running` and final snapshots on the `peerOffload` lane.
  Future<Map<String, dynamic>> runPeerDigestAndRefresh(
    PeerTlsClient client,
    Map<String, dynamic> invite,
    String nodeId, {
    required String operationId,
    String? peerId,
  }) async {
    final resolvedPeerId =
        (peerId != null && peerId.trim().isNotEmpty)
        ? peerId.trim()
        : (coordinator.peerFingerprint ?? 'paired-peer');
    _inFlightNodes.add(nodeId);
    _nodeLane[nodeId] = 'peerOffload';
    _nodeAssignedPeer[nodeId] = resolvedPeerId;
    refresh();
    try {
      return await runPeerDigest(
        client,
        invite,
        nodeId,
        operationId: operationId,
      );
    } finally {
      _inFlightNodes.remove(nodeId);
      refresh();
    }
  }

  ComputeLiveScheduleSnapshot _buildSnapshot() {
    final statuses = coordinator.statuses;
    final sortedIds = statuses.keys.toList()..sort();

    var queued = 0;
    var running = 0;
    var completed = 0;
    var cancelled = 0;
    final jobs = <ComputeLiveJobProjection>[];

    for (final id in sortedIds) {
      final raw = statuses[id] ?? 'pending';
      final state = _inFlightNodes.contains(id)
          ? 'running'
          : _mapHarnessStatus(raw);
      switch (state) {
        case 'queued':
          queued += 1;
        case 'running':
          running += 1;
        case 'completed':
          completed += 1;
        case 'cancelled':
          cancelled += 1;
      }
      jobs.add(
        ComputeLiveJobProjection(
          jobId: id,
          state: state,
          rawHarnessStatus: raw,
          assignedPeerId: _nodeAssignedPeer[id],
          lane: _nodeLane[id] ?? 'localCpu',
        ),
      );
    }

    final onlinePeers = _peers.values.where((p) => p.online).toList();
    final eligibleWorkers = onlinePeers
        .where((p) => p.isEligibleRemoteWorker)
        .length;

    final hasPairedPeer = coordinator.peerFingerprint != null;
    final connectedPeers = onlinePeers.isNotEmpty
        ? onlinePeers.length
        : (hasPairedPeer ? 1 : 0);
    final availableWorkers = onlinePeers.isNotEmpty
        ? eligibleWorkers
        : (hasPairedPeer && coordinator.isListening ? 1 : 0);

    final localRole =
        (coordinator.isListening || hasPairedPeer || connectedPeers > 0)
        ? 'coordinator'
        : 'standalone';

    final canOffload =
        localRole != 'standalone' && connectedPeers > 0 && availableWorkers > 0;
    final executionMode = canOffload ? 'peerOffload' : 'localFallback';

    final String? fallbackReason;
    if (canOffload) {
      fallbackReason = null;
    } else if (localRole == 'standalone') {
      fallbackReason =
          'Session is running in standalone mode; executing locally.';
    } else if (connectedPeers == 0) {
      fallbackReason =
          'No peer devices connected; falling back to local execution.';
    } else {
      fallbackReason =
          'No remote worker available; falling back to local execution.';
    }

    return ComputeLiveScheduleSnapshot._(
      sessionId: coordinator.id,
      localRole: localRole,
      connectedPeerCount: connectedPeers,
      availableRemoteWorkerCount: availableWorkers,
      directRtcPolicyReason:
          ComputeLiveScheduleSnapshot.directRtcUnavailableReason,
      queuedJobs: queued,
      runningJobs: running,
      completedJobs: completed,
      cancelledJobs: cancelled,
      executionMode: executionMode,
      fallbackReason: fallbackReason,
      jobs: List<ComputeLiveJobProjection>.unmodifiable(jobs),
      peerCapabilities: Map<String, ComputeLivePeerCapability>.unmodifiable(
        _peers,
      ),
    );
  }

  static String _mapHarnessStatus(String raw) {
    switch (raw) {
      case 'pending':
      case 'queued':
        return 'queued';
      case 'running':
      case 'claimed':
      case 'in_progress':
        return 'running';
      case 'committed':
      case 'succeeded':
      case 'completed':
      case 'done':
        return 'completed';
      case 'failed':
      case 'cancelled':
      case 'revoked':
      case 'fenced':
        return 'cancelled';
      default:
        return 'queued';
    }
  }
}
