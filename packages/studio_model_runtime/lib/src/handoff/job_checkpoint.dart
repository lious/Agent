/// Immutable job checkpoint snapshots with SHA-256 chunk verification.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../canonical_json.dart';
import '../download/integrity.dart';
import '../download/sha256.dart';
import '../validation.dart';
import 'handoff_enums.dart';
import 'handoff_json.dart';

/// Planned or reported state of one stage shard.
final class HandoffChunkSnapshot {
  HandoffChunkSnapshot({
    required this.chunkId,
    required this.index,
    required this.stage,
    this.status = HandoffChunkStatus.pending,
    double progress = 0,
    this.artifactKey,
    this.expectedSha256,
    this.actualSha256,
    this.verified = false,
    this.quarantineRequired = false,
  }) : progress = clampProgress(progress) {
    final id = chunkId.trim();
    if (id.isEmpty) {
      throw ArgumentError('chunkId must not be empty.');
    }
    if (index < 0) {
      throw ArgumentError('chunk index must be non-negative.');
    }
    if (stage < 1) {
      throw ArgumentError('chunk stage must be a positive integer.');
    }
    if (verified) {
      if (status != HandoffChunkStatus.completed ||
          quarantineRequired ||
          !_matchingVerifiedDigests(expectedSha256, actualSha256)) {
        throw ArgumentError(
          'A verified chunk must be completed, not quarantined, and carry '
          'matching SHA-256 digests.',
        );
      }
    }
  }

  final String chunkId;
  final int index;
  final int stage;
  final HandoffChunkStatus status;
  final double progress;
  final String? artifactKey;
  final String? expectedSha256;
  final String? actualSha256;
  final bool verified;
  final bool quarantineRequired;

  /// True only when the artifact passed SHA-256 and is marked complete.
  bool get isVerifiedComplete =>
      verified && !quarantineRequired && status == HandoffChunkStatus.completed;

  /// Unfinished or unverified work that a takeover must still run.
  bool get needsRecompute => !isVerifiedComplete;

  HandoffChunkSnapshot copyWith({
    String? chunkId,
    int? index,
    int? stage,
    HandoffChunkStatus? status,
    double? progress,
    String? artifactKey,
    String? expectedSha256,
    String? actualSha256,
    bool? verified,
    bool? quarantineRequired,
    bool clearArtifactKey = false,
    bool clearExpectedSha256 = false,
    bool clearActualSha256 = false,
  }) {
    return HandoffChunkSnapshot(
      chunkId: chunkId ?? this.chunkId,
      index: index ?? this.index,
      stage: stage ?? this.stage,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      artifactKey: clearArtifactKey ? null : (artifactKey ?? this.artifactKey),
      expectedSha256: clearExpectedSha256
          ? null
          : (expectedSha256 ?? this.expectedSha256),
      actualSha256: clearActualSha256
          ? null
          : (actualSha256 ?? this.actualSha256),
      verified: verified ?? this.verified,
      quarantineRequired: quarantineRequired ?? this.quarantineRequired,
    );
  }

  Map<String, Object?> toJson() => {
    'actualSha256': actualSha256,
    'artifactKey': artifactKey,
    'chunkId': chunkId,
    'expectedSha256': expectedSha256,
    'index': index,
    'progress': progress,
    'quarantineRequired': quarantineRequired,
    'stage': stage,
    'status': status.wireCode,
    'verified': verified,
  };

  factory HandoffChunkSnapshot.fromJson(Map<String, Object?> json) {
    return HandoffChunkSnapshot(
      chunkId: readString(json, 'chunkId'),
      index: readInt(json, 'index'),
      stage: readInt(json, 'stage'),
      status: HandoffChunkStatusWire.fromWire(readString(json, 'status')),
      progress: readDouble(json, 'progress', defaultValue: 0),
      artifactKey: readOptionalString(json, 'artifactKey'),
      expectedSha256: readOptionalString(json, 'expectedSha256'),
      actualSha256: readOptionalString(json, 'actualSha256'),
      verified: readBool(json, 'verified', defaultValue: false),
      quarantineRequired: readBool(
        json,
        'quarantineRequired',
        defaultValue: false,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HandoffChunkSnapshot &&
      other.chunkId == chunkId &&
      other.index == index &&
      other.stage == stage &&
      other.status == status &&
      other.progress == progress &&
      other.artifactKey == artifactKey &&
      other.expectedSha256 == expectedSha256 &&
      other.actualSha256 == actualSha256 &&
      other.verified == verified &&
      other.quarantineRequired == quarantineRequired;

  @override
  int get hashCode => Object.hash(
    chunkId,
    index,
    stage,
    status,
    progress,
    artifactKey,
    expectedSha256,
    actualSha256,
    verified,
    quarantineRequired,
  );
}

/// Outcome of verifying one chunk artifact. The parent snapshot is
/// never mutated; [chunk] is a candidate view of that shard.
final class HandoffChunkVerification {
  const HandoffChunkVerification({
    required this.chunk,
    required this.integrity,
  });

  final HandoffChunkSnapshot chunk;
  final ModelIntegrityVerificationResult integrity;

  bool get isValid => integrity.isValid && chunk.isVerifiedComplete;
}

/// Immutable checkpoint of a cross-device AI or render job.
final class JobCheckpointSnapshot {
  JobCheckpointSnapshot({
    required this.jobId,
    required this.sessionId,
    required this.jobKind,
    required this.version,
    required this.leaseEpoch,
    required this.status,
    required this.currentStage,
    required this.totalStages,
    required List<HandoffChunkSnapshot> chunks,
    required DateTime updatedAt,
    this.ownerPeerId,
    this.leaseExpiresAt,
    this.leaseTtlMs,
    this.errorCode = HandoffErrorCode.none,
    this.reasonZh = '',
    this.reasonEn = '',
    double? progress,
  }) : chunks = _normalizedChunks(chunks, totalStages),
       updatedAt = updatedAt.toUtc(),
       progress = clampProgress(
         progress ?? _aggregateProgress(_normalizedChunks(chunks, totalStages)),
       ) {
    final id = jobId.trim();
    final session = sessionId.trim();
    if (id.isEmpty) {
      throw ArgumentError('jobId must not be empty.');
    }
    if (session.isEmpty) {
      throw ArgumentError('sessionId must not be empty.');
    }
    if (version < 0) {
      throw ArgumentError('version must be non-negative.');
    }
    if (leaseEpoch < 0) {
      throw ArgumentError('leaseEpoch must be non-negative.');
    }
    if (totalStages < 1) {
      throw ArgumentError('totalStages must be a positive integer.');
    }
    if (currentStage < 1 || currentStage > totalStages) {
      throw ArgumentError(
        'currentStage must be in the inclusive range 1..totalStages.',
      );
    }
    if (leaseTtlMs != null && leaseTtlMs! <= 0) {
      throw ArgumentError('leaseTtlMs must be a positive integer when set.');
    }
    if (status == HandoffJobStatus.completed &&
        this.chunks.any((chunk) => !chunk.isVerifiedComplete)) {
      throw ArgumentError(
        'A completed job must have every chunk SHA-256 verified.',
      );
    }
  }

  /// Build the initial queued / assigned checkpoint for a planned job.
  factory JobCheckpointSnapshot.plan({
    required String jobId,
    required String sessionId,
    required HandoffJobKind jobKind,
    required int totalStages,
    required List<HandoffChunkSnapshot> chunks,
    required DateTime updatedAt,
    int version = 1,
    int leaseEpoch = 0,
    String? ownerPeerId,
    DateTime? leaseExpiresAt,
    int? leaseTtlMs,
    HandoffJobStatus status = HandoffJobStatus.queued,
    HandoffErrorCode errorCode = HandoffErrorCode.none,
    String reasonZh = '',
    String reasonEn = '',
  }) {
    final normalized = _normalizedChunks(chunks, totalStages);
    return JobCheckpointSnapshot(
      jobId: jobId,
      sessionId: sessionId,
      jobKind: jobKind,
      version: version,
      leaseEpoch: leaseEpoch,
      ownerPeerId: ownerPeerId,
      status: status,
      currentStage: _currentStageOf(normalized, totalStages),
      totalStages: totalStages,
      chunks: normalized,
      updatedAt: updatedAt,
      leaseExpiresAt: leaseExpiresAt,
      leaseTtlMs: leaseTtlMs,
      errorCode: errorCode,
      reasonZh: reasonZh,
      reasonEn: reasonEn,
    );
  }

  final String jobId;
  final String sessionId;
  final HandoffJobKind jobKind;
  final int version;
  final int leaseEpoch;
  final String? ownerPeerId;
  final HandoffJobStatus status;
  final int currentStage;
  final int totalStages;
  final List<HandoffChunkSnapshot> chunks;
  final double progress;
  final DateTime updatedAt;
  final DateTime? leaseExpiresAt;
  final int? leaseTtlMs;
  final HandoffErrorCode errorCode;
  final String reasonZh;
  final String reasonEn;

  bool get isTerminal => status.isTerminal;

  bool get isCompleted => status.isCompleted;

  List<HandoffChunkSnapshot> get verifiedChunks => [
    for (final chunk in chunks)
      if (chunk.isVerifiedComplete) chunk,
  ];

  /// Chunks that still need to run or to pass SHA-256. Already-verified
  /// complete shards are never included.
  List<HandoffChunkSnapshot> get remainingWork => [
    for (final chunk in chunks)
      if (chunk.needsRecompute) chunk,
  ];

  HandoffChunkSnapshot? chunkById(String chunkId) {
    for (final chunk in chunks) {
      if (chunk.chunkId == chunkId) return chunk;
    }
    return null;
  }

  /// Verify a chunk against artifact [bytes] and/or a supplied digest.
  ///
  /// A failed or malformed digest is never marked [HandoffChunkSnapshot.verified].
  /// The snapshot itself is not mutated.
  HandoffChunkVerification verifyChunk({
    required String chunkId,
    List<int>? bytes,
    String? actualSha256,
    String? artifactKey,
    ModelIntegrityVerifier verifier = const ModelIntegrityVerifier(),
  }) {
    final existing = chunkById(chunkId);
    if (existing == null) {
      throw ArgumentError('Unknown chunkId "$chunkId".');
    }
    final expected = existing.expectedSha256 ?? '';
    final integrity = _verifyArtifact(
      verifier: verifier,
      expectedSha256: expected,
      bytes: bytes,
      actualSha256: actualSha256,
    );
    final updated = existing.copyWith(
      artifactKey: artifactKey ?? existing.artifactKey,
      actualSha256: integrity.actualSha256.isEmpty
          ? existing.actualSha256
          : integrity.actualSha256,
      verified: integrity.isValid,
      quarantineRequired: integrity.quarantineRequired,
      status: integrity.isValid
          ? HandoffChunkStatus.completed
          : HandoffChunkStatus.quarantined,
      progress: integrity.isValid ? 1.0 : existing.progress,
    );
    return HandoffChunkVerification(chunk: updated, integrity: integrity);
  }

  /// Return a copy with [chunk] replacing the shard of the same id.
  ///
  /// A verified-complete shard is sticky: it is not overwritten by a
  /// non-verified update. Failed verification still replaces a
  /// non-verified shard so the quarantine flag is visible.
  JobCheckpointSnapshot replacingChunk(
    HandoffChunkSnapshot chunk, {
    int? version,
    int? leaseEpoch,
    String? ownerPeerId,
    HandoffJobStatus? status,
    DateTime? updatedAt,
    DateTime? leaseExpiresAt,
    int? leaseTtlMs,
    HandoffErrorCode? errorCode,
    String? reasonZh,
    String? reasonEn,
    bool clearOwner = false,
    bool clearLeaseExpiry = false,
  }) {
    final nextChunks = [
      for (final existing in chunks)
        if (existing.chunkId == chunk.chunkId)
          (existing.isVerifiedComplete && !chunk.isVerifiedComplete)
              ? existing
              : chunk
        else
          existing,
    ];
    if (!nextChunks.any((item) => item.chunkId == chunk.chunkId)) {
      nextChunks.add(chunk);
    }
    return copyWith(
      version: version,
      leaseEpoch: leaseEpoch,
      ownerPeerId: ownerPeerId,
      status: status ?? _statusAfter(nextChunks, status ?? this.status),
      currentStage: _currentStageOf(nextChunks, totalStages),
      chunks: nextChunks,
      updatedAt: updatedAt,
      leaseExpiresAt: leaseExpiresAt,
      leaseTtlMs: leaseTtlMs,
      errorCode: errorCode,
      reasonZh: reasonZh,
      reasonEn: reasonEn,
      clearOwner: clearOwner,
      clearLeaseExpiry: clearLeaseExpiry,
    );
  }

  JobCheckpointSnapshot copyWith({
    String? jobId,
    String? sessionId,
    HandoffJobKind? jobKind,
    int? version,
    int? leaseEpoch,
    String? ownerPeerId,
    HandoffJobStatus? status,
    int? currentStage,
    int? totalStages,
    List<HandoffChunkSnapshot>? chunks,
    DateTime? updatedAt,
    DateTime? leaseExpiresAt,
    int? leaseTtlMs,
    HandoffErrorCode? errorCode,
    String? reasonZh,
    String? reasonEn,
    double? progress,
    bool clearOwner = false,
    bool clearLeaseExpiry = false,
    bool clearLeaseTtl = false,
  }) {
    final nextChunks = chunks ?? this.chunks;
    final nextTotal = totalStages ?? this.totalStages;
    return JobCheckpointSnapshot(
      jobId: jobId ?? this.jobId,
      sessionId: sessionId ?? this.sessionId,
      jobKind: jobKind ?? this.jobKind,
      version: version ?? this.version,
      leaseEpoch: leaseEpoch ?? this.leaseEpoch,
      ownerPeerId: clearOwner ? null : (ownerPeerId ?? this.ownerPeerId),
      status: status ?? this.status,
      currentStage: currentStage ?? _currentStageOf(nextChunks, nextTotal),
      totalStages: nextTotal,
      chunks: nextChunks,
      updatedAt: updatedAt ?? this.updatedAt,
      leaseExpiresAt: clearLeaseExpiry
          ? null
          : (leaseExpiresAt ?? this.leaseExpiresAt),
      leaseTtlMs: clearLeaseTtl ? null : (leaseTtlMs ?? this.leaseTtlMs),
      errorCode: errorCode ?? this.errorCode,
      reasonZh: reasonZh ?? this.reasonZh,
      reasonEn: reasonEn ?? this.reasonEn,
      progress: progress,
    );
  }

  Map<String, Object?> toJson() => {
    'chunks': [for (final chunk in chunks) chunk.toJson()],
    'currentStage': currentStage,
    'errorCode': errorCode.wireCode,
    'jobId': jobId,
    'jobKind': jobKind.wireCode,
    'leaseEpoch': leaseEpoch,
    'leaseExpiresAt': iso8601(leaseExpiresAt),
    'leaseTtlMs': leaseTtlMs,
    'ownerPeerId': ownerPeerId,
    'progress': progress,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'sessionId': sessionId,
    'status': status.wireCode,
    'totalStages': totalStages,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'version': version,
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory JobCheckpointSnapshot.fromJson(Map<String, Object?> json) {
    final rawChunks = readList(json, 'chunks');
    return JobCheckpointSnapshot(
      jobId: readString(json, 'jobId'),
      sessionId: readString(json, 'sessionId'),
      jobKind: HandoffJobKindWire.fromWire(readString(json, 'jobKind')),
      version: readInt(json, 'version'),
      leaseEpoch: readInt(json, 'leaseEpoch'),
      ownerPeerId: readOptionalString(json, 'ownerPeerId'),
      status: HandoffJobStatusWire.fromWire(readString(json, 'status')),
      currentStage: readInt(json, 'currentStage'),
      totalStages: readInt(json, 'totalStages'),
      chunks: [
        for (final item in rawChunks)
          if (item is Map)
            HandoffChunkSnapshot.fromJson(Map<String, Object?>.from(item))
          else
            throw const FormatException('Each chunk must be a JSON object.'),
      ],
      updatedAt: readDateTime(json, 'updatedAt'),
      leaseExpiresAt: readOptionalDateTime(json, 'leaseExpiresAt'),
      leaseTtlMs: json['leaseTtlMs'] == null
          ? null
          : readInt(json, 'leaseTtlMs'),
      errorCode: HandoffErrorCodeWire.fromWire(
        readString(json, 'errorCode', defaultValue: 'NONE'),
      ),
      reasonZh: readString(json, 'reasonZh', defaultValue: ''),
      reasonEn: readString(json, 'reasonEn', defaultValue: ''),
      progress: readDouble(json, 'progress', defaultValue: 0),
    );
  }

  factory JobCheckpointSnapshot.fromCanonicalJson(String source) {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Corrupt checkpoint JSON: ${error.message}');
    }
    if (decoded is! Map) {
      throw const FormatException('Checkpoint JSON must be an object.');
    }
    try {
      return JobCheckpointSnapshot.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException catch (error) {
      throw FormatException('Corrupt checkpoint JSON: ${error.message}');
    } on ArgumentError catch (error) {
      throw FormatException('Corrupt checkpoint JSON: $error');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is JobCheckpointSnapshot &&
      other.jobId == jobId &&
      other.sessionId == sessionId &&
      other.jobKind == jobKind &&
      other.version == version &&
      other.leaseEpoch == leaseEpoch &&
      other.ownerPeerId == ownerPeerId &&
      other.status == status &&
      other.currentStage == currentStage &&
      other.totalStages == totalStages &&
      other.progress == progress &&
      other.updatedAt == updatedAt &&
      other.leaseExpiresAt == leaseExpiresAt &&
      other.leaseTtlMs == leaseTtlMs &&
      other.errorCode == errorCode &&
      other.reasonZh == reasonZh &&
      other.reasonEn == reasonEn &&
      _listEquals(other.chunks, chunks);

  @override
  int get hashCode => Object.hash(
    jobId,
    sessionId,
    jobKind,
    version,
    leaseEpoch,
    ownerPeerId,
    status,
    currentStage,
    totalStages,
    progress,
    updatedAt,
    leaseExpiresAt,
    leaseTtlMs,
    errorCode,
    Object.hashAll(chunks),
  );
}

ModelIntegrityVerificationResult _verifyArtifact({
  required ModelIntegrityVerifier verifier,
  required String expectedSha256,
  List<int>? bytes,
  String? actualSha256,
}) {
  if (bytes != null) {
    final hashed = verifier.hashBytes(bytes);
    if (actualSha256 != null && actualSha256.trim().toLowerCase() != hashed) {
      // Caller-supplied digest disagrees with the bytes: fail closed
      // and quarantine. Prefer the computed digest as the actual value
      // so the mismatch is against the real artifact.
      if (actualSha256.trim().toLowerCase() != actualSha256 ||
          !sha256LowerHex.hasMatch(actualSha256.trim().toLowerCase())) {
        return verifier.verifyDigest(
          expectedSha256: expectedSha256,
          actualSha256: actualSha256,
        );
      }
      return ModelIntegrityVerificationResult(
        isValid: false,
        expectedSha256: expectedSha256,
        actualSha256: hashed,
        quarantineRequired: true,
        code: ModelIntegrityCode.sha256Mismatch,
        reasonZh: '提供的摘要与产物字节的 SHA-256（$hashed）不一致，拒绝作为已校验完成，产物必须隔离并重算。',
        reasonEn:
            'The supplied digest does not match the SHA-256 of the artifact '
            'bytes ($hashed); the chunk is not marked verified and must be '
            'quarantined and recomputed.',
      );
    }
    return verifier.verifyBytes(expectedSha256: expectedSha256, bytes: bytes);
  }
  return verifier.verifyDigest(
    expectedSha256: expectedSha256,
    actualSha256: actualSha256 ?? '',
  );
}

bool _matchingVerifiedDigests(String? expected, String? actual) {
  if (expected == null || actual == null) return false;
  if (expected != expected.trim().toLowerCase() ||
      actual != actual.trim().toLowerCase()) {
    return false;
  }
  if (!sha256LowerHex.hasMatch(expected) || !sha256LowerHex.hasMatch(actual)) {
    return false;
  }
  return expected == actual;
}

List<HandoffChunkSnapshot> _normalizedChunks(
  List<HandoffChunkSnapshot> chunks,
  int totalStages,
) {
  if (chunks.isEmpty) {
    throw ArgumentError('A job must declare at least one chunk.');
  }
  final seenIds = <String>{};
  final seenIndex = <int>{};
  for (final chunk in chunks) {
    if (!seenIds.add(chunk.chunkId)) {
      throw ArgumentError('Duplicate chunkId "${chunk.chunkId}".');
    }
    if (!seenIndex.add(chunk.index)) {
      throw ArgumentError('Duplicate chunk index ${chunk.index}.');
    }
    if (chunk.stage > totalStages) {
      throw ArgumentError(
        'Chunk "${chunk.chunkId}" stage ${chunk.stage} exceeds '
        'totalStages $totalStages.',
      );
    }
  }
  final ordered = [...chunks]
    ..sort((a, b) {
      final byIndex = a.index.compareTo(b.index);
      if (byIndex != 0) return byIndex;
      return a.chunkId.compareTo(b.chunkId);
    });
  return List<HandoffChunkSnapshot>.unmodifiable(ordered);
}

double _aggregateProgress(List<HandoffChunkSnapshot> chunks) {
  if (chunks.isEmpty) return 0;
  var sum = 0.0;
  for (final chunk in chunks) {
    sum += chunk.isVerifiedComplete ? 1.0 : chunk.progress;
  }
  return clampProgress(sum / chunks.length);
}

int _currentStageOf(List<HandoffChunkSnapshot> chunks, int totalStages) {
  var minUnfinished = totalStages;
  var foundUnfinished = false;
  for (final chunk in chunks) {
    if (!chunk.isVerifiedComplete) {
      foundUnfinished = true;
      if (chunk.stage < minUnfinished) {
        minUnfinished = chunk.stage;
      }
    }
  }
  if (!foundUnfinished) return totalStages;
  return minUnfinished < 1 ? 1 : minUnfinished;
}

HandoffJobStatus _statusAfter(
  List<HandoffChunkSnapshot> chunks,
  HandoffJobStatus current,
) {
  if (current.isTerminal) return current;
  if (chunks.isNotEmpty && chunks.every((chunk) => chunk.isVerifiedComplete)) {
    return HandoffJobStatus.completed;
  }
  return current;
}

bool _listEquals(List<HandoffChunkSnapshot> a, List<HandoffChunkSnapshot> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// SHA-256 helper re-exported for handoff call sites that hash fixtures.
String handoffSha256Hex(List<int> bytes) => Sha256Hasher.hashHex(bytes);
