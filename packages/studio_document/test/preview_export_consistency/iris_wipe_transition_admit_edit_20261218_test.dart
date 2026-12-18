import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

/// Two adjacent video clips on one track (cut at t=1s).
ProjectDocument twoClipFixture() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final s = d['sequences'][0] as Map;
  final t = s['tracks'][0] as Map;
  final left = Map<String, dynamic>.from(t['items'][0] as Map);
  left['id'] = 'iris-left';
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['timeMap'] = {'kind': 'linear', 'rate': Q.of(1).toJson()};
  final right = Map<String, dynamic>.from(left);
  right['id'] = 'iris-right';
  right['timelineRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  right['sourceRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  return ProjectDocument.fromJson(d);
}

/// Three adjacent video clips on one track (cuts at t=1s and t=2s).
ProjectDocument threeClipFixture() {
  final d = twoClipFixture().toJson();
  final s = d['sequences'][0] as Map;
  final t = s['tracks'][0] as Map;
  final items = t['items'] as List;
  final third = Map<String, dynamic>.from(items[1] as Map);
  third['id'] = 'iris-third';
  third['timelineRange'] = {
    'start': Q.of(2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  third['sourceRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  items.add(third);
  s['duration'] = Q.of(3).toJson();
  return ProjectDocument.fromJson(d);
}

void main() {
  var serial = 2200;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'iw-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  test('SetIrisWipeTransition writes effect + requiredFeature; no-op; Remove clears', () {
    final before = twoClipFixture();
    final after = edit(
      before,
      SetIrisWipeTransition(
        'iris-left',
        'iris-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    expect(irisWipeTransitionEffects(after.toJson()), hasLength(1));
    expect(
      irisWipeTransitionEffects(after.toJson()).single['parameters']['mode'],
      'open',
    );
    expect(
      after.toJson()['requiredFeatures'],
      contains(irisWipeTransitionRequiredFeature),
    );
    expect(after.toJson()['transitions'], isEmpty);
    // Same-value edit is a true no-op.
    final same = edit(
      after,
      SetIrisWipeTransition(
        'iris-left',
        'iris-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'open',
      ),
    );
    expect(identical(same, after), isTrue);
    // Update mode to 'close' keeps effect id and bumps version.
    final eid = irisWipeTransitionEffects(after.toJson()).single['id'] as String;
    final closed = edit(
      after,
      SetIrisWipeTransition(
        'iris-left',
        'iris-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'close',
      ),
    );
    expect(irisWipeTransitionEffects(closed.toJson()).single['id'], eid);
    expect(
      irisWipeTransitionEffects(closed.toJson()).single['parameters']['mode'],
      'close',
    );
    // Round-trip snapshot.
    final roundTripped = ProjectDocument.fromJson(closed.toJson());
    expect(
      irisWipeTransitionEffects(roundTripped.toJson()).single['parameters']['mode'],
      'close',
    );
    // Remove clears effect and requiredFeature.
    final cleared = edit(closed, RemoveIrisWipeTransition(eid));
    expect(irisWipeTransitionEffects(cleared.toJson()), isEmpty);
    expect(
      cleared.toJson()['requiredFeatures'],
      isNot(contains(irisWipeTransitionRequiredFeature)),
    );
  });

  test('illegal mode refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = twoClipFixture();
    expect(
      () => edit(
        p,
        SetIrisWipeTransition(
          'iris-left',
          'iris-right',
          Q.of(1, 5),
          Q.of(1, 5),
          mode: 'expand',
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('extra parameter key refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = edit(
      twoClipFixture(),
      SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    final json = p.toJson();
    final e = (json['effects'] as List).single as Map;
    (e['parameters'] as Map)['feather'] = 4;
    expect(
      () => requireIrisWipeTransitionProfile(json),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('locked track refuses FIELD_LOCKED on set and remove', () {
    final p = edit(
      twoClipFixture(),
      SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    final eid = irisWipeTransitionEffects(p.toJson()).single['id'] as String;
    final lockedJson = p.toJson();
    (lockedJson['sequences'][0]['tracks'][0] as Map)['locked'] = true;
    final locked = ProjectDocument.fromJson(lockedJson);
    expect(
      () => edit(
        locked,
        SetIrisWipeTransition(
          'iris-left',
          'iris-right',
          Q.of(1, 5),
          Q.of(1, 5),
          mode: 'close',
        ),
      ),
      throwsCode('FIELD_LOCKED'),
    );
    expect(
      () => edit(locked, RemoveIrisWipeTransition(eid)),
      throwsCode('FIELD_LOCKED'),
    );
  });

  test('missing clip or insufficient handle refuses CLIP_NOT_FOUND / HANDLE_UNAVAILABLE', () {
    final p = twoClipFixture();
    expect(
      () => edit(
        p,
        SetIrisWipeTransition('missing', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('CLIP_NOT_FOUND'),
    );
    expect(
      () => edit(
        p,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(5), Q.of(5)),
      ),
      throwsCode('HANDLE_UNAVAILABLE'),
    );
  });

  test('non-adjacent clips, non-frame-aligned window, and rate!=1 refuse', () {
    // Non-adjacent clips (iris-left [0,1] and iris-third [2,3]).
    final nonAdj = threeClipFixture();
    expect(
      () => edit(
        nonAdj,
        SetIrisWipeTransition('iris-left', 'iris-third', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // Non-frame-aligned before.
    expect(
      () => edit(
        twoClipFixture(),
        SetIrisWipeTransition(
          'iris-left',
          'iris-right',
          Q.of(1, 1000),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // rate != 1.
    final rateJson = twoClipFixture().toJson();
    final rateClip = rateJson['sequences'][0]['tracks'][0]['items'][0] as Map;
    rateClip['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
    rateClip['sourceRange'] = {
      'start': Q.of(0).toJson(),
      'duration': Q.of(2).toJson(),
    };
    final rateDoc = ProjectDocument.fromJson(rateJson);
    expect(
      () => edit(
        rateDoc,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('7-way bidirectional mutual exclusion on same cut refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    // 1) dissolve <-> irisWipe
    final withDissolve = edit(
      twoClipFixture(),
      SetDissolve('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withDissolve,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 2) lumaWipe <-> irisWipe
    final withLuma = edit(
      twoClipFixture(),
      SetLumaWipe(
        'iris-left',
        'iris-right',
        Q.of(1, 5),
        Q.of(1, 5),
        softness: 0.1,
      ),
    );
    expect(
      () => edit(
        withLuma,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    final withIris = edit(
      twoClipFixture(),
      SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withIris,
        SetLumaWipe(
          'iris-left',
          'iris-right',
          Q.of(1, 5),
          Q.of(1, 5),
          softness: 0.1,
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 3) push <-> irisWipe
    final withPush = edit(
      twoClipFixture(),
      SetPushTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withPush,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withIris,
        SetPushTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 4) slide <-> irisWipe
    final withSlide = edit(
      twoClipFixture(),
      SetSlideTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withSlide,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withIris,
        SetSlideTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 5) wipe <-> irisWipe
    final withWipe = edit(
      twoClipFixture(),
      SetWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withWipe,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withIris,
        SetWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 6) dipToColor <-> irisWipe
    final withDip = edit(
      twoClipFixture(),
      SetDipToColorTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withDip,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withIris,
        SetDipToColorTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 7) speedCurve <-> irisWipe
    expect(
      () => edit(
        withIris,
        SetSpeedCurve('iris-left', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    final withCurve = edit(
      twoClipFixture(),
      SetSpeedCurve('iris-left', [
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(1), Q.of(1)),
      ]),
    );
    expect(
      () => edit(
        withCurve,
        SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('overlapping transition windows on the same track refuse UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = edit(
      threeClipFixture(),
      SetIrisWipeTransition('iris-left', 'iris-right', Q.of(1, 5), Q.of(3, 5)),
    );
    // Second irisWipe overlaps [0.8, 1.6] with [1.4, 2.2].
    expect(
      () => edit(
        p,
        SetIrisWipeTransition(
          'iris-right',
          'iris-third',
          Q.of(3, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    // Cross-type overlap: wipe overlapping irisWipe on same track.
    expect(
      () => edit(
        p,
        SetWipeTransition('iris-right', 'iris-third', Q.of(3, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('transitions[].kind = irisWipe or circleWipe still refuses S2_TRANSITION_KIND_UNSUPPORTED', () {
    for (final kind in ['irisWipe', 'circleWipe']) {
      final d = twoClipFixture().toJson();
      (d['transitions'] as List).add({
        'id': 'tr-bad',
        'version': '1',
        'kind': kind,
        'leftClipId': 'iris-left',
        'rightClipId': 'iris-right',
        'duration': Q.of(2, 5).toJson(),
      });
      expect(
        () => admitS2ProgramEffectsFromProjectJson(d),
        throwsCode('S2_TRANSITION_KIND_UNSUPPORTED'),
      );
    }
  });

  test('DefinitionFingerprinter, projectJsonWithSingleVideoTrack, and TimelineVideoGraph integrate irisWipe', () {
    final baseDoc = twoClipFixture();
    final openDoc = edit(
      baseDoc,
      SetIrisWipeTransition(
        'iris-left',
        'iris-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'open',
      ),
    );
    final closeDoc = edit(
      openDoc,
      SetIrisWipeTransition(
        'iris-left',
        'iris-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'close',
      ),
    );
    String fpOf(ProjectDocument p) {
      final d = p.toJson();
      final s = d['sequences'][0] as Map;
      final bytes = <String, Uint8List>{
        for (final b in d['blobs'] as List) b['hash'] as String: Uint8List(0),
      };
      return DefinitionFingerprinter(
        p,
        bytes,
      ).source('sequence', s['id'] as String, s['version'] as String);
    }

    final fpBase = fpOf(baseDoc);
    final fpOpen = fpOf(openDoc);
    final fpClose = fpOf(closeDoc);
    expect(fpOpen, isNot(fpBase));
    expect(fpClose, isNot(fpOpen));

    // Single-track copy keeps matching track's irisWipe and drops non-matching.
    final seqTrack =
        openDoc.toJson()['sequences'][0]['tracks'][0] as Map<String, dynamic>;
    final keptCopy = projectJsonWithSingleVideoTrack(
      projectJson: openDoc.toJson(),
      videoTrack: seqTrack,
    );
    expect(irisWipeTransitionEffects(keptCopy), hasLength(1));
    expect(
      keptCopy['requiredFeatures'],
      contains(irisWipeTransitionRequiredFeature),
    );
    final otherTrack = {
      'id': 'other-video-track',
      'sequenceId': openDoc.toJson()['sequences'][0]['id'],
      'name': 'V2',
      'kind': 'video',
      'order': 99,
      'locked': false,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': false,
      'busId': null,
      'items': <dynamic>[],
    };
    final droppedCopy = projectJsonWithSingleVideoTrack(
      projectJson: openDoc.toJson(),
      videoTrack: otherTrack,
    );
    expect(irisWipeTransitionEffects(droppedCopy), isEmpty);
    expect(
      droppedCopy['requiredFeatures'],
      isNot(contains(irisWipeTransitionRequiredFeature)),
    );

    // TimelineVideoGraph sample & compileDissolves.
    final graph = TimelineVideoGraph(closeDoc);
    final mid = graph.sample(Q.of(1));
    expect(mid.secondary, isNotNull);
    expect(mid.irisWipe, isNotNull);
    expect(mid.irisWipe!.mode, 'close');
    expect(mid.irisWipe!.progress, Q.of(1, 2));
    expect(mid.wipe, isNull);
    expect(mid.dipToColor, isNull);

    final recipe = graph.compileDissolves({
      'iris-left': {'path': '/tmp/left.mp4', 'streamIndex': 0},
      'iris-right': {'path': '/tmp/right.mp4', 'streamIndex': 0},
    });
    final irisSegs = recipe.where((s) => s.containsKey('irisWipe')).toList();
    expect(irisSegs, hasLength(2));
    for (final seg in irisSegs) {
      expect(seg['irisWipe']['mode'], 'close');
      expect((seg['irisWipe']['progress'] as List).length, seg['frameCount']);
      expect(seg.containsKey('mixFramesQ16'), isFalse);
      expect(seg.containsKey('wipe'), isFalse);
      expect(seg.containsKey('dipToColor'), isFalse);
      expect(seg.containsKey('push'), isFalse);
      expect(seg.containsKey('slide'), isFalse);
      expect(seg.containsKey('lumaWipe'), isFalse);
    }
  });
}
