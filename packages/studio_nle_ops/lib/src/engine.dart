/// Pure NLE algebra over a detached [ProjectDocument]. No dart:io.
library;

import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' hide compoundExternalLink;

import 'codes.dart';
import 'ops.dart';

part 'editorial_apply.dart';

final class NleResult {
  const NleResult({required this.document, required this.inverse});

  final ProjectDocument document;
  final NleOp inverse;
}

/// Honesty flags stay false: this package does not complete I-005,
/// invent TrimPlanner / PlanGraph, or open I-004 attach / I-007.
final class NleEngine {
  const NleEngine();

  bool get i005Claimed => false;
  bool get i004AttachOpened => false;
  bool get i007Claimed => false;
  bool get trimPlannerInvented => false;
  bool get planGraphInvented => false;

  NleResult apply(ProjectDocument before, NleOp operation, {NleIdAllocator? newId}) {
    var ids = 0;
    final alloc = newId ?? () => 'nle-${++ids}';
    if (operation is RestoreSlice) {
      return NleResult(
        document: _restore(before, operation),
        inverse: RestoreSlice(
          sequences: _clone(before.toJson()['sequences']),
          transitions: _clone(before.toJson()['transitions']),
          linkGroups: _clone(before.toJson()['linkGroups']),
          effects: _clone(before.toJson()['effects']),
          captions: _clone(before.toJson()['captions']),
          markers: _clone(before.toJson()['markers']),
        ),
      );
    }
    if (operation is NleBatch) {
      return _batch(before, operation, alloc);
    }
    final inverse = _sliceOf(before);
    final raw = _clone(before.toJson()) as Map<String, dynamic>;
    _applyOne(raw, operation, alloc);
    _assertInvariants(raw);
    return NleResult(
      document: ProjectDocument.fromJson(raw),
      inverse: inverse,
    );
  }

  NleResult _batch(
    ProjectDocument before,
    NleBatch batch,
    NleIdAllocator alloc,
  ) {
    final inverse = _sliceOf(before);
    final raw = _clone(before.toJson()) as Map<String, dynamic>;
    try {
      for (final op in batch.operations) {
        if (op is NleBatch || op is RestoreSlice) {
          throw const StudioException(nleBatchAborted, 'illegal-child');
        }
        _applyOne(raw, op, alloc);
        _assertInvariants(raw);
      }
    } on StudioException catch (error) {
      throw StudioException(nleBatchAborted, error.code);
    }
    return NleResult(
      document: ProjectDocument.fromJson(raw),
      inverse: inverse,
    );
  }

  void _applyOne(Map<String, dynamic> d, NleOp operation, NleIdAllocator alloc) {
    switch (operation) {
      case InsertClip():
        _insert(d, operation, alloc);
      case OverwriteClip():
        _overwrite(d, operation, alloc);
      case ThreePointEdit():
        final resolved = _resolveThreePoint(operation);
        if (operation.mode == ThreePointMode.insert) {
          _insert(
            d,
            InsertClip(
              assetId: operation.assetId,
              streamId: operation.streamId,
              sourceStart: resolved.$1,
              sourceDuration: resolved.$2,
              at: resolved.$3,
              targetTrackId: operation.targetTrackId,
              newClipId: operation.newClipId,
              rippleTrackIds: operation.rippleTrackIds,
              name: operation.name,
            ),
            alloc,
          );
        } else {
          _overwrite(
            d,
            OverwriteClip(
              assetId: operation.assetId,
              streamId: operation.streamId,
              sourceStart: resolved.$1,
              sourceDuration: resolved.$2,
              at: resolved.$3,
              targetTrackId: operation.targetTrackId,
              newClipId: operation.newClipId,
              name: operation.name,
            ),
            alloc,
          );
        }
      case LiftRange():
        _liftOrExtract(d, operation.range, operation.trackIds, extract: false, alloc: alloc);
      case ExtractRange():
        _liftOrExtract(d, operation.range, operation.trackIds, extract: true, alloc: alloc);
      case RateStretch():
        _rateStretch(d, operation, alloc);
      case NleBatch():
        throw const StudioException(nleBatchAborted, 'nested');
      case RestoreSlice():
        throw const StudioException(nleBatchAborted, 'restore-in-applyOne');
      case RippleTrimOp():
        _rippleTrim(d, operation, alloc);
      case RollEditOp():
        _rollEdit(d, operation);
      case SlipClipOp():
        _slipClip(d, operation);
      case SlideClipOp():
        _slideClip(d, operation);
      case DetachAudioOp():
        _detachAudio(d, operation);
      case RelinkAudioOp():
        _relinkAudio(d, operation, alloc);
      case SplitEditJLCutOp():
        _splitEditJlCut(d, operation, alloc);
      case CreateCompoundClipOp():
        _createCompound(d, operation, alloc);
      case DecomposeCompoundClipOp():
        _decomposeCompound(d, operation, alloc);
    }
  }

  (Q, Q, Q) _resolveThreePoint(ThreePointEdit op) {
    final supplied = [
      op.sourceIn,
      op.sourceOut,
      op.timelineIn,
      op.timelineOut,
    ].whereType<Q>().length;
    if (supplied != 3 && supplied != 4) {
      throw const StudioException(threePointUnderdetermined, 'count');
    }
    if (op.sourceIn != null && op.sourceOut != null) {
      final duration = op.sourceOut! - op.sourceIn!;
      if (duration <= Q.of(0)) {
        throw const StudioException(negativeDuration, 'source');
      }
      final at = op.timelineIn ?? (op.timelineOut! - duration);
      if (at < Q.of(0)) {
        throw const StudioException(negativeDuration, 'at');
      }
      if (op.timelineIn != null &&
          op.timelineOut != null &&
          op.timelineOut! - op.timelineIn! != duration) {
        throw const StudioException(threePointInconsistent, 'duration');
      }
      return (op.sourceIn!, duration, at);
    }
    if (op.timelineIn != null && op.timelineOut != null) {
      final duration = op.timelineOut! - op.timelineIn!;
      if (duration <= Q.of(0)) {
        throw const StudioException(negativeDuration, 'timeline');
      }
      final start = op.sourceIn ?? (op.sourceOut! - duration);
      if (start < Q.of(0)) {
        throw const StudioException(negativeDuration, 'source');
      }
      return (start, duration, op.timelineIn!);
    }
    throw const StudioException(threePointUnderdetermined, 'pair');
  }

  void _insert(Map<String, dynamic> d, InsertClip op, NleIdAllocator alloc) {
    final seq = (d['sequences'] as List).first as Map;
    final tracks = seq['tracks'] as List;
    final target = _track(tracks, op.targetTrackId);
    _requireUnlocked(target, moving: true);
    _requireSourceBounds(d, op.assetId, op.streamId, op.sourceStart, op.sourceDuration);
    _requireGrid(seq, target, op.at);
    _requireGrid(seq, target, op.at + op.sourceDuration);
    final ripple = _rippleIds(
      tracks,
      targetId: op.targetTrackId,
      explicit: op.rippleTrackIds,
    );
    for (final id in ripple) {
      final track = _track(tracks, id);
      final wouldMove = (track['items'] as List).any((item) {
        final start = _q(item['timelineRange']['start']);
        final end = start + _q(item['timelineRange']['duration']);
        return end > op.at;
      });
      if (wouldMove) {
        _requireWritable(track, moving: id != op.targetTrackId || true);
      }
      _splitSpanning(track, op.at, seq, alloc);
    }
    for (final id in ripple) {
      final track = _track(tracks, id);
      _shiftFrom(track, op.at, op.sourceDuration);
    }
    (target['items'] as List).add(
      _newClip(
        d,
        id: op.newClipId,
        trackId: op.targetTrackId,
        assetId: op.assetId,
        streamId: op.streamId,
        name: op.name,
        start: op.at,
        duration: op.sourceDuration,
        sourceStart: op.sourceStart,
        sourceDuration: op.sourceDuration,
      ),
    );
    for (final id in ripple) {
      _repack(_track(tracks, id), alloc);
    }
    _recomputeDuration(d);
  }

  void _overwrite(Map<String, dynamic> d, OverwriteClip op, NleIdAllocator alloc) {
    final seq = (d['sequences'] as List).first as Map;
    final tracks = seq['tracks'] as List;
    final target = _track(tracks, op.targetTrackId);
    _requireUnlocked(target, moving: false);
    if (target['locked'] == true) {
      throw const StudioException(trackLocked, 'overwrite');
    }
    _requireSourceBounds(d, op.assetId, op.streamId, op.sourceStart, op.sourceDuration);
    final range = TimeRange(op.at, op.sourceDuration);
    _requireGrid(seq, target, range.start);
    _requireGrid(seq, target, range.end);
    _carve(target, range, seq, alloc);
    (target['items'] as List).add(
      _newClip(
        d,
        id: op.newClipId,
        trackId: op.targetTrackId,
        assetId: op.assetId,
        streamId: op.streamId,
        name: op.name,
        start: op.at,
        duration: op.sourceDuration,
        sourceStart: op.sourceStart,
        sourceDuration: op.sourceDuration,
      ),
    );
    _repack(target, alloc);
    _recomputeDuration(d);
  }

  void _liftOrExtract(
    Map<String, dynamic> d,
    TimeRange range,
    List<String>? trackIds, {
    required bool extract,
    required NleIdAllocator alloc,
  }) {
    final seq = (d['sequences'] as List).first as Map;
    final tracks = seq['tracks'] as List;
    final ids = trackIds ??
        [
          for (final track in tracks)
            if (track['kind'] == 'video' || track['kind'] == 'audio')
              track['id'] as String,
        ];
    for (final id in ids) {
      final track = _track(tracks, id);
      final intersects = (track['items'] as List).any((item) {
        final start = _q(item['timelineRange']['start']);
        final end = start + _q(item['timelineRange']['duration']);
        return start < range.end && end > range.start;
      });
      final later = extract &&
          (track['items'] as List).any((item) {
            return _q(item['timelineRange']['start']) +
                    _q(item['timelineRange']['duration']) >
                range.start;
          });
      if (intersects || later) {
        _requireWritable(track, moving: later);
      }
      _requireGrid(seq, track, range.start);
      _requireGrid(seq, track, range.end);
      _carve(track, range, seq, alloc);
      if (extract) {
        _shiftFrom(track, range.end, Q.of(0) - range.duration);
      }
      _repack(track, alloc);
    }
    _recomputeDuration(d);
  }

  void _rateStretch(
    Map<String, dynamic> d,
    RateStretch op,
    NleIdAllocator alloc,
  ) {
    if (op.preservePitch) {
      throw const StudioException(pitchPreserveRuntimeClosed, 'preservePitch');
    }
    final seq = (d['sequences'] as List).first as Map;
    final tracks = seq['tracks'] as List;
    final found = _findClip(tracks, op.clipId);
    if (found == null) {
      throw StudioException(clipNotFound, op.clipId);
    }
    final (home, clip) = found;
    final members = <(Map, Map)>[found];
    final link = clip['linkGroupId'];
    if (link != null) {
      for (final track in tracks) {
        for (final item in track['items'] as List) {
          if (item['linkGroupId'] == link && item['id'] != op.clipId) {
            members.add((track as Map, item as Map));
          }
        }
      }
      if (!op.includeLinks && members.length > 1) {
        throw const StudioException(syncLockViolation, 'links');
      }
    }
    if (op.includeLinks || members.length == 1) {
      for (final (track, item) in members) {
        _stretchOne(d, seq, track, item, op, alloc);
      }
    }
    for (final track in tracks) {
      if (track['kind'] == 'video' || track['kind'] == 'audio') {
        _repack(track as Map, alloc);
      }
    }
    _recomputeDuration(d);
  }

  void _stretchOne(
    Map<String, dynamic> d,
    Map seq,
    Map track,
    Map clip,
    RateStretch op,
    NleIdAllocator alloc,
  ) {
    _requireWritable(track, moving: op.policy == NleLengthPolicy.ripple);
    final start = _q(clip['timelineRange']['start']);
    final duration = _q(clip['timelineRange']['duration']);
    final sourceStart = _q(clip['sourceRange']['start']);
    final sourceDuration = _q(clip['sourceRange']['duration']);
    final source = clip['source'] as Map;
    if (op.policy == NleLengthPolicy.fit) {
      final needed = duration * op.rate;
      _requireSourceBounds(
        d,
        source['id'] as String,
        source['streamId'] as String,
        sourceStart,
        needed,
      );
      clip['sourceRange']['duration'] = needed.toJson();
      clip['timeMap'] = {'kind': 'linear', 'rate': op.rate.toJson()};
      return;
    }
    final newDuration = sourceDuration / op.rate;
    if (newDuration <= Q.of(0)) {
      throw const StudioException(negativeDuration, 'stretch');
    }
    _requireGrid(seq, track, start);
    _requireGrid(seq, track, start + newDuration);
    final delta = newDuration - duration;
    clip['timelineRange']['duration'] = newDuration.toJson();
    clip['timeMap'] = {'kind': 'linear', 'rate': op.rate.toJson()};
    if (delta != Q.of(0)) {
      final ripple = _rippleIds(
        seq['tracks'] as List,
        targetId: track['id'] as String,
        explicit: op.rippleTrackIds,
      );
      for (final id in ripple) {
        final other = _track(seq['tracks'] as List, id);
        final wouldMove = (other['items'] as List).any((item) {
          return item['id'] != clip['id'] &&
              _q(item['timelineRange']['start']) >= start + duration;
        });
        if (wouldMove) {
          _requireWritable(other, moving: true);
        }
        _shiftFrom(other, start + duration, delta, skip: {clip['id'] as String});
      }
    }
  }

  void _carve(Map track, TimeRange range, Map seq, NleIdAllocator alloc) {
    final kept = <Map<String, dynamic>>[];
    for (final raw in List.from(track['items'] as List)) {
      final item = raw as Map<String, dynamic>;
      final start = _q(item['timelineRange']['start']);
      final duration = _q(item['timelineRange']['duration']);
      final end = start + duration;
      if (end <= range.start || start >= range.end) {
        kept.add(item);
        continue;
      }
      if (start < range.start) {
        kept.add(_keep(item, start, range.start, id: item['id'] as String, seq: seq, track: track));
      }
      if (end > range.end) {
        kept.add(
          _keep(
            item,
            range.end,
            end,
            id: start < range.start ? alloc() : item['id'] as String,
            seq: seq,
            track: track,
          ),
        );
      }
    }
    track['items'] = kept;
    _sortItems(track);
  }

  Map<String, dynamic> _keep(
    Map item,
    Q keepStart,
    Q keepEnd, {
    required String id,
    required Map seq,
    required Map track,
  }) {
    final clone = _clone(item) as Map<String, dynamic>;
    final start = _q(item['timelineRange']['start']);
    final kept = keepEnd - keepStart;
    if (kept <= Q.of(0)) {
      throw const StudioException(negativeDuration, 'keep');
    }
    _requireGrid(seq, track, keepStart);
    _requireGrid(seq, track, keepEnd);
    clone['id'] = id;
    clone['timelineRange'] = {
      'start': keepStart.toJson(),
      'duration': kept.toJson(),
    };
    if (item['source'] != null) {
      final rate = _q(item['timeMap']['rate']);
      final inDelta = keepStart - start;
      clone['sourceRange'] = {
        'start': (_q(item['sourceRange']['start']) + rate * inDelta).toJson(),
        'duration': (rate * kept).toJson(),
      };
      if (id != item['id']) {
        clone['version'] = '1';
        clone['selectionGroupId'] = null;
      }
    }
    return clone;
  }

  void _repack(Map track, NleIdAllocator alloc) {
    final clips = [
      for (final item in track['items'] as List)
        if (item['source'] != null) Map<String, dynamic>.from(item as Map),
    ]..sort((a, b) {
        final cmp = _q(a['timelineRange']['start']).compareTo(
          _q(b['timelineRange']['start']),
        );
        if (cmp != 0) return cmp;
        return (a['id'] as String).compareTo(b['id'] as String);
      });
    final packed = <Map<String, dynamic>>[];
    var cursor = Q.of(0);
    void gap(Q until) {
      if (until <= cursor) return;
      packed.add({
        'id': alloc(),
        'trackId': track['id'],
        'timelineRange': {
          'start': cursor.toJson(),
          'duration': (until - cursor).toJson(),
        },
      });
      cursor = until;
    }

    for (final clip in clips) {
      final start = _q(clip['timelineRange']['start']);
      if (start < cursor) {
        throw const StudioException(overlappingClips, 'repack');
      }
      gap(start);
      packed.add(clip);
      cursor = start + _q(clip['timelineRange']['duration']);
    }
    track['items'] = packed;
  }

  void _splitSpanning(Map track, Q at, Map seq, NleIdAllocator alloc) {
    final items = List<Map<String, dynamic>>.from(
      (track['items'] as List).cast<Map<String, dynamic>>(),
    );
    final next = <Map<String, dynamic>>[];
    for (final item in items) {
      final start = _q(item['timelineRange']['start']);
      final duration = _q(item['timelineRange']['duration']);
      final end = start + duration;
      if (at <= start || at >= end) {
        next.add(item);
        continue;
      }
      next.add(_keep(item, start, at, id: item['id'] as String, seq: seq, track: track));
      next.add(_keep(item, at, end, id: alloc(), seq: seq, track: track));
    }
    track['items'] = next;
  }

  void _shiftFrom(Map track, Q at, Q delta, {Set<String> skip = const {}}) {
    if (delta == Q.of(0)) return;
    for (final item in track['items'] as List) {
      if (skip.contains(item['id'])) continue;
      final start = _q(item['timelineRange']['start']);
      if (start >= at) {
        final next = start + delta;
        if (next < Q.of(0)) {
          throw const StudioException(negativeDuration, 'shift');
        }
        item['timelineRange']['start'] = next.toJson();
      }
    }
    _sortItems(track);
  }

  Map<String, dynamic> _newClip(
    Map<String, dynamic> d, {
    required String id,
    required String trackId,
    required String assetId,
    required String streamId,
    required String name,
    required Q start,
    required Q duration,
    required Q sourceStart,
    required Q sourceDuration,
  }) {
    return {
      'id': id,
      'version': '1',
      'trackId': trackId,
      'name': name,
      'source': {
        'kind': 'asset',
        'id': assetId,
        'version': _asset(d, assetId)['version'],
        'streamId': streamId,
      },
      'timelineRange': {
        'start': start.toJson(),
        'duration': duration.toJson(),
      },
      'sourceRange': {
        'start': sourceStart.toJson(),
        'duration': sourceDuration.toJson(),
      },
      'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
      'enabled': true,
      'lockedFields': <String>[],
      'linkGroupId': null,
      'selectionGroupId': null,
      'effectIds': <String>[],
      'shotId': null,
      'candidateId': null,
      'provenanceId': null,
    };
  }

  void _requireSourceBounds(
    Map<String, dynamic> d,
    String assetId,
    String streamId,
    Q start,
    Q duration,
  ) {
    if (start < Q.of(0) || duration <= Q.of(0)) {
      throw const StudioException(negativeDuration, 'source');
    }
    final asset = _asset(d, assetId);
    final streams = asset['streams'] as List;
    final stream = streams.cast<Map>().firstWhere(
      (s) => s['id'] == streamId,
      orElse: () => throw StudioException(assetNotFound, streamId),
    );
    final available = _q(stream['duration']);
    if (start + duration > available) {
      throw const StudioException(clipMediaBoundsExceeded, 'source');
    }
  }

  Map _asset(Map<String, dynamic> d, String assetId) {
    for (final asset in d['assets'] as List) {
      if (asset['id'] == assetId) return asset as Map;
    }
    throw StudioException(assetNotFound, assetId);
  }

  Map _track(List tracks, String id) {
    for (final track in tracks) {
      if (track['id'] == id) return track as Map;
    }
    throw StudioException(trackNotFound, id);
  }

  (Map, Map)? _findClip(List tracks, String id) {
    for (final track in tracks) {
      for (final item in track['items'] as List) {
        if (item['id'] == id) return (track as Map, item as Map);
      }
    }
    return null;
  }

  Set<String> _rippleIds(
    List tracks, {
    required String targetId,
    required List<String>? explicit,
  }) {
    if (explicit != null) {
      for (final id in explicit) {
        _track(tracks, id);
      }
      return {...explicit, targetId};
    }
    return {
      targetId,
      for (final track in tracks)
        if (track['syncLock'] == true &&
            (track['kind'] == 'video' || track['kind'] == 'audio'))
          track['id'] as String,
    };
  }

  void _requireWritable(Map track, {required bool moving}) {
    if (track['locked'] == true) {
      if (moving && track['syncLock'] == true) {
        throw const StudioException(syncLockViolation, 'sync');
      }
      throw const StudioException(trackLocked, 'locked');
    }
  }

  void _requireUnlocked(Map track, {required bool moving}) {
    _requireWritable(track, moving: moving);
  }

  void _requireGrid(Map seq, Map track, Q t) {
    if (track['kind'] == 'video') {
      final fps = FrameRate(seq['frameRate']['n'] as int, seq['frameRate']['d'] as int);
      if (fps.quantize(t, Rounding.tiesToEven) != t) {
        throw const StudioException(notOnFrame, 'grid');
      }
    }
    if (track['kind'] == 'audio') {
      final sample = Q(
        sampleIndex(t, 48000, Rounding.tiesToEven),
        BigInt.from(48000),
      );
      if (sample != t) {
        throw const StudioException(notOnSample, 'grid');
      }
    }
  }

  void _sortItems(Map track) {
    (track['items'] as List).sort((a, b) {
      final cmp = _q(a['timelineRange']['start']).compareTo(
        _q(b['timelineRange']['start']),
      );
      if (cmp != 0) return cmp;
      return (a['id'] as String).compareTo(b['id'] as String);
    });
  }

  void _recomputeDuration(Map<String, dynamic> d) {
    final captions = d['captions'] as List? ?? const [];
    final rootId = d['rootSequenceId'];
    for (final seq in d['sequences'] as List) {
      var covered = Q.of(0);
      for (final track in seq['tracks'] as List) {
        for (final item in track['items'] as List) {
          final end =
              _q(item['timelineRange']['start']) +
              _q(item['timelineRange']['duration']);
          if (end > covered) covered = end;
        }
      }
      if (seq['id'] == rootId) {
        for (final cue in captions) {
          final end =
              _q(cue['timelineRange']['start']) +
              _q(cue['timelineRange']['duration']);
          if (end > covered) covered = end;
        }
      }
      seq['duration'] = covered.toJson();
    }
  }

  void _assertInvariants(Map<String, dynamic> d) {
    for (final seq in d['sequences'] as List) {
      for (final track in seq['tracks'] as List) {
        if (track['kind'] != 'video' && track['kind'] != 'audio') continue;
        var cursor = Q.of(0);
        for (final item in track['items'] as List) {
          final start = _q(item['timelineRange']['start']);
          final duration = _q(item['timelineRange']['duration']);
          if (start < Q.of(0) || duration <= Q.of(0)) {
            throw const StudioException(negativeDuration, 'invariant');
          }
          if (start < cursor) {
            throw const StudioException(overlappingClips, 'invariant');
          }
          cursor = start + duration;
        }
      }
    }
  }

  RestoreSlice _sliceOf(ProjectDocument doc) {
    final json = doc.toJson();
    return RestoreSlice(
      sequences: _clone(json['sequences']),
      transitions: _clone(json['transitions']),
      linkGroups: _clone(json['linkGroups']),
      effects: _clone(json['effects']),
      captions: _clone(json['captions']),
      markers: _clone(json['markers']),
    );
  }

  ProjectDocument _restore(ProjectDocument before, RestoreSlice slice) {
    final raw = _clone(before.toJson()) as Map<String, dynamic>;
    raw['sequences'] = _clone(slice.sequences);
    raw['transitions'] = _clone(slice.transitions);
    raw['linkGroups'] = _clone(slice.linkGroups);
    raw['effects'] = _clone(slice.effects);
    raw['captions'] = _clone(slice.captions);
    raw['markers'] = _clone(slice.markers);
    return ProjectDocument.fromJson(raw);
  }

  Q _q(Object value) => Q.fromJson(Map<String, dynamic>.from(value as Map));

  Object _clone(Object? value) => jsonDecode(jsonEncode(value));
}
