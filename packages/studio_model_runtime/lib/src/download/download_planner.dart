/// Deterministic chunk planner with cache-eviction coupling.
/// Web-safe: this library does not import the dart IO library.
library;

import '../cache_eviction.dart';
import '../canonical_json.dart';
import '../enums.dart';
import '../model_variant.dart';
import '../validation.dart';
import 'download_chunk.dart';

/// Default download chunk size: 4 MiB.
const int defaultDownloadChunkSizeBytes = 4 * 1024 * 1024;

/// Stable outcome code for a [ModelDownloadPlan].
enum DownloadPlanCode {
  ok,
  alreadyInstalled,
  insufficientBudget,
  invalidArgument,
  resumeMismatch,
}

extension DownloadPlanCodeWire on DownloadPlanCode {
  String get wireCode => switch (this) {
    DownloadPlanCode.ok => 'OK',
    DownloadPlanCode.alreadyInstalled => 'ALREADY_INSTALLED',
    DownloadPlanCode.insufficientBudget => 'INSUFFICIENT_BUDGET',
    DownloadPlanCode.invalidArgument => 'INVALID_ARGUMENT',
    DownloadPlanCode.resumeMismatch => 'RESUME_MISMATCH',
  };

  static DownloadPlanCode fromWire(String code) {
    for (final value in DownloadPlanCode.values) {
      if (value.wireCode == code || value.name == code) {
        return value;
      }
    }
    throw FormatException('Unknown DownloadPlanCode: $code');
  }
}

/// Deterministic plan describing eviction plus remaining chunks.
final class ModelDownloadPlan {
  const ModelDownloadPlan({
    required this.canProceed,
    required this.code,
    required this.variant,
    required this.chunkSizeBytes,
    required this.chunks,
    required this.evictionPlan,
    required this.shortfallBytes,
    required this.reasonZh,
    required this.reasonEn,
  });

  final bool canProceed;
  final DownloadPlanCode code;
  final ModelVariantSpec variant;
  final int chunkSizeBytes;
  final List<ModelDownloadChunk> chunks;
  final CacheEvictionPlan evictionPlan;
  final int shortfallBytes;
  final String reasonZh;
  final String reasonEn;

  /// Chunks that are not legally complete and still need work.
  List<ModelDownloadChunk> get remainingChunks => [
    for (final chunk in chunks)
      if (!chunk.isLegallyComplete) chunk,
  ];

  int get remainingBytes => remainingChunks.fold<int>(
    0,
    (sum, chunk) => sum + (chunk.lengthBytes - chunk.receivedBytes),
  );

  Map<String, Object?> toJson() => {
    'canProceed': canProceed,
    'chunkSizeBytes': chunkSizeBytes,
    'chunks': [for (final chunk in chunks) chunk.toJson()],
    'code': code.wireCode,
    'evictionPlan': evictionPlan.toJson(),
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'remainingBytes': remainingBytes,
    'shortfallBytes': shortfallBytes,
    'variant': variant.toJson(),
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory ModelDownloadPlan.fromJson(Map<String, Object?> json) {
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
    return ModelDownloadPlan(
      canProceed: json['canProceed'] == true,
      code: DownloadPlanCodeWire.fromWire((json['code'] as String?) ?? ''),
      variant: ModelVariantSpec.fromJson(Map<String, Object?>.from(variantRaw)),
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
      shortfallBytes: _readInt(json, 'shortfallBytes', defaultValue: 0),
      reasonZh: (json['reasonZh'] as String?) ?? '',
      reasonEn: (json['reasonEn'] as String?) ?? '',
    );
  }
}

/// Reconstruct a [CacheEvictionPlan] from JSON without modifying the
/// eviction planner library.
CacheEvictionPlan cacheEvictionPlanFromJson(Map<String, Object?> json) {
  final idsRaw = json['evictModelIds'];
  if (idsRaw is! List) {
    throw const FormatException('Field "evictModelIds" must be a list.');
  }
  return CacheEvictionPlan(
    canProceed: json['canProceed'] == true,
    code: CachePlanCodeWire.fromWire((json['code'] as String?) ?? ''),
    evictModelIds: List<String>.unmodifiable([for (final id in idsRaw) '$id']),
    freedBytes: _readInt(json, 'freedBytes', defaultValue: 0),
    currentUsageBytes: _readInt(json, 'currentUsageBytes', defaultValue: 0),
    projectedUsageBytes: _readInt(json, 'projectedUsageBytes', defaultValue: 0),
    shortfallBytes: _readInt(json, 'shortfallBytes', defaultValue: 0),
    reasonZh: (json['reasonZh'] as String?) ?? '',
    reasonEn: (json['reasonEn'] as String?) ?? '',
  );
}

/// Builds a deterministic chunk plan and consults
/// [ModelCacheEvictionPlanner] before any download is scheduled.
final class ModelDownloadPlanner {
  const ModelDownloadPlanner({
    this.evictionPlanner = const ModelCacheEvictionPlanner(),
    this.defaultChunkSizeBytes = defaultDownloadChunkSizeBytes,
  });

  final ModelCacheEvictionPlanner evictionPlanner;
  final int defaultChunkSizeBytes;

  ModelDownloadPlan plan({
    required ModelVariantSpec variant,
    required int maxBudgetBytes,
    required List<InstalledModelEntry> installed,
    int? chunkSizeBytes,
    List<ModelDownloadChunk>? existingChunks,
  }) {
    final chunkSize = chunkSizeBytes ?? defaultChunkSizeBytes;
    if (chunkSize <= 0) {
      return _reject(
        variant: variant,
        chunkSizeBytes: chunkSize,
        code: DownloadPlanCode.invalidArgument,
        evictionPlan: _emptyEviction(
          canProceed: false,
          code: CachePlanCode.invalidArgument,
          reasonZh: '分片大小必须为正整数。',
          reasonEn: 'Chunk size must be a positive integer.',
        ),
        reasonZh: '分片大小必须为正整数，当前为 $chunkSize。',
        reasonEn: 'Chunk size must be a positive integer, got $chunkSize.',
      );
    }
    if (variant.sizeBytes <= 0) {
      return _reject(
        variant: variant,
        chunkSizeBytes: chunkSize,
        code: DownloadPlanCode.invalidArgument,
        evictionPlan: _emptyEviction(
          canProceed: false,
          code: CachePlanCode.invalidArgument,
          reasonZh: '模型体积必须为正整数。',
          reasonEn: 'Model size must be a positive integer.',
        ),
        reasonZh: '模型「${variant.id}」体积必须为正整数，当前为 ${variant.sizeBytes}。',
        reasonEn:
            'Model "${variant.id}" size must be a positive integer, got '
            '${variant.sizeBytes}.',
      );
    }
    final digest = variant.sha256.trim();
    if (digest.isEmpty ||
        digest != variant.sha256 ||
        !sha256LowerHex.hasMatch(digest)) {
      return _reject(
        variant: variant,
        chunkSizeBytes: chunkSize,
        code: DownloadPlanCode.invalidArgument,
        evictionPlan: _emptyEviction(
          canProceed: false,
          code: CachePlanCode.invalidArgument,
          reasonZh: 'SHA-256 校验值非法。',
          reasonEn: 'SHA-256 digest is invalid.',
        ),
        reasonZh: '模型「${variant.id}」缺少合法的 64 位小写 SHA-256，拒绝规划下载。',
        reasonEn:
            'Model "${variant.id}" is missing a valid 64-character lowercase '
            'SHA-256 digest; the download is not planned.',
      );
    }

    final layout = splitIntoChunks(variant.sizeBytes, chunkSize);
    List<ModelDownloadChunk> chunks;
    try {
      chunks = mergeExistingChunks(
        layout: layout,
        existing: existingChunks ?? const [],
        sizeBytes: variant.sizeBytes,
      );
    } on FormatException catch (error) {
      return _reject(
        variant: variant,
        chunkSizeBytes: chunkSize,
        code: DownloadPlanCode.resumeMismatch,
        evictionPlan: _emptyEviction(
          canProceed: false,
          code: CachePlanCode.invalidArgument,
          reasonZh: '已有断点分片与模型布局不匹配。',
          reasonEn: 'Existing resume chunks do not match the model layout.',
        ),
        reasonZh: '已有断点分片与模型「${variant.id}」的布局不匹配：${error.message}',
        reasonEn:
            'Existing resume chunks do not match the layout of model '
            '"${variant.id}": ${error.message}',
      );
    }

    final eviction = evictionPlanner.plan(
      maxBudgetBytes: maxBudgetBytes,
      installed: installed,
      incomingSizeBytes: variant.sizeBytes,
      incomingModelId: variant.id,
    );

    if (!eviction.canProceed) {
      final code = eviction.code == CachePlanCode.insufficientBudget
          ? DownloadPlanCode.insufficientBudget
          : DownloadPlanCode.invalidArgument;
      return ModelDownloadPlan(
        canProceed: false,
        code: code,
        variant: variant,
        chunkSizeBytes: chunkSize,
        chunks: const [],
        evictionPlan: eviction,
        shortfallBytes: eviction.shortfallBytes,
        reasonZh: eviction.reasonZh,
        reasonEn: eviction.reasonEn,
      );
    }

    final remaining = [
      for (final chunk in chunks)
        if (!chunk.isLegallyComplete) chunk,
    ];
    final already = eviction.code == CachePlanCode.alreadyInstalled;
    final remainingBytes = remaining.fold<int>(
      0,
      (sum, chunk) => sum + (chunk.lengthBytes - chunk.receivedBytes),
    );
    final evictNoteZh = eviction.evictModelIds.isEmpty
        ? '无需淘汰缓存。'
        : '将按 LRU 先淘汰 ${eviction.evictModelIds.length} 个模型以释放 ${eviction.freedBytes} 字节。';
    final evictNoteEn = eviction.evictModelIds.isEmpty
        ? 'No cache eviction is required.'
        : 'Evicting ${eviction.evictModelIds.length} model(s) in LRU order first, freeing ${eviction.freedBytes} bytes.';
    return ModelDownloadPlan(
      canProceed: true,
      code: already ? DownloadPlanCode.alreadyInstalled : DownloadPlanCode.ok,
      variant: variant,
      chunkSizeBytes: chunkSize,
      chunks: List<ModelDownloadChunk>.unmodifiable(chunks),
      evictionPlan: eviction,
      shortfallBytes: 0,
      reasonZh: already
          ? '模型「${variant.id}」已安装。仍生成 ${chunks.length} 个分片计划，其中 ${remaining.length} 个未完成（剩余 $remainingBytes 字节）。$evictNoteZh'
          : '已为模型「${variant.id}」（${variant.sizeBytes} 字节）生成 ${chunks.length} 个分片，'
                '分片大小 $chunkSize 字节；跳过 ${chunks.length - remaining.length} 个已合法完成的分片，'
                '剩余 $remainingBytes 字节待下载。$evictNoteZh',
      reasonEn: already
          ? 'Model "${variant.id}" is already installed. A ${chunks.length}-chunk plan was still produced, with ${remaining.length} unfinished chunk(s) ($remainingBytes bytes remaining). $evictNoteEn'
          : 'Planned ${chunks.length} chunk(s) of $chunkSize bytes for model '
                '"${variant.id}" (${variant.sizeBytes} bytes); skipped '
                '${chunks.length - remaining.length} legally completed chunk(s), '
                'leaving $remainingBytes bytes to download. $evictNoteEn',
    );
  }

  /// Split [sizeBytes] into deterministic, contiguous chunks.
  static List<ModelDownloadChunk> splitIntoChunks(
    int sizeBytes,
    int chunkSizeBytes,
  ) {
    if (sizeBytes <= 0 || chunkSizeBytes <= 0) {
      return const [];
    }
    final chunks = <ModelDownloadChunk>[];
    var offset = 0;
    var index = 0;
    while (offset < sizeBytes) {
      final remaining = sizeBytes - offset;
      final length = remaining < chunkSizeBytes ? remaining : chunkSizeBytes;
      chunks.add(
        ModelDownloadChunk(
          index: index,
          offsetBytes: offset,
          lengthBytes: length,
        ),
      );
      offset += length;
      index++;
    }
    return List<ModelDownloadChunk>.unmodifiable(chunks);
  }

  /// Merge a resume checkpoint onto the expected layout. Throws
  /// [FormatException] when the existing ranges are out of bounds or
  /// do not match the planned offsets and lengths.
  static List<ModelDownloadChunk> mergeExistingChunks({
    required List<ModelDownloadChunk> layout,
    required List<ModelDownloadChunk> existing,
    required int sizeBytes,
  }) {
    if (existing.isEmpty) return layout;
    if (existing.length != layout.length) {
      throw FormatException(
        'existing chunk count ${existing.length} does not match planned '
        'count ${layout.length}.',
      );
    }
    final merged = <ModelDownloadChunk>[];
    final seen = <int>{};
    for (final chunk in existing) {
      if (!seen.add(chunk.index)) {
        throw FormatException('duplicate chunk index ${chunk.index}.');
      }
      if (chunk.index < 0 || chunk.index >= layout.length) {
        throw FormatException('chunk index ${chunk.index} is out of range.');
      }
      final expected = layout[chunk.index];
      if (chunk.offsetBytes != expected.offsetBytes ||
          chunk.lengthBytes != expected.lengthBytes) {
        throw FormatException(
          'chunk ${chunk.index} range ${chunk.offsetBytes}+${chunk.lengthBytes} '
          'does not match planned ${expected.offsetBytes}+${expected.lengthBytes}.',
        );
      }
      if (chunk.endExclusiveBytes > sizeBytes || chunk.offsetBytes < 0) {
        throw FormatException(
          'chunk ${chunk.index} is out of bounds for a $sizeBytes-byte model.',
        );
      }
      if (chunk.status == ModelDownloadChunkStatus.completed &&
          chunk.receivedBytes != chunk.lengthBytes) {
        throw FormatException(
          'chunk ${chunk.index} is marked completed but received '
          '${chunk.receivedBytes} of ${chunk.lengthBytes} bytes.',
        );
      }
      merged.add(chunk);
    }
    if (seen.length != layout.length) {
      throw FormatException(
        'existing chunks do not cover every planned index.',
      );
    }
    merged.sort((a, b) => a.index.compareTo(b.index));
    return List<ModelDownloadChunk>.unmodifiable(merged);
  }
}

ModelDownloadPlan _reject({
  required ModelVariantSpec variant,
  required int chunkSizeBytes,
  required DownloadPlanCode code,
  required CacheEvictionPlan evictionPlan,
  required String reasonZh,
  required String reasonEn,
}) {
  return ModelDownloadPlan(
    canProceed: false,
    code: code,
    variant: variant,
    chunkSizeBytes: chunkSizeBytes,
    chunks: const [],
    evictionPlan: evictionPlan,
    shortfallBytes: evictionPlan.shortfallBytes,
    reasonZh: reasonZh,
    reasonEn: reasonEn,
  );
}

CacheEvictionPlan _emptyEviction({
  required bool canProceed,
  required CachePlanCode code,
  required String reasonZh,
  required String reasonEn,
}) {
  return CacheEvictionPlan(
    canProceed: canProceed,
    code: code,
    evictModelIds: const [],
    freedBytes: 0,
    currentUsageBytes: 0,
    projectedUsageBytes: 0,
    shortfallBytes: 0,
    reasonZh: reasonZh,
    reasonEn: reasonEn,
  );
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
