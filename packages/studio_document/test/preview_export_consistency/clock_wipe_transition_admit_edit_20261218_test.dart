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
  left['id'] = 'clock-left';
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
  right['id'] = 'clock-right';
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
  third['id'] = 'clock-third';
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
  var serial = 2400;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'cw-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  test('SetClockWipeTransition writes effect + requiredFeature; no-op; Remove clears', () {
    final before = twoClipFixture();
    final after = edit(
      before,
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    expect(clockWipeTransitionEffects(after.toJson()), hasLength(1));
    expect(
      clockWipeTransitionEffects(after.toJson()).single['parameters']['direction'],
      'clockwise',
    );
    expect(
      after.toJson()['requiredFeatures'],
      contains(clockWipeTransitionRequiredFeature),
    );
    expect(after.toJson()['transitions'], isEmpty);
    // Same-value edit is a true no-op.
    final same = edit(
      after,
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'clockwise',
      ),
    );
    expect(identical(same, after), isTrue);
    // Update direction to 'counterClockwise' keeps effect id and bumps version.
    final eid =
        clockWipeTransitionEffects(after.toJson()).single['id'] as String;
    final ccw = edit(
      after,
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'counterClockwise',
      ),
    );
    expect(clockWipeTransitionEffects(ccw.toJson()).single['id'], eid);
    expect(
      clockWipeTransitionEffects(ccw.toJson()).single['parameters']['direction'],
      'counterClockwise',
    );
    // Remove clears effect and requiredFeature.
    final removed = edit(ccw, RemoveClockWipeTransition(eid));
    expect(clockWipeTransitionEffects(removed.toJson()), isEmpty);
    expect(
      removed.toJson()['requiredFeatures'],
      isNot(contains(clockWipeTransitionRequiredFeature)),
    );
  });

  test('illegal direction & extra parameter key refuse UNSUPPORTED_EDIT_TECHNIQUE', () {
    expect(
      () => edit(
        twoClipFixture(),
        SetClockWipeTransition(
          'clock-left',
          'clock-right',
          Q.of(1, 5),
          Q.of(1, 5),
          direction: 'diagonal',
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    final d = edit(
      twoClipFixture(),
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    ).toJson();
    clockWipeTransitionEffects(d).single['parameters']['startAngle'] = 90;
    expect(
      () => requireClockWipeTransitionProfile(d),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('locked track refuses FIELD_LOCKED on Set and Remove', () {
    final base = twoClipFixture();
    final d = base.toJson();
    (d['sequences'][0]['tracks'][0] as Map)['locked'] = true;
    final locked = ProjectDocument.fromJson(d);
    expect(
      () => edit(
        locked,
        SetClockWipeTransition(
          'clock-left',
          'clock-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('FIELD_LOCKED'),
    );

    final withCw = edit(
      base,
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    final eid =
        clockWipeTransitionEffects(withCw.toJson()).single['id'] as String;
    final d2 = withCw.toJson();
    (d2['sequences'][0]['tracks'][0] as Map)['locked'] = true;
    expect(
      () => edit(ProjectDocument.fromJson(d2), RemoveClockWipeTransition(eid)),
      throwsCode('FIELD_LOCKED'),
    );
  });

  test('8-way bidirectional mutual exclusion: dissolve/lumaWipe/push/slide/wipe/dipToColor/irisWipe/speedCurve', () {
    // 1) dissolve <-> clockWipe
    final withDissolve = edit(
      twoClipFixture(),
      SetDissolve('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withDissolve,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 2) lumaWipe <-> clockWipe
    final withLuma = edit(
      twoClipFixture(),
      SetLumaWipe(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
        softness: 0.1,
      ),
    );
    expect(
      () => edit(
        withLuma,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 3) push <-> clockWipe
    final withPush = edit(
      twoClipFixture(),
      SetPushTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withPush,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 4) slide <-> clockWipe
    final withSlide = edit(
      twoClipFixture(),
      SetSlideTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withSlide,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 5) wipe <-> clockWipe
    final withWipe = edit(
      twoClipFixture(),
      SetWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withWipe,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 6) dipToColor <-> clockWipe
    final withDip = edit(
      twoClipFixture(),
      SetDipToColorTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withDip,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 7) irisWipe <-> clockWipe
    final withIris = edit(
      twoClipFixture(),
      SetIrisWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withIris,
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 8) Reverse direction: clockWipe first, then each other transition + speedCurve
    final withCw = edit(
      twoClipFixture(),
      SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(withCw, SetDissolve('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withCw,
        SetLumaWipe('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5), softness: 0.1),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withCw, SetPushTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withCw, SetSlideTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withCw, SetWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withCw, SetDipToColorTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withCw, SetIrisWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withCw,
        SetSpeedCurve('clock-left', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1), Q.of(2)),
        ]),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('same-track overlapping windows refuse UNSUPPORTED_EDIT_TECHNIQUE (including cross-type)', () {
    final withFirst = edit(
      threeClipFixture(),
      SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(3, 5)),
    );
    // Cut 1 ends at 1.6s; cut 2 starts at 1.4s -> overlap!
    expect(
      () => edit(
        withFirst,
        SetClockWipeTransition('clock-right', 'clock-third', Q.of(3, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    // Cross-type overlap with irisWipe on adjacent cut:
    expect(
      () => edit(
        withFirst,
        SetIrisWipeTransition('clock-right', 'clock-third', Q.of(3, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    // Non-overlapping adjacent cut succeeds!
    final withBoth = edit(
      withFirst,
      SetIrisWipeTransition('clock-right', 'clock-third', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(clockWipeTransitionEffects(withBoth.toJson()), hasLength(1));
    expect(irisWipeTransitionEffects(withBoth.toJson()), hasLength(1));
  });

  test('CLIP_NOT_FOUND, REF_NOT_FOUND, HANDLE_UNAVAILABLE, non-adjacent, non-frame-aligned, and rate!=1 refuse', () {
    expect(
      () => edit(
        twoClipFixture(),
        SetClockWipeTransition('missing-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('CLIP_NOT_FOUND'),
    );
    final dMissing = edit(
      twoClipFixture(),
      SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
    ).toJson();
    clockWipeTransitionEffects(dMissing).single['parameters']['rightClipId'] = 'ghost';
    expect(
      () => requireClockWipeTransitionProfile(dMissing),
      throwsCode('REF_NOT_FOUND'),
    );

    // Handle unavailable: right clip starts at sourceRange.start = 0 -> no before handle
    final dNoHandle = twoClipFixture().toJson();
    dNoHandle['sequences'][0]['tracks'][0]['items'][1]['sourceRange']['start'] =
        Q.of(0).toJson();
    expect(
      () => edit(
        ProjectDocument.fromJson(dNoHandle),
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('HANDLE_UNAVAILABLE'),
    );

    // Non-adjacent clips refuse UNSUPPORTED_EDIT_TECHNIQUE
    expect(
      () => edit(
        threeClipFixture(),
        SetClockWipeTransition('clock-left', 'clock-third', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // Non-frame-aligned before duration (fixture is 30fps, 1/17s is not aligned)
    expect(
      () => edit(
        twoClipFixture(),
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 17), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // Rate != 1 refuses UNSUPPORTED_EDIT_TECHNIQUE
    final dSpeed = twoClipFixture().toJson();
    dSpeed['sequences'][0]['tracks'][0]['items'][0]['timeMap']['rate'] =
        Q.of(2).toJson();
    dSpeed['sequences'][0]['tracks'][0]['items'][0]['sourceRange']['duration'] =
        Q.of(2).toJson();
    expect(
      () => edit(
        ProjectDocument.fromJson(dSpeed),
        SetClockWipeTransition('clock-left', 'clock-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('transitions[].kind = clockWipe / radialWipe / clock still refuses S2_TRANSITION_KIND_UNSUPPORTED', () {
    for (final kind in ['clockWipe', 'radialWipe', 'clock']) {
      final d = twoClipFixture().toJson();
      d['transitions'] = [
        {
          'id': 'tr-bad',
          'leftClipId': 'clock-left',
          'rightClipId': 'clock-right',
          'kind': kind,
          'duration': Q.of(2, 5).toJson(),
        },
      ];
      expect(
        () => admitS2ProgramEffectsFromProjectJson(d),
        throwsCode('S2_TRANSITION_KIND_UNSUPPORTED'),
        reason: 'Expected S2_TRANSITION_KIND_UNSUPPORTED for kind=$kind',
      );
    }
  });

  test('S2 surface, DefinitionFingerprinter, projectJsonWithSingleVideoTrack, and TimelineVideoGraph integrate clockWipe', () {
    final baseDoc = twoClipFixture();
    final cwDoc = edit(
      baseDoc,
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'clockwise',
      ),
    );
    final ccwDoc = edit(
      cwDoc,
      SetClockWipeTransition(
        'clock-left',
        'clock-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'counterClockwise',
      ),
    );
    expect(() => admitS2ProgramEffectsFromProjectJson(cwDoc.toJson()), returnsNormally);
    expect(() => admitS2ProgramEffectsFromProjectJson(ccwDoc.toJson()), returnsNormally);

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
    final fpCw = fpOf(cwDoc);
    final fpCcw = fpOf(ccwDoc);
    expect(fpCw, isNot(fpBase));
    expect(fpCcw, isNot(fpCw));

    // Single-track copy keeps matching track's clockWipe and drops non-matching.
    final seqTrack =
        cwDoc.toJson()['sequences'][0]['tracks'][0] as Map<String, dynamic>;
    final keptCopy = projectJsonWithSingleVideoTrack(
      projectJson: cwDoc.toJson(),
      videoTrack: seqTrack,
    );
    expect(clockWipeTransitionEffects(keptCopy), hasLength(1));
    expect(
      keptCopy['requiredFeatures'],
      contains(clockWipeTransitionRequiredFeature),
    );
    final otherTrack = {
      'id': 'other-video-track',
      'sequenceId': cwDoc.toJson()['sequences'][0]['id'],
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
      projectJson: cwDoc.toJson(),
      videoTrack: otherTrack,
    );
    expect(clockWipeTransitionEffects(droppedCopy), isEmpty);
    expect(
      droppedCopy['requiredFeatures'],
      isNot(contains(clockWipeTransitionRequiredFeature)),
    );

    // TimelineVideoGraph sample & compileDissolves.
    final graph = TimelineVideoGraph(ccwDoc);
    final mid = graph.sample(Q.of(1));
    expect(mid.secondary, isNotNull);
    expect(mid.clockWipe, isNotNull);
    expect(mid.clockWipe!.direction, 'counterClockwise');
    expect(mid.clockWipe!.progress, Q.of(1, 2));
    expect(mid.irisWipe, isNull);
    expect(mid.dipToColor, isNull);
    expect(mid.wipe, isNull);

    final recipe = graph.compileDissolves({
      'clock-left': {'path': '/tmp/left.mp4', 'streamIndex': 0},
      'clock-right': {'path': '/tmp/right.mp4', 'streamIndex': 0},
    });
    final cwSegs = recipe.where((s) => s.containsKey('clockWipe')).toList();
    expect(cwSegs, hasLength(2));
    for (final seg in cwSegs) {
      expect(seg['clockWipe']['direction'], 'counterClockwise');
      expect((seg['clockWipe']['progress'] as List).length, seg['frameCount']);
      expect(seg.containsKey('mixFramesQ16'), isFalse);
      expect(seg.containsKey('irisWipe'), isFalse);
      expect(seg.containsKey('dipToColor'), isFalse);
      expect(seg.containsKey('wipe'), isFalse);
      expect(seg.containsKey('push'), isFalse);
      expect(seg.containsKey('slide'), isFalse);
      expect(seg.containsKey('lumaWipe'), isFalse);
    }
  });
}
