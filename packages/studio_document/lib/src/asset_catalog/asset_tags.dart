part of 'asset_catalog.dart';

/// One asset's tags, rating, color label and collection membership.
final class AssetTagEntry {
  AssetTagEntry({
    required this.assetId,
    List<String> tags = const [],
    this.rating = 0,
    this.colorLabel = AssetColorLabel.none,
    List<String> collections = const [],
    String? notes,
  }) : tags = _normalizeLabelList(tags, field: 'tags', maxCount: _maxTags),
       collections = _normalizeLabelList(
         collections,
         field: 'collections',
         maxCount: _maxCollections,
       ),
       notes = _emptyToNull(notes?.trim()) {
    _validateId(assetId, field: 'assetId');
    _validateRating(rating, field: 'rating');
    if (this.notes != null) {
      _validateText(this.notes!, field: 'notes', maxChars: _maxNotesChars);
    }
  }

  factory AssetTagEntry.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return AssetTagEntry(
      assetId: _asString(map['assetId'], field: 'assetId'),
      tags: _asStringList(map['tags'], 'tags'),
      rating: _asInt(map['rating'], defaultValue: 0, field: 'rating'),
      colorLabel: _parseEnum(
        map['colorLabel'],
        values: AssetColorLabel.values,
        field: 'colorLabel',
        defaultValue: AssetColorLabel.none,
      ),
      collections: _asStringList(map['collections'], 'collections'),
      notes: _emptyToNull(_asStringOrNull(map['notes'])),
    );
  }

  final String assetId;
  final List<String> tags;
  final int rating;
  final AssetColorLabel colorLabel;
  final List<String> collections;
  final String? notes;

  bool get isTagged =>
      tags.isNotEmpty ||
      rating > 0 ||
      colorLabel != AssetColorLabel.none ||
      collections.isNotEmpty ||
      (notes != null && notes!.isNotEmpty);

  bool hasTag(String tag) {
    final needle = _normalizeLabel(tag, field: 'tag');
    return tags.contains(needle);
  }

  bool inCollection(String collection) {
    final needle = _normalizeLabel(collection, field: 'collection');
    return collections.contains(needle);
  }

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'collections': collections,
    'colorLabel': colorLabel.name,
    'notes': notes,
    'rating': rating,
    'tags': tags,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is AssetTagEntry && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Deterministic multi-condition filter for an [AssetTagCatalog].
final class AssetCatalogQuery {
  AssetCatalogQuery({
    List<String> requiredTags = const [],
    List<String> anyTags = const [],
    List<String> excludedTags = const [],
    this.minRating,
    this.maxRating,
    List<AssetColorLabel> colorLabels = const [],
    String? collection,
    List<MediaType> mediaTypes = const [],
    List<MediaOnlineState> onlineStates = const [],
    String? textQuery,
  }) : requiredTags = _normalizeQueryLabels(
         requiredTags,
         field: 'requiredTags',
       ),
       anyTags = _normalizeQueryLabels(anyTags, field: 'anyTags'),
       excludedTags = _normalizeQueryLabels(
         excludedTags,
         field: 'excludedTags',
       ),
       colorLabels = List.unmodifiable(colorLabels),
       collection = collection == null || collection.trim().isEmpty
           ? null
           : _normalizeLabel(collection, field: 'collection'),
       mediaTypes = List.unmodifiable(mediaTypes),
       onlineStates = List.unmodifiable(onlineStates),
       textQuery = _emptyToNull(textQuery?.trim()) {
    if (minRating != null) _validateRating(minRating!, field: 'minRating');
    if (maxRating != null) _validateRating(maxRating!, field: 'maxRating');
    if (minRating != null && maxRating != null && minRating! > maxRating!) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidQuery,
        path: 'minRating',
        message: 'minRating must be <= maxRating',
      );
    }
    if (this.textQuery != null) {
      _validateText(this.textQuery!, field: 'textQuery');
    }
  }

  final List<String> requiredTags;
  final List<String> anyTags;
  final List<String> excludedTags;
  final int? minRating;
  final int? maxRating;
  final List<AssetColorLabel> colorLabels;
  final String? collection;
  final List<MediaType> mediaTypes;
  final List<MediaOnlineState> onlineStates;
  final String? textQuery;

  bool matches(AssetTagEntry entry, {ProjectMediaDependency? dependency}) {
    for (final tag in requiredTags) {
      if (!entry.tags.contains(tag)) return false;
    }
    if (anyTags.isNotEmpty) {
      var any = false;
      for (final tag in anyTags) {
        if (entry.tags.contains(tag)) {
          any = true;
          break;
        }
      }
      if (!any) return false;
    }
    for (final tag in excludedTags) {
      if (entry.tags.contains(tag)) return false;
    }
    if (minRating != null && entry.rating < minRating!) return false;
    if (maxRating != null && entry.rating > maxRating!) return false;
    if (colorLabels.isNotEmpty && !colorLabels.contains(entry.colorLabel)) {
      return false;
    }
    if (collection != null && !entry.collections.contains(collection)) {
      return false;
    }
    if (mediaTypes.isNotEmpty) {
      if (dependency == null || !mediaTypes.contains(dependency.mediaType)) {
        return false;
      }
    }
    if (onlineStates.isNotEmpty) {
      if (dependency == null ||
          !onlineStates.contains(dependency.onlineState)) {
        return false;
      }
    }
    if (textQuery != null && textQuery!.isNotEmpty) {
      if (!_textMatches(entry, textQuery!)) return false;
    }
    return true;
  }
}

List<String> _normalizeQueryLabels(
  List<String> values, {
  required String field,
}) {
  if (values.isEmpty) return const [];
  return _normalizeLabelList(values, field: field, maxCount: _maxTags);
}

bool _textMatches(AssetTagEntry entry, String query) {
  final needle = query.toLowerCase();
  bool contains(String value) => value.toLowerCase().contains(needle);
  if (contains(entry.assetId)) return true;
  for (final tag in entry.tags) {
    if (contains(tag)) return true;
  }
  for (final collection in entry.collections) {
    if (contains(collection)) return true;
  }
  if (entry.notes != null && contains(entry.notes!)) return true;
  return false;
}

/// Immutable, deterministically ordered tag catalog and collection index.
final class AssetTagCatalog {
  AssetTagCatalog({this.id = 'default', List<AssetTagEntry> entries = const []})
    : entries = _sortedTagEntries(entries) {
    _validateId(id, field: 'id');
    _validateResourceLimit(this.entries.length, _maxEntries, field: 'entries');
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
  }

  factory AssetTagCatalog.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: assetTagCatalogSchemaVersion,
    );
    if (schema != assetTagCatalogSchemaVersion) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    return AssetTagCatalog(
      id: _asString(map['id'], field: 'id', defaultValue: 'default'),
      entries: [
        for (final item in _asMapList(map['entries'], 'entries'))
          AssetTagEntry.fromJson(item),
      ],
    );
  }

  final String id;
  final List<AssetTagEntry> entries;

  AssetTagEntry? entryFor(String assetId) {
    for (final entry in entries) {
      if (entry.assetId == assetId) return entry;
    }
    return null;
  }

  AssetTagEntry entryOrDefault(String assetId) =>
      entryFor(assetId) ?? AssetTagEntry(assetId: assetId);

  /// Returns matching entries sorted by `assetId`.
  List<AssetTagEntry> query(
    AssetCatalogQuery query, {
    List<ProjectMediaDependency> dependencies = const [],
  }) {
    final byId = <String, ProjectMediaDependency>{
      for (final dependency in dependencies) dependency.assetId: dependency,
    };
    return List.unmodifiable([
      for (final entry in entries)
        if (query.matches(entry, dependency: byId[entry.assetId])) entry,
    ]);
  }

  /// Export a packable manifest of [dependencies], optionally joined with
  /// a [RelinkPlan] and this catalog's tags / collections.
  AssetBundleManifest exportBundleManifest({
    required List<ProjectMediaDependency> dependencies,
    RelinkPlan? relinkPlan,
    String id = 'bundle',
  }) {
    _validateResourceLimit(
      dependencies.length,
      _maxDependencies,
      field: 'dependencies',
    );
    _validateId(id, field: 'id');
    final seen = <String>{};
    final ordered = List<ProjectMediaDependency>.of(dependencies)
      ..sort((a, b) => a.assetId.compareTo(b.assetId));
    for (final dependency in ordered) {
      if (!seen.add(dependency.assetId)) {
        throw AssetCatalogException(
          AssetCatalogCodes.duplicateId,
          path: 'dependencies',
          message: 'duplicate assetId "${dependency.assetId}"',
        );
      }
    }

    final entries = [
      for (final dependency in ordered)
        _bundleEntry(dependency, relinkPlan?.entryFor(dependency.assetId)),
    ];
    return AssetBundleManifest(
      id: id,
      entries: entries,
      catalogHash: canonicalHash,
      relinkPlanHash: relinkPlan?.canonicalHash,
    );
  }

  AssetBundleManifestEntry _bundleEntry(
    ProjectMediaDependency dependency,
    RelinkPlanEntry? relink,
  ) {
    final tags = entryOrDefault(dependency.assetId);
    final status = relink?.status;
    final missing =
        status == RelinkMatchStatus.missing ||
        (relink == null && dependency.onlineState == MediaOnlineState.missing);
    final ambiguous = status == RelinkMatchStatus.ambiguous;
    final resolvedUri = switch (status) {
      RelinkMatchStatus.matched => relink!.matchedCandidate!.uri,
      RelinkMatchStatus.ambiguous || RelinkMatchStatus.missing => null,
      null => missing ? null : dependency.logicalPath,
    };
    final contentHash =
        relink?.matchedCandidate?.contentHash ?? dependency.contentHash;
    return AssetBundleManifestEntry(
      assetId: dependency.assetId,
      logicalPath: dependency.logicalPath,
      resolvedUri: resolvedUri,
      contentHash: contentHash,
      mediaType: dependency.mediaType,
      onlineState: dependency.onlineState,
      tags: tags.tags,
      rating: tags.rating,
      colorLabel: tags.colorLabel,
      collections: tags.collections,
      notes: tags.notes,
      missing: missing,
      ambiguous: ambiguous,
      relinkStatus: status,
      matchTier: relink?.matchTier,
    );
  }

  Map<String, Object?> toJson() => {
    'entries': [for (final entry in entries) entry.toJson()],
    'id': id,
    'schemaVersion': assetTagCatalogSchemaVersion,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is AssetTagCatalog && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<AssetTagEntry> _sortedTagEntries(List<AssetTagEntry> entries) {
  final copy = List<AssetTagEntry>.of(entries);
  copy.sort((a, b) => a.assetId.compareTo(b.assetId));
  return List.unmodifiable(copy);
}

/// One packable row in an [AssetBundleManifest].
final class AssetBundleManifestEntry {
  AssetBundleManifestEntry({
    required this.assetId,
    required String logicalPath,
    String? resolvedUri,
    String? contentHash,
    required this.mediaType,
    this.onlineState,
    List<String> tags = const [],
    this.rating = 0,
    this.colorLabel = AssetColorLabel.none,
    List<String> collections = const [],
    String? notes,
    required this.missing,
    required this.ambiguous,
    this.relinkStatus,
    this.matchTier,
  }) : logicalPath = logicalPath.trim(),
       resolvedUri = _emptyToNull(resolvedUri?.trim()),
       contentHash = normalizeMediaContentHash(
         contentHash,
         field: 'contentHash',
       ),
       tags = _normalizeLabelList(tags, field: 'tags', maxCount: _maxTags),
       collections = _normalizeLabelList(
         collections,
         field: 'collections',
         maxCount: _maxCollections,
       ),
       notes = _emptyToNull(notes?.trim()) {
    _validateId(assetId, field: 'assetId');
    _validatePath(this.logicalPath, field: 'logicalPath');
    if (this.resolvedUri != null) {
      _validatePath(this.resolvedUri!, field: 'resolvedUri');
    }
    _validateRating(rating, field: 'rating');
    if (this.notes != null) {
      _validateText(this.notes!, field: 'notes', maxChars: _maxNotesChars);
    }
  }

  factory AssetBundleManifestEntry.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return AssetBundleManifestEntry(
      assetId: _asString(map['assetId'], field: 'assetId'),
      logicalPath: _asString(map['logicalPath'], field: 'logicalPath'),
      resolvedUri: _emptyToNull(_asStringOrNull(map['resolvedUri'])),
      contentHash: _emptyToNull(_asStringOrNull(map['contentHash'])),
      mediaType: _parseEnum(
        map['mediaType'],
        values: MediaType.values,
        field: 'mediaType',
      ),
      onlineState: map['onlineState'] == null
          ? null
          : _parseEnum(
              map['onlineState'],
              values: MediaOnlineState.values,
              field: 'onlineState',
            ),
      tags: _asStringList(map['tags'], 'tags'),
      rating: _asInt(map['rating'], defaultValue: 0, field: 'rating'),
      colorLabel: _parseEnum(
        map['colorLabel'],
        values: AssetColorLabel.values,
        field: 'colorLabel',
        defaultValue: AssetColorLabel.none,
      ),
      collections: _asStringList(map['collections'], 'collections'),
      notes: _emptyToNull(_asStringOrNull(map['notes'])),
      missing: map['missing'] == true,
      ambiguous: map['ambiguous'] == true,
      relinkStatus: map['relinkStatus'] == null
          ? null
          : _parseEnum(
              map['relinkStatus'],
              values: RelinkMatchStatus.values,
              field: 'relinkStatus',
            ),
      matchTier: map['matchTier'] == null
          ? null
          : _parseEnum(
              map['matchTier'],
              values: RelinkMatchTier.values,
              field: 'matchTier',
            ),
    );
  }

  final String assetId;
  final String logicalPath;
  final String? resolvedUri;
  final String? contentHash;
  final MediaType mediaType;
  final MediaOnlineState? onlineState;
  final List<String> tags;
  final int rating;
  final AssetColorLabel colorLabel;
  final List<String> collections;
  final String? notes;
  final bool missing;
  final bool ambiguous;
  final RelinkMatchStatus? relinkStatus;
  final RelinkMatchTier? matchTier;

  Map<String, Object?> toJson() => {
    'ambiguous': ambiguous,
    'assetId': assetId,
    'collections': collections,
    'colorLabel': colorLabel.name,
    'contentHash': contentHash,
    'logicalPath': logicalPath,
    'matchTier': matchTier?.name,
    'mediaType': mediaType.name,
    'missing': missing,
    'notes': notes,
    'onlineState': onlineState?.name,
    'rating': rating,
    'relinkStatus': relinkStatus?.name,
    'resolvedUri': resolvedUri,
    'tags': tags,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is AssetBundleManifestEntry && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Aggregate counts for an [AssetBundleManifest].
final class AssetBundleManifestSummary {
  AssetBundleManifestSummary({
    required this.totalCount,
    required this.resolvedCount,
    required this.missingCount,
    required this.ambiguousCount,
    required this.taggedCount,
  }) {
    _validateNonNegativeInt(totalCount, field: 'totalCount');
    _validateNonNegativeInt(resolvedCount, field: 'resolvedCount');
    _validateNonNegativeInt(missingCount, field: 'missingCount');
    _validateNonNegativeInt(ambiguousCount, field: 'ambiguousCount');
    _validateNonNegativeInt(taggedCount, field: 'taggedCount');
  }

  factory AssetBundleManifestSummary.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return AssetBundleManifestSummary(
      totalCount: _asInt(map['totalCount'], field: 'totalCount'),
      resolvedCount: _asInt(map['resolvedCount'], field: 'resolvedCount'),
      missingCount: _asInt(map['missingCount'], field: 'missingCount'),
      ambiguousCount: _asInt(map['ambiguousCount'], field: 'ambiguousCount'),
      taggedCount: _asInt(map['taggedCount'], field: 'taggedCount'),
    );
  }

  factory AssetBundleManifestSummary.of(
    List<AssetBundleManifestEntry> entries,
  ) {
    var resolved = 0;
    var missing = 0;
    var ambiguous = 0;
    var tagged = 0;
    for (final entry in entries) {
      if (entry.resolvedUri != null && !entry.missing && !entry.ambiguous) {
        resolved++;
      }
      if (entry.missing) missing++;
      if (entry.ambiguous) ambiguous++;
      if (entry.tags.isNotEmpty ||
          entry.rating > 0 ||
          entry.colorLabel != AssetColorLabel.none ||
          entry.collections.isNotEmpty) {
        tagged++;
      }
    }
    return AssetBundleManifestSummary(
      totalCount: entries.length,
      resolvedCount: resolved,
      missingCount: missing,
      ambiguousCount: ambiguous,
      taggedCount: tagged,
    );
  }

  final int totalCount;
  final int resolvedCount;
  final int missingCount;
  final int ambiguousCount;
  final int taggedCount;

  Map<String, Object?> toJson() => {
    'ambiguousCount': ambiguousCount,
    'missingCount': missingCount,
    'resolvedCount': resolvedCount,
    'taggedCount': taggedCount,
    'totalCount': totalCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is AssetBundleManifestSummary &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Deterministic pack list of project media, tags and relink outcomes.
final class AssetBundleManifest {
  AssetBundleManifest({
    this.id = 'bundle',
    required List<AssetBundleManifestEntry> entries,
    this.catalogHash,
    this.relinkPlanHash,
    AssetBundleManifestSummary? summary,
  }) : entries = _sortedManifestEntries(entries),
       summary = summary ?? AssetBundleManifestSummary.of(entries) {
    _validateId(id, field: 'id');
    if (catalogHash != null) {
      normalizeMediaContentHash(catalogHash, field: 'catalogHash');
    }
    if (relinkPlanHash != null) {
      normalizeMediaContentHash(relinkPlanHash, field: 'relinkPlanHash');
    }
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
    final expected = AssetBundleManifestSummary.of(this.entries);
    if (this.summary.canonicalHash != expected.canonicalHash) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'summary',
        message: 'summary does not match entries',
      );
    }
  }

  factory AssetBundleManifest.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: assetBundleManifestSchemaVersion,
    );
    if (schema != assetBundleManifestSchemaVersion) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    final summaryJson = map['summary'];
    return AssetBundleManifest(
      id: _asString(map['id'], field: 'id', defaultValue: 'bundle'),
      entries: [
        for (final item in _asMapList(map['entries'], 'entries'))
          AssetBundleManifestEntry.fromJson(item),
      ],
      catalogHash: _emptyToNull(_asStringOrNull(map['catalogHash'])),
      relinkPlanHash: _emptyToNull(_asStringOrNull(map['relinkPlanHash'])),
      summary: summaryJson == null
          ? null
          : AssetBundleManifestSummary.fromJson(
              _requireMap(summaryJson, 'summary'),
            ),
    );
  }

  final String id;
  final List<AssetBundleManifestEntry> entries;
  final String? catalogHash;
  final String? relinkPlanHash;
  final AssetBundleManifestSummary summary;

  Map<String, Object?> toJson() => {
    'catalogHash': catalogHash,
    'entries': [for (final entry in entries) entry.toJson()],
    'id': id,
    'relinkPlanHash': relinkPlanHash,
    'schemaVersion': assetBundleManifestSchemaVersion,
    'summary': summary.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is AssetBundleManifest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<AssetBundleManifestEntry> _sortedManifestEntries(
  List<AssetBundleManifestEntry> entries,
) {
  final copy = List<AssetBundleManifestEntry>.of(entries);
  copy.sort((a, b) => a.assetId.compareTo(b.assetId));
  return List.unmodifiable(copy);
}
