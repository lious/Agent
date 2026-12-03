part of 'recovery.dart';

/// Snapshot entity domains that participate in structured diffs.
abstract final class SnapshotDiffDomains {
  static const clips = 'clips';
  static const captions = 'captions';
  static const markers = 'markers';
  static const tracks = 'tracks';
  static const metadata = 'metadata';
  static const List<String> all = [clips, captions, markers, tracks, metadata];
}

/// A single field-level change inside a modified entity.
final class SnapshotFieldChange {
  const SnapshotFieldChange({
    required this.field,
    required this.before,
    required this.after,
  });

  final String field;
  final Object? before;
  final Object? after;

  factory SnapshotFieldChange.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SnapshotFieldChange(
      field: _asString(map['field'], field: 'changedFields.field'),
      before: _cloneJson(map['before']),
      after: _cloneJson(map['after']),
    );
  }

  Map<String, Object?> toJson() => {
    'field': field,
    'before': _cloneJson(before),
    'after': _cloneJson(after),
  };
}

/// An entity that was added or removed between two snapshots.
final class SnapshotEntityChange {
  const SnapshotEntityChange({
    required this.id,
    required this.domain,
    required this.value,
  });

  final String id;
  final String domain;
  final Map<String, Object?> value;

  factory SnapshotEntityChange.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SnapshotEntityChange(
      id: _asString(map['id'], field: 'entity.id'),
      domain: _asString(map['domain'], field: 'entity.domain'),
      value: _asMetadata(map['value'], 'entity.value'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'domain': domain,
    'value': {for (final entry in value.entries) entry.key: entry.value},
  };
}

/// An entity whose comparable fields changed between two snapshots.
final class SnapshotEntityModification {
  SnapshotEntityModification({
    required this.id,
    required this.domain,
    required List<SnapshotFieldChange> fieldChanges,
    required Map<String, Object?> before,
    required Map<String, Object?> after,
  }) : fieldChanges = List.unmodifiable(fieldChanges),
       changedFields = List.unmodifiable([
         for (final change in fieldChanges) change.field,
       ]),
       before = Map.unmodifiable(before),
       after = Map.unmodifiable(after);

  final String id;
  final String domain;
  final List<SnapshotFieldChange> fieldChanges;
  final List<String> changedFields;
  final Map<String, Object?> before;
  final Map<String, Object?> after;

  factory SnapshotEntityModification.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final fieldChanges = [
      for (final item in _asMapList(map['fieldChanges'], 'fieldChanges'))
        SnapshotFieldChange.fromJson(item),
    ];
    return SnapshotEntityModification(
      id: _asString(map['id'], field: 'modified.id'),
      domain: _asString(map['domain'], field: 'modified.domain'),
      fieldChanges: fieldChanges,
      before: _asMetadata(map['before'], 'modified.before'),
      after: _asMetadata(map['after'], 'modified.after'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'domain': domain,
    'changedFields': [...changedFields],
    'fieldChanges': [for (final change in fieldChanges) change.toJson()],
    'before': {for (final entry in before.entries) entry.key: entry.value},
    'after': {for (final entry in after.entries) entry.key: entry.value},
  };
}

/// Added / removed / modified lists for a single snapshot domain.
final class SnapshotDomainDiff {
  SnapshotDomainDiff({
    required this.domain,
    required List<SnapshotEntityChange> added,
    required List<SnapshotEntityChange> removed,
    required List<SnapshotEntityModification> modified,
  }) : added = List.unmodifiable(added),
       removed = List.unmodifiable(removed),
       modified = List.unmodifiable(modified),
       affectedIds = _sortedStrings({
         for (final item in added) item.id,
         for (final item in removed) item.id,
         for (final item in modified) item.id,
       });

  final String domain;
  final List<SnapshotEntityChange> added;
  final List<SnapshotEntityChange> removed;
  final List<SnapshotEntityModification> modified;
  final List<String> affectedIds;

  int get addedCount => added.length;
  int get removedCount => removed.length;
  int get modifiedCount => modified.length;
  int get changeCount => addedCount + removedCount + modifiedCount;
  bool get hasChanges => changeCount > 0;

  factory SnapshotDomainDiff.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SnapshotDomainDiff(
      domain: _asString(map['domain'], field: 'domain'),
      added: [
        for (final item in _asMapList(map['added'], 'added'))
          SnapshotEntityChange.fromJson(item),
      ],
      removed: [
        for (final item in _asMapList(map['removed'], 'removed'))
          SnapshotEntityChange.fromJson(item),
      ],
      modified: [
        for (final item in _asMapList(map['modified'], 'modified'))
          SnapshotEntityModification.fromJson(item),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'domain': domain,
    'added': [for (final item in added) item.toJson()],
    'removed': [for (final item in removed) item.toJson()],
    'modified': [for (final item in modified) item.toJson()],
    'affectedIds': [...affectedIds],
    'addedCount': addedCount,
    'removedCount': removedCount,
    'modifiedCount': modifiedCount,
    'changeCount': changeCount,
    'hasChanges': hasChanges,
  };
}

/// Totals for a snapshot diff, both overall and per domain.
final class ProjectSnapshotDiffStats {
  const ProjectSnapshotDiffStats({
    required this.added,
    required this.removed,
    required this.modified,
    required this.byDomain,
  });

  final int added;
  final int removed;
  final int modified;
  final Map<String, Map<String, int>> byDomain;

  int get totalChanges => added + removed + modified;
  bool get hasChanges => totalChanges > 0;
  bool get isIdentical => !hasChanges;

  factory ProjectSnapshotDiffStats.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawByDomain = map['byDomain'];
    final byDomain = <String, Map<String, int>>{};
    if (rawByDomain is Map) {
      for (final entry in rawByDomain.entries) {
        final value = entry.value;
        if (value is! Map) continue;
        final counts = _asStringKeyed(value);
        byDomain[entry.key.toString()] = {
          'added': _asInt(counts['added'], defaultValue: 0, field: 'added'),
          'removed': _asInt(
            counts['removed'],
            defaultValue: 0,
            field: 'removed',
          ),
          'modified': _asInt(
            counts['modified'],
            defaultValue: 0,
            field: 'modified',
          ),
        };
      }
    }
    return ProjectSnapshotDiffStats(
      added: _asInt(map['added'], field: 'stats.added'),
      removed: _asInt(map['removed'], field: 'stats.removed'),
      modified: _asInt(map['modified'], field: 'stats.modified'),
      byDomain: Map.unmodifiable(byDomain),
    );
  }

  Map<String, Object?> toJson() => {
    'added': added,
    'removed': removed,
    'modified': modified,
    'totalChanges': totalChanges,
    'hasChanges': hasChanges,
    'isIdentical': isIdentical,
    'byDomain': {
      for (final domain in SnapshotDiffDomains.all)
        if (byDomain.containsKey(domain))
          domain: {
            'added': byDomain[domain]!['added'] ?? 0,
            'removed': byDomain[domain]!['removed'] ?? 0,
            'modified': byDomain[domain]!['modified'] ?? 0,
          },
    },
  };
}

/// Deterministic structured diff of two [ProjectSnapshotRecord]s.
final class ProjectSnapshotDiff {
  ProjectSnapshotDiff({
    required this.baseSnapshotId,
    required this.targetSnapshotId,
    required this.baseCanonicalHash,
    required this.targetCanonicalHash,
    required this.baseContentHash,
    required this.targetContentHash,
    required this.clips,
    required this.captions,
    required this.markers,
    required this.tracks,
    required this.metadata,
  }) : affectedIds = _sortedStrings({
         ...clips.affectedIds,
         ...captions.affectedIds,
         ...markers.affectedIds,
         ...tracks.affectedIds,
         ...metadata.affectedIds,
       }),
       stats = ProjectSnapshotDiffStats(
         added:
             clips.addedCount +
             captions.addedCount +
             markers.addedCount +
             tracks.addedCount +
             metadata.addedCount,
         removed:
             clips.removedCount +
             captions.removedCount +
             markers.removedCount +
             tracks.removedCount +
             metadata.removedCount,
         modified:
             clips.modifiedCount +
             captions.modifiedCount +
             markers.modifiedCount +
             tracks.modifiedCount +
             metadata.modifiedCount,
         byDomain: {
           SnapshotDiffDomains.clips: {
             'added': clips.addedCount,
             'removed': clips.removedCount,
             'modified': clips.modifiedCount,
           },
           SnapshotDiffDomains.captions: {
             'added': captions.addedCount,
             'removed': captions.removedCount,
             'modified': captions.modifiedCount,
           },
           SnapshotDiffDomains.markers: {
             'added': markers.addedCount,
             'removed': markers.removedCount,
             'modified': markers.modifiedCount,
           },
           SnapshotDiffDomains.tracks: {
             'added': tracks.addedCount,
             'removed': tracks.removedCount,
             'modified': tracks.modifiedCount,
           },
           SnapshotDiffDomains.metadata: {
             'added': metadata.addedCount,
             'removed': metadata.removedCount,
             'modified': metadata.modifiedCount,
           },
         },
       );

  final String baseSnapshotId;
  final String targetSnapshotId;
  final String baseCanonicalHash;
  final String targetCanonicalHash;
  final String baseContentHash;
  final String targetContentHash;
  final SnapshotDomainDiff clips;
  final SnapshotDomainDiff captions;
  final SnapshotDomainDiff markers;
  final SnapshotDomainDiff tracks;
  final SnapshotDomainDiff metadata;
  final List<String> affectedIds;
  final ProjectSnapshotDiffStats stats;

  bool get hasChanges => stats.hasChanges;
  bool get isIdentical => stats.isIdentical;

  SnapshotDomainDiff domain(String name) {
    switch (name) {
      case SnapshotDiffDomains.clips:
        return clips;
      case SnapshotDiffDomains.captions:
        return captions;
      case SnapshotDiffDomains.markers:
        return markers;
      case SnapshotDiffDomains.tracks:
        return tracks;
      case SnapshotDiffDomains.metadata:
        return metadata;
      default:
        throw SnapshotRecoveryException(
          SnapshotRecoveryCodes.invalidStructure,
          path: 'domain',
          message: 'unknown domain "$name"',
        );
    }
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': projectSnapshotSchemaVersion,
    'baseSnapshotId': baseSnapshotId,
    'targetSnapshotId': targetSnapshotId,
    'baseCanonicalHash': baseCanonicalHash,
    'targetCanonicalHash': targetCanonicalHash,
    'baseContentHash': baseContentHash,
    'targetContentHash': targetContentHash,
    'clips': clips.toJson(),
    'captions': captions.toJson(),
    'markers': markers.toJson(),
    'tracks': tracks.toJson(),
    'metadata': metadata.toJson(),
    'affectedIds': [...affectedIds],
    'stats': stats.toJson(),
    'hasChanges': hasChanges,
    'isIdentical': isIdentical,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  factory ProjectSnapshotDiff.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ProjectSnapshotDiff(
      baseSnapshotId: _asString(map['baseSnapshotId'], field: 'baseSnapshotId'),
      targetSnapshotId: _asString(
        map['targetSnapshotId'],
        field: 'targetSnapshotId',
      ),
      baseCanonicalHash: _asString(
        map['baseCanonicalHash'],
        field: 'baseCanonicalHash',
      ),
      targetCanonicalHash: _asString(
        map['targetCanonicalHash'],
        field: 'targetCanonicalHash',
      ),
      baseContentHash: _asString(
        map['baseContentHash'],
        field: 'baseContentHash',
      ),
      targetContentHash: _asString(
        map['targetContentHash'],
        field: 'targetContentHash',
      ),
      clips: SnapshotDomainDiff.fromJson(_requireMap(map['clips'], 'clips')),
      captions: SnapshotDomainDiff.fromJson(
        _requireMap(map['captions'], 'captions'),
      ),
      markers: SnapshotDomainDiff.fromJson(
        _requireMap(map['markers'], 'markers'),
      ),
      tracks: SnapshotDomainDiff.fromJson(_requireMap(map['tracks'], 'tracks')),
      metadata: SnapshotDomainDiff.fromJson(
        _requireMap(map['metadata'], 'metadata'),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ProjectSnapshotDiff && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Builds a deterministic structured diff from [base] to [target].
final class ProjectSnapshotDiffEngine {
  const ProjectSnapshotDiffEngine();

  ProjectSnapshotDiff diff(
    ProjectSnapshotRecord base,
    ProjectSnapshotRecord target,
  ) {
    return ProjectSnapshotDiff(
      baseSnapshotId: base.snapshotId,
      targetSnapshotId: target.snapshotId,
      baseCanonicalHash: base.canonicalHash,
      targetCanonicalHash: target.canonicalHash,
      baseContentHash: base.contentHash,
      targetContentHash: target.contentHash,
      clips: _diffEntities(
        domain: SnapshotDiffDomains.clips,
        base: {for (final item in base.clips) item.id: item.toJson()},
        target: {for (final item in target.clips) item.id: item.toJson()},
      ),
      captions: _diffEntities(
        domain: SnapshotDiffDomains.captions,
        base: {for (final item in base.captions) item.id: item.toJson()},
        target: {for (final item in target.captions) item.id: item.toJson()},
      ),
      markers: _diffEntities(
        domain: SnapshotDiffDomains.markers,
        base: {for (final item in base.markers) item.id: item.toJson()},
        target: {for (final item in target.markers) item.id: item.toJson()},
      ),
      tracks: _diffEntities(
        domain: SnapshotDiffDomains.tracks,
        base: {for (final item in base.tracks) item.id: item.toJson()},
        target: {for (final item in target.tracks) item.id: item.toJson()},
      ),
      metadata: _diffEntities(
        domain: SnapshotDiffDomains.metadata,
        base: {
          for (final entry in base.metadata.entries)
            entry.key: <String, Object?>{'id': entry.key, 'value': entry.value},
        },
        target: {
          for (final entry in target.metadata.entries)
            entry.key: <String, Object?>{'id': entry.key, 'value': entry.value},
        },
      ),
    );
  }

  SnapshotDomainDiff _diffEntities({
    required String domain,
    required Map<String, Map<String, Object?>> base,
    required Map<String, Map<String, Object?>> target,
  }) {
    final added = <SnapshotEntityChange>[];
    final removed = <SnapshotEntityChange>[];
    final modified = <SnapshotEntityModification>[];
    for (final id in _sortedStrings({...base.keys, ...target.keys})) {
      final before = base[id];
      final after = target[id];
      if (before == null && after != null) {
        added.add(SnapshotEntityChange(id: id, domain: domain, value: after));
        continue;
      }
      if (before != null && after == null) {
        removed.add(
          SnapshotEntityChange(id: id, domain: domain, value: before),
        );
        continue;
      }
      if (before == null || after == null) continue;
      if (_jsonEquals(before, after)) continue;
      final fieldChanges = _fieldChanges(before, after);
      if (fieldChanges.isEmpty) continue;
      modified.add(
        SnapshotEntityModification(
          id: id,
          domain: domain,
          fieldChanges: fieldChanges,
          before: before,
          after: after,
        ),
      );
    }
    return SnapshotDomainDiff(
      domain: domain,
      added: added,
      removed: removed,
      modified: modified,
    );
  }

  List<SnapshotFieldChange> _fieldChanges(
    Map<String, Object?> before,
    Map<String, Object?> after,
  ) {
    final changes = <SnapshotFieldChange>[];
    for (final field in _sortedStrings({...before.keys, ...after.keys})) {
      if (field == 'id') continue;
      final left = before[field];
      final right = after[field];
      if (_jsonEquals(left, right)) continue;
      changes.add(
        SnapshotFieldChange(field: field, before: left, after: right),
      );
    }
    return changes;
  }
}
