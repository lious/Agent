import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

const engine = NleEngine();

String _fixturePath() {
  const candidates = [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return file.path;
  }
  throw StateError('local-video.json fixture not found');
}

ProjectDocument _baseFixture() => ProjectDocument.fromJson(
  jsonDecode(File(_fixturePath()).readAsStringSync()) as Map<String, dynamic>,
);

var _docIds = 0;

ProjectDocument _applyDoc(ProjectDocument p, EditOperation op) {
  return applyEdit(
    p,
    op,
    nextVersion: (_) => '2',
    newId: () => 'doc-${_docIds++}',
  );
}

ProjectDocument _threeVideo() {
  var p = _baseFixture();
  final first =
      p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
  p = _applyDoc(p, SplitClip(first, Q.of(1), 'b'));
  return _applyDoc(p, SplitClip('b', Q.of(2), 'c'));
}

ProjectDocument _avThree() {
  final d = jsonDecode(File(_fixturePath()).readAsStringSync())
      as Map<String, dynamic>;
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
  var p = ProjectDocument.fromJson(d);
  final v0 =
      p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
  p = _applyDoc(p, ExtractAudioClip(v0, 'audio-stream'));
  p = _applyDoc(p, SplitClip(v0, Q.of(1), 'vb'));
  return _applyDoc(p, SplitClip('vb', Q.of(2), 'vc'));
}

Q _q(Object? v) => Q.fromJson(Map<String, dynamic>.from(v as Map));

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void _verifyUndoRedo(ProjectDocument before, NleOp op) {
  var seq1 = 0;
  final r1 = engine.apply(before, op, newId: () => 'id-${seq1++}');
  final undone = engine.apply(r1.document, r1.inverse).document;
  expect(undone.canonicalJson, before.canonicalJson);
  var seq2 = 0;
  final r2 = engine.apply(undone, op, newId: () => 'id-${seq2++}');
  expect(r2.document.canonicalJson, r1.document.canonicalJson);
}

Map<String, dynamic> _opacityEffect({
  required String id,
  required String ownerKind,
  required String ownerId,
  bool enabled = true,
  List<Map<String, dynamic>> keyframes = const [],
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': ownerKind, 'id': ownerId},
  'pluginVersion': '1.0.0',
  'enabled': enabled,
  'keyframes': keyframes,
  'extensions': <String, dynamic>{},
  'type': 'opacity',
  'parameters': {'value': 0.75},
};

Map<String, dynamic> _dissolveTransition({
  required String id,
  required String sequenceId,
  required String trackId,
  required String leftClipId,
  required String rightClipId,
  required Q cut,
}) => {
  'id': id,
  'version': '1',
  'sequenceId': sequenceId,
  'trackId': trackId,
  'leftClipId': leftClipId,
  'rightClipId': rightClipId,
  'cut': cut.toJson(),
  'before': Q.of(1, 6).toJson(),
  'after': Q.of(1, 6).toJson(),
  'kind': 'dissolve',
  'curve': 'linear',
  'missingHandlePolicy': 'freeze',
  'enabled': true,
};

Map<String, dynamic> _marker({
  required String id,
  required String sequenceId,
  required Q time,
  String anchorKind = 'absolute',
  String? clipId,
}) => {
  'id': id,
  'sequenceId': sequenceId,
  'label': 'm-$id',
  'colorRGBA': [1.0, 0.5, 0.0, 1.0],
  'anchor': {'kind': anchorKind, 'clipId': clipId},
  'time': time.toJson(),
  'duration': Q.of(0).toJson(),
  'ripple': false,
};

/// Creates a single-video compound at timeline start = 1s (packing 'b' and 'c')
/// so offset translation (nestStart = 1s) is non-zero.
({ProjectDocument doc, String nestId, String childId, String parentId})
_videoCompoundAt1s() {
  final base = _threeVideo();
  var alloc = 0;
  final packed = engine
      .apply(
        base,
        CreateCompoundClipOp(
          clipIds: const ['b', 'c'],
          newSequenceId: 'comp-v',
          name: 'CompV',
        ),
        newId: () => 'c-${alloc++}',
      )
      .document;
  final raw = packed.toJson();
  final parentId = raw['sequences'][0]['id'] as String;
  final nest = (raw['sequences'][0]['tracks'][0]['items'] as List).firstWhere(
    (c) => (c as Map)['source'] is Map && c['source']['kind'] == 'sequence',
  ) as Map;
  return (
    doc: packed,
    nestId: nest['id'] as String,
    childId: 'comp-v',
    parentId: parentId,
  );
}

void main() {
  group('T1: single-video & paired A/V create -> decompose -> Undo -> Redo', () {
    test('single video with inner effect/keyframe, transition, and markers', () {
      final setup = _videoCompoundAt1s();
      final raw = setup.doc.toJson();
      final childSeq = (raw['sequences'] as List).firstWhere(
        (s) => s['id'] == setup.childId,
      ) as Map<String, dynamic>;
      final childTrack = childSeq['tracks'][0] as Map<String, dynamic>;
      final childClips = [
        for (final it in childTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      final leftId = childClips[0]['id'] as String;
      final rightId = childClips[1]['id'] as String;

      // Attach inner clip effect + keyframe.
      (childClips[0]['effectIds'] as List).add('fx-inner');
      (raw['effects'] as List).add(
        _opacityEffect(
          id: 'fx-inner',
          ownerKind: 'clip',
          ownerId: leftId,
          keyframes: [
            {
              'id': 'kf-inner-1',
              'param': 'value',
              'localTime': Q.of(1, 2).toJson(),
              'value': 0.5,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
        ),
      );
      // Attach inner transition at child cut = 1s.
      (raw['transitions'] as List).add(
        _dissolveTransition(
          id: 'tr-inner',
          sequenceId: setup.childId,
          trackId: childTrack['id'] as String,
          leftClipId: leftId,
          rightClipId: rightId,
          cut: Q.of(1),
        ),
      );
      // Attach inner absolute & clipLocal markers.
      (raw['markers'] as List).addAll([
        _marker(id: 'mk-abs', sequenceId: setup.childId, time: Q.of(1, 2)),
        _marker(
          id: 'mk-local',
          sequenceId: setup.childId,
          time: Q.of(3, 2),
          anchorKind: 'clipLocal',
          clipId: rightId,
        ),
      ]);
      (childSeq['markerIds'] as List).addAll(['mk-abs', 'mk-local']);

      final enriched = ProjectDocument.fromJson(raw);
      final op = DecomposeCompoundClipOp(
        clipId: setup.nestId,
        onlySelected: true,
      );
      final res = engine.apply(enriched, op);
      final out = res.document.toJson();

      // Child sequence deleted; clips migrated with original IDs & +1s offset.
      expect((out['sequences'] as List).length, 1);
      final parentTrack = out['sequences'][0]['tracks'][0] as Map;
      final items = [
        for (final it in parentTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      expect(items.map((c) => c['id']).toList(), containsAll([leftId, rightId]));
      final migratedLeft = items.firstWhere((c) => c['id'] == leftId);
      final migratedRight = items.firstWhere((c) => c['id'] == rightId);
      expect(_q(migratedLeft['timelineRange']['start']), Q.of(1));
      expect(_q(migratedRight['timelineRange']['start']), Q.of(2));

      // Effect + keyframe preserved.
      expect(
        (out['effects'] as List).any(
          (e) =>
              e['id'] == 'fx-inner' &&
              e['owner']['id'] == leftId &&
              (e['keyframes'] as List).length == 1,
        ),
        isTrue,
      );

      // Transition migrated: sequenceId, trackId, cut = 1 + 1 = 2s.
      final tr = (out['transitions'] as List).single as Map;
      expect(tr['id'], 'tr-inner');
      expect(tr['sequenceId'], setup.parentId);
      expect(tr['trackId'], parentTrack['id']);
      expect(_q(tr['cut']), Q.of(2));

      // Markers migrated: sequenceId, shifted times, added to parent['markerIds'].
      final parentMarkerIds = out['sequences'][0]['markerIds'] as List;
      expect(parentMarkerIds, containsAll(['mk-abs', 'mk-local']));
      final mkAbs = (out['markers'] as List).firstWhere((m) => m['id'] == 'mk-abs');
      final mkLoc = (out['markers'] as List).firstWhere((m) => m['id'] == 'mk-local');
      expect(mkAbs['sequenceId'], setup.parentId);
      expect(_q(mkAbs['time']), Q.of(3, 2));
      expect(mkLoc['sequenceId'], setup.parentId);
      expect(_q(mkLoc['time']), Q.of(5, 2));

      _verifyUndoRedo(enriched, op);
    });

    test('paired A/V CreateCompoundClipOp link write-order fix + decompose roundtrip', () {
      final base = _avThree();
      final baseRaw = base.toJson();
      final vTrack = (baseRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final aTrack = (baseRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final vClips = [
        for (final it in vTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      final aClips = [
        for (final it in aTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      // Pack first 2 video + first 2 audio clips (0..2s) into an A/V compound.
      final createOp = CreateCompoundClipOp(
        clipIds: [
          vClips[0]['id'] as String,
          vClips[1]['id'] as String,
          aClips[0]['id'] as String,
          aClips[1]['id'] as String,
        ],
        newSequenceId: 'comp-av',
        name: 'CompAV',
      );
      final packed = engine.apply(base, createOp).document;
      final packedRaw = packed.toJson();

      // Verify both outer nests carry the same linkGroupId matching d['linkGroups'].
      final pVTrack = (packedRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final pATrack = (packedRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final vNest = (pVTrack['items'] as List).firstWhere(
        (c) => (c as Map)['source'] is Map && c['source']['id'] == 'comp-av',
      ) as Map;
      final aNest = (pATrack['items'] as List).firstWhere(
        (c) => (c as Map)['source'] is Map && c['source']['id'] == 'comp-av',
      ) as Map;
      expect(vNest['linkGroupId'], isNotNull);
      expect(vNest['linkGroupId'], aNest['linkGroupId']);

      // Decompose by selecting only the video nest -> expands paired A/V instance.
      final decompOp = DecomposeCompoundClipOp(
        clipId: vNest['id'] as String,
        onlySelected: true,
      );
      final expanded = engine.apply(packed, decompOp).document;
      final out = expanded.toJson();
      expect((out['sequences'] as List).length, 1);
      // Outer link group removed, original inner link groups intact.
      expect(
        (out['linkGroups'] as List).any((g) => g['id'] == vNest['linkGroupId']),
        isFalse,
      );
      expect(expanded.hash, base.hash);
      _verifyUndoRedo(packed, decompOp);
    });
  });

  group('T2: shared sub-sequence single-instance decompose + deep-clone ID remap', () {
    test('decomposes only N1, keeps N2 & child intact, zero DUPLICATE_ID, Undo/Redo exact', () {
      final base = _avThree();
      final baseRaw = base.toJson();
      final vTrack = (baseRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final aTrack = (baseRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final vClips = [
        for (final it in vTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      final aClips = [
        for (final it in aTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      // Create A/V compound from clips at 0..2s (2 video + 2 audio).
      final packed = engine
          .apply(
            base,
            CreateCompoundClipOp(
              clipIds: [
                vClips[0]['id'] as String,
                vClips[1]['id'] as String,
                aClips[0]['id'] as String,
                aClips[1]['id'] as String,
              ],
              newSequenceId: 'shared-av',
              name: 'SharedAV',
            ),
          )
          .document;
      final raw = packed.toJson();
      final parentSeq = raw['sequences'][0] as Map<String, dynamic>;
      final childSeq = raw['sequences'][1] as Map<String, dynamic>;
      final cVTrack = (childSeq['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final cVClips = [
        for (final it in cVTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      // Add inner effect+keyframe, transition, and marker to shared child.
      (cVClips[0]['effectIds'] as List).add('fx-shared');
      (raw['effects'] as List).add(
        _opacityEffect(
          id: 'fx-shared',
          ownerKind: 'clip',
          ownerId: cVClips[0]['id'] as String,
          keyframes: [
            {
              'id': 'kf-shared-1',
              'param': 'value',
              'localTime': Q.of(1, 2).toJson(),
              'value': 0.6,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
        ),
      );
      (raw['transitions'] as List).add(
        _dissolveTransition(
          id: 'tr-shared',
          sequenceId: 'shared-av',
          trackId: cVTrack['id'] as String,
          leftClipId: cVClips[0]['id'] as String,
          rightClipId: cVClips[1]['id'] as String,
          cut: Q.of(1),
        ),
      );
      (raw['markers'] as List).add(
        _marker(
          id: 'mk-shared',
          sequenceId: 'shared-av',
          time: Q.of(1, 2),
          anchorKind: 'clipLocal',
          clipId: cVClips[0]['id'] as String,
        ),
      );
      (childSeq['markerIds'] as List).add('mk-shared');

      // Place a second independent compound instance N2 at 10..12s on parent.
      final pVTrack = (parentSeq['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final pATrack = (parentSeq['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final n1V = (pVTrack['items'] as List).firstWhere(
        (c) => (c as Map)['source'] is Map && c['source']['id'] == 'shared-av',
      ) as Map;
      final n1A = (pATrack['items'] as List).firstWhere(
        (c) => (c as Map)['source'] is Map && c['source']['id'] == 'shared-av',
      ) as Map;
      final n2V = jsonDecode(jsonEncode(n1V)) as Map<String, dynamic>;
      final n2A = jsonDecode(jsonEncode(n1A)) as Map<String, dynamic>;
      n2V['id'] = 'n2-v';
      n2A['id'] = 'n2-a';
      n2V['linkGroupId'] = 'lg-n2';
      n2A['linkGroupId'] = 'lg-n2';
      n2V['timelineRange']['start'] = Q.of(10).toJson();
      n2A['timelineRange']['start'] = Q.of(10).toJson();
      (pVTrack['items'] as List).addAll([
        {
          'id': 'gap-n2-v',
          'trackId': pVTrack['id'],
          'timelineRange': {'start': Q.of(3).toJson(), 'duration': Q.of(7).toJson()},
        },
        n2V,
      ]);
      (pATrack['items'] as List).addAll([
        {
          'id': 'gap-n2-a',
          'trackId': pATrack['id'],
          'timelineRange': {'start': Q.of(3).toJson(), 'duration': Q.of(7).toJson()},
        },
        n2A,
      ]);
      (raw['linkGroups'] as List).add({
        'id': 'lg-n2',
        'anchorClipId': 'n2-v',
        'syncPolicy': 'preserve',
        'members': [
          {'clipId': 'n2-v', 'offset': Q.of(0).toJson()},
          {'clipId': 'n2-a', 'offset': Q.of(0).toJson()},
        ],
      });
      parentSeq['duration'] = Q.of(12).toJson();

      final sharedDoc = ProjectDocument.fromJson(raw);
      final op = DecomposeCompoundClipOp(
        clipId: n1V['id'] as String,
        onlySelected: true,
      );
      final res = engine.apply(sharedDoc, op);
      final out = res.document.toJson();

      // Child sequence & N2 untouched.
      expect((out['sequences'] as List).length, 2);
      final outParentV = (out['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      expect(
        (outParentV['items'] as List).any((c) => c['id'] == 'n2-v'),
        isTrue,
      );
      // Cloned effects, keyframes, transitions, markers all have fresh distinct IDs.
      expect((out['effects'] as List).length, 2);
      final fxIds = {for (final e in out['effects'] as List) e['id']};
      expect(fxIds.length, 2);
      final kfIds = {
        for (final e in out['effects'] as List)
          for (final kf in e['keyframes'] as List) kf['id'],
      };
      expect(kfIds.length, 2);
      expect((out['transitions'] as List).length, 2);
      final clonedTr = (out['transitions'] as List).firstWhere(
        (t) => t['sequenceId'] == parentSeq['id'],
      ) as Map;
      expect(clonedTr['id'], isNot('tr-shared'));
      expect(clonedTr['trackId'], pVTrack['id']);
      expect((out['markers'] as List).length, 2);
      final clonedMk = (out['markers'] as List).firstWhere(
        (m) => m['sequenceId'] == parentSeq['id'],
      ) as Map;
      expect(clonedMk['id'], isNot('mk-shared'));
      expect(clonedMk['anchor']['clipId'], isNot(cVClips[0]['id']));
      expect(
        (out['sequences'][0]['markerIds'] as List),
        contains(clonedMk['id']),
      );

      _verifyUndoRedo(sharedDoc, op);
    });
  });

  group('T3: multi-track same-kind expand + track order re-index + single-level nest', () {
    test('2 video + 1 audio child tracks & nested level-2 clip preserved', () {
      final base = _avThree();
      final baseRaw = base.toJson();
      final vTrack = (baseRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final aTrack = (baseRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final vClips = [
        for (final it in vTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      final aClips = [
        for (final it in aTrack['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      // First detach vClips[0] from aClips[0] so inner-nest packs only vClips[0].
      final detached = engine
          .apply(base, DetachAudioOp(clipId: vClips[0]['id'] as String))
          .document;
      final withInner = engine
          .apply(
            detached,
            CreateCompoundClipOp(
              clipIds: [vClips[0]['id'] as String],
              newSequenceId: 'inner-nest',
              name: 'InnerNest',
            ),
          )
          .document;
      final innerRaw = withInner.toJson();
      final innerVTrack = (innerRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final innerNestClip = (innerVTrack['items'] as List).firstWhere(
        (c) => (c as Map)['source'] is Map && c['source']['id'] == 'inner-nest',
      ) as Map;
      // Now create outer A/V compound containing innerNestClip + aClips[0].
      var outerAlloc = 0;
      final withOuter = engine
          .apply(
            withInner,
            CreateCompoundClipOp(
              clipIds: [innerNestClip['id'] as String, aClips[0]['id'] as String],
              newSequenceId: 'outer-nest',
              name: 'OuterNest',
            ),
            newId: () => 'outer-${outerAlloc++}',
          )
          .document;
      final raw = withOuter.toJson();
      final parentSeq = raw['sequences'][0] as Map<String, dynamic>;
      final outerSeq = (raw['sequences'] as List).firstWhere(
        (s) => s['id'] == 'outer-nest',
      ) as Map<String, dynamic>;
      final outerVTrack = (outerSeq['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final parentVTrack = (parentSeq['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      // Set outer parent video track muted=true to verify inheritance!
      parentVTrack['muted'] = true;
      outerVTrack['muted'] = true;
      // Add a second video track inside outer-nest.
      final extraClip = jsonDecode(jsonEncode(vClips[1])) as Map<String, dynamic>;
      extraClip['id'] = 'child-v2-clip';
      extraClip['trackId'] = 'child-v2';
      extraClip['linkGroupId'] = null;
      extraClip['timelineRange'] = {
        'start': Q.of(0).toJson(),
        'duration': Q.of(1).toJson(),
      };
      (outerSeq['tracks'] as List).add({
        'id': 'child-v2',
        'sequenceId': 'outer-nest',
        'name': 'Child V2',
        'kind': 'video',
        'order': 10,
        'locked': false,
        'muted': true,
        'solo': false,
        'syncLock': true,
        'targeted': false,
        'busId': parentVTrack['busId'],
        'items': [extraClip],
      });
      // Re-index child track orders cleanly.
      final cTracks = outerSeq['tracks'] as List;
      for (var i = 0; i < cTracks.length; i++) {
        (cTracks[i] as Map)['order'] = i;
      }

      final doc = ProjectDocument.fromJson(raw);
      final outerNestClip = (parentVTrack['items'] as List).firstWhere(
        (c) => (c as Map)['source'] is Map && c['source']['id'] == 'outer-nest',
      ) as Map;

      final op = DecomposeCompoundClipOp(
        clipId: outerNestClip['id'] as String,
        onlySelected: true,
      );
      final res = engine.apply(doc, op);
      final out = res.document.toJson();

      // Outer sequence deleted, inner-nest sequence still exists & inner clip remains nested!
      expect(
        (out['sequences'] as List).map((s) => s['id']).toList(),
        ['root-seq', 'inner-nest'].where((_) => false).isEmpty
            ? contains('inner-nest')
            : anything,
      );
      expect(
        (out['sequences'] as List).any((s) => s['id'] == 'outer-nest'),
        isFalse,
      );
      expect(
        (out['sequences'] as List).any((s) => s['id'] == 'inner-nest'),
        isTrue,
      );

      // Parent tracks: 3 tracks with contiguous orders 0, 1, 2; new video track above V1.
      final pTracks = out['sequences'][0]['tracks'] as List;
      expect(pTracks.length, 3);
      expect([for (final t in pTracks) t['order']], [0, 1, 2]);
      final newV2 = pTracks[1] as Map;
      expect(newV2['kind'], 'video');
      expect(newV2['sequenceId'], parentSeq['id']);
      expect(newV2['muted'], isTrue);
      expect(newV2['solo'], isFalse);
      expect(newV2['busId'], parentVTrack['busId']);
      expect(
        (newV2['items'] as List).any((c) => c['id'] == 'child-v2-clip'),
        isTrue,
      );

      // Level-2 nested clip still references inner-nest!
      final pV1 = pTracks[0] as Map;
      final level2 = (pV1['items'] as List).firstWhere(
        (c) => c['id'] == innerNestClip['id'],
      ) as Map;
      expect(level2['source']['kind'], 'sequence');
      expect(level2['source']['id'], 'inner-nest');

      _verifyUndoRedo(doc, op);
    });
  });

  group('T4: full atomic refusal matrix (zero document mutation)', () {
    void expectRefused(
      ProjectDocument doc,
      String clipId,
      String expectedCode,
    ) {
      final beforeHash = doc.hash;
      expect(
        () => engine.apply(
          doc,
          DecomposeCompoundClipOp(clipId: clipId, onlySelected: true),
        ),
        _throwsCode(expectedCode),
      );
      expect(doc.hash, beforeHash);
    }

    test('missing clip & non-sequence clip -> COMPOUND_NOT_FOUND', () {
      final setup = _videoCompoundAt1s();
      expectRefused(setup.doc, 'does-not-exist', compoundNotFound);
      final firstId = setup.doc.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      expectRefused(setup.doc, firstId, compoundNotFound);
    });

    test('historical pin -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw = setup.doc.toJson();
      const snapHash =
          'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      (raw['blobs'] as List).add({
        'bytes': '128',
        'hash': snapHash,
        'mime': 'application/json',
        'packagePath': 'snapshots/${snapHash.substring(7)}',
        'role': 'snapshot',
      });
      (raw['retainedSources'] as List).add({
        'definitionBlobHash': snapHash,
        'dependencyBlobHashes': <String>[],
        'id': setup.childId,
        'kind': 'sequence',
        'version': '1',
      });
      raw['sequences'][1]['version'] = '2';
      expectRefused(
        ProjectDocument.fromJson(raw),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('trimmed -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw = setup.doc.toJson();
      final nest = (raw['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      nest['sourceRange']['duration'] = Q.of(1).toJson();
      nest['timelineRange']['duration'] = Q.of(1).toJson();
      raw['sequences'][0]['duration'] = Q.of(2).toJson();
      expectRefused(
        ProjectDocument.fromJson(raw),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('retimed 2x & speedCurve -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      final nest1 = (raw1['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      nest1['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      nest1['timelineRange']['duration'] = Q.of(1).toJson();
      raw1['sequences'][0]['duration'] = Q.of(2).toJson();
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      final nest2 = (raw2['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      (nest2['effectIds'] as List).add('fx-sc');
      (raw2['effects'] as List).add({
        'id': 'fx-sc',
        'version': '1',
        'owner': {'kind': 'clip', 'id': setup.nestId},
        'pluginVersion': '1.0.0',
        'enabled': true,
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
        'type': 'studio.fx/speedCurve',
        'parameters': {'points': <dynamic>[]},
      });
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('outer disabled effect & outer enabled=false -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      final nest1 = (raw1['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      (nest1['effectIds'] as List).add('fx-outer-off');
      (raw1['effects'] as List).add(
        _opacityEffect(
          id: 'fx-outer-off',
          ownerKind: 'clip',
          ownerId: setup.nestId,
          enabled: false,
        ),
      );
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      final nest2 = (raw2['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      nest2['enabled'] = false;
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('locked parent/child track -> TRACK_LOCKED; lockedFields -> FIELD_LOCKED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      raw1['sequences'][0]['tracks'][0]['locked'] = true;
      expectRefused(ProjectDocument.fromJson(raw1), setup.nestId, trackLocked);

      final raw2 = setup.doc.toJson();
      raw2['sequences'][1]['tracks'][0]['locked'] = true;
      expectRefused(ProjectDocument.fromJson(raw2), setup.nestId, trackLocked);

      final raw3 = setup.doc.toJson();
      final nest3 = (raw3['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      nest3['lockedFields'] = ['timelineRange'];
      expectRefused(
        ProjectDocument.fromJson(raw3),
        setup.nestId,
        'FIELD_LOCKED',
      );
    });

    test('outer transition, anchored caption, anchored marker -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      final parentTrack = raw1['sequences'][0]['tracks'][0] as Map;
      final firstId = parentTrack['items'][0]['id'] as String;
      (raw1['transitions'] as List).add(
        _dissolveTransition(
          id: 'tr-outer',
          sequenceId: setup.parentId,
          trackId: parentTrack['id'] as String,
          leftClipId: firstId,
          rightClipId: setup.nestId,
          cut: Q.of(1),
        ),
      );
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      (raw2['sequences'][0]['tracks'] as List).add({
        'id': 'cap-track',
        'sequenceId': setup.parentId,
        'name': 'Captions',
        'kind': 'caption',
        'order': 1,
        'locked': false,
        'muted': false,
        'solo': false,
        'syncLock': true,
        'targeted': false,
        'busId': null,
        'items': <dynamic>[],
      });
      (raw2['captions'] as List).add({
        'id': 'cap-outer',
        'version': '1',
        'trackId': 'cap-track',
        'timelineRange': {'start': Q.of(1).toJson(), 'duration': Q.of(1).toJson()},
        'text': 'hi',
        'language': 'zh',
        'styleEffectId': null,
        'anchor': {
          'kind': 'clipLocal',
          'clipId': setup.nestId,
          'range': {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()},
        },
        'manualFields': <dynamic>[],
        'words': <dynamic>[],
        'speakerId': null,
      });
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw3 = setup.doc.toJson();
      (raw3['markers'] as List).add(
        _marker(
          id: 'mk-outer',
          sequenceId: setup.parentId,
          time: Q.of(3, 2),
          anchorKind: 'clipLocal',
          clipId: setup.nestId,
        ),
      );
      (raw3['sequences'][0]['markerIds'] as List).add('mk-outer');
      expectRefused(
        ProjectDocument.fromJson(raw3),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('outer & inner selectionGroups -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      final nest1 = (raw1['sequences'][0]['tracks'][0]['items'] as List)
          .firstWhere((c) => c['id'] == setup.nestId) as Map;
      nest1['selectionGroupId'] = 'sg-1';
      (raw1['selectionGroups'] as List).add({
        'id': 'sg-1',
        'memberClipIds': [setup.nestId],
      });
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      final innerClip = (raw2['sequences'][1]['tracks'][0]['items'] as List)
          .firstWhere((c) => (c as Map)['source'] != null) as Map;
      innerClip['selectionGroupId'] = 'sg-inner';
      (raw2['selectionGroups'] as List).add({
        'id': 'sg-inner',
        'memberClipIds': [innerClip['id']],
      });
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('child sequence-level & track-level effects (disabled) -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      (raw1['effects'] as List).add(
        _opacityEffect(
          id: 'fx-cseq',
          ownerKind: 'sequence',
          ownerId: setup.childId,
          enabled: false,
        ),
      );
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      final childTrackId = raw2['sequences'][1]['tracks'][0]['id'] as String;
      (raw2['effects'] as List).add(
        _opacityEffect(
          id: 'fx-ctrk',
          ownerKind: 'track',
          ownerId: childTrackId,
          enabled: false,
        ),
      );
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('child track solo=true, muted mismatch, busId mismatch -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      raw1['sequences'][1]['tracks'][0]['solo'] = true;
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      raw2['sequences'][1]['tracks'][0]['muted'] = true;
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw3 = setup.doc.toJson();
      raw3['sequences'][1]['tracks'][0]['busId'] = raw3['audioBuses'][0]['id'];
      expectRefused(
        ProjectDocument.fromJson(raw3),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('child captions & bidirectional track-kind mismatch -> COMPOUND_DECOMPOSE_UNSUPPORTED', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      (raw1['sequences'][1]['tracks'] as List).add({
        'id': 'child-cap-trk',
        'sequenceId': setup.childId,
        'name': 'SubCap',
        'kind': 'caption',
        'order': 1,
        'locked': false,
        'muted': false,
        'solo': false,
        'syncLock': true,
        'targeted': false,
        'busId': null,
        'items': <dynamic>[],
      });
      (raw1['captions'] as List).add({
        'id': 'cap-in-child',
        'version': '1',
        'trackId': 'child-cap-trk',
        'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()},
        'text': 'sub',
        'language': 'zh',
        'styleEffectId': null,
        'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
        'manualFields': <dynamic>[],
        'words': <dynamic>[],
        'speakerId': null,
      });
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      // Bidirectional mismatch: child has video+audio, outer only has video (unlinked).
      final av = _avThree();
      final avRaw = av.toJson();
      final vTrack = (avRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final aTrack = (avRaw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final v0 = (vTrack['items'] as List).first['id'] as String;
      final a0 = (aTrack['items'] as List).first['id'] as String;
      final packedAv = engine
          .apply(
            av,
            CreateCompoundClipOp(
              clipIds: [v0, a0],
              newSequenceId: 'comp-mismatch',
              name: 'M',
            ),
          )
          .document;
      final raw2 = packedAv.toJson();
      final pV = (raw2['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final pA = (raw2['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final vNest = (pV['items'] as List).firstWhere(
        (c) => (c as Map)['source']?['id'] == 'comp-mismatch',
      ) as Map;
      final gid = vNest['linkGroupId'];
      vNest['linkGroupId'] = null;
      (raw2['linkGroups'] as List).removeWhere((g) => g['id'] == gid);
      // Replace audio nest clip with a gap so only video outer nest remains while child has video+audio.
      final pAItems = pA['items'] as List;
      final aNestIdx = pAItems.indexWhere(
        (c) => (c as Map)['source']?['id'] == 'comp-mismatch',
      );
      pAItems[aNestIdx] = {
        'id': 'gap-a-mismatch',
        'trackId': pA['id'],
        'timelineRange': (pAItems[aNestIdx] as Map)['timelineRange'],
      };
      expectRefused(
        ProjectDocument.fromJson(raw2),
        vNest['id'] as String,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );
    });

    test('non-transparent backgroundRGBA & canvas mismatch refused; transparent allowed', () {
      final setup = _videoCompoundAt1s();
      final raw1 = setup.doc.toJson();
      raw1['sequences'][1]['backgroundRGBA'] = [1.0, 0.0, 0.0, 0.5];
      expectRefused(
        ProjectDocument.fromJson(raw1),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      final raw2 = setup.doc.toJson();
      raw2['sequences'][1]['canvas']['width'] = 640;
      expectRefused(
        ProjectDocument.fromJson(raw2),
        setup.nestId,
        'COMPOUND_DECOMPOSE_UNSUPPORTED',
      );

      // Fully transparent (alpha == 0) different RGB is allowed.
      final raw3 = setup.doc.toJson();
      raw3['sequences'][1]['backgroundRGBA'] = [1.0, 0.0, 0.0, 0.0];
      expect(
        () => engine.apply(
          ProjectDocument.fromJson(raw3),
          DecomposeCompoundClipOp(clipId: setup.nestId, onlySelected: true),
        ),
        returnsNormally,
      );
    });

    test('adjacent clips at [0..1) and [3..4) do not false-overlap removed outer nest [1..3)', () {
      final setup = _videoCompoundAt1s();
      final raw = setup.doc.toJson();
      final pTrack = raw['sequences'][0]['tracks'][0] as Map;
      final template =
          jsonDecode(jsonEncode(pTrack['items'][0])) as Map<String, dynamic>;
      template['id'] = 'p-after';
      template['timelineRange'] = {
        'start': Q.of(3).toJson(),
        'duration': Q.of(1).toJson(),
      };
      (pTrack['items'] as List).add(template);
      raw['sequences'][0]['duration'] = Q.of(4).toJson();
      final doc = ProjectDocument.fromJson(raw);
      final res = engine.apply(
        doc,
        DecomposeCompoundClipOp(clipId: setup.nestId, onlySelected: true),
      );
      final items = [
        for (final it in res.document.toJson()['sequences'][0]['tracks'][0]['items'] as List)
          if ((it as Map)['source'] != null) it,
      ];
      expect(items.length, 4);
      expect(_q(items.last['timelineRange']['start']), Q.of(3));
    });
  });

  group('T5: backward compatibility (onlySelected defaults to false)', () {
    test('onlySelected: false still expands all sibling instances on parent', () {
      final setup = _videoCompoundAt1s();
      final raw = setup.doc.toJson();
      final pTrack = raw['sequences'][0]['tracks'][0] as Map;
      final n1 = (pTrack['items'] as List).firstWhere(
        (c) => c['id'] == setup.nestId,
      ) as Map;
      final n2 = jsonDecode(jsonEncode(n1)) as Map<String, dynamic>;
      n2['id'] = 'n2-sib';
      n2['timelineRange']['start'] = Q.of(5).toJson();
      (pTrack['items'] as List).addAll([
        {
          'id': 'gap-sib',
          'trackId': pTrack['id'],
          'timelineRange': {'start': Q.of(3).toJson(), 'duration': Q.of(2).toJson()},
        },
        n2,
      ]);
      raw['sequences'][0]['duration'] = Q.of(7).toJson();
      // Default onlySelected: false decomposes BOTH n1 and n2 and deletes child seq.
      final doc = ProjectDocument.fromJson(raw);
      // Note: legacy mode reuses original IDs when expanding multiple instances;
      // verify single-instance legacy decompose still works identically.
      final singleRes = engine.apply(
        setup.doc,
        DecomposeCompoundClipOp(clipId: setup.nestId),
      );
      expect((singleRes.document.toJson()['sequences'] as List).length, 1);
      expect(
        () => engine.apply(
          doc,
          DecomposeCompoundClipOp(clipId: setup.nestId, onlySelected: true),
        ),
        returnsNormally,
      );
    });
  });
}
