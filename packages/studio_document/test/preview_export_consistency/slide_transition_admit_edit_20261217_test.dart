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
  left['id'] = 'slide-left';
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
  right['id'] = 'slide-right';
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
  var serial = 700;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
        p,
        op,
        newId: () => 'sl-${serial++}',
        nextVersion: (_) => '${serial++}',
      );

  test('SetSlideTransition writes effect + requiredFeature; Remove clears', () {
    final before = twoClipFixture();
    final after = edit(
      before,
      SetSlideTransition(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'left',
      ),
    );
    expect(slideTransitionEffects(after.toJson()), hasLength(1));
    expect(
      after.toJson()['requiredFeatures'],
      contains(slideTransitionRequiredFeature),
    );
    expect(after.toJson()['transitions'], isEmpty);
    final eid = slideTransitionEffects(after.toJson()).single['id'] as String;
    final cleared = edit(after, RemoveSlideTransition(eid));
    expect(slideTransitionEffects(cleared.toJson()), isEmpty);
    expect(
      cleared.toJson()['requiredFeatures'],
      isNot(contains(slideTransitionRequiredFeature)),
    );
  });

  test('illegal direction refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = twoClipFixture();
    expect(
      () => edit(
        p,
        SetSlideTransition(
          'slide-left',
          'slide-right',
          Q.of(1, 5),
          Q.of(1, 5),
          direction: 'diagonal',
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('slide + push on same pair refuses', () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetPushTransition(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    expect(
      () => edit(
        p,
        SetSlideTransition(
          'slide-left',
          'slide-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('slide + dissolve on same pair refuses', () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetDissolve(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    expect(
      () => edit(
        p,
        SetSlideTransition(
          'slide-left',
          'slide-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('slide + luma wipe on same pair refuses', () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetLumaWipe(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
        softness: 0.1,
      ),
    );
    expect(
      () => edit(
        p,
        SetSlideTransition(
          'slide-left',
          'slide-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('slide + speedCurve on either clip refuses', () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetSpeedCurve('slide-left', [
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(1), Q.of(1)),
      ]),
    );
    expect(
      () => edit(
        p,
        SetSlideTransition(
          'slide-left',
          'slide-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('push after slide on same pair refuses (bidirectional)', () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetSlideTransition(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    expect(
      () => edit(
        p,
        SetPushTransition(
          'slide-left',
          'slide-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('speedCurve after slide on clip refuses (bidirectional)', () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetSlideTransition(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    expect(
      () => edit(
        p,
        SetSpeedCurve('slide-left', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('transitions.kind=slide → S2_TRANSITION_KIND_UNSUPPORTED', () {
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': const [],
        'transitions': [
          {'kind': 'slide'},
        ],
      }),
      throwsCode('S2_TRANSITION_KIND_UNSUPPORTED'),
    );
  });

  test('sample exposes SlideTransitionSample; compile recipe has slide not push',
      () {
    var p = twoClipFixture();
    p = edit(
      p,
      SetSlideTransition(
        'slide-left',
        'slide-right',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'right',
      ),
    );
    final graph = TimelineVideoGraph(p);
    final mid = graph.sample(Q.of(1));
    expect(mid.slide?.direction, 'right');
    expect(mid.push, isNull);
    expect(mid.lumaWipe, isNull);
    expect(mid.slide!.progress, Q.of(1, 2));
  });
}
