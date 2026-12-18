import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import '../dissolve_test.dart' show dissolveFixture;

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

/// PEC G13 §3.1: pure-Dart crop / colorBasic keyframe sampling. Linux only.
void main() {
  var serial = 9000;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'g13-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  Map<String, dynamic> kf(
    String param,
    Q t,
    num value, {
    String interpolation = 'linear',
    Object? easing,
  }) => {
    'id': 'g13-kf-${serial++}',
    'param': param,
    'localTime': t.toJson(),
    'value': value,
    'interpolation': interpolation,
    'easing': easing,
  };

  /// Build a document with crop/colorBasic on dissolve-left (1 s, 30 fps)
  /// and attach keyframes directly (no crop keyframe edit command exists).
  ProjectDocument build({
    Map<String, double>? crop,
    Map<String, double>? color,
    List<Map<String, dynamic>> cropKeys = const [],
    List<Map<String, dynamic>> colorKeys = const [],
    bool cropEnabled = true,
  }) {
    var p = dissolveFixture();
    if (crop != null) p = edit(p, SetClipCrop('dissolve-left', crop));
    if (color != null) p = edit(p, SetClipColorBasic('dissolve-left', color));
    final d = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    for (final e in (d['effects'] as List).cast<Map>()) {
      if (e['type'] == 'crop') {
        e['keyframes'] = cropKeys;
        e['enabled'] = cropEnabled;
      }
      if (e['type'] == 'colorBasic') {
        e['keyframes'] = colorKeys;
      }
    }
    return ProjectDocument.fromJson(d);
  }

  Map leftClip(ProjectDocument p) =>
      (p.toJson()['sequences'][0]['tracks'][0]['items'] as List).first as Map;

  Map effectOf(ProjectDocument p, String type) =>
      (p.toJson()['effects'] as List).singleWhere((e) => e['type'] == type)
          as Map;

  test('§3.1.1 crop left linear 0 -> 0.4 over 1/4..3/4 s: midpoint 0.2, endpoints hold outside', () {
    final p = build(
      crop: {...identityCrop},
      cropKeys: [kf('left', Q.of(6, 30), 0), kf('left', Q.of(24, 30), .4)],
    );
    final d = p.toJson(), e = effectOf(p, 'crop');
    expect(rasterValueAt(e, 'left', Q.of(1, 2)), closeTo(.2, 1e-12));
    expect(rasterValueAt(e, 'left', Q.of(0)), 0);
    expect(rasterValueAt(e, 'left', Q.of(1)), .4);
    final mid = clipRasterEffects(d, leftClip(p), Q.of(1, 2))!;
    expect(mid['crop']!['left'], closeTo(.2, 1e-12));
    // Admission no longer refuses animated crop.
    expect(() => requireLocalEditingWritable(p), returnsNormally);
    expect(admittedClipEffects(d, leftClip(p)).map((x) => x['type']), ['crop']);
  });

  test('§3.1.2 hold keeps left value in [a,b) and takes right value at b', () {
    final p = build(
      crop: {...identityCrop},
      cropKeys: [
        kf('left', Q.of(0), .1, interpolation: 'hold'),
        kf('left', Q.of(1, 2), .3),
      ],
    );
    final e = effectOf(p, 'crop');
    expect(rasterValueAt(e, 'left', Q.of(1, 4)), .1);
    expect(rasterValueAt(e, 'left', Q.of(14, 30)), .1);
    expect(rasterValueAt(e, 'left', Q.of(1, 2)), .3);
    expect(rasterValueAt(e, 'left', Q.of(3, 4)), .3);
  });

  test('§3.1.3 only right animated: other crop params keep static values', () {
    final p = build(
      crop: {...identityCrop, 'top': .1, 'bottom': .9},
      cropKeys: [kf('right', Q.of(0), 1), kf('right', Q.of(1), .6)],
    );
    final r = clipRasterEffects(p.toJson(), leftClip(p), Q.of(1, 2))!;
    expect(r['crop']!['right'], closeTo(.8, 1e-12));
    expect(r['crop']!['top'], .1);
    expect(r['crop']!['bottom'], .9);
    expect(r['crop']!['left'], 0);
  });

  test('§3.1.4 colorBasic exposure -2 -> +2 midpoint 0; saturation hold', () {
    final p = build(
      color: {...identityColorBasic},
      colorKeys: [
        kf('exposureStops', Q.of(0), -2),
        kf('exposureStops', Q.of(1), 2),
        kf('saturation', Q.of(0), 0, interpolation: 'hold'),
        kf('saturation', Q.of(1, 2), 2),
      ],
    );
    final r = clipRasterEffects(p.toJson(), leftClip(p), Q.of(1, 2))!;
    expect(r['colorBasic']!['exposureStops'], closeTo(0, 1e-12));
    expect(r['colorBasic']!['saturation'], 2); // exactly at b -> b's value
    expect(
      clipRasterEffects(
        p.toJson(),
        leftClip(p),
        Q.of(1, 4),
      )!['colorBasic']!['saturation'],
      0,
    );
    final q = clipRasterEffects(p.toJson(), leftClip(p), Q.of(3, 4))!;
    expect(q['colorBasic']!['exposureStops'], closeTo(1, 1e-12));
    expect(q['colorBasic']!['saturation'], 2);
  });

  test('§3.1.5 negative admission cases fail closed', () {
    void refuse(
      List<Map<String, dynamic>> keys,
      String expected, {
      Map<String, double>? crop,
    }) {
      // Fail closed either at document validation (same code) or at admission.
      expect(
        () {
          final p = build(crop: crop ?? {...identityCrop}, cropKeys: keys);
          admittedClipEffects(p.toJson(), leftClip(p));
        },
        code(expected),
        reason: expected,
      );
    }

    // Schema v9 already rejects a keyframe param outside parameters.
    expect(
      () => build(
        crop: {...identityCrop},
        cropKeys: [kf('translateX', Q.of(0), .1)],
      ),
      throwsA(isA<StudioException>()),
    );
    // Schema v9 pins easing to null, so a non-null easing never reaches admission.
    expect(
      () => build(
        crop: {...identityCrop},
        cropKeys: [kf('left', Q.of(0), .1, easing: 'easeIn')],
      ),
      throwsA(isA<StudioException>()),
    );
    // Schema v9 enum-limits interpolation to hold/linear.
    expect(
      () => build(
        crop: {...identityCrop},
        cropKeys: [
          {...kf('left', Q.of(0), .1), 'interpolation': 'bezier'},
        ],
      ),
      throwsA(isA<StudioException>()),
    );
    refuse([kf('left', Q.of(0), 1.5)], 'CROP_RANGE');
    refuse(
      [kf('left', Q.of(0), .9)],
      'CROP_RANGE',
      crop: {...identityCrop, 'right': .8},
    );
    refuse([kf('left', Q.of(-1, 30), .1)], 'KEYFRAME_OUT_OF_RANGE');
    refuse([kf('left', Q.of(31, 30), .1)], 'KEYFRAME_OUT_OF_RANGE');
    refuse([
      kf('left', Q.of(0), .1),
      kf('left', Q.of(0), .2),
    ], 'DUPLICATE_KEYFRAME');
    refuse([kf('left', Q.of(1, 100), .1)], 'KEYFRAME_NOT_ON_FRAME');
    // >256 unique on-grid keyframes cannot fit a 1 s / 30 fps clip, so the
    // limit is checked directly on validatedRasterPoints.
    final lp = build(crop: {...identityCrop});
    expect(
      () => validatedRasterPoints(
        lp.toJson(),
        {
          ...effectOf(lp, 'crop'),
          'keyframes': [
            for (var i = 0; i <= 256; i++) kf('left', Q.of(i, 30), .1),
          ],
        },
        {
          'timelineRange': {'duration': Q.of(10).toJson()},
        },
      ),
      code('RASTER_KEYFRAME_LIMIT'),
    );

    final c = build(
      color: {...identityColorBasic},
      colorKeys: [kf('exposureStops', Q.of(0), 9)],
    );
    expect(
      () => admittedClipEffects(c.toJson(), leftClip(c)),
      code('COLOR_BASIC_RANGE'),
    );
  });

  test(
    '§3.1.6 crossing curves: interpolated left >= right refuses CROP_RANGE',
    () {
      final p = build(
        crop: {...identityCrop},
        cropKeys: [
          kf('left', Q.of(0), 0),
          kf('left', Q.of(1), .8),
          kf('right', Q.of(0), 1),
          kf('right', Q.of(1), .2),
        ],
      );
      final d = p.toJson();
      // Each keyframe alone is valid; admission passes.
      expect(() => admittedClipEffects(d, leftClip(p)), returnsNormally);
      expect(
        clipRasterEffects(d, leftClip(p), Q.of(0)),
        isNull,
      ); // identity at 0
      expect(
        () => clipRasterEffects(d, leftClip(p), Q.of(3, 4)),
        code('CROP_RANGE'),
      );
      expect(
        () => TimelineVideoGraph(p).sample(Q.of(3, 4)),
        code('CROP_RANGE'),
      );
      expect(
        () => TimelineVideoGraph(p).sampleFrame(Q.of(3, 4)),
        code('CROP_RANGE'),
      );
    },
  );

  test('§3.1.7 static crop / colorBasic output unchanged', () {
    final p = build(
      crop: {...identityCrop, 'left': .25},
      color: {...identityColorBasic, 'contrast': 1.5},
    );
    final d = p.toJson();
    final expected = {
      'crop': {'left': .25, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
      'colorBasic': {'exposureStops': 0.0, 'contrast': 1.5, 'saturation': 1.0},
    };
    expect(clipRasterEffects(d, leftClip(p)), expected);
    expect(clipRasterEffects(d, leftClip(p), Q.of(1, 2)), expected);
    expect(TimelineVideoGraph(p).sample(Q.of(1, 2)).rasterEffects, expected);
  });

  test('§3.1.8 disabled animated effect renders as if absent', () {
    final p = build(
      crop: {...identityCrop},
      cropKeys: [kf('left', Q.of(0), .1), kf('left', Q.of(1), .5)],
      cropEnabled: false,
    );
    expect(clipRasterEffects(p.toJson(), leftClip(p), Q.of(1, 2)), isNull);
  });

  test('graph samples animated crop per delivery frame', () {
    final p = build(
      crop: {...identityCrop},
      cropKeys: [kf('left', Q.of(0), 0), kf('left', Q.of(1), .6)],
    );
    final g = TimelineVideoGraph(p);
    expect(g.sample(Q.of(0)).rasterEffects, isNull); // identity at 0
    expect(
      g.sample(Q.of(1, 2)).rasterEffects!['crop']!['left'],
      closeTo(.3, 1e-12),
    );
    expect(
      g.sampleFrame(Q.of(24, 30)).rasterEffects!['crop']!['left'],
      closeTo(.48, 1e-12),
    );
  });

  test('§3.2.3 encoderSegment refuses animated crop/colorBasic', () {
    final p = build(
      crop: {...identityCrop},
      cropKeys: [kf('left', Q.of(0), 0), kf('left', Q.of(1), .6)],
    );
    expect(
      () => TimelineVideoGraph(p).encoderSegment(
        'dissolve-left',
        originalPath: '/a',
        streamIndex: 0,
        frameRate: FrameRate(30, 1),
      ),
      code('RASTER_ANIMATION_NOT_IMPLEMENTED'),
    );
    final s = build(crop: {...identityCrop, 'left': .25});
    expect(
      TimelineVideoGraph(s).encoderSegment(
        'dissolve-left',
        originalPath: '/a',
        streamIndex: 0,
        frameRate: FrameRate(30, 1),
      )['rasterEffects'],
      isNotNull,
    );
  });
}
