part of 'recovery.dart';

/// An ordinary timeline clip captured inside a [ProjectSnapshotRecord].
final class SnapshotClip {
  SnapshotClip({
    required this.id,
    required this.trackId,
    required this.startMs,
    required this.durationMs,
    this.name,
    this.sourceId,
    this.enabled = true,
    Map<String, Object?> attributes = const {},
  }) : attributes = _freezeJsonMap(attributes) {
    _validateId(id, field: 'clips.id');
    _validateId(trackId, field: 'clips.trackId');
    _validateNonNegative(
      startMs,
      field: 'clips.startMs',
      code: SnapshotRecoveryCodes.invalidRange,
    );
    _validateNonNegative(
      durationMs,
      field: 'clips.durationMs',
      code: SnapshotRecoveryCodes.invalidRange,
    );
    final source = sourceId;
    if (source != null && source.isNotEmpty) {
      _validateId(source, field: 'clips.sourceId');
    }
  }

  final String id;
  final String trackId;
  final int startMs;
  final int durationMs;
  final String? name;
  final String? sourceId;
  final bool enabled;
  final Map<String, Object?> attributes;

  int get endMs => startMs + durationMs;

  factory SnapshotClip.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final startMs = _asInt(map['startMs'], field: 'clips.startMs');
    final durationMs = map.containsKey('durationMs')
        ? _asInt(map['durationMs'], field: 'clips.durationMs')
        : _asInt(map['endMs'], field: 'clips.endMs') - startMs;
    return SnapshotClip(
      id: _asString(map['id'], field: 'clips.id'),
      trackId: _asString(map['trackId'], field: 'clips.trackId'),
      startMs: startMs,
      durationMs: durationMs,
      name: _asStringOrNull(map['name']),
      sourceId: _asStringOrNull(map['sourceId']),
      enabled: _asBool(map['enabled'], defaultValue: true),
      attributes: _asMetadata(map['attributes'], 'clips.attributes'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'trackId': trackId,
    'startMs': startMs,
    'durationMs': durationMs,
    if (name != null) 'name': name,
    if (sourceId != null) 'sourceId': sourceId,
    'enabled': enabled,
    if (attributes.isNotEmpty) 'attributes': attributes,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  SnapshotClip copyWith({
    String? id,
    String? trackId,
    int? startMs,
    int? durationMs,
    String? name,
    bool clearName = false,
    String? sourceId,
    bool clearSourceId = false,
    bool? enabled,
    Map<String, Object?>? attributes,
  }) => SnapshotClip(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    startMs: startMs ?? this.startMs,
    durationMs: durationMs ?? this.durationMs,
    name: clearName ? null : (name ?? this.name),
    sourceId: clearSourceId ? null : (sourceId ?? this.sourceId),
    enabled: enabled ?? this.enabled,
    attributes: attributes ?? this.attributes,
  );

  @override
  bool operator ==(Object other) =>
      other is SnapshotClip && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A caption cue captured inside a [ProjectSnapshotRecord].
final class SnapshotCaption {
  SnapshotCaption({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.trackId,
    this.language = 'und',
    this.userEdited = false,
    Map<String, Object?> attributes = const {},
  }) : attributes = _freezeJsonMap(attributes) {
    _validateId(id, field: 'captions.id');
    _validateNonNegative(
      startMs,
      field: 'captions.startMs',
      code: SnapshotRecoveryCodes.invalidRange,
    );
    if (endMs < startMs) {
      throw const SnapshotRecoveryException(
        SnapshotRecoveryCodes.invalidRange,
        path: 'captions.endMs',
        message: 'endMs must be >= startMs',
      );
    }
    final track = trackId;
    if (track != null && track.isNotEmpty) {
      _validateId(track, field: 'captions.trackId');
    }
  }

  final String id;
  final int startMs;
  final int endMs;
  final String text;
  final String? trackId;
  final String language;
  final bool userEdited;
  final Map<String, Object?> attributes;

  factory SnapshotCaption.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SnapshotCaption(
      id: _asString(map['id'], field: 'captions.id'),
      startMs: _asInt(map['startMs'], field: 'captions.startMs'),
      endMs: _asInt(map['endMs'], field: 'captions.endMs'),
      text: _asString(map['text'], defaultValue: '', field: 'captions.text'),
      trackId: _asStringOrNull(map['trackId']),
      language: _asString(
        map['language'],
        defaultValue: 'und',
        field: 'captions.language',
      ),
      userEdited: _asBool(map['userEdited'], defaultValue: false),
      attributes: _asMetadata(map['attributes'], 'captions.attributes'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'startMs': startMs,
    'endMs': endMs,
    'text': text,
    if (trackId != null) 'trackId': trackId,
    'language': language,
    'userEdited': userEdited,
    if (attributes.isNotEmpty) 'attributes': attributes,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  SnapshotCaption copyWith({
    String? id,
    int? startMs,
    int? endMs,
    String? text,
    String? trackId,
    bool clearTrackId = false,
    String? language,
    bool? userEdited,
    Map<String, Object?>? attributes,
  }) => SnapshotCaption(
    id: id ?? this.id,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    text: text ?? this.text,
    trackId: clearTrackId ? null : (trackId ?? this.trackId),
    language: language ?? this.language,
    userEdited: userEdited ?? this.userEdited,
    attributes: attributes ?? this.attributes,
  );

  @override
  bool operator ==(Object other) =>
      other is SnapshotCaption && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A timeline marker captured inside a [ProjectSnapshotRecord].
final class SnapshotMarker {
  SnapshotMarker({
    required this.id,
    required this.timeMs,
    this.name,
    this.color,
    this.trackId,
    Map<String, Object?> attributes = const {},
  }) : attributes = _freezeJsonMap(attributes) {
    _validateId(id, field: 'markers.id');
    _validateNonNegative(
      timeMs,
      field: 'markers.timeMs',
      code: SnapshotRecoveryCodes.invalidRange,
    );
    final track = trackId;
    if (track != null && track.isNotEmpty) {
      _validateId(track, field: 'markers.trackId');
    }
  }

  final String id;
  final int timeMs;
  final String? name;
  final String? color;
  final String? trackId;
  final Map<String, Object?> attributes;

  factory SnapshotMarker.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SnapshotMarker(
      id: _asString(map['id'], field: 'markers.id'),
      timeMs: _asInt(map['timeMs'] ?? map['startMs'], field: 'markers.timeMs'),
      name: _asStringOrNull(map['name'] ?? map['label']),
      color: _asStringOrNull(map['color']),
      trackId: _asStringOrNull(map['trackId']),
      attributes: _asMetadata(map['attributes'], 'markers.attributes'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'timeMs': timeMs,
    if (name != null) 'name': name,
    if (color != null) 'color': color,
    if (trackId != null) 'trackId': trackId,
    if (attributes.isNotEmpty) 'attributes': attributes,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  SnapshotMarker copyWith({
    String? id,
    int? timeMs,
    String? name,
    bool clearName = false,
    String? color,
    bool clearColor = false,
    String? trackId,
    bool clearTrackId = false,
    Map<String, Object?>? attributes,
  }) => SnapshotMarker(
    id: id ?? this.id,
    timeMs: timeMs ?? this.timeMs,
    name: clearName ? null : (name ?? this.name),
    color: clearColor ? null : (color ?? this.color),
    trackId: clearTrackId ? null : (trackId ?? this.trackId),
    attributes: attributes ?? this.attributes,
  );

  @override
  bool operator ==(Object other) =>
      other is SnapshotMarker && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A timeline track captured inside a [ProjectSnapshotRecord].
final class SnapshotTrack {
  SnapshotTrack({
    required this.id,
    this.name,
    this.type = 'video',
    this.index = 0,
    this.muted = false,
    this.locked = false,
    this.hidden = false,
    Map<String, Object?> attributes = const {},
  }) : attributes = _freezeJsonMap(attributes) {
    _validateId(id, field: 'tracks.id');
    _validateNonNegative(
      index,
      field: 'tracks.index',
      code: SnapshotRecoveryCodes.invalidRange,
    );
    if (type.trim().isEmpty) {
      throw const SnapshotRecoveryException(
        SnapshotRecoveryCodes.invalidStructure,
        path: 'tracks.type',
        message: 'track type must not be empty',
      );
    }
  }

  final String id;
  final String? name;
  final String type;
  final int index;
  final bool muted;
  final bool locked;
  final bool hidden;
  final Map<String, Object?> attributes;

  factory SnapshotTrack.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return SnapshotTrack(
      id: _asString(map['id'], field: 'tracks.id'),
      name: _asStringOrNull(map['name']),
      type: _asString(map['type'], defaultValue: 'video', field: 'tracks.type'),
      index: _asInt(map['index'], defaultValue: 0, field: 'tracks.index'),
      muted: _asBool(map['muted'], defaultValue: false),
      locked: _asBool(map['locked'], defaultValue: false),
      hidden: _asBool(map['hidden'], defaultValue: false),
      attributes: _asMetadata(map['attributes'], 'tracks.attributes'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    if (name != null) 'name': name,
    'type': type,
    'index': index,
    'muted': muted,
    'locked': locked,
    'hidden': hidden,
    if (attributes.isNotEmpty) 'attributes': attributes,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  SnapshotTrack copyWith({
    String? id,
    String? name,
    bool clearName = false,
    String? type,
    int? index,
    bool? muted,
    bool? locked,
    bool? hidden,
    Map<String, Object?>? attributes,
  }) => SnapshotTrack(
    id: id ?? this.id,
    name: clearName ? null : (name ?? this.name),
    type: type ?? this.type,
    index: index ?? this.index,
    muted: muted ?? this.muted,
    locked: locked ?? this.locked,
    hidden: hidden ?? this.hidden,
    attributes: attributes ?? this.attributes,
  );

  @override
  bool operator ==(Object other) =>
      other is SnapshotTrack && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable project snapshot with a deterministic content hash.
final class ProjectSnapshotRecord {
  ProjectSnapshotRecord({
    required this.snapshotId,
    required this.projectId,
    required this.revision,
    required this.createdAtMs,
    this.label = '',
    this.parentSnapshotId,
    List<SnapshotClip> clips = const [],
    List<SnapshotCaption> captions = const [],
    List<SnapshotMarker> markers = const [],
    List<SnapshotTrack> tracks = const [],
    Map<String, Object?> metadata = const {},
  }) : clips = _sortedById(clips, (item) => item.id),
       captions = _sortedById(captions, (item) => item.id),
       markers = _sortedById(markers, (item) => item.id),
       tracks = _sortedById(tracks, (item) => item.id),
       metadata = _freezeJsonMap(metadata) {
    _validateId(snapshotId, field: 'snapshotId');
    _validateId(projectId, field: 'projectId');
    _validateNonNegative(
      revision,
      field: 'revision',
      code: SnapshotRecoveryCodes.invalidRevision,
    );
    _validateNonNegative(
      createdAtMs,
      field: 'createdAtMs',
      code: SnapshotRecoveryCodes.invalidTimestamp,
    );
    final parent = parentSnapshotId;
    if (parent != null && parent.isNotEmpty) {
      _validateId(parent, field: 'parentSnapshotId');
    }
    _validateUniqueIds(this.clips.map((item) => item.id), scope: 'clips');
    _validateUniqueIds(this.captions.map((item) => item.id), scope: 'captions');
    _validateUniqueIds(this.markers.map((item) => item.id), scope: 'markers');
    _validateUniqueIds(this.tracks.map((item) => item.id), scope: 'tracks');
  }

  final String snapshotId;
  final String projectId;

  /// Monotonic snapshot revision (accepted as `version` in JSON).
  final int revision;
  final int createdAtMs;
  final String label;
  final String? parentSnapshotId;
  final List<SnapshotClip> clips;
  final List<SnapshotCaption> captions;
  final List<SnapshotMarker> markers;
  final List<SnapshotTrack> tracks;
  final Map<String, Object?> metadata;

  /// Alias retained for callers that prefer the plan wording "version".
  int get version => revision;

  Map<String, Object?> _contentPayload() => {
    'schemaVersion': projectSnapshotSchemaVersion,
    'snapshotId': snapshotId,
    'projectId': projectId,
    'revision': revision,
    'createdAtMs': createdAtMs,
    'label': label,
    'parentSnapshotId': parentSnapshotId,
    'clips': [for (final item in clips) item.toJson()],
    'captions': [for (final item in captions) item.toJson()],
    'markers': [for (final item in markers) item.toJson()],
    'tracks': [for (final item in tracks) item.toJson()],
    'metadata': {for (final entry in metadata.entries) entry.key: entry.value},
  };

  /// SHA-256 of the snapshot identity and entity payload (excludes [contentHash]).
  String get contentHash => _hash(_contentPayload());

  Map<String, Object?> toJson() => {
    ..._contentPayload(),
    'contentHash': contentHash,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  /// Reconstructs a record and verifies any stored `contentHash`.
  factory ProjectSnapshotRecord.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final revision = map.containsKey('revision')
        ? _asInt(map['revision'], field: 'revision')
        : _asInt(map['version'], field: 'version');
    final record = ProjectSnapshotRecord(
      snapshotId: _asString(map['snapshotId'], field: 'snapshotId'),
      projectId: _asString(map['projectId'], field: 'projectId'),
      revision: revision,
      createdAtMs: _asInt(map['createdAtMs'], field: 'createdAtMs'),
      label: _asString(map['label'], defaultValue: '', field: 'label'),
      parentSnapshotId: _emptyToNull(_asStringOrNull(map['parentSnapshotId'])),
      clips: [
        for (final item in _asMapList(map['clips'], 'clips'))
          SnapshotClip.fromJson(item),
      ],
      captions: [
        for (final item in _asMapList(map['captions'], 'captions'))
          SnapshotCaption.fromJson(item),
      ],
      markers: [
        for (final item in _asMapList(map['markers'], 'markers'))
          SnapshotMarker.fromJson(item),
      ],
      tracks: [
        for (final item in _asMapList(map['tracks'], 'tracks'))
          SnapshotTrack.fromJson(item),
      ],
      metadata: _asMetadata(map['metadata'], 'metadata'),
    );
    record.verify(storedContentHash: _asStringOrNull(map['contentHash']));
    return record;
  }

  /// Validates structure (already enforced by the constructor) and the stored
  /// content hash when one is supplied.
  void verify({String? storedContentHash}) {
    final stored = storedContentHash;
    if (stored != null && stored.isNotEmpty && stored != contentHash) {
      throw SnapshotRecoveryException(
        SnapshotRecoveryCodes.hashMismatch,
        path: 'contentHash',
        message: 'stored $stored != computed $contentHash',
      );
    }
  }

  bool get isContentHashConsistent => true;

  ProjectSnapshotRecord copyWith({
    String? snapshotId,
    String? projectId,
    int? revision,
    int? createdAtMs,
    String? label,
    String? parentSnapshotId,
    bool clearParentSnapshotId = false,
    List<SnapshotClip>? clips,
    List<SnapshotCaption>? captions,
    List<SnapshotMarker>? markers,
    List<SnapshotTrack>? tracks,
    Map<String, Object?>? metadata,
  }) => ProjectSnapshotRecord(
    snapshotId: snapshotId ?? this.snapshotId,
    projectId: projectId ?? this.projectId,
    revision: revision ?? this.revision,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    label: label ?? this.label,
    parentSnapshotId: clearParentSnapshotId
        ? null
        : (parentSnapshotId ?? this.parentSnapshotId),
    clips: clips ?? this.clips,
    captions: captions ?? this.captions,
    markers: markers ?? this.markers,
    tracks: tracks ?? this.tracks,
    metadata: metadata ?? this.metadata,
  );

  @override
  bool operator ==(Object other) =>
      other is ProjectSnapshotRecord && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
