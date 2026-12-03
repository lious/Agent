/// Same-session remote offload coordinator with leases and fallback.
/// Web-safe: this library does not import the dart IO library.
library;

import '../canonical_json.dart';
import '../device_profile.dart';
import '../enums.dart';
import '../model_catalog.dart';
import '../model_variant.dart';
import '../platform_router.dart';
import '../route_decision.dart';

/// Default heartbeat / lease time-to-live: 30 seconds.
const int defaultOffloadLeaseTtlMs = 30 * 1000;

/// Lifecycle of one offload request.
enum OffloadTaskStatus {
  running,
  localFallback,
  completed,
  canceled,
  unavailable,
  failed,
}

extension OffloadTaskStatusWire on OffloadTaskStatus {
  String get wireCode => name;

  static OffloadTaskStatus fromWire(String code) {
    for (final value in OffloadTaskStatus.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown OffloadTaskStatus: $code');
  }
}

/// Stable machine codes used by the coordinator.
enum OffloadErrorCode {
  none,
  requestConflict,
  peerOffline,
  peerHeartbeatTimeout,
  leaseExpired,
  noEligiblePeer,
  canceled,
  invalidArgument,
}

extension OffloadErrorCodeWire on OffloadErrorCode {
  String get wireCode => switch (this) {
    OffloadErrorCode.none => 'NONE',
    OffloadErrorCode.requestConflict => 'REQUEST_CONFLICT',
    OffloadErrorCode.peerOffline => 'PEER_OFFLINE',
    OffloadErrorCode.peerHeartbeatTimeout => 'PEER_HEARTBEAT_TIMEOUT',
    OffloadErrorCode.leaseExpired => 'LEASE_EXPIRED',
    OffloadErrorCode.noEligiblePeer => 'NO_ELIGIBLE_PEER',
    OffloadErrorCode.canceled => 'CANCELED',
    OffloadErrorCode.invalidArgument => 'INVALID_ARGUMENT',
  };

  static OffloadErrorCode fromWire(String code) {
    for (final value in OffloadErrorCode.values) {
      if (value.wireCode == code || value.name == code) {
        return value;
      }
    }
    throw FormatException('Unknown OffloadErrorCode: $code');
  }
}

/// Snapshot of one registered desktop peer.
final class OffloadPeerSnapshot {
  const OffloadPeerSnapshot({
    required this.capability,
    required this.lastHeartbeatAt,
    required this.heartbeatTtlMs,
    required this.externalLoad,
    required this.assignedCount,
    required this.alive,
    required this.reasonZh,
    required this.reasonEn,
  });

  final OnlinePeerCapability capability;
  final DateTime lastHeartbeatAt;
  final int heartbeatTtlMs;
  final int externalLoad;
  final int assignedCount;
  final bool alive;
  final String reasonZh;
  final String reasonEn;

  String get peerId => capability.peerId;

  /// Combined advertised plus coordinator-assigned load.
  int get effectiveLoad => externalLoad + assignedCount;

  DateTime get heartbeatExpiresAt =>
      lastHeartbeatAt.toUtc().add(Duration(milliseconds: heartbeatTtlMs));

  Map<String, Object?> toJson() => {
    'alive': alive,
    'assignedCount': assignedCount,
    'capability': capability.toJson(),
    'effectiveLoad': effectiveLoad,
    'externalLoad': externalLoad,
    'heartbeatExpiresAt': heartbeatExpiresAt.toIso8601String(),
    'heartbeatTtlMs': heartbeatTtlMs,
    'lastHeartbeatAt': lastHeartbeatAt.toUtc().toIso8601String(),
    'peerId': peerId,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
  };
}

/// Deterministic progress snapshot for one offload request.
final class OffloadTaskSnapshot {
  const OffloadTaskSnapshot({
    required this.requestId,
    required this.task,
    required this.status,
    required this.decision,
    required this.progress,
    required this.createdAt,
    required this.updatedAt,
    required this.errorCode,
    required this.reasonZh,
    required this.reasonEn,
    this.assignedPeerId,
    this.peerBackend,
    this.leaseExpiresAt,
    this.failedPeerId,
    this.fingerprint = '',
  });

  final String requestId;
  final ModelTaskKind task;
  final OffloadTaskStatus status;
  final ModelRouteDecision decision;
  final double progress;
  final DateTime createdAt;
  final DateTime updatedAt;
  final OffloadErrorCode errorCode;
  final String reasonZh;
  final String reasonEn;
  final String? assignedPeerId;
  final ModelBackend? peerBackend;
  final DateTime? leaseExpiresAt;
  final String? failedPeerId;
  final String fingerprint;

  bool get isTerminal =>
      status == OffloadTaskStatus.completed ||
      status == OffloadTaskStatus.canceled ||
      status == OffloadTaskStatus.unavailable ||
      status == OffloadTaskStatus.failed;

  Map<String, Object?> toJson() => {
    'assignedPeerId': assignedPeerId,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'decision': decision.toJson(),
    'errorCode': errorCode.wireCode,
    'failedPeerId': failedPeerId,
    'fingerprint': fingerprint,
    'leaseExpiresAt': leaseExpiresAt?.toUtc().toIso8601String(),
    'peerBackend': peerBackend?.name,
    'progress': progress,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'requestId': requestId,
    'status': status.wireCode,
    'task': task.name,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  String toCanonicalJson() => canonicalJson(toJson());
}

/// Result of [RemoteOffloadSessionCoordinator.submit].
final class OffloadSubmissionResult {
  const OffloadSubmissionResult({
    required this.accepted,
    required this.idempotentReplay,
    required this.conflict,
    required this.snapshot,
  });

  final bool accepted;
  final bool idempotentReplay;
  final bool conflict;
  final OffloadTaskSnapshot snapshot;

  Map<String, Object?> toJson() => {
    'accepted': accepted,
    'conflict': conflict,
    'idempotentReplay': idempotentReplay,
    'snapshot': snapshot.toJson(),
  };
}

class _PeerRecord {
  _PeerRecord({
    required this.capability,
    required this.lastHeartbeatAt,
    required this.heartbeatTtlMs,
    required this.externalLoad,
  });

  OnlinePeerCapability capability;
  DateTime lastHeartbeatAt;
  int heartbeatTtlMs;
  int externalLoad;
  bool manuallyOffline = false;
  int assignedCount = 0;
}

class _TaskRecord {
  _TaskRecord({
    required this.requestId,
    required this.task,
    required this.preference,
    required this.localProfile,
    required this.fingerprint,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    required this.decision,
    required this.progress,
    required this.errorCode,
    required this.reasonZh,
    required this.reasonEn,
    this.assignedPeerId,
    this.peerBackend,
    this.leaseExpiresAt,
    this.leaseTtlMs,
  });

  final String requestId;
  final ModelTaskKind task;
  final RoutePreference preference;
  final DeviceRuntimeProfile localProfile;
  final String fingerprint;
  final DateTime createdAt;
  DateTime updatedAt;
  OffloadTaskStatus status;
  ModelRouteDecision decision;
  double progress;
  OffloadErrorCode errorCode;
  String reasonZh;
  String reasonEn;
  String? assignedPeerId;
  ModelBackend? peerBackend;
  DateTime? leaseExpiresAt;
  int? leaseTtlMs;
  String? failedPeerId;

  OffloadTaskSnapshot snapshot() => OffloadTaskSnapshot(
    requestId: requestId,
    task: task,
    status: status,
    decision: decision,
    progress: progress,
    createdAt: createdAt,
    updatedAt: updatedAt,
    errorCode: errorCode,
    reasonZh: reasonZh,
    reasonEn: reasonEn,
    assignedPeerId: assignedPeerId,
    peerBackend: peerBackend,
    leaseExpiresAt: leaseExpiresAt,
    failedPeerId: failedPeerId,
    fingerprint: fingerprint,
  );
}

/// Same-session remote compute offload coordinator.
///
/// All time-sensitive checks use the caller-supplied [DateTime] `now`
/// so behaviour is deterministic and testable. This type never reads
/// the system wall clock.
final class RemoteOffloadSessionCoordinator {
  RemoteOffloadSessionCoordinator({
    PlatformModelRouter? router,
    ModelCatalog? catalog,
    this.defaultLeaseTtlMs = defaultOffloadLeaseTtlMs,
  }) : router = router ?? PlatformModelRouter(catalog: catalog);

  final PlatformModelRouter router;
  final int defaultLeaseTtlMs;
  final Map<String, _PeerRecord> _peers = {};
  final Map<String, _TaskRecord> _tasks = {};

  ModelCatalog get catalog => router.catalog;

  /// Register or replace a peer. [now] becomes the first heartbeat.
  OffloadPeerSnapshot registerPeer({
    required OnlinePeerCapability capability,
    required DateTime now,
    int? heartbeatTtlMs,
    int externalLoad = 0,
  }) {
    if (capability.peerId.trim().isEmpty) {
      throw ArgumentError('peerId must not be empty.');
    }
    final ttl = heartbeatTtlMs ?? defaultLeaseTtlMs;
    if (ttl <= 0) {
      throw ArgumentError('heartbeatTtlMs must be a positive integer.');
    }
    if (externalLoad < 0) {
      throw ArgumentError('externalLoad must not be negative.');
    }
    final existing = _peers[capability.peerId];
    final record =
        existing ??
        _PeerRecord(
          capability: capability,
          lastHeartbeatAt: now.toUtc(),
          heartbeatTtlMs: ttl,
          externalLoad: externalLoad,
        );
    record.capability = capability;
    record.lastHeartbeatAt = now.toUtc();
    record.heartbeatTtlMs = ttl;
    record.externalLoad = externalLoad;
    record.manuallyOffline = !capability.isOnline;
    _peers[capability.peerId] = record;
    _expire(now);
    return _peerSnapshot(record, now);
  }

  /// Refresh liveness (and optionally capability / advertised load).
  OffloadPeerSnapshot heartbeat(
    String peerId,
    DateTime now, {
    OnlinePeerCapability? updatedCapability,
    int? externalLoad,
  }) {
    final record = _requirePeer(peerId);
    record.lastHeartbeatAt = now.toUtc();
    if (updatedCapability != null) {
      if (updatedCapability.peerId != peerId) {
        throw ArgumentError(
          'updatedCapability.peerId must match the heartbeat peerId.',
        );
      }
      record.capability = updatedCapability;
      record.manuallyOffline = !updatedCapability.isOnline;
    } else if (record.manuallyOffline) {
      record.manuallyOffline = false;
      record.capability = _copyCapability(record.capability, isOnline: true);
    }
    if (externalLoad != null) {
      if (externalLoad < 0) {
        throw ArgumentError('externalLoad must not be negative.');
      }
      record.externalLoad = externalLoad;
    }
    _expire(now);
    return _peerSnapshot(record, now);
  }

  /// Explicitly mark a peer offline at [now] and fail over its tasks.
  OffloadPeerSnapshot markOffline(String peerId, DateTime now) {
    final record = _requirePeer(peerId);
    record.manuallyOffline = true;
    record.capability = _copyCapability(record.capability, isOnline: false);
    _expire(now);
    return _peerSnapshot(record, now);
  }

  List<OffloadPeerSnapshot> peers({required DateTime now}) {
    _expire(now);
    final ids = _peers.keys.toList()..sort();
    return [for (final id in ids) _peerSnapshot(_peers[id]!, now)];
  }

  bool isPeerAlive(String peerId, DateTime now) {
    final record = _peers[peerId];
    if (record == null) return false;
    return _isAlive(record, now);
  }

  /// Submit or replay an offload request. Identical [requestId] with
  /// the same fingerprint is a no-op replay; a conflicting fingerprint
  /// is rejected without mutating load.
  OffloadSubmissionResult submit({
    required String requestId,
    required ModelTaskKind task,
    required DeviceRuntimeProfile localProfile,
    required DateTime now,
    RoutePreference preference = const RoutePreference(),
    int? leaseTtlMs,
  }) {
    final id = requestId.trim();
    if (id.isEmpty) {
      throw ArgumentError('requestId must not be empty.');
    }
    final ttl = leaseTtlMs ?? defaultLeaseTtlMs;
    if (ttl <= 0) {
      throw ArgumentError('leaseTtlMs must be a positive integer.');
    }
    _expire(now);
    final fingerprint = _fingerprint(task, preference);
    final existing = _tasks[id];
    if (existing != null) {
      if (existing.fingerprint != fingerprint) {
        return OffloadSubmissionResult(
          accepted: false,
          idempotentReplay: false,
          conflict: true,
          snapshot: OffloadTaskSnapshot(
            requestId: id,
            task: existing.task,
            status: existing.status,
            decision: existing.decision,
            progress: existing.progress,
            createdAt: existing.createdAt,
            updatedAt: existing.updatedAt,
            errorCode: OffloadErrorCode.requestConflict,
            reasonZh:
                '请求 ID「$id」已绑定任务 ${existing.task.name}，与新的任务 ${task.name} 或路由偏好冲突，拒绝重复提交。',
            reasonEn:
                'Request id "$id" is already bound to task ${existing.task.name} '
                'and conflicts with a new task ${task.name} or route preference; '
                'the resubmission is rejected.',
            assignedPeerId: existing.assignedPeerId,
            peerBackend: existing.peerBackend,
            leaseExpiresAt: existing.leaseExpiresAt,
            failedPeerId: existing.failedPeerId,
            fingerprint: existing.fingerprint,
          ),
        );
      }
      return OffloadSubmissionResult(
        accepted:
            existing.status != OffloadTaskStatus.unavailable &&
            existing.status != OffloadTaskStatus.failed,
        idempotentReplay: true,
        conflict: false,
        snapshot: existing.snapshot(),
      );
    }

    final selected = _selectPeer(task, now);
    if (selected != null) {
      final peer = selected.record;
      final backend = selected.backend;
      final variant = selected.variant;
      peer.assignedCount += 1;
      final decision = ModelRouteDecision.offload(
        variant: variant,
        targetPeerId: peer.capability.peerId,
        peerBackend: backend,
        reasonZh:
            '已将任务 ${task.name} 调度到在线桌面同伴「${peer.capability.peerId}」，'
            '同伴将使用 ${_backendZh(backend)} 运行「${variant.displayName}」。',
        reasonEn:
            'Scheduled task ${task.name} onto online desktop peer '
            '"${peer.capability.peerId}", which will run ${variant.displayName} '
            'with ${_backendEn(backend)}.',
      );
      final record = _TaskRecord(
        requestId: id,
        task: task,
        preference: preference,
        localProfile: localProfile,
        fingerprint: fingerprint,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
        status: OffloadTaskStatus.running,
        decision: decision,
        progress: 0,
        errorCode: OffloadErrorCode.none,
        reasonZh: decision.reasonZh,
        reasonEn: decision.reasonEn,
        assignedPeerId: peer.capability.peerId,
        peerBackend: backend,
        leaseExpiresAt: now.toUtc().add(Duration(milliseconds: ttl)),
        leaseTtlMs: ttl,
      );
      _tasks[id] = record;
      return OffloadSubmissionResult(
        accepted: true,
        idempotentReplay: false,
        conflict: false,
        snapshot: record.snapshot(),
      );
    }

    final localDecision = router.route(
      task: task,
      profile: _profileWithLivePeers(localProfile, now, const {}),
      preference: RoutePreference(
        requestedModelId: preference.requestedModelId,
        preferredTier: preference.preferredTier,
        preferredQuantization: preference.preferredQuantization,
        allowRemoteOffload: false,
      ),
    );
    if (localDecision.availability == RouteAvailability.local) {
      final record = _TaskRecord(
        requestId: id,
        task: task,
        preference: preference,
        localProfile: localProfile,
        fingerprint: fingerprint,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
        status: OffloadTaskStatus.localFallback,
        decision: localDecision,
        progress: 0,
        errorCode: OffloadErrorCode.noEligiblePeer,
        reasonZh: '没有可调度的在线桌面同伴，已回退到本地路由：${localDecision.reasonZh}',
        reasonEn:
            'No eligible online desktop peer is available; fell back to a local '
            'route: ${localDecision.reasonEn}',
      );
      _tasks[id] = record;
      return OffloadSubmissionResult(
        accepted: true,
        idempotentReplay: false,
        conflict: false,
        snapshot: record.snapshot(),
      );
    }

    final record = _TaskRecord(
      requestId: id,
      task: task,
      preference: preference,
      localProfile: localProfile,
      fingerprint: fingerprint,
      createdAt: now.toUtc(),
      updatedAt: now.toUtc(),
      status: OffloadTaskStatus.unavailable,
      decision: localDecision,
      progress: 0,
      errorCode: OffloadErrorCode.noEligiblePeer,
      reasonZh: '没有可调度的在线桌面同伴，且本地也无法运行该任务，因此不可用。${localDecision.reasonZh}',
      reasonEn:
          'No eligible online desktop peer is available, and the local device '
          'cannot run this task either. ${localDecision.reasonEn}',
    );
    _tasks[id] = record;
    return OffloadSubmissionResult(
      accepted: false,
      idempotentReplay: false,
      conflict: false,
      snapshot: record.snapshot(),
    );
  }

  OffloadTaskSnapshot? snapshot(String requestId, {required DateTime now}) {
    _expire(now);
    return _tasks[requestId]?.snapshot();
  }

  List<OffloadTaskSnapshot> snapshots({required DateTime now}) {
    _expire(now);
    final ids = _tasks.keys.toList()..sort();
    return [for (final id in ids) _tasks[id]!.snapshot()];
  }

  OffloadTaskSnapshot updateProgress(
    String requestId,
    double progress, {
    required DateTime now,
  }) {
    _expire(now);
    final task = _requireTask(requestId);
    if (task.isTerminalForMutation) {
      throw StateError(
        'Cannot update progress of request "$requestId" in ${task.status.wireCode}.',
      );
    }
    task.progress = clampUnitInterval(progress);
    task.updatedAt = now.toUtc();
    return task.snapshot();
  }

  OffloadTaskSnapshot cancel(String requestId, {required DateTime now}) {
    _expire(now);
    final task = _requireTask(requestId);
    if (task.status == OffloadTaskStatus.canceled) {
      return task.snapshot();
    }
    if (task.status == OffloadTaskStatus.completed ||
        task.status == OffloadTaskStatus.unavailable ||
        task.status == OffloadTaskStatus.failed) {
      throw StateError(
        'Cannot cancel request "$requestId" in ${task.status.wireCode}.',
      );
    }
    _release(task);
    task.status = OffloadTaskStatus.canceled;
    task.progress = task.progress;
    task.updatedAt = now.toUtc();
    task.errorCode = OffloadErrorCode.canceled;
    task.reasonZh = '卸载请求「$requestId」已取消，同伴负载与租约已释放。';
    task.reasonEn =
        'Offload request "$requestId" was canceled; peer load and lease were released.';
    task.assignedPeerId = null;
    task.peerBackend = null;
    task.leaseExpiresAt = null;
    return task.snapshot();
  }

  OffloadTaskSnapshot complete(String requestId, {required DateTime now}) {
    _expire(now);
    final task = _requireTask(requestId);
    if (task.status == OffloadTaskStatus.completed) {
      return task.snapshot();
    }
    if (task.status != OffloadTaskStatus.running &&
        task.status != OffloadTaskStatus.localFallback) {
      throw StateError(
        'Cannot complete request "$requestId" in ${task.status.wireCode}.',
      );
    }
    _release(task);
    task.status = OffloadTaskStatus.completed;
    task.progress = 1;
    task.updatedAt = now.toUtc();
    task.errorCode = OffloadErrorCode.none;
    task.reasonZh = '卸载请求「$requestId」已完成。';
    task.reasonEn = 'Offload request "$requestId" completed.';
    task.assignedPeerId = null;
    task.leaseExpiresAt = null;
    return task.snapshot();
  }

  OffloadTaskSnapshot refresh(String requestId, {required DateTime now}) {
    _expire(now);
    return _requireTask(requestId).snapshot();
  }

  void refreshAll({required DateTime now}) => _expire(now);

  _PeerRecord _requirePeer(String peerId) {
    final record = _peers[peerId];
    if (record == null) {
      throw ArgumentError('Unknown peer id "$peerId".');
    }
    return record;
  }

  _TaskRecord _requireTask(String requestId) {
    final record = _tasks[requestId];
    if (record == null) {
      throw ArgumentError('Unknown request id "$requestId".');
    }
    return record;
  }

  bool _isAlive(_PeerRecord record, DateTime now) {
    if (record.manuallyOffline || !record.capability.isOnline) return false;
    return now.toUtc().isBefore(
      record.lastHeartbeatAt.toUtc().add(
        Duration(milliseconds: record.heartbeatTtlMs),
      ),
    );
  }

  void _expire(DateTime now) {
    for (final task in _tasks.values.toList()) {
      if (task.status != OffloadTaskStatus.running) continue;
      final peerId = task.assignedPeerId;
      if (peerId == null) continue;
      final record = _peers[peerId];
      OffloadErrorCode? code;
      if (record == null) {
        code = OffloadErrorCode.peerOffline;
      } else if (record.manuallyOffline || !record.capability.isOnline) {
        code = OffloadErrorCode.peerOffline;
      } else if (!_isAlive(record, now)) {
        code = OffloadErrorCode.peerHeartbeatTimeout;
      } else if (task.leaseExpiresAt != null &&
          !now.toUtc().isBefore(task.leaseExpiresAt!.toUtc())) {
        code = OffloadErrorCode.leaseExpired;
      }
      if (code != null) {
        _fallback(task, now, code);
      }
    }
  }

  void _fallback(_TaskRecord task, DateTime now, OffloadErrorCode code) {
    final failedPeerId = task.assignedPeerId;
    _release(task);
    task.failedPeerId = failedPeerId;
    final excluded = <String>{
      ?failedPeerId,
      for (final entry in _peers.entries)
        if (!_isAlive(entry.value, now)) entry.key,
    };
    final causeZh = switch (code) {
      OffloadErrorCode.peerHeartbeatTimeout => '同伴「$failedPeerId」心跳超时',
      OffloadErrorCode.leaseExpired => '同伴「$failedPeerId」的任务租约已过期',
      OffloadErrorCode.peerOffline => '同伴「$failedPeerId」已离线',
      _ => '同伴「$failedPeerId」不可用',
    };
    final causeEn = switch (code) {
      OffloadErrorCode.peerHeartbeatTimeout =>
        'Peer "$failedPeerId" heartbeat timed out',
      OffloadErrorCode.leaseExpired =>
        'The task lease on peer "$failedPeerId" expired',
      OffloadErrorCode.peerOffline => 'Peer "$failedPeerId" went offline',
      _ => 'Peer "$failedPeerId" is unavailable',
    };

    final decision = router.route(
      task: task.task,
      profile: _profileWithLivePeers(task.localProfile, now, excluded),
      preference: task.preference,
    );
    task.updatedAt = now.toUtc();
    task.errorCode = code;
    task.assignedPeerId = null;
    task.peerBackend = null;
    task.leaseExpiresAt = null;

    if (decision.availability == RouteAvailability.local) {
      task.status = OffloadTaskStatus.localFallback;
      task.decision = decision;
      task.reasonZh = '$causeZh，已回退到本地降档路由：${decision.reasonZh}';
      task.reasonEn =
          '$causeEn; fell back to a local downgraded route: ${decision.reasonEn}';
      return;
    }
    if (decision.availability == RouteAvailability.remoteOffload &&
        decision.targetPeerId != null &&
        !excluded.contains(decision.targetPeerId)) {
      final next = _peers[decision.targetPeerId!];
      if (next != null && _isAlive(next, now)) {
        next.assignedCount += 1;
        final ttl = task.leaseTtlMs ?? defaultLeaseTtlMs;
        task.status = OffloadTaskStatus.running;
        task.decision = decision;
        task.assignedPeerId = decision.targetPeerId;
        task.peerBackend = decision.peerBackend;
        task.leaseExpiresAt = now.toUtc().add(Duration(milliseconds: ttl));
        task.reasonZh = '$causeZh，已改派到在线桌面同伴「${decision.targetPeerId}」。';
        task.reasonEn =
            '$causeEn; reassigned to online desktop peer "${decision.targetPeerId}".';
        return;
      }
    }

    task.status = OffloadTaskStatus.unavailable;
    task.decision = decision;
    task.reasonZh = '$causeZh，且本地也无法运行该任务，因此不可用。${decision.reasonZh}';
    task.reasonEn =
        '$causeEn, and the local device cannot run this task either. '
        '${decision.reasonEn}';
  }

  void _release(_TaskRecord task) {
    final peerId = task.assignedPeerId;
    if (peerId == null) return;
    final record = _peers[peerId];
    if (record != null && record.assignedCount > 0) {
      record.assignedCount -= 1;
    }
    task.assignedPeerId = null;
    task.leaseExpiresAt = null;
  }

  _SelectedPeer? _selectPeer(ModelTaskKind task, DateTime now) {
    _SelectedPeer? best;
    for (final record in _peers.values) {
      if (!_isAlive(record, now)) continue;
      if (!record.capability.canAcceptOffload) continue;
      if (!record.capability.supportsTask(task)) continue;
      final fit = _bestVariantForPeer(record.capability, task);
      if (fit == null) continue;
      final candidate = _SelectedPeer(
        record: record,
        backend: fit.backend,
        variant: fit.variant,
        accelScore: _accelScore(record.capability),
      );
      if (_isBetter(candidate, best)) {
        best = candidate;
      }
    }
    return best;
  }

  bool _isBetter(_SelectedPeer candidate, _SelectedPeer? current) {
    if (current == null) return true;
    if (candidate.accelScore != current.accelScore) {
      return candidate.accelScore > current.accelScore;
    }
    final load = candidate.record.externalLoad + candidate.record.assignedCount;
    final otherLoad =
        current.record.externalLoad + current.record.assignedCount;
    if (load != otherLoad) return load < otherLoad;
    if (candidate.record.capability.availableMemoryMb !=
        current.record.capability.availableMemoryMb) {
      return candidate.record.capability.availableMemoryMb >
          current.record.capability.availableMemoryMb;
    }
    return candidate.record.capability.peerId.compareTo(
          current.record.capability.peerId,
        ) <
        0;
  }

  ({ModelVariantSpec variant, ModelBackend backend})? _bestVariantForPeer(
    OnlinePeerCapability peer,
    ModelTaskKind task,
  ) {
    final peerProfile = DeviceRuntimeProfile(
      platform: peer.platform,
      availableMemoryMb: peer.availableMemoryMb,
      availableDiskMb: peer.availableDiskMb,
      accelerators: _acceleratorsFrom(peer.supportedBackends),
      thermalState: ThermalState.nominal,
      isCharging: true,
    );
    final decision = router.route(
      task: task,
      profile: peerProfile,
      preference: const RoutePreference(allowRemoteOffload: false),
    );
    if (decision.availability != RouteAvailability.local ||
        decision.selectedVariant == null ||
        decision.selectedBackend == null) {
      return null;
    }
    return (
      variant: decision.selectedVariant!,
      backend: decision.selectedBackend!,
    );
  }

  int _accelScore(OnlinePeerCapability peer) {
    final backends = peer.supportedBackends;
    var score = 0;
    void consider(ModelBackend backend, int value) {
      if (backends.isEmpty || backends.contains(backend)) {
        if (value > score) score = value;
      }
    }

    if (backends.isEmpty) {
      return 0;
    }
    consider(ModelBackend.cuda, 40);
    consider(ModelBackend.coremlMetal, 40);
    consider(ModelBackend.directml, 35);
    consider(ModelBackend.vulkan, 30);
    consider(ModelBackend.nnapi, 20);
    consider(ModelBackend.webGpu, 10);
    consider(ModelBackend.cpuInt8, 0);
    return score;
  }

  DeviceRuntimeProfile _profileWithLivePeers(
    DeviceRuntimeProfile source,
    DateTime now,
    Set<String> excludedPeerIds,
  ) {
    final live = <OnlinePeerCapability>[];
    final seen = <String>{};
    void add(OnlinePeerCapability peer) {
      if (excludedPeerIds.contains(peer.peerId) || !seen.add(peer.peerId)) {
        return;
      }
      final record = _peers[peer.peerId];
      if (record != null) {
        if (!_isAlive(record, now) ||
            excludedPeerIds.contains(record.capability.peerId)) {
          return;
        }
        live.add(record.capability);
        return;
      }
      if (peer.canAcceptOffload) {
        live.add(peer);
      }
    }

    for (final record in _peers.values) {
      add(record.capability);
    }
    for (final peer in source.onlinePeers) {
      add(peer);
    }
    return DeviceRuntimeProfile(
      platform: source.platform,
      availableMemoryMb: source.availableMemoryMb,
      availableDiskMb: source.availableDiskMb,
      accelerators: source.accelerators,
      batteryLevelPercent: source.batteryLevelPercent,
      isCharging: source.isCharging,
      thermalState: source.thermalState,
      onlinePeers: live,
    );
  }

  OffloadPeerSnapshot _peerSnapshot(_PeerRecord record, DateTime now) {
    final alive = _isAlive(record, now);
    return OffloadPeerSnapshot(
      capability: record.capability,
      lastHeartbeatAt: record.lastHeartbeatAt,
      heartbeatTtlMs: record.heartbeatTtlMs,
      externalLoad: record.externalLoad,
      assignedCount: record.assignedCount,
      alive: alive,
      reasonZh: alive
          ? '同伴「${record.capability.peerId}」在线，心跳有效。'
          : record.manuallyOffline
          ? '同伴「${record.capability.peerId}」已离线。'
          : '同伴「${record.capability.peerId}」心跳已超时。',
      reasonEn: alive
          ? 'Peer "${record.capability.peerId}" is online with a valid heartbeat.'
          : record.manuallyOffline
          ? 'Peer "${record.capability.peerId}" is offline.'
          : 'Peer "${record.capability.peerId}" heartbeat has timed out.',
    );
  }
}

class _SelectedPeer {
  const _SelectedPeer({
    required this.record,
    required this.backend,
    required this.variant,
    required this.accelScore,
  });

  final _PeerRecord record;
  final ModelBackend backend;
  final ModelVariantSpec variant;
  final int accelScore;
}

extension on _TaskRecord {
  bool get isTerminalForMutation =>
      status == OffloadTaskStatus.completed ||
      status == OffloadTaskStatus.canceled ||
      status == OffloadTaskStatus.unavailable ||
      status == OffloadTaskStatus.failed;
}

/// Clamp [value] into `[0.0, 1.0]`. NaN / infinity become `0`.
double clampUnitInterval(double value) {
  if (value.isNaN || value.isInfinite || value.isNegative) return 0;
  if (value > 1) return 1;
  return value;
}

String _fingerprint(ModelTaskKind task, RoutePreference preference) {
  return [
    task.name,
    preference.requestedModelId ?? '',
    preference.preferredTier?.name ?? '',
    preference.preferredQuantization?.name ?? '',
    preference.allowRemoteOffload ? '1' : '0',
  ].join('|');
}

OnlinePeerCapability _copyCapability(
  OnlinePeerCapability source, {
  required bool isOnline,
}) {
  return OnlinePeerCapability(
    peerId: source.peerId,
    platform: source.platform,
    availableMemoryMb: source.availableMemoryMb,
    availableDiskMb: source.availableDiskMb,
    supportedTasks: source.supportedTasks,
    supportedBackends: source.supportedBackends,
    isOnline: isOnline,
    isSchedulable: source.isSchedulable,
  );
}

AcceleratorProfile _acceleratorsFrom(Set<ModelBackend> backends) {
  return AcceleratorProfile(
    hasCoreMl: backends.contains(ModelBackend.coremlMetal),
    hasMetal: backends.contains(ModelBackend.coremlMetal),
    hasDirectMl: backends.contains(ModelBackend.directml),
    hasCuda: backends.contains(ModelBackend.cuda),
    hasVulkan: backends.contains(ModelBackend.vulkan),
    hasNnapi: backends.contains(ModelBackend.nnapi),
    hasWebGpu: backends.contains(ModelBackend.webGpu),
    hasWasmSimd: backends.contains(ModelBackend.wasm),
  );
}

String _backendZh(ModelBackend backend) => switch (backend) {
  ModelBackend.coremlMetal => 'Core ML/Metal',
  ModelBackend.directml => 'DirectML',
  ModelBackend.cuda => 'CUDA',
  ModelBackend.vulkan => 'Vulkan',
  ModelBackend.nnapi => 'NNAPI',
  ModelBackend.cpuInt8 => 'CPU int8',
  ModelBackend.webGpu => 'WebGPU',
  ModelBackend.wasm => 'WASM',
  ModelBackend.remotePeerOffload => '跨端卸载',
};

String _backendEn(ModelBackend backend) => switch (backend) {
  ModelBackend.coremlMetal => 'Core ML/Metal',
  ModelBackend.directml => 'DirectML',
  ModelBackend.cuda => 'CUDA',
  ModelBackend.vulkan => 'Vulkan',
  ModelBackend.nnapi => 'NNAPI',
  ModelBackend.cpuInt8 => 'CPU int8',
  ModelBackend.webGpu => 'WebGPU',
  ModelBackend.wasm => 'WASM',
  ModelBackend.remotePeerOffload => 'remote peer offload',
};
