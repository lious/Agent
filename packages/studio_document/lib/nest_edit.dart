part of 'edit_algebra.dart';

const compoundExternalLink = 'COMPOUND_EXTERNAL_LINK';
const nestSpeedCurveLengthChangeUnsupported =
    'NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED';

/// Create a child sequence and replace the selection's bounding interval
/// with a pinned nest clip. External AV links must be unlinked first or
/// included in full; this does not silently break sync.
final class MakeCompound extends EditOperation {
  const MakeCompound(this.clipIds, this.newSequenceId, this.name);
  final List<String> clipIds;
  final String newSequenceId, name;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'makeCompound',
    'clipIds': clipIds,
    'newSequenceId': newSequenceId,
    'name': name,
  };
}

ProjectDocument _makeCompound(
  ProjectDocument before,
  MakeCompound operation,
  VersionAllocator version,
  IdAllocator newId,
) {
  requireId(operation.newSequenceId);
  if (operation.clipIds.isEmpty) {
    throw const StudioException('CLIP_NOT_FOUND', 'makeCompound');
  }
  for (final id in operation.clipIds) {
    requireId(id);
  }
  if (operation.clipIds.toSet().length != operation.clipIds.length) {
    throw const StudioException('DUPLICATE_ID', 'makeCompound');
  }

  final d = before.toJson();
  if ((d['sequences'] as List).any((s) => s['id'] == operation.newSequenceId)) {
    throw StudioException('DUPLICATE_ID', operation.newSequenceId);
  }

  final located = <String, ({Map sequence, Map track, Map clip})>{};
  for (final sequence in d['sequences'] as List) {
    for (final track in sequence['tracks'] as List) {
      if (track['locked'] == true) {
        for (final item in track['items'] as List) {
          if (operation.clipIds.contains(item['id'])) {
            throw const StudioException('FIELD_LOCKED');
          }
        }
      }
      for (final item in track['items'] as List) {
        if (operation.clipIds.contains(item['id'])) {
          if (item['source'] == null) {
            throw const StudioException('CLIP_NOT_FOUND', 'gap');
          }
          located[item['id'] as String] = (
            sequence: sequence as Map,
            track: track as Map,
            clip: item as Map,
          );
        }
      }
    }
  }
  for (final id in operation.clipIds) {
    if (!located.containsKey(id)) {
      throw StudioException('CLIP_NOT_FOUND', id);
    }
  }
  final hostIds = {for (final loc in located.values) loc.sequence['id']};
  if (hostIds.length != 1) {
    throw const StudioException('COMPOUND_CROSS_SEQUENCE');
  }
  final host = located.values.first.sequence;
  final groups = d['linkGroups'] as List;

  // External links must be unlinked or entirely included. Do not mark
  // allowOutOfSync or drop a partner.
  for (final loc in located.values) {
    final gid = loc.clip['linkGroupId'];
    if (gid == null) continue;
    final group = groups.cast<Map>().where((g) => g['id'] == gid);
    if (group.isEmpty) throw StudioException('REF_NOT_FOUND', gid as String);
    final members = [
      for (final m in group.single['members'] as List) m['clipId'] as String,
    ];
    if (!members.every(operation.clipIds.contains)) {
      throw StudioException(compoundExternalLink, gid as String);
    }
  }

  Q startOf(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q durationOf(Map c) => Q.fromJson(c['timelineRange']['duration']);
  Q endOf(Map c) => startOf(c) + durationOf(c);

  var boundStart = startOf(located.values.first.clip);
  var boundEnd = endOf(located.values.first.clip);
  for (final loc in located.values) {
    if (startOf(loc.clip) < boundStart) boundStart = startOf(loc.clip);
    if (endOf(loc.clip) > boundEnd) boundEnd = endOf(loc.clip);
  }
  final span = boundEnd - boundStart;
  if (span <= Q.of(0)) throw const StudioException('INVALID_RANGE');

  final participating = <String, Map>{};
  for (final loc in located.values) {
    participating[loc.track['id'] as String] = loc.track;
  }

  // Unselected items inside the bounding interval on a participating track
  // would collide with the nest.
  for (final track in participating.values) {
    for (final item in track['items'] as List) {
      if (operation.clipIds.contains(item['id'])) continue;
      if (item['source'] == null) continue;
      final s = startOf(item as Map), e = endOf(item);
      if (s < boundEnd && e > boundStart) {
        throw const StudioException('COLLISION', 'makeCompound');
      }
    }
  }

  if ((d['transitions'] as List).isNotEmpty || hasLumaWipeEffects(d)) {
    throw const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
  }

  final childVersion = version(operation.newSequenceId);
  final childTracks = <Map<String, dynamic>>[];
  var trackOrder = 0;
  final nestByKind = <String, Map<String, dynamic>>{};
  final parentNests = <({Map track, Map nest})>[];

  final sortedTracks = participating.values.toList()
    ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

  for (final parentTrack in sortedTracks) {
    final childTrackId = newId();
    final moved = [
      for (final loc in located.values)
        if (loc.track['id'] == parentTrack['id'])
          jsonDecode(jsonEncode(loc.clip)) as Map<String, dynamic>,
    ]..sort((a, b) => startOf(a).compareTo(startOf(b)));
    for (final clip in moved) {
      clip['trackId'] = childTrackId;
      clip['timelineRange'] = {
        'start': (startOf(clip) - boundStart).toJson(),
        'duration': durationOf(clip).toJson(),
      };
      clip['version'] = version(clip['id']);
    }
    final items = <Map<String, dynamic>>[];
    var cursor = Q.of(0);
    void addGap(Q until) {
      if (until <= cursor) return;
      items.add({
        'id': newId(),
        'trackId': childTrackId,
        'timelineRange': {
          'start': cursor.toJson(),
          'duration': (until - cursor).toJson(),
        },
      });
      cursor = until;
    }

    for (final clip in moved) {
      addGap(startOf(clip));
      items.add(clip);
      cursor = endOf(clip);
    }
    addGap(span);

    final childTrack =
        jsonDecode(jsonEncode(parentTrack)) as Map<String, dynamic>;
    childTrack['id'] = childTrackId;
    childTrack['sequenceId'] = operation.newSequenceId;
    childTrack['order'] = trackOrder++;
    childTrack['items'] = items;
    childTracks.add(childTrack);

    final nestId = newId();
    final nest = <String, dynamic>{
      'id': nestId,
      'name': operation.name,
      'version': version(nestId),
      'trackId': parentTrack['id'],
      'enabled': true,
      'linkGroupId': null,
      'selectionGroupId': null,
      'shotId': null,
      'candidateId': null,
      'provenanceId': null,
      'lockedFields': <dynamic>[],
      'effectIds': <dynamic>[],
      'source': {
        'kind': 'sequence',
        'id': operation.newSequenceId,
        'version': childVersion,
        'streamId': null,
      },
      'sourceRange': {'start': Q.of(0).toJson(), 'duration': span.toJson()},
      'timelineRange': {
        'start': boundStart.toJson(),
        'duration': span.toJson(),
      },
      'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    };
    nestByKind[parentTrack['kind'] as String] = nest;
    parentNests.add((track: parentTrack, nest: nest));
  }

  final child = jsonDecode(jsonEncode(host)) as Map<String, dynamic>;
  child['id'] = operation.newSequenceId;
  child['name'] = operation.name;
  child['version'] = childVersion;
  child['duration'] = span.toJson();
  child['markerIds'] = <dynamic>[];
  child['tracks'] = childTracks;
  (d['sequences'] as List).add(child);

  for (final pair in parentNests) {
    final kept = <dynamic>[];
    for (final item in pair.track['items'] as List) {
      final id = item['id'];
      if (operation.clipIds.contains(id)) continue;
      if (item['source'] == null) {
        final s = startOf(item as Map), e = endOf(item);
        if (s >= boundStart && e <= boundEnd) continue;
      }
      kept.add(item);
    }
    kept.add(pair.nest);
    kept.sort((a, b) => startOf(a as Map).compareTo(startOf(b as Map)));
    final normalized = <dynamic>[];
    var cursor = Q.of(0);
    void addGap(Q until, String trackId) {
      if (until <= cursor) return;
      normalized.add({
        'id': newId(),
        'trackId': trackId,
        'timelineRange': {
          'start': cursor.toJson(),
          'duration': (until - cursor).toJson(),
        },
      });
      cursor = until;
    }

    for (final item in kept) {
      addGap(startOf(item as Map), pair.track['id'] as String);
      normalized.add(item);
      cursor = endOf(item);
    }
    final hostEnd = Q.fromJson(host['duration']);
    if (cursor < hostEnd && pair.track['kind'] != 'audio') {
      // Do not invent a tail gap past the existing sequence end unless
      // a hole remains before the current host duration.
    }
    // Fill only an interior hole before existing later content; if the last
    // kept item ends before hostEnd and there was already a trailing gap,
    // restore a tail gap only when the original track had one. Prefer
    // leaving duration to the sequence clock: if last item ends before
    // hostEnd, add an explicit tail gap so IMPLICIT_GAP is not raised.
    if (cursor < hostEnd) {
      addGap(hostEnd, pair.track['id'] as String);
    }
    pair.track['items'] = normalized;
  }

  // If both video and audio nest clips were created from a complete link,
  // link the parent nest pair so sync is not silently broken.
  if (nestByKind.containsKey('video') && nestByKind.containsKey('audio')) {
    final groupId = newId();
    final video = nestByKind['video']!;
    final audio = nestByKind['audio']!;
    video['linkGroupId'] = groupId;
    audio['linkGroupId'] = groupId;
    (d['linkGroups'] as List).add({
      'id': groupId,
      'anchorClipId': video['id'],
      'syncPolicy': 'preserve',
      'members': [
        {'clipId': video['id'], 'offset': Q.of(0).toJson()},
        {'clipId': audio['id'], 'offset': Q.of(0).toJson()},
      ],
    });
  }

  host['version'] = version(host['id']);

  // Refuse cycles and depth greater than 8 using the same graph the
  // 2.24 NestResolver already officialized.
  final edges = <String, List<NestEdge>>{};
  for (final sequence in d['sequences'] as List) {
    final id = sequence['id'] as String;
    edges[id] = [
      for (final track in sequence['tracks'] as List)
        for (final item in track['items'] as List)
          if (item['source'] != null && item['source']['kind'] == 'sequence')
            NestEdge(
              clipId: item['id'] as String,
              childSequenceId: item['source']['id'] as String,
              version: item['source']['version'] as String,
            ),
    ];
  }
  NestResolver(edges).validate(root: d['rootSequenceId'] as String);

  return ProjectDocument.fromJson(d);
}

const upgradePolicyUnsupported = 'UPGRADE_POLICY_UNSUPPORTED';
const upgradeRippleTracks = 'RIPPLE_TRACKS_REQUIRE_RIPPLE';

final _u64 = RegExp(r'^(0|[1-9][0-9]{0,18})$');

/// Retarget selected nest clips from a frozen [fromVersion] to the live
/// [toVersion]. If the child duration changes, [lengthPolicy] must be
/// fit, trim, or ripple. Other nests that still pin [fromVersion] are not
/// updated (no auto-follow).
final class UpgradeNest extends EditOperation {
  UpgradeNest(
    Iterable<String> clipIds,
    this.fromVersion,
    this.toVersion, {
    required this.lengthPolicy,
    Iterable<String> rippleTrackIds = const [],
  }) : clipIds = List.unmodifiable(clipIds.take(100001).toList()..sort()),
       rippleTrackIds = _optionalRippleTrackList(rippleTrackIds) ?? const [] {
    if (this.clipIds.isEmpty) {
      throw const StudioException('EMPTY_SELECTION');
    }
    if (this.clipIds.length > 100000) {
      throw const StudioException('SELECTION_LIMIT');
    }
    if (this.clipIds.toSet().length != this.clipIds.length) {
      throw const StudioException('DUPLICATE_SELECTION');
    }
    for (final id in this.clipIds) {
      requireId(id);
    }
    if (!_u64.hasMatch(fromVersion) || !_u64.hasMatch(toVersion)) {
      throw const StudioException('TIME_ENCODING', 'version');
    }
    if (lengthPolicy != 'fit' &&
        lengthPolicy != 'trim' &&
        lengthPolicy != 'ripple') {
      throw const StudioException(upgradePolicyUnsupported);
    }
    if (lengthPolicy != 'ripple' && this.rippleTrackIds.isNotEmpty) {
      throw const StudioException(upgradeRippleTracks);
    }
  }

  final List<String> clipIds;
  final String fromVersion, toVersion, lengthPolicy;
  final List<String> rippleTrackIds;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'upgradeNest',
    'clipIds': clipIds,
    'fromVersion': fromVersion,
    'toVersion': toVersion,
    'lengthPolicy': lengthPolicy,
    'rippleTrackIds': rippleTrackIds,
  };
}

ProjectDocument _upgradeNest(
  ProjectDocument before,
  UpgradeNest operation,
  VersionAllocator version,
  IdAllocator newId,
) {
  final d = before.toJson();
  Q startOf(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q durationOf(Map c) => Q.fromJson(c['timelineRange']['duration']);
  Q endOf(Map c) => startOf(c) + durationOf(c);

  final located = <String, ({Map sequence, Map track, Map clip})>{};
  for (final sequence in d['sequences'] as List) {
    for (final track in sequence['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (!operation.clipIds.contains(item['id'])) continue;
        if (item['source'] == null || item['source']['kind'] != 'sequence') {
          throw StudioException('CLIP_NOT_FOUND', item['id'] as String);
        }
        if (track['locked'] == true) {
          throw const StudioException('FIELD_LOCKED');
        }
        located[item['id'] as String] = (
          sequence: sequence as Map,
          track: track as Map,
          clip: item as Map,
        );
      }
    }
  }
  for (final id in operation.clipIds) {
    if (!located.containsKey(id)) {
      throw StudioException('CLIP_NOT_FOUND', id);
    }
  }

  final hostIds = {for (final loc in located.values) loc.sequence['id']};
  if (hostIds.length != 1) {
    throw const StudioException('COMPOUND_CROSS_SEQUENCE');
  }
  final host = located.values.first.sequence;
  if (host['id'] != d['rootSequenceId']) {
    throw const StudioException('FEATURE_NOT_IMPLEMENTED', 'upgradeNest.host');
  }

  final childIds = {
    for (final loc in located.values) loc.clip['source']['id'] as String,
  };
  if (childIds.length != 1) {
    throw const StudioException('COMPOUND_CROSS_SEQUENCE', 'child');
  }
  final childId = childIds.single;
  final children = [
    for (final s in d['sequences'] as List)
      if (s['id'] == childId) s as Map,
  ];
  if (children.length != 1) {
    throw StudioException('REF_NOT_FOUND', childId);
  }
  final child = children.single;
  if (child['version'] != operation.toVersion) {
    throw StudioException('SOURCE_VERSION_MISSING', operation.toVersion);
  }
  for (final loc in located.values) {
    final pin = loc.clip['source'];
    if (pin['id'] != childId || pin['version'] != operation.fromVersion) {
      throw StudioException('SOURCE_VERSION_MISSING', operation.fromVersion);
    }
  }

  final groups = d['linkGroups'] as List;
  for (final loc in located.values) {
    final gid = loc.clip['linkGroupId'];
    if (gid == null) continue;
    final group = groups.cast<Map>().where((g) => g['id'] == gid);
    if (group.isEmpty) throw StudioException('REF_NOT_FOUND', gid as String);
    final members = [
      for (final m in group.single['members'] as List) m['clipId'] as String,
    ];
    if (!members.every(operation.clipIds.contains)) {
      throw StudioException(compoundExternalLink, gid as String);
    }
  }

  if ((d['transitions'] as List).isNotEmpty || hasLumaWipeEffects(d)) {
    throw const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
  }

  final childDuration = Q.fromJson(child['duration']);
  if (childDuration <= Q.of(0)) {
    throw const StudioException('INVALID_RANGE', 'child');
  }

  final targets = <String>{
    for (final loc in located.values) loc.track['id'] as String,
  };
  final oldEnds = <String, Q>{
    for (final loc in located.values) loc.clip['id'] as String: endOf(loc.clip),
  };
  final oldDurations = <String, Q>{
    for (final loc in located.values)
      loc.clip['id'] as String: durationOf(loc.clip),
  };

  Set<String> ripple = targets;
  if (operation.lengthPolicy == 'ripple') {
    ripple = _resolveRippleTrackIds(
      tracks: host['tracks'] as List,
      targets: targets,
      explicit: operation.rippleTrackIds,
    );
    // Refuse a locked syncLock track that would have to move, except the
    // upgraded nest's own target tracks (those already checked FIELD_LOCKED).
    _requireRippleWritable(
      d: d,
      ripple: ripple,
      targets: targets,
      at: oldEnds.values.reduce((a, b) => a < b ? a : b),
      protected: operation.clipIds.toSet(),
    );
  }

  for (final loc in located.values) {
    final nest = loc.clip;
    final oldTimeline = oldDurations[nest['id'] as String]!;
    final oldStart = Q.fromJson(nest['sourceRange']['start']);
    final oldSource = Q.fromJson(nest['sourceRange']['duration']);
    final hasCurve = speedCurveMapForClip(d, nest) != null;
    final sameFullLength = oldStart == Q.of(0) && childDuration == oldSource;
    if (hasCurve) {
      if (!sameFullLength) {
        throw StudioException(
          nestSpeedCurveLengthChangeUnsupported,
          nest['id'] as String,
        );
      }
      // Full-length unchanged upgrade preserves sourceRange, timelineRange, timeMap and curve.
    } else if (!sameFullLength) {
      if (operation.lengthPolicy == 'fit') {
        if (oldTimeline <= Q.of(0)) {
          throw const StudioException('INVALID_RANGE');
        }
        nest['sourceRange'] = {
          'start': Q.of(0).toJson(),
          'duration': childDuration.toJson(),
        };
        nest['timeMap'] = {
          'kind': 'linear',
          'rate': (childDuration / oldTimeline).toJson(),
        };
        // timelineDuration stays.
      } else if (operation.lengthPolicy == 'trim') {
        final tm = nest['timeMap'];
        if (tm is! Map || tm['kind'] != 'linear') {
          throw const StudioException(upgradePolicyUnsupported);
        }
        final rate = Q.fromJson(tm['rate']);
        if (rate <= Q.of(0)) {
          throw const StudioException(upgradePolicyUnsupported);
        }
        final used = childDuration < oldSource ? childDuration : oldSource;
        nest['sourceRange'] = {
          'start': Q.of(0).toJson(),
          'duration': used.toJson(),
        };
        nest['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
        nest['timelineRange']['duration'] = (used / rate).toJson();
      } else {
        final tm = nest['timeMap'];
        if (tm is! Map || tm['kind'] != 'linear') {
          throw const StudioException(upgradePolicyUnsupported);
        }
        final rate = Q.fromJson(tm['rate']);
        if (rate <= Q.of(0)) {
          throw const StudioException(upgradePolicyUnsupported);
        }
        nest['sourceRange'] = {
          'start': Q.of(0).toJson(),
          'duration': childDuration.toJson(),
        };
        nest['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
        nest['timelineRange']['duration'] = (childDuration / rate).toJson();
      }
    }
    nest['source']['version'] = operation.toVersion;
    nest['version'] = version(nest['id'] as String);
  }

  if (operation.lengthPolicy == 'ripple') {
    for (final loc in located.values) {
      final id = loc.clip['id'] as String;
      final delta = durationOf(loc.clip) - oldDurations[id]!;
      if (delta == Q.of(0)) continue;
      _shiftRippleFrom(d, ripple, oldEnds[id]!, delta, {id}, version);
    }
  }

  void rebuildGaps(Map track) {
    final items = [for (final item in track['items'] as List) item as Map]
      ..sort((a, b) => startOf(a).compareTo(startOf(b)));
    final media = [
      for (final item in items)
        if (item['source'] != null) item,
    ];
    final normalized = <Map<String, dynamic>>[];
    var cursor = Q.of(0);
    void addGap(Q until) {
      if (until <= cursor) return;
      normalized.add({
        'id': newId(),
        'trackId': track['id'],
        'timelineRange': {
          'start': cursor.toJson(),
          'duration': (until - cursor).toJson(),
        },
      });
      cursor = until;
    }

    for (final item in media) {
      addGap(startOf(item));
      normalized.add(Map<String, dynamic>.from(item));
      cursor = endOf(item);
    }
    final hostEnd = Q.fromJson(host['duration']);
    if (cursor < hostEnd) addGap(hostEnd);
    track['items'] = normalized;
  }

  final touched = {
    ...targets,
    if (operation.lengthPolicy == 'ripple') ...ripple,
  };
  for (final track in host['tracks'] as List) {
    if (touched.contains(track['id'])) {
      rebuildGaps(track as Map);
    }
  }

  host['version'] = version(host['id'] as String);
  var covered = Q.of(0);
  for (final track in host['tracks'] as List) {
    for (final item in track['items'] as List) {
      final e = endOf(item as Map);
      if (e > covered) covered = e;
    }
  }
  host['duration'] = covered.toJson();

  final edges = <String, List<NestEdge>>{};
  for (final sequence in d['sequences'] as List) {
    final id = sequence['id'] as String;
    edges[id] = [
      for (final track in sequence['tracks'] as List)
        for (final item in track['items'] as List)
          if (item['source'] != null && item['source']['kind'] == 'sequence')
            NestEdge(
              clipId: item['id'] as String,
              childSequenceId: item['source']['id'] as String,
              version: item['source']['version'] as String,
            ),
    ];
  }
  NestResolver(edges).validate(root: d['rootSequenceId'] as String);

  final after = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(after);
  return after;
}

/// One compound clip on the entry path from the root toward the edited child.
/// [pinnedVersion] is the source version recorded when the user entered.
final class NestPathStep {
  const NestPathStep({required this.nestClipId, required this.pinnedVersion});

  final String nestClipId;
  final String pinnedVersion;

  Map<String, Object?> toJson() => {
    'nestClipId': nestClipId,
    'pinnedVersion': pinnedVersion,
  };
}

/// Per-layer length policy for a nest clip on the entry path.
/// When the pointed-to sequence duration did not change, [lengthPolicy] is
/// null and that layer must not rewrite timeline length.
final class NestLayerPolicy {
  const NestLayerPolicy({required this.nestClipId, this.lengthPolicy});

  final String nestClipId;
  final String? lengthPolicy;

  Map<String, Object?> toJson() => {
    'nestClipId': nestClipId,
    'lengthPolicy': lengthPolicy,
  };
}

/// Structural edit kind for PEC ②-c2-b1/b2 nested inner timeline writeback.
enum NestedStructuralEditKind {
  move,
  split,
  trimIn,
  trimOut,
  delete,
  rippleDelete,
  duplicate,
}

/// Describes an atomic in-child structural edit so [CommitNestedWriteback]
/// can synchronize top-level clip-owned effects and selection groups in the
/// same transaction.
final class NestedStructuralEdit {
  const NestedStructuralEdit({
    required this.clipId,
    required this.kind,
    this.rightClipId,
    this.duplicateClipId,
  });

  final String clipId;
  final NestedStructuralEditKind kind;
  final String? rightClipId;
  final String? duplicateClipId;

  Map<String, Object?> toJson() => {
    'clipId': clipId,
    'kind': kind.name,
    if (rightClipId != null) 'rightClipId': rightClipId,
    if (duplicateClipId != null) 'duplicateClipId': duplicateClipId,
  };
}

/// Persist an in-child edit into the project along the entry path (contract
/// §9). This is one command. It does not convert [openNested] into an edit
/// surface. Existing [UpgradeNest] still refuses a non-root host.
final class CommitNestedWriteback extends EditOperation {
  CommitNestedWriteback({
    required List<NestPathStep> entryPath,
    required Map<String, dynamic> editedChildSequence,
    required List<NestLayerPolicy> layerPolicies,
    Iterable<String> rippleTrackIds = const [],
    this.structuralEdit,
  }) : entryPath = List.unmodifiable(entryPath),
       editedChildSequence = Map<String, dynamic>.unmodifiable(
         jsonDecode(jsonEncode(editedChildSequence)) as Map<String, dynamic>,
       ),
       layerPolicies = List.unmodifiable(layerPolicies),
       rippleTrackIds = _optionalRippleTrackList(rippleTrackIds) ?? const [] {
    if (this.entryPath.isEmpty) {
      throw const StudioException('EMPTY_SELECTION', 'entryPath');
    }
    if (this.entryPath.length > NestResolver.maxDepth) {
      throw const StudioException(nestDepth, 'entryPath');
    }
    final seen = <String>{};
    for (final step in this.entryPath) {
      requireId(step.nestClipId);
      if (!_u64.hasMatch(step.pinnedVersion)) {
        throw const StudioException('TIME_ENCODING', 'pinnedVersion');
      }
      if (!seen.add(step.nestClipId)) {
        throw const StudioException('DUPLICATE_SELECTION', 'entryPath');
      }
    }
    final policyIds = <String>{};
    for (final layer in this.layerPolicies) {
      requireId(layer.nestClipId);
      if (!policyIds.add(layer.nestClipId)) {
        throw const StudioException('DUPLICATE_SELECTION', 'layerPolicies');
      }
      if (layer.lengthPolicy != null &&
          layer.lengthPolicy != 'fit' &&
          layer.lengthPolicy != 'trim' &&
          layer.lengthPolicy != 'ripple') {
        throw const StudioException(upgradePolicyUnsupported);
      }
    }
    for (final layer in this.layerPolicies) {
      if (!seen.contains(layer.nestClipId)) {
        throw StudioException('CLIP_NOT_FOUND', layer.nestClipId);
      }
    }
    if (this.rippleTrackIds.isNotEmpty) {
      final anyRipple = this.layerPolicies.any((l) => l.lengthPolicy == 'ripple');
      if (!anyRipple) {
        throw const StudioException(upgradeRippleTracks);
      }
    }
    final childId = this.editedChildSequence['id'];
    if (childId is! String) {
      throw const StudioException('REF_NOT_FOUND', 'editedChildSequence.id');
    }
    requireId(childId);
    if (structuralEdit != null) {
      requireId(structuralEdit!.clipId);
      if (structuralEdit!.rightClipId != null) {
        requireId(structuralEdit!.rightClipId!);
      }
    }
  }

  final List<NestPathStep> entryPath;
  final Map<String, dynamic> editedChildSequence;
  final List<NestLayerPolicy> layerPolicies;
  final List<String> rippleTrackIds;
  final NestedStructuralEdit? structuralEdit;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'commitNestedWriteback',
    'entryPath': [for (final s in entryPath) s.toJson()],
    'editedChildSequence': editedChildSequence,
    'layerPolicies': [for (final l in layerPolicies) l.toJson()],
    'rippleTrackIds': rippleTrackIds,
    if (structuralEdit != null) 'structuralEdit': structuralEdit!.toJson(),
  };
}

String? _policyFor(CommitNestedWriteback op, String nestClipId) {
  for (final layer in op.layerPolicies) {
    if (layer.nestClipId == nestClipId) return layer.lengthPolicy;
  }
  return null;
}

({Map sequence, Map track, Map clip}) _locateNestClip(
  Map<String, dynamic> d,
  String clipId,
) {
  for (final sequence in d['sequences'] as List) {
    for (final track in sequence['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['id'] != clipId) continue;
        if (item['source'] == null || item['source']['kind'] != 'sequence') {
          throw StudioException('CLIP_NOT_FOUND', clipId);
        }
        if (track['locked'] == true) {
          throw const StudioException('FIELD_LOCKED');
        }
        return (
          sequence: sequence as Map,
          track: track as Map,
          clip: item as Map,
        );
      }
    }
  }
  throw StudioException('CLIP_NOT_FOUND', clipId);
}

Map _sequenceOf(Map<String, dynamic> d, String id) {
  final found = [
    for (final s in d['sequences'] as List)
      if (s['id'] == id) s as Map,
  ];
  if (found.length != 1) throw StudioException('REF_NOT_FOUND', id);
  return found.single;
}

void _retainSequenceDefinition({
  required Map<String, dynamic> d,
  required Map sequence,
  required List<int> snapshotBytes,
  required String snapshotHash,
}) {
  final id = sequence['id'] as String;
  final version = sequence['version'] as String;
  final already = (d['retainedSources'] as List).any(
    (r) =>
        r['kind'] == 'sequence' && r['id'] == id && r['version'] == version,
  );
  if (already) return;

  final blobs = d['blobs'] as List;
  if (!blobs.any((b) => b['hash'] == snapshotHash)) {
    blobs.add({
      'hash': snapshotHash,
      'bytes': snapshotBytes.length.toString(),
      'mime': 'application/json',
      'role': 'snapshot',
      'packagePath': 'snapshots/${snapshotHash.substring(7)}',
    });
  }
  (d['retainedSources'] as List).add({
    'kind': 'sequence',
    'id': id,
    'version': version,
    'definitionBlobHash': snapshotHash,
    'dependencyBlobHashes': [
      for (final b in blobs)
        if (b['role'] == 'original') b['hash'] as String,
    ],
  });
}

void _applyNestLengthPolicy({
  required Map<String, dynamic> d,
  required Map nest,
  required Q childDuration,
  required Q oldTimeline,
  required bool durationChanged,
  required String? policy,
  required VersionAllocator version,
}) {
  if (!durationChanged) {
    if (policy != null) {
      throw const StudioException(upgradePolicyUnsupported, 'unchanged');
    }
    return;
  }
  if (speedCurveMapForClip(d, nest) != null) {
    throw StudioException(
      nestSpeedCurveLengthChangeUnsupported,
      nest['id'] as String,
    );
  }
  if (policy == null ||
      (policy != 'fit' && policy != 'trim' && policy != 'ripple')) {
    throw const StudioException(upgradePolicyUnsupported);
  }
  if (policy == 'fit') {
    if (oldTimeline <= Q.of(0)) {
      throw const StudioException('INVALID_RANGE');
    }
    nest['sourceRange'] = {
      'start': Q.of(0).toJson(),
      'duration': childDuration.toJson(),
    };
    nest['timeMap'] = {
      'kind': 'linear',
      'rate': (childDuration / oldTimeline).toJson(),
    };
  } else if (policy == 'trim') {
    final tm = nest['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear') {
      throw const StudioException(upgradePolicyUnsupported);
    }
    final rate = Q.fromJson(tm['rate']);
    if (rate <= Q.of(0)) {
      throw const StudioException(upgradePolicyUnsupported);
    }
    final oldSource = Q.fromJson(nest['sourceRange']['duration']);
    final used = childDuration < oldSource ? childDuration : oldSource;
    nest['sourceRange'] = {
      'start': Q.of(0).toJson(),
      'duration': used.toJson(),
    };
    nest['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
    nest['timelineRange']['duration'] = (used / rate).toJson();
  } else {
    final tm = nest['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear') {
      throw const StudioException(upgradePolicyUnsupported);
    }
    final rate = Q.fromJson(tm['rate']);
    if (rate <= Q.of(0)) {
      throw const StudioException(upgradePolicyUnsupported);
    }
    nest['sourceRange'] = {
      'start': Q.of(0).toJson(),
      'duration': childDuration.toJson(),
    };
    nest['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
    nest['timelineRange']['duration'] = (childDuration / rate).toJson();
  }
}

void _rebuildTrackGaps(
  Map host,
  Map track,
  IdAllocator newId,
) {
  Q startOf(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q durationOf(Map c) => Q.fromJson(c['timelineRange']['duration']);
  Q endOf(Map c) => startOf(c) + durationOf(c);
  final items = [for (final item in track['items'] as List) item as Map]
    ..sort((a, b) => startOf(a).compareTo(startOf(b)));
  final media = [
    for (final item in items)
      if (item['source'] != null) item,
  ];
  final normalized = <Map<String, dynamic>>[];
  var cursor = Q.of(0);
  void addGap(Q until) {
    if (until <= cursor) return;
    normalized.add({
      'id': newId(),
      'trackId': track['id'],
      'timelineRange': {
        'start': cursor.toJson(),
        'duration': (until - cursor).toJson(),
      },
    });
    cursor = until;
  }

  for (final item in media) {
    addGap(startOf(item));
    normalized.add(Map<String, dynamic>.from(item));
    cursor = endOf(item);
  }
  final hostEnd = Q.fromJson(host['duration']);
  if (cursor < hostEnd) addGap(hostEnd);
  track['items'] = normalized;
}

void _recomputeHostDuration(Map host) {
  Q endOf(Map c) =>
      Q.fromJson(c['timelineRange']['start']) +
      Q.fromJson(c['timelineRange']['duration']);
  var covered = Q.of(0);
  for (final track in host['tracks'] as List) {
    for (final item in track['items'] as List) {
      final e = endOf(item as Map);
      if (e > covered) covered = e;
    }
  }
  host['duration'] = covered.toJson();
}

ProjectDocument _commitNestedWriteback(
  ProjectDocument before,
  CommitNestedWriteback operation,
  VersionAllocator version,
  IdAllocator newId,
) {
  final d = before.toJson();
  final rootId = d['rootSequenceId'] as String;

  // 1. Resolve the full entry path and verify pins.
  final located = <String, ({Map sequence, Map track, Map clip})>{};
  for (final step in operation.entryPath) {
    located[step.nestClipId] = _locateNestClip(d, step.nestClipId);
    final pin = located[step.nestClipId]!.clip['source'];
    if (pin['version'] != step.pinnedVersion) {
      throw StudioException('SOURCE_VERSION_MISSING', step.pinnedVersion);
    }
  }

  // Path must be contiguous: each nest (except the outermost) lives inside
  // the sequence pinned by the previous nest.
  for (var i = 0; i < operation.entryPath.length - 1; i++) {
    final outer = located[operation.entryPath[i].nestClipId]!;
    final inner = located[operation.entryPath[i + 1].nestClipId]!;
    final outerChildId = outer.clip['source']['id'] as String;
    if (inner.sequence['id'] != outerChildId) {
      throw const StudioException('COMPOUND_CROSS_SEQUENCE', 'entryPath');
    }
  }

  final leafStep = operation.entryPath.last;
  final leaf = located[leafStep.nestClipId]!;
  final childId = leaf.clip['source']['id'] as String;
  if (operation.editedChildSequence['id'] != childId) {
    throw StudioException('REF_NOT_FOUND', childId);
  }

  final liveChild = _sequenceOf(d, childId);
  final liveChildVersion = liveChild['version'] as String;

  // Sequences that will be rewritten: child + every host on the path.
  final rewriteIds = <String>{childId};
  for (final step in operation.entryPath) {
    rewriteIds.add(located[step.nestClipId]!.sequence['id'] as String);
  }

  // 2. Retain every layer's current definition BEFORE rewriting sequences.
  final preBytes = utf8.encode(before.canonicalJson);
  final preHash = rawBytesHash(preBytes);
  for (final id in rewriteIds) {
    _retainSequenceDefinition(
      d: d,
      sequence: _sequenceOf(d, id),
      snapshotBytes: preBytes,
      snapshotHash: preHash,
    );
  }

  // If live child is not the entry pin, the pin must already be retained so
  // the edit draft remains recoverable; the live version was just retained.
  if (liveChildVersion != leafStep.pinnedVersion) {
    final pinRetained = (d['retainedSources'] as List).any(
      (r) =>
          r['kind'] == 'sequence' &&
          r['id'] == childId &&
          r['version'] == leafStep.pinnedVersion,
    );
    if (!pinRetained) {
      throw StudioException('SOURCE_VERSION_MISSING', leafStep.pinnedVersion);
    }
  }

  Q startOf(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q durationOf(Map c) => Q.fromJson(c['timelineRange']['duration']);
  Q endOf(Map c) => startOf(c) + durationOf(c);

  final beforeSeqDurations = <String, Q>{
    for (final s in d['sequences'] as List)
      (s as Map)['id'] as String: Q.fromJson(s['duration']),
  };
  final beforeSeqVersions = <String, String>{
    for (final s in d['sequences'] as List)
      (s as Map)['id'] as String: s['version'] as String,
  };

  // 3. New child version = history max(version)+1 via allocator.
  final newChildVersion = version(childId);
  final newChild = jsonDecode(jsonEncode(operation.editedChildSequence))
      as Map<String, dynamic>;
  newChild['id'] = childId;
  newChild['version'] = newChildVersion;
  final newChildDuration = Q.fromJson(newChild['duration']);
  if (newChildDuration <= Q.of(0)) {
    throw const StudioException('INVALID_RANGE', 'child');
  }

  // Replace live child in sequences.
  final sequences = d['sequences'] as List;
  for (var i = 0; i < sequences.length; i++) {
    if (sequences[i]['id'] == childId) {
      sequences[i] = newChild;
      break;
    }
  }

  if (operation.structuralEdit != null) {
    _syncNestedStructuralEffects(
      d,
      before,
      operation,
      childId,
      version,
      newId,
    );
  }

  // Walk leaf → root: retarget path nest, bump host version.
  // entryPath is rootward → leaf, so iterate reversed.
  var pointedDuration = newChildDuration;
  var pointedVersion = newChildVersion;
  var pointedSequenceId = childId;

  for (var i = operation.entryPath.length - 1; i >= 0; i--) {
    final step = operation.entryPath[i];
    // Re-locate after prior mutations (host maps stay live in `d`).
    final loc = _locateNestClip(d, step.nestClipId);
    final nest = loc.clip;
    final host = loc.sequence;
    final track = loc.track;

    if (nest['source']['id'] != pointedSequenceId) {
      throw const StudioException('COMPOUND_CROSS_SEQUENCE', 'retarget');
    }
    if (nest['source']['version'] != step.pinnedVersion &&
        i == operation.entryPath.length - 1) {
      // Leaf must still pin the recorded entry version before retarget.
      throw StudioException('SOURCE_VERSION_MISSING', step.pinnedVersion);
    }

    final oldTimeline = durationOf(nest);
    final oldEnd = endOf(nest);
    final oldSource = Q.fromJson(nest['sourceRange']['duration']);
    final oldPointedDuration =
        nest['source']['version'] == beforeSeqVersions[pointedSequenceId]
            ? beforeSeqDurations[pointedSequenceId]!
            : oldSource;
    final durationChanged = pointedDuration != oldPointedDuration;
    final policy = _policyFor(operation, step.nestClipId);

    if ((d['transitions'] as List).isNotEmpty || hasLumaWipeEffects(d)) {
      throw const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
    }

    _applyNestLengthPolicy(
      d: d,
      nest: nest,
      childDuration: pointedDuration,
      oldTimeline: oldTimeline,
      durationChanged: durationChanged,
      policy: policy,
      version: version,
    );
    nest['source']['version'] = pointedVersion;
    nest['version'] = version(nest['id'] as String);

    if (policy == 'ripple' && durationOf(nest) != oldTimeline) {
      final delta = durationOf(nest) - oldTimeline;
      if (delta != Q.of(0)) {
        final targets = {track['id'] as String};
        final ripple = _resolveRippleTrackIds(
          tracks: host['tracks'] as List,
          targets: targets,
          explicit: operation.rippleTrackIds,
        );
        _requireRippleWritable(
          d: d,
          ripple: ripple,
          targets: targets,
          at: oldEnd,
          protected: {step.nestClipId},
        );
        _shiftRippleFrom(d, ripple, oldEnd, delta, {step.nestClipId}, version);
        for (final t in host['tracks'] as List) {
          if (ripple.contains(t['id']) || targets.contains(t['id'])) {
            _rebuildTrackGaps(host, t as Map, newId);
          }
        }
      }
    } else if (policy == 'trim' && durationOf(nest) != oldTimeline) {
      _rebuildTrackGaps(host, track, newId);
    }

    _recomputeHostDuration(host);

    // 5–6. Host gets a new version. Outer path nest (if any) will retarget.
    final newHostVersion = version(host['id'] as String);
    host['version'] = newHostVersion;

    pointedDuration = Q.fromJson(host['duration']);
    pointedVersion = newHostVersion;
    pointedSequenceId = host['id'] as String;

    if (host['id'] == rootId) {
      // Root has no outer nest to retarget.
      if (i != 0) {
        throw const StudioException('COMPOUND_CROSS_SEQUENCE', 'rootEarly');
      }
      break;
    }
  }

  // Validate nest DAG.
  final edges = <String, List<NestEdge>>{};
  for (final sequence in d['sequences'] as List) {
    final id = sequence['id'] as String;
    edges[id] = [
      for (final track in sequence['tracks'] as List)
        for (final item in track['items'] as List)
          if (item['source'] != null && item['source']['kind'] == 'sequence')
            NestEdge(
              clipId: item['id'] as String,
              childSequenceId: item['source']['id'] as String,
              version: item['source']['version'] as String,
            ),
    ];
  }
  NestResolver(edges).validate(root: rootId);

  final after = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(after);
  return after;
}

void _syncNestedStructuralEffects(
  Map<String, dynamic> d,
  ProjectDocument before,
  CommitNestedWriteback operation,
  String childId,
  VersionAllocator version,
  IdAllocator newId,
) {
  final se = operation.structuralEdit!;
  final beforeJson = before.toJson();

  ({Map track, Map clip})? findClipInSeq(Map seq, String id) {
    for (final t in seq['tracks'] as List) {
      for (final item in (t as Map)['items'] as List) {
        if ((item as Map)['id'] == id) {
          return (track: t, clip: item);
        }
      }
    }
    return null;
  }

  bool clipExistsInDoc(Map<String, dynamic> docJson, String id) {
    for (final s in docJson['sequences'] as List) {
      for (final t in (s as Map)['tracks'] as List) {
        for (final item in (t as Map)['items'] as List) {
          if ((item as Map)['id'] == id) return true;
        }
      }
    }
    return false;
  }

  Q tStart(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q tDur(Map c) => Q.fromJson(c['timelineRange']['duration']);
  Q sStart(Map c) => Q.fromJson(c['sourceRange']['start']);
  Q sDur(Map c) => Q.fromJson(c['sourceRange']['duration']);

  if (se.kind != NestedStructuralEditKind.split && se.rightClipId != null) {
    throw const StudioException('INVALID_RANGE', 'rightClipId');
  }
  if (se.kind != NestedStructuralEditKind.duplicate &&
      se.duplicateClipId != null) {
    throw const StudioException('INVALID_RANGE', 'duplicateClipId');
  }

  final oldChild = _sequenceOf(beforeJson, childId);
  final newChild = _sequenceOf(d, childId);
  final oldLoc = findClipInSeq(oldChild, se.clipId);
  final newLoc = findClipInSeq(newChild, se.clipId);

  if (se.kind == NestedStructuralEditKind.delete ||
      se.kind == NestedStructuralEditKind.rippleDelete) {
    if (oldLoc == null) {
      throw StudioException('REF_NOT_FOUND', se.clipId);
    }
    if (oldLoc.clip['source'] == null) {
      throw const StudioException('INVALID_RANGE', 'deleteSource');
    }
    if (newLoc != null || clipExistsInDoc(d, se.clipId)) {
      throw const StudioException('INVALID_RANGE', 'deleteTargetExists');
    }

    if (se.kind == NestedStructuralEditKind.rippleDelete) {
      final oldS = tStart(oldLoc.clip);
      final oldD = tDur(oldLoc.clip);
      final oldE = oldS + oldD;
      Map? newTrack;
      for (final t in newChild['tracks'] as List) {
        if ((t as Map)['id'] == oldLoc.track['id']) {
          newTrack = t;
          break;
        }
      }
      if (newTrack == null) {
        throw const StudioException('INVALID_RANGE', 'rippleTrack');
      }
      final oldTrackClips = <String, Map>{
        for (final item in oldLoc.track['items'] as List)
          if (item is Map && item['source'] != null && item['id'] != se.clipId)
            item['id'] as String: item,
      };
      final newTrackClips = <String, Map>{
        for (final item in newTrack['items'] as List)
          if (item is Map && item['source'] != null)
            item['id'] as String: item,
      };
      if (oldTrackClips.length != newTrackClips.length) {
        throw const StudioException('INVALID_RANGE', 'rippleCount');
      }
      for (final entry in oldTrackClips.entries) {
        final nc = newTrackClips[entry.key];
        if (nc == null) {
          throw const StudioException('INVALID_RANGE', 'rippleMissing');
        }
        final oc = entry.value;
        final cOldS = tStart(oc);
        final cOldD = tDur(oc);
        final cNewS = tStart(nc);
        final cNewD = tDur(nc);
        if (cNewD != cOldD ||
            sStart(nc) != sStart(oc) ||
            sDur(nc) != sDur(oc)) {
          throw const StudioException('INVALID_RANGE', 'rippleRange');
        }
        final expectedS = cOldS >= oldE ? cOldS - oldD : cOldS;
        if (expectedS < Q.of(0) || cNewS != expectedS) {
          throw const StudioException('INVALID_RANGE', 'rippleShift');
        }
      }
    }

    // Remove all effects owned by the deleted clip.
    final effects = d['effects'] as List;
    effects.removeWhere((e) {
      if (e is! Map) return false;
      final owner = e['owner'];
      return owner is Map && owner['kind'] == 'clip' && owner['id'] == se.clipId;
    });

    // Remove clip from selectionGroups; drop groups that become empty.
    final selectionGroups = d['selectionGroups'] as List;
    for (final g in selectionGroups) {
      if (g is Map && g['memberClipIds'] is List) {
        (g['memberClipIds'] as List).removeWhere((id) => id == se.clipId);
      }
    }
    selectionGroups.removeWhere(
      (g) => g is Map && (g['memberClipIds'] as List? ?? const []).isEmpty,
    );
    return;
  }

  if (se.kind == NestedStructuralEditKind.duplicate) {
    final dupId = se.duplicateClipId;
    if (dupId == null || dupId.isEmpty || clipExistsInDoc(beforeJson, dupId)) {
      throw const StudioException('INVALID_RANGE', 'duplicateClipId');
    }
    if (oldLoc == null || newLoc == null) {
      throw StudioException('REF_NOT_FOUND', se.clipId);
    }
    final oldClip = oldLoc.clip;
    final newClip = newLoc.clip;
    if (oldLoc.track['id'] != newLoc.track['id'] ||
        oldClip['source'] == null ||
        newClip['source'] == null) {
      throw const StudioException('INVALID_RANGE', 'track');
    }
    if (tStart(newClip) != tStart(oldClip) ||
        tDur(newClip) != tDur(oldClip) ||
        sStart(newClip) != sStart(oldClip) ||
        sDur(newClip) != sDur(oldClip)) {
      throw const StudioException('INVALID_RANGE', 'duplicateSourceChanged');
    }
    final dupLoc = findClipInSeq(newChild, dupId);
    if (dupLoc == null ||
        dupLoc.track['id'] != oldLoc.track['id'] ||
        dupLoc.clip['source'] == null) {
      throw const StudioException('INVALID_RANGE', 'duplicateTarget');
    }
    final dupClip = dupLoc.clip;
    dupClip['selectionGroupId'] = null;
    dupClip['linkGroupId'] = null;

    final oldEffectIds =
        (oldClip['effectIds'] as List? ?? const []).cast<String>();
    final effects = d['effects'] as List;
    final effectIndexById = <String, int>{
      for (var i = 0; i < effects.length; i++)
        (effects[i] as Map)['id'] as String: i,
    };
    final dupEffectIds = <String>[];
    for (final fxId in oldEffectIds) {
      final idx = effectIndexById[fxId];
      if (idx == null) {
        throw StudioException('REF_NOT_FOUND', fxId);
      }
      final origEffect =
          jsonDecode(jsonEncode(effects[idx])) as Map<String, dynamic>;
      final owner = origEffect['owner'];
      if (owner is! Map ||
          owner['kind'] != 'clip' ||
          owner['id'] != se.clipId) {
        throw StudioException('REF_NOT_FOUND', fxId);
      }
      final newFxId = newId();
      origEffect['id'] = newFxId;
      origEffect['version'] = version(newFxId);
      origEffect['owner'] = {'kind': 'clip', 'id': dupId};
      final kfs = origEffect['keyframes'];
      if (kfs is List) {
        for (final kf in kfs) {
          if (kf is Map) {
            kf['id'] = newId();
          }
        }
      }
      effects.add(origEffect);
      dupEffectIds.add(newFxId);
    }
    dupClip['effectIds'] = dupEffectIds;
    return;
  }

  if (oldLoc == null || newLoc == null) {
    throw StudioException('REF_NOT_FOUND', se.clipId);
  }
  final oldClip = oldLoc.clip;
  final newClip = newLoc.clip;
  if (oldLoc.track['id'] != newLoc.track['id'] ||
      oldClip['source'] == null ||
      newClip['source'] == null) {
    throw const StudioException('INVALID_RANGE', 'track');
  }

  final oldS = tStart(oldClip);
  final oldD = tDur(oldClip);
  final oldE = oldS + oldD;
  final oldU = sStart(oldClip);
  final oldUD = sDur(oldClip);
  final oldUE = oldU + oldUD;

  final newS = tStart(newClip);
  final newD = tDur(newClip);
  final newE = newS + newD;
  final newU = sStart(newClip);
  final newUD = sDur(newClip);
  final newUE = newU + newUD;

  if (newD <= Q.of(0) || newUD <= Q.of(0)) {
    throw const StudioException('INVALID_RANGE', 'duration');
  }

  Map? rightClip;
  if (se.kind != NestedStructuralEditKind.split) {
    if (se.rightClipId != null) {
      throw const StudioException('INVALID_RANGE', 'rightClipId');
    }
  }

  switch (se.kind) {
    case NestedStructuralEditKind.move:
      if (newD != oldD || newU != oldU || newUD != oldUD) {
        throw const StudioException('INVALID_RANGE', 'move');
      }
      return;
    case NestedStructuralEditKind.trimIn:
      if (newE != oldE ||
          newUE != oldUE ||
          (newS - oldS) != (newU - oldU)) {
        throw const StudioException('INVALID_RANGE', 'trimIn');
      }
    case NestedStructuralEditKind.trimOut:
      if (newS != oldS ||
          newU != oldU ||
          (newD - oldD) != (newUD - oldUD)) {
        throw const StudioException('INVALID_RANGE', 'trimOut');
      }
    case NestedStructuralEditKind.split:
      final rightId = se.rightClipId;
      if (rightId == null || clipExistsInDoc(beforeJson, rightId)) {
        throw const StudioException('INVALID_RANGE', 'splitRightId');
      }
      final rightLoc = findClipInSeq(newChild, rightId);
      if (rightLoc == null ||
          rightLoc.track['id'] != oldLoc.track['id'] ||
          rightLoc.clip['source'] == null) {
        throw const StudioException('INVALID_RANGE', 'splitRightTrack');
      }
      rightClip = rightLoc.clip;
      final rS = tStart(rightClip);
      final rD = tDur(rightClip);
      final rU = sStart(rightClip);
      final rUD = sDur(rightClip);
      if (newS != oldS ||
          newU != oldU ||
          rD <= Q.of(0) ||
          rUD <= Q.of(0) ||
          rS != newE ||
          rU != newUE ||
          rS + rD != oldE ||
          rU + rUD != oldUE) {
        throw const StudioException('INVALID_RANGE', 'splitGeometry');
      }
      final oldFxList = (oldClip['effectIds'] as List? ?? const []).cast<String>();
      final rightFxInit =
          (rightClip['effectIds'] as List? ?? const []).cast<String>();
      if (oldFxList.length != rightFxInit.length) {
        throw const StudioException('INVALID_RANGE', 'splitEffectIds');
      }
      for (var i = 0; i < oldFxList.length; i++) {
        if (oldFxList[i] != rightFxInit[i]) {
          throw const StudioException('INVALID_RANGE', 'splitEffectIds');
        }
      }
    case NestedStructuralEditKind.delete:
    case NestedStructuralEditKind.rippleDelete:
    case NestedStructuralEditKind.duplicate:
      return;
  }

  final oldEffectIds =
      (oldClip['effectIds'] as List? ?? const []).cast<String>();
  if (oldEffectIds.isEmpty) {
    return;
  }

  final effects = d['effects'] as List;
  final effectIndexById = <String, int>{
    for (var i = 0; i < effects.length; i++)
      (effects[i] as Map)['id'] as String: i,
  };
  final lockedFields = (oldClip['lockedFields'] as List? ?? const []);

  bool isEffectLocked(String? gainType) {
    for (final v in lockedFields) {
      if (v is! String) continue;
      if (v == '*' ||
          v == 'effects' ||
          v == 'effectIds' ||
          (gainType == 'gain' && v == 'gain') ||
          v.startsWith('effects.') ||
          v.startsWith('effectIds.')) {
        return true;
      }
    }
    return false;
  }

  final leftOffset = newU - oldU;
  final leftDuration = newD;
  final rightEffectIds = <String>[];

  for (final fxId in oldEffectIds) {
    final idx = effectIndexById[fxId];
    if (idx == null) {
      throw StudioException('REF_NOT_FOUND', fxId);
    }
    final origEffect =
        jsonDecode(jsonEncode(effects[idx])) as Map<String, dynamic>;
    final owner = origEffect['owner'];
    if (owner is! Map ||
        owner['kind'] != 'clip' ||
        owner['id'] != se.clipId) {
      throw StudioException('REF_NOT_FOUND', fxId);
    }
    final type = origEffect['type'] as String?;
    final kfs = (origEffect['keyframes'] as List?) ?? const [];
    if (kfs.isNotEmpty &&
        type != 'opacity' &&
        type != 'gain' &&
        type != 'transform2d') {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }

    final leftWillCrop =
        kfs.isNotEmpty && (leftOffset != Q.of(0) || leftDuration != oldD);
    if (se.kind == NestedStructuralEditKind.split || leftWillCrop) {
      if (isEffectLocked(kfs.isNotEmpty ? type : null)) {
        throw const StudioException('FIELD_LOCKED');
      }
    }

    if (kfs.isNotEmpty) {
      final leftFx =
          jsonDecode(jsonEncode(origEffect)) as Map<String, dynamic>;
      leftFx['keyframes'] = switch (type) {
        'opacity' => cropOpacityPoints(
          origEffect,
          leftOffset,
          leftDuration,
          newId,
        ),
        'gain' => cropGainPoints(
          origEffect,
          leftOffset,
          leftDuration,
          newId,
        ),
        'transform2d' => cropTransformPoints(
          origEffect,
          leftOffset,
          leftDuration,
          newId,
        ),
        _ => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE'),
      };
      leftFx['version'] = version(fxId);
      effects[idx] = leftFx;
    }

    if (se.kind == NestedStructuralEditKind.split) {
      final rClip = rightClip!;
      final rightOffset = sStart(rClip) - oldU;
      final rightDuration = tDur(rClip);
      final rightFx =
          jsonDecode(jsonEncode(origEffect)) as Map<String, dynamic>;
      final newFxId = newId();
      rightFx['id'] = newFxId;
      rightFx['version'] = version(newFxId);
      rightFx['owner'] = {'kind': 'clip', 'id': se.rightClipId};
      if (kfs.isNotEmpty) {
        final cropped = switch (type) {
          'opacity' => cropOpacityPoints(
            origEffect,
            rightOffset,
            rightDuration,
            newId,
          ),
          'gain' => cropGainPoints(
            origEffect,
            rightOffset,
            rightDuration,
            newId,
          ),
          'transform2d' => cropTransformPoints(
            origEffect,
            rightOffset,
            rightDuration,
            newId,
          ),
          _ => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE'),
        };
        rightFx['keyframes'] = [
          for (final k in cropped) {...k, 'id': newId()},
        ];
      }
      effects.add(rightFx);
      rightEffectIds.add(newFxId);
    }
  }

  if (se.kind == NestedStructuralEditKind.split) {
    rightClip!['effectIds'] = rightEffectIds;
  }
}
