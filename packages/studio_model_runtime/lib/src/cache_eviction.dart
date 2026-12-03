/// Disk-budget LRU eviction planner for cached model variants.
/// Web-safe: this library does not import the dart IO library.
library;

import 'enums.dart';

/// One already-installed model in the on-disk cache.
final class InstalledModelEntry {
  const InstalledModelEntry({
    required this.modelId,
    required this.sizeBytes,
    required this.lastUsedAt,
    this.pinned = false,
    this.inUse = false,
  });

  final String modelId;
  final int sizeBytes;
  final DateTime lastUsedAt;
  final bool pinned;
  final bool inUse;

  bool get isProtected => pinned || inUse;

  Map<String, Object?> toJson() => {
        'inUse': inUse,
        'lastUsedAt': lastUsedAt.toUtc().toIso8601String(),
        'modelId': modelId,
        'pinned': pinned,
        'sizeBytes': sizeBytes,
      };
}

/// Deterministic plan describing whether a download can proceed and
/// which unprotected cache entries must be evicted first.
final class CacheEvictionPlan {
  const CacheEvictionPlan({
    required this.canProceed,
    required this.code,
    required this.evictModelIds,
    required this.freedBytes,
    required this.currentUsageBytes,
    required this.projectedUsageBytes,
    required this.shortfallBytes,
    required this.reasonZh,
    required this.reasonEn,
  });

  final bool canProceed;
  final CachePlanCode code;
  final List<String> evictModelIds;
  final int freedBytes;
  final int currentUsageBytes;
  final int projectedUsageBytes;
  final int shortfallBytes;
  final String reasonZh;
  final String reasonEn;

  Map<String, Object?> toJson() => {
        'canProceed': canProceed,
        'code': code.wireCode,
        'currentUsageBytes': currentUsageBytes,
        'evictModelIds': evictModelIds,
        'freedBytes': freedBytes,
        'projectedUsageBytes': projectedUsageBytes,
        'reasonEn': reasonEn,
        'reasonZh': reasonZh,
        'shortfallBytes': shortfallBytes,
      };
}

/// Plans LRU evictions against a disk budget. Never evicts a [pinned]
/// or [inUse] entry.
final class ModelCacheEvictionPlanner {
  const ModelCacheEvictionPlanner();

  CacheEvictionPlan plan({
    required int maxBudgetBytes,
    required List<InstalledModelEntry> installed,
    required int incomingSizeBytes,
    String? incomingModelId,
  }) {
    if (maxBudgetBytes <= 0 || incomingSizeBytes < 0) {
      return CacheEvictionPlan(
        canProceed: false,
        code: CachePlanCode.invalidArgument,
        evictModelIds: const [],
        freedBytes: 0,
        currentUsageBytes: 0,
        projectedUsageBytes: 0,
        shortfallBytes: 0,
        reasonZh: maxBudgetBytes <= 0
            ? '磁盘预算必须为正整数。'
            : '待下载模型体积不能为负数。',
        reasonEn: maxBudgetBytes <= 0
            ? 'Disk budget must be a positive integer.'
            : 'Incoming model size must not be negative.',
      );
    }

    final seen = <String>{};
    for (final entry in installed) {
      if (entry.modelId.trim().isEmpty || entry.sizeBytes <= 0) {
        return const CacheEvictionPlan(
          canProceed: false,
          code: CachePlanCode.invalidArgument,
          evictModelIds: [],
          freedBytes: 0,
          currentUsageBytes: 0,
          projectedUsageBytes: 0,
          shortfallBytes: 0,
          reasonZh: '已安装记录的模型 ID 不能为空，体积必须为正整数。',
          reasonEn:
              'Installed entries must have a non-empty model id and a '
              'positive size.',
        );
      }
      if (!seen.add(entry.modelId)) {
        return CacheEvictionPlan(
          canProceed: false,
          code: CachePlanCode.invalidArgument,
          evictModelIds: const [],
          freedBytes: 0,
          currentUsageBytes: 0,
          projectedUsageBytes: 0,
          shortfallBytes: 0,
          reasonZh: '已安装记录中存在重复的模型 ID「${entry.modelId}」。',
          reasonEn:
              'Installed entries contain a duplicate model id "${entry.modelId}".',
        );
      }
    }

    final currentUsage =
        installed.fold<int>(0, (sum, entry) => sum + entry.sizeBytes);

    if (incomingModelId != null) {
      InstalledModelEntry? existing;
      for (final entry in installed) {
        if (entry.modelId == incomingModelId) {
          existing = entry;
          break;
        }
      }
      if (existing != null) {
        return CacheEvictionPlan(
          canProceed: true,
          code: CachePlanCode.alreadyInstalled,
          evictModelIds: const [],
          freedBytes: 0,
          currentUsageBytes: currentUsage,
          projectedUsageBytes: currentUsage,
          shortfallBytes: 0,
          reasonZh:
              '模型「$incomingModelId」已安装，无需重复计入下载体积，也不淘汰任何缓存。',
          reasonEn:
              'Model "$incomingModelId" is already installed; the incoming '
              'size is not counted again and no eviction is required.',
        );
      }
    }

    if (currentUsage + incomingSizeBytes <= maxBudgetBytes) {
      return CacheEvictionPlan(
        canProceed: true,
        code: CachePlanCode.ok,
        evictModelIds: const [],
        freedBytes: 0,
        currentUsageBytes: currentUsage,
        projectedUsageBytes: currentUsage + incomingSizeBytes,
        shortfallBytes: 0,
        reasonZh: '当前占用 $currentUsage 字节，加上待下载 $incomingSizeBytes 字节'
            '后仍不超过预算 $maxBudgetBytes 字节，无需淘汰。',
        reasonEn:
            'Current usage $currentUsage bytes plus incoming '
            '$incomingSizeBytes bytes is within the $maxBudgetBytes-byte '
            'budget; no eviction is required.',
      );
    }

    final evictable = installed.where((entry) => !entry.isProtected).toList()
      ..sort(_compareLru);

    final evictIds = <String>[];
    var freed = 0;
    var usage = currentUsage;
    for (final entry in evictable) {
      if (usage + incomingSizeBytes <= maxBudgetBytes) break;
      evictIds.add(entry.modelId);
      freed += entry.sizeBytes;
      usage -= entry.sizeBytes;
    }

    if (usage + incomingSizeBytes <= maxBudgetBytes) {
      return CacheEvictionPlan(
        canProceed: true,
        code: CachePlanCode.ok,
        evictModelIds: List<String>.unmodifiable(evictIds),
        freedBytes: freed,
        currentUsageBytes: currentUsage,
        projectedUsageBytes: usage + incomingSizeBytes,
        shortfallBytes: 0,
        reasonZh:
            '按 LRU（最久未用优先，相同时间戳以模型 ID 升序破平）淘汰 ${evictIds.length} '
            '个未固定且未在使用的模型，可释放 $freed 字节，下载后预计占用 '
            '${usage + incomingSizeBytes} 字节。',
        reasonEn:
            'Evicting ${evictIds.length} unpinned, unused model(s) in LRU '
            'order (oldest last-used first, ties broken by model id) frees '
            '$freed bytes; projected usage is ${usage + incomingSizeBytes} bytes.',
      );
    }

    final shortfall = (usage + incomingSizeBytes) - maxBudgetBytes;
    return CacheEvictionPlan(
      canProceed: false,
      code: CachePlanCode.insufficientBudget,
      evictModelIds: const [],
      freedBytes: 0,
      currentUsageBytes: currentUsage,
      projectedUsageBytes: currentUsage,
      shortfallBytes: shortfall,
      reasonZh:
          '即使按 LRU 卸载全部未固定且未在使用的模型（固定与正在使用的模型受保护，不会被淘汰），'
          '仍缺少 $shortfall 字节才能在预算 $maxBudgetBytes 字节内放入待下载的 '
          '$incomingSizeBytes 字节。拒绝下载，也不会开始不充分的淘汰。',
      reasonEn:
          'Even after evicting every unpinned, unused model (pinned and '
          'in-use models are protected and never evicted), the cache is '
          'still $shortfall bytes short of fitting the incoming '
          '$incomingSizeBytes bytes within the $maxBudgetBytes-byte budget. '
          'The download is refused and no partial eviction is started.',
    );
  }
}

int _compareLru(InstalledModelEntry a, InstalledModelEntry b) {
  final byTime = a.lastUsedAt.toUtc().compareTo(b.lastUsedAt.toUtc());
  if (byTime != 0) return byTime;
  return a.modelId.compareTo(b.modelId);
}
