/// Deterministic download session state machine with JSON checkpoints.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../cache_eviction.dart';
import '../canonical_json.dart';
import '../model_variant.dart';
import 'download_chunk.dart';
import 'download_planner.dart';
import 'integrity.dart';

/// Lifecycle of a [ModelDownloadSession].
enum ModelDownloadSessionState {
  planned,
  evicting,
  downloading,
  paused,
  verifying,
  completed,
  quarantined,
  failed,
  canceled,
}

extension ModelDownloadSessionStateWire on ModelDownloadSessionState {
  String get wireCode => name;

  static ModelDownloadSessionState fromWire(String code) {
    for (final value in ModelDownloadSessionState.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown ModelDownloadSessionState: $code');
  }
}

/// Resumable, deterministic model download session.
final class ModelDownloadSession {
  ModelDownloadSession._({
    required this.sessionId,
    required this.variant,
    required this.chunkSizeBytes,
    required List<ModelDownloadChunk> chunks,
    required this.evictionPlan,
    required this.planCode,
    required this._state,
    required this.reasonZh,
    required this.reasonEn,
    required this.quarantineCleanupRequired,
    required List<String> quarantinedArtifactIds,
    this._verification,
    required this._evictionConfirmed,
  }) : _chunks = [...chunks],
       _quarantinedArtifactIds = [...quarantinedArtifactIds];

  /// Create a session from a successful (or already-installed) plan.
  factory ModelDownloadSession.fromPlan({
    required String sessionId,
    required ModelDownloadPlan plan,
  }) {
    final id = sessionId.trim();
    if (id.isEmpty) {
      throw ArgumentError('sessionId must not be empty.');
    }
    if (!plan.canProceed) {
      throw ArgumentError(
        'Cannot start a download session from a rejected plan '
        '(${plan.code.wireCode}).',
      );
    }
    return ModelDownloadSession._(
      sessionId: id,
      variant: plan.variant,
      chunkSizeBytes: plan.chunkSizeBytes,
      chunks: plan.chunks,
      evictionPlan: plan.evictionPlan,
      planCode: plan.code,
      state: ModelDownloadSessionState.planned,
      reasonZh: plan.reasonZh,
      reasonEn: plan.reasonEn,
      quarantineCleanupRequired: false,
      quarantinedArtifactIds: const [],
      evictionConfirmed: plan.evictionPlan.evictModelIds.isEmpty,
    );
  }

  final String sessionId;
  final ModelVariantSpec variant;
  final int chunkSizeBytes;
  final List<ModelDownloadChunk> _chunks;
  final CacheEvictionPlan evictionPlan;
  final DownloadPlanCode planCode;
  ModelDownloadSessionState _state;
  String reasonZh;
  String reasonEn;
  bool quarantineCleanupRequired;
  final List<String> _quarantinedArtifactIds;
  ModelIntegrityVerificationResult? _verification;
  bool _evictionConfirmed;
  final Map<int, List<int>> _chunkBytes = {};

  ModelDownloadSessionState get state => _state;

  List<ModelDownloadChunk> get chunks =>
      List<ModelDownloadChunk>.unmodifiable(_chunks);

  List<String> get quarantinedArtifactIds =>
      List<String>.unmodifiable(_quarantinedArtifactIds);

  ModelIntegrityVerificationResult? get verification => _verification;

  bool get evictionConfirmed => _evictionConfirmed;

  bool get isTerminal =>
      _state == ModelDownloadSessionState.completed ||
      _state == ModelDownloadSessionState.quarantined ||
      _state == ModelDownloadSessionState.failed ||
      _state == ModelDownloadSessionState.canceled;

  /// Key for the assembled (temporary) artifact of this session.
  String get sessionArtifactId => 'model-download/$sessionId';

  String chunkArtifactId(int index) => 'model-download/$sessionId/chunk/$index';

  /// Progress in `[0.0, 1.0]`, clamped.
  double get progress {
    if (variant.sizeBytes <= 0) return 0;
    var received = 0;
    for (final chunk in _chunks) {
      final value = chunk.receivedBytes;
      if (value <= 0) continue;
      received += value > chunk.lengthBytes ? chunk.lengthBytes : value;
    }
    final raw = received / variant.sizeBytes;
    if (raw.isNaN || raw.isNegative) return 0;
    if (raw > 1) return 1;
    return raw;
  }

  /// Enter `evicting` when the plan requires LRU eviction, otherwise
  /// enter `downloading` (or `verifying` if every chunk is already done).
  void begin() {
    _ensureMutable({ModelDownloadSessionState.planned});
    if (!_evictionConfirmed && evictionPlan.evictModelIds.isNotEmpty) {
      _state = ModelDownloadSessionState.evicting;
      reasonZh = '正在按计划淘汰 ${evictionPlan.evictModelIds.length} 个缓存模型。';
      reasonEn =
          'Evicting ${evictionPlan.evictModelIds.length} cached model(s) as planned.';
      return;
    }
    _enterDownloadingOrVerifying();
  }

  /// Confirm that planned evictions have been applied.
  void confirmEviction() {
    _ensureMutable({ModelDownloadSessionState.evicting});
    _evictionConfirmed = true;
    _enterDownloadingOrVerifying();
  }

  void pause() {
    _ensureMutable({ModelDownloadSessionState.downloading});
    _state = ModelDownloadSessionState.paused;
    reasonZh = '下载已暂停，可从已完成分片之后续传。';
    reasonEn = 'Download paused; it can resume from legally completed chunks.';
  }

  void resume() {
    _ensureMutable({ModelDownloadSessionState.paused});
    _enterDownloadingOrVerifying();
    if (_state == ModelDownloadSessionState.downloading) {
      reasonZh = '下载已恢复，从剩余未完成分片继续。';
      reasonEn = 'Download resumed from the remaining unfinished chunks.';
    }
  }

  void cancel() {
    if (isTerminal) {
      throw StateError(
        'Cannot cancel a session that is already ${_state.wireCode}.',
      );
    }
    _state = ModelDownloadSessionState.canceled;
    _chunkBytes.clear();
    reasonZh = '下载已取消。';
    reasonEn = 'The download was canceled.';
  }

  void fail({required String reasonZh, required String reasonEn}) {
    _ensureMutable({
      ModelDownloadSessionState.planned,
      ModelDownloadSessionState.evicting,
      ModelDownloadSessionState.downloading,
      ModelDownloadSessionState.paused,
      ModelDownloadSessionState.verifying,
    });
    _state = ModelDownloadSessionState.failed;
    this.reasonZh = reasonZh;
    this.reasonEn = reasonEn;
  }

  /// Record partial progress on a chunk. [receivedBytes] is clamped to
  /// `[0, lengthBytes]`.
  void recordChunkProgress(int index, int receivedBytes) {
    _ensureMutable({ModelDownloadSessionState.downloading});
    final chunk = _chunkAt(index);
    if (chunk.isLegallyComplete) {
      throw StateError('Chunk $index is already legally complete.');
    }
    final clamped = receivedBytes < 0
        ? 0
        : (receivedBytes > chunk.lengthBytes
              ? chunk.lengthBytes
              : receivedBytes);
    _chunks[index] = chunk.copyWith(
      status: ModelDownloadChunkStatus.downloading,
      receivedBytes: clamped,
    );
  }

  void completeChunk(int index, {String? etag, String? checksum}) {
    _ensureMutable({ModelDownloadSessionState.downloading});
    final chunk = _chunkAt(index);
    _chunks[index] = chunk.copyWith(
      status: ModelDownloadChunkStatus.completed,
      receivedBytes: chunk.lengthBytes,
      etag: etag,
      checksum: checksum,
    );
    _maybeEnterVerifying();
  }

  /// Complete [index] and retain its bytes for a later / automatic
  /// integrity check. [bytes] must be exactly `lengthBytes` long.
  void completeChunkWithBytes(int index, List<int> bytes) {
    final chunk = _chunkAt(index);
    if (bytes.length != chunk.lengthBytes) {
      throw ArgumentError(
        'Chunk $index expected ${chunk.lengthBytes} bytes, got ${bytes.length}.',
      );
    }
    _chunkBytes[index] = List<int>.from(bytes);
    completeChunk(index);
    if (_state == ModelDownloadSessionState.verifying) {
      _tryAutoVerify();
    }
  }

  void failChunk(int index, {String? reasonZh, String? reasonEn}) {
    _ensureMutable({ModelDownloadSessionState.downloading});
    final chunk = _chunkAt(index);
    if (chunk.isLegallyComplete) {
      throw StateError('Chunk $index is already legally complete.');
    }
    _chunks[index] = chunk.copyWith(status: ModelDownloadChunkStatus.failed);
    this.reasonZh = reasonZh ?? '分片 $index 下载失败。';
    this.reasonEn = reasonEn ?? 'Chunk $index failed to download.';
  }

  /// Reset a failed (or incomplete) chunk to `pending` and increment
  /// its retry counter so it can be fetched again.
  void retryChunk(int index) {
    _ensureMutable({
      ModelDownloadSessionState.downloading,
      ModelDownloadSessionState.paused,
    });
    final chunk = _chunkAt(index);
    if (chunk.isLegallyComplete) {
      throw StateError('Chunk $index is already legally complete.');
    }
    _chunkBytes.remove(index);
    _chunks[index] = chunk.copyWith(
      status: ModelDownloadChunkStatus.pending,
      receivedBytes: 0,
      retryCount: chunk.retryCount + 1,
      clearChecksum: true,
      clearEtag: true,
    );
  }

  /// Finalize with an already-assembled payload.
  ModelIntegrityVerificationResult verifyAssembledBytes(
    List<int> bytes, {
    ModelIntegrityVerifier verifier = const ModelIntegrityVerifier(),
  }) {
    _ensureVerifying();
    if (bytes.length != variant.sizeBytes) {
      final result = ModelIntegrityVerificationResult(
        isValid: false,
        expectedSha256: variant.sha256,
        actualSha256: '',
        quarantineRequired: true,
        code: ModelIntegrityCode.sha256Mismatch,
        reasonZh:
            '组装后的字节数为 ${bytes.length}，与模型声明的 ${variant.sizeBytes} 不一致，产物必须隔离清理。',
        reasonEn:
            'Assembled payload is ${bytes.length} bytes, not the declared '
            '${variant.sizeBytes}; the artifact must be quarantined.',
      );
      _applyVerification(result);
      return result;
    }
    final result = verifier.verifyBytes(
      expectedSha256: variant.sha256,
      bytes: bytes,
    );
    _applyVerification(result);
    return result;
  }

  /// Finalize with per-chunk payloads, hashed in index order.
  ModelIntegrityVerificationResult verifyChunkBytes(
    List<List<int>> chunkBytes, {
    ModelIntegrityVerifier verifier = const ModelIntegrityVerifier(),
  }) {
    _ensureVerifying();
    if (chunkBytes.length != _chunks.length) {
      throw ArgumentError(
        'Expected ${_chunks.length} chunk payloads, got ${chunkBytes.length}.',
      );
    }
    for (var i = 0; i < _chunks.length; i++) {
      if (chunkBytes[i].length != _chunks[i].lengthBytes) {
        throw ArgumentError(
          'Chunk $i expected ${_chunks[i].lengthBytes} bytes, '
          'got ${chunkBytes[i].length}.',
        );
      }
    }
    final result = verifier.verifyChunks(
      expectedSha256: variant.sha256,
      chunks: chunkBytes,
    );
    _applyVerification(result);
    return result;
  }

  /// Finalize by comparing an already-computed digest.
  ModelIntegrityVerificationResult verifyDigest(
    String actualSha256, {
    ModelIntegrityVerifier verifier = const ModelIntegrityVerifier(),
  }) {
    _ensureVerifying();
    final result = verifier.verifyDigest(
      expectedSha256: variant.sha256,
      actualSha256: actualSha256,
    );
    _applyVerification(result);
    return result;
  }

  Map<String, Object?> toJson() => {
    'chunkSizeBytes': chunkSizeBytes,
    'chunks': [for (final chunk in _chunks) chunk.toJson()],
    'evictionConfirmed': _evictionConfirmed,
    'evictionPlan': evictionPlan.toJson(),
    'planCode': planCode.wireCode,
    'progress': progress,
    'quarantineCleanupRequired': quarantineCleanupRequired,
    'quarantinedArtifactIds': _quarantinedArtifactIds,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'sessionArtifactId': sessionArtifactId,
    'sessionId': sessionId,
    'state': _state.wireCode,
    'variant': variant.toJson(),
    'verification': _verification?.toJson(),
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory ModelDownloadSession.fromJson(Map<String, Object?> json) {
    final sessionId = json['sessionId'];
    if (sessionId is! String || sessionId.trim().isEmpty) {
      throw const FormatException(
        'Field "sessionId" must be a non-empty string.',
      );
    }
    final variantRaw = json['variant'];
    if (variantRaw is! Map) {
      throw const FormatException('Field "variant" must be an object.');
    }
    final evictionRaw = json['evictionPlan'];
    if (evictionRaw is! Map) {
      throw const FormatException('Field "evictionPlan" must be an object.');
    }
    final chunkRaw = json['chunks'];
    if (chunkRaw is! List) {
      throw const FormatException('Field "chunks" must be a list.');
    }
    final verificationRaw = json['verification'];
    ModelIntegrityVerificationResult? verification;
    if (verificationRaw != null) {
      if (verificationRaw is! Map) {
        throw const FormatException('Field "verification" must be an object.');
      }
      verification = ModelIntegrityVerificationResult.fromJson(
        Map<String, Object?>.from(verificationRaw),
      );
    }
    final quarantinedRaw = json['quarantinedArtifactIds'];
    final quarantined = <String>[];
    if (quarantinedRaw != null) {
      if (quarantinedRaw is! List) {
        throw const FormatException(
          'Field "quarantinedArtifactIds" must be a list.',
        );
      }
      for (final item in quarantinedRaw) {
        quarantined.add('$item');
      }
    }
    try {
      return ModelDownloadSession._(
        sessionId: sessionId,
        variant: ModelVariantSpec.fromJson(
          Map<String, Object?>.from(variantRaw),
        ),
        chunkSizeBytes: _readInt(json, 'chunkSizeBytes'),
        chunks: [
          for (final item in chunkRaw)
            ModelDownloadChunk.fromJson(
              item is Map
                  ? Map<String, Object?>.from(item)
                  : (throw const FormatException(
                      'Each chunk must be an object.',
                    )),
            ),
        ],
        evictionPlan: cacheEvictionPlanFromJson(
          Map<String, Object?>.from(evictionRaw),
        ),
        planCode: DownloadPlanCodeWire.fromWire(
          (json['planCode'] as String?) ?? 'OK',
        ),
        state: ModelDownloadSessionStateWire.fromWire(
          (json['state'] as String?) ?? '',
        ),
        reasonZh: (json['reasonZh'] as String?) ?? '',
        reasonEn: (json['reasonEn'] as String?) ?? '',
        quarantineCleanupRequired: json['quarantineCleanupRequired'] == true,
        quarantinedArtifactIds: quarantined,
        verification: verification,
        evictionConfirmed: json['evictionConfirmed'] == true,
      );
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('Corrupt download session JSON: $error');
    }
  }

  factory ModelDownloadSession.fromCanonicalJson(String source) {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Corrupt download session JSON: ${error.message}');
    }
    if (decoded is! Map) {
      throw const FormatException('Download session JSON must be an object.');
    }
    return ModelDownloadSession.fromJson(Map<String, Object?>.from(decoded));
  }

  void _enterDownloadingOrVerifying() {
    if (_allChunksComplete()) {
      _state = ModelDownloadSessionState.verifying;
      reasonZh = '全部分片已到齐，正在进行 SHA-256 完整性校验。';
      reasonEn =
          'All chunks have arrived; SHA-256 integrity verification is running.';
      _tryAutoVerify();
      return;
    }
    _state = ModelDownloadSessionState.downloading;
    reasonZh = '开始按剩余分片下载模型「${variant.id}」。';
    reasonEn = 'Downloading remaining chunks of model "${variant.id}".';
  }

  void _maybeEnterVerifying() {
    if (_allChunksComplete()) {
      _state = ModelDownloadSessionState.verifying;
      reasonZh = '全部分片已到齐，正在进行 SHA-256 完整性校验。';
      reasonEn =
          'All chunks have arrived; SHA-256 integrity verification is running.';
      _tryAutoVerify();
    }
  }

  bool _allChunksComplete() =>
      _chunks.isNotEmpty && _chunks.every((chunk) => chunk.isLegallyComplete);

  void _tryAutoVerify() {
    if (_state != ModelDownloadSessionState.verifying) return;
    if (_chunkBytes.length != _chunks.length) return;
    final payloads = <List<int>>[
      for (var i = 0; i < _chunks.length; i++)
        _chunkBytes[i] ??
            (throw StateError('Missing retained bytes for chunk $i.')),
    ];
    verifyChunkBytes(payloads);
  }

  void _applyVerification(ModelIntegrityVerificationResult result) {
    _verification = result;
    _chunkBytes.clear();
    if (result.isValid && !result.quarantineRequired) {
      _state = ModelDownloadSessionState.completed;
      quarantineCleanupRequired = false;
      _quarantinedArtifactIds.clear();
      reasonZh = result.reasonZh;
      reasonEn = result.reasonEn;
      return;
    }
    _state = ModelDownloadSessionState.quarantined;
    quarantineCleanupRequired = true;
    _quarantinedArtifactIds
      ..clear()
      ..add(sessionArtifactId);
    for (final chunk in _chunks) {
      _quarantinedArtifactIds.add(chunkArtifactId(chunk.index));
    }
    reasonZh = result.reasonZh;
    reasonEn = result.reasonEn;
  }

  void _ensureVerifying() {
    if (_state != ModelDownloadSessionState.verifying) {
      throw StateError(
        'Integrity verification is only allowed in the verifying state, '
        'not ${_state.wireCode}.',
      );
    }
  }

  void _ensureMutable(Set<ModelDownloadSessionState> allowed) {
    if (isTerminal) {
      throw StateError(
        'Session $sessionId is already ${_state.wireCode} and cannot be mutated.',
      );
    }
    if (!allowed.contains(_state)) {
      throw StateError(
        'Session $sessionId is ${_state.wireCode}, which is not allowed here.',
      );
    }
  }

  ModelDownloadChunk _chunkAt(int index) {
    if (index < 0 || index >= _chunks.length) {
      throw RangeError.index(index, _chunks, 'index');
    }
    return _chunks[index];
  }
}

int _readInt(Map<String, Object?> json, String key, {int? defaultValue}) {
  final value = json[key];
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw FormatException('Field "$key" must be an integer.');
}
