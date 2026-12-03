part of 'asset_catalog.dart';

/// A media asset referenced by a project, identified by [assetId].
final class ProjectMediaDependency {
  ProjectMediaDependency({
    required this.assetId,
    required String logicalPath,
    String? contentHash,
    required this.mediaType,
    this.durationMs,
    this.widthPx,
    this.heightPx,
    this.onlineState = MediaOnlineState.online,
  }) : logicalPath = logicalPath.trim(),
       contentHash = normalizeMediaContentHash(
         contentHash,
         field: 'contentHash',
       ) {
    _validateId(assetId, field: 'assetId');
    _validatePath(this.logicalPath, field: 'logicalPath');
    if (durationMs != null) {
      _validateNonNegativeInt(durationMs!, field: 'durationMs');
    }
    if (widthPx != null) {
      _validateNonNegativeInt(widthPx!, field: 'widthPx');
    }
    if (heightPx != null) {
      _validateNonNegativeInt(heightPx!, field: 'heightPx');
    }
  }

  factory ProjectMediaDependency.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ProjectMediaDependency(
      assetId: _asString(map['assetId'], field: 'assetId'),
      logicalPath: _asString(map['logicalPath'], field: 'logicalPath'),
      contentHash: _emptyToNull(_asStringOrNull(map['contentHash'])),
      mediaType: _parseEnum(
        map['mediaType'],
        values: MediaType.values,
        field: 'mediaType',
      ),
      durationMs: _asIntOrNull(map['durationMs'], field: 'durationMs'),
      widthPx: _asIntOrNull(map['widthPx'], field: 'widthPx'),
      heightPx: _asIntOrNull(map['heightPx'], field: 'heightPx'),
      onlineState: _parseEnum(
        map['onlineState'],
        values: MediaOnlineState.values,
        field: 'onlineState',
        defaultValue: MediaOnlineState.online,
      ),
    );
  }

  final String assetId;
  final String logicalPath;
  final String? contentHash;
  final MediaType mediaType;
  final int? durationMs;
  final int? widthPx;
  final int? heightPx;
  final MediaOnlineState onlineState;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'contentHash': contentHash,
    'durationMs': durationMs,
    'heightPx': heightPx,
    'logicalPath': logicalPath,
    'mediaType': mediaType.name,
    'onlineState': onlineState.name,
    'widthPx': widthPx,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProjectMediaDependency && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A local or cloud file that may be used to relink a dependency.
final class MediaRelinkCandidate {
  MediaRelinkCandidate({
    required String uri,
    this.source = MediaRelinkSource.local,
    String? contentHash,
    this.mediaType,
    this.durationMs,
    this.widthPx,
    this.heightPx,
    this.sizeBytes,
  }) : uri = uri.trim(),
       contentHash = normalizeMediaContentHash(
         contentHash,
         field: 'contentHash',
       ) {
    _validatePath(this.uri, field: 'uri');
    if (durationMs != null) {
      _validateNonNegativeInt(durationMs!, field: 'durationMs');
    }
    if (widthPx != null) {
      _validateNonNegativeInt(widthPx!, field: 'widthPx');
    }
    if (heightPx != null) {
      _validateNonNegativeInt(heightPx!, field: 'heightPx');
    }
    if (sizeBytes != null) {
      _validateNonNegativeInt(sizeBytes!, field: 'sizeBytes');
    }
  }

  factory MediaRelinkCandidate.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return MediaRelinkCandidate(
      uri: _asString(map['uri'], field: 'uri'),
      source: _parseEnum(
        map['source'],
        values: MediaRelinkSource.values,
        field: 'source',
        defaultValue: MediaRelinkSource.local,
      ),
      contentHash: _emptyToNull(_asStringOrNull(map['contentHash'])),
      mediaType: map['mediaType'] == null
          ? null
          : _parseEnum(
              map['mediaType'],
              values: MediaType.values,
              field: 'mediaType',
            ),
      durationMs: _asIntOrNull(map['durationMs'], field: 'durationMs'),
      widthPx: _asIntOrNull(map['widthPx'], field: 'widthPx'),
      heightPx: _asIntOrNull(map['heightPx'], field: 'heightPx'),
      sizeBytes: _asIntOrNull(map['sizeBytes'], field: 'sizeBytes'),
    );
  }

  final String uri;
  final MediaRelinkSource source;
  final String? contentHash;
  final MediaType? mediaType;
  final int? durationMs;
  final int? widthPx;
  final int? heightPx;
  final int? sizeBytes;

  Map<String, Object?> toJson() => {
    'contentHash': contentHash,
    'durationMs': durationMs,
    'heightPx': heightPx,
    'mediaType': mediaType?.name,
    'sizeBytes': sizeBytes,
    'source': source.name,
    'uri': uri,
    'widthPx': widthPx,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is MediaRelinkCandidate && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable conflict recorded while building a [RelinkPlan].
final class RelinkConflict {
  RelinkConflict({
    required this.code,
    required this.message,
    List<String> assetIds = const [],
    List<String> candidateUris = const [],
  }) : assetIds = List.unmodifiable(List<String>.of(assetIds)..sort()),
       candidateUris = List.unmodifiable(
         List<String>.of(candidateUris)..sort(),
       ) {
    _validateText(message, field: 'message', maxChars: _maxPathChars);
  }

  factory RelinkConflict.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return RelinkConflict(
      code: _asString(map['code'], field: 'code'),
      message: _asString(map['message'], field: 'message'),
      assetIds: _asStringList(map['assetIds'], 'assetIds'),
      candidateUris: _asStringList(map['candidateUris'], 'candidateUris'),
    );
  }

  final String code;
  final String message;
  final List<String> assetIds;
  final List<String> candidateUris;

  Map<String, Object?> toJson() => {
    'assetIds': assetIds,
    'candidateUris': candidateUris,
    'code': code,
    'message': message,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is RelinkConflict && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One dependency's classification inside a [RelinkPlan].
final class RelinkPlanEntry {
  RelinkPlanEntry({
    required this.dependency,
    required this.status,
    this.matchTier,
    this.matchedCandidate,
    List<MediaRelinkCandidate> candidates = const [],
    required this.confidence,
    required this.reason,
    List<String> conflictHints = const [],
  }) : candidates = List.unmodifiable(
         List<MediaRelinkCandidate>.of(candidates)
           ..sort((a, b) => a.uri.compareTo(b.uri)),
       ),
       conflictHints = List.unmodifiable(
         List<String>.of(conflictHints)..sort(),
       ) {
    if (!confidence.isFinite || confidence < 0 || confidence > 1) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidRange,
        path: 'confidence',
        message: 'confidence must be a finite number in 0..1, got $confidence',
      );
    }
    _validateText(reason, field: 'reason', maxChars: _maxPathChars);
    if (status == RelinkMatchStatus.matched) {
      if (matchedCandidate == null || matchTier == null) {
        throw AssetCatalogException(
          AssetCatalogCodes.invalidStructure,
          path: 'matchedCandidate',
          message: 'a matched entry requires a candidate and a match tier',
        );
      }
    }
    if (status == RelinkMatchStatus.ambiguous && this.candidates.length < 2) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'candidates',
        message: 'an ambiguous entry requires at least two candidates',
      );
    }
    if (status == RelinkMatchStatus.missing && this.candidates.isNotEmpty) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'candidates',
        message: 'a missing entry must not list candidates',
      );
    }
  }

  factory RelinkPlanEntry.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final matchedJson = map['matchedCandidate'];
    return RelinkPlanEntry(
      dependency: ProjectMediaDependency.fromJson(
        _requireMap(map['dependency'], 'dependency'),
      ),
      status: _parseEnum(
        map['status'],
        values: RelinkMatchStatus.values,
        field: 'status',
      ),
      matchTier: map['matchTier'] == null
          ? null
          : _parseEnum(
              map['matchTier'],
              values: RelinkMatchTier.values,
              field: 'matchTier',
            ),
      matchedCandidate: matchedJson == null
          ? null
          : MediaRelinkCandidate.fromJson(
              _requireMap(matchedJson, 'matchedCandidate'),
            ),
      candidates: [
        for (final item in _asMapList(map['candidates'], 'candidates'))
          MediaRelinkCandidate.fromJson(item),
      ],
      confidence: _asDouble(map['confidence'], field: 'confidence'),
      reason: _asString(map['reason'], field: 'reason'),
      conflictHints: _asStringList(map['conflictHints'], 'conflictHints'),
    );
  }

  final ProjectMediaDependency dependency;
  final RelinkMatchStatus status;
  final RelinkMatchTier? matchTier;
  final MediaRelinkCandidate? matchedCandidate;
  final List<MediaRelinkCandidate> candidates;
  final double confidence;
  final String reason;
  final List<String> conflictHints;

  String get assetId => dependency.assetId;

  RelinkPlanEntry withConflictHints(List<String> hints) => RelinkPlanEntry(
    dependency: dependency,
    status: status,
    matchTier: matchTier,
    matchedCandidate: matchedCandidate,
    candidates: candidates,
    confidence: confidence,
    reason: reason,
    conflictHints: hints,
  );

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'candidates': [for (final candidate in candidates) candidate.toJson()],
    'confidence': confidence,
    'conflictHints': conflictHints,
    'dependency': dependency.toJson(),
    'matchTier': matchTier?.name,
    'matchedCandidate': matchedCandidate?.toJson(),
    'reason': reason,
    'status': status.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is RelinkPlanEntry && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Aggregate counts for a [RelinkPlan], in a stable JSON shape.
final class RelinkPlanSummary {
  RelinkPlanSummary({
    required this.dependencyCount,
    required this.matchedCount,
    required this.ambiguousCount,
    required this.missingCount,
    required this.conflictCount,
  }) {
    _validateNonNegativeInt(dependencyCount, field: 'dependencyCount');
    _validateNonNegativeInt(matchedCount, field: 'matchedCount');
    _validateNonNegativeInt(ambiguousCount, field: 'ambiguousCount');
    _validateNonNegativeInt(missingCount, field: 'missingCount');
    _validateNonNegativeInt(conflictCount, field: 'conflictCount');
    if (matchedCount + ambiguousCount + missingCount != dependencyCount) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'dependencyCount',
        message: 'summary counts must add up to dependencyCount',
      );
    }
  }

  factory RelinkPlanSummary.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return RelinkPlanSummary(
      dependencyCount: _asInt(map['dependencyCount'], field: 'dependencyCount'),
      matchedCount: _asInt(map['matchedCount'], field: 'matchedCount'),
      ambiguousCount: _asInt(map['ambiguousCount'], field: 'ambiguousCount'),
      missingCount: _asInt(map['missingCount'], field: 'missingCount'),
      conflictCount: _asInt(map['conflictCount'], field: 'conflictCount'),
    );
  }

  factory RelinkPlanSummary.of({
    required List<RelinkPlanEntry> entries,
    required List<RelinkConflict> conflicts,
  }) {
    var matched = 0;
    var ambiguous = 0;
    var missing = 0;
    for (final entry in entries) {
      switch (entry.status) {
        case RelinkMatchStatus.matched:
          matched++;
        case RelinkMatchStatus.ambiguous:
          ambiguous++;
        case RelinkMatchStatus.missing:
          missing++;
      }
    }
    return RelinkPlanSummary(
      dependencyCount: entries.length,
      matchedCount: matched,
      ambiguousCount: ambiguous,
      missingCount: missing,
      conflictCount: conflicts.length,
    );
  }

  final int dependencyCount;
  final int matchedCount;
  final int ambiguousCount;
  final int missingCount;
  final int conflictCount;

  Map<String, Object?> toJson() => {
    'ambiguousCount': ambiguousCount,
    'conflictCount': conflictCount,
    'dependencyCount': dependencyCount,
    'matchedCount': matchedCount,
    'missingCount': missingCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is RelinkPlanSummary && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable, deterministically ordered media relink plan.
final class RelinkPlan {
  RelinkPlan({
    required List<RelinkPlanEntry> entries,
    List<RelinkConflict> conflicts = const [],
    this.durationToleranceMs = mediaRelinkDefaultDurationToleranceMs,
    RelinkPlanSummary? summary,
  }) : entries = _sortedEntries(entries),
       conflicts = _sortedConflicts(conflicts),
       summary =
           summary ??
           RelinkPlanSummary.of(entries: entries, conflicts: conflicts) {
    _validateNonNegativeInt(durationToleranceMs, field: 'durationToleranceMs');
    final seen = <String>{};
    for (final entry in this.entries) {
      if (!seen.add(entry.assetId)) {
        throw AssetCatalogException(
          AssetCatalogCodes.duplicateId,
          path: 'entries',
          message: 'duplicate assetId "${entry.assetId}"',
        );
      }
    }
    final expected = RelinkPlanSummary.of(
      entries: this.entries,
      conflicts: this.conflicts,
    );
    if (this.summary.canonicalHash != expected.canonicalHash) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'summary',
        message: 'summary does not match entries and conflicts',
      );
    }
  }

  factory RelinkPlan.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: mediaRelinkPlanSchemaVersion,
    );
    if (schema != mediaRelinkPlanSchemaVersion) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    final summaryJson = map['summary'];
    return RelinkPlan(
      entries: [
        for (final item in _asMapList(map['entries'], 'entries'))
          RelinkPlanEntry.fromJson(item),
      ],
      conflicts: [
        for (final item in _asMapList(map['conflicts'], 'conflicts'))
          RelinkConflict.fromJson(item),
      ],
      durationToleranceMs: _asInt(
        map['durationToleranceMs'],
        defaultValue: mediaRelinkDefaultDurationToleranceMs,
        field: 'durationToleranceMs',
      ),
      summary: summaryJson == null
          ? null
          : RelinkPlanSummary.fromJson(_requireMap(summaryJson, 'summary')),
    );
  }

  final List<RelinkPlanEntry> entries;
  final List<RelinkConflict> conflicts;
  final int durationToleranceMs;
  final RelinkPlanSummary summary;

  RelinkPlanEntry? entryFor(String assetId) {
    for (final entry in entries) {
      if (entry.assetId == assetId) return entry;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'conflicts': [for (final conflict in conflicts) conflict.toJson()],
    'durationToleranceMs': durationToleranceMs,
    'entries': [for (final entry in entries) entry.toJson()],
    'schemaVersion': mediaRelinkPlanSchemaVersion,
    'summary': summary.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is RelinkPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<RelinkPlanEntry> _sortedEntries(List<RelinkPlanEntry> entries) {
  final copy = List<RelinkPlanEntry>.of(entries);
  copy.sort((a, b) => a.assetId.compareTo(b.assetId));
  return List.unmodifiable(copy);
}

List<RelinkConflict> _sortedConflicts(List<RelinkConflict> conflicts) {
  final copy = List<RelinkConflict>.of(conflicts);
  copy.sort((a, b) {
    final byCode = a.code.compareTo(b.code);
    if (byCode != 0) return byCode;
    final aId = a.assetIds.isEmpty ? '' : a.assetIds.first;
    final bId = b.assetIds.isEmpty ? '' : b.assetIds.first;
    final byId = aId.compareTo(bId);
    if (byId != 0) return byId;
    final aUri = a.candidateUris.isEmpty ? '' : a.candidateUris.first;
    final bUri = b.candidateUris.isEmpty ? '' : b.candidateUris.first;
    return aUri.compareTo(bUri);
  });
  return List.unmodifiable(copy);
}

/// Deterministic three-tier media relink planner.
///
/// Priority: (1) exact content-hash hit, (2) exact basename + duration
/// within [durationToleranceMs], (3) normalized file-stem fuzzy match.
/// Multiple hits at the winning tier are classified as [RelinkMatchStatus.ambiguous]
/// and are never silently resolved.
final class MediaRelinkPlanner {
  MediaRelinkPlanner({
    this.durationToleranceMs = mediaRelinkDefaultDurationToleranceMs,
  }) {
    _validateNonNegativeInt(durationToleranceMs, field: 'durationToleranceMs');
  }

  final int durationToleranceMs;

  RelinkPlan plan({
    required List<ProjectMediaDependency> dependencies,
    required List<MediaRelinkCandidate> candidates,
  }) {
    _validateResourceLimit(
      dependencies.length,
      _maxDependencies,
      field: 'dependencies',
    );
    _validateResourceLimit(
      candidates.length,
      _maxCandidates,
      field: 'candidates',
    );

    final seenIds = <String>{};
    for (final dependency in dependencies) {
      if (!seenIds.add(dependency.assetId)) {
        throw AssetCatalogException(
          AssetCatalogCodes.duplicateId,
          path: 'dependencies',
          message: 'duplicate assetId "${dependency.assetId}"',
        );
      }
    }

    final uniqueCandidates = _uniqueCandidates(candidates);
    final draft = <RelinkPlanEntry>[
      for (final dependency in dependencies)
        _matchOne(dependency, uniqueCandidates),
    ];

    final conflicts = <RelinkConflict>[];
    final claimedByUri = <String, List<String>>{};
    for (final entry in draft) {
      if (entry.status == RelinkMatchStatus.ambiguous) {
        conflicts.add(
          RelinkConflict(
            code: AssetCatalogCodes.ambiguousCandidates,
            message:
                'asset "${entry.assetId}" has ${entry.candidates.length} '
                '${_tierLabel(entry.matchTier)} candidates and will not be '
                'silently assigned',
            assetIds: [entry.assetId],
            candidateUris: [
              for (final candidate in entry.candidates) candidate.uri,
            ],
          ),
        );
      }
      if (entry.status == RelinkMatchStatus.matched) {
        final uri = entry.matchedCandidate!.uri;
        claimedByUri.putIfAbsent(uri, () => []).add(entry.assetId);
      }
    }

    final hintsByAsset = <String, List<String>>{};
    for (final claim in claimedByUri.entries) {
      if (claim.value.length < 2) continue;
      final assetIds = List<String>.of(claim.value)..sort();
      final hint =
          'candidate "${claim.key}" is also claimed by assetIds: '
          '${assetIds.join(', ')}';
      conflicts.add(
        RelinkConflict(
          code: AssetCatalogCodes.sharedCandidate,
          message: hint,
          assetIds: assetIds,
          candidateUris: [claim.key],
        ),
      );
      for (final assetId in assetIds) {
        hintsByAsset.putIfAbsent(assetId, () => []).add(hint);
      }
    }

    final entries = [
      for (final entry in draft)
        entry.withConflictHints([
          ...entry.conflictHints,
          ...?hintsByAsset[entry.assetId],
        ]),
    ];

    return RelinkPlan(
      entries: entries,
      conflicts: conflicts,
      durationToleranceMs: durationToleranceMs,
    );
  }

  RelinkPlanEntry _matchOne(
    ProjectMediaDependency dependency,
    List<MediaRelinkCandidate> candidates,
  ) {
    final hashHits = [
      if (dependency.contentHash != null)
        for (final candidate in candidates)
          if (candidate.contentHash == dependency.contentHash) candidate,
    ];
    final hashResult = _finishTier(
      dependency,
      RelinkMatchTier.contentHash,
      hashHits,
    );
    if (hashResult != null) return hashResult;

    final nameDurationHits = [
      for (final candidate in candidates)
        if (_isFileNameAndDurationMatch(dependency, candidate)) candidate,
    ];
    final nameDurationResult = _finishTier(
      dependency,
      RelinkMatchTier.fileNameAndDuration,
      nameDurationHits,
    );
    if (nameDurationResult != null) return nameDurationResult;

    final fuzzyHits = [
      for (final candidate in candidates)
        if (_isNormalizedFileNameMatch(dependency, candidate)) candidate,
    ];
    final fuzzyResult = _finishTier(
      dependency,
      RelinkMatchTier.normalizedFileName,
      fuzzyHits,
    );
    if (fuzzyResult != null) return fuzzyResult;

    return RelinkPlanEntry(
      dependency: dependency,
      status: RelinkMatchStatus.missing,
      confidence: 0,
      reason: 'no matching candidate',
    );
  }

  RelinkPlanEntry? _finishTier(
    ProjectMediaDependency dependency,
    RelinkMatchTier tier,
    List<MediaRelinkCandidate> hits,
  ) {
    if (hits.isEmpty) return null;
    final ordered = List<MediaRelinkCandidate>.of(hits)
      ..sort((a, b) => a.uri.compareTo(b.uri));
    if (ordered.length == 1) {
      final candidate = ordered.first;
      return RelinkPlanEntry(
        dependency: dependency,
        status: RelinkMatchStatus.matched,
        matchTier: tier,
        matchedCandidate: candidate,
        candidates: [candidate],
        confidence: _confidenceFor(tier),
        reason: _matchedReason(tier, dependency, candidate),
      );
    }
    return RelinkPlanEntry(
      dependency: dependency,
      status: RelinkMatchStatus.ambiguous,
      matchTier: tier,
      candidates: ordered,
      confidence: 0.25,
      reason:
          'ambiguous ${_tierLabel(tier)} matches: ${ordered.length} candidates',
    );
  }

  bool _isFileNameAndDurationMatch(
    ProjectMediaDependency dependency,
    MediaRelinkCandidate candidate,
  ) {
    if (!_mediaTypesCompatible(dependency.mediaType, candidate.mediaType)) {
      return false;
    }
    if (mediaResourceBasename(dependency.logicalPath) !=
        mediaResourceBasename(candidate.uri)) {
      return false;
    }
    return _durationsCompatible(
      dependency.durationMs,
      candidate.durationMs,
      durationToleranceMs,
    );
  }

  bool _isNormalizedFileNameMatch(
    ProjectMediaDependency dependency,
    MediaRelinkCandidate candidate,
  ) {
    if (!_mediaTypesCompatible(dependency.mediaType, candidate.mediaType)) {
      return false;
    }
    final left = normalizeMediaFileStem(dependency.logicalPath);
    final right = normalizeMediaFileStem(candidate.uri);
    return left.isNotEmpty && left == right;
  }
}

double _confidenceFor(RelinkMatchTier tier) {
  switch (tier) {
    case RelinkMatchTier.contentHash:
      return 1;
    case RelinkMatchTier.fileNameAndDuration:
      return 0.8;
    case RelinkMatchTier.normalizedFileName:
      return 0.5;
  }
}

String _tierLabel(RelinkMatchTier? tier) {
  switch (tier) {
    case RelinkMatchTier.contentHash:
      return 'content hash';
    case RelinkMatchTier.fileNameAndDuration:
      return 'file name and duration';
    case RelinkMatchTier.normalizedFileName:
      return 'normalized file name';
    case null:
      return 'unspecified';
  }
}

String _matchedReason(
  RelinkMatchTier tier,
  ProjectMediaDependency dependency,
  MediaRelinkCandidate candidate,
) {
  switch (tier) {
    case RelinkMatchTier.contentHash:
      return 'content hash exact match: ${dependency.contentHash} -> '
          '${candidate.uri}';
    case RelinkMatchTier.fileNameAndDuration:
      return 'file name and duration match: '
          '${mediaResourceBasename(dependency.logicalPath)} '
          '(durationMs=${dependency.durationMs}) -> ${candidate.uri}';
    case RelinkMatchTier.normalizedFileName:
      return 'normalized file name match: '
          '"${normalizeMediaFileStem(dependency.logicalPath)}" -> '
          '${candidate.uri}';
  }
}

List<MediaRelinkCandidate> _uniqueCandidates(
  List<MediaRelinkCandidate> candidates,
) {
  final byUri = <String, MediaRelinkCandidate>{};
  for (final candidate in candidates) {
    final existing = byUri[candidate.uri];
    if (existing == null) {
      byUri[candidate.uri] = candidate;
      continue;
    }
    if (existing.canonicalHash != candidate.canonicalHash) {
      throw AssetCatalogException(
        AssetCatalogCodes.duplicateUri,
        path: 'candidates',
        message:
            'candidate uri "${candidate.uri}" appears more than once with '
            'conflicting metadata',
      );
    }
  }
  final unique = byUri.values.toList()..sort((a, b) => a.uri.compareTo(b.uri));
  return List.unmodifiable(unique);
}
