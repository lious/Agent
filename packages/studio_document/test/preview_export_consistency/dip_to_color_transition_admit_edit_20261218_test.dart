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
  left['id'] = 'dip-left';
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
  right['id'] = 'dip-right';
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
  third['id'] = 'dip-third';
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
  var serial = 1200;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'dc-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  test('SetDipToColorTransition writes effect + requiredFeature; Remove clears', () {
    final before = twoClipFixture();
    final after = edit(
      before,
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: const [32, 128, 224],
      ),
    );
    expect(dipToColorTransitionEffects(after.toJson()), hasLength(1));
    expect(
      dipToColorTransitionEffects(after.toJson()).single['parameters']['colorRgb'],
      [32, 128, 224],
    );
    expect(
      after.toJson()['requiredFeatures'],
      contains(dipToColorTransitionRequiredFeature),
    );
    expect(after.toJson()['transitions'], isEmpty);
    // Same-value edit is a true no-op.
    final same = edit(
      after,
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: const [32, 128, 224],
      ),
    );
    expect(identical(same, after), isTrue);
    final eid =
        dipToColorTransitionEffects(after.toJson()).single['id'] as String;
    final cleared = edit(after, RemoveDipToColorTransition(eid));
    expect(dipToColorTransitionEffects(cleared.toJson()), isEmpty);
    expect(
      cleared.toJson()['requiredFeatures'],
      isNot(contains(dipToColorTransitionRequiredFeature)),
    );
  });

  test('illegal colorRgb refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = twoClipFixture();
    expect(
      () => edit(
        p,
        SetDipToColorTransition(
          'dip-left',
          'dip-right',
          Q.of(1, 5),
          Q.of(1, 5),
          colorRgb: const [0, 256, 0],
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition(
          'dip-left',
          'dip-right',
          Q.of(1, 5),
          Q.of(1, 5),
          colorRgb: const [0, 0],
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('extra parameter key refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = edit(
      twoClipFixture(),
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
    );
    final json = p.toJson();
    final e = (json['effects'] as List).single as Map;
    (e['parameters'] as Map)['holdFrames'] = 2;
    expect(
      () => requireDipToColorTransitionProfile(json),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('locked track refuses SetDipToColorTransition', () {
    final d = twoClipFixture().toJson();
    (d['sequences'][0]['tracks'][0] as Map)['locked'] = true;
    final locked = ProjectDocument.fromJson(d);
    expect(
      () => edit(
        locked,
        SetDipToColorTransition(
          'dip-left',
          'dip-right',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsA(isA<StudioException>()),
    );
  });

  test('non-adjacent clips refuse UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = threeClipFixture();
    expect(
      () => edit(
        p,
        SetDipToColorTransition(
          'dip-left',
          'dip-third',
          Q.of(1, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('overlapping dipToColor windows on same track refuse', () {
    var p = edit(
      threeClipFixture(),
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(3, 5),
      ),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition(
          'dip-right',
          'dip-third',
          Q.of(3, 5),
          Q.of(1, 5),
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('dipToColor + dissolve on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetDissolve('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetDissolve('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('dipToColor + lumaWipe on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetLumaWipe('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5), softness: 0.1),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetLumaWipe('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5), softness: 0.1),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('dipToColor + push on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetPushTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetPushTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('dipToColor + slide on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetSlideTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetSlideTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('dipToColor + wipe on same pair refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetWipeTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetWipeTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('dipToColor + speedCurve on either clip refuses (bidirectional)', () {
    var p = edit(
      twoClipFixture(),
      SetSpeedCurve('dip-left', [
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(1), Q.of(1)),
      ]),
    );
    expect(
      () => edit(
        p,
        SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    var p2 = edit(
      twoClipFixture(),
      SetDipToColorTransition('dip-left', 'dip-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        p2,
        SetSpeedCurve('dip-left', [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('transitions.kind=dipToColor -> S2_TRANSITION_KIND_UNSUPPORTED', () {
    for (final kind in ['dipToColor', 'dip_to_color']) {
      expect(
        () => admitS2ProgramEffectsFromProjectJson({
          'effects': const [],
          'transitions': [
            {'kind': kind},
          ],
        }),
        throwsCode('S2_TRANSITION_KIND_UNSUPPORTED'),
      );
    }
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': [
          {'type': dipToColorTransitionEffectType},
        ],
        'transitions': const [],
      }),
      returnsNormally,
    );
  });

  test('DefinitionFingerprinter changes when colorRgb changes', () {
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

    final pBlack = edit(
      twoClipFixture(),
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: dipToColorBlackRgb,
      ),
    );
    final pWhite = edit(
      twoClipFixture(),
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: dipToColorWhiteRgb,
      ),
    );
    expect(fpOf(pBlack), isNot(fpOf(pWhite)));
  });

  test('sample exposes DipToColorTransitionSample; compile recipe has dipToColor only', () {
    final p = edit(
      twoClipFixture(),
      SetDipToColorTransition(
        'dip-left',
        'dip-right',
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: const [32, 128, 224],
      ),
    );
    final graph = TimelineVideoGraph(p);
    final mid = graph.sample(Q.of(1));
    expect(mid.dipToColor?.colorRgb, [32, 128, 224]);
    expect(mid.dipToColor!.progress, Q.of(1, 2));
    expect(mid.wipe, isNull);
    expect(mid.push, isNull);
    expect(mid.slide, isNull);
    expect(mid.lumaWipe, isNull);

    final recipe = graph.compileDissolves({
      'dip-left': {'path': '/tmp/left.mp4', 'streamIndex': 0},
      'dip-right': {'path': '/tmp/right.mp4', 'streamIndex': 0},
    });
    final dipSegs = recipe.where((s) => s.containsKey('dipToColor')).toList();
    expect(dipSegs, hasLength(2));
    for (final seg in dipSegs) {
      expect(seg['dipToColor']['colorRgb'], [32, 128, 224]);
      expect(seg.containsKey('mixFramesQ16'), isFalse);
      expect(seg.containsKey('wipe'), isFalse);
      expect(seg.containsKey('push'), isFalse);
      expect(seg.containsKey('slide'), isFalse);
      expect(seg.containsKey('lumaWipe'), isFalse);
    }
  });
}
