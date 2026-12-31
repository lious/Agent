import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Map<String, dynamic> _baseVideoJson({int clipCount = 3}) {
  final fixture = [
    File('fixtures/project/local-video.json'),
    File('../../fixtures/project/local-video.json'),
  ].firstWhere((f) => f.existsSync());
  final d = jsonDecode(fixture.readAsStringSync()) as Map<String, dynamic>;
  final s = d['sequences'][0] as Map<String, dynamic>;
  final t = (s['tracks'] as List)[0] as Map<String, dynamic>;
  final template = (t['items'] as List)[0] as Map<String, dynamic>;
  // Give the asset plenty of duration (10s) so clips have generous head/tail handles.
  final asset = (d['assets'] as List)[0] as Map<String, dynamic>;
  final stream = (asset['streams'] as List)[0] as Map<String, dynamic>;
  stream['duration'] = Q.of(10).toJson();
  t['items'] = [
    for (var i = 0; i < clipCount; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'timelineRange': {
          'start': Q.of(i).toJson(),
          'duration': Q.of(1).toJson(),
        },
        'sourceRange': {
          'start': Q.of(i + 1).toJson(),
          'duration': Q.of(1).toJson(),
        },
      },
  ];
  s['duration'] = Q.of(clipCount).toJson();
  return d;
}

Map<String, dynamic> _audioEqualPowerJson() {
  final d = _baseVideoJson(clipCount: 2);
  final s = d['sequences'][0] as Map<String, dynamic>;
  final videoAsset = (d['assets'] as List)[0] as Map<String, dynamic>;
  final audioAsset = jsonDecode(jsonEncode(videoAsset)) as Map<String, dynamic>;
  audioAsset['id'] = 'asset-audio-1';
  audioAsset['kind'] = 'audio';
  final aStream = (audioAsset['streams'] as List)[0] as Map<String, dynamic>;
  aStream['id'] = 'stream-audio-1';
  aStream['type'] = 'audio';
  aStream['timeBase'] = Q.of(1, 48000).toJson();
  aStream['sampleRate'] = 48000;
  aStream['channels'] = 2;
  aStream['channelLayout'] = 'stereo';
  aStream['duration'] = Q.of(10).toJson();
  (d['assets'] as List).add(audioAsset);
  ((d['rightsRecords'] as List)[0]['assetIds'] as List).add('asset-audio-1');

  final template =
      ((s['tracks'] as List)[0]['items'] as List)[0] as Map<String, dynamic>;
  Map<String, dynamic> audioClip(String id, int startSec) => {
    ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
    'id': id,
    'trackId': 'A1',
    'source': {
      'kind': 'asset',
      'id': 'asset-audio-1',
      'version': audioAsset['version'],
      'streamId': 'stream-audio-1',
    },
    'timelineRange': {
      'start': Q.of(startSec).toJson(),
      'duration': Q.of(1).toJson(),
    },
    'sourceRange': {
      'start': Q.of(startSec + 1).toJson(),
      'duration': Q.of(1).toJson(),
    },
  };

  (s['tracks'] as List).add({
    'id': 'A1',
    'sequenceId': s['id'],
    'name': 'A1',
    'kind': 'audio',
    'order': 1,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'targeted': true,
    'busId': s['masterBusId'] ?? 'bus-master',
    'items': [audioClip('a-0', 0), audioClip('a-1', 1)],
  });

  d['transitions'] = [
    {
      'id': 'axf-1',
      'version': '1',
      'sequenceId': s['id'],
      'trackId': 'A1',
      'leftClipId': 'a-0',
      'rightClipId': 'a-1',
      'cut': Q.of(1).toJson(),
      'before': Q.of(1, 5).toJson(),
      'after': Q.of(1, 5).toJson(),
      'kind': 'audioEqualPower',
      'curve': 'linear',
      'missingHandlePolicy': 'reject',
      'enabled': true,
    },
  ];
  return d;
}

void main() {
  var serial = 1000;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    nextVersion: (_) => '${serial++}',
    newId: () => 'tr-${serial++}',
  );

  final videoTransitionBuilders = <String, EditOperation Function(String, String)>{
    'dissolve': (l, r) => SetDissolve(l, r, Q.of(1, 5), Q.of(1, 5)),
    lumaWipeEffectType: (l, r) =>
        SetLumaWipe(l, r, Q.of(1, 5), Q.of(1, 5), softness: 0.1, invert: false),
    pushTransitionEffectType: (l, r) =>
        SetPushTransition(l, r, Q.of(1, 5), Q.of(1, 5), direction: 'left'),
    slideTransitionEffectType: (l, r) =>
        SetSlideTransition(l, r, Q.of(1, 5), Q.of(1, 5), direction: 'left'),
    wipeTransitionEffectType: (l, r) =>
        SetWipeTransition(l, r, Q.of(1, 5), Q.of(1, 5), direction: 'left'),
    dipToColorTransitionEffectType: (l, r) => SetDipToColorTransition(
      l,
      r,
      Q.of(1, 5),
      Q.of(1, 5),
    ),
    irisWipeTransitionEffectType: (l, r) => SetIrisWipeTransition(
      l,
      r,
      Q.of(1, 5),
      Q.of(1, 5),
    ),
    clockWipeTransitionEffectType: (l, r) => SetClockWipeTransition(
      l,
      r,
      Q.of(1, 5),
      Q.of(1, 5),
    ),
    zoomTransitionEffectType: (l, r) => SetZoomTransition(
      l,
      r,
      Q.of(1, 5),
      Q.of(1, 5),
    ),
  };

  test('T1: all 9 video transitions pass when valid, and report profile / notAdjacent / handleShort on raw JSON', () {
    for (final entry in videoTransitionBuilders.entries) {
      final kind = entry.key;
      final base = ProjectDocument.fromJson(_baseVideoJson(clipCount: 2));
      final withTr = edit(base, entry.value('clip-0', 'clip-1'));

      // 1. Valid state -> empty conflicts
      expect(
        findTransitionConflicts(withTr),
        isEmpty,
        reason: '$kind valid state should return empty',
      );

      // 2. Rate changed to 2 -> profile conflict
      final rateJson = withTr.toJson();
      rateJson['sequences'][0]['tracks'][0]['items'][0]['timeMap']['rate'] =
          Q.of(2).toJson();
      final rateConflicts = findTransitionConflictsInJson(rateJson);
      expect(rateConflicts, hasLength(1), reason: '$kind rate=2');
      expect(rateConflicts.single.kind, kind);
      expect(rateConflicts.single.removable, isTrue);
      expect(
        rateConflicts.single.reasons,
        contains(TransitionConflictReason.profile),
      );

      // 3. Cut shifted (would throw TRANSITION_NOT_ADJACENT in fromJson) -> notAdjacent
      final adjJson = withTr.toJson();
      adjJson['sequences'][0]['tracks'][0]['items'][0]['timelineRange']
          ['duration'] = Q.of(1, 2).toJson();
      adjJson['sequences'][0]['tracks'][0]['items'][1]['timelineRange']
          ['start'] = Q.of(1, 2).toJson();
      final adjConflicts = findTransitionConflictsInJson(adjJson);
      expect(adjConflicts, hasLength(1), reason: '$kind shifted cut');
      expect(
        adjConflicts.single.reasons,
        contains(TransitionConflictReason.notAdjacent),
      );

      // 4. Tail handle short (sourceRange.start = 9s on 10s stream -> 0 tail handle) -> handleShort
      final handleJson = withTr.toJson();
      handleJson['sequences'][0]['tracks'][0]['items'][0]['sourceRange']
          ['start'] = Q.of(9).toJson();
      final handleConflicts = findTransitionConflictsInJson(handleJson);
      expect(handleConflicts, hasLength(1), reason: '$kind short handle');
      expect(
        handleConflicts.single.reasons,
        contains(TransitionConflictReason.handleShort),
      );
    }
  });

  test('T1: legal 1x audioEqualPower is no longer a profile conflict; 2x audioEqualPower stays a non-removable profile conflict; removeTransitionsById still refuses it', () {
    final json = _audioEqualPowerJson();
    // Legal 1x audioEqualPower is admitted, so it is not a conflict.
    expect(findTransitionConflictsInJson(json), isEmpty);

    // 2x audio legs remain unsupported: non-removable profile conflict.
    final fast = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
    final a1 = (fast['sequences'][0]['tracks'] as List)
        .cast<Map>()
        .singleWhere((t) => t['id'] == 'A1');
    for (final c in a1['items'] as List) {
      (c as Map)['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      (c['sourceRange'] as Map)['duration'] = Q.of(2).toJson();
    }
    final conflicts = findTransitionConflictsInJson(fast);
    expect(conflicts, hasLength(1));
    expect(conflicts.single.kind, 'audioEqualPower');
    expect(conflicts.single.transitionId, 'axf-1');
    expect(conflicts.single.removable, isFalse);
    expect(
      conflicts.single.reasons,
      contains(TransitionConflictReason.profile),
    );

    final doc = ProjectDocument.fromJson(json);
    expect(
      () => removeTransitionsById(
        doc,
        {'axf-1'},
        nextVersion: (_) => '${serial++}',
        newId: () => 'rm-${serial++}',
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'TRANSITION_PROFILE_UNSUPPORTED',
        ),
      ),
    );
  });

  test('T1: multi-transition raw JSON collects all conflict ids at once & removeTransitionsById sequentially cleans requiredFeatures', () {
    var doc = ProjectDocument.fromJson(_baseVideoJson(clipCount: 3));
    doc = edit(doc, SetDissolve('clip-0', 'clip-1', Q.of(1, 5), Q.of(1, 5)));
    doc = edit(
      doc,
      SetPushTransition(
        'clip-1',
        'clip-2',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'left',
      ),
    );

    // Corrupt clip-1 rate -> breaks BOTH dissolve (clip-0->clip-1) and push (clip-1->clip-2)
    final raw = doc.toJson();
    raw['sequences'][0]['tracks'][0]['items'][1]['timeMap']['rate'] =
        Q.of(2).toJson();
    final conflicts = findTransitionConflictsInJson(raw);
    expect(conflicts, hasLength(2));
    final ids = {for (final c in conflicts) c.transitionId};
    expect(ids, hasLength(2));
    expect(conflicts.every((c) => c.removable), isTrue);

    // Sequentially remove both transitions on the valid doc
    final versions = <String, int>{};
    final removed = removeTransitionsById(
      doc,
      ids,
      nextVersion: (id) {
        final next = (versions[id] ?? 10) + 1;
        versions[id] = next;
        return '$next';
      },
      newId: () => 'rm-${serial++}',
    );
    expect(removed.toJson()['transitions'], isEmpty);
    expect(
      (removed.toJson()['effects'] as List).where(
        (e) => allEffectTransitionTypes.contains((e as Map)['type']),
      ),
      isEmpty,
    );
    expect(removed.toJson()['requiredFeatures'], isEmpty);
    expect(() => requireLocalEditingWritable(removed), returnsNormally);
  });

  test('T1: removeTransitionsById throws FIELD_LOCKED on locked track and NOT_FOUND on missing id', () {
    var doc = ProjectDocument.fromJson(_baseVideoJson(clipCount: 2));
    doc = edit(doc, SetDissolve('clip-0', 'clip-1', Q.of(1, 5), Q.of(1, 5)));
    final trId = (doc.toJson()['transitions'] as List).first['id'] as String;

    // Lock track V1
    final lockedJson = doc.toJson();
    lockedJson['sequences'][0]['tracks'][0]['locked'] = true;
    final lockedDoc = ProjectDocument.fromJson(lockedJson);
    expect(
      () => removeTransitionsById(
        lockedDoc,
        {trId},
        nextVersion: (_) => '${serial++}',
        newId: () => 'rm-${serial++}',
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED'),
      ),
    );

    expect(
      () => removeTransitionsById(
        doc,
        {'missing-tr-id'},
        nextVersion: (_) => '${serial++}',
        newId: () => 'rm-${serial++}',
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'NOT_FOUND'),
      ),
    );
  });
}
