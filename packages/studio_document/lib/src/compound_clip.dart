import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

/// Schema id written into compound-clip definitions and manager state
/// (Increment 12.03).
const String compoundClipSchemaVersion = 'studio.compoundClip.v1';

/// Stable error / warning codes for the compound-clip engine.
abstract final class CompoundClipCodes {
  static const cycleDetected = 'COMPOUND_CLIP_CYCLE_DETECTED';
  static const maxDepthExceeded = 'COMPOUND_CLIP_MAX_DEPTH_EXCEEDED';
  static const emptySelection = 'COMPOUND_CLIP_EMPTY_SELECTION';
  static const invalidDuration = 'COMPOUND_CLIP_INVALID_DURATION';
  static const invalidRange = 'COMPOUND_CLIP_INVALID_RANGE';
  static const invalidId = 'COMPOUND_CLIP_INVALID_ID';
  static const invalidDepth = 'COMPOUND_CLIP_INVALID_DEPTH';
  static const notFound = 'COMPOUND_CLIP_NOT_FOUND';
  static const instanceNotFound = 'COMPOUND_CLIP_INSTANCE_NOT_FOUND';
  static const memberNotFound = 'COMPOUND_CLIP_MEMBER_NOT_FOUND';
  static const duplicateId = 'COMPOUND_CLIP_DUPLICATE_ID';
  static const sourceClamped = 'COMPOUND_CLIP_SOURCE_CLAMPED';
}

/// Deterministic compound-clip failure with a stable [code].
final class CompoundClipException implements Exception {
  const CompoundClipException(
    this.code, {
    this.path = '',
    this.message = '',
    this.cyclePath = const [],
    this.depth,
    this.maxDepth,
  });

  final String code;
  final String path;
  final String message;
  final List<String> cyclePath;
  final int? depth;
  final int? maxDepth;

  @override
  String toString() {
    final buf = StringBuffer(code);
    if (path.isNotEmpty) buf.write(' at $path');
    if (cyclePath.isNotEmpty) {
      buf.write(' cycle=${cyclePath.join(' -> ')}');
    }
    if (depth != null && maxDepth != null) {
      buf.write(' depth=$depth max=$maxDepth');
    }
    if (message.isNotEmpty) buf.write(': $message');
    return buf.toString();
  }
}

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$');

/// A member of a compound-clip definition or of a parent timeline.
sealed class CompoundClipMember {
  String get id;
  String get trackId;
  int get startMs;
  int get durationMs;
  int get endMs => startMs + durationMs;
  Map<String, Object?> get metadata;

  Map<String, Object?> toJson();
  String toCanonicalJson() => canonicalize(toJson());
  String get canonicalJson => toCanonicalJson();
  String get canonicalHash => _hash(toJson());

  /// Reconstruct a member from a tagged JSON object.
  static CompoundClipMember fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final kind = _asString(map['kind']);
    if (kind == NestedTimelineRef.kind ||
        (kind.isEmpty && map.containsKey('compoundClipId'))) {
      return NestedTimelineRef.fromJson(map);
    }
    return TimelineClip.fromJson(map);
  }
}

/// An ordinary (non-nested) clip on a timeline or inside a definition.
final class TimelineClip extends CompoundClipMember {
  static const kind = 'clip';

  TimelineClip({
    required this.id,
    required this.trackId,
    required this.startMs,
    required this.durationMs,
    this.name,
    this.sourceOffsetMs = 0,
    Map<String, Object?> metadata = const {},
  }) : metadata = _freezeMetadata(metadata) {
    _validateId(id, field: 'id');
    _validateId(trackId, field: 'trackId');
    if (startMs < 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: id,
        message: 'startMs must be >= 0',
      );
    }
    if (durationMs <= 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidDuration,
        path: id,
        message: 'durationMs must be > 0',
      );
    }
    if (sourceOffsetMs < 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: id,
        message: 'sourceOffsetMs must be >= 0',
      );
    }
  }

  @override
  final String id, trackId;
  @override
  final int startMs, durationMs;
  final String? name;

  /// Media-side in-point accumulated from head trims (pack / decompose).
  final int sourceOffsetMs;
  @override
  final Map<String, Object?> metadata;

  factory TimelineClip.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineClip(
      id: _asString(map['id']),
      trackId: _asString(map['trackId']),
      startMs: _asInt(map['startMs']),
      durationMs: _asInt(map['durationMs']),
      name: _asStringOrNull(map['name']),
      sourceOffsetMs: _asInt(map['sourceOffsetMs'], defaultValue: 0),
      metadata: _asMetadata(map['metadata']),
    );
  }

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'id': id,
    'trackId': trackId,
    'startMs': startMs,
    'durationMs': durationMs,
    if (name != null) 'name': name,
    'sourceOffsetMs': sourceOffsetMs,
    'metadata': _metadataJson(metadata),
  };

  TimelineClip copyWith({
    String? id,
    String? trackId,
    int? startMs,
    int? durationMs,
    String? name,
    bool clearName = false,
    int? sourceOffsetMs,
    Map<String, Object?>? metadata,
  }) => TimelineClip(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    startMs: startMs ?? this.startMs,
    durationMs: durationMs ?? this.durationMs,
    name: clearName ? null : (name ?? this.name),
    sourceOffsetMs: sourceOffsetMs ?? this.sourceOffsetMs,
    metadata: metadata ?? this.metadata,
  );

  @override
  bool operator ==(Object other) =>
      other is TimelineClip && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// An instance of a [CompoundClipDefinition] placed on a parent timeline
/// (or nested inside another definition).
final class NestedTimelineRef extends CompoundClipMember {
  static const kind = 'nestedRef';

  NestedTimelineRef({
    required this.instanceId,
    required this.compoundClipId,
    required this.timelineStartMs,
    required this.trackId,
    required this.sourceInMs,
    required this.sourceOutMs,
    required this.syncedRevision,
    Map<String, Object?> metadata = const {},
  }) : metadata = _freezeMetadata(metadata) {
    _init(allowZeroDuration: false);
  }

  NestedTimelineRef._clamped({
    required this.instanceId,
    required this.compoundClipId,
    required this.timelineStartMs,
    required this.trackId,
    required this.sourceInMs,
    required this.sourceOutMs,
    required this.syncedRevision,
    Map<String, Object?> metadata = const {},
  }) : metadata = _freezeMetadata(metadata) {
    _init(allowZeroDuration: true);
  }

  void _init({required bool allowZeroDuration}) {
    _validateId(instanceId, field: 'instanceId');
    _validateId(compoundClipId, field: 'compoundClipId');
    _validateId(trackId, field: 'trackId');
    if (timelineStartMs < 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: instanceId,
        message: 'timelineStartMs must be >= 0',
      );
    }
    if (sourceInMs < 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: instanceId,
        message: 'sourceInMs must be >= 0',
      );
    }
    if (allowZeroDuration) {
      if (sourceOutMs < sourceInMs) {
        throw CompoundClipException(
          CompoundClipCodes.invalidRange,
          path: instanceId,
          message: 'sourceOutMs must be >= sourceInMs',
        );
      }
    } else if (sourceOutMs <= sourceInMs) {
      throw CompoundClipException(
        CompoundClipCodes.invalidDuration,
        path: instanceId,
        message: 'sourceOutMs must be > sourceInMs',
      );
    }
    if (syncedRevision < 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: instanceId,
        message: 'syncedRevision must be >= 0',
      );
    }
  }

  /// Stable instance identity; also used as [id] on a timeline.
  final String instanceId;
  final String compoundClipId;
  final int timelineStartMs, sourceInMs, sourceOutMs, syncedRevision;

  @override
  final String trackId;
  @override
  final Map<String, Object?> metadata;

  @override
  String get id => instanceId;
  @override
  int get startMs => timelineStartMs;

  /// Effective duration of this instance on the parent timeline.
  @override
  int get durationMs => sourceOutMs - sourceInMs;

  factory NestedTimelineRef.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final sourceInMs = _asInt(map['sourceInMs']);
    final sourceOutMs = _asInt(map['sourceOutMs']);
    final args = (
      instanceId: _asString(map['instanceId'] ?? map['id']),
      compoundClipId: _asString(map['compoundClipId']),
      timelineStartMs: _asInt(map['timelineStartMs'] ?? map['startMs']),
      trackId: _asString(map['trackId']),
      sourceInMs: sourceInMs,
      sourceOutMs: sourceOutMs,
      syncedRevision: _asInt(map['syncedRevision']),
      metadata: _asMetadata(map['metadata']),
    );
    if (sourceOutMs == sourceInMs) {
      return NestedTimelineRef._clamped(
        instanceId: args.instanceId,
        compoundClipId: args.compoundClipId,
        timelineStartMs: args.timelineStartMs,
        trackId: args.trackId,
        sourceInMs: args.sourceInMs,
        sourceOutMs: args.sourceOutMs,
        syncedRevision: args.syncedRevision,
        metadata: args.metadata,
      );
    }
    return NestedTimelineRef(
      instanceId: args.instanceId,
      compoundClipId: args.compoundClipId,
      timelineStartMs: args.timelineStartMs,
      trackId: args.trackId,
      sourceInMs: args.sourceInMs,
      sourceOutMs: args.sourceOutMs,
      syncedRevision: args.syncedRevision,
      metadata: args.metadata,
    );
  }

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'instanceId': instanceId,
    'compoundClipId': compoundClipId,
    'timelineStartMs': timelineStartMs,
    'trackId': trackId,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'durationMs': durationMs,
    'syncedRevision': syncedRevision,
    'metadata': _metadataJson(metadata),
  };

  NestedTimelineRef copyWith({
    String? instanceId,
    String? compoundClipId,
    int? timelineStartMs,
    String? trackId,
    int? sourceInMs,
    int? sourceOutMs,
    int? syncedRevision,
    Map<String, Object?>? metadata,
    bool allowZeroDuration = false,
  }) {
    final next = (
      instanceId: instanceId ?? this.instanceId,
      compoundClipId: compoundClipId ?? this.compoundClipId,
      timelineStartMs: timelineStartMs ?? this.timelineStartMs,
      trackId: trackId ?? this.trackId,
      sourceInMs: sourceInMs ?? this.sourceInMs,
      sourceOutMs: sourceOutMs ?? this.sourceOutMs,
      syncedRevision: syncedRevision ?? this.syncedRevision,
      metadata: metadata ?? this.metadata,
    );
    if (allowZeroDuration) {
      return NestedTimelineRef._clamped(
        instanceId: next.instanceId,
        compoundClipId: next.compoundClipId,
        timelineStartMs: next.timelineStartMs,
        trackId: next.trackId,
        sourceInMs: next.sourceInMs,
        sourceOutMs: next.sourceOutMs,
        syncedRevision: next.syncedRevision,
        metadata: next.metadata,
      );
    }
    return NestedTimelineRef(
      instanceId: next.instanceId,
      compoundClipId: next.compoundClipId,
      timelineStartMs: next.timelineStartMs,
      trackId: next.trackId,
      sourceInMs: next.sourceInMs,
      sourceOutMs: next.sourceOutMs,
      syncedRevision: next.syncedRevision,
      metadata: next.metadata,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NestedTimelineRef && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable reusable compound-clip definition.
final class CompoundClipDefinition {
  CompoundClipDefinition({
    required this.id,
    required this.name,
    required List<CompoundClipMember> members,
    this.revision = 1,
    Map<String, Object?> metadata = const {},
  }) : members = List.unmodifiable(members),
       metadata = _freezeMetadata(metadata),
       envelopeDurationMs = envelopeOf(members) {
    _validateId(id, field: 'id');
    if (name.contains('\u0000')) {
      throw CompoundClipException(
        CompoundClipCodes.invalidId,
        path: id,
        message: 'name must not contain NUL',
      );
    }
    if (revision < 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: id,
        message: 'revision must be >= 0',
      );
    }
    _validateUniqueMembers(this.members, scope: id);
    for (final member in this.members) {
      if (member.startMs < 0) {
        throw CompoundClipException(
          CompoundClipCodes.invalidRange,
          path: '$id/${member.id}',
        );
      }
    }
  }

  final String id, name;
  final int revision;

  /// Child clips and nested references, with offsets relative to this
  /// definition's origin (0).
  final List<CompoundClipMember> members;

  /// `max(0, max(member.endMs))` — the origin stays at 0.
  final int envelopeDurationMs;
  final Map<String, Object?> metadata;

  /// Envelope duration of [members], treating the definition origin as 0.
  static int envelopeOf(Iterable<CompoundClipMember> members) {
    var end = 0;
    for (final member in members) {
      if (member.endMs > end) end = member.endMs;
    }
    return end;
  }

  factory CompoundClipDefinition.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CompoundClipDefinition(
      id: _asString(map['id']),
      name: _asString(map['name']),
      members: [
        for (final item in _asMapList(map['members'], 'members'))
          CompoundClipMember.fromJson(item),
      ],
      revision: _asInt(map['revision'], defaultValue: 1),
      metadata: _asMetadata(map['metadata']),
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': compoundClipSchemaVersion,
    'id': id,
    'name': name,
    'revision': revision,
    'envelopeDurationMs': envelopeDurationMs,
    'members': [for (final member in members) member.toJson()],
    'metadata': _metadataJson(metadata),
  };

  String toCanonicalJson() => canonicalize(toJson());
  String get canonicalJson => toCanonicalJson();
  String get canonicalHash => _hash(toJson());

  CompoundClipDefinition copyWith({
    String? id,
    String? name,
    List<CompoundClipMember>? members,
    int? revision,
    Map<String, Object?>? metadata,
  }) => CompoundClipDefinition(
    id: id ?? this.id,
    name: name ?? this.name,
    members: members ?? this.members,
    revision: revision ?? this.revision,
    metadata: metadata ?? this.metadata,
  );

  @override
  bool operator ==(Object other) =>
      other is CompoundClipDefinition && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Recorded when a step-in edit shortens a definition past an instance trim.
final class CompoundClipTrimWarning {
  const CompoundClipTrimWarning({
    required this.instanceId,
    required this.compoundClipId,
    required this.previousSourceInMs,
    required this.previousSourceOutMs,
    required this.sourceInMs,
    required this.sourceOutMs,
    required this.previousEnvelopeDurationMs,
    required this.envelopeDurationMs,
    this.code = CompoundClipCodes.sourceClamped,
  });

  final String instanceId, compoundClipId, code;
  final int previousSourceInMs,
      previousSourceOutMs,
      sourceInMs,
      sourceOutMs,
      previousEnvelopeDurationMs,
      envelopeDurationMs;

  Map<String, Object?> toJson() => {
    'code': code,
    'instanceId': instanceId,
    'compoundClipId': compoundClipId,
    'previousSourceInMs': previousSourceInMs,
    'previousSourceOutMs': previousSourceOutMs,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'previousEnvelopeDurationMs': previousEnvelopeDurationMs,
    'envelopeDurationMs': envelopeDurationMs,
  };
}

/// Result of packing a parent-timeline selection into a compound clip.
final class CompoundClipPackResult {
  CompoundClipPackResult({
    required this.manager,
    required this.definition,
    required this.instance,
    required this.anchorStartMs,
  });

  final CompoundClipManager manager;
  final CompoundClipDefinition definition;
  final NestedTimelineRef instance;
  final int anchorStartMs;
}

/// Result of a step-in edit that was propagated to every referencing instance.
final class CompoundClipPropagateResult {
  CompoundClipPropagateResult({
    required this.manager,
    required this.definition,
    required List<NestedTimelineRef> affectedInstances,
    required List<CompoundClipTrimWarning> warnings,
  }) : affectedInstances = List.unmodifiable(affectedInstances),
       warnings = List.unmodifiable(warnings);

  final CompoundClipManager manager;
  final CompoundClipDefinition definition;
  final List<NestedTimelineRef> affectedInstances;
  final List<CompoundClipTrimWarning> warnings;
}

/// Result of decomposing a [NestedTimelineRef] back onto the parent timeline.
final class CompoundClipDecomposeResult {
  CompoundClipDecomposeResult({
    required this.manager,
    required this.instanceId,
    required List<CompoundClipMember> expandedItems,
    required this.recursive,
  }) : expandedItems = List.unmodifiable(expandedItems);

  final CompoundClipManager manager;
  final String instanceId;
  final List<CompoundClipMember> expandedItems;
  final bool recursive;
}

/// Immutable compound-clip registry plus one parent timeline.
final class CompoundClipManager {
  static const defaultMaxNestingDepth = 8;

  CompoundClipManager({
    int maxNestingDepth = defaultMaxNestingDepth,
    List<CompoundClipDefinition> definitions = const [],
    List<CompoundClipMember> timeline = const [],
  }) : this._(
         maxNestingDepth: maxNestingDepth,
         definitions: _indexDefinitions(definitions),
         timeline: List.unmodifiable(timeline),
       );

  CompoundClipManager._({
    required this.maxNestingDepth,
    required Map<String, CompoundClipDefinition> definitions,
    required List<CompoundClipMember> timeline,
  }) : definitions = Map.unmodifiable(definitions),
       timeline = List.unmodifiable(timeline) {
    if (maxNestingDepth < 1) {
      throw const CompoundClipException(
        CompoundClipCodes.invalidDepth,
        message: 'maxNestingDepth must be >= 1',
      );
    }
    _validateUniqueMembers(this.timeline, scope: 'timeline');
    _validateGraph();
  }

  final int maxNestingDepth;
  final Map<String, CompoundClipDefinition> definitions;
  final List<CompoundClipMember> timeline;

  /// Definitions in deterministic id order.
  List<CompoundClipDefinition> get definitionList {
    final ids = definitions.keys.toList()..sort();
    return [for (final id in ids) definitions[id]!];
  }

  CompoundClipDefinition? definitionById(String id) => definitions[id];

  /// Locate a nested instance on the parent timeline or inside a definition.
  NestedTimelineRef? instanceById(String instanceId) {
    for (final item in timeline) {
      if (item is NestedTimelineRef && item.instanceId == instanceId) {
        return item;
      }
    }
    for (final def in definitions.values) {
      for (final member in def.members) {
        if (member is NestedTimelineRef && member.instanceId == instanceId) {
          return member;
        }
      }
    }
    return null;
  }

  factory CompoundClipManager.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CompoundClipManager(
      maxNestingDepth: _asInt(
        map['maxNestingDepth'],
        defaultValue: defaultMaxNestingDepth,
      ),
      definitions: [
        for (final item in _asMapList(map['definitions'], 'definitions'))
          CompoundClipDefinition.fromJson(item),
      ],
      timeline: [
        for (final item in _asMapList(map['timeline'], 'timeline'))
          CompoundClipMember.fromJson(item),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': compoundClipSchemaVersion,
    'maxNestingDepth': maxNestingDepth,
    'definitions': [for (final def in definitionList) def.toJson()],
    'timeline': [for (final item in timeline) item.toJson()],
  };

  String toCanonicalJson() => canonicalize(toJson());
  String get canonicalJson => toCanonicalJson();
  String get canonicalHash => _hash(toJson());

  /// Replace the parent timeline (validates ids, cycles, and depth).
  CompoundClipManager withTimeline(List<CompoundClipMember> timeline) =>
      CompoundClipManager._(
        maxNestingDepth: maxNestingDepth,
        definitions: definitions,
        timeline: List.unmodifiable(timeline),
      );

  /// Register (or replace) a definition and re-validate the graph.
  CompoundClipManager register(CompoundClipDefinition definition) {
    final next = Map<String, CompoundClipDefinition>.from(definitions);
    next[definition.id] = definition;
    return CompoundClipManager._(
      maxNestingDepth: maxNestingDepth,
      definitions: next,
      timeline: timeline,
    );
  }

  /// Pack the selected parent-timeline members into a reusable definition
  /// and replace them with a single [NestedTimelineRef] at the selection
  /// anchor (`min(startMs)`).
  CompoundClipPackResult pack({
    required Iterable<String> itemIds,
    required String definitionId,
    required String name,
    String? instanceId,
    String? placementTrackId,
    Map<String, Object?> metadata = const {},
    int revision = 1,
  }) {
    final selectedIds = [...itemIds];
    if (selectedIds.isEmpty) {
      throw const CompoundClipException(CompoundClipCodes.emptySelection);
    }
    if (selectedIds.toSet().length != selectedIds.length) {
      throw const CompoundClipException(
        CompoundClipCodes.duplicateId,
        path: 'pack',
      );
    }
    if (definitions.containsKey(definitionId)) {
      throw CompoundClipException(
        CompoundClipCodes.duplicateId,
        path: definitionId,
        message: 'definition already exists',
      );
    }

    final byId = <String, CompoundClipMember>{
      for (final item in timeline) item.id: item,
    };
    final selected = <CompoundClipMember>[];
    for (final id in selectedIds) {
      final item = byId[id];
      if (item == null) {
        throw CompoundClipException(CompoundClipCodes.memberNotFound, path: id);
      }
      selected.add(item);
    }

    final ordered = _sortedMembers(selected);
    final anchor = ordered.first.startMs;
    var maxEnd = anchor;
    for (final item in ordered) {
      if (item.endMs > maxEnd) maxEnd = item.endMs;
    }
    final envelope = maxEnd - anchor;
    if (envelope <= 0) {
      throw CompoundClipException(
        CompoundClipCodes.invalidDuration,
        path: definitionId,
        message: 'selection envelope must be > 0',
      );
    }

    final children = [for (final item in ordered) _shifted(item, -anchor)];
    final definition = CompoundClipDefinition(
      id: definitionId,
      name: name,
      members: children,
      revision: revision,
      metadata: metadata,
    );

    final resolvedInstanceId = instanceId ?? '$definitionId:instance';
    _validateId(resolvedInstanceId, field: 'instanceId');
    if (byId.containsKey(resolvedInstanceId) &&
        !selectedIds.contains(resolvedInstanceId)) {
      throw CompoundClipException(
        CompoundClipCodes.duplicateId,
        path: resolvedInstanceId,
      );
    }

    final instance = NestedTimelineRef(
      instanceId: resolvedInstanceId,
      compoundClipId: definitionId,
      timelineStartMs: anchor,
      trackId: placementTrackId ?? ordered.first.trackId,
      sourceInMs: 0,
      sourceOutMs: envelope,
      syncedRevision: definition.revision,
    );

    final remaining = [
      for (final item in timeline)
        if (!selectedIds.contains(item.id)) item,
      instance,
    ];

    final manager = CompoundClipManager._(
      maxNestingDepth: maxNestingDepth,
      definitions: {...definitions, definitionId: definition},
      timeline: _sortedMembers(remaining),
    );
    return CompoundClipPackResult(
      manager: manager,
      definition: definition,
      instance: instance,
      anchorStartMs: anchor,
    );
  }

  /// Place an additional independent instance of [compoundClipId].
  CompoundClipManager instantiate({
    required String compoundClipId,
    required String instanceId,
    required int timelineStartMs,
    required String trackId,
    int sourceInMs = 0,
    int? sourceOutMs,
    Map<String, Object?> metadata = const {},
  }) {
    final definition = definitions[compoundClipId];
    if (definition == null) {
      throw CompoundClipException(
        CompoundClipCodes.notFound,
        path: compoundClipId,
      );
    }
    if (instanceById(instanceId) != null ||
        timeline.any((item) => item.id == instanceId)) {
      throw CompoundClipException(
        CompoundClipCodes.duplicateId,
        path: instanceId,
      );
    }
    final out = sourceOutMs ?? definition.envelopeDurationMs;
    if (out > definition.envelopeDurationMs) {
      throw CompoundClipException(
        CompoundClipCodes.invalidRange,
        path: instanceId,
        message:
            'sourceOutMs $out exceeds envelope ${definition.envelopeDurationMs}',
      );
    }
    final instance = NestedTimelineRef(
      instanceId: instanceId,
      compoundClipId: compoundClipId,
      timelineStartMs: timelineStartMs,
      trackId: trackId,
      sourceInMs: sourceInMs,
      sourceOutMs: out,
      syncedRevision: definition.revision,
      metadata: metadata,
    );
    return CompoundClipManager._(
      maxNestingDepth: maxNestingDepth,
      definitions: definitions,
      timeline: _sortedMembers([...timeline, instance]),
    );
  }

  /// Replace the members of [compoundClipId], bump [CompoundClipDefinition.revision],
  /// and propagate the new revision / envelope to every referencing instance.
  CompoundClipPropagateResult stepInEdit({
    required String compoundClipId,
    required List<CompoundClipMember> members,
    String? name,
    Map<String, Object?>? metadata,
  }) {
    final current = definitions[compoundClipId];
    if (current == null) {
      throw CompoundClipException(
        CompoundClipCodes.notFound,
        path: compoundClipId,
      );
    }
    final updated = current.copyWith(
      members: members,
      name: name,
      metadata: metadata,
      revision: current.revision + 1,
    );
    if (updated.canonicalHash ==
        current.copyWith(revision: updated.revision).canonicalHash) {
      // Only the revision would change — treat as a no-op and keep revision.
      return CompoundClipPropagateResult(
        manager: this,
        definition: current,
        affectedInstances: _instancesOf(compoundClipId),
        warnings: const [],
      );
    }
    return _propagate(updated);
  }

  /// Convenience step-in: append [member] to the definition.
  CompoundClipPropagateResult addMember({
    required String compoundClipId,
    required CompoundClipMember member,
  }) {
    final current = _requireDef(compoundClipId);
    return stepInEdit(
      compoundClipId: compoundClipId,
      members: [...current.members, member],
    );
  }

  /// Convenience step-in: drop members whose ids are in [memberIds].
  CompoundClipPropagateResult removeMembers({
    required String compoundClipId,
    required Iterable<String> memberIds,
  }) {
    final current = _requireDef(compoundClipId);
    final drop = memberIds.toSet();
    final next = [
      for (final member in current.members)
        if (!drop.contains(member.id)) member,
    ];
    if (next.length == current.members.length) {
      throw CompoundClipException(
        CompoundClipCodes.memberNotFound,
        path: compoundClipId,
      );
    }
    return stepInEdit(compoundClipId: compoundClipId, members: next);
  }

  /// Convenience step-in: replace a single member (including relative offset).
  CompoundClipPropagateResult updateMember({
    required String compoundClipId,
    required CompoundClipMember member,
  }) {
    final current = _requireDef(compoundClipId);
    final next = <CompoundClipMember>[];
    var found = false;
    for (final existing in current.members) {
      if (existing.id == member.id) {
        next.add(member);
        found = true;
      } else {
        next.add(existing);
      }
    }
    if (!found) {
      throw CompoundClipException(
        CompoundClipCodes.memberNotFound,
        path: '$compoundClipId/${member.id}',
      );
    }
    return stepInEdit(compoundClipId: compoundClipId, members: next);
  }

  /// Expand [instanceId] in place on the parent timeline.
  ///
  /// Children are placed at `timelineStartMs - sourceInMs` (plus any
  /// window clip to `[sourceInMs, sourceOutMs)`). Nested references among
  /// the children stay as [NestedTimelineRef]s unless [recursive] is true.
  CompoundClipDecomposeResult decomposeInPlace({
    required String instanceId,
    bool recursive = false,
  }) {
    final index = timeline.indexWhere(
      (item) => item is NestedTimelineRef && item.instanceId == instanceId,
    );
    if (index < 0) {
      throw CompoundClipException(
        CompoundClipCodes.instanceNotFound,
        path: instanceId,
      );
    }
    final instance = timeline[index] as NestedTimelineRef;
    var expanded = _expandInstance(instance);
    if (recursive) {
      expanded = _expandRecursive(expanded);
    }
    final next = <CompoundClipMember>[
      for (var i = 0; i < timeline.length; i++)
        if (i != index) timeline[i],
      ...expanded,
    ];
    final manager = CompoundClipManager._(
      maxNestingDepth: maxNestingDepth,
      definitions: definitions,
      timeline: _sortedMembers(next),
    );
    return CompoundClipDecomposeResult(
      manager: manager,
      instanceId: instanceId,
      expandedItems: _sortedMembers(expanded),
      recursive: recursive,
    );
  }

  CompoundClipDefinition _requireDef(String id) {
    final def = definitions[id];
    if (def == null) {
      throw CompoundClipException(CompoundClipCodes.notFound, path: id);
    }
    return def;
  }

  List<NestedTimelineRef> _instancesOf(String compoundClipId) => [
    for (final item in _allRefs())
      if (item.compoundClipId == compoundClipId) item,
  ];

  Iterable<NestedTimelineRef> _allRefs() sync* {
    for (final item in timeline) {
      if (item is NestedTimelineRef) yield item;
    }
    for (final def in definitions.values) {
      for (final member in def.members) {
        if (member is NestedTimelineRef) yield member;
      }
    }
  }

  CompoundClipPropagateResult _propagate(CompoundClipDefinition updated) {
    var defs = Map<String, CompoundClipDefinition>.from(definitions);
    defs[updated.id] = updated;
    var currentTimeline = timeline;
    final bumped = <String>{updated.id};
    var dirty = {updated.id};
    final warnings = <CompoundClipTrimWarning>[];
    final seenWarningKeys = <String>{};

    NestedTimelineRef syncRef(NestedTimelineRef ref) {
      final def = defs[ref.compoundClipId];
      if (def == null) {
        throw CompoundClipException(
          CompoundClipCodes.notFound,
          path: ref.compoundClipId,
        );
      }
      final previousIn = ref.sourceInMs;
      final previousOut = ref.sourceOutMs;
      final previousEnvelope = /* best-effort: previous known envelope */
          definitions[ref.compoundClipId]?.envelopeDurationMs ??
          def.envelopeDurationMs;
      var inMs = previousIn;
      var outMs = previousOut;
      if (outMs > def.envelopeDurationMs) {
        outMs = def.envelopeDurationMs;
      }
      if (inMs > outMs) inMs = outMs;
      if (inMs < 0) inMs = 0;
      final next = NestedTimelineRef._clamped(
        instanceId: ref.instanceId,
        compoundClipId: ref.compoundClipId,
        timelineStartMs: ref.timelineStartMs,
        trackId: ref.trackId,
        sourceInMs: inMs,
        sourceOutMs: outMs,
        syncedRevision: def.revision,
        metadata: ref.metadata,
      );
      if (inMs != previousIn || outMs != previousOut) {
        final key = '${ref.instanceId}:$previousIn:$previousOut:$inMs:$outMs';
        if (seenWarningKeys.add(key)) {
          warnings.add(
            CompoundClipTrimWarning(
              instanceId: ref.instanceId,
              compoundClipId: ref.compoundClipId,
              previousSourceInMs: previousIn,
              previousSourceOutMs: previousOut,
              sourceInMs: inMs,
              sourceOutMs: outMs,
              previousEnvelopeDurationMs: previousEnvelope,
              envelopeDurationMs: def.envelopeDurationMs,
            ),
          );
        }
      }
      return next;
    }

    List<CompoundClipMember> syncMembers(List<CompoundClipMember> members) => [
      for (final member in members)
        if (member is NestedTimelineRef) syncRef(member) else member,
    ];

    while (dirty.isNotEmpty) {
      dirty = <String>{};
      currentTimeline = syncMembers(currentTimeline);
      for (final id in defs.keys.toList()..sort()) {
        final def = defs[id]!;
        final newMembers = syncMembers(def.members);
        final newEnvelope = CompoundClipDefinition.envelopeOf(newMembers);
        final membersChanged = !_sameMembers(def.members, newMembers);
        final envelopeChanged = newEnvelope != def.envelopeDurationMs;
        if (!membersChanged && !envelopeChanged) continue;
        var revision = def.revision;
        if (bumped.add(id)) {
          revision += 1;
          dirty.add(id);
        } else if (envelopeChanged) {
          dirty.add(id);
        }
        defs[id] = def.copyWith(members: newMembers, revision: revision);
      }
    }

    final manager = CompoundClipManager._(
      maxNestingDepth: maxNestingDepth,
      definitions: defs,
      timeline: _sortedMembers(currentTimeline),
    );
    return CompoundClipPropagateResult(
      manager: manager,
      definition: manager.definitions[updated.id]!,
      affectedInstances: manager._instancesOf(updated.id),
      warnings: warnings,
    );
  }

  List<CompoundClipMember> _expandInstance(NestedTimelineRef instance) {
    final def = definitions[instance.compoundClipId];
    if (def == null) {
      throw CompoundClipException(
        CompoundClipCodes.notFound,
        path: instance.compoundClipId,
      );
    }
    final expanded = <CompoundClipMember>[];
    for (final member in def.members) {
      final clipped = _clipToInstanceWindow(member, instance);
      if (clipped != null) expanded.add(clipped);
    }
    return expanded;
  }

  List<CompoundClipMember> _expandRecursive(List<CompoundClipMember> items) {
    var current = items;
    while (true) {
      final next = <CompoundClipMember>[];
      var expandedAny = false;
      for (final item in current) {
        if (item is NestedTimelineRef) {
          next.addAll(_expandInstance(item));
          expandedAny = true;
        } else {
          next.add(item);
        }
      }
      if (!expandedAny) return next;
      current = next;
    }
  }

  CompoundClipMember? _clipToInstanceWindow(
    CompoundClipMember member,
    NestedTimelineRef instance,
  ) {
    final visStart = math.max(member.startMs, instance.sourceInMs);
    final visEnd = math.min(member.endMs, instance.sourceOutMs);
    if (visStart >= visEnd) return null;
    final parentStart =
        instance.timelineStartMs + (visStart - instance.sourceInMs);
    final newId = deriveMemberId(
      instanceId: instance.instanceId,
      sourceId: member.id,
    );
    if (member is TimelineClip) {
      final headTrim = visStart - member.startMs;
      return member.copyWith(
        id: newId,
        startMs: parentStart,
        durationMs: visEnd - visStart,
        sourceOffsetMs: member.sourceOffsetMs + headTrim,
      );
    }
    if (member is NestedTimelineRef) {
      final into = visStart - member.startMs;
      final newSourceIn = member.sourceInMs + into;
      final newSourceOut = newSourceIn + (visEnd - visStart);
      return member.copyWith(
        instanceId: newId,
        timelineStartMs: parentStart,
        sourceInMs: newSourceIn,
        sourceOutMs: newSourceOut,
        allowZeroDuration: newSourceOut == newSourceIn,
      );
    }
    return null;
  }

  void _validateGraph() {
    for (final def in definitions.values) {
      for (final member in def.members) {
        if (member is NestedTimelineRef &&
            !definitions.containsKey(member.compoundClipId)) {
          throw CompoundClipException(
            CompoundClipCodes.notFound,
            path: member.compoundClipId,
          );
        }
      }
    }
    for (final item in timeline) {
      if (item is NestedTimelineRef &&
          !definitions.containsKey(item.compoundClipId)) {
        throw CompoundClipException(
          CompoundClipCodes.notFound,
          path: item.compoundClipId,
        );
      }
    }
    _assertNoCycles();
    _assertDepthLimit();
  }

  void _assertNoCycles() {
    final visiting = <String>{};
    final visited = <String>{};
    final stack = <String>[];

    void walk(String id) {
      if (visiting.contains(id)) {
        final start = stack.indexOf(id);
        final cycle = [...stack.sublist(start), id];
        throw CompoundClipException(
          CompoundClipCodes.cycleDetected,
          path: cycle.join(' -> '),
          cyclePath: cycle,
          message: 'cycle detected',
        );
      }
      if (visited.contains(id)) return;
      visiting.add(id);
      stack.add(id);
      final def = definitions[id];
      if (def != null) {
        for (final member in def.members) {
          if (member is NestedTimelineRef) {
            walk(member.compoundClipId);
          }
        }
      }
      stack.removeLast();
      visiting.remove(id);
      visited.add(id);
    }

    final ids = definitions.keys.toList()..sort();
    for (final id in ids) {
      walk(id);
    }
  }

  void _assertDepthLimit() {
    final memo = <String, int>{};

    int depthOf(String id) {
      final cached = memo[id];
      if (cached != null) return cached;
      final def = definitions[id];
      var depth = 1;
      if (def != null) {
        for (final member in def.members) {
          if (member is NestedTimelineRef) {
            final child = depthOf(member.compoundClipId) + 1;
            if (child > depth) depth = child;
          }
        }
      }
      return memo[id] = depth;
    }

    final ids = definitions.keys.toList()..sort();
    for (final id in ids) {
      final depth = depthOf(id);
      if (depth > maxNestingDepth) {
        throw CompoundClipException(
          CompoundClipCodes.maxDepthExceeded,
          path: id,
          depth: depth,
          maxDepth: maxNestingDepth,
          message:
              'nesting depth $depth exceeds maxNestingDepth $maxNestingDepth',
        );
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CompoundClipManager && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Deterministic child id derived from an instance and the source member id.
///
/// Uses `$instanceId:$sourceId` when that string is a legal document id,
/// otherwise a stable `d` + SHA-256 prefix.
String deriveMemberId({required String instanceId, required String sourceId}) {
  final raw = '$instanceId:$sourceId';
  if (_idPattern.hasMatch(raw)) return raw;
  final digest = sha256.convert(utf8.encode(raw)).toString();
  return 'd${digest.substring(0, 24)}';
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw CompoundClipException(
      CompoundClipCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateUniqueMembers(
  Iterable<CompoundClipMember> members, {
  required String scope,
}) {
  final seen = <String>{};
  for (final member in members) {
    if (!seen.add(member.id)) {
      throw CompoundClipException(
        CompoundClipCodes.duplicateId,
        path: '$scope/${member.id}',
      );
    }
  }
}

Map<String, CompoundClipDefinition> _indexDefinitions(
  Iterable<CompoundClipDefinition> definitions,
) {
  final map = <String, CompoundClipDefinition>{};
  for (final def in definitions) {
    if (map.containsKey(def.id)) {
      throw CompoundClipException(CompoundClipCodes.duplicateId, path: def.id);
    }
    map[def.id] = def;
  }
  return map;
}

CompoundClipMember _shifted(CompoundClipMember member, int deltaMs) {
  if (member is TimelineClip) {
    return member.copyWith(startMs: member.startMs + deltaMs);
  }
  if (member is NestedTimelineRef) {
    return member.copyWith(timelineStartMs: member.timelineStartMs + deltaMs);
  }
  return member;
}

List<CompoundClipMember> _sortedMembers(Iterable<CompoundClipMember> members) {
  final list = [...members];
  list.sort((a, b) {
    final byStart = a.startMs.compareTo(b.startMs);
    if (byStart != 0) return byStart;
    final byTrack = a.trackId.compareTo(b.trackId);
    if (byTrack != 0) return byTrack;
    return a.id.compareTo(b.id);
  });
  return List.unmodifiable(list);
}

bool _sameMembers(List<CompoundClipMember> a, List<CompoundClipMember> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].canonicalHash != b[i].canonicalHash) return false;
  }
  return true;
}

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

int _asInt(Object? value, {int defaultValue = 0}) {
  if (value == null) return defaultValue;
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw FormatException('expected an integer, got $value');
}

String _asString(Object? value, {String defaultValue = ''}) {
  if (value == null) return defaultValue;
  if (value is String) return value;
  return value.toString();
}

String? _asStringOrNull(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

Map<String, Object?> _asMetadata(Object? value) {
  if (value == null) return const {};
  if (value is Map) return _freezeMetadata(_asStringKeyed(value));
  throw FormatException('expected a metadata object, got $value');
}

Map<String, Object?> _freezeMetadata(Map<String, Object?> metadata) {
  if (metadata.isEmpty) return const {};
  return Map.unmodifiable(
    jsonDecode(jsonEncode(metadata)) as Map<String, dynamic>,
  );
}

Map<String, Object?> _metadataJson(Map<String, Object?> metadata) => {
  for (final entry in metadata.entries) entry.key: entry.value,
};

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw FormatException('$field must be a list');
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw FormatException('$field entries must be objects, got $item'),
  ];
}
