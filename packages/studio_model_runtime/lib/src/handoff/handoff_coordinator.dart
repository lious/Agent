/// Same-session cross-device job lease, takeover, and checkpoint sync.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../canonical_json.dart';
import '../download/integrity.dart';
import '../enums.dart';
import 'handoff_enums.dart';
import 'handoff_json.dart';
import 'job_checkpoint.dart';
import 'job_journal.dart';

/// Default heartbeat / lease time-to-live: 30 seconds.
const int defaultHandoffLeaseTtlMs = 30 * 1000;

/// Capability of a same-session peer that may run a handoff job.
final class HandoffPeerCapability {
  const HandoffPeerCapability({
    required this.peerId,
    required this.platform,
    required this.availableMemoryMb,
    this.supportedJobs = const {},
    this.isOnline = true,
    this.isSchedulable = true,
  });

  final String peerId;
  final StudioPlatform platform;
  final int availableMemoryMb;
  final Set<HandoffJobKind> supportedJobs;
  final bool isOnline;
  final bool isSchedulable;

  bool get canAcceptWork => isOnline && isSchedulable;

  bool supportsJob(HandoffJobKind kind) =>
      supportedJobs.isEmpty || supportedJobs.contains(kind);

  Map<String, Object?> toJson() => {
    'availableMemoryMb': availableMemoryMb,
    'isOnline': isOnline,
    'isSchedulable': isSchedulable,
    'peerId': peerId,
    'platform': platform.name,
    'supportedJobs': [
      for (final kind
          in (supportedJobs.toList()..sort((a, b) => a.name.compareTo(b.name))))
        kind.wireCode,
    ],
  };

  factory HandoffPeerCapability.fromJson(Map<String, Object?> json) {
    final jobsRaw = json['supportedJobs'];
    final jobs = <HandoffJobKind>{};
    if (jobsRaw != null) {
      if (jobsRaw is! List) {
        throw const FormatException('Field "supportedJobs" must be a list.');
      }
      for (final item in jobsRaw) {
        if (item is! String) {
          throw const FormatException(
            'Field "supportedJobs" must contain string enum names.',
          );
        }
        jobs.add(HandoffJobKindWire.fromWire(item));
      }
    }
    return HandoffPeerCapability(
      peerId: readString(json, 'peerId'),
      platform: _platformFromWire(readString(json, 'platform')),
      availableMemoryMb: readInt(json, 'availableMemoryMb'),
      supportedJobs: jobs,
      isOnline: readBool(json, 'isOnline', defaultValue: true),
      isSchedulable: readBool(json, 'isSchedulable', defaultValue: true),
    );
  }
}

StudioPlatform _platformFromWire(String code) {
  for (final value in StudioPlatform.values) {
    if (value.name == code) return value;
  }
  throw FormatException('Unknown StudioPlatform: $code');
}

/// Snapshot of one registered peer at an explicit [now].
final class HandoffPeerSnapshot {
  const HandoffPeerSnapshot({
    required this.capability,
    required this.lastHeartbeatAt,
    required this.heartbeatTtlMs,
    required this.externalLoad,
    required this.assignedCount,
    required this.alive,
    required this.reasonZh,
    required this.reasonEn,
  });

  final HandoffPeerCapability capability;
  final DateTime lastHeartbeatAt;
  final int heartbeatTtlMs;
  final int externalLoad;
  final int assignedCount;
  final bool alive;
  final String reasonZh;
  final String reasonEn;

  String get peerId => capability.peerId;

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

/// Result of a coordinator mutation (start, progress, verify, takeover).
final class HandoffActionResult {
  const HandoffActionResult({
    required this.accepted,
    required this.code,
    required this.reasonZh,
    required this.reasonEn,
    this.job,
    this.remainingWork = const [],
    this.audit,
    this.verification,
    this.idempotentReplay = false,
  });

  final bool accepted;
  final HandoffErrorCode code;
  final String reasonZh;
  final String reasonEn;
  final JobCheckpointSnapshot? job;
  final List<HandoffChunkSnapshot> remainingWork;
  final HandoffJournalAudit? audit;
  final HandoffChunkVerification? verification;
  final bool idempotentReplay;

  Map<String, Object?> toJson() => {
    'accepted': accepted,
    'audit': audit?.toJson(),
    'code': code.wireCode,
    'idempotentReplay': idempotentReplay,
    'job': job?.toJson(),
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'remainingWork': [for (final chunk in remainingWork) chunk.toJson()],
    'verification': verification?.integrity.toJson(),
  };
}

class _PeerRecord {
  _PeerRecord({
    required this.capability,
    required this.lastHeartbeatAt,
    required this.heartbeatTtlMs,
    required this.externalLoad,
  });

  HandoffPeerCapability capability;
  DateTime lastHeartbeatAt;
  int heartbeatTtlMs;
  int externalLoad;
  bool manuallyOffline = false;
  int assignedCount = 0;

  String get peerId => capability.peerId;

  int get effectiveLoad => externalLoad + assignedCount;
}

class _JobRecord {
  _JobRecord({
    required this.snapshot,
    required this.fingerprint,
    required this.leaseTtlMs,
  });

  JobCheckpointSnapshot snapshot;
  final String fingerprint;
  int leaseTtlMs;
}

/// Coordinates same-session cross-device execution, leases, and journals.
///
/// Every time-sensitive check uses the caller-supplied [DateTime] `now`.
/// This type never reads the system wall clock.
final class CrossDeviceHandoffCoordinator {
  CrossDeviceHandoffCoordinator({
    this.defaultLeaseTtlMs = defaultHandoffLeaseTtlMs,
    CrossDeviceJobJournal? journal,
    this.verifier = const ModelIntegrityVerifier(),
  }) : journal = journal ?? CrossDeviceJobJournal() {
    if (defaultLeaseTtlMs <= 0) {
      throw ArgumentError('defaultLeaseTtlMs must be a positive integer.');
    }
  }

  final int defaultLeaseTtlMs;
  final CrossDeviceJobJournal journal;
  final ModelIntegrityVerifier verifier;
  final Map<String, _PeerRecord> _peers = {};
  final Map<String, _JobRecord> _jobs = {};

  List<JobCheckpointSnapshot> get jobs {
    final ids = _jobs.keys.toList()..sort();
    return [for (final id in ids) _jobs[id]!.snapshot];
  }

  JobCheckpointSnapshot? job(String jobId) => _jobs[jobId]?.snapshot;

  /// Remaining unverified / unfinished chunks for [jobId].
  List<HandoffChunkSnapshot> remainingWork(String jobId) =>
      _jobs[jobId]?.snapshot.remainingWork ?? const [];

  /// Register or replace a peer. [now] becomes the first heartbeat.
  HandoffPeerSnapshot registerPeer({
    required HandoffPeerCapability capability,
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
    if (capability.availableMemoryMb < 0) {
      throw ArgumentError('availableMemoryMb must not be negative.');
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
    _reconcile(now);
    return _peerSnapshot(record, now);
  }

  HandoffPeerSnapshot heartbeat(
    String peerId,
    DateTime now, {
    HandoffPeerCapability? updatedCapability,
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
    // Renew leases held by this peer.
    for (final job in _jobs.values) {
      if (job.snapshot.ownerPeerId == peerId && !job.snapshot.isTerminal) {
        job.snapshot = job.snapshot.copyWith(
          leaseExpiresAt: now.toUtc().add(
            Duration(milliseconds: job.leaseTtlMs),
          ),
          updatedAt: now,
        );
      }
    }
    _reconcile(now);
    return _peerSnapshot(record, now);
  }

  HandoffPeerSnapshot markOffline(String peerId, DateTime now) {
    final record = _requirePeer(peerId);
    record.manuallyOffline = true;
    record.capability = _copyCapability(record.capability, isOnline: false);
    _reconcile(now);
    return _peerSnapshot(record, now);
  }

  List<HandoffPeerSnapshot> peers({required DateTime now}) {
    _reconcile(now);
    final ids = _peers.keys.toList()..sort();
    return [for (final id in ids) _peerSnapshot(_peers[id]!, now)];
  }

  bool isPeerAlive(String peerId, DateTime now) {
    final record = _peers[peerId];
    if (record == null) return false;
    return _isAlive(record, now);
  }

  /// Start a new job or replay an identical start. Conflicting plans
  /// with the same [jobId] are rejected.
  HandoffActionResult startJob({
    required String jobId,
    required String sessionId,
    required HandoffJobKind jobKind,
    required int totalStages,
    required List<HandoffChunkSnapshot> chunks,
    required DateTime now,
    String? ownerPeerId,
    String? eventId,
    int? leaseTtlMs,
    String emittedByPeerId = 'coordinator',
  }) {
    final id = jobId.trim();
    if (id.isEmpty) {
      throw ArgumentError('jobId must not be empty.');
    }
    final ttl = leaseTtlMs ?? defaultLeaseTtlMs;
    if (ttl <= 0) {
      throw ArgumentError('leaseTtlMs must be a positive integer.');
    }
    _reconcile(now);
    final fingerprint = _fingerprint(
      sessionId: sessionId,
      jobKind: jobKind,
      totalStages: totalStages,
      chunks: chunks,
    );
    final existing = _jobs[id];
    if (existing != null) {
      if (existing.fingerprint != fingerprint) {
        return HandoffActionResult(
          accepted: false,
          code: HandoffErrorCode.requestConflict,
          reasonZh: '任务「$id」已绑定另一份分片计划，拒绝冲突的重复提交。',
          reasonEn:
              'Job "$id" is already bound to a different chunk plan; the '
              'conflicting resubmission is rejected.',
          job: existing.snapshot,
          remainingWork: existing.snapshot.remainingWork,
        );
      }
      return HandoffActionResult(
        accepted: true,
        code: HandoffErrorCode.none,
        reasonZh: '任务「$id」已存在，幂等返回当前检查点。',
        reasonEn:
            'Job "$id" already exists; the current checkpoint is replayed.',
        job: existing.snapshot,
        remainingWork: existing.snapshot.remainingWork,
        idempotentReplay: true,
      );
    }

    final assigned = _selectPeer(
      kind: jobKind,
      now: now,
      preferredPeerId: ownerPeerId,
    );
    final snapshot = JobCheckpointSnapshot.plan(
      jobId: id,
      sessionId: sessionId,
      jobKind: jobKind,
      totalStages: totalStages,
      chunks: chunks,
      updatedAt: now,
      version: 1,
      leaseEpoch: assigned == null ? 0 : 1,
      ownerPeerId: assigned?.peerId,
      leaseExpiresAt: assigned == null
          ? null
          : now.toUtc().add(Duration(milliseconds: ttl)),
      leaseTtlMs: ttl,
      status: assigned == null
          ? HandoffJobStatus.handoffPending
          : HandoffJobStatus.running,
      errorCode: assigned == null
          ? HandoffErrorCode.noEligiblePeer
          : HandoffErrorCode.none,
      reasonZh: assigned == null
          ? '没有可用的在线同伴设备可执行该任务，已保留检查点并进入可恢复等待。'
          : '任务已分配给同伴「${assigned.peerId}」并开始执行。',
      reasonEn: assigned == null
          ? 'No eligible online peer is available to run this job; the '
                'checkpoint is preserved in a recoverable waiting state.'
          : 'The job was assigned to peer "${assigned.peerId}" and started.',
    );
    final event = HandoffJournalEvent(
      eventId: eventId ?? '$id:jobStarted:v1',
      jobId: id,
      version: snapshot.version,
      leaseEpoch: snapshot.leaseEpoch,
      op: assigned == null
          ? HandoffJournalOp.waitingForPeer
          : HandoffJournalOp.jobStarted,
      emittedByPeerId: emittedByPeerId,
      emittedAt: now,
      snapshot: snapshot,
    );
    final applied = journal.apply(event);
    final stored = applied.snapshot ?? snapshot;
    _jobs[id] = _JobRecord(
      snapshot: stored,
      fingerprint: fingerprint,
      leaseTtlMs: ttl,
    );
    if (assigned != null) {
      assigned.assignedCount += 1;
    }
    return HandoffActionResult(
      accepted: assigned != null,
      code: stored.errorCode,
      reasonZh: stored.reasonZh,
      reasonEn: stored.reasonEn,
      job: stored,
      remainingWork: stored.remainingWork,
      audit: applied.audit,
    );
  }

  /// Report per-chunk progress. Fenced or stale owners are rejected.
  HandoffActionResult reportProgress({
    required String jobId,
    required String fromPeerId,
    required int leaseEpoch,
    required DateTime now,
    required String chunkId,
    required double progress,
    HandoffChunkStatus status = HandoffChunkStatus.running,
    String? eventId,
    String? artifactKey,
  }) {
    _reconcile(now);
    final gate = _authorizeWriter(
      jobId: jobId,
      fromPeerId: fromPeerId,
      leaseEpoch: leaseEpoch,
      now: now,
    );
    if (gate != null) return gate;
    final record = _jobs[jobId]!;
    final existing = record.snapshot.chunkById(chunkId);
    if (existing == null) {
      return _reject(
        record.snapshot,
        HandoffErrorCode.chunkNotFound,
        '任务「$jobId」不存在分片「$chunkId」。',
        'Job "$jobId" has no chunk "$chunkId".',
      );
    }
    if (existing.isVerifiedComplete) {
      return HandoffActionResult(
        accepted: true,
        code: HandoffErrorCode.none,
        reasonZh: '分片「$chunkId」已通过 SHA-256 校验，忽略进度回写，不会重算。',
        reasonEn:
            'Chunk "$chunkId" is already SHA-256 verified; the progress write '
            'is ignored and the chunk is not recomputed.',
        job: record.snapshot,
        remainingWork: record.snapshot.remainingWork,
        idempotentReplay: true,
      );
    }
    final updatedChunk = existing.copyWith(
      status: status,
      progress: progress,
      artifactKey: artifactKey,
    );
    final next = _bump(
      record.snapshot.replacingChunk(
        updatedChunk,
        updatedAt: now,
        leaseExpiresAt: now.toUtc().add(
          Duration(milliseconds: record.leaseTtlMs),
        ),
        errorCode: HandoffErrorCode.none,
        reasonZh: '分片「$chunkId」进度已更新为 ${clampProgress(progress)}。',
        reasonEn:
            'Chunk "$chunkId" progress was updated to ${clampProgress(progress)}.',
      ),
    );
    return _commit(
      record: record,
      snapshot: next,
      now: now,
      eventId: eventId ?? '$jobId:progress:$chunkId:v${next.version}',
      op: HandoffJournalOp.progressReported,
      emittedByPeerId: fromPeerId,
      chunk: updatedChunk,
    );
  }

  /// Verify a chunk artifact with the in-tree SHA-256 hasher.
  ///
  /// A mismatch or malformed digest is never marked verified; the chunk
  /// is quarantined and stays in the remaining-work plan.
  HandoffActionResult verifyChunk({
    required String jobId,
    required String fromPeerId,
    required int leaseEpoch,
    required DateTime now,
    required String chunkId,
    List<int>? bytes,
    String? actualSha256,
    String? artifactKey,
    String? eventId,
  }) {
    _reconcile(now);
    final gate = _authorizeWriter(
      jobId: jobId,
      fromPeerId: fromPeerId,
      leaseEpoch: leaseEpoch,
      now: now,
    );
    if (gate != null) return gate;
    final record = _jobs[jobId]!;
    final existing = record.snapshot.chunkById(chunkId);
    if (existing == null) {
      return _reject(
        record.snapshot,
        HandoffErrorCode.chunkNotFound,
        '任务「$jobId」不存在分片「$chunkId」。',
        'Job "$jobId" has no chunk "$chunkId".',
      );
    }
    final verification = record.snapshot.verifyChunk(
      chunkId: chunkId,
      bytes: bytes,
      actualSha256: actualSha256,
      artifactKey: artifactKey,
      verifier: verifier,
    );
    if (!verification.isValid) {
      final code =
          verification.integrity.code == ModelIntegrityCode.sha256Mismatch
          ? HandoffErrorCode.sha256Mismatch
          : HandoffErrorCode.invalidSha256;
      final next = _bump(
        record.snapshot.replacingChunk(
          verification.chunk,
          status: HandoffJobStatus.running,
          updatedAt: now,
          leaseExpiresAt: now.toUtc().add(
            Duration(milliseconds: record.leaseTtlMs),
          ),
          errorCode: code,
          reasonZh: verification.integrity.reasonZh,
          reasonEn: verification.integrity.reasonEn,
        ),
      );
      final committed = _commit(
        record: record,
        snapshot: next,
        now: now,
        eventId: eventId ?? '$jobId:chunkRejected:$chunkId:v${next.version}',
        op: HandoffJournalOp.chunkRejected,
        emittedByPeerId: fromPeerId,
        chunk: verification.chunk,
      );
      return HandoffActionResult(
        accepted: false,
        code: code,
        reasonZh: verification.integrity.reasonZh,
        reasonEn: verification.integrity.reasonEn,
        job: committed.job,
        remainingWork: committed.job?.remainingWork ?? next.remainingWork,
        audit: committed.audit,
        verification: verification,
      );
    }

    var next = record.snapshot.replacingChunk(
      verification.chunk,
      updatedAt: now,
      leaseExpiresAt: now.toUtc().add(
        Duration(milliseconds: record.leaseTtlMs),
      ),
      errorCode: HandoffErrorCode.none,
      reasonZh: '分片「$chunkId」SHA-256 校验通过，已标记为已完成。',
      reasonEn:
          'Chunk "$chunkId" passed SHA-256 verification and is marked complete.',
    );
    if (next.remainingWork.isEmpty) {
      next = next.copyWith(
        status: HandoffJobStatus.completed,
        reasonZh: '全部分片均已通过 SHA-256 校验，任务完成。',
        reasonEn:
            'Every chunk passed SHA-256 verification; the job is complete.',
      );
    }
    next = _bump(next);
    final op = next.isCompleted
        ? HandoffJournalOp.jobCompleted
        : HandoffJournalOp.chunkVerified;
    final committed = _commit(
      record: record,
      snapshot: next,
      now: now,
      eventId: eventId ?? '$jobId:${op.wireCode}:$chunkId:v${next.version}',
      op: op,
      emittedByPeerId: fromPeerId,
      chunk: verification.chunk,
    );
    if (next.isCompleted) {
      _releaseOwner(record.snapshot.ownerPeerId);
    }
    return HandoffActionResult(
      accepted: true,
      code: HandoffErrorCode.none,
      reasonZh: next.reasonZh,
      reasonEn: next.reasonEn,
      job: committed.job,
      remainingWork: committed.job?.remainingWork ?? const [],
      audit: committed.audit,
      verification: verification,
    );
  }

  /// Take over [jobId] after the owner is offline, the lease expired,
  /// or a caller named an explicit [targetPeerId].
  HandoffActionResult takeOver({
    required String jobId,
    required DateTime now,
    String? targetPeerId,
    String? eventId,
    String emittedByPeerId = 'coordinator',
  }) {
    _reconcile(now, skipJobId: jobId);
    final record = _jobs[jobId];
    if (record == null) {
      return HandoffActionResult(
        accepted: false,
        code: HandoffErrorCode.jobNotFound,
        reasonZh: '找不到任务「$jobId」。',
        reasonEn: 'Job "$jobId" was not found.',
      );
    }
    if (record.snapshot.isTerminal) {
      return _reject(
        record.snapshot,
        HandoffErrorCode.jobAlreadyTerminal,
        '任务「$jobId」已处于终态 ${record.snapshot.status.wireCode}，不能接管。',
        'Job "$jobId" is already ${record.snapshot.status.wireCode} and '
            'cannot be taken over.',
      );
    }
    return _transfer(
      record: record,
      now: now,
      targetPeerId: targetPeerId,
      eventId: eventId,
      emittedByPeerId: emittedByPeerId,
      causeCode: _ownerLossCode(record.snapshot, now),
    );
  }

  /// Detect expired leases and offline owners; auto-transfer or wait.
  List<HandoffActionResult> reconcile(DateTime now) => _reconcile(now);

  HandoffActionResult cancelJob({
    required String jobId,
    required DateTime now,
    String? eventId,
    String emittedByPeerId = 'coordinator',
    String? fromPeerId,
    int? leaseEpoch,
  }) {
    _reconcile(now);
    final record = _jobs[jobId];
    if (record == null) {
      return HandoffActionResult(
        accepted: false,
        code: HandoffErrorCode.jobNotFound,
        reasonZh: '找不到任务「$jobId」。',
        reasonEn: 'Job "$jobId" was not found.',
      );
    }
    if (fromPeerId != null && leaseEpoch != null) {
      final gate = _authorizeWriter(
        jobId: jobId,
        fromPeerId: fromPeerId,
        leaseEpoch: leaseEpoch,
        now: now,
      );
      if (gate != null) return gate;
    }
    if (record.snapshot.isTerminal) {
      if (record.snapshot.status == HandoffJobStatus.canceled) {
        return HandoffActionResult(
          accepted: true,
          code: HandoffErrorCode.canceled,
          reasonZh: '任务「$jobId」已取消。',
          reasonEn: 'Job "$jobId" was already canceled.',
          job: record.snapshot,
          remainingWork: record.snapshot.remainingWork,
          idempotentReplay: true,
        );
      }
      return _reject(
        record.snapshot,
        HandoffErrorCode.jobAlreadyTerminal,
        '任务「$jobId」已处于终态 ${record.snapshot.status.wireCode}，不能取消。',
        'Job "$jobId" is already ${record.snapshot.status.wireCode} and '
            'cannot be canceled.',
      );
    }
    final previousOwner = record.snapshot.ownerPeerId;
    final next = _bump(
      record.snapshot.copyWith(
        status: HandoffJobStatus.canceled,
        errorCode: HandoffErrorCode.canceled,
        reasonZh: '任务「$jobId」已取消，已校验检查点仍然保留。',
        reasonEn:
            'Job "$jobId" was canceled; verified checkpoints are preserved.',
        updatedAt: now,
        clearOwner: true,
        clearLeaseExpiry: true,
        chunks: [
          for (final chunk in record.snapshot.chunks)
            chunk.isVerifiedComplete
                ? chunk
                : chunk.copyWith(status: HandoffChunkStatus.canceled),
        ],
      ),
    );
    final committed = _commit(
      record: record,
      snapshot: next,
      now: now,
      eventId: eventId ?? '$jobId:jobCanceled:v${next.version}',
      op: HandoffJournalOp.jobCanceled,
      emittedByPeerId: fromPeerId ?? emittedByPeerId,
    );
    _releaseOwner(previousOwner);
    return committed;
  }

  HandoffActionResult pauseJob({
    required String jobId,
    required String fromPeerId,
    required int leaseEpoch,
    required DateTime now,
    String? eventId,
  }) {
    _reconcile(now);
    final gate = _authorizeWriter(
      jobId: jobId,
      fromPeerId: fromPeerId,
      leaseEpoch: leaseEpoch,
      now: now,
    );
    if (gate != null) return gate;
    final record = _jobs[jobId]!;
    final next = _bump(
      record.snapshot.copyWith(
        status: HandoffJobStatus.paused,
        errorCode: HandoffErrorCode.none,
        reasonZh: '任务「$jobId」已暂停，可从已校验分片之后继续。',
        reasonEn:
            'Job "$jobId" is paused and can resume after already-verified chunks.',
        updatedAt: now,
      ),
    );
    return _commit(
      record: record,
      snapshot: next,
      now: now,
      eventId: eventId ?? '$jobId:jobPaused:v${next.version}',
      op: HandoffJournalOp.jobPaused,
      emittedByPeerId: fromPeerId,
    );
  }

  /// Merge a remote journal after reconnecting, then reconcile leases.
  List<HandoffJournalApplyResult> mergeJournal(
    CrossDeviceJobJournal remote, {
    required DateTime now,
  }) {
    final results = journal.merge(remote);
    for (final result in results) {
      final snapshot = result.snapshot;
      if (snapshot == null) continue;
      final existing = _jobs[snapshot.jobId];
      if (existing == null) {
        _jobs[snapshot.jobId] = _JobRecord(
          snapshot: snapshot,
          fingerprint: _fingerprint(
            sessionId: snapshot.sessionId,
            jobKind: snapshot.jobKind,
            totalStages: snapshot.totalStages,
            chunks: snapshot.chunks,
          ),
          leaseTtlMs: snapshot.leaseTtlMs ?? defaultLeaseTtlMs,
        );
      } else if (result.applied) {
        existing.snapshot = snapshot;
      }
    }
    _recomputeAssignedCounts();
    _reconcile(now);
    return results;
  }

  Map<String, Object?> toJson({required DateTime now}) {
    final peerIds = _peers.keys.toList()..sort();
    final jobIds = _jobs.keys.toList()..sort();
    return {
      'defaultLeaseTtlMs': defaultLeaseTtlMs,
      'jobs': {
        for (final id in jobIds)
          id: {
            'fingerprint': _jobs[id]!.fingerprint,
            'leaseTtlMs': _jobs[id]!.leaseTtlMs,
            'snapshot': _jobs[id]!.snapshot.toJson(),
          },
      },
      'journal': journal.toJson(),
      'now': now.toUtc().toIso8601String(),
      'peers': [for (final id in peerIds) _serializedPeer(_peers[id]!)],
    };
  }

  String toCanonicalJson({required DateTime now}) =>
      canonicalJson(toJson(now: now));

  factory CrossDeviceHandoffCoordinator.fromJson(
    Map<String, Object?> json, {
    required DateTime now,
  }) {
    final coordinator = CrossDeviceHandoffCoordinator(
      defaultLeaseTtlMs: readInt(
        json,
        'defaultLeaseTtlMs',
        defaultValue: defaultHandoffLeaseTtlMs,
      ),
    );
    final peersRaw = readList(json, 'peers');
    for (final item in peersRaw) {
      if (item is! Map) {
        throw const FormatException('Each peer must be a JSON object.');
      }
      final map = Map<String, Object?>.from(item);
      final capability = HandoffPeerCapability.fromJson(
        readObject(map, 'capability'),
      );
      coordinator.registerPeer(
        capability: capability,
        now: readDateTime(map, 'lastHeartbeatAt'),
        heartbeatTtlMs: readInt(map, 'heartbeatTtlMs'),
        externalLoad: readInt(map, 'externalLoad', defaultValue: 0),
      );
      final stored = coordinator._peers[capability.peerId];
      if (stored != null) {
        stored.assignedCount = 0;
        stored.manuallyOffline = !capability.isOnline;
      }
    }
    final journalRaw = readOptionalObject(json, 'journal');
    if (journalRaw != null) {
      coordinator.mergeJournal(
        CrossDeviceJobJournal.fromJson(journalRaw),
        now: now,
      );
    }
    final jobsRaw = json['jobs'];
    if (jobsRaw is Map) {
      for (final entry in jobsRaw.entries) {
        if (entry.value is! Map) {
          throw const FormatException('Each job record must be an object.');
        }
        final map = Map<String, Object?>.from(entry.value as Map);
        final snapshot = JobCheckpointSnapshot.fromJson(
          readObject(map, 'snapshot'),
        );
        final fingerprint = readString(map, 'fingerprint', defaultValue: '');
        final ttl = readInt(
          map,
          'leaseTtlMs',
          defaultValue: snapshot.leaseTtlMs ?? coordinator.defaultLeaseTtlMs,
        );
        final existing = coordinator._jobs[snapshot.jobId];
        if (existing == null) {
          coordinator._jobs[snapshot.jobId] = _JobRecord(
            snapshot: snapshot,
            fingerprint: fingerprint.isEmpty
                ? coordinator._fingerprint(
                    sessionId: snapshot.sessionId,
                    jobKind: snapshot.jobKind,
                    totalStages: snapshot.totalStages,
                    chunks: snapshot.chunks,
                  )
                : fingerprint,
            leaseTtlMs: ttl,
          );
        } else {
          existing.snapshot = snapshot;
          existing.leaseTtlMs = ttl;
        }
      }
    }
    coordinator._recomputeAssignedCounts();
    coordinator._reconcile(now);
    return coordinator;
  }

  factory CrossDeviceHandoffCoordinator.fromCanonicalJson(
    String source, {
    required DateTime now,
  }) {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Corrupt coordinator JSON: ${error.message}');
    }
    if (decoded is! Map) {
      throw const FormatException('Coordinator JSON must be an object.');
    }
    try {
      return CrossDeviceHandoffCoordinator.fromJson(
        Map<String, Object?>.from(decoded),
        now: now,
      );
    } on FormatException catch (error) {
      throw FormatException('Corrupt coordinator JSON: ${error.message}');
    } on ArgumentError catch (error) {
      throw FormatException('Corrupt coordinator JSON: $error');
    }
  }

  HandoffActionResult? _authorizeWriter({
    required String jobId,
    required String fromPeerId,
    required int leaseEpoch,
    required DateTime now,
  }) {
    final record = _jobs[jobId];
    if (record == null) {
      return HandoffActionResult(
        accepted: false,
        code: HandoffErrorCode.jobNotFound,
        reasonZh: '找不到任务「$jobId」。',
        reasonEn: 'Job "$jobId" was not found.',
      );
    }
    if (record.snapshot.isTerminal) {
      return _reject(
        record.snapshot,
        HandoffErrorCode.jobAlreadyTerminal,
        '任务「$jobId」已处于终态 ${record.snapshot.status.wireCode}，拒绝写入。',
        'Job "$jobId" is already ${record.snapshot.status.wireCode}; the write '
            'is rejected.',
      );
    }
    final owner = record.snapshot.ownerPeerId;
    final currentEpoch = record.snapshot.leaseEpoch;
    if (owner != fromPeerId || leaseEpoch != currentEpoch) {
      return _reject(
        record.snapshot,
        HandoffErrorCode.fencedStaleOwner,
        '同伴「$fromPeerId」的租约代次 $leaseEpoch 已被隔离，当前持有人是「$owner」'
            '（代次 $currentEpoch），迟到上报已被拒绝，不能覆盖新持有人状态。',
        'Peer "$fromPeerId" is fenced at lease epoch $leaseEpoch; the current '
            'owner is "$owner" (epoch $currentEpoch). The late write is '
            'rejected and cannot overwrite the new owner state.',
      );
    }
    if (_leaseExpired(record.snapshot, now) ||
        (owner != null && !_alivePeerId(owner, now))) {
      // Reconcile should already have transferred or parked the job.
      // Fail closed if we still get here.
      return _reject(
        record.snapshot,
        HandoffErrorCode.leaseExpired,
        '同伴「$fromPeerId」的租约已过期或节点已离线，拒绝写入。',
        'Peer "$fromPeerId" has an expired lease or is offline; the write is '
            'rejected.',
      );
    }
    return null;
  }

  List<HandoffActionResult> _reconcile(DateTime now, {String? skipJobId}) {
    final results = <HandoffActionResult>[];
    final ids = _jobs.keys.toList()..sort();
    for (final id in ids) {
      if (id == skipJobId) continue;
      final record = _jobs[id]!;
      if (record.snapshot.isTerminal) continue;
      final ownerLost = _ownerLost(record.snapshot, now);
      final waiting =
          record.snapshot.status == HandoffJobStatus.handoffPending &&
          record.snapshot.ownerPeerId == null;
      if (!ownerLost && !waiting) continue;
      results.add(
        _transfer(
          record: record,
          now: now,
          causeCode: waiting
              ? HandoffErrorCode.noEligiblePeer
              : _ownerLossCode(record.snapshot, now),
        ),
      );
    }
    return results;
  }

  HandoffActionResult _transfer({
    required _JobRecord record,
    required DateTime now,
    String? targetPeerId,
    String? eventId,
    String emittedByPeerId = 'coordinator',
    required HandoffErrorCode causeCode,
  }) {
    final previousOwner = record.snapshot.ownerPeerId;
    _PeerRecord? nextPeer;
    if (targetPeerId != null) {
      final candidate = _peers[targetPeerId];
      if (candidate == null ||
          !_isAlive(candidate, now) ||
          !candidate.capability.supportsJob(record.snapshot.jobKind)) {
        return _reject(
          record.snapshot,
          HandoffErrorCode.noEligiblePeer,
          '指定接管设备「$targetPeerId」当前不可用或不支持该任务，拒绝移交。已校验检查点仍然保留。',
          'The requested takeover peer "$targetPeerId" is not currently '
              'eligible or does not support this job; the transfer is rejected. '
              'Verified checkpoints are preserved.',
        );
      }
      nextPeer = candidate;
    } else {
      nextPeer = _selectPeer(
        kind: record.snapshot.jobKind,
        now: now,
        excludedPeerId: previousOwner,
      );
    }

    if (nextPeer == null) {
      if (record.snapshot.status == HandoffJobStatus.handoffPending &&
          record.snapshot.ownerPeerId == null &&
          record.snapshot.errorCode == HandoffErrorCode.noEligiblePeer) {
        return HandoffActionResult(
          accepted: false,
          code: HandoffErrorCode.noEligiblePeer,
          reasonZh: record.snapshot.reasonZh,
          reasonEn: record.snapshot.reasonEn,
          job: record.snapshot,
          remainingWork: record.snapshot.remainingWork,
        );
      }
      if (previousOwner != null) {
        _releaseOwner(previousOwner);
      }
      final parked = _bump(
        record.snapshot.copyWith(
          status: HandoffJobStatus.handoffPending,
          leaseEpoch: record.snapshot.leaseEpoch + 1,
          errorCode: HandoffErrorCode.noEligiblePeer,
          reasonZh:
              '${_causeZh(causeCode, previousOwner)}没有可用的在线同伴设备可接管，'
              '已进入可恢复等待并保留已校验检查点，未丢弃任何已完成分片。',
          reasonEn:
              '${_causeEn(causeCode, previousOwner)}No eligible online peer is '
              'available to take over. The job entered a recoverable waiting '
              'state and every verified checkpoint is preserved.',
          updatedAt: now,
          clearOwner: true,
          clearLeaseExpiry: true,
        ),
      );
      return _commit(
        record: record,
        snapshot: parked,
        now: now,
        eventId:
            eventId ??
            '${record.snapshot.jobId}:waitingForPeer:v${parked.version}',
        op: HandoffJournalOp.waitingForPeer,
        emittedByPeerId: emittedByPeerId,
        accepted: false,
        code: HandoffErrorCode.noEligiblePeer,
      );
    }

    if (previousOwner != null && previousOwner != nextPeer.peerId) {
      _releaseOwner(previousOwner);
    }
    if (previousOwner != nextPeer.peerId) {
      nextPeer.assignedCount += 1;
    }
    final transferred = _bump(
      record.snapshot.copyWith(
        status: HandoffJobStatus.running,
        leaseEpoch: record.snapshot.leaseEpoch + 1,
        ownerPeerId: nextPeer.peerId,
        leaseExpiresAt: now.toUtc().add(
          Duration(milliseconds: record.leaseTtlMs),
        ),
        errorCode: HandoffErrorCode.none,
        reasonZh:
            '${_causeZh(causeCode, previousOwner)}已由同伴「${nextPeer.peerId}」'
            '基于最新已校验检查点接管，跳过 ${record.snapshot.verifiedChunks.length} 个'
            '已完成分片，仅继续 ${record.snapshot.remainingWork.length} 个未完成或未通过校验的分片。',
        reasonEn:
            '${_causeEn(causeCode, previousOwner)}Peer "${nextPeer.peerId}" '
            'took over from the latest verified checkpoint, skipping '
            '${record.snapshot.verifiedChunks.length} completed chunk(s) and '
            'continuing ${record.snapshot.remainingWork.length} unfinished or '
            'unverified chunk(s).',
        updatedAt: now,
      ),
    );
    return _commit(
      record: record,
      snapshot: transferred,
      now: now,
      eventId:
          eventId ??
          '${record.snapshot.jobId}:leaseTransferred:v${transferred.version}',
      op: HandoffJournalOp.leaseTransferred,
      emittedByPeerId: emittedByPeerId,
    );
  }

  HandoffActionResult _commit({
    required _JobRecord record,
    required JobCheckpointSnapshot snapshot,
    required DateTime now,
    required String eventId,
    required HandoffJournalOp op,
    required String emittedByPeerId,
    HandoffChunkSnapshot? chunk,
    bool accepted = true,
    HandoffErrorCode? code,
  }) {
    final event = HandoffJournalEvent(
      eventId: eventId,
      jobId: snapshot.jobId,
      version: snapshot.version,
      leaseEpoch: snapshot.leaseEpoch,
      op: op,
      emittedByPeerId: emittedByPeerId,
      emittedAt: now,
      snapshot: snapshot,
      chunk: chunk,
      reasonZh: snapshot.reasonZh,
      reasonEn: snapshot.reasonEn,
    );
    final applied = journal.apply(event);
    final stored = applied.snapshot ?? snapshot;
    record.snapshot = stored;
    return HandoffActionResult(
      accepted: accepted && applied.applied,
      code: code ?? stored.errorCode,
      reasonZh: stored.reasonZh,
      reasonEn: stored.reasonEn,
      job: stored,
      remainingWork: stored.remainingWork,
      audit: applied.audit,
    );
  }

  HandoffActionResult _reject(
    JobCheckpointSnapshot snapshot,
    HandoffErrorCode code,
    String reasonZh,
    String reasonEn,
  ) {
    return HandoffActionResult(
      accepted: false,
      code: code,
      reasonZh: reasonZh,
      reasonEn: reasonEn,
      job: snapshot,
      remainingWork: snapshot.remainingWork,
    );
  }

  JobCheckpointSnapshot _bump(JobCheckpointSnapshot snapshot) {
    return snapshot.copyWith(version: snapshot.version + 1);
  }

  _PeerRecord? _selectPeer({
    required HandoffJobKind kind,
    required DateTime now,
    String? preferredPeerId,
    String? excludedPeerId,
  }) {
    if (preferredPeerId != null) {
      final preferred = _peers[preferredPeerId];
      if (preferred != null &&
          preferred.peerId != excludedPeerId &&
          _isEligible(preferred, kind, now)) {
        return preferred;
      }
    }
    _PeerRecord? best;
    for (final record in _peers.values) {
      if (record.capability.peerId == excludedPeerId) continue;
      if (!_isEligible(record, kind, now)) continue;
      if (best == null || _comparePeers(record, best) < 0) {
        best = record;
      }
    }
    return best;
  }

  bool _isEligible(_PeerRecord record, HandoffJobKind kind, DateTime now) {
    return _isAlive(record, now) &&
        record.capability.canAcceptWork &&
        record.capability.supportsJob(kind);
  }

  /// Lower is better: load, then missing desktop, then memory (desc), then id.
  int _comparePeers(_PeerRecord a, _PeerRecord b) {
    final load = a.effectiveLoad.compareTo(b.effectiveLoad);
    if (load != 0) return load;
    final desk = (a.capability.platform.isDesktop ? 0 : 1).compareTo(
      b.capability.platform.isDesktop ? 0 : 1,
    );
    if (desk != 0) return desk;
    final memory = b.capability.availableMemoryMb.compareTo(
      a.capability.availableMemoryMb,
    );
    if (memory != 0) return memory;
    return a.capability.peerId.compareTo(b.capability.peerId);
  }

  bool _ownerLost(JobCheckpointSnapshot snapshot, DateTime now) {
    if (snapshot.ownerPeerId == null) {
      return snapshot.status == HandoffJobStatus.handoffPending;
    }
    if (_leaseExpired(snapshot, now)) return true;
    return !_alivePeerId(snapshot.ownerPeerId!, now);
  }

  bool _leaseExpired(JobCheckpointSnapshot snapshot, DateTime now) {
    final expires = snapshot.leaseExpiresAt;
    if (expires == null) return false;
    return !now.toUtc().isBefore(expires);
  }

  HandoffErrorCode _ownerLossCode(
    JobCheckpointSnapshot snapshot,
    DateTime now,
  ) {
    final owner = snapshot.ownerPeerId;
    if (owner == null) return HandoffErrorCode.noEligiblePeer;
    if (_leaseExpired(snapshot, now)) return HandoffErrorCode.leaseExpired;
    final record = _peers[owner];
    if (record == null ||
        record.manuallyOffline ||
        !record.capability.isOnline) {
      return HandoffErrorCode.peerOffline;
    }
    return HandoffErrorCode.peerHeartbeatTimeout;
  }

  String _causeZh(HandoffErrorCode code, String? owner) {
    final who = owner == null ? '当前持有人' : '同伴「$owner」';
    return switch (code) {
      HandoffErrorCode.leaseExpired => '$who 的租约已过期。',
      HandoffErrorCode.peerOffline => '$who 已离线。',
      HandoffErrorCode.peerHeartbeatTimeout => '$who 心跳超时。',
      HandoffErrorCode.noEligiblePeer => '',
      _ => '$who 不可用。',
    };
  }

  String _causeEn(HandoffErrorCode code, String? owner) {
    final who = owner == null ? 'The current owner' : 'Peer "$owner"';
    return switch (code) {
      HandoffErrorCode.leaseExpired => '$who lease expired. ',
      HandoffErrorCode.peerOffline => '$who went offline. ',
      HandoffErrorCode.peerHeartbeatTimeout => '$who missed its heartbeat. ',
      HandoffErrorCode.noEligiblePeer => '',
      _ => '$who is unavailable. ',
    };
  }

  bool _alivePeerId(String peerId, DateTime now) {
    final record = _peers[peerId];
    if (record == null) return false;
    return _isAlive(record, now);
  }

  bool _isAlive(_PeerRecord record, DateTime now) {
    if (record.manuallyOffline || !record.capability.isOnline) return false;
    final expires = record.lastHeartbeatAt.toUtc().add(
      Duration(milliseconds: record.heartbeatTtlMs),
    );
    return now.toUtc().isBefore(expires);
  }

  void _releaseOwner(String? peerId) {
    if (peerId == null) return;
    final record = _peers[peerId];
    if (record == null) return;
    if (record.assignedCount > 0) {
      record.assignedCount -= 1;
    }
  }

  void _recomputeAssignedCounts() {
    for (final peer in _peers.values) {
      peer.assignedCount = 0;
    }
    for (final job in _jobs.values) {
      if (job.snapshot.isTerminal) continue;
      final owner = job.snapshot.ownerPeerId;
      if (owner == null) continue;
      final record = _peers[owner];
      if (record != null) {
        record.assignedCount += 1;
      }
    }
  }

  _PeerRecord _requirePeer(String peerId) {
    final record = _peers[peerId];
    if (record == null) {
      throw ArgumentError('Unknown peerId "$peerId".');
    }
    return record;
  }

  HandoffPeerSnapshot _peerSnapshot(_PeerRecord record, DateTime now) {
    final alive = _isAlive(record, now);
    return HandoffPeerSnapshot(
      capability: record.capability,
      lastHeartbeatAt: record.lastHeartbeatAt,
      heartbeatTtlMs: record.heartbeatTtlMs,
      externalLoad: record.externalLoad,
      assignedCount: record.assignedCount,
      alive: alive,
      reasonZh: alive ? '同伴在线。' : '同伴离线或心跳已超时。',
      reasonEn: alive
          ? 'The peer is online.'
          : 'The peer is offline or its heartbeat has expired.',
    );
  }

  Map<String, Object?> _serializedPeer(_PeerRecord record) => {
    'assignedCount': record.assignedCount,
    'capability': record.capability.toJson(),
    'externalLoad': record.externalLoad,
    'heartbeatTtlMs': record.heartbeatTtlMs,
    'lastHeartbeatAt': record.lastHeartbeatAt.toUtc().toIso8601String(),
    'manuallyOffline': record.manuallyOffline,
    'peerId': record.capability.peerId,
  };

  HandoffPeerCapability _copyCapability(
    HandoffPeerCapability capability, {
    required bool isOnline,
  }) {
    return HandoffPeerCapability(
      peerId: capability.peerId,
      platform: capability.platform,
      availableMemoryMb: capability.availableMemoryMb,
      supportedJobs: capability.supportedJobs,
      isOnline: isOnline,
      isSchedulable: capability.isSchedulable,
    );
  }

  String _fingerprint({
    required String sessionId,
    required HandoffJobKind jobKind,
    required int totalStages,
    required List<HandoffChunkSnapshot> chunks,
  }) {
    return canonicalJson({
      'chunks': [
        for (final chunk in [
          ...chunks,
        ]..sort((a, b) => a.index.compareTo(b.index)))
          {
            'chunkId': chunk.chunkId,
            'expectedSha256': chunk.expectedSha256,
            'index': chunk.index,
            'stage': chunk.stage,
          },
      ],
      'jobKind': jobKind.wireCode,
      'sessionId': sessionId,
      'totalStages': totalStages,
    });
  }
}
