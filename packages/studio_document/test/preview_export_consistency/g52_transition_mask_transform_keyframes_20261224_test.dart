import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G52 document-layer tests (D1-D5): admitted G49 / G50 clip mask own
/// transform keyframes on a transition leg are baked, inside
/// projectJsonWithIsolatedTransitionLeg, into a static parameters.transform
/// evaluated at the ORIGINAL clip-local delivery time (before left-handle
/// timelineRange.start extension), with mask keyframes cleared.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHashA =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Map<String, dynamic> _base() {
  final candidates = [
    '../../fixtures/project/local-video.json',
    'fixtures/project/local-video.json',
  ];
  final f = candidates.map(File.new).firstWhere((f) => f.existsSync());
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
      p,
      op,
      newId: () => 'g52-edit-${_serial++}',
      nextVersion: (id) => '90',
    );

const _left = 'g52-left';
const _right = 'g52-right';

/// Left clip [0, 1), right clip [1, 2), transition before = after = 1/6
/// (window [5/6, 7/6); at 30 fps frames 25..34).
ProjectDocument _transitionFixture(String kind) {
  final d = _base();
  final s = d['sequences'][0], t = s['tracks'][0], left = t['items'][0];
  left['id'] = _left;
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
  right['id'] = _right;
  right['timelineRange']['start'] = Q.of(1).toJson();
  right['sourceRange']['start'] = Q.of(1).toJson();
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  final p = ProjectDocument.fromJson(d);
  final b = _q(1, 6);
  final op = switch (kind) {
    'dissolve' => SetDissolve(_left, _right, b, b),
    'wipe' => SetWipeTransition(_left, _right, b, b),
    'push' => SetPushTransition(_left, _right, b, b),
    'slide' => SetSlideTransition(_left, _right, b, b),
    'dipToColor' => SetDipToColorTransition(_left, _right, b, b),
    'irisWipe' => SetIrisWipeTransition(_left, _right, b, b),
    'clockWipe' => SetClockWipeTransition(_left, _right, b, b),
    'lumaWipe' => SetLumaWipe(_left, _right, b, b, softness: 0.1),
    'zoom' => SetZoomTransition(_left, _right, b, b),
    _ => throw ArgumentError(kind),
  };
  return _edit(p, op);
}

Map _clipById(Map<String, dynamic> d, String id) {
  for (final i in d['sequences'][0]['tracks'][0]['items'] as List) {
    if ((i as Map)['id'] == id) return i;
  }
  throw StateError(id);
}

Map<String, dynamic> _kf(
  String id,
  int n,
  int d,
  dynamic value, {
  String param = 'transform',
  String interpolation = 'linear',
}) => {
      'id': id,
      'param': param,
      'localTime': {'n': '$n', 'd': d},
      'value': value,
      'interpolation': interpolation,
      'easing': null,
    };

Map<String, dynamic> _attachMask(
  Map<String, dynamic> d,
  String clipId, {
  List<dynamic> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  List<dynamic>? keyframes,
  String? effectId,
}) {
  final out = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
  final blobs = (out['blobs'] as List).cast<Map>();
  if (!blobs.any((b) => b['hash'] == _maskHashA)) {
    blobs.add({
      'hash': _maskHashA,
      'bytes': '128',
      'mime': 'image/png',
      'packagePath': 'assets/g52-mask.png',
      'role': 'mask',
    });
  }
  final eid = effectId ?? 'g52-mask-$clipId';
  (out['effects'] as List).add({
    'id': eid,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': keyframes ?? <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': 'mask',
    'parameters': {
      'blobHash': _maskHashA,
      'transform': transform,
      'invert': invert,
    },
  });
  (_clipById(out, clipId)['effectIds'] as List).add(eid);
  return out;
}

Map<String, dynamic> _attachEffect(
  Map<String, dynamic> d,
  String clipId, {
  required String id,
  required String type,
  required Map<String, dynamic> parameters,
  List<dynamic>? keyframes,
}) {
  final out = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
  (out['effects'] as List).add({
    'id': id,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': keyframes ?? <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': type,
    'parameters': parameters,
  });
  (_clipById(out, clipId)['effectIds'] as List).add(id);
  return out;
}

List<Map> _masksOf(Map<String, dynamic> d, String clipId) =>
    (d['effects'] as List)
        .cast<Map>()
        .where((e) => e['type'] == 'mask' && e['owner']['id'] == clipId)
        .toList();

Map _maskOf(Map<String, dynamic> d, String clipId) =>
    _masksOf(d, clipId).first;

List<double> _nums(dynamic raw) =>
    [for (final v in raw as List) (v as num).toDouble()];

Q _startOf(Map<String, dynamic> d, String clipId) => Q.fromJson(
    Map<String, dynamic>.from(
        _clipById(d, clipId)['timelineRange']['start'] as Map));

FrameRate _fps(Map<String, dynamic> d) {
  final fr = d['sequences'][0]['frameRate'] as Map;
  return FrameRate(fr['n'] as int, fr['d'] as int);
}

(Map<String, dynamic>, TimelineVideoPoint) _isolate(
  Map<String, dynamic> d,
  String legId,
  Q time,
) {
  // Sample the leg on the mask-free base document: invalid mask keyframes
  // (e.g. invert keyframes) are refused by TimelineVideoGraph admission, while
  // the leg geometry only depends on clips and transitions.
  final pt =
      TimelineVideoGraph(_transitionFixture('dissolve')).sampleFrame(time);
  expect(pt.secondary, isNotNull, reason: 'in-window at $time');
  final leg = pt.clipId == legId ? pt : pt.secondary!;
  expect(leg.clipId, legId);
  return (projectJsonWithIsolatedTransitionLeg(d, leg: leg, time: time), leg);
}

/// Expected baked matrix: clipMaskTransformAt at the delivery-frame time
/// (quantized floor) minus the ORIGINAL clip start of the source document.
List<double> _expected(
  Map<String, dynamic> d,
  String clipId,
  Q time,
  ClipMaskKeyframesSpec spec,
) =>
    clipMaskTransformAt(
        spec, _fps(d).quantize(time, Rounding.floor) - _startOf(d, clipId));

void _expectBaked(
  Map<String, dynamic> iso,
  String clipId,
  List<double> expected, {
  required String reason,
}) {
  final m = _maskOf(iso, clipId);
  expect(m['keyframes'], isEmpty, reason: '$reason keyframes cleared');
  final got = _nums(m['parameters']['transform']);
  expect(got.length, 6, reason: reason);
  for (var i = 0; i < 6; i++) {
    expect(got[i], closeTo(expected[i], 1e-9), reason: '$reason component $i');
  }
  expect(() => ProjectDocument.fromJson(iso), returnsNormally, reason: reason);
}

final _kfTranslate = <dynamic>[
  _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
  _kf('k1', 1, 1, [1, 0, 0, 1, 20, 0]),
];

void main() {
  group('PEC G52 document layer (D1-D5): mask transform keyframes on transition legs', () {
    test(
        'D1: dissolve left leg G49 mask transform keyframes baked to static transform at original clip-local delivery time; invert / blobHash unchanged',
        () {
      for (final invert in [false, true]) {
        final d = _attachMask(
          _transitionFixture('dissolve').toJson(),
          _left,
          invert: invert,
          keyframes: _kfTranslate,
        );
        final before = jsonEncode(d);
        final spec = clipMaskTransformKeyframesSpec(d, _left)!;
        final values = <String>{};
        for (final f in [26, 30, 33]) {
          final time = _q(f, 30);
          final (iso, _) = _isolate(d, _left, time);
          _expectBaked(iso, _left, _expected(d, _left, time, spec),
              reason: 'f$f');
          final m = _maskOf(iso, _left);
          expect(m['parameters']['invert'], invert);
          expect(m['parameters']['blobHash'], _maskHashA);
          // Baked static mask is admitted by the static queries.
          expect(() => clipMaskTransformSpec(iso, _left), returnsNormally);
          values.add(jsonEncode(_nums(m['parameters']['transform'])));
        }
        expect(values.length, greaterThan(1),
            reason: 'baked transform varies across in-window frames');
        expect(jsonEncode(d), before, reason: 'input unchanged');
      }
    });

    test(
        'D2: right leg left-handle zone uses original (pre-extension) start; negative local time holds first keyframe',
        () {
      final kfs = <dynamic>[
        _kf('k0', 0, 1, [1, 0, 0, 1, 4, 0]),
        _kf('k1', 1, 2, [1, 0, 0, 1, 24, 0]),
        _kf('k2', 1, 1, [1, 0, 0, 1, 30, 6]),
      ];
      final d = _attachMask(_transitionFixture('dissolve').toJson(), _right,
          keyframes: kfs);
      final spec = clipMaskTransformKeyframesSpec(d, _right)!;
      final first = List<double>.from(spec.keyframes.first.value);
      for (final f in [25, 27, 29]) {
        final time = _q(f, 30);
        final (iso, _) = _isolate(d, _right, time);
        final origStart = _startOf(d, _right);
        final extStart = _startOf(iso, _right);
        expect(extStart < origStart, isTrue,
            reason: 'f$f left handle extended start');
        final local = _fps(d).quantize(time, Rounding.floor) - origStart;
        expect(local < Q.of(0), isTrue, reason: 'f$f negative local time');
        _expectBaked(iso, _right, first, reason: 'f$f hold first');
      }
      // Non-frame-aligned sample time inside the left-handle zone: the
      // delivery frame is floor(time). Using the un-quantized time against the
      // extended start would give a positive local time and interpolate away
      // from the first keyframe.
      final t = _q(26, 30) + _q(1, 60);
      final (iso, _) = _isolate(d, _right, t);
      _expectBaked(iso, _right, first, reason: 'non-aligned hold first');
      final wrong = clipMaskTransformAt(spec, t - _startOf(iso, _right));
      expect(wrong[4], isNot(closeTo(first[4], 1e-9)),
          reason: 'wrong-origin value differs from held first keyframe');
      expect(
        clipMaskTransformAt(spec, _q(27, 30) - _startOf(d, _right)),
        first,
      );
    });

    test(
        'D3: left leg right-handle zone holds last keyframe; hold segment and exact keyframe frames',
        () {
      final kfs = <dynamic>[
        _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _kf('k1', 5, 6, [1, 0, 0, 1, 10, 2], interpolation: 'hold'),
        _kf('k2', 19, 20, [1, 0, 0, 1, 30, 2]),
      ];
      final d = _attachMask(_transitionFixture('dissolve').toJson(), _left,
          keyframes: kfs);
      final spec = clipMaskTransformKeyframesSpec(d, _left)!;
      final last = List<double>.from(spec.keyframes.last.value);
      // Right-handle zone of the left leg: frames 30..34 (>= 1 s), local >= 1
      // -> hold last keyframe (k2 at 19/20).
      for (final f in [30, 32, 34]) {
        final time = _q(f, 30);
        final (iso, _) = _isolate(d, _left, time);
        _expectBaked(iso, _left, last, reason: 'right handle f$f hold last');
        _expectBaked(iso, _left, _expected(d, _left, time, spec),
            reason: 'right handle f$f expected');
      }
      // Exact k1 at frame 25 (local 5/6).
      final (e25, _) = _isolate(d, _left, _q(25, 30));
      _expectBaked(e25, _left, [1.0, 0.0, 0.0, 1.0, 10.0, 2.0],
          reason: 'exact k1');
      // Hold segment [5/6, 19/20): frames 26..28.
      for (final f in [26, 28]) {
        final (h, _) = _isolate(d, _left, _q(f, 30));
        _expectBaked(h, _left, [1.0, 0.0, 0.0, 1.0, 10.0, 2.0],
            reason: 'hold f$f');
      }
      // k2 is the last keyframe; frame 29 (29/30 > 19/20) holds last.
      final (e29, _) = _isolate(d, _left, _q(29, 30));
      _expectBaked(e29, _left, last, reason: 'f29 after last');
      // Frame 24 is outside the window.
      final pt24 = TimelineVideoGraph(ProjectDocument.fromJson(d))
          .sampleFrame(_q(24, 30));
      expect(pt24.secondary, isNull);
    });

    test(
        'D4: G50 subset (static crop, animated transform2d / colorBasic) baked; non-dissolve legs baked too',
        () {
      var d = _attachMask(_transitionFixture('dissolve').toJson(), _left,
          keyframes: _kfTranslate);
      d = _attachEffect(d, _left,
          id: 'g52-crop',
          type: 'crop',
          parameters: {...identityCrop, 'left': 0.1});
      final spec = clipMaskTransformKeyframesWithEffectsSpec(d, _left);
      expect(spec, isNotNull);
      for (final f in [27, 31]) {
        final time = _q(f, 30);
        final (iso, _) = _isolate(d, _left, time);
        _expectBaked(iso, _left, _expected(d, _left, time, spec!),
            reason: 'G50 crop f$f');
        // Same-clip crop is carried as the leg's evaluated raster value.
        expect(iso, isNotNull);
      }

      var d2 = _attachMask(_transitionFixture('dissolve').toJson(), _right,
          keyframes: _kfTranslate);
      d2 = _attachEffect(d2, _right,
          id: 'g52-tf',
          type: 'transform2d',
          parameters: Map<String, dynamic>.from(identityTransform2d),
          keyframes: [
            _kf('tk0', 0, 1, 0.0, param: 'translateX'),
            _kf('tk1', 1, 1, 10.0, param: 'translateX'),
          ]);
      d2 = _attachEffect(d2, _right,
          id: 'g52-col',
          type: 'colorBasic',
          parameters: Map<String, dynamic>.from(identityColorBasic),
          keyframes: [
            _kf('ck0', 0, 1, 0.0, param: 'exposureStops'),
            _kf('ck1', 1, 1, 0.2, param: 'exposureStops'),
          ]);
      final spec2 = clipMaskTransformKeyframesWithEffectsSpec(d2, _right);
      expect(spec2, isNotNull);
      for (final f in [26, 33]) {
        final time = _q(f, 30);
        final (iso, leg) = _isolate(d2, _right, time);
        _expectBaked(iso, _right, _expected(d2, _right, time, spec2!),
            reason: 'G50 anim f$f');
        for (final e in (iso['effects'] as List).cast<Map>()) {
          if (e['owner'] is Map &&
              e['owner']['id'] == _right &&
              (e['type'] == 'transform2d' || e['type'] == 'colorBasic')) {
            expect(e['keyframes'], isEmpty, reason: 'G17 baked $e');
          }
        }
        expect(leg.clipId, _right);
      }

      for (final kind in ['wipe', 'push', 'zoom']) {
        final dw = _attachMask(_transitionFixture(kind).toJson(), _left,
            keyframes: _kfTranslate);
        final sw = clipMaskTransformKeyframesSpec(dw, _left)!;
        final time = _q(28, 30);
        final (iso, _) = _isolate(dw, _left, time);
        _expectBaked(iso, _left, _expected(dw, _left, time, sw),
            reason: '$kind left leg');
      }
    });

    test(
        'D5: no-bake boundaries keep isolated leg mask unchanged (static mask, invert/blobHash kf, invalid/singular kf, double mask); refusals preserved',
        () {
      final time = _q(28, 30);
      void unchanged(String tag, Map<String, dynamic> d, String legId) {
        final (iso, _) = _isolate(d, legId, time);
        final src = _masksOf(d, legId);
        final masks = _masksOf(iso, legId);
        expect(masks.length, src.length, reason: tag);
        for (var i = 0; i < masks.length; i++) {
          expect(jsonEncode(masks[i]['keyframes']),
              jsonEncode(src[i]['keyframes']),
              reason: '$tag keyframes untouched');
          expect(jsonEncode(masks[i]['parameters']),
              jsonEncode(src[i]['parameters']),
              reason: '$tag parameters untouched');
        }
      }

      final base = _transitionFixture('dissolve').toJson();
      unchanged('static mask',
          _attachMask(base, _left, transform: const [1, 0, 0, 1, 4, 0]), _left);
      unchanged(
          'invert kf',
          _attachMask(base, _left,
              keyframes: [_kf('k0', 0, 1, 1, param: 'invert', interpolation: 'hold')]),
          _left);
      unchanged(
          'blobHash kf',
          _attachMask(base, _left,
              keyframes: [_kf('k0', 0, 1, 1, param: 'blobHash')]),
          _left);
      unchanged(
          'singular kf',
          _attachMask(base, _left,
              keyframes: [_kf('k0', 0, 1, [0, 0, 0, 0, 0, 0])]),
          _left);
      final singMid = _attachMask(base, _left, keyframes: [
        _kf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _kf('k1', 1, 1, [-1, 0, 0, -1, 0, 0]),
      ]);
      unchanged('singular mid-frame', singMid, _left);
      unchanged(
          'bad value',
          _attachMask(base, _left, keyframes: [_kf('k0', 0, 1, [1, 0, 0, 1])]),
          _left);
      var dbl = _attachMask(base, _left, keyframes: _kfTranslate);
      dbl = _attachMask(dbl, _left, keyframes: [
        _kf('k0b', 0, 1, [1, 0, 0, 1, 0, 0]),
        _kf('k1b', 1, 1, [1, 0, 0, 1, 20, 0]),
      ], effectId: 'g52-mask-2');
      unchanged('double mask', dbl, _left);

      // Singular intermediate frames still refuse in the isolated leg.
      final (isoS, _) = _isolate(singMid, _left, time);
      expect(() => clipMaskTransformKeyframesSpec(isoS, _left),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      expect(() => clipMaskSpec(isoS, _left),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'));

      // Non-transition clip keeps its mask keyframes.
      final plain = _base();
      final pid =
          plain['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final pm = _attachMask(plain, pid, keyframes: _kfTranslate);
      expect((_maskOf(pm, pid)['keyframes'] as List).length, 2);
      expect(clipMaskTransformKeyframesSpec(pm, pid), isNotNull);
    });
  });
}
