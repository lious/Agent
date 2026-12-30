part of 'edit_algebra.dart';

/// Current admitted slice: same tracks. includeLinks defaults to true and
/// expands AV link and selection-group closure. includeLinks=false moves only
/// the explicit IDs, marks a partially moved link allowOutOfSync, and does
/// not rewrite stored offsets. mode=reject remains the default;
/// mode=overwrite carves destination intervals. mode=insert opens a
/// package-span hole at the destination and shifts later content; the source
/// is vacated as a gap and is not ripple-closed. Ripple trim/delete still
/// always include links.
final class MoveClips extends EditOperation {
  MoveClips(
    Iterable<String> ids,
    this.delta, {
    String mode = 'reject',
    this.includeLinks = true,
    Iterable<String>? rippleTrackIds,
    this.closeSourceGap = false,
  }) : mode = _requireCollisionMode(mode),
       clipIds = List.unmodifiable(ids.take(100001).toList()..sort()),
       rippleTrackIds = _validatedRippleTrackIds(mode, rippleTrackIds) {
    if (closeSourceGap && this.mode != 'reject') {
      throw const StudioException('AUTO_CLOSE_REQUIRES_REJECT_MODE');
    }
    if (clipIds.isEmpty) throw const StudioException('EMPTY_SELECTION');
    if (clipIds.length > 100000) throw const StudioException('SELECTION_LIMIT');
    for (final id in clipIds) {
      requireId(id);
    }
    if (clipIds.toSet().length != clipIds.length) {
      throw const StudioException('DUPLICATE_SELECTION');
    }
  }
  final List<String> clipIds;
  final Q delta;
  final String mode;
  final bool includeLinks;

  /// Null means the default union of target tracks and unlocked syncLock
  /// media tracks. Only legal with mode=insert.
  final List<String>? rippleTrackIds;

  /// Explicit auto-close: after a reject-mode move, close the vacated source
  /// gap(s) and pull later content left. Default false keeps plain moves.
  final bool closeSourceGap;
  @override
  Map<String, Object?> toJson() => {
    'kind': 'moveClips',
    'clipIds': clipIds,
    'delta': delta.toJson(),
    'mode': mode,
    'includeLinks': includeLinks,
    'targetTrackId': null,
    if (rippleTrackIds != null) 'rippleTrackIds': rippleTrackIds,
    if (closeSourceGap) 'closeSourceGap': true,
  };
}

/// Read-only preview of the SAME closure used by the pure edit. No filtered IDs.
List<String> expandedMoveClipIds(ProjectDocument before, MoveClips operation) =>
    operation.includeLinks
    ? expandedEditClipIds(before, operation.clipIds)
    : _explicitMoveClipIds(before, operation.clipIds);

/// Validate the requested IDs only. Do not pull in unselected link partners
/// or unselected selection-group members.
List<String> _explicitMoveClipIds(
  ProjectDocument before,
  Iterable<String> clipIds,
) {
  requireLocalEditingWritable(before);
  final d = before.toJson(), s = d['sequences'][0];
  final clips = <String, Map>{};
  final invalid = <String>{
    for (final cue in d['captions']) cue['id'] as String,
  };
  for (final t in s['tracks']) {
    for (final c in t['items']) {
      if (c['source'] == null || !['video', 'audio'].contains(t['kind'])) {
        invalid.add(c['id'] as String);
      } else {
        clips[c['id'] as String] = c as Map;
      }
    }
  }
  final result = <String>{};
  for (final id in clipIds) {
    if (!result.add(id)) {
      continue;
    }
    if (invalid.contains(id)) {
      throw const StudioException('SELECTION_ITEM_UNSUPPORTED');
    }
    if (clips[id] == null) {
      throw const StudioException('CLIP_NOT_FOUND');
    }
  }
  return List.unmodifiable(result.toList()..sort());
}

/// Mark a link allowOutOfSync when this command moved only some of its members.
/// Stored offsets stay as originally recorded.
void _markMovedLinksOutOfSync(Map d, Set<String> movedIds) {
  for (final g in d['linkGroups'] as List) {
    final ids = [for (final m in g['members'] as List) m['clipId'] as String];
    final movedMembers = ids.where(movedIds.contains).length;
    if (movedMembers == 0 || movedMembers == ids.length) {
      continue;
    }
    g['syncPolicy'] = 'allowOutOfSync';
  }
}

ProjectDocument _moveClips(
  ProjectDocument before,
  MoveClips operation,
  VersionAllocator version,
  IdAllocator newId,
) {
  if (operation.mode == 'overwrite') {
    return _overwriteMoveClips(before, operation, version, newId);
  }
  if (operation.mode == 'insert') {
    return _insertMoveClips(before, operation, version, newId);
  }
  final moved = expandedMoveClipIds(before, operation).toSet();
  if (operation.closeSourceGap) {
    return _moveClipsCloseSourceGap(before, operation, moved, version, newId);
  }
  final d = before.toJson(), s = d['sequences'][0];
  final markerLocals = snapshotClipLocalMarkerLocals(d);
  final sourceAbs = snapshotSourceCaptionAbsolutes(d);
  final tracks = s['tracks'] as List;
  final clips = {
    for (final t in tracks)
      for (final c in t['items'])
        if (c['source'] != null) c['id']: c,
  };
  final trackById = {for (final t in tracks) t['id']: t};
  final affected = <String>{};
  final fps = FrameRate(s['frameRate']['n'], s['frameRate']['d']);
  Q start(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q end(Map c) => start(c) + Q.fromJson(c['timelineRange']['duration']);
  void unlocked(Map c, String field) {
    if (trackById[c['trackId']]['locked'] == true ||
        (c['lockedFields'] as List).any(
          (f) =>
              f == '*' ||
              f == field ||
              field.startsWith('$f.') ||
              (f as String).startsWith('$field.'),
        )) {
      throw const StudioException('FIELD_LOCKED');
    }
  }

  // Validate the COMPLETE closure before changing any object, even zero delta.
  for (final id in moved) {
    final c = clips[id] as Map, t = trackById[c['trackId']];
    unlocked(c, 'timelineRange.start');
    final next = start(c) + operation.delta;
    if (next < Q.of(0)) throw const StudioException('NEGATIVE_TIMELINE_START');
    if (t['kind'] == 'video' &&
        fps.quantize(next, Rounding.tiesToEven) != next) {
      throw const StudioException('NOT_ON_FRAME');
    }
    if (t['kind'] == 'audio' &&
        Q(sampleIndex(next, 48000, Rounding.tiesToEven), BigInt.from(48000)) !=
            next) {
      throw const StudioException('NOT_ON_SAMPLE');
    }
    affected.add(c['trackId'] as String);
  }
  final transitions = <Map>[];
  for (final t in d['transitions']) {
    final left = moved.contains(t['leftClipId']),
        right = moved.contains(t['rightClipId']);
    if (left != right) {
      throw const StudioException('TRANSITION_MOVE_REQUIRES_BOTH');
    }
    if (left) {
      unlocked(clips[t['leftClipId']] as Map, 'transitions');
      unlocked(clips[t['rightClipId']] as Map, 'transitions');
      transitions.add(t as Map);
    }
  }
  if (operation.delta == Q.of(0)) return before;
  for (final id in moved) {
    final c = clips[id];
    c['timelineRange']['start'] = (start(c as Map) + operation.delta).toJson();
    c['version'] = version(id);
  }
  for (final t in transitions) {
    t['cut'] = (Q.fromJson(t['cut']) + operation.delta).toJson();
    t['version'] = version(t['id'] as String);
  }
  // Remove the WHOLE moved set conceptually before the overlap test: all final
  // intervals are checked together, so adjacent selected clips may move as one.
  var maximum = Q.fromJson(
    s['duration'],
  ); // Move is not implicit ripple/shorten.
  for (final track in tracks.where((t) => affected.contains(t['id']))) {
    final oldItems = track['items'] as List;
    final oldGaps = {
      for (final c in oldItems)
        if (c['source'] == null) '${start(c as Map)}:${end(c)}': c,
    };
    final items = oldItems.where((c) => c['source'] != null).toList()
      ..sort((a, b) {
        final cmp = start(a as Map).compareTo(start(b as Map));
        return cmp != 0
            ? cmp
            : (a['id'] as String).compareTo(b['id'] as String);
      });
    final normalized = <dynamic>[];
    var cursor = Q.of(0);
    void gap(Q until) {
      if (until <= cursor) return;
      normalized.add(
        oldGaps['$cursor:$until'] ??
            {
              'id': newId(),
              'trackId': track['id'],
              'timelineRange': {
                'start': cursor.toJson(),
                'duration': (until - cursor).toJson(),
              },
            },
      );
    }

    for (final c in items) {
      if (start(c as Map) < cursor) throw const StudioException('COLLISION');
      gap(start(c));
      normalized.add(c);
      cursor = end(c);
    }
    var retained = cursor;
    if (oldItems.isNotEmpty &&
        oldItems.last['source'] == null &&
        end(oldItems.last as Map) > retained) {
      retained = end(oldItems.last as Map);
    }
    if (track['kind'] == 'video' && Q.fromJson(s['duration']) > retained) {
      // Audio may end between video frames. Preserve duration using a legal
      // video Gap boundary, never fabricate an off-grid tail gap.
      retained = fps.quantize(Q.fromJson(s['duration']), Rounding.ceil);
    }
    gap(retained);
    cursor = retained;
    track['items'] = normalized;
    if (cursor > maximum) maximum = cursor;
  }
  s['duration'] = maximum.toJson();
  s['version'] = version(s['id'] as String);
  // Source ranges/time maps, clip-local effects/keyframes/automation and link
  // offsets remain unchanged. Absolute captions stay at authored times.
  // clipLocal and source-anchored cues translate with their host;
  // uncovering a source window refuses the whole command.
  applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: version);
  followClipLocalCaptions(d, nextVersion: version);
  applyClipLocalMarkerLocals(d, markerLocals);
  _markMovedLinksOutOfSync(d, moved);
  syncSpeedCurveRequiredFeature(d);
  final result = ProjectDocument.fromJson(
    d,
  ); // handles/adjacency/closure revalidated.
  requireLocalEditingWritable(result);
  return result;
}
typedef _Iv = (Q, Q);

List<_Iv> _mergeIntervals(List<_Iv> xs) {
  final sorted = [...xs]..sort((a, b) => a.$1.compareTo(b.$1));
  final out = <_Iv>[];
  for (final x in sorted) {
    if (x.$2 <= x.$1) continue;
    if (out.isNotEmpty && x.$1 <= out.last.$2) {
      final last = out.removeLast();
      out.add((last.$1, x.$2 > last.$2 ? x.$2 : last.$2));
    } else {
      out.add(x);
    }
  }
  return out;
}

/// Exact set difference of two merged, disjoint interval lists.
List<_Iv> _subtractIntervals(List<_Iv> olds, List<_Iv> news) {
  final out = <_Iv>[];
  for (final o in olds) {
    var pieces = <_Iv>[o];
    for (final n in news) {
      final next = <_Iv>[];
      for (final p in pieces) {
        if (n.$2 <= p.$1 || n.$1 >= p.$2) {
          next.add(p);
          continue;
        }
        if (n.$1 > p.$1) next.add((p.$1, n.$1));
        if (n.$2 < p.$2) next.add((n.$2, p.$2));
      }
      pieces = next;
    }
    out.addAll(pieces);
  }
  return _mergeIntervals(out);
}

bool _sameIntervals(List<_Iv> a, List<_Iv> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].$1 != b[i].$1 || a[i].$2 != b[i].$2) return false;
  }
  return true;
}

/// Explicit auto-close move (R3 §2.2 steps 1-10). Only reached when
/// operation.closeSourceGap == true (constructor guarantees mode == 'reject').
ProjectDocument _moveClipsCloseSourceGap(
  ProjectDocument before,
  MoveClips operation,
  Set<String> moved,
  VersionAllocator version,
  IdAllocator newId,
) {
  // Step 1: expand selection (done by caller) and snapshot.
  final d = before.toJson(), s = d['sequences'][0];
  final markerLocals = snapshotClipLocalMarkerLocals(d);
  final sourceAbs = snapshotSourceCaptionAbsolutes(d);
  final tracks = s['tracks'] as List;
  final clips = <String, Map>{
    for (final t in tracks)
      for (final c in t['items'])
        if (c['source'] != null) c['id'] as String: c as Map,
  };
  final trackById = <String, Map>{
    for (final t in tracks) t['id'] as String: t as Map,
  };
  final fps = FrameRate(s['frameRate']['n'], s['frameRate']['d']);
  Q start(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q dur(Map c) => Q.fromJson(c['timelineRange']['duration']);
  Q end(Map c) => start(c) + dur(c);
  void unlocked(Map c, String field) {
    if (trackById[c['trackId']]!['locked'] == true ||
        (c['lockedFields'] as List).any(
          (f) =>
              f == '*' ||
              f == field ||
              field.startsWith('$f.') ||
              (f as String).startsWith('$field.'),
        )) {
      throw const StudioException('FIELD_LOCKED');
    }
  }

  final start0 = <String, Q>{
    for (final e in clips.entries) e.key: start(e.value),
  };
  final sourceTracks = <String>{
    for (final id in moved) clips[id]!['trackId'] as String,
  };

  // Step 2: pre-validate moved clips without modifying anything.
  for (final id in moved) {
    final c = clips[id]!, t = trackById[c['trackId']]!;
    unlocked(c, 'timelineRange.start');
    final next = start0[id]! + operation.delta;
    if (next < Q.of(0)) throw const StudioException('NEGATIVE_TIMELINE_START');
    _requireGrid(t, next, fps);
  }
  if (operation.delta == Q.of(0)) return before;

  // Step 3: per source track, H_T = Old_T \ New_T.
  final holesByTrack = <String, List<_Iv>>{};
  for (final t in sourceTracks) {
    final olds = <_Iv>[], news = <_Iv>[];
    for (final id in moved) {
      final c = clips[id]!;
      if (c['trackId'] != t) continue;
      final a = start0[id]!, b = a + dur(c);
      olds.add((a, b));
      news.add((a + operation.delta, b + operation.delta));
    }
    holesByTrack[t] = _subtractIntervals(
      _mergeIntervals(olds),
      _mergeIntervals(news),
    );
  }

  // Step 4: place moved clips and reject target collisions on source tracks.
  for (final id in moved) {
    final c = clips[id]!;
    c['timelineRange']['start'] = (start0[id]! + operation.delta).toJson();
  }
  for (final t in sourceTracks) {
    final media = <Map>[
      for (final c in trackById[t]!['items'] as List)
        if (c['source'] != null) c as Map,
    ]..sort((a, b) => start(a).compareTo(start(b)));
    for (var i = 1; i < media.length; i++) {
      if (start(media[i]) < end(media[i - 1])) {
        throw const StudioException('COLLISION');
      }
    }
  }

  // Step 5: participating tracks and cross-track hole rules.
  final syncTracks = <String>{
    for (final t in tracks)
      if ((t['kind'] == 'video' || t['kind'] == 'audio') &&
          t['syncLock'] == true)
        t['id'] as String,
  };
  final participating = <String>{...sourceTracks, ...syncTracks};
  final jobs = <(String, _Iv)>[]; // (trackId, hole)
  final first = holesByTrack[sourceTracks.first]!;
  final identical = sourceTracks.every(
    (t) => _sameIntervals(holesByTrack[t]!, first),
  );
  if (identical) {
    final h = [...first]..sort((a, b) => b.$1.compareTo(a.$1));
    for (final hole in h) {
      for (final p in participating) {
        jobs.add((p, hole));
      }
    }
  } else {
    if (syncTracks.isNotEmpty) {
      throw const StudioException('AUTO_CLOSE_BLOCKED');
    }
    for (final t in sourceTracks) {
      final h = [...holesByTrack[t]!]..sort((a, b) => b.$1.compareTo(a.$1));
      for (final hole in h) {
        jobs.add((t, hole));
      }
    }
  }

  // Step 6: validate every (hole, track) before shifting anything.
  for (final (pid, hole) in jobs) {
    final p = trackById[pid]!;
    final a = hole.$1, b = hole.$2, l = b - a;
    _requireGrid(p, l, fps);
    final affected = <Map>[
      for (final c in p['items'] as List)
        if (c['source'] != null && end(c as Map) > a) c,
    ];
    if (affected.isEmpty) continue;
    if (p['locked'] == true &&
        p['syncLock'] == true &&
        !sourceTracks.contains(pid)) {
      throw const StudioException('SYNC_LOCKED');
    }
    for (final c in affected) {
      if (start(c) < b && end(c) > a) {
        throw const StudioException('AUTO_CLOSE_BLOCKED');
      }
    }
    for (final c in affected) {
      if (start(c) >= b) unlocked(c, 'timelineRange.start');
    }
  }

  // Step 7: close right-to-left, bump versions, mark out-of-sync links.
  for (final (pid, hole) in jobs) {
    final p = trackById[pid]!;
    final b = hole.$2, l = hole.$2 - hole.$1;
    for (final c in p['items'] as List) {
      if (c['source'] == null) continue;
      final m = c as Map;
      if (start(m) >= b) {
        m['timelineRange']['start'] = (start(m) - l).toJson();
      }
    }
  }
  final netDelta = <String, Q>{};
  for (final e in clips.entries) {
    netDelta[e.key] = start(e.value) - start0[e.key]!;
  }
  for (final e in clips.entries) {
    if (netDelta[e.key] != Q.of(0)) {
      e.value['version'] = version(e.key);
    }
  }
  for (final g in d['linkGroups'] as List) {
    final values = <Q>{
      for (final m in g['members'] as List)
        netDelta[m['clipId']] ?? Q.of(0),
    };
    if (values.length > 1) {
      g['syncPolicy'] = 'allowOutOfSync';
    }
  }

  // Step 8: all 10 transition kinds, BEFORE ProjectDocument.fromJson.
  void checkTransition(Map tr, Map host, bool effect) {
    final leftId = host['leftClipId'], rightId = host['rightClipId'];
    final left = leftId is String ? clips[leftId] : null;
    final right = rightId is String ? clips[rightId] : null;
    final dL = (leftId is String ? netDelta[leftId] : null) ?? Q.of(0);
    final dR = (rightId is String ? netDelta[rightId] : null) ?? Q.of(0);
    final oldCut = Q.fromJson(host['cut']);
    if (left == null ||
        right == null ||
        dL != dR ||
        end(left) != start(right) ||
        end(left) != oldCut + dL) {
      throw const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
    }
    if (dL != Q.of(0)) {
      unlocked(left, 'transitions');
      unlocked(right, 'transitions');
      host['cut'] = (oldCut + dL).toJson();
      tr['version'] = version(tr['id'] as String);
    }
  }

  for (final t in d['transitions'] as List) {
    checkTransition(t as Map, t, false);
  }
  for (final e in d['effects'] as List) {
    if (e is! Map || !allEffectTransitionTypes.contains(e['type'])) continue;
    final p = e['parameters'];
    if (p is! Map) {
      throw const StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
    }
    checkTransition(e, p, true);
  }

  // Step 9: reproject captions/markers, duration floor, rebuild tracks.
  applySourceCaptionAbsolutes(d, sourceAbs, nextVersion: version);
  followClipLocalCaptions(d, nextVersion: version);
  applyClipLocalMarkerLocals(d, markerLocals);
  var minimumDuration = Q.of(0);
  for (final t in tracks) {
    if (participating.contains(t['id'])) continue;
    for (final item in t['items'] as List) {
      final e = _end(item as Map);
      if (e > minimumDuration) minimumDuration = e;
    }
  }
  for (final cue in d['captions'] as List) {
    final r = cue['timelineRange'];
    final e = Q.fromJson(r['start']) + Q.fromJson(r['duration']);
    if (e > minimumDuration) minimumDuration = e;
  }
  for (final t in tracks) {
    if (!participating.contains(t['id'])) continue;
    t['items'] = [
      for (final c in t['items'] as List)
        if (c['source'] != null) c,
    ];
  }
  _rewriteMediaTracks(
    s,
    tracks,
    participating,
    version,
    newId,
    minimumDuration,
  );
  syncSpeedCurveRequiredFeature(d);

  // Step 10.
  final next = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(next);
  return next;
}
