import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

ProjectDocument _localAvFixture() {
  final path = File('fixtures/project/local-video.json').existsSync()
      ? 'fixtures/project/local-video.json'
      : '../../fixtures/project/local-video.json';
  final d = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final st = Map<String, dynamic>.from(d['assets'][0]['streams'][0] as Map)
    ..addAll({
      'id': 'audio-stream',
      'type': 'audio',
      'codec': 'aac',
      'profile': 'LC',
      'width': null,
      'height': null,
      'pixelFormat': null,
      'color': null,
      'nominalFrameRate': null,
      'sampleRate': 48000,
      'channels': 2,
      'channelLayout': 'stereo',
      'timeBase': Q.of(1, 48000).toJson(),
    });
  (d['assets'][0]['streams'] as List).add(st);
  return ProjectDocument.fromJson(d);
}

Map clipOf(ProjectDocument p, String id) {
  for (final s in p.toJson()['sequences'] as List) {
    for (final t in s['tracks'] as List) {
      for (final c in t['items'] as List) {
        if (c['id'] == id) return c as Map;
      }
    }
  }
  throw StateError('missing $id');
}

Map sequenceOf(ProjectDocument p, String id) =>
    (p.toJson()['sequences'] as List).cast<Map>().singleWhere(
      (s) => s['id'] == id,
    );

Map trackOf(ProjectDocument p, String kind, {String? sequenceId}) {
  final sid = sequenceId ?? p.toJson()['rootSequenceId'] as String;
  return (sequenceOf(p, sid)['tracks'] as List).cast<Map>().singleWhere(
    (t) => t['kind'] == kind,
  );
}

String videoId(ProjectDocument p) {
  for (final c in trackOf(p, 'video')['items'] as List) {
    if (c['source'] != null) return c['id'] as String;
  }
  throw StateError('no video');
}

String nestOn(ProjectDocument p, String sequenceId) {
  for (final c in trackOf(p, 'video', sequenceId: sequenceId)['items']
      as List) {
    if (c['source'] != null && c['source']['kind'] == 'sequence') {
      return c['id'] as String;
    }
  }
  throw StateError('no nest on $sequenceId');
}

void main() {
  final versions = <String, BigInt>{};
  var serial = 0;

  String nextVersion(String id) {
    final known = versions[id] ?? BigInt.zero;
    final next = known + BigInt.one;
    versions[id] = next;
    return next.toString();
  }

  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'wb-${serial++}',
    nextVersion: nextVersion,
  );

  void ingest(ProjectDocument p) {
    void take(dynamic raw) {
      if (raw is! Map) return;
      final id = raw['id'];
      final version = raw['version'];
      if (id is String && version is String) {
        final parsed = BigInt.parse(version);
        final known = versions[id] ?? BigInt.zero;
        if (parsed > known) versions[id] = parsed;
      }
    }

    final d = p.toJson();
    for (final sequence in d['sequences'] as List) {
      take(sequence);
      for (final track in sequence['tracks'] as List) {
        take(track);
        for (final item in track['items'] as List) {
          take(item);
        }
      }
    }
    for (final r in d['retainedSources'] as List) {
      if (r['kind'] == 'sequence') {
        final id = r['id'] as String;
        final version = BigInt.parse(r['version'] as String);
        final known = versions[id] ?? BigInt.zero;
        if (version > known) versions[id] = version;
      }
    }
  }

  ProjectDocument packedDepth1() {
    var p = _localAvFixture();
    ingest(p);
    final id = videoId(p);
    p = edit(p, SplitClip(id, Q.of(1), 'mid'));
    p = edit(p, SplitClip('mid', Q.of(2), 'right'));
    p = edit(p, MakeCompound([id, 'mid'], 'seq-child', 'Child'));
    ingest(p);
    return p;
  }

  setUp(() {
    versions.clear();
    serial = 0;
  });

  // Note: D0 (pure RED before structuralEdit was implemented) failed with
  // exitCode=1 (+0 -1) as recorded in docs/plans/2027-01-01-group-b-pec-nested-editing-ui-c2b-r1.md.

  test('D1: split clones static + opacity/gain/transform2d keyframes with continuity; other effects untouched', () {
    var p = packedDepth1();
    final raw = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    final seqChild = (raw['sequences'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((s) => s['id'] == 'seq-child');
    final vTrack = (seqChild['tracks'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((t) => t['kind'] == 'video');
    final mediaClips = (vTrack['items'] as List)
        .cast<Map<String, dynamic>>()
        .where((i) => i['source'] != null)
        .toList();
    final targetClip = mediaClips.first;
    final otherClip = mediaClips.last;
    final targetId = targetClip['id'] as String;
    final otherId = otherClip['id'] as String;
    final dur = Q.fromJson(targetClip['timelineRange']['duration']);

    targetClip['effectIds'] = ['fx-static', 'fx-t2d', 'fx-op'];
    final aDur = Q.fromJson(seqChild['duration']);
    final aId = 'child-audio-1';

    final aTrackClone = jsonDecode(jsonEncode(vTrack)) as Map<String, dynamic>;
    aTrackClone['id'] = 'child-track-a1';
    aTrackClone['kind'] = 'audio';
    aTrackClone['name'] = 'A1';
    aTrackClone['order'] = 1;
    aTrackClone['busId'] = (raw['audioBuses'] as List).first['id'];
    final aClipClone = jsonDecode(jsonEncode(targetClip)) as Map<String, dynamic>;
    aClipClone['id'] = aId;
    aClipClone['version'] = '1';
    aClipClone['trackId'] = 'child-track-a1';
    aClipClone['name'] = 'Audio 1';
    aClipClone['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': aDur.toJson()};
    aClipClone['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': aDur.toJson()};
    aClipClone['source'] = {...(targetClip['source'] as Map<String, dynamic>), 'streamId': 'audio-stream'};
    aClipClone['effectIds'] = ['fx-gain'];
    aTrackClone['items'] = [aClipClone];
    (seqChild['tracks'] as List).add(aTrackClone);
    otherClip['effectIds'] = ['fx-other-clip'];
    (raw['effects'] as List).addAll([
      {
        'id': 'fx-static',
        'version': '1',
        'owner': {'kind': 'clip', 'id': targetId},
        'type': 'crop',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'left': 0.0, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
        'keyframes': <Map<String, dynamic>>[],
        'extensions': <String, dynamic>{},
      },
      {
        'id': 'fx-op',
        'version': '1',
        'owner': {'kind': 'clip', 'id': targetId},
        'type': 'opacity',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'value': 1.0},
        'keyframes': [
          {
            'id': 'kf-op-0',
            'param': 'value',
            'localTime': Q.of(0).toJson(),
            'value': 0.0,
            'interpolation': 'linear',
            'easing': null,
          },
          {
            'id': 'kf-op-1',
            'param': 'value',
            'localTime': dur.toJson(),
            'value': 1.0,
            'interpolation': 'linear',
            'easing': null,
          },
        ],
        'extensions': <String, dynamic>{},
      },
      {
        'id': 'fx-gain',
        'version': '1',
        'owner': {'kind': 'clip', 'id': aId},
        'type': 'gain',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'gainDb': 0.0},
        'keyframes': [
          {
            'id': 'kf-g-0',
            'param': 'gainDb',
            'localTime': Q.of(0).toJson(),
            'value': -6.0,
            'interpolation': 'linear',
            'easing': null,
          },
          {
            'id': 'kf-g-1',
            'param': 'gainDb',
            'localTime': aDur.toJson(),
            'value': 0.0,
            'interpolation': 'linear',
            'easing': null,
          },
        ],
        'extensions': <String, dynamic>{},
      },
      {
        'id': 'fx-t2d',
        'version': '1',
        'owner': {'kind': 'clip', 'id': targetId},
        'type': 'transform2d',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {
          'translateX': 0.0,
          'translateY': 0.0,
          'scaleX': 1.0,
          'scaleY': 1.0,
          'rotationDeg': 0.0,
          'anchorX': 0.5,
          'anchorY': 0.5,
        },
        'keyframes': [
          {
            'id': 'kf-t-0',
            'param': 'translateX',
            'localTime': Q.of(0).toJson(),
            'value': 0.0,
            'interpolation': 'linear',
            'easing': null,
          },
          {
            'id': 'kf-t-1',
            'param': 'translateX',
            'localTime': dur.toJson(),
            'value': 100.0,
            'interpolation': 'linear',
            'easing': null,
          },
        ],
        'extensions': <String, dynamic>{},
      },
      {
        'id': 'fx-other-clip',
        'version': '1',
        'owner': {'kind': 'clip', 'id': otherId},
        'type': 'opacity',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'value': 0.9},
        'keyframes': <Map<String, dynamic>>[],
        'extensions': <String, dynamic>{},
      },
    ]);
    p = ProjectDocument.fromJson(raw);

    final nestId = nestOn(p, p.toJson()['rootSequenceId'] as String);
    final nest = clipOf(p, nestId);
    final pinnedVersion = nest['source']['version'] as String;

    final editedChild =
        jsonDecode(jsonEncode(sequenceOf(p, 'seq-child')))
            as Map<String, dynamic>;
    final editedTrack = (editedChild['tracks'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((t) => t['kind'] == 'video');
    final items = (editedTrack['items'] as List).cast<Map<String, dynamic>>();
    final idx = items.indexWhere((i) => i['id'] == targetId);
    final left = items[idx];
    final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
    final s = Q.fromJson(left['timelineRange']['start']);
    final d = Q.fromJson(left['timelineRange']['duration']);
    final u = Q.fromJson(left['sourceRange']['start']);
    final half = d / Q.of(2);
    left['timelineRange'] = {'start': s.toJson(), 'duration': half.toJson()};
    left['sourceRange'] = {'start': u.toJson(), 'duration': half.toJson()};
    left['version'] = nextVersion(targetId);
    right['id'] = 'split-right-1';
    right['version'] = nextVersion('split-right-1');
    right['timelineRange'] = {
      'start': (s + half).toJson(),
      'duration': (d - half).toJson(),
    };
    right['sourceRange'] = {
      'start': (u + half).toJson(),
      'duration': (d - half).toJson(),
    };
    items.insert(idx + 1, right);

    final after = edit(
      p,
      CommitNestedWriteback(
        entryPath: [
          NestPathStep(nestClipId: nestId, pinnedVersion: pinnedVersion),
        ],
        editedChildSequence: editedChild,
        layerPolicies: [NestLayerPolicy(nestClipId: nestId)],
        structuralEdit: NestedStructuralEdit(
          clipId: targetId,
          kind: NestedStructuralEditKind.split,
          rightClipId: 'split-right-1',
        ),
      ),
    );

    final leftAfter = clipOf(after, targetId);
    final rightAfter = clipOf(after, 'split-right-1');
    final leftFxIds = (leftAfter['effectIds'] as List).cast<String>();
    final rightFxIds = (rightAfter['effectIds'] as List).cast<String>();
    expect(leftFxIds, ['fx-static', 'fx-t2d', 'fx-op']);
    expect(rightFxIds, hasLength(3));
    expect(rightFxIds.toSet().intersection(leftFxIds.toSet()), isEmpty);

    final fxById = <String, Map<String, dynamic>>{
      for (final e in (after.toJson()['effects'] as List).cast<Map<String, dynamic>>())
        e['id'] as String: e,
    };
    // Unrelated clip effect untouched
    expect(fxById['fx-other-clip']!['version'], '1');
    // Transform2d continuity at split boundary: translateX == 50.0
    final leftT2dKfs = (fxById['fx-t2d']!['keyframes'] as List).cast<Map<String, dynamic>>();
    final rightT2dKfs = (fxById[rightFxIds[1]]!['keyframes'] as List).cast<Map<String, dynamic>>();
    expect((leftT2dKfs.last['value'] as num).toDouble(), closeTo(50.0, 1e-6));
    expect((rightT2dKfs.first['value'] as num).toDouble(), closeTo(50.0, 1e-6));
    // Opacity continuity at split boundary: left end == right start == 0.5
    final leftOpKfs = (fxById['fx-op']!['keyframes'] as List).cast<Map<String, dynamic>>();
    final rightOpKfs = (fxById[rightFxIds[2]]!['keyframes'] as List).cast<Map<String, dynamic>>();
    expect((leftOpKfs.last['value'] as num).toDouble(), closeTo(0.5, 1e-6));
    expect((rightOpKfs.first['value'] as num).toDouble(), closeTo(0.5, 1e-6));
    // Independent keyframe IDs
    final leftKfIds = {
      for (final k in [...leftOpKfs, ...leftT2dKfs]) k['id'],
    };
    final rightKfIds = {
      for (final k in [...rightOpKfs, ...rightT2dKfs]) k['id'],
    };
    expect(leftKfIds.intersection(rightKfIds), isEmpty);

    // Also split the audio clip with gain keyframes
    final nestAfterV = clipOf(after, nestId);
    final pinAfterV = nestAfterV['source']['version'] as String;
    final editedChildA = jsonDecode(jsonEncode(sequenceOf(after, 'seq-child'))) as Map<String, dynamic>;
    final editedATrack = (editedChildA['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'audio');
    final aItems = (editedATrack['items'] as List).cast<Map<String, dynamic>>();
    final aIdx = aItems.indexWhere((i) => i['id'] == aId);
    final aLeft = aItems[aIdx];
    final aRight = jsonDecode(jsonEncode(aLeft)) as Map<String, dynamic>;
    final aS = Q.fromJson(aLeft['timelineRange']['start']);
    final aD = Q.fromJson(aLeft['timelineRange']['duration']);
    final aU = Q.fromJson(aLeft['sourceRange']['start']);
    final aHalf = aD / Q.of(2);
    aLeft['timelineRange'] = {'start': aS.toJson(), 'duration': aHalf.toJson()};
    aLeft['sourceRange'] = {'start': aU.toJson(), 'duration': aHalf.toJson()};
    aLeft['version'] = nextVersion(aId);
    aRight['id'] = 'split-audio-right-1';
    aRight['version'] = nextVersion('split-audio-right-1');
    aRight['timelineRange'] = {'start': (aS + aHalf).toJson(), 'duration': (aD - aHalf).toJson()};
    aRight['sourceRange'] = {'start': (aU + aHalf).toJson(), 'duration': (aD - aHalf).toJson()};
    aItems.insert(aIdx + 1, aRight);
    final afterA = edit(
      after,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinAfterV)],
        editedChildSequence: editedChildA,
        layerPolicies: [NestLayerPolicy(nestClipId: nestId)],
        structuralEdit: NestedStructuralEdit(
          clipId: aId,
          kind: NestedStructuralEditKind.split,
          rightClipId: 'split-audio-right-1',
        ),
      ),
    );
    final aRightFxIds = (clipOf(afterA, 'split-audio-right-1')['effectIds'] as List).cast<String>();
    expect(aRightFxIds, hasLength(1));
    final fxByIdA = <String, Map<String, dynamic>>{
      for (final e in (afterA.toJson()['effects'] as List).cast<Map<String, dynamic>>())
        e['id'] as String: e,
    };
    final leftGainKfs = (fxByIdA['fx-gain']!['keyframes'] as List).cast<Map<String, dynamic>>();
    final rightGainKfs = (fxByIdA[aRightFxIds.single]!['keyframes'] as List).cast<Map<String, dynamic>>();
    expect((leftGainKfs.last['value'] as num).toDouble(), closeTo(-3.0, 1e-6));
    expect((rightGainKfs.first['value'] as num).toDouble(), closeTo(-3.0, 1e-6));
  });

  test('D2: omitting structuralEdit omits JSON field and preserves legacy writeback', () {
    final p = packedDepth1();
    final nestId = nestOn(p, p.toJson()['rootSequenceId'] as String);
    final nest = clipOf(p, nestId);
    final pinnedVersion = nest['source']['version'] as String;
    final editedChild =
        jsonDecode(jsonEncode(sequenceOf(p, 'seq-child')))
            as Map<String, dynamic>;
    final op = CommitNestedWriteback(
      entryPath: [
        NestPathStep(nestClipId: nestId, pinnedVersion: pinnedVersion),
      ],
      editedChildSequence: editedChild,
      layerPolicies: [NestLayerPolicy(nestClipId: nestId)],
    );
    expect(op.toJson().containsKey('structuralEdit'), isFalse);
    final after = edit(p, op);
    expect(sequenceOf(after, 'seq-child')['id'], 'seq-child');
  });

  test('D3: unsupported keyframe type, invalid split geometry, and locked effects fail closed', () {
    // 1. Unsupported keyframe type (crop keyframes) -> UNSUPPORTED_EDIT_TECHNIQUE
    var p = packedDepth1();
    final raw = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    final seqChild = (raw['sequences'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((s) => s['id'] == 'seq-child');
    final vTrack = (seqChild['tracks'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((t) => t['kind'] == 'video');
    final targetClip = (vTrack['items'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((i) => i['source'] != null);
    final targetId = targetClip['id'] as String;
    targetClip['effectIds'] = ['fx-crop-kf'];
    (raw['effects'] as List).add({
      'id': 'fx-crop-kf',
      'version': '1',
      'owner': {'kind': 'clip', 'id': targetId},
      'type': 'crop',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {'left': 0.0, 'right': 1.0, 'top': 0.0, 'bottom': 1.0},
      'keyframes': [
        {
          'id': 'kf-c0',
          'param': 'left',
          'localTime': Q.of(0).toJson(),
          'value': 0.1,
          'interpolation': 'linear',
          'easing': null,
        },
      ],
      'extensions': <String, dynamic>{},
    });
    p = ProjectDocument.fromJson(raw);
    final nestId = nestOn(p, p.toJson()['rootSequenceId'] as String);
    final nest = clipOf(p, nestId);
    final pinnedVersion = nest['source']['version'] as String;

    Map<String, dynamic> makeSplitChild(ProjectDocument doc, {bool badRight = false}) {
      final ec = jsonDecode(jsonEncode(sequenceOf(doc, 'seq-child'))) as Map<String, dynamic>;
      final et = (ec['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
      final items = (et['items'] as List).cast<Map<String, dynamic>>();
      final idx = items.indexWhere((i) => i['id'] == targetId);
      final left = items[idx];
      final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
      final s = Q.fromJson(left['timelineRange']['start']);
      final d = Q.fromJson(left['timelineRange']['duration']);
      final u = Q.fromJson(left['sourceRange']['start']);
      final half = d / Q.of(2);
      left['timelineRange'] = {'start': s.toJson(), 'duration': half.toJson()};
      left['sourceRange'] = {'start': u.toJson(), 'duration': half.toJson()};
      left['version'] = nextVersion(targetId);
      right['id'] = 'split-right-d3';
      right['version'] = nextVersion('split-right-d3');
      right['timelineRange'] = {
        'start': (badRight ? s : s + half).toJson(),
        'duration': (d - half).toJson(),
      };
      right['sourceRange'] = {
        'start': (u + half).toJson(),
        'duration': (d - half).toJson(),
      };
      items.insert(idx + 1, right);
      return ec;
    }

    expect(
      () => edit(
        p,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinnedVersion)],
          editedChildSequence: makeSplitChild(p),
          layerPolicies: [NestLayerPolicy(nestClipId: nestId)],
          structuralEdit: NestedStructuralEdit(
            clipId: targetId,
            kind: NestedStructuralEditKind.split,
            rightClipId: 'split-right-d3',
          ),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')),
    );

    // 2. Inconsistent right segment -> INVALID_RANGE
    expect(
      () => edit(
        p,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinnedVersion)],
          editedChildSequence: makeSplitChild(p, badRight: true),
          layerPolicies: [NestLayerPolicy(nestClipId: nestId)],
          structuralEdit: NestedStructuralEdit(
            clipId: targetId,
            kind: NestedStructuralEditKind.split,
            rightClipId: 'split-right-d3',
          ),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_RANGE')),
    );

    // 3. Locked effects -> FIELD_LOCKED
    final rawLocked = jsonDecode(jsonEncode(packedDepth1().toJson())) as Map<String, dynamic>;
    final seqLocked = (rawLocked['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == 'seq-child');
    final trLocked = (seqLocked['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
    final clLocked = (trLocked['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['source'] != null);
    clLocked['effectIds'] = ['fx-locked-op'];
    clLocked['lockedFields'] = ['effects'];
    (rawLocked['effects'] as List).add({
      'id': 'fx-locked-op',
      'version': '1',
      'owner': {'kind': 'clip', 'id': targetId},
      'type': 'opacity',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {'value': 0.5},
      'keyframes': <Map<String, dynamic>>[],
      'extensions': <String, dynamic>{},
    });
    final pLocked = ProjectDocument.fromJson(rawLocked);
    final nestLId = nestOn(pLocked, pLocked.toJson()['rootSequenceId'] as String);
    final nestL = clipOf(pLocked, nestLId);
    expect(
      () => edit(
        pLocked,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestLId, pinnedVersion: nestL['source']['version'] as String)],
          editedChildSequence: makeSplitChild(pLocked),
          layerPolicies: [NestLayerPolicy(nestClipId: nestLId)],
          structuralEdit: NestedStructuralEdit(
            clipId: targetId,
            kind: NestedStructuralEditKind.split,
            rightClipId: 'split-right-d3',
          ),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED')),
    );
  });

  test('D4: move preserves effects, trimIn/trimOut crop keyframes, shared compound instance keeps pinned version', () {
    var p = packedDepth1();
    final raw = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    final seqRoot = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == raw['rootSequenceId']);
    final rootV = (seqRoot['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
    final nest1 = (rootV['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['source'] != null && i['source']['kind'] == 'sequence');
    final pinnedV0 = nest1['source']['version'] as String;
    // Add a second shared compound instance pinning the same child version
    final rootDur = Q.fromJson(seqRoot['duration']);
    final nestDur = Q.fromJson(nest1['timelineRange']['duration']);
    final nest2 = jsonDecode(jsonEncode(nest1)) as Map<String, dynamic>;
    nest2['id'] = 'nest-shared-2';
    nest2['version'] = '1';
    nest2['timelineRange'] = {'start': rootDur.toJson(), 'duration': nestDur.toJson()};
    (rootV['items'] as List).add(nest2);
    seqRoot['duration'] = (rootDur + nestDur).toJson();
    for (final t in (seqRoot['tracks'] as List).cast<Map<String, dynamic>>()) {
      if (t['id'] == rootV['id']) continue;
      (t['items'] as List).add({
        'id': 'gap-root-ext-${t['id']}',
        'trackId': t['id'],
        'timelineRange': {'start': rootDur.toJson(), 'duration': nestDur.toJson()},
      });
    }

    // Add opacity keyframe effect to child second video clip ('mid') and extend child sequence with a 2s tail gap so move works
    final seqChild = (raw['sequences'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['id'] == 'seq-child');
    final childDur = Q.fromJson(seqChild['duration']);
    final newChildDur = childDur + Q.of(2);
    seqChild['duration'] = newChildDur.toJson();
    final childV = (seqChild['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
    final childClips = (childV['items'] as List).cast<Map<String, dynamic>>().where((i) => i['source'] != null).toList();
    final firstClip = childClips.first;
    final targetClip = childClips.last;
    final targetId = targetClip['id'] as String;
    final clipDur = Q.fromJson(targetClip['timelineRange']['duration']);
    for (final t in (seqChild['tracks'] as List).cast<Map<String, dynamic>>()) {
      (t['items'] as List).add({
        'id': 'gap-child-tail-${t['id']}',
        'trackId': t['id'],
        'timelineRange': {'start': childDur.toJson(), 'duration': Q.of(2).toJson()},
      });
    }
    targetClip['effectIds'] = ['fx-op-d4'];
    (raw['effects'] as List).add({
      'id': 'fx-op-d4',
      'version': '1',
      'owner': {'kind': 'clip', 'id': targetId},
      'type': 'opacity',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'parameters': {'value': 1.0},
      'keyframes': [
        {
          'id': 'kf-d4-0',
          'param': 'value',
          'localTime': Q.of(0).toJson(),
          'value': 0.0,
          'interpolation': 'linear',
          'easing': null,
        },
        {
          'id': 'kf-d4-1',
          'param': 'value',
          'localTime': clipDur.toJson(),
          'value': 1.0,
          'interpolation': 'linear',
          'easing': null,
        },
      ],
      'extensions': <String, dynamic>{},
    });
    p = ProjectDocument.fromJson(raw);

    // 1. Move targetClip by +1s -> effect untouched
    final ecMove = jsonDecode(jsonEncode(sequenceOf(p, 'seq-child'))) as Map<String, dynamic>;
    final mvTrack = (ecMove['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
    final mvFirst = (mvTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == firstClip['id']);
    final mvClip = (mvTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == targetId);
    final oldS = Q.fromJson(mvClip['timelineRange']['start']);
    final mvNewS = oldS + Q.of(1);
    mvClip['timelineRange'] = {'start': mvNewS.toJson(), 'duration': clipDur.toJson()};
    mvClip['version'] = nextVersion(targetId);
    mvTrack['items'] = [
      mvFirst,
      {'id': 'gap-mv-0', 'trackId': mvTrack['id'], 'timelineRange': {'start': oldS.toJson(), 'duration': Q.of(1).toJson()}},
      mvClip,
      {'id': 'gap-mv-1', 'trackId': mvTrack['id'], 'timelineRange': {'start': (mvNewS + clipDur).toJson(), 'duration': (newChildDur - mvNewS - clipDur).toJson()}},
    ];
    final afterMove = edit(
      p,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest1['id'] as String, pinnedVersion: pinnedV0)],
        editedChildSequence: ecMove,
        layerPolicies: [NestLayerPolicy(nestClipId: nest1['id'] as String)],
        structuralEdit: NestedStructuralEdit(clipId: targetId, kind: NestedStructuralEditKind.move),
      ),
    );
    final fxMove = (afterMove.toJson()['effects'] as List).cast<Map<String, dynamic>>().firstWhere((e) => e['id'] == 'fx-op-d4');
    expect(fxMove['version'], '1');
    expect(clipOf(afterMove, 'nest-shared-2')['source']['version'], pinnedV0);

    // 2. trimIn by +half -> left keyframe value becomes 0.5
    final pin1 = clipOf(afterMove, nest1['id'] as String)['source']['version'] as String;
    final ecTrimIn = jsonDecode(jsonEncode(sequenceOf(afterMove, 'seq-child'))) as Map<String, dynamic>;
    final tiTrack = (ecTrimIn['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
    final tiFirst = (tiTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == firstClip['id']);
    final tiClip = (tiTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == targetId);
    final tiStart = Q.fromJson(tiClip['timelineRange']['start']);
    final tiU = Q.fromJson(tiClip['sourceRange']['start']);
    final half = clipDur / Q.of(2);
    final tiNewS = tiStart + half;
    tiClip['timelineRange'] = {'start': tiNewS.toJson(), 'duration': (clipDur - half).toJson()};
    tiClip['sourceRange'] = {'start': (tiU + half).toJson(), 'duration': (clipDur - half).toJson()};
    tiClip['version'] = nextVersion(targetId);
    tiTrack['items'] = [
      tiFirst,
      {'id': 'gap-ti-0', 'trackId': tiTrack['id'], 'timelineRange': {'start': oldS.toJson(), 'duration': (tiNewS - oldS).toJson()}},
      tiClip,
      {'id': 'gap-ti-1', 'trackId': tiTrack['id'], 'timelineRange': {'start': (tiStart + clipDur).toJson(), 'duration': (newChildDur - tiStart - clipDur).toJson()}},
    ];
    final afterTrimIn = edit(
      afterMove,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest1['id'] as String, pinnedVersion: pin1)],
        editedChildSequence: ecTrimIn,
        layerPolicies: [NestLayerPolicy(nestClipId: nest1['id'] as String)],
        structuralEdit: NestedStructuralEdit(clipId: targetId, kind: NestedStructuralEditKind.trimIn),
      ),
    );
    final fxTi = (afterTrimIn.toJson()['effects'] as List).cast<Map<String, dynamic>>().firstWhere((e) => e['id'] == 'fx-op-d4');
    final tiKfs = (fxTi['keyframes'] as List).cast<Map<String, dynamic>>();
    expect((tiKfs.first['value'] as num).toDouble(), closeTo(0.5, 1e-6));
    expect((tiKfs.last['value'] as num).toDouble(), closeTo(1.0, 1e-6));
    expect(clipOf(afterTrimIn, 'nest-shared-2')['source']['version'], pinnedV0);

    // 3. trimOut by -half of remaining -> right keyframe value becomes 0.75
    final pin2 = clipOf(afterTrimIn, nest1['id'] as String)['source']['version'] as String;
    final ecTrimOut = jsonDecode(jsonEncode(sequenceOf(afterTrimIn, 'seq-child'))) as Map<String, dynamic>;
    final toTrack = (ecTrimOut['tracks'] as List).cast<Map<String, dynamic>>().firstWhere((t) => t['kind'] == 'video');
    final toFirst = (toTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == firstClip['id']);
    final toClip = (toTrack['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == targetId);
    final toStart = Q.fromJson(toClip['timelineRange']['start']);
    final toU = Q.fromJson(toClip['sourceRange']['start']);
    final keptDur = Q.of(3, 10);
    toClip['timelineRange'] = {'start': toStart.toJson(), 'duration': keptDur.toJson()};
    toClip['sourceRange'] = {'start': toU.toJson(), 'duration': keptDur.toJson()};
    toClip['version'] = nextVersion(targetId);
    toTrack['items'] = [
      toFirst,
      {'id': 'gap-to-0', 'trackId': toTrack['id'], 'timelineRange': {'start': oldS.toJson(), 'duration': (toStart - oldS).toJson()}},
      toClip,
      {'id': 'gap-to-1', 'trackId': toTrack['id'], 'timelineRange': {'start': (toStart + keptDur).toJson(), 'duration': (newChildDur - toStart - keptDur).toJson()}},
    ];
    final afterTrimOut = edit(
      afterTrimIn,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest1['id'] as String, pinnedVersion: pin2)],
        editedChildSequence: ecTrimOut,
        layerPolicies: [NestLayerPolicy(nestClipId: nest1['id'] as String)],
        structuralEdit: NestedStructuralEdit(clipId: targetId, kind: NestedStructuralEditKind.trimOut),
      ),
    );
    final fxTo = (afterTrimOut.toJson()['effects'] as List).cast<Map<String, dynamic>>().firstWhere((e) => e['id'] == 'fx-op-d4');
    final toKfs = (fxTo['keyframes'] as List).cast<Map<String, dynamic>>();
    expect((toKfs.first['value'] as num).toDouble(), closeTo(0.5, 1e-6));
    expect((toKfs.last['value'] as num).toDouble(), closeTo(0.8, 1e-6));
    expect(clipOf(afterTrimOut, 'nest-shared-2')['source']['version'], pinnedV0);
  });
}
