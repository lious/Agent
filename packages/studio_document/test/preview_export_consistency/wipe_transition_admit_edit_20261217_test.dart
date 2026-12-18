import 'dart:convert';
import 'dart:io';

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
  left['id'] = 'wipe-left';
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
  right['id'] = 'wipe-right';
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

void main() {
  var serial = 900;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
        p,
        op,
        newId: () => 'wp-${serial++}',
        nextVersion: (_) => '${serial++}',
      );

  test('SetWipeTransition writes effect + requiredFeature; Remove clears', () {
    final before = twoClipFixture();
    final after = edit(
      before,
      SetWipeTransition(
        'wipe-left',
        'wipe-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'left',
      ),
    );
    expect(wipeTransitionEffects(after.toJson()), hasLength(1));
    expect(
      after.toJson()['requiredFeatures'],
      contains(wipeTransitionRequiredFeature),
    );
    expect(after.toJson()['transitions'], isEmpty);
    // Same-value edit is a true no-op.
    final same = edit(
      after,
      SetWipeTransition(
        'wipe-left',
        'wipe-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'left',
      ),
    );
    expect(identical(same, after), isTrue);
    final eid = wipeTransitionEffects(after.toJson()).single['id'] as String;
    final cleared = edit(after, RemoveWipeTransition(eid));
    expect(wipeTransitionEffects(cleared.toJson()), isEmpty);
    expect(
      cleared.toJson()['requiredFeatures'],
      isNot(contains(wipeTransitionRequiredFeature)),
    );
  });

  test('illegal direction refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = twoClipFixture();
    expect(
      () => edit(
        p,
        SetWipeTransition(
          'wipe-left',
          'wipe-right',
          Q.of(1, 5),
          Q.of(1, 5),
          direction: 'diagonal',
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('extra parameter key (feather/softness) refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = edit(
      twoClipFixture(),
      SetWipeTransition(
        'wipe-left',
        'wipe-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'left',
      ),
    );
    final json = p.toJson();
    final e = (json['effects'] as List).single as Map;
    (e['parameters'] as Map)['feather'] = 4;
    expect(
      () => requireWipeTransitionProfile(json),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('wipe + dissolve on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetDissolve('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetDissolve('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('wipe + luma wipe on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetLumaWipe(
        'wipe-left',
        'wipe-right',
        Q.of(1, 5),
        Q.of(1, 5),
        softness: 0.1,
      ),
    );
    expect(
      () => edit(
        p,
        SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetLumaWipe(
          'wipe-left',
          'wipe-right',
          Q.of(1, 5),
          Q.of(1, 5),
          softness: 0.1,
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('wipe + push on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetPushTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetPushTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('wipe + slide on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetSlideTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetSlideTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('wipe + speedCurve on either clip refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetSpeedCurve('wipe-left', [
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(1), Q.of(1)),
      ]),
    );
    expect(
      () => edit(
        p,
        SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetWipeTransition('wipe-left', 'wipe-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetSpeedCurve('wipe-left', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('transitions.kind=wipe -> S2_TRANSITION_KIND_UNSUPPORTED', () {
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': const [],
        'transitions': [
          {'kind': 'wipe'},
        ],
      }),
      throwsCode('S2_TRANSITION_KIND_UNSUPPORTED'),
    );
  });

  test('sample exposes WipeTransitionSample; compile recipe has wipe not push/slide',
      () {
    var p = edit(
      twoClipFixture(),
      SetWipeTransition(
        'wipe-left',
        'wipe-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'up',
      ),
    );
    final graph = TimelineVideoGraph(p);
    final mid = graph.sample(Q.of(1));
    expect(mid.wipe?.direction, 'up');
    expect(mid.push, isNull);
    expect(mid.slide, isNull);
    expect(mid.lumaWipe, isNull);
    expect(mid.wipe!.progress, Q.of(1, 2));

    final recipe = graph.compileDissolves({
      'wipe-left': {'path': '/tmp/left.mp4', 'streamIndex': 0},
      'wipe-right': {'path': '/tmp/right.mp4', 'streamIndex': 0},
    });
    final wipeSegs = recipe
        .where((s) => s.containsKey('wipe'))
        .toList();
    expect(wipeSegs, hasLength(2));
    for (final seg in wipeSegs) {
      expect(seg['wipe']['direction'], 'up');
      expect(seg.containsKey('mixFramesQ16'), isFalse);
      expect(seg.containsKey('push'), isFalse);
      expect(seg.containsKey('slide'), isFalse);
      expect(seg.containsKey('lumaWipe'), isFalse);
    }
  });
}
