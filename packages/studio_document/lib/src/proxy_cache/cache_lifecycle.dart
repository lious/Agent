part of 'proxy_cache.dart';

/// Cache kind managed by [CacheLifecycleManager].
enum CacheCategory { proxy, renderPreview, waveformThumbnail, orphan }

/// Why a non-protected cache entry is evicted by a dry-run plan.
enum CacheEvictionReason { orphan, ttlExpired, lruQuota }

/// One cache object considered by the lifecycle manager.
final class CacheEntry {
  CacheEntry({
    required this.entryId,
    required this.category,
    required this.sizeBytes,
    required this.lastAccessedEpochMs,
    int? lastModifiedEpochMs,
    this.projectId,
    this.assetId,
    this.logicalPath,
    this.pinned = false,
  }) : lastModifiedEpochMs = lastModifiedEpochMs ?? lastAccessedEpochMs {
    _validateId(entryId, field: 'entryId');
    _validateNonNegativeInt(sizeBytes, field: 'sizeBytes');
    _validateNonNegativeInt(lastAccessedEpochMs, field: 'lastAccessedEpochMs');
    _validateNonNegativeInt(
      this.lastModifiedEpochMs,
      field: 'lastModifiedEpochMs',
    );
    if (projectId != null) {
      _validateId(projectId!, field: 'projectId');
    }
    if (assetId != null) {
      _validateId(assetId!, field: 'assetId');
    }
    if (logicalPath != null) {
      _validateText(
        logicalPath!,
        field: 'logicalPath',
        maxChars: _maxPathChars,
      );
    }
  }

  factory CacheEntry.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CacheEntry(
      entryId: _asString(map['entryId'], field: 'entryId'),
      category: _parseEnum(
        map['category'],
        values: CacheCategory.values,
        field: 'category',
      ),
      sizeBytes: _asInt(map['sizeBytes'], field: 'sizeBytes'),
      lastAccessedEpochMs: _asInt(
        map['lastAccessedEpochMs'],
        field: 'lastAccessedEpochMs',
      ),
      lastModifiedEpochMs: _asIntOrNull(
        map['lastModifiedEpochMs'],
        field: 'lastModifiedEpochMs',
      ),
      projectId: _emptyToNull(_asStringOrNull(map['projectId'])),
      assetId: _emptyToNull(_asStringOrNull(map['assetId'])),
      logicalPath: _emptyToNull(_asStringOrNull(map['logicalPath'])),
      pinned: _asBool(map['pinned'], defaultValue: false, field: 'pinned'),
    );
  }

  final String entryId;
  final CacheCategory category;
  final int sizeBytes;
  final int lastAccessedEpochMs;
  final int lastModifiedEpochMs;
  final String? projectId;
  final String? assetId;
  final String? logicalPath;
  final bool pinned;

  /// Most recent of last access and last modification, used by TTL.
  int get freshnessEpochMs => lastAccessedEpochMs >= lastModifiedEpochMs
      ? lastAccessedEpochMs
      : lastModifiedEpochMs;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'category': category.name,
    'entryId': entryId,
    'lastAccessedEpochMs': lastAccessedEpochMs,
    'lastModifiedEpochMs': lastModifiedEpochMs,
    'logicalPath': logicalPath,
    'pinned': pinned,
    'projectId': projectId,
    'sizeBytes': sizeBytes,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is CacheEntry && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Disk quota, TTL and category-protection policy for cache eviction.
final class CachePolicy {
  CachePolicy._({
    required this.maxQuotaBytes,
    required this.maxRetentionDays,
    required this.evictOrphansFirst,
    required List<CacheCategory> protectedCategories,
  }) : protectedCategories = List.unmodifiable(protectedCategories) {
    _validateNonNegativeInt(maxQuotaBytes, field: 'maxQuotaBytes');
    _validateNonNegativeInt(maxRetentionDays, field: 'maxRetentionDays');
    if (maxQuotaBytes > proxyCacheMaxSafeInt) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidRange,
        path: 'maxQuotaBytes',
        message: 'maxQuotaBytes exceeds the safe integer range',
      );
    }
    _validateResourceLimit(
      this.protectedCategories.length,
      CacheCategory.values.length,
      field: 'protectedCategories',
    );
  }

  /// Construct a policy from a raw byte quota.
  factory CachePolicy.bytes({
    required int maxQuotaBytes,
    required int maxRetentionDays,
    bool evictOrphansFirst = true,
    Iterable<CacheCategory> protectedCategories = const [],
  }) {
    return CachePolicy._(
      maxQuotaBytes: maxQuotaBytes,
      maxRetentionDays: maxRetentionDays,
      evictOrphansFirst: evictOrphansFirst,
      protectedCategories: _sortedCategories(protectedCategories),
    );
  }

  /// Construct a policy from an SI megabyte quota (1 MB = 1,000,000 bytes).
  factory CachePolicy.megabytes({
    required int maxQuotaMegabytes,
    required int maxRetentionDays,
    bool evictOrphansFirst = true,
    Iterable<CacheCategory> protectedCategories = const [],
  }) {
    _validateNonNegativeInt(maxQuotaMegabytes, field: 'maxQuotaMegabytes');
    return CachePolicy.bytes(
      maxQuotaBytes: _requireSafeMul(
        maxQuotaMegabytes,
        proxyCacheBytesPerMegabyte,
        field: 'maxQuotaMegabytes',
      ),
      maxRetentionDays: maxRetentionDays,
      evictOrphansFirst: evictOrphansFirst,
      protectedCategories: protectedCategories,
    );
  }

  /// Construct a policy from an SI gigabyte quota (1 GB = 1,000,000,000 bytes).
  factory CachePolicy.gigabytes({
    required int maxQuotaGigabytes,
    required int maxRetentionDays,
    bool evictOrphansFirst = true,
    Iterable<CacheCategory> protectedCategories = const [],
  }) {
    _validateNonNegativeInt(maxQuotaGigabytes, field: 'maxQuotaGigabytes');
    return CachePolicy.bytes(
      maxQuotaBytes: _requireSafeMul(
        maxQuotaGigabytes,
        proxyCacheBytesPerGigabyte,
        field: 'maxQuotaGigabytes',
      ),
      maxRetentionDays: maxRetentionDays,
      evictOrphansFirst: evictOrphansFirst,
      protectedCategories: protectedCategories,
    );
  }

  factory CachePolicy.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: cachePolicySchemaVersion,
    );
    if (schema != cachePolicySchemaVersion) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    final rawCategories = _asStringList(
      map['protectedCategories'],
      'protectedCategories',
    );
    return CachePolicy.bytes(
      maxQuotaBytes: _asInt(map['maxQuotaBytes'], field: 'maxQuotaBytes'),
      maxRetentionDays: _asInt(
        map['maxRetentionDays'],
        field: 'maxRetentionDays',
      ),
      evictOrphansFirst: _asBool(
        map['evictOrphansFirst'],
        defaultValue: true,
        field: 'evictOrphansFirst',
      ),
      protectedCategories: [
        for (final name in rawCategories)
          _parseEnum(
            name,
            values: CacheCategory.values,
            field: 'protectedCategories',
          ),
      ],
    );
  }

  final int maxQuotaBytes;
  final int maxRetentionDays;
  final bool evictOrphansFirst;
  final List<CacheCategory> protectedCategories;

  bool isCategoryProtected(CacheCategory category) {
    for (final item in protectedCategories) {
      if (item == category) return true;
    }
    return false;
  }

  /// TTL window in milliseconds, saturated at [proxyCacheMaxSafeInt].
  int get maxRetentionMs =>
      _saturatingMul(maxRetentionDays, proxyCacheDayDurationMs);

  Map<String, Object?> toJson() => {
    'evictOrphansFirst': evictOrphansFirst,
    'maxQuotaBytes': maxQuotaBytes,
    'maxRetentionDays': maxRetentionDays,
    'protectedCategories': [
      for (final category in protectedCategories) category.name,
    ],
    'schemaVersion': cachePolicySchemaVersion,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is CachePolicy && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<CacheCategory> _sortedCategories(Iterable<CacheCategory> values) {
  final seen = <CacheCategory>{};
  final result = <CacheCategory>[];
  for (final value in values) {
    if (seen.add(value)) result.add(value);
  }
  result.sort((a, b) => a.name.compareTo(b.name));
  return result;
}

/// Per-entry dry-run decision produced by [CacheLifecycleManager].
final class CacheEvictionDecision {
  CacheEvictionDecision({
    required this.entry,
    required this.evicted,
    this.reason,
    List<String> protectionReasons = const [],
  }) : protectionReasons = List.unmodifiable(protectionReasons) {
    if (evicted && reason == null) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'reason',
        message: 'evicted entries must include a CacheEvictionReason',
      );
    }
    if (!evicted && reason != null) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'reason',
        message: 'retained entries must not include an eviction reason',
      );
    }
    if (evicted && this.protectionReasons.isNotEmpty) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'protectionReasons',
        message: 'protected entries must not be evicted',
      );
    }
    _validateResourceLimit(
      this.protectionReasons.length,
      _maxReasons,
      field: 'protectionReasons',
    );
    for (final code in this.protectionReasons) {
      _validateText(code, field: 'protectionReasons');
    }
  }

  factory CacheEvictionDecision.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final reasonJson = map['reason'];
    return CacheEvictionDecision(
      entry: CacheEntry.fromJson(_requireMap(map['entry'], 'entry')),
      evicted: _asBool(map['evicted'], field: 'evicted'),
      reason: reasonJson == null
          ? null
          : _parseEnum(
              reasonJson,
              values: CacheEvictionReason.values,
              field: 'reason',
            ),
      protectionReasons: _asStringList(
        map['protectionReasons'],
        'protectionReasons',
      ),
    );
  }

  final CacheEntry entry;
  final bool evicted;
  final CacheEvictionReason? reason;
  final List<String> protectionReasons;

  bool get isProtected => protectionReasons.isNotEmpty;

  Map<String, Object?> toJson() => {
    'entry': entry.toJson(),
    'evicted': evicted,
    'protectionReasons': protectionReasons,
    'reason': reason?.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is CacheEvictionDecision && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Per-category scanned / retained / evicted totals.
final class CacheCategoryStats {
  CacheCategoryStats({
    required this.category,
    required this.scannedCount,
    required this.scannedBytes,
    required this.retainedCount,
    required this.retainedBytes,
    required this.evictedCount,
    required this.evictedBytes,
  }) {
    _validateNonNegativeInt(scannedCount, field: 'scannedCount');
    _validateNonNegativeInt(scannedBytes, field: 'scannedBytes');
    _validateNonNegativeInt(retainedCount, field: 'retainedCount');
    _validateNonNegativeInt(retainedBytes, field: 'retainedBytes');
    _validateNonNegativeInt(evictedCount, field: 'evictedCount');
    _validateNonNegativeInt(evictedBytes, field: 'evictedBytes');
    if (retainedCount + evictedCount != scannedCount) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'scannedCount',
        message: 'retainedCount + evictedCount must equal scannedCount',
      );
    }
  }

  factory CacheCategoryStats.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CacheCategoryStats(
      category: _parseEnum(
        map['category'],
        values: CacheCategory.values,
        field: 'category',
      ),
      scannedCount: _asInt(map['scannedCount'], field: 'scannedCount'),
      scannedBytes: _asInt(map['scannedBytes'], field: 'scannedBytes'),
      retainedCount: _asInt(map['retainedCount'], field: 'retainedCount'),
      retainedBytes: _asInt(map['retainedBytes'], field: 'retainedBytes'),
      evictedCount: _asInt(map['evictedCount'], field: 'evictedCount'),
      evictedBytes: _asInt(map['evictedBytes'], field: 'evictedBytes'),
    );
  }

  factory CacheCategoryStats.of(
    CacheCategory category,
    List<CacheEvictionDecision> decisions,
  ) {
    var scannedCount = 0, scannedBytes = 0;
    var retainedCount = 0, retainedBytes = 0;
    var evictedCount = 0, evictedBytes = 0;
    for (final decision in decisions) {
      if (decision.entry.category != category) continue;
      scannedCount++;
      scannedBytes = _saturatingAdd(scannedBytes, decision.entry.sizeBytes);
      if (decision.evicted) {
        evictedCount++;
        evictedBytes = _saturatingAdd(evictedBytes, decision.entry.sizeBytes);
      } else {
        retainedCount++;
        retainedBytes = _saturatingAdd(retainedBytes, decision.entry.sizeBytes);
      }
    }
    return CacheCategoryStats(
      category: category,
      scannedCount: scannedCount,
      scannedBytes: scannedBytes,
      retainedCount: retainedCount,
      retainedBytes: retainedBytes,
      evictedCount: evictedCount,
      evictedBytes: evictedBytes,
    );
  }

  final CacheCategory category;
  final int scannedCount;
  final int scannedBytes;
  final int retainedCount;
  final int retainedBytes;
  final int evictedCount;
  final int evictedBytes;

  Map<String, Object?> toJson() => {
    'category': category.name,
    'evictedBytes': evictedBytes,
    'evictedCount': evictedCount,
    'retainedBytes': retainedBytes,
    'retainedCount': retainedCount,
    'scannedBytes': scannedBytes,
    'scannedCount': scannedCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is CacheCategoryStats && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable dry-run eviction plan with retained / evicted lists and totals.
final class CacheEvictionPlan {
  CacheEvictionPlan({
    required this.policy,
    required this.nowEpochMs,
    required List<String> activeProjectIds,
    required List<String> lockedAssetIds,
    required List<CacheEvictionDecision> decisions,
    required this.scannedBytes,
    required this.reclaimedBytes,
    required this.retainedBytes,
    required this.quotaSatisfied,
    required this.quotaExceededByProtected,
    List<CacheCategoryStats>? categoryStats,
  }) : activeProjectIds = List.unmodifiable(
         _sortedUnique(activeProjectIds, field: 'activeProjectIds'),
       ),
       lockedAssetIds = List.unmodifiable(
         _sortedUnique(lockedAssetIds, field: 'lockedAssetIds'),
       ),
       decisions = _sortedDecisionsByEntryId(decisions),
       categoryStats = List.unmodifiable(
         categoryStats ??
             [
               for (final category in _sortedCategories(CacheCategory.values))
                 CacheCategoryStats.of(category, decisions),
             ],
       ) {
    _validateNonNegativeInt(nowEpochMs, field: 'nowEpochMs');
    _validateNonNegativeInt(scannedBytes, field: 'scannedBytes');
    _validateNonNegativeInt(reclaimedBytes, field: 'reclaimedBytes');
    _validateNonNegativeInt(retainedBytes, field: 'retainedBytes');
    _validateResourceLimit(
      this.decisions.length,
      _maxEntries,
      field: 'decisions',
    );
    final seen = <String>{};
    for (final decision in this.decisions) {
      if (!seen.add(decision.entry.entryId)) {
        throw ProxyCacheException(
          ProxyCacheCodes.duplicateId,
          path: 'decisions',
          message: 'duplicate entryId "${decision.entry.entryId}"',
        );
      }
    }
    final expectedStats = [
      for (final category in _sortedCategories(CacheCategory.values))
        CacheCategoryStats.of(category, this.decisions),
    ];
    if (this.categoryStats.length != expectedStats.length) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'categoryStats',
        message: 'categoryStats must include every CacheCategory',
      );
    }
    for (var i = 0; i < expectedStats.length; i++) {
      if (this.categoryStats[i].canonicalHash !=
          expectedStats[i].canonicalHash) {
        throw const ProxyCacheException(
          ProxyCacheCodes.invalidStructure,
          path: 'categoryStats',
          message: 'categoryStats do not match decisions',
        );
      }
    }
  }

  factory CacheEvictionPlan.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: cacheEvictionPlanSchemaVersion,
    );
    if (schema != cacheEvictionPlanSchemaVersion) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    final statsJson = map['categoryStats'];
    return CacheEvictionPlan(
      policy: CachePolicy.fromJson(_requireMap(map['policy'], 'policy')),
      nowEpochMs: _asInt(map['nowEpochMs'], field: 'nowEpochMs'),
      activeProjectIds: _asStringList(
        map['activeProjectIds'],
        'activeProjectIds',
      ),
      lockedAssetIds: _asStringList(map['lockedAssetIds'], 'lockedAssetIds'),
      decisions: [
        for (final item in _asMapList(map['decisions'], 'decisions'))
          CacheEvictionDecision.fromJson(item),
      ],
      scannedBytes: _asInt(map['scannedBytes'], field: 'scannedBytes'),
      reclaimedBytes: _asInt(map['reclaimedBytes'], field: 'reclaimedBytes'),
      retainedBytes: _asInt(map['retainedBytes'], field: 'retainedBytes'),
      quotaSatisfied: _asBool(map['quotaSatisfied'], field: 'quotaSatisfied'),
      quotaExceededByProtected: _asBool(
        map['quotaExceededByProtected'],
        field: 'quotaExceededByProtected',
      ),
      categoryStats: statsJson == null
          ? null
          : [
              for (final item in _asMapList(statsJson, 'categoryStats'))
                CacheCategoryStats.fromJson(item),
            ],
    );
  }

  final CachePolicy policy;
  final int nowEpochMs;
  final List<String> activeProjectIds;
  final List<String> lockedAssetIds;
  final List<CacheEvictionDecision> decisions;
  final int scannedBytes;
  final int reclaimedBytes;
  final int retainedBytes;
  final bool quotaSatisfied;
  final bool quotaExceededByProtected;
  final List<CacheCategoryStats> categoryStats;

  List<CacheEvictionDecision> get evicted => List.unmodifiable([
    for (final decision in decisions)
      if (decision.evicted) decision,
  ]);

  List<CacheEvictionDecision> get retained => List.unmodifiable([
    for (final decision in decisions)
      if (!decision.evicted) decision,
  ]);

  Map<String, Object?> toJson() => {
    'activeProjectIds': activeProjectIds,
    'categoryStats': [for (final stats in categoryStats) stats.toJson()],
    'decisions': [for (final decision in decisions) decision.toJson()],
    'lockedAssetIds': lockedAssetIds,
    'nowEpochMs': nowEpochMs,
    'policy': policy.toJson(),
    'quotaExceededByProtected': quotaExceededByProtected,
    'quotaSatisfied': quotaSatisfied,
    'reclaimedBytes': reclaimedBytes,
    'retainedBytes': retainedBytes,
    'scannedBytes': scannedBytes,
    'schemaVersion': cacheEvictionPlanSchemaVersion,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is CacheEvictionPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<CacheEvictionDecision> _sortedDecisionsByEntryId(
  List<CacheEvictionDecision> decisions,
) {
  final copy = List<CacheEvictionDecision>.of(decisions);
  copy.sort((a, b) => a.entry.entryId.compareTo(b.entry.entryId));
  return List.unmodifiable(copy);
}

/// Deterministic cache eviction planner (safe dry-run, never mutates entries).
final class CacheLifecycleManager {
  const CacheLifecycleManager();

  /// Build a dry-run [CacheEvictionPlan] for [entries] at [nowEpochMs].
  ///
  /// Protected entries (`pinned`, [activeProjectIds], [lockedAssetIds], or a
  /// policy-protected category) are never evicted. Remaining entries are
  /// evicted in this order: non-protected orphans (when enabled), TTL expiry
  /// against [nowEpochMs], then LRU until the quota is satisfied.
  CacheEvictionPlan plan({
    required CachePolicy policy,
    required List<CacheEntry> entries,
    required int nowEpochMs,
    Iterable<String> activeProjectIds = const [],
    Iterable<String> lockedAssetIds = const [],
  }) {
    _validateNonNegativeInt(nowEpochMs, field: 'nowEpochMs');
    _validateResourceLimit(entries.length, _maxEntries, field: 'entries');
    final active = _sortedUnique(activeProjectIds, field: 'activeProjectIds');
    final locked = _sortedUnique(lockedAssetIds, field: 'lockedAssetIds');
    final activeSet = active.toSet();
    final lockedSet = locked.toSet();

    final seen = <String>{};
    for (final entry in entries) {
      if (!seen.add(entry.entryId)) {
        throw ProxyCacheException(
          ProxyCacheCodes.duplicateId,
          path: 'entries',
          message: 'duplicate entryId "${entry.entryId}"',
        );
      }
    }

    final protection = <String, List<String>>{};
    for (final entry in entries) {
      protection[entry.entryId] = _protectionReasons(
        entry,
        policy: policy,
        activeProjectIds: activeSet,
        lockedAssetIds: lockedSet,
      );
    }

    final evictedIds = <String, CacheEvictionReason>{};

    int remainingBytes() {
      var total = 0;
      for (final entry in entries) {
        if (!evictedIds.containsKey(entry.entryId)) {
          total = _saturatingAdd(total, entry.sizeBytes);
        }
      }
      return total;
    }

    bool isEvictable(CacheEntry entry) =>
        (protection[entry.entryId] ?? const <String>[]).isEmpty &&
        !evictedIds.containsKey(entry.entryId);

    if (policy.evictOrphansFirst) {
      final orphans = [
        for (final entry in entries)
          if (isEvictable(entry) && entry.category == CacheCategory.orphan)
            entry,
      ]..sort(_compareLru);
      for (final entry in orphans) {
        evictedIds[entry.entryId] = CacheEvictionReason.orphan;
      }
    }

    final ttlMs = policy.maxRetentionMs;
    final expired = [
      for (final entry in entries)
        if (isEvictable(entry) &&
            nowEpochMs >= entry.freshnessEpochMs &&
            (nowEpochMs - entry.freshnessEpochMs) > ttlMs)
          entry,
    ]..sort(_compareLru);
    for (final entry in expired) {
      evictedIds[entry.entryId] = CacheEvictionReason.ttlExpired;
    }

    if (remainingBytes() > policy.maxQuotaBytes) {
      final candidates = [
        for (final entry in entries)
          if (isEvictable(entry)) entry,
      ]..sort(_compareLru);
      var remaining = remainingBytes();
      for (final entry in candidates) {
        if (remaining <= policy.maxQuotaBytes) break;
        evictedIds[entry.entryId] = CacheEvictionReason.lruQuota;
        remaining = remaining - entry.sizeBytes;
        if (remaining < 0) remaining = 0;
      }
    }

    final decisions = <CacheEvictionDecision>[
      for (final entry in entries)
        CacheEvictionDecision(
          entry: entry,
          evicted: evictedIds.containsKey(entry.entryId),
          reason: evictedIds[entry.entryId],
          protectionReasons: protection[entry.entryId] ?? const [],
        ),
    ];

    var scanned = 0, reclaimed = 0, retained = 0, protectedBytes = 0;
    for (final decision in decisions) {
      scanned = _saturatingAdd(scanned, decision.entry.sizeBytes);
      if (decision.evicted) {
        reclaimed = _saturatingAdd(reclaimed, decision.entry.sizeBytes);
      } else {
        retained = _saturatingAdd(retained, decision.entry.sizeBytes);
        if (decision.isProtected) {
          protectedBytes = _saturatingAdd(
            protectedBytes,
            decision.entry.sizeBytes,
          );
        }
      }
    }

    final quotaExceededByProtected = protectedBytes > policy.maxQuotaBytes;
    final quotaSatisfied = retained <= policy.maxQuotaBytes;

    return CacheEvictionPlan(
      policy: policy,
      nowEpochMs: nowEpochMs,
      activeProjectIds: active,
      lockedAssetIds: locked,
      decisions: decisions,
      scannedBytes: scanned,
      reclaimedBytes: reclaimed,
      retainedBytes: retained,
      quotaSatisfied: quotaSatisfied,
      quotaExceededByProtected: quotaExceededByProtected,
    );
  }
}

List<String> _protectionReasons(
  CacheEntry entry, {
  required CachePolicy policy,
  required Set<String> activeProjectIds,
  required Set<String> lockedAssetIds,
}) {
  final reasons = <String>[];
  if (entry.pinned) reasons.add(ProxyCacheCodes.protectedPinned);
  if (entry.projectId != null && activeProjectIds.contains(entry.projectId)) {
    reasons.add(ProxyCacheCodes.protectedActiveProject);
  }
  if (entry.assetId != null && lockedAssetIds.contains(entry.assetId)) {
    reasons.add(ProxyCacheCodes.protectedLockedAsset);
  }
  if (policy.isCategoryProtected(entry.category)) {
    reasons.add(ProxyCacheCodes.protectedCategory);
  }
  reasons.sort();
  return List.unmodifiable(reasons);
}

int _compareLru(CacheEntry a, CacheEntry b) {
  final byAccess = a.lastAccessedEpochMs.compareTo(b.lastAccessedEpochMs);
  if (byAccess != 0) return byAccess;
  return a.entryId.compareTo(b.entryId);
}
