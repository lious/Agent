part of 'proxy_cache.dart';

/// Planner action assigned to one source asset.
enum ProxyPlanAction { skipNotNeeded, reuseValid, generateNew, rebuildStale }

/// Immutable description of a source media item in the transcode planner.
final class ProxySourceAsset {
  ProxySourceAsset({
    required this.assetId,
    required this.width,
    required this.height,
    required this.codec,
    required this.durationMs,
    required String sourceContentHash,
    this.logicalPath,
    this.frameRate,
    this.bitrateKbps = 0,
    this.bitDepth = 8,
  }) : sourceContentHash = normalizeProxyContentHash(
         sourceContentHash,
         field: 'sourceContentHash',
       ) {
    _validateId(assetId, field: 'assetId');
    _validateNonNegativeInt(width, field: 'width');
    _validateNonNegativeInt(height, field: 'height');
    _validateNonNegativeInt(durationMs, field: 'durationMs');
    _validateNonNegativeInt(bitrateKbps, field: 'bitrateKbps');
    _validatePositiveInt(bitDepth, field: 'bitDepth');
    _validateText(codec, field: 'codec');
    if (codec.trim().isEmpty) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'codec',
        message: 'codec must not be empty',
      );
    }
    if (logicalPath != null) {
      _validateText(
        logicalPath!,
        field: 'logicalPath',
        maxChars: _maxPathChars,
      );
    }
    if (frameRate != null) {
      _validatePositiveDouble(frameRate!, field: 'frameRate');
    }
  }

  factory ProxySourceAsset.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ProxySourceAsset(
      assetId: _asString(map['assetId'], field: 'assetId'),
      width: _asInt(map['width'], field: 'width'),
      height: _asInt(map['height'], field: 'height'),
      codec: _asString(map['codec'], field: 'codec'),
      durationMs: _asInt(map['durationMs'], field: 'durationMs'),
      sourceContentHash: _asString(
        map['sourceContentHash'],
        field: 'sourceContentHash',
      ),
      logicalPath: _emptyToNull(_asStringOrNull(map['logicalPath'])),
      frameRate: _asDoubleOrNull(map['frameRate'], field: 'frameRate'),
      bitrateKbps: _asInt(
        map['bitrateKbps'],
        defaultValue: 0,
        field: 'bitrateKbps',
      ),
      bitDepth: _asInt(map['bitDepth'], defaultValue: 8, field: 'bitDepth'),
    );
  }

  final String assetId;
  final String? logicalPath;
  final int width;
  final int height;
  final double? frameRate;
  final int bitrateKbps;
  final String codec;
  final int bitDepth;
  final int durationMs;
  final String sourceContentHash;

  int get pixelCount => _safePixelCount(width, height);

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'bitDepth': bitDepth,
    'bitrateKbps': bitrateKbps,
    'codec': codec,
    'durationMs': durationMs,
    'frameRate': frameRate == null ? null : _jsonNumber(frameRate!),
    'height': height,
    'logicalPath': logicalPath,
    'sourceContentHash': sourceContentHash,
    'width': width,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxySourceAsset && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Already-generated proxy artifact recorded against a source asset.
final class ExistingProxyArtifact {
  ExistingProxyArtifact({
    required this.assetId,
    required this.policyId,
    required String sourceContentHash,
    required this.path,
    required this.sizeBytes,
    required this.isValid,
    this.artifactId,
  }) : sourceContentHash = normalizeProxyContentHash(
         sourceContentHash,
         field: 'sourceContentHash',
       ) {
    _validateId(assetId, field: 'assetId');
    _validateId(policyId, field: 'policyId');
    _validatePath(path, field: 'path');
    _validateNonNegativeInt(sizeBytes, field: 'sizeBytes');
    if (artifactId != null) {
      _validateId(artifactId!, field: 'artifactId');
    }
  }

  factory ExistingProxyArtifact.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ExistingProxyArtifact(
      assetId: _asString(map['assetId'], field: 'assetId'),
      policyId: _asString(map['policyId'], field: 'policyId'),
      sourceContentHash: _asString(
        map['sourceContentHash'],
        field: 'sourceContentHash',
      ),
      path: _asString(map['path'], field: 'path'),
      sizeBytes: _asInt(map['sizeBytes'], field: 'sizeBytes'),
      isValid: _asBool(map['isValid'], field: 'isValid'),
      artifactId: _emptyToNull(_asStringOrNull(map['artifactId'])),
    );
  }

  final String? artifactId;
  final String assetId;
  final String policyId;
  final String sourceContentHash;
  final String path;
  final int sizeBytes;
  final bool isValid;

  Map<String, Object?> toJson() => {
    'artifactId': artifactId,
    'assetId': assetId,
    'isValid': isValid,
    'path': path,
    'policyId': policyId,
    'sizeBytes': sizeBytes,
    'sourceContentHash': sourceContentHash,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ExistingProxyArtifact && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One transcode work item (`generateNew` or `rebuildStale`).
final class ProxyTranscodeJob {
  ProxyTranscodeJob({
    required this.assetId,
    required this.action,
    required this.priority,
    required this.policyId,
    required this.source,
    required this.target,
    required this.estimatedOutputBytes,
    required this.reclaimableBytes,
    List<String> reasons = const [],
    this.existing,
  }) : reasons = List.unmodifiable(reasons) {
    _validateId(assetId, field: 'assetId');
    if (assetId != source.assetId) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'assetId',
        message: 'job assetId must match source.assetId',
      );
    }
    if (action != ProxyPlanAction.generateNew &&
        action != ProxyPlanAction.rebuildStale) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'action',
        message: 'jobs must be generateNew or rebuildStale, got ${action.name}',
      );
    }
    _validateNonNegativeInt(priority, field: 'priority');
    _validateId(policyId, field: 'policyId');
    _validateNonNegativeInt(
      estimatedOutputBytes,
      field: 'estimatedOutputBytes',
    );
    _validateNonNegativeInt(reclaimableBytes, field: 'reclaimableBytes');
    _validateResourceLimit(this.reasons.length, _maxReasons, field: 'reasons');
    for (final reason in this.reasons) {
      _validateText(reason, field: 'reasons');
    }
    if (existing != null && existing!.assetId != assetId) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'existing',
        message: 'existing artifact assetId must match the job',
      );
    }
  }

  factory ProxyTranscodeJob.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final existingJson = map['existing'];
    return ProxyTranscodeJob(
      assetId: _asString(map['assetId'], field: 'assetId'),
      action: _parseEnum(
        map['action'],
        values: ProxyPlanAction.values,
        field: 'action',
      ),
      priority: _asInt(map['priority'], field: 'priority'),
      policyId: _asString(map['policyId'], field: 'policyId'),
      source: ProxySourceAsset.fromJson(_requireMap(map['source'], 'source')),
      target: ProxyTargetDimensions(
        width: _asInt(
          _requireMap(map['target'], 'target')['width'],
          field: 'target.width',
        ),
        height: _asInt(
          _requireMap(map['target'], 'target')['height'],
          field: 'target.height',
        ),
        frameRate: _asDoubleOrNull(
          _requireMap(map['target'], 'target')['frameRate'],
          field: 'target.frameRate',
        ),
        videoBitrateKbps: _asInt(
          _requireMap(map['target'], 'target')['videoBitrateKbps'],
          field: 'target.videoBitrateKbps',
        ),
        audioBitrateKbps: _asInt(
          _requireMap(map['target'], 'target')['audioBitrateKbps'],
          field: 'target.audioBitrateKbps',
        ),
        estimatedOutputBytes: _asInt(
          _requireMap(map['target'], 'target')['estimatedOutputBytes'],
          field: 'target.estimatedOutputBytes',
        ),
      ),
      estimatedOutputBytes: _asInt(
        map['estimatedOutputBytes'],
        field: 'estimatedOutputBytes',
      ),
      reclaimableBytes: _asInt(
        map['reclaimableBytes'],
        defaultValue: 0,
        field: 'reclaimableBytes',
      ),
      reasons: _asStringList(map['reasons'], 'reasons'),
      existing: existingJson == null
          ? null
          : ExistingProxyArtifact.fromJson(
              _requireMap(existingJson, 'existing'),
            ),
    );
  }

  final String assetId;
  final ProxyPlanAction action;
  final int priority;
  final String policyId;
  final ProxySourceAsset source;
  final ProxyTargetDimensions target;
  final int estimatedOutputBytes;
  final int reclaimableBytes;
  final List<String> reasons;
  final ExistingProxyArtifact? existing;

  Map<String, Object?> toJson() => {
    'action': action.name,
    'assetId': assetId,
    'estimatedOutputBytes': estimatedOutputBytes,
    'existing': existing?.toJson(),
    'policyId': policyId,
    'priority': priority,
    'reasons': reasons,
    'reclaimableBytes': reclaimableBytes,
    'source': source.toJson(),
    'target': target.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTranscodeJob && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Per-asset planner decision, including skip and reuse outcomes.
final class ProxyPlanDecision {
  ProxyPlanDecision({
    required this.assetId,
    required this.action,
    required this.source,
    required this.triggered,
    List<String> reasons = const [],
    this.target,
    this.reused,
    this.reclaimableBytes = 0,
  }) : reasons = List.unmodifiable(reasons) {
    _validateId(assetId, field: 'assetId');
    if (assetId != source.assetId) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'assetId',
        message: 'decision assetId must match source.assetId',
      );
    }
    _validateNonNegativeInt(reclaimableBytes, field: 'reclaimableBytes');
    _validateResourceLimit(this.reasons.length, _maxReasons, field: 'reasons');
    for (final reason in this.reasons) {
      _validateText(reason, field: 'reasons');
    }
  }

  factory ProxyPlanDecision.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final targetJson = map['target'];
    final reusedJson = map['reused'];
    return ProxyPlanDecision(
      assetId: _asString(map['assetId'], field: 'assetId'),
      action: _parseEnum(
        map['action'],
        values: ProxyPlanAction.values,
        field: 'action',
      ),
      source: ProxySourceAsset.fromJson(_requireMap(map['source'], 'source')),
      triggered: _asBool(map['triggered'], field: 'triggered'),
      reasons: _asStringList(map['reasons'], 'reasons'),
      target: targetJson == null
          ? null
          : ProxyTargetDimensions(
              width: _asInt(
                _requireMap(targetJson, 'target')['width'],
                field: 'target.width',
              ),
              height: _asInt(
                _requireMap(targetJson, 'target')['height'],
                field: 'target.height',
              ),
              frameRate: _asDoubleOrNull(
                _requireMap(targetJson, 'target')['frameRate'],
                field: 'target.frameRate',
              ),
              videoBitrateKbps: _asInt(
                _requireMap(targetJson, 'target')['videoBitrateKbps'],
                field: 'target.videoBitrateKbps',
              ),
              audioBitrateKbps: _asInt(
                _requireMap(targetJson, 'target')['audioBitrateKbps'],
                field: 'target.audioBitrateKbps',
              ),
              estimatedOutputBytes: _asInt(
                _requireMap(targetJson, 'target')['estimatedOutputBytes'],
                field: 'target.estimatedOutputBytes',
              ),
            ),
      reused: reusedJson == null
          ? null
          : ExistingProxyArtifact.fromJson(_requireMap(reusedJson, 'reused')),
      reclaimableBytes: _asInt(
        map['reclaimableBytes'],
        defaultValue: 0,
        field: 'reclaimableBytes',
      ),
    );
  }

  final String assetId;
  final ProxyPlanAction action;
  final ProxySourceAsset source;
  final bool triggered;
  final List<String> reasons;
  final ProxyTargetDimensions? target;
  final ExistingProxyArtifact? reused;
  final int reclaimableBytes;

  Map<String, Object?> toJson() => {
    'action': action.name,
    'assetId': assetId,
    'reclaimableBytes': reclaimableBytes,
    'reasons': reasons,
    'reused': reused?.toJson(),
    'source': source.toJson(),
    'target': target?.toJson(),
    'triggered': triggered,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyPlanDecision && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Aggregate counts and disk deltas for a [ProxyTranscodePlan].
final class ProxyTranscodePlanSummary {
  ProxyTranscodePlanSummary({
    required this.assetCount,
    required this.skipNotNeededCount,
    required this.reuseValidCount,
    required this.generateNewCount,
    required this.rebuildStaleCount,
    required this.estimatedAddedBytes,
    required this.estimatedReclaimedBytes,
    required this.estimatedNetDeltaBytes,
  }) {
    _validateNonNegativeInt(assetCount, field: 'assetCount');
    _validateNonNegativeInt(skipNotNeededCount, field: 'skipNotNeededCount');
    _validateNonNegativeInt(reuseValidCount, field: 'reuseValidCount');
    _validateNonNegativeInt(generateNewCount, field: 'generateNewCount');
    _validateNonNegativeInt(rebuildStaleCount, field: 'rebuildStaleCount');
    _validateNonNegativeInt(estimatedAddedBytes, field: 'estimatedAddedBytes');
    _validateNonNegativeInt(
      estimatedReclaimedBytes,
      field: 'estimatedReclaimedBytes',
    );
    if (skipNotNeededCount +
            reuseValidCount +
            generateNewCount +
            rebuildStaleCount !=
        assetCount) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'assetCount',
        message: 'summary counts must add up to assetCount',
      );
    }
  }

  factory ProxyTranscodePlanSummary.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ProxyTranscodePlanSummary(
      assetCount: _asInt(map['assetCount'], field: 'assetCount'),
      skipNotNeededCount: _asInt(
        map['skipNotNeededCount'],
        field: 'skipNotNeededCount',
      ),
      reuseValidCount: _asInt(map['reuseValidCount'], field: 'reuseValidCount'),
      generateNewCount: _asInt(
        map['generateNewCount'],
        field: 'generateNewCount',
      ),
      rebuildStaleCount: _asInt(
        map['rebuildStaleCount'],
        field: 'rebuildStaleCount',
      ),
      estimatedAddedBytes: _asInt(
        map['estimatedAddedBytes'],
        field: 'estimatedAddedBytes',
      ),
      estimatedReclaimedBytes: _asInt(
        map['estimatedReclaimedBytes'],
        field: 'estimatedReclaimedBytes',
      ),
      estimatedNetDeltaBytes: _asInt(
        map['estimatedNetDeltaBytes'],
        field: 'estimatedNetDeltaBytes',
      ),
    );
  }

  factory ProxyTranscodePlanSummary.of({
    required List<ProxyPlanDecision> decisions,
    required int estimatedAddedBytes,
    required int estimatedReclaimedBytes,
    required int estimatedNetDeltaBytes,
  }) {
    var skip = 0, reuse = 0, generate = 0, rebuild = 0;
    for (final decision in decisions) {
      switch (decision.action) {
        case ProxyPlanAction.skipNotNeeded:
          skip++;
        case ProxyPlanAction.reuseValid:
          reuse++;
        case ProxyPlanAction.generateNew:
          generate++;
        case ProxyPlanAction.rebuildStale:
          rebuild++;
      }
    }
    return ProxyTranscodePlanSummary(
      assetCount: decisions.length,
      skipNotNeededCount: skip,
      reuseValidCount: reuse,
      generateNewCount: generate,
      rebuildStaleCount: rebuild,
      estimatedAddedBytes: estimatedAddedBytes,
      estimatedReclaimedBytes: estimatedReclaimedBytes,
      estimatedNetDeltaBytes: estimatedNetDeltaBytes,
    );
  }

  final int assetCount;
  final int skipNotNeededCount;
  final int reuseValidCount;
  final int generateNewCount;
  final int rebuildStaleCount;
  final int estimatedAddedBytes;
  final int estimatedReclaimedBytes;
  final int estimatedNetDeltaBytes;

  Map<String, Object?> toJson() => {
    'assetCount': assetCount,
    'estimatedAddedBytes': estimatedAddedBytes,
    'estimatedNetDeltaBytes': estimatedNetDeltaBytes,
    'estimatedReclaimedBytes': estimatedReclaimedBytes,
    'generateNewCount': generateNewCount,
    'rebuildStaleCount': rebuildStaleCount,
    'reuseValidCount': reuseValidCount,
    'skipNotNeededCount': skipNotNeededCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTranscodePlanSummary &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable, deterministically ordered proxy transcode plan.
final class ProxyTranscodePlan {
  ProxyTranscodePlan({
    required this.policyId,
    required List<ProxyPlanDecision> decisions,
    required List<ProxyTranscodeJob> jobs,
    required this.estimatedAddedBytes,
    required this.estimatedReclaimedBytes,
    required this.estimatedNetDeltaBytes,
    ProxyTranscodePlanSummary? summary,
  }) : decisions = _sortedDecisions(decisions),
       jobs = _sortedJobs(jobs),
       summary =
           summary ??
           ProxyTranscodePlanSummary.of(
             decisions: decisions,
             estimatedAddedBytes: estimatedAddedBytes,
             estimatedReclaimedBytes: estimatedReclaimedBytes,
             estimatedNetDeltaBytes: estimatedNetDeltaBytes,
           ) {
    _validateId(policyId, field: 'policyId');
    _validateNonNegativeInt(estimatedAddedBytes, field: 'estimatedAddedBytes');
    _validateNonNegativeInt(
      estimatedReclaimedBytes,
      field: 'estimatedReclaimedBytes',
    );
    _validateResourceLimit(
      this.decisions.length,
      _maxEntries,
      field: 'decisions',
    );
    _validateResourceLimit(this.jobs.length, _maxEntries, field: 'jobs');
    final seen = <String>{};
    for (final decision in this.decisions) {
      if (!seen.add(decision.assetId)) {
        throw ProxyCacheException(
          ProxyCacheCodes.duplicateId,
          path: 'decisions',
          message: 'duplicate assetId "${decision.assetId}"',
        );
      }
    }
    for (final job in this.jobs) {
      if (job.policyId != policyId) {
        throw ProxyCacheException(
          ProxyCacheCodes.invalidStructure,
          path: 'jobs',
          message: 'job policyId must match the plan',
        );
      }
    }
    final expected = ProxyTranscodePlanSummary.of(
      decisions: this.decisions,
      estimatedAddedBytes: estimatedAddedBytes,
      estimatedReclaimedBytes: estimatedReclaimedBytes,
      estimatedNetDeltaBytes: estimatedNetDeltaBytes,
    );
    if (this.summary.canonicalHash != expected.canonicalHash) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'summary',
        message: 'summary does not match decisions and disk totals',
      );
    }
    final jobAssetIds = [for (final job in this.jobs) job.assetId]..sort();
    final expectedJobIds = [
      for (final decision in this.decisions)
        if (decision.action == ProxyPlanAction.generateNew ||
            decision.action == ProxyPlanAction.rebuildStale)
          decision.assetId,
    ]..sort();
    if (!_stringListsEqual(jobAssetIds, expectedJobIds)) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'jobs',
        message: 'jobs must cover exactly the generateNew and rebuildStale decisions',
      );
    }
  }

  factory ProxyTranscodePlan.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: proxyTranscodePlanSchemaVersion,
    );
    if (schema != proxyTranscodePlanSchemaVersion) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    final summaryJson = map['summary'];
    return ProxyTranscodePlan(
      policyId: _asString(map['policyId'], field: 'policyId'),
      decisions: [
        for (final item in _asMapList(map['decisions'], 'decisions'))
          ProxyPlanDecision.fromJson(item),
      ],
      jobs: [
        for (final item in _asMapList(map['jobs'], 'jobs'))
          ProxyTranscodeJob.fromJson(item),
      ],
      estimatedAddedBytes: _asInt(
        map['estimatedAddedBytes'],
        field: 'estimatedAddedBytes',
      ),
      estimatedReclaimedBytes: _asInt(
        map['estimatedReclaimedBytes'],
        field: 'estimatedReclaimedBytes',
      ),
      estimatedNetDeltaBytes: _asInt(
        map['estimatedNetDeltaBytes'],
        field: 'estimatedNetDeltaBytes',
      ),
      summary: summaryJson == null
          ? null
          : ProxyTranscodePlanSummary.fromJson(
              _requireMap(summaryJson, 'summary'),
            ),
    );
  }

  final String policyId;
  final List<ProxyPlanDecision> decisions;
  final List<ProxyTranscodeJob> jobs;
  final int estimatedAddedBytes;
  final int estimatedReclaimedBytes;
  final int estimatedNetDeltaBytes;
  final ProxyTranscodePlanSummary summary;

  ProxyPlanDecision? decisionFor(String assetId) {
    for (final decision in decisions) {
      if (decision.assetId == assetId) return decision;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'decisions': [for (final decision in decisions) decision.toJson()],
    'estimatedAddedBytes': estimatedAddedBytes,
    'estimatedNetDeltaBytes': estimatedNetDeltaBytes,
    'estimatedReclaimedBytes': estimatedReclaimedBytes,
    'jobs': [for (final job in jobs) job.toJson()],
    'policyId': policyId,
    'schemaVersion': proxyTranscodePlanSchemaVersion,
    'summary': summary.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTranscodePlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Deterministic planner that classifies assets and builds a transcode queue.
final class ProxyTranscodePlanner {
  const ProxyTranscodePlanner();

  /// Scan [assets] and [existingProxies] against [policy] and emit a plan.
  ProxyTranscodePlan plan({
    required ProxyTranscodePolicy policy,
    required List<ProxySourceAsset> assets,
    List<ExistingProxyArtifact> existingProxies = const [],
  }) {
    _validateResourceLimit(assets.length, _maxEntries, field: 'assets');
    _validateResourceLimit(
      existingProxies.length,
      _maxEntries,
      field: 'existingProxies',
    );
    final seen = <String>{};
    for (final asset in assets) {
      if (!seen.add(asset.assetId)) {
        throw ProxyCacheException(
          ProxyCacheCodes.duplicateId,
          path: 'assets',
          message: 'duplicate assetId "${asset.assetId}"',
        );
      }
    }

    final byAsset = <String, List<ExistingProxyArtifact>>{};
    for (final artifact in existingProxies) {
      byAsset.putIfAbsent(artifact.assetId, () => []).add(artifact);
    }
    for (final list in byAsset.values) {
      list.sort((a, b) {
        final byPath = a.path.compareTo(b.path);
        if (byPath != 0) return byPath;
        final byHash = a.sourceContentHash.compareTo(b.sourceContentHash);
        if (byHash != 0) return byHash;
        return a.sizeBytes.compareTo(b.sizeBytes);
      });
    }

    final decisions = <ProxyPlanDecision>[];
    final jobs = <ProxyTranscodeJob>[];
    var added = 0;
    var reclaimed = 0;

    for (final asset in assets) {
      final existing =
          byAsset[asset.assetId] ?? const <ExistingProxyArtifact>[];
      final reasons = policy.triggerReasons(asset);
      final triggered = reasons.isNotEmpty;
      if (!triggered) {
        decisions.add(
          ProxyPlanDecision(
            assetId: asset.assetId,
            action: ProxyPlanAction.skipNotNeeded,
            source: asset,
            triggered: false,
          ),
        );
        continue;
      }

      final reusable = _firstReusable(existing, policy: policy, asset: asset);
      if (reusable != null) {
        decisions.add(
          ProxyPlanDecision(
            assetId: asset.assetId,
            action: ProxyPlanAction.reuseValid,
            source: asset,
            triggered: true,
            reasons: reasons,
            target: policy.resolveTarget(asset),
            reused: reusable,
          ),
        );
        continue;
      }

      final staleReasons = [
        ...reasons,
        ..._rebuildReasons(existing, policy, asset),
      ];
      final reclaimable = _sumSizes(existing);
      final target = policy.resolveTarget(asset);
      final action = existing.isEmpty
          ? ProxyPlanAction.generateNew
          : ProxyPlanAction.rebuildStale;
      final uniqueReasons = _sortedUnique(staleReasons, field: 'reasons');
      decisions.add(
        ProxyPlanDecision(
          assetId: asset.assetId,
          action: action,
          source: asset,
          triggered: true,
          reasons: uniqueReasons,
          target: target,
          reclaimableBytes: action == ProxyPlanAction.rebuildStale
              ? reclaimable
              : 0,
        ),
      );
      final job = ProxyTranscodeJob(
        assetId: asset.assetId,
        action: action,
        priority: _jobPriority(action, asset),
        policyId: policy.id,
        source: asset,
        target: target,
        estimatedOutputBytes: target.estimatedOutputBytes,
        reclaimableBytes: action == ProxyPlanAction.rebuildStale
            ? reclaimable
            : 0,
        reasons: uniqueReasons,
        existing: existing.isEmpty ? null : existing.first,
      );
      jobs.add(job);
      added = _saturatingAdd(added, target.estimatedOutputBytes);
      if (action == ProxyPlanAction.rebuildStale) {
        reclaimed = _saturatingAdd(reclaimed, reclaimable);
      }
    }

    final net = added - reclaimed;
    return ProxyTranscodePlan(
      policyId: policy.id,
      decisions: decisions,
      jobs: jobs,
      estimatedAddedBytes: added,
      estimatedReclaimedBytes: reclaimed,
      estimatedNetDeltaBytes: net,
    );
  }
}

ExistingProxyArtifact? _firstReusable(
  List<ExistingProxyArtifact> existing, {
  required ProxyTranscodePolicy policy,
  required ProxySourceAsset asset,
}) {
  for (final artifact in existing) {
    if (artifact.policyId == policy.id &&
        artifact.sourceContentHash == asset.sourceContentHash &&
        artifact.isValid) {
      return artifact;
    }
  }
  return null;
}

List<String> _rebuildReasons(
  List<ExistingProxyArtifact> existing,
  ProxyTranscodePolicy policy,
  ProxySourceAsset asset,
) {
  if (existing.isEmpty) return const [];
  final reasons = <String>{};
  for (final artifact in existing) {
    if (!artifact.isValid) {
      reasons.add(ProxyCacheCodes.rebuildInvalid);
    }
    if (artifact.policyId != policy.id) {
      reasons.add(ProxyCacheCodes.rebuildPolicyMismatch);
    }
    if (artifact.sourceContentHash != asset.sourceContentHash) {
      reasons.add(ProxyCacheCodes.rebuildHashMismatch);
    }
  }
  final list = reasons.toList()..sort();
  return list;
}

int _sumSizes(List<ExistingProxyArtifact> existing) {
  var total = 0;
  for (final artifact in existing) {
    total = _saturatingAdd(total, artifact.sizeBytes);
  }
  return total;
}

/// Action rank only. [_sortedJobs] then breaks ties by source pixel count
/// (descending) and `assetId` (ascending). Rebuild always outranks generate.
int _jobPriority(ProxyPlanAction action, ProxySourceAsset asset) {
  return switch (action) {
    ProxyPlanAction.rebuildStale => 200,
    ProxyPlanAction.generateNew => 100,
    ProxyPlanAction.reuseValid || ProxyPlanAction.skipNotNeeded => 0,
  };
}

List<ProxyPlanDecision> _sortedDecisions(List<ProxyPlanDecision> decisions) {
  final copy = List<ProxyPlanDecision>.of(decisions);
  copy.sort((a, b) => a.assetId.compareTo(b.assetId));
  return List.unmodifiable(copy);
}

List<ProxyTranscodeJob> _sortedJobs(List<ProxyTranscodeJob> jobs) {
  final copy = List<ProxyTranscodeJob>.of(jobs);
  copy.sort((a, b) {
    final byPriority = b.priority.compareTo(a.priority);
    if (byPriority != 0) return byPriority;
    final byPixels = b.source.pixelCount.compareTo(a.source.pixelCount);
    if (byPixels != 0) return byPixels;
    return a.assetId.compareTo(b.assetId);
  });
  return List.unmodifiable(copy);
}

bool _stringListsEqual(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
