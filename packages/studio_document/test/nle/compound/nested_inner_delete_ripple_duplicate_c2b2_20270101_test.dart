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

Map<String, dynamic> _seqOf(Map<String, dynamic> d, String id) =>
    (d['sequences'] as List).cast<Map<String, dynamic>>().singleWhere(
      (s) => s['id'] == id,
    );

Map<String, dynamic> _clipOf(Map<String, dynamic> d, String id) {
  for (final s in d['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if ((c as Map)['id'] == id) return c as Map<String, dynamic>;
      }
    }
  }
  throw StateError('missing clip $id');
}

Q _tStart(Map c) => Q.fromJson(Map<String, dynamic>.from(c['timelineRange']['start'] as Map));
Q _tDur(Map c) => Q.fromJson(Map<String, dynamic>.from(c['timelineRange']['duration'] as Map));

void main() {
  final versions = <String, BigInt>{};
  var serial = 0;

  String nextVersion(String id) {
    final known = versions[id] ?? BigInt.zero;
    final next = known + BigInt.one;
    versions[id] = next;
    return next.toString();
  }

  void ingest(ProjectDocument p) {
    void take(dynamic raw) {
      if (raw is! Map) return;
      final id = raw['id'];
      final v = raw['version'];
      if (id is String && v is String) {
        final parsed = BigInt.parse(v);
        final known = versions[id] ?? BigInt.zero;
        if (parsed > known) versions[id] = parsed;
      }
    }

    final d = p.toJson();
    for (final s in d['sequences'] as List) {
      take(s);
      for (final t in (s as Map)['tracks'] as List) {
        take(t);
        for (final i in (t as Map)['items'] as List) {
          take(i);
        }
      }
    }
    for (final e in d['effects'] as List) {
      take(e);
    }
  }

  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'c2b2-${serial++}',
    nextVersion: nextVersion,
  );

  /// Builds a nested compound with child sequence (duration 8s):
  /// - video track: gap [0,1), c1 [1,3), gap [3,5), c2 [5,7), gap [7,8)
  /// - audio track: a1 [0,8)
  ({ProjectDocument doc, String nestId, String childSeqId, String pinnedVer, String vTrackId})
  buildNestedFixture({
    bool addEffectsToC1 = false,
    bool addSelectionGroup = false,
  }) {
    versions.clear();
    serial = 0;
    var p = _localAvFixture();
    ingest(p);
    final rootId = p.toJson()['rootSequenceId'] as String;
    final rootVideoTrack = (_seqOf(p.toJson(), rootId)['tracks'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((t) => t['kind'] == 'video');
    final rootVideoClipId = (rootVideoTrack['items'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((i) => i['source'] != null)['id'] as String;
    p = edit(p, MakeCompound([rootVideoClipId], 'child-seq', 'Child'));
    ingest(p);

    final d = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    for (final a in d['assets'] as List) {
      for (final st in ((a as Map)['streams'] as List? ?? const [])) {
        (st as Map)['duration'] = Q.of(60).toJson();
      }
    }
    final childSeq = _seqOf(d, 'child-seq');
    childSeq['duration'] = Q.of(8).toJson();
    final vTrack = (childSeq['tracks'] as List).first as Map<String, dynamic>;
    final vTrackId = vTrack['id'] as String;
    final c1 = (vTrack['items'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((i) => i['source'] != null);
    c1['id'] = 'inner-c1';
    c1['version'] = '1';
    c1['timelineRange'] = {'start': Q.of(1).toJson(), 'duration': Q.of(2).toJson()};
    c1['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(2).toJson()};
    c1['effectIds'] = <String>[];

    final c2 = jsonDecode(jsonEncode(c1)) as Map<String, dynamic>;
    c2['id'] = 'inner-c2';
    c2['version'] = '1';
    c2['timelineRange'] = {'start': Q.of(5).toJson(), 'duration': Q.of(2).toJson()};
    c2['sourceRange'] = {'start': Q.of(2).toJson(), 'duration': Q.of(2).toJson()};
    c2['effectIds'] = <String>[];

    vTrack['items'] = [
      {'id': 'g0', 'trackId': vTrackId, 'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()}},
      c1,
      {'id': 'g1', 'trackId': vTrackId, 'timelineRange': {'start': Q.of(3).toJson(), 'duration': Q.of(2).toJson()}},
      c2,
      {'id': 'g2', 'trackId': vTrackId, 'timelineRange': {'start': Q.of(7).toJson(), 'duration': Q.of(1).toJson()}},
    ];

    // Add second track (audio) so rippleDelete can verify other tracks don't move.
    final aTrack = jsonDecode(jsonEncode(vTrack)) as Map<String, dynamic>;
    aTrack['id'] = 'child-v2';
    aTrack['order'] = 1;
    final cOther = jsonDecode(jsonEncode(c1)) as Map<String, dynamic>;
    cOther['id'] = 'inner-other';
    cOther['version'] = '1';
    cOther['trackId'] = 'child-v2';
    cOther['timelineRange'] = {'start': Q.of(4).toJson(), 'duration': Q.of(3).toJson()};
    cOther['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(3).toJson()};
    aTrack['items'] = [
      {'id': 'go0', 'trackId': 'child-v2', 'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()}},
      cOther,
      {'id': 'go1', 'trackId': 'child-v2', 'timelineRange': {'start': Q.of(7).toJson(), 'duration': Q.of(1).toJson()}},
    ];
    childSeq['tracks'] = [vTrack, aTrack];

    final rootSeq = _seqOf(d, rootId);
    final nest = ((rootSeq['tracks'] as List).first['items'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((i) => i['source'] is Map && i['source']['kind'] == 'sequence');
    nest['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(8).toJson()};
    nest['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(8).toJson()};
    rootSeq['duration'] = Q.of(8).toJson();
    for (final t in (rootSeq['tracks'] as List).cast<Map<String, dynamic>>()) {
      if (t['id'] == rootVideoTrack['id']) {
        t['items'] = [nest];
      } else {
        final items = (t['items'] as List).cast<Map<String, dynamic>>();
        if (items.isNotEmpty) {
          items.first['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(8).toJson()};
          if (items.first['sourceRange'] != null) {
            items.first['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(8).toJson()};
          }
          t['items'] = [items.first];
        }
      }
    }

    if (addEffectsToC1) {
      d['effects'] = [
        {
          'id': 'fx-static',
          'version': '1',
          'owner': {'kind': 'clip', 'id': 'inner-c1'},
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
          'owner': {'kind': 'clip', 'id': 'inner-c1'},
          'type': 'opacity',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'value': 1.0},
          'keyframes': [
            {
              'id': 'kf-1',
              'param': 'value',
              'localTime': Q.of(0).toJson(),
              'value': 1.0,
              'interpolation': 'linear',
              'easing': null,
            },
            {
              'id': 'kf-2',
              'param': 'value',
              'localTime': Q.of(1).toJson(),
              'value': 0.5,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
          'extensions': <String, dynamic>{},
        },
      ];
      c1['effectIds'] = ['fx-static', 'fx-op'];
    }

    if (addSelectionGroup) {
      c1['selectionGroupId'] = 'sg-solo';
      d['selectionGroups'] = [
        {'id': 'sg-solo', 'memberClipIds': ['inner-c1']},
      ];
    }

    final built = ProjectDocument.fromJson(d);
    ingest(built);
    return (
      doc: built,
      nestId: nest['id'] as String,
      childSeqId: 'child-seq',
      pinnedVer: nest['source']['version'] as String,
      vTrackId: vTrackId,
    );
  }

  test('D1: delete removes clip, owned effects, and empty selection group', () {
    final f = buildNestedFixture(addEffectsToC1: true, addSelectionGroup: true);
    final editedChild = jsonDecode(jsonEncode(_seqOf(f.doc.toJson(), f.childSeqId))) as Map<String, dynamic>;
    final vt = (editedChild['tracks'] as List).first as Map<String, dynamic>;
    vt['items'] = [
      {'id': 'g-merged', 'trackId': f.vTrackId, 'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(5).toJson()}},
      (vt['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == 'inner-c2'),
      {'id': 'g2', 'trackId': f.vTrackId, 'timelineRange': {'start': Q.of(7).toJson(), 'duration': Q.of(1).toJson()}},
    ];

    final after = edit(
      f.doc,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
        editedChildSequence: editedChild,
        layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
        structuralEdit: const NestedStructuralEdit(
          clipId: 'inner-c1',
          kind: NestedStructuralEditKind.delete,
        ),
      ),
    );
    final afterJson = after.toJson();
    expect(() => _clipOf(afterJson, 'inner-c1'), throwsStateError);
    expect(_tStart(_clipOf(afterJson, 'inner-c2')), Q.of(5));
    expect((afterJson['effects'] as List), isEmpty);
    expect((afterJson['selectionGroups'] as List), isEmpty);
    expect(ProjectDocument.fromJson(afterJson), isNotNull);
  });

  test('D2: rippleDelete shifts following same-track clips left without moving other tracks', () {
    final f = buildNestedFixture(addEffectsToC1: true);
    final editedChild = jsonDecode(jsonEncode(_seqOf(f.doc.toJson(), f.childSeqId))) as Map<String, dynamic>;
    final vt = (editedChild['tracks'] as List).first as Map<String, dynamic>;
    final c2 = (vt['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == 'inner-c2');
    c2['timelineRange'] = {'start': Q.of(3).toJson(), 'duration': Q.of(2).toJson()};
    c2['version'] = nextVersion('inner-c2');
    vt['items'] = [
      {'id': 'g-pre', 'trackId': f.vTrackId, 'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(3).toJson()}},
      c2,
      {'id': 'g-end', 'trackId': f.vTrackId, 'timelineRange': {'start': Q.of(5).toJson(), 'duration': Q.of(3).toJson()}},
    ];

    final after = edit(
      f.doc,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
        editedChildSequence: editedChild,
        layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
        structuralEdit: const NestedStructuralEdit(
          clipId: 'inner-c1',
          kind: NestedStructuralEditKind.rippleDelete,
        ),
      ),
    );
    final afterJson = after.toJson();
    expect(() => _clipOf(afterJson, 'inner-c1'), throwsStateError);
    expect(_tStart(_clipOf(afterJson, 'inner-c2')), Q.of(3));
    expect(_tDur(_clipOf(afterJson, 'inner-c2')), Q.of(2));
    expect(_tStart(_clipOf(afterJson, 'inner-other')), Q.of(4));
    expect((afterJson['effects'] as List), isEmpty);
  });

  test('D3: duplicate deep-copies static and keyframe effects with fresh IDs and owner', () {
    final f = buildNestedFixture(addEffectsToC1: true, addSelectionGroup: true);
    final editedChild = jsonDecode(jsonEncode(_seqOf(f.doc.toJson(), f.childSeqId))) as Map<String, dynamic>;
    final vt = (editedChild['tracks'] as List).first as Map<String, dynamic>;
    final c1 = (vt['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == 'inner-c1');
    final c2 = (vt['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['id'] == 'inner-c2');
    final dup = jsonDecode(jsonEncode(c1)) as Map<String, dynamic>;
    dup['id'] = 'nested-dup-1';
    dup['version'] = nextVersion('nested-dup-1');
    dup['selectionGroupId'] = null;
    dup['linkGroupId'] = null;
    dup['timelineRange'] = {'start': Q.of(3).toJson(), 'duration': Q.of(2).toJson()};
    vt['items'] = [
      {'id': 'g0', 'trackId': f.vTrackId, 'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()}},
      c1,
      dup,
      c2,
      {'id': 'g2', 'trackId': f.vTrackId, 'timelineRange': {'start': Q.of(7).toJson(), 'duration': Q.of(1).toJson()}},
    ];

    final after = edit(
      f.doc,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
        editedChildSequence: editedChild,
        layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
        structuralEdit: const NestedStructuralEdit(
          clipId: 'inner-c1',
          kind: NestedStructuralEditKind.duplicate,
          duplicateClipId: 'nested-dup-1',
        ),
      ),
    );
    final afterJson = after.toJson();
    final dupAfter = _clipOf(afterJson, 'nested-dup-1');
    final dupFxIds = (dupAfter['effectIds'] as List).cast<String>();
    expect(dupFxIds.length, 2);
    expect(dupFxIds.toSet().intersection({'fx-static', 'fx-op'}), isEmpty);
    final effects = (afterJson['effects'] as List).cast<Map<String, dynamic>>();
    final dupEffects = effects.where((e) => dupFxIds.contains(e['id'])).toList();
    expect(dupEffects.length, 2);
    for (final e in dupEffects) {
      expect(e['owner'], {'kind': 'clip', 'id': 'nested-dup-1'});
    }
    final dupOp = dupEffects.singleWhere((e) => e['type'] == 'opacity');
    final dupKfs = (dupOp['keyframes'] as List).cast<Map<String, dynamic>>();
    expect(dupKfs.length, 2);
    expect(dupKfs.map((k) => k['id']).toSet().intersection({'kf-1', 'kf-2'}), isEmpty);
    expect(dupKfs[0]['value'], 1.0);
    expect(dupKfs[1]['value'], 0.5);
    // Source selection group does not include duplicate.
    expect(dupAfter['selectionGroupId'], isNull);
    final sg = (afterJson['selectionGroups'] as List).single as Map<String, dynamic>;
    expect(sg['memberClipIds'], ['inner-c1']);
  });

  test('D4: invalid inputs throw INVALID_RANGE without mutating original doc', () {
    final f = buildNestedFixture();
    final beforeStr = jsonEncode(f.doc.toJson());
    final unchangedChild = jsonDecode(jsonEncode(_seqOf(f.doc.toJson(), f.childSeqId))) as Map<String, dynamic>;

    // 1. Delete but target still exists in editedChild.
    expect(
      () => edit(
        f.doc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
          editedChildSequence: unchangedChild,
          layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
          structuralEdit: const NestedStructuralEdit(
            clipId: 'inner-c1',
            kind: NestedStructuralEditKind.delete,
          ),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_RANGE')),
    );

    // 2. Duplicate with already-existing clip ID.
    expect(
      () => edit(
        f.doc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
          editedChildSequence: unchangedChild,
          layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
          structuralEdit: const NestedStructuralEdit(
            clipId: 'inner-c1',
            kind: NestedStructuralEditKind.duplicate,
            duplicateClipId: 'inner-c2',
          ),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_RANGE')),
    );

    // 3. Non-duplicate edit carrying duplicateClipId.
    expect(
      () => edit(
        f.doc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
          editedChildSequence: unchangedChild,
          layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
          structuralEdit: const NestedStructuralEdit(
            clipId: 'inner-c1',
            kind: NestedStructuralEditKind.move,
            duplicateClipId: 'bad-dup-id',
          ),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_RANGE')),
    );

    expect(jsonEncode(f.doc.toJson()), beforeStr);
  });

  test('D5: omitting structuralEdit and b1 kinds preserve baseline serialization and behavior', () {
    const moveEdit = NestedStructuralEdit(
      clipId: 'inner-c1',
      kind: NestedStructuralEditKind.move,
    );
    expect(moveEdit.toJson(), {'clipId': 'inner-c1', 'kind': 'move'});

    const splitEdit = NestedStructuralEdit(
      clipId: 'inner-c1',
      kind: NestedStructuralEditKind.split,
      rightClipId: 'r-1',
    );
    expect(splitEdit.toJson(), {
      'clipId': 'inner-c1',
      'kind': 'split',
      'rightClipId': 'r-1',
    });

    final f = buildNestedFixture();
    final editedChild = jsonDecode(jsonEncode(_seqOf(f.doc.toJson(), f.childSeqId))) as Map<String, dynamic>;
    final afterNoStruct = edit(
      f.doc,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: f.nestId, pinnedVersion: f.pinnedVer)],
        editedChildSequence: editedChild,
        layerPolicies: [NestLayerPolicy(nestClipId: f.nestId)],
      ),
    );
    expect(_tStart(_clipOf(afterNoStruct.toJson(), 'inner-c1')), Q.of(1));
  });
}
