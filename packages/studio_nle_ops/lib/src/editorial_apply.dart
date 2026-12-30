part of 'engine.dart';

extension _EditorialApply on NleEngine {
  void _rippleTrim(
    Map<String, dynamic> d,
    RippleTrimOp op,
    NleIdAllocator alloc,
  ) {
    if (op.delta == Q.of(0)) {
      final located = _locateMedia(d, op.clipId);
      _requireWritable(located.track, moving: false);
      return;
    }
    final primary = _locateMedia(d, op.clipId);
    final members = op.includeLinks
        ? _linkMembers(d, primary.clip)
        : [primary.clip];
    final durationDelta = op.edge == 'out' ? op.delta : Q.of(0) - op.delta;
    for (final clip in members) {
      final loc = _locateMedia(d, clip['id'] as String);
      _requireWritable(loc.track, moving: durationDelta != Q.of(0));
      final start = _start(clip);
      final duration = _duration(clip);
      final newDuration = duration + durationDelta;
      if (newDuration <= Q.of(0)) {
        throw const StudioException(clipTooShort, 'ripple-trim');
      }
      _requireGrid(loc.sequence, loc.track, start);
      _requireGrid(loc.sequence, loc.track, start + newDuration);
    }

    // Apply source + duration changes first; timeline start stays pinned.
    for (final clip in members) {
      final loc = _locateMedia(d, clip['id'] as String);
      final duration = _duration(clip);
      final newDuration = duration + durationDelta;
      final rate = _rate(clip);
      if (op.edge == 'in') {
        clip['sourceRange']['start'] =
            (_q(clip['sourceRange']['start']) + rate * op.delta).toJson();
      }
      clip['timelineRange']['duration'] = newDuration.toJson();
      clip['sourceRange']['duration'] = (rate * newDuration).toJson();
      _requireClipBounds(d, clip);
      _requireGrid(loc.sequence, loc.track, _start(clip));
      _requireGrid(loc.sequence, loc.track, _start(clip) + newDuration);
    }

    // Ripple later clips from each member's original end, using that
    // member's home track as the default ripple set (plus explicit /
    // sync-locked tracks in the same sequence).
    final shifted = <String>{};
    for (final clip in members) {
      final loc = _locateMedia(d, clip['id'] as String);
      final oldEnd = _start(clip) + (_duration(clip) - durationDelta);
      final skip = {for (final m in members) m['id'] as String};
      final ripple = _rippleIds(
        loc.sequence['tracks'] as List,
        targetId: loc.track['id'] as String,
        explicit: op.rippleTrackIds,
      );
      for (final id in ripple) {
        if (shifted.contains('${loc.sequence['id']}:$id:${oldEnd.toJson()}')) {
          continue;
        }
        final other = _track(loc.sequence['tracks'] as List, id);
        final wouldMove = (other['items'] as List).any((item) {
          return !skip.contains(item['id']) &&
              _q(item['timelineRange']['start']) >= oldEnd;
        });
        if (wouldMove) {
          _requireWritable(other, moving: true);
        }
        _shiftFrom(other, oldEnd, durationDelta, skip: skip);
        _repack(other, alloc);
        shifted.add('${loc.sequence['id']}:$id:${oldEnd.toJson()}');
      }
    }
    _recomputeDuration(d);
  }

  /// Reject when any [lockedFields] entry locks one of [fields], matching the
  /// document layer: wildcard `*`, exact match, or parent/child path prefix.
  void _requireClipFieldsWritable(Map clip, List<String> fields) {
    final locked = clip['lockedFields'];
    if (locked is! List) return;
    for (final raw in locked) {
      if (raw is! String) continue;
      final k = raw;
      for (final f in fields) {
        if (k == '*' || k == f || k.startsWith('$f.') || f.startsWith('$k.')) {
          throw const StudioException('FIELD_LOCKED', 'editorial');
        }
      }
    }
  }

  /// Roll / Slide need a constant linear rate on every trimmed member and
  /// refuse `studio.fx/speedCurve` hosts.
  void _requireLinearNoSpeedCurve(Map<String, dynamic> d, Map clip) {
    if (clipHasSpeedCurveEffect(d, clip['id'] as String)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'speed-curve');
    }
    final tm = clip['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear' || tm['rate'] is! Map) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'non-linear timeMap',
      );
    }
  }

  void _rollEdit(Map<String, dynamic> d, RollEditOp op) {
    final leftLoc = _locateMedia(d, op.leftId);
    final rightLoc = _locateMedia(d, op.rightId);
    if (leftLoc.track['id'] != rightLoc.track['id'] ||
        _end(leftLoc.clip) != _start(rightLoc.clip)) {
      throw const StudioException(clipsNotAdjacent, 'roll');
    }
    final lefts = op.includeLinks
        ? _linkMembers(d, leftLoc.clip)
        : <Map>[leftLoc.clip];
    final rights = op.includeLinks
        ? _linkMembers(d, rightLoc.clip)
        : <Map>[rightLoc.clip];
    for (final c in [...lefts, ...rights]) {
      final loc = _locateMedia(d, c['id'] as String);
      _requireWritable(loc.track, moving: false);
      _requireClipFieldsWritable(c, const [
        'timelineRange',
        'sourceRange',
        'timeMap',
      ]);
      _requireLinearNoSpeedCurve(d, c);
    }
    if (op.delta == Q.of(0)) return;

    // Pair every left member with a same-track adjacent right member.
    final pairs = <(Map, Map)>[];
    final usedRights = <String>{};
    for (final a in lefts) {
      Map? partner;
      for (final b in rights) {
        if (b['trackId'] == a['trackId'] && _end(a) == _start(b)) {
          partner = b;
          break;
        }
      }
      if (partner == null) {
        throw const StudioException(clipsNotAdjacent, 'roll');
      }
      usedRights.add(partner['id'] as String);
      pairs.add((a, partner));
    }
    if (usedRights.length != rights.length) {
      throw const StudioException(clipsNotAdjacent, 'roll');
    }
    for (final (a, b) in pairs) {
      final newLeftDur = _duration(a) + op.delta;
      final newRightDur = _duration(b) - op.delta;
      if (newLeftDur <= Q.of(0) || newRightDur <= Q.of(0)) {
        throw const StudioException(clipTooShort, 'roll');
      }
    }

    final sourceAbs = snapshotSourceCaptionAbsolutes(d);
    for (final (a, b) in pairs) {
      final ra = _rate(a);
      final rb = _rate(b);
      a['timelineRange']['duration'] = (_duration(a) + op.delta).toJson();
      a['sourceRange']['duration'] =
          (_q(a['sourceRange']['duration']) + ra * op.delta).toJson();
      b['timelineRange']['start'] = (_start(b) + op.delta).toJson();
      b['timelineRange']['duration'] = (_duration(b) - op.delta).toJson();
      b['sourceRange']['start'] =
          (_q(b['sourceRange']['start']) + rb * op.delta).toJson();
      b['sourceRange']['duration'] =
          (_q(b['sourceRange']['duration']) - rb * op.delta).toJson();
    }
    for (final (a, b) in pairs) {
      final la = _locateMedia(d, a['id'] as String);
      final lb = _locateMedia(d, b['id'] as String);
      _requireGrid(la.sequence, la.track, _start(a));
      _requireGrid(la.sequence, la.track, _end(a));
      _requireGrid(lb.sequence, lb.track, _start(b));
      _requireGrid(lb.sequence, lb.track, _end(b));
      _requireClipBounds(d, a);
      _requireClipBounds(d, b);
    }
    _recomputeDuration(d);
    if (findTransitionConflictsInJson(d).isNotEmpty) {
      throw const StudioException(
        'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL',
        'roll',
      );
    }
    applySourceCaptionAbsolutes(d, sourceAbs);
    followClipLocalCaptions(d);
  }

  void _slipClip(Map<String, dynamic> d, SlipClipOp op) {
    final primary = _locateMedia(d, op.clipId);
    final members = op.includeLinks
        ? _linkMembers(d, primary.clip)
        : <Map>[primary.clip];
    for (final c in members) {
      final loc = _locateMedia(d, c['id'] as String);
      _requireWritable(loc.track, moving: false);
      _requireClipFieldsWritable(c, const ['sourceRange']);
    }
    if (op.sourceDelta == Q.of(0)) return;
    final sourceAbs = snapshotSourceCaptionAbsolutes(d);
    for (final c in members) {
      c['sourceRange']['start'] =
          (_q(c['sourceRange']['start']) + op.sourceDelta).toJson();
      _requireClipBounds(d, c);
    }
    applySourceCaptionAbsolutes(d, sourceAbs);
  }

  void _slideClip(Map<String, dynamic> d, SlideClipOp op) {
    final leftLoc = _locateMedia(d, op.leftId);
    final midLoc = _locateMedia(d, op.clipId);
    final rightLoc = _locateMedia(d, op.rightId);
    if (leftLoc.track['id'] != midLoc.track['id'] ||
        midLoc.track['id'] != rightLoc.track['id'] ||
        _end(leftLoc.clip) != _start(midLoc.clip) ||
        _end(midLoc.clip) != _start(rightLoc.clip)) {
      throw const StudioException(clipsNotAdjacent, 'slide');
    }
    final lefts = op.includeLinks
        ? _linkMembers(d, leftLoc.clip)
        : <Map>[leftLoc.clip];
    final mids = op.includeLinks
        ? _linkMembers(d, midLoc.clip)
        : <Map>[midLoc.clip];
    final rights = op.includeLinks
        ? _linkMembers(d, rightLoc.clip)
        : <Map>[rightLoc.clip];
    for (final c in [...lefts, ...mids, ...rights]) {
      final loc = _locateMedia(d, c['id'] as String);
      _requireWritable(loc.track, moving: true);
      _requireClipFieldsWritable(c, const [
        'timelineRange',
        'sourceRange',
        'timeMap',
      ]);
    }
    for (final c in [...lefts, ...rights]) {
      _requireLinearNoSpeedCurve(d, c);
    }
    if (op.delta == Q.of(0)) return;

    // Pair every mid member with same-track adjacent left and right members.
    final triples = <(Map, Map, Map)>[];
    final usedLefts = <String>{};
    final usedRights = <String>{};
    for (final m in mids) {
      Map? leftPartner;
      Map? rightPartner;
      for (final a in lefts) {
        if (a['trackId'] == m['trackId'] && _end(a) == _start(m)) {
          leftPartner = a;
          break;
        }
      }
      for (final b in rights) {
        if (b['trackId'] == m['trackId'] && _end(m) == _start(b)) {
          rightPartner = b;
          break;
        }
      }
      if (leftPartner == null || rightPartner == null) {
        throw const StudioException(clipsNotAdjacent, 'slide');
      }
      usedLefts.add(leftPartner['id'] as String);
      usedRights.add(rightPartner['id'] as String);
      triples.add((leftPartner, m, rightPartner));
    }
    if (usedLefts.length != lefts.length ||
        usedRights.length != rights.length) {
      throw const StudioException(clipsNotAdjacent, 'slide');
    }
    for (final (a, _, b) in triples) {
      final newLeftDur = _duration(a) + op.delta;
      final newRightDur = _duration(b) - op.delta;
      if (newLeftDur <= Q.of(0) || newRightDur <= Q.of(0)) {
        throw const StudioException(clipTooShort, 'slide');
      }
    }

    final sourceAbs = snapshotSourceCaptionAbsolutes(d);
    for (final (a, m, b) in triples) {
      final ra = _rate(a);
      final rb = _rate(b);
      a['timelineRange']['duration'] = (_duration(a) + op.delta).toJson();
      a['sourceRange']['duration'] =
          (_q(a['sourceRange']['duration']) + ra * op.delta).toJson();
      m['timelineRange']['start'] = (_start(m) + op.delta).toJson();
      b['timelineRange']['start'] = (_start(b) + op.delta).toJson();
      b['timelineRange']['duration'] = (_duration(b) - op.delta).toJson();
      b['sourceRange']['start'] =
          (_q(b['sourceRange']['start']) + rb * op.delta).toJson();
      b['sourceRange']['duration'] =
          (_q(b['sourceRange']['duration']) - rb * op.delta).toJson();
    }
    for (final (a, m, b) in triples) {
      final la = _locateMedia(d, a['id'] as String);
      _requireGrid(la.sequence, la.track, _start(a));
      _requireGrid(la.sequence, la.track, _end(a));
      _requireGrid(la.sequence, la.track, _start(m));
      _requireGrid(la.sequence, la.track, _end(m));
      _requireGrid(la.sequence, la.track, _start(b));
      _requireGrid(la.sequence, la.track, _end(b));
      _requireClipBounds(d, a);
      _requireClipBounds(d, b);
    }
    _recomputeDuration(d);
    if (findTransitionConflictsInJson(d).isNotEmpty) {
      throw const StudioException(
        'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL',
        'slide',
      );
    }
    applySourceCaptionAbsolutes(d, sourceAbs);
    followClipLocalCaptions(d);
  }

  void _detachAudio(Map<String, dynamic> d, DetachAudioOp op) {
    final groups = d['linkGroups'] as List;
    Map? group;
    if (op.groupId != null) {
      for (final raw in groups) {
        if (raw['id'] == op.groupId) {
          group = raw as Map;
          break;
        }
      }
    } else {
      final loc = _locateMedia(d, op.clipId!);
      final gid = loc.clip['linkGroupId'];
      if (gid == null) {
        throw const StudioException(notLinked, 'detach');
      }
      for (final raw in groups) {
        if (raw['id'] == gid) {
          group = raw as Map;
          break;
        }
      }
    }
    if (group == null) {
      throw const StudioException(linkGroupNotFound, 'detach');
    }
    for (final member in group['members'] as List) {
      final loc = _locateMedia(d, member['clipId'] as String);
      _requireWritable(loc.track, moving: false);
      loc.clip['linkGroupId'] = null;
    }
    groups.remove(group);
  }

  void _relinkAudio(
    Map<String, dynamic> d,
    RelinkAudioOp op,
    NleIdAllocator alloc,
  ) {
    final video = _locateMedia(d, op.videoClipId);
    final audio = _locateMedia(d, op.audioClipId);
    if (video.track['kind'] != 'video' || audio.track['kind'] != 'audio') {
      throw const StudioException(linkTrackMismatch, 'relink');
    }
    _requireWritable(video.track, moving: false);
    _requireWritable(audio.track, moving: false);
    if (video.clip['linkGroupId'] != null || audio.clip['linkGroupId'] != null) {
      throw const StudioException(alreadyLinked, 'relink');
    }
    final groupId = op.newGroupId ?? alloc();
    final groups = d['linkGroups'] as List;
    if (groups.any((g) => g['id'] == groupId)) {
      throw StudioException(duplicateId, groupId);
    }
    video.clip['linkGroupId'] = groupId;
    audio.clip['linkGroupId'] = groupId;
    groups.add({
      'id': groupId,
      'anchorClipId': video.clip['id'],
      'syncPolicy': 'preserve',
      'members': [
        {'clipId': video.clip['id'], 'offset': Q.of(0).toJson()},
        {
          'clipId': audio.clip['id'],
          'offset': (_start(audio.clip) - _start(video.clip)).toJson(),
        },
      ],
    });
  }

  void _splitEditJlCut(
    Map<String, dynamic> d,
    SplitEditJLCutOp op,
    NleIdAllocator alloc,
  ) {
    final video = _locateMedia(d, op.videoClipId);
    final audio = _locateMedia(d, op.audioClipId);
    if (video.track['kind'] != 'video' || audio.track['kind'] != 'audio') {
      throw const StudioException(linkTrackMismatch, 'jl-cut');
    }
    final gid = video.clip['linkGroupId'];
    if (gid == null || gid != audio.clip['linkGroupId']) {
      throw const StudioException(notLinked, 'jl-cut');
    }
    _requireWritable(video.track, moving: false);
    _requireWritable(audio.track, moving: false);
    if (op.delta == Q.of(0)) return;

    final loc = op.target == 'audio' ? audio : video;
    final clip = loc.clip;
    if (op.edge == 'in') {
      final newDuration = _duration(clip) - op.delta;
      if (newDuration <= Q.of(0)) {
        throw const StudioException(clipTooShort, 'jl-cut');
      }
      final newStart = _start(clip) + op.delta;
      if (newStart < Q.of(0)) {
        throw const StudioException(negativeDuration, 'jl-cut');
      }
      final rate = _rate(clip);
      clip['timelineRange']['start'] = newStart.toJson();
      clip['timelineRange']['duration'] = newDuration.toJson();
      clip['sourceRange']['start'] =
          (_q(clip['sourceRange']['start']) + rate * op.delta).toJson();
      clip['sourceRange']['duration'] =
          (_q(clip['sourceRange']['duration']) - rate * op.delta).toJson();
    } else {
      final newDuration = _duration(clip) + op.delta;
      if (newDuration <= Q.of(0)) {
        throw const StudioException(clipTooShort, 'jl-cut');
      }
      final rate = _rate(clip);
      clip['timelineRange']['duration'] = newDuration.toJson();
      clip['sourceRange']['duration'] =
          (_q(clip['sourceRange']['duration']) + rate * op.delta).toJson();
    }
    _requireGrid(loc.sequence, loc.track, _start(clip));
    _requireGrid(loc.sequence, loc.track, _end(clip));
    _requireClipBounds(d, clip);

    // Independent edges must not collide with other media on the same track.
    for (final item in loc.track['items'] as List) {
      if (item['id'] == clip['id'] || item['source'] == null) continue;
      if (_rangesOverlap(clip, item as Map)) {
        throw const StudioException(overlappingClips, 'jl-cut');
      }
    }

    final groups = d['linkGroups'] as List;
    for (final raw in groups) {
      if (raw['id'] != gid) continue;
      for (final member in raw['members'] as List) {
        if (member['clipId'] == audio.clip['id']) {
          member['offset'] =
              (_start(audio.clip) - _start(video.clip)).toJson();
        }
      }
    }
    _repack(loc.track, alloc);
    _recomputeDuration(d);
  }

  void _createCompound(
    Map<String, dynamic> d,
    CreateCompoundClipOp op,
    NleIdAllocator alloc,
  ) {
    if ((d['sequences'] as List).any((s) => s['id'] == op.newSequenceId)) {
      throw StudioException(duplicateId, op.newSequenceId);
    }
    if (op.clipIds.toSet().length != op.clipIds.length) {
      throw const StudioException(duplicateId, 'create-compound');
    }
    final located = <String, ({Map sequence, Map track, Map clip})>{};
    for (final id in op.clipIds) {
      located[id] = _locateMedia(d, id);
    }
    final hostIds = {for (final loc in located.values) loc.sequence['id']};
    if (hostIds.length != 1) {
      throw const StudioException(compoundCrossSequence, 'create');
    }
    final host = located.values.first.sequence;
    for (final loc in located.values) {
      _requireWritable(loc.track, moving: false);
    }

    final groups = d['linkGroups'] as List;
    for (final loc in located.values) {
      final gid = loc.clip['linkGroupId'];
      if (gid == null) continue;
      final group = groups.cast<Map>().where((g) => g['id'] == gid);
      if (group.isEmpty) {
        throw StudioException(linkGroupNotFound, gid as String);
      }
      final members = [
        for (final m in group.single['members'] as List) m['clipId'] as String,
      ];
      if (!members.every(op.clipIds.contains)) {
        throw StudioException(compoundExternalLink, gid as String);
      }
    }

    var boundStart = _start(located.values.first.clip);
    var boundEnd = _end(located.values.first.clip);
    for (final loc in located.values) {
      if (_start(loc.clip) < boundStart) boundStart = _start(loc.clip);
      if (_end(loc.clip) > boundEnd) boundEnd = _end(loc.clip);
    }
    final span = boundEnd - boundStart;
    if (span <= Q.of(0)) {
      throw const StudioException(negativeDuration, 'compound');
    }

    final participating = <String, Map>{};
    for (final loc in located.values) {
      participating[loc.track['id'] as String] = loc.track;
    }
    for (final track in participating.values) {
      for (final item in track['items'] as List) {
        if (op.clipIds.contains(item['id'])) continue;
        if (item['source'] == null) continue;
        if (_start(item as Map) < boundEnd && _end(item) > boundStart) {
          throw const StudioException(compoundCollision, 'create');
        }
      }
    }

    final childTracks = <Map<String, dynamic>>[];
    final parentNests = <({Map track, Map nest})>[];
    final nestByKind = <String, Map<String, dynamic>>{};
    var trackOrder = 0;
    final childVersion = '1';
    final sortedTracks = participating.values.toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

    for (final parentTrack in sortedTracks) {
      final childTrackId = alloc();
      final moved = [
        for (final loc in located.values)
          if (loc.track['id'] == parentTrack['id'])
            _clone(loc.clip) as Map<String, dynamic>,
      ]..sort((a, b) => _start(a).compareTo(_start(b)));
      for (final clip in moved) {
        clip['trackId'] = childTrackId;
        clip['timelineRange'] = {
          'start': (_start(clip) - boundStart).toJson(),
          'duration': _duration(clip).toJson(),
        };
      }
      final childTrack = _clone(parentTrack) as Map<String, dynamic>;
      childTrack['id'] = childTrackId;
      childTrack['sequenceId'] = op.newSequenceId;
      childTrack['order'] = trackOrder++;
      childTrack['items'] = moved;
      _repack(childTrack, alloc);
      childTracks.add(childTrack);

      final nestId = alloc();
      final nest = <String, dynamic>{
        'id': nestId,
        'name': op.name,
        'version': '1',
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
          'id': op.newSequenceId,
          'version': childVersion,
          'streamId': null,
        },
        'sourceRange': {
          'start': Q.of(0).toJson(),
          'duration': span.toJson(),
        },
        'timelineRange': {
          'start': boundStart.toJson(),
          'duration': span.toJson(),
        },
        'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
      };
      nestByKind[parentTrack['kind'] as String] = nest;
      parentNests.add((track: parentTrack, nest: nest));
    }

    final child = _clone(host) as Map<String, dynamic>;
    child['id'] = op.newSequenceId;
    child['name'] = op.name;
    child['version'] = childVersion;
    child['duration'] = span.toJson();
    child['markerIds'] = <dynamic>[];
    child['tracks'] = childTracks;
    (d['sequences'] as List).add(child);

    if (nestByKind.containsKey('video') && nestByKind.containsKey('audio')) {
      final groupId = alloc();
      final video = nestByKind['video']!;
      final audio = nestByKind['audio']!;
      video['linkGroupId'] = groupId;
      audio['linkGroupId'] = groupId;
      groups.add({
        'id': groupId,
        'anchorClipId': video['id'],
        'syncPolicy': 'preserve',
        'members': [
          {'clipId': video['id'], 'offset': Q.of(0).toJson()},
          {'clipId': audio['id'], 'offset': Q.of(0).toJson()},
        ],
      });
    }

    for (final pair in parentNests) {
      final kept = <dynamic>[];
      for (final item in pair.track['items'] as List) {
        if (op.clipIds.contains(item['id'])) continue;
        if (item['source'] == null) {
          final s = _start(item as Map), e = _end(item);
          if (s >= boundStart && e <= boundEnd) continue;
        }
        kept.add(item);
      }
      kept.add(pair.nest);
      pair.track['items'] = kept;
      _repack(pair.track, alloc);
    }

    _validateNests(d);
    _recomputeDuration(d);
  }

  void _decomposeCompound(
    Map<String, dynamic> d,
    DecomposeCompoundClipOp op,
    NleIdAllocator alloc,
  ) {
    if (op.onlySelected) {
      _decomposeSelectedCompound(d, op, alloc);
      return;
    }
    final nestLoc = _locateMedia(d, op.clipId);
    final source = nestLoc.clip['source'] as Map;
    if (source['kind'] != 'sequence') {
      throw const StudioException(compoundNotFound, 'decompose');
    }
    _requireWritable(nestLoc.track, moving: false);
    final childId = source['id'] as String;
    final child = _sequence(d, childId);
    final parent = nestLoc.sequence;

    // Expand every nest clip on this parent that pins the same child.
    final nests = <({Map track, Map clip})>[];
    for (final track in parent['tracks'] as List) {
      for (final item in track['items'] as List) {
        final src = item['source'];
        if (src is Map &&
            src['kind'] == 'sequence' &&
            src['id'] == childId) {
          _requireWritable(track as Map, moving: false);
          nests.add((track: track, clip: item as Map));
        }
      }
    }
    if (nests.isEmpty) {
      throw const StudioException(compoundNotFound, 'decompose');
    }

    final childTracks = [
      for (final t in child['tracks'] as List) t as Map,
    ]..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

    for (final nest in nests) {
      final boundStart = _start(nest.clip);
      final kind = nest.track['kind'];
      final sameKind = [
        for (final t in childTracks)
          if (t['kind'] == kind) t,
      ];
      // Match by relative order among the parent nest clips of this kind.
      final parentSameKind = [
        for (final n in nests)
          if (n.track['kind'] == kind) n,
      ]..sort(
          (a, b) => (a.track['order'] as int).compareTo(b.track['order'] as int),
        );
      final index = parentSameKind.indexWhere(
        (n) => n.clip['id'] == nest.clip['id'],
      );
      if (index < 0 || index >= sameKind.length) {
        throw const StudioException(compoundNotFound, 'track-map');
      }
      final childTrack = sameKind[index];
      final restored = <Map<String, dynamic>>[];
      for (final item in childTrack['items'] as List) {
        if (item['source'] == null) continue;
        final clone = _clone(item) as Map<String, dynamic>;
        clone['trackId'] = nest.track['id'];
        clone['timelineRange'] = {
          'start': (_start(clone) + boundStart).toJson(),
          'duration': _duration(clone).toJson(),
        };
        restored.add(clone);
      }
      final kept = <dynamic>[];
      for (final item in nest.track['items'] as List) {
        if (item['id'] == nest.clip['id']) continue;
        kept.add(item);
      }
      kept.addAll(restored);
      nest.track['items'] = kept;
      _repack(nest.track, alloc);
    }

    // Drop a parent-only link group that only tied the nest pair together.
    final nestIds = {for (final n in nests) n.clip['id'] as String};
    final groups = d['linkGroups'] as List;
    groups.removeWhere((raw) {
      final members = [
        for (final m in raw['members'] as List) m['clipId'] as String,
      ];
      return members.isNotEmpty && members.every(nestIds.contains);
    });

    // Remove the child sequence when nothing else still pins it.
    var stillPinned = false;
    for (final seq in d['sequences'] as List) {
      if (seq['id'] == childId) continue;
      for (final track in seq['tracks'] as List) {
        for (final item in track['items'] as List) {
          final src = item['source'];
          if (src is Map && src['kind'] == 'sequence' && src['id'] == childId) {
            stillPinned = true;
          }
        }
      }
    }
    if (!stillPinned) {
      (d['sequences'] as List).removeWhere((s) => s['id'] == childId);
    }
    _validateNests(d);
    _recomputeDuration(d);
  }

  static const _compoundDecomposeUnsupported = 'COMPOUND_DECOMPOSE_UNSUPPORTED';

  void _decomposeSelectedCompound(
    Map<String, dynamic> d,
    DecomposeCompoundClipOp op,
    NleIdAllocator alloc,
  ) {
    ({Map sequence, Map track, Map clip})? locateOptional(String id) {
      for (final seq in d['sequences'] as List) {
        for (final track in seq['tracks'] as List) {
          for (final item in track['items'] as List) {
            if (item['id'] == id && item['source'] != null) {
              return (
                sequence: seq as Map,
                track: track as Map,
                clip: item as Map,
              );
            }
          }
        }
      }
      return null;
    }

    final primaryLoc = locateOptional(op.clipId);
    if (primaryLoc == null) {
      throw StudioException(compoundNotFound, op.clipId);
    }
    final primarySrc = primaryLoc.clip['source'] as Map;
    if (primarySrc['kind'] != 'sequence') {
      throw const StudioException(compoundNotFound, 'decompose-selected');
    }
    final childId = primarySrc['id'] as String;
    final child = _sequence(d, childId);
    final parent = primaryLoc.sequence;

    // Resolve single-instance scope: primary clip, or canonical 2-member linked A/V pair.
    final groups = d['linkGroups'] as List;
    final primaryGid = primaryLoc.clip['linkGroupId'];
    final matchingGroups = <Map>[];
    for (final raw in groups) {
      final g = raw as Map;
      final hasMember = (g['members'] as List).any(
        (m) => (m as Map)['clipId'] == primaryLoc.clip['id'],
      );
      if (hasMember || (primaryGid != null && g['id'] == primaryGid)) {
        matchingGroups.add(g);
      }
    }

    final List<({Map sequence, Map track, Map clip})> instanceNests;
    String? outerLinkGroupId;
    if (primaryGid == null && matchingGroups.isEmpty) {
      instanceNests = [primaryLoc];
    } else {
      if (primaryGid == null || matchingGroups.length != 1) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-link-group',
        );
      }
      final g = matchingGroups.single;
      final members = g['members'] as List;
      if (g['id'] != primaryGid || members.length != 2) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-link-group',
        );
      }
      final memberLocs = <({Map sequence, Map track, Map clip})>[];
      for (final m in members) {
        final loc = locateOptional((m as Map)['clipId'] as String);
        if (loc == null) {
          throw const StudioException(
            _compoundDecomposeUnsupported,
            'outer-link-group',
          );
        }
        memberLocs.add(loc);
      }
      final a = memberLocs[0], b = memberLocs[1];
      final kinds = {a.track['kind'], b.track['kind']};
      final srcA = a.clip['source'] as Map, srcB = b.clip['source'] as Map;
      final canonicalPair =
          a.clip['linkGroupId'] == g['id'] &&
          b.clip['linkGroupId'] == g['id'] &&
          a.sequence['id'] == parent['id'] &&
          b.sequence['id'] == parent['id'] &&
          kinds.length == 2 &&
          kinds.contains('video') &&
          kinds.contains('audio') &&
          srcA['kind'] == 'sequence' &&
          srcB['kind'] == 'sequence' &&
          srcA['id'] == childId &&
          srcB['id'] == childId &&
          srcA['version'] == primarySrc['version'] &&
          srcB['version'] == primarySrc['version'] &&
          _start(a.clip) == _start(b.clip) &&
          _duration(a.clip) == _duration(b.clip) &&
          _q(a.clip['sourceRange']['start']) ==
              _q(b.clip['sourceRange']['start']) &&
          _q(a.clip['sourceRange']['duration']) ==
              _q(b.clip['sourceRange']['duration']);
      if (!canonicalPair) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-link-group',
        );
      }
      memberLocs.sort(
        (x, y) => (x.track['order'] as int).compareTo(y.track['order'] as int),
      );
      instanceNests = memberLocs;
      outerLinkGroupId = g['id'] as String;
    }

    final instanceNestIds = {
      for (final n in instanceNests) n.clip['id'] as String,
    };
    final nestStart = _start(primaryLoc.clip);
    final childDur = _q(child['duration']);
    final effects = d['effects'] as List;
    final transitions = d['transitions'] as List;
    final captions = d['captions'] as List;
    final markers = d['markers'] as List;
    final selectionGroups = d['selectionGroups'] as List? ?? const [];

    // 1. Track locks & outer field locks.
    for (final n in instanceNests) {
      _requireWritable(n.track, moving: false);
      final lockedFields = n.clip['lockedFields'] as List?;
      if (lockedFields != null && lockedFields.isNotEmpty) {
        throw const StudioException('FIELD_LOCKED', 'decompose-selected');
      }
    }
    final childTracks = [
      for (final t in child['tracks'] as List) t as Map,
    ]..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
    final childTrackIds = <String>{};
    for (final ct in childTracks) {
      _requireWritable(ct, moving: false);
      childTrackIds.add(ct['id'] as String);
    }

    // 2. Outer clip state: historical pin, trimmed, retimed, effects, disabled.
    for (final n in instanceNests) {
      final clip = n.clip;
      final src = clip['source'] as Map;
      if (src['version'] != child['version']) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'historical-pin',
        );
      }
      if (_q(clip['sourceRange']['start']) != Q.of(0) ||
          _q(clip['sourceRange']['duration']) != childDur ||
          _duration(clip) != childDur) {
        throw const StudioException(_compoundDecomposeUnsupported, 'trimmed');
      }
      final tm = clip['timeMap'];
      if (tm is! Map ||
          tm['kind'] != 'linear' ||
          tm['rate'] is! Map ||
          _q(tm['rate']) != Q.of(1)) {
        throw const StudioException(_compoundDecomposeUnsupported, 'retimed');
      }
      final cid = clip['id'] as String;
      for (final rawE in effects) {
        final e = rawE as Map;
        final owner = e['owner'] as Map?;
        if (owner != null && owner['kind'] == 'clip' && owner['id'] == cid) {
          if (e['type'] == 'studio.fx/speedCurve') {
            throw const StudioException(
              _compoundDecomposeUnsupported,
              'retimed',
            );
          }
          throw const StudioException(
            _compoundDecomposeUnsupported,
            'outer-effects-or-disabled',
          );
        }
      }
      if (clip['enabled'] == false ||
          ((clip['effectIds'] as List?)?.isNotEmpty ?? false)) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-effects-or-disabled',
        );
      }
    }

    // 3. Outer transitions, anchored captions, anchored markers.
    for (final rawTr in transitions) {
      final tr = rawTr as Map;
      if (instanceNestIds.contains(tr['leftClipId']) ||
          instanceNestIds.contains(tr['rightClipId'])) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-transition',
        );
      }
    }
    for (final rawCap in captions) {
      final cap = rawCap as Map;
      final anchor = cap['anchor'] as Map?;
      if (anchor != null && instanceNestIds.contains(anchor['clipId'])) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-caption-anchor',
        );
      }
    }
    for (final rawMk in markers) {
      final mk = rawMk as Map;
      final anchor = mk['anchor'] as Map?;
      if (anchor != null && instanceNestIds.contains(anchor['clipId'])) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'outer-marker-anchor',
        );
      }
    }

    // 4. Selection groups on outer nests OR any inner clip (never touch selectionGroups).
    final innerClipIds = <String>{};
    for (final ct in childTracks) {
      for (final item in ct['items'] as List) {
        if (item['source'] != null) {
          if (item['selectionGroupId'] != null) {
            throw const StudioException(
              _compoundDecomposeUnsupported,
              'selection-group',
            );
          }
          innerClipIds.add(item['id'] as String);
        }
      }
    }
    for (final n in instanceNests) {
      if (n.clip['selectionGroupId'] != null) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'selection-group',
        );
      }
    }
    final checkedSelIds = <String>{...instanceNestIds, ...innerClipIds};
    for (final rawSg in selectionGroups) {
      final sg = rawSg as Map;
      for (final cid in sg['memberClipIds'] as List? ?? const []) {
        if (checkedSelIds.contains(cid)) {
          throw const StudioException(
            _compoundDecomposeUnsupported,
            'selection-group',
          );
        }
      }
    }

    // 5. Child sequence-level effects & child track-level effects (including disabled).
    if ((child['effectIds'] as List?)?.isNotEmpty ?? false) {
      throw const StudioException(
        _compoundDecomposeUnsupported,
        'child-sequence-effect',
      );
    }
    for (final ct in childTracks) {
      if ((ct['effectIds'] as List?)?.isNotEmpty ?? false) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'child-track-effect',
        );
      }
    }
    for (final rawE in effects) {
      final e = rawE as Map;
      final owner = e['owner'] as Map?;
      if (owner == null) continue;
      if (owner['kind'] == 'sequence' && owner['id'] == childId) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'child-sequence-effect',
        );
      }
      if (owner['kind'] == 'track' && childTrackIds.contains(owner['id'])) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'child-track-effect',
        );
      }
    }

    // 6. Child vs parent sequence format / color / sampleRate / non-transparent backgroundRGBA.
    final cCanvas = child['canvas'] as Map;
    final pCanvas = parent['canvas'] as Map;
    final cFr = child['frameRate'] as Map;
    final pFr = parent['frameRate'] as Map;
    final frMismatch =
        (cFr['n'] as int) * (pFr['d'] as int) !=
        (pFr['n'] as int) * (cFr['d'] as int);
    final formatMismatch =
        cCanvas['width'] != pCanvas['width'] ||
        cCanvas['height'] != pCanvas['height'] ||
        _q(cCanvas['pixelAspect']) != _q(pCanvas['pixelAspect']) ||
        frMismatch ||
        child['sampleRate'] != parent['sampleRate'] ||
        child['workingColor'] != parent['workingColor'] ||
        child['outputColor'] != parent['outputColor'];
    if (formatMismatch) {
      throw const StudioException(
        _compoundDecomposeUnsupported,
        'sequence-format-mismatch',
      );
    }
    final cBg = child['backgroundRGBA'] as List;
    final pBg = parent['backgroundRGBA'] as List;
    if ((cBg[3] as num).toDouble() > 0) {
      for (var i = 0; i < 4; i++) {
        if ((cBg[i] as num).toDouble() != (pBg[i] as num).toDouble()) {
          throw const StudioException(
            _compoundDecomposeUnsupported,
            'sequence-background-mismatch',
          );
        }
      }
    }

    // 7. Captions referencing child tracks & bidirectional media track kind matching.
    for (final rawCap in captions) {
      final cap = rawCap as Map;
      if (childTrackIds.contains(cap['trackId'])) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'child-captions',
        );
      }
    }
    final nonEmptyChildTracks = <Map>[];
    for (final ct in childTracks) {
      if (ct['solo'] == true) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'child-track-routing-mismatch',
        );
      }
      final hasMedia = (ct['items'] as List).any(
        (item) => (item as Map)['source'] != null,
      );
      if (!hasMedia) continue;
      final kind = ct['kind'] as String;
      if (kind != 'video' && kind != 'audio') {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'unsupported-track-kind',
        );
      }
      nonEmptyChildTracks.add(ct);
    }
    final nonEmptyChildKinds = {
      for (final ct in nonEmptyChildTracks) ct['kind'] as String,
    };
    final outerByKind = <String, ({Map sequence, Map track, Map clip})>{
      for (final n in instanceNests) n.track['kind'] as String: n,
    };
    if (nonEmptyChildKinds.length != outerByKind.length ||
        !nonEmptyChildKinds.containsAll(outerByKind.keys)) {
      throw const StudioException(
        _compoundDecomposeUnsupported,
        'track-kind-mismatch',
      );
    }

    // 8. Child track routing fidelity (muted / busId must match outer track).
    for (final ct in nonEmptyChildTracks) {
      final outerTrack = outerByKind[ct['kind'] as String]!.track;
      if (ct['muted'] != outerTrack['muted'] ||
          ct['busId'] != outerTrack['busId']) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'child-track-routing-mismatch',
        );
      }
    }

    // 9. Reject inner link groups that cross outside the child sequence.
    for (final rawG in groups) {
      final g = rawG as Map;
      final mems = [
        for (final m in g['members'] as List) (m as Map)['clipId'] as String,
      ];
      final anyIn = mems.any(innerClipIds.contains);
      if (anyIn && !mems.every(innerClipIds.contains)) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'inner-external-link',
        );
      }
    }

    // 10. Destination overlap pre-flight (explicitly excluding removed outer nests).
    final childTracksByKind = <String, List<Map>>{};
    for (final ct in nonEmptyChildTracks) {
      childTracksByKind.putIfAbsent(ct['kind'] as String, () => <Map>[]).add(ct);
    }
    for (final entry in outerByKind.entries) {
      final outerTrack = entry.value.track;
      final firstChildTrack = childTracksByKind[entry.key]!.first;
      for (final rawInner in firstChildTrack['items'] as List) {
        final inner = rawInner as Map;
        if (inner['source'] == null) continue;
        final s = nestStart + _start(inner);
        final e = s + _duration(inner);
        for (final rawExisting in outerTrack['items'] as List) {
          final existing = rawExisting as Map;
          if (existing['source'] == null) continue;
          if (instanceNestIds.contains(existing['id'])) continue;
          if (s < _end(existing) && _start(existing) < e) {
            throw const StudioException(overlappingClips, 'decompose-selected');
          }
        }
      }
    }

    // Collect all existing document IDs so newly allocated IDs never collide
    // even when callers reuse a default NleEngine allocator across turns.
    final usedIds = <String>{};
    for (final seq in d['sequences'] as List) {
      usedIds.add((seq as Map)['id'] as String);
      for (final tr in seq['tracks'] as List) {
        usedIds.add((tr as Map)['id'] as String);
        for (final it in tr['items'] as List) {
          usedIds.add((it as Map)['id'] as String);
        }
      }
    }
    for (final e in effects) {
      usedIds.add((e as Map)['id'] as String);
      for (final kf in (e['keyframes'] as List? ?? const [])) {
        usedIds.add((kf as Map)['id'] as String);
      }
    }
    for (final t in transitions) {
      usedIds.add((t as Map)['id'] as String);
    }
    for (final g in groups) {
      usedIds.add((g as Map)['id'] as String);
    }
    for (final m in markers) {
      usedIds.add((m as Map)['id'] as String);
    }
    for (final c in captions) {
      usedIds.add((c as Map)['id'] as String);
    }
    for (final sg in selectionGroups) {
      usedIds.add((sg as Map)['id'] as String);
    }
    String freshId() {
      var id = alloc();
      while (usedIds.contains(id)) {
        id = alloc();
      }
      usedIds.add(id);
      return id;
    }

    // --- All pre-flight checks passed. Determine shared vs unshared child sequence. ---
    var isShared = false;
    for (final seq in d['sequences'] as List) {
      if (seq['id'] == childId) continue;
      for (final track in seq['tracks'] as List) {
        for (final item in track['items'] as List) {
          final src = item['source'];
          if (src is Map &&
              src['kind'] == 'sequence' &&
              src['id'] == childId &&
              !instanceNestIds.contains(item['id'])) {
            isShared = true;
            break;
          }
        }
        if (isShared) break;
      }
      if (isShared) break;
    }

    // Map child tracks to target parent tracks; insert extra tracks above outer track.
    final parentTracks = parent['tracks'] as List;
    parentTracks.sort(
      (a, b) => ((a as Map)['order'] as int).compareTo((b as Map)['order'] as int),
    );
    final childTrackToParent = <String, Map>{};
    final affectedParentTracks = <Map>[];
    for (final n in instanceNests) {
      final kind = n.track['kind'] as String;
      final sameKind = childTracksByKind[kind]!;
      childTrackToParent[sameKind.first['id'] as String] = n.track;
      affectedParentTracks.add(n.track);
      if (sameKind.length > 1) {
        var insertIdx = parentTracks.indexWhere(
          (t) => (t as Map)['id'] == n.track['id'],
        );
        for (var i = 1; i < sameKind.length; i++) {
          final ct = sameKind[i];
          final newTrack = <String, dynamic>{
            'id': freshId(),
            'sequenceId': parent['id'],
            'name': ct['name'],
            'kind': kind,
            'order': 0,
            'locked': false,
            'muted': n.track['muted'],
            'solo': false,
            'syncLock': n.track['syncLock'],
            'targeted': false,
            'busId': n.track['busId'],
            'items': <dynamic>[],
          };
          insertIdx += 1;
          parentTracks.insert(insertIdx, newTrack);
          childTrackToParent[ct['id'] as String] = newTrack;
          affectedParentTracks.add(newTrack);
        }
      }
    }
    for (var i = 0; i < parentTracks.length; i++) {
      (parentTracks[i] as Map)['order'] = i;
    }

    // Allocate deterministic ID maps when deep-cloning a shared child sequence.
    final clipIdMap = <String, String>{};
    final effectIdMap = <String, String>{};
    final linkGroupIdMap = <String, String>{};
    for (final ct in nonEmptyChildTracks) {
      final mediaItems = [
        for (final item in ct['items'] as List)
          if ((item as Map)['source'] != null) item,
      ]..sort((a, b) {
          final cmp = _start(a).compareTo(_start(b));
          if (cmp != 0) return cmp;
          return (a['id'] as String).compareTo(b['id'] as String);
        });
      for (final item in mediaItems) {
        final oldId = item['id'] as String;
        clipIdMap[oldId] = isShared ? freshId() : oldId;
      }
    }

    final innerEffects = <Map>[];
    for (final rawE in effects) {
      final e = rawE as Map;
      final owner = e['owner'] as Map?;
      if (owner != null &&
          owner['kind'] == 'clip' &&
          clipIdMap.containsKey(owner['id'])) {
        innerEffects.add(e);
        if (isShared) {
          effectIdMap[e['id'] as String] = freshId();
        }
      }
    }

    final innerLinkGroups = <Map>[];
    for (final rawG in groups) {
      final g = rawG as Map;
      final mems = g['members'] as List;
      if (mems.isNotEmpty &&
          mems.every((m) => clipIdMap.containsKey((m as Map)['clipId']))) {
        innerLinkGroups.add(g);
        if (isShared) {
          linkGroupIdMap[g['id'] as String] = freshId();
        }
      }
    }

    // Remove outer nest clip(s) from their parent tracks.
    for (final n in instanceNests) {
      final kept = <dynamic>[];
      for (final item in n.track['items'] as List) {
        if ((item as Map)['id'] == n.clip['id']) continue;
        kept.add(item);
      }
      n.track['items'] = kept;
    }

    // Place migrated or cloned inner clips onto target parent tracks.
    for (final ct in nonEmptyChildTracks) {
      final targetTrack = childTrackToParent[ct['id'] as String]!;
      final targetItems = targetTrack['items'] as List;
      for (final rawItem in ct['items'] as List) {
        final item = rawItem as Map;
        if (item['source'] == null) continue;
        final clone = _clone(item) as Map<String, dynamic>;
        final oldId = item['id'] as String;
        clone['id'] = clipIdMap[oldId]!;
        clone['trackId'] = targetTrack['id'];
        clone['timelineRange'] = {
          'start': (_start(clone) + nestStart).toJson(),
          'duration': _duration(clone).toJson(),
        };
        if (isShared) {
          clone['version'] = '1';
          clone['selectionGroupId'] = null;
          if (clone['linkGroupId'] != null) {
            clone['linkGroupId'] = linkGroupIdMap[clone['linkGroupId']];
          }
          if (clone['effectIds'] is List) {
            clone['effectIds'] = [
              for (final eid in clone['effectIds'] as List)
                effectIdMap[eid] ?? eid,
            ];
          }
        }
        targetItems.add(clone);
      }
    }

    for (final track in affectedParentTracks) {
      _repack(track, freshId);
    }

    // Deep-clone inner clip effects when shared.
    if (isShared) {
      for (final e in innerEffects) {
        final ce = _clone(e) as Map<String, dynamic>;
        ce['id'] = effectIdMap[e['id'] as String]!;
        ce['version'] = '1';
        ce['owner'] = {
          'kind': 'clip',
          'id': clipIdMap[(e['owner'] as Map)['id'] as String]!,
        };
        if (ce['keyframes'] is List) {
          for (final kf in ce['keyframes'] as List) {
            (kf as Map)['id'] = freshId();
          }
        }
        effects.add(ce);
      }
    }

    // Remove outer link group; deep-clone inner link groups when shared.
    if (outerLinkGroupId != null) {
      groups.removeWhere((g) => (g as Map)['id'] == outerLinkGroupId);
    }
    if (isShared) {
      for (final g in innerLinkGroups) {
        final cg = _clone(g) as Map<String, dynamic>;
        cg['id'] = linkGroupIdMap[g['id'] as String]!;
        cg['anchorClipId'] = clipIdMap[g['anchorClipId'] as String]!;
        cg['members'] = [
          for (final m in g['members'] as List)
            {
              'clipId': clipIdMap[(m as Map)['clipId'] as String]!,
              'offset': _clone(m['offset']),
            },
        ];
        groups.add(cg);
      }
    }

    // Migrate or deep-clone inner transitions.
    final innerTransitions = <Map>[
      for (final rawTr in transitions)
        if ((rawTr as Map)['sequenceId'] == childId ||
            childTrackIds.contains(rawTr['trackId']))
          rawTr,
    ];
    for (final tr in innerTransitions) {
      final mappedTrack = childTrackToParent[tr['trackId'] as String];
      if (mappedTrack == null) {
        throw const StudioException(
          _compoundDecomposeUnsupported,
          'inner-transition-track',
        );
      }
      final shiftedCut = (_q(tr['cut']) + nestStart).toJson();
      if (!isShared) {
        tr['sequenceId'] = parent['id'];
        tr['trackId'] = mappedTrack['id'];
        tr['cut'] = shiftedCut;
      } else {
        final ctr = _clone(tr) as Map<String, dynamic>;
        ctr['id'] = freshId();
        ctr['version'] = '1';
        ctr['sequenceId'] = parent['id'];
        ctr['trackId'] = mappedTrack['id'];
        ctr['leftClipId'] = clipIdMap[tr['leftClipId'] as String]!;
        ctr['rightClipId'] = clipIdMap[tr['rightClipId'] as String]!;
        ctr['cut'] = shiftedCut;
        transitions.add(ctr);
      }
    }

    // Migrate or deep-clone inner markers.
    final childMarkerIdSet = {
      for (final id in child['markerIds'] as List) id as String,
    };
    final innerMarkers = <Map>[
      for (final rawMk in markers)
        if ((rawMk as Map)['sequenceId'] == childId ||
            childMarkerIdSet.contains(rawMk['id']))
          rawMk,
    ];
    final parentMarkerIds = parent['markerIds'] as List;
    for (final mk in innerMarkers) {
      final shiftedTime = (_q(mk['time']) + nestStart).toJson();
      if (!isShared) {
        mk['sequenceId'] = parent['id'];
        mk['time'] = shiftedTime;
        if (!parentMarkerIds.contains(mk['id'])) {
          parentMarkerIds.add(mk['id']);
        }
      } else {
        final cmk = _clone(mk) as Map<String, dynamic>;
        final newMkId = freshId();
        cmk['id'] = newMkId;
        cmk['sequenceId'] = parent['id'];
        cmk['time'] = shiftedTime;
        final anchor = cmk['anchor'] as Map?;
        if (anchor != null &&
            anchor['clipId'] != null &&
            clipIdMap.containsKey(anchor['clipId'])) {
          anchor['clipId'] = clipIdMap[anchor['clipId']];
        }
        parentMarkerIds.add(newMkId);
        markers.add(cmk);
      }
    }

    if (!isShared) {
      (d['sequences'] as List).removeWhere((s) => (s as Map)['id'] == childId);
    }
    _validateNests(d);
    _recomputeDuration(d);
  }


  ({Map sequence, Map track, Map clip}) _locateMedia(
    Map<String, dynamic> d,
    String id,
  ) {
    for (final seq in d['sequences'] as List) {
      for (final track in seq['tracks'] as List) {
        for (final item in track['items'] as List) {
          if (item['id'] == id) {
            if (item['source'] == null) {
              throw StudioException(clipNotFound, id);
            }
            return (
              sequence: seq as Map,
              track: track as Map,
              clip: item as Map,
            );
          }
        }
      }
    }
    throw StudioException(clipNotFound, id);
  }

  List<Map> _linkMembers(Map<String, dynamic> d, Map clip) {
    final gid = clip['linkGroupId'];
    if (gid == null) return [clip];
    final groups = d['linkGroups'] as List;
    Map? group;
    for (final raw in groups) {
      if (raw['id'] == gid) {
        group = raw as Map;
        break;
      }
    }
    if (group == null) return [clip];
    return [
      for (final m in group['members'] as List)
        _locateMedia(d, m['clipId'] as String).clip,
    ];
  }

  void _requireClipBounds(Map<String, dynamic> d, Map clip) {
    final source = clip['source'] as Map?;
    if (source == null) {
      throw const StudioException(clipNotFound, 'gap');
    }
    final start = _q(clip['sourceRange']['start']);
    final duration = _q(clip['sourceRange']['duration']);
    if (source['kind'] == 'sequence') {
      if (start < Q.of(0) || duration <= Q.of(0)) {
        throw const StudioException(negativeDuration, 'source');
      }
      final seq = _sequence(d, source['id'] as String);
      if (start + duration > _q(seq['duration'])) {
        throw const StudioException(clipMediaBoundsExceeded, 'sequence');
      }
      return;
    }
    _requireSourceBounds(
      d,
      source['id'] as String,
      source['streamId'] as String,
      start,
      duration,
    );
  }

  Map _sequence(Map<String, dynamic> d, String id) {
    for (final seq in d['sequences'] as List) {
      if (seq['id'] == id) return seq as Map;
    }
    throw StudioException(compoundNotFound, id);
  }

  void _validateNests(Map<String, dynamic> d) {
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
                version: item['source']['version'] as String? ?? '1',
              ),
      ];
    }
    NestResolver(edges).validate(root: d['rootSequenceId'] as String);
  }

  Q _start(Map clip) => _q(clip['timelineRange']['start']);

  Q _duration(Map clip) => _q(clip['timelineRange']['duration']);

  Q _end(Map clip) => _start(clip) + _duration(clip);

  Q _rate(Map clip) {
    final tm = clip['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear' || tm['rate'] is! Map) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'non-linear timeMap',
      );
    }
    return _q(tm['rate']);
  }

  bool _rangesOverlap(Map a, Map b) {
    return _start(a) < _end(b) && _start(b) < _end(a);
  }
}
