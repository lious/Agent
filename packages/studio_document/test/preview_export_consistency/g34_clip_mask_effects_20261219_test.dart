import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G34 document-layer tests (D1-D6): G26 clip mask combined with
/// non-identity same-clip crop / colorBasic / transform2d admission, and the
/// pure-Dart source-coordinate masked resampling aligned with native
/// render_opacity_frame.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHash =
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

String _clipId(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

Map _clip(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0] as Map;

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g34-edit-${_serial++}',
  nextVersion: (id) => '90',
);

Map<String, dynamic> _maskEffect(
  String clipId, {
  String id = 'g26-mask-1',
  String blobHash = _maskHash,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool enabled = true,
  List<dynamic>? keyframes,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': '1.0.0',
  'enabled': enabled,
  'keyframes': keyframes ?? <dynamic>[],
  'extensions': <String, dynamic>{},
  'type': 'mask',
  'parameters': {
    'blobHash': blobHash,
    'transform': transform,
    'invert': false,
  },
};

Map<String, dynamic> _withMask(
  Map<String, dynamic> d, {
  String role = 'mask',
  bool addBlob = true,
  Map<String, dynamic>? effect,
}) {
  final clipId = _clipId(d);
  final e = effect ?? _maskEffect(clipId);
  if (addBlob) {
    (d['blobs'] as List).add({
      'hash': e['parameters']['blobHash'],
      'bytes': '100',
      'mime': 'image/png',
      'packagePath': 'assets/g26-mask.png',
      'role': role,
    });
  }
  (d['effects'] as List).add(e);
  (_clip(d)['effectIds'] as List).add(e['id']);
  return d;
}

/// Base project with [ops] applied, then a mask attached to the first clip.
Map<String, dynamic> _maskedWith(List<EditOperation> Function(String cid) ops) {
  final cid = _clipId(_base());
  var p = ProjectDocument.fromJson(_base());
  for (final op in ops(cid)) {
    p = _edit(p, op);
  }
  return _withMask(p.toJson());
}

Map _maskOf(Map<String, dynamic> d) =>
    (d['effects'] as List).cast<Map>().firstWhere((e) => e['type'] == 'mask');

// Independent BT.709 reference (hand-calculation oracle).
double _dec(int v) {
  final e = v / 255.0;
  return e < 0.081
      ? e / 4.5
      : math.pow((e + 0.099) / 1.099, 1.0 / 0.45).toDouble();
}

int _enc(double l) {
  final c = l < 0 ? 0.0 : (l > 1 ? 1.0 : l);
  final v = c < 0.018 ? 4.5 * c : 1.099 * math.pow(c, 0.45).toDouble() - 0.099;
  return (v * 255.0).round().clamp(0, 255);
}

List<int> _at(Uint8List rgba, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2], rgba[o + 3]];
}

Uint8List _fill(int w, int h, List<int> Function(int x, int y) fn) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = fn(x, y);
      final o = (y * w + x) * 4;
      out[o] = p[0];
      out[o + 1] = p[1];
      out[o + 2] = p[2];
      out[o + 3] = p[3];
    }
  }
  return out;
}

void _expectClose(List<int> a, List<int> b, {int tol = 1, String? reason}) {
  for (var c = 0; c < 4; c++) {
    expect((a[c] - b[c]).abs(), lessThanOrEqualTo(tol),
        reason: '$reason actual=$a expected=$b');
  }
}

/// Independent oracle: native render_opacity_frame math (plan §3.4) with
/// m == 1. Returns coverage-mode [R, G, B, A] as encoded bytes.
List<int> _oracleCoverage(
  Uint8List src,
  int w,
  int h,
  int x,
  int y, {
  Map<String, double>? tf,
  Map<String, double>? crop,
  Map<String, double>? color,
}) {
  final tx = tf?['translateX'] ?? 0.0, ty = tf?['translateY'] ?? 0.0;
  final sx = tf?['scaleX'] ?? 1.0, sy = tf?['scaleY'] ?? 1.0;
  final deg = tf?['rotationDeg'] ?? 0.0;
  final ax = (tf?['anchorX'] ?? 0.5) * w, ay = (tf?['anchorY'] ?? 0.5) * h;
  final transformed =
      tx != 0 || ty != 0 || sx != 1 || sy != 1 || deg % 360 != 0;
  final ang = (deg % 360) * math.pi / 180;
  double u = x.toDouble(), v = y.toDouble();
  if (transformed) {
    final dx = x + 0.5 - tx - ax, dy = y + 0.5 - ty - ay;
    u = (math.cos(ang) * dx + math.sin(ang) * dy) / sx + ax - 0.5;
    v = (-math.sin(ang) * dx + math.cos(ang) * dy) / sy + ay - 0.5;
  }
  double cov(int px, int py) {
    if (px < 0 || py < 0 || px >= w || py >= h) return 0;
    if (crop == null) return 1;
    final cx = math.max(
        0.0,
        math.min(px + 1.0, crop['right']! * w) -
            math.max(px.toDouble(), crop['left']! * w));
    final cy = math.max(
        0.0,
        math.min(py + 1.0, crop['bottom']! * h) -
            math.max(py.toDouble(), crop['top']! * h));
    return cx * cy;
  }

  final rgb = [0.0, 0.0, 0.0];
  var alpha = 0.0;
  if (u > -1 && v > -1 && u < w && v < h) {
    final ix = u.floor(), iy = v.floor();
    final fx = u - ix, fy = v - iy;
    for (var j = 0; j < 2; j++) {
      for (var i = 0; i < 2; i++) {
        final px = ix + i, py = iy + j;
        final ww =
            cov(px, py) * (i == 1 ? fx : 1 - fx) * (j == 1 ? fy : 1 - fy);
        if (ww == 0) continue;
        alpha += ww;
        final o = (py * w + px) * 4;
        for (var c = 0; c < 3; c++) {
          rgb[c] += _dec(src[o + c]) * ww;
        }
      }
    }
  }
  if (alpha <= 0) return [0, 0, 0, 0];
  var r = rgb[0] / alpha, g = rgb[1] / alpha, b = rgb[2] / alpha;
  if (color != null) {
    final e = math.pow(2.0, color['exposureStops']!).toDouble();
    r = (r * e - 0.18) * color['contrast']! + 0.18;
    g = (g * e - 0.18) * color['contrast']! + 0.18;
    b = (b * e - 0.18) * color['contrast']! + 0.18;
    final l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    r = l + color['saturation']! * (r - l);
    g = l + color['saturation']! * (g - l);
    b = l + color['saturation']! * (b - l);
  }
  return [_enc(r), _enc(g), _enc(b), (alpha * 255).round().clamp(0, 255)];
}

void main() {
  group('PEC G34 clip mask + same-clip effects document layer (D1-D6)', () {
    test('D1: mask + non-identity crop/colorBasic/transform2d admitted by new query; isSkippableClipMask true; admittedClipEffects no longer throws', () {
      final cases = <String, List<EditOperation> Function(String)>{
        'crop': (c) => [SetClipCrop(c, {...identityCrop, 'left': 0.25})],
        'transform': (c) => [
              SetClipTransform(
                  c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            ],
        'colorBasic': (c) => [
              SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0}),
            ],
        'all': (c) => [
              SetClipCrop(c, {...identityCrop, 'left': 0.25}),
              SetClipTransform(c, {...identityTransform2d, 'rotationDeg': 30.0}),
              SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0}),
            ],
      };
      cases.forEach((name, ops) {
        final d = _maskedWith(ops);
        final cid = _clipId(d);
        final spec = clipMaskWithSameClipEffectsSpec(d, cid);
        expect(spec, isNotNull, reason: name);
        expect(spec!.blobHash, _maskHash, reason: name);
        expect(spec.invert, isFalse, reason: name);
        expect(clipMaskSameClipEffectsActive(d, cid), isTrue, reason: name);
        expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue,
            reason: name);
        expect(() => admittedClipEffects(d, _clip(d)), returnsNormally,
            reason: name);
        expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
            returnsNormally,
            reason: name);
      });

      // No mask -> null; disabled mask -> null.
      final none = _base();
      expect(clipMaskWithSameClipEffectsSpec(none, _clipId(none)), isNull);
      expect(clipMaskSameClipEffectsActive(none, _clipId(none)), isFalse);
      final dis = _withMask(_base(),
          effect: _maskEffect(_clipId(_base()), enabled: false));
      expect(clipMaskWithSameClipEffectsSpec(dis, _clipId(dis)), isNull);

      // Mask + identity effects: spec returned, effects not active (G26 path).
      final ident = _maskedWith((c) => [
            SetClipCrop(c, {...identityCrop}),
            SetClipTransform(c, {...identityTransform2d}),
          ]);
      expect(clipMaskWithSameClipEffectsSpec(ident, _clipId(ident)), isNotNull);
      expect(clipMaskSameClipEffectsActive(ident, _clipId(ident)), isFalse);
      final plain = _withMask(_base());
      expect(clipMaskSameClipEffectsActive(plain, _clipId(plain)), isFalse);
      expect(clipMaskWithSameClipEffectsSpec(plain, _clipId(plain))!.blobHash,
          _maskHash);
    });

    test('D2: clipMaskSpec still refuses mask + non-identity same-clip effects (G26 D3 / G28 D7 semantics kept)', () {
      for (final ops in <List<EditOperation> Function(String)>[
        (c) => [SetClipCrop(c, {...identityCrop, 'left': 0.1})],
        (c) => [SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5})],
        (c) => [
              SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1})
            ],
      ]) {
        final d = _maskedWith(ops);
        expect(() => clipMaskSpec(d, _clipId(d)),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      }
    });

    test('D3: invalid mask, keyframed effects, missing blob / wrong role keep refusal and error codes', () {
      final cid = _clipId(_base());
      final crop = SetClipCrop(cid, {...identityCrop, 'left': 0.25});

      void refused(Map<String, dynamic> d, String code, String name) {
        expect(() => clipMaskWithSameClipEffectsSpec(d, cid), _code(code),
            reason: name);
        if (code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
          expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isFalse,
              reason: name);
          expect(() => admittedClipEffects(d, _clip(d)),
              _code('UNSUPPORTED_EDIT_TECHNIQUE'),
              reason: name);
        } else {
          expect(() => isSkippableClipMask(d, _clip(d), _maskOf(d)), _code(code),
              reason: name);
        }
      }

      final p = _edit(ProjectDocument.fromJson(_base()), crop);
      // PEC G38 migration (plan §3.8 #1): non-identity mask transform +
      // non-identity static crop is now admitted at document admission;
      // clipMaskWithSameClipEffectsSpec (G34) still refuses it.
      final nt = _withMask(p.toJson(),
          effect: _maskEffect(cid, transform: [1, 0, 0, 1, 3, 0]));
      expect(() => clipMaskWithSameClipEffectsSpec(nt, cid),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: 'non-identity mask transform');
      expect(isSkippableClipMask(nt, _clip(nt), _maskOf(nt)), isTrue,
          reason: 'non-identity mask transform (G38 admitted)');
      expect(() => admittedClipEffects(nt, _clip(nt)), returnsNormally,
          reason: 'non-identity mask transform (G38 admitted)');
      expect(clipMaskTransformWithSameClipEffectsSpec(nt, cid), isNotNull,
          reason: 'non-identity mask transform (G38 admitted)');
      refused(
          _withMask(p.toJson(),
              effect: _maskEffect(cid, keyframes: [
                {
                  'id': 'k1',
                  'param': 'invert',
                  'localTime': {'n': '0', 'd': 1},
                  'value': 1,
                  'interpolation': 'hold',
                  'easing': null,
                },
              ])),
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'mask keyframes');
      final two = _withMask(p.toJson());
      (two['effects'] as List).add(_maskEffect(cid, id: 'g26-mask-2'));
      (_clip(two)['effectIds'] as List).add('g26-mask-2');
      refused(two, 'UNSUPPORTED_EDIT_TECHNIQUE', 'two masks');
      refused(_withMask(p.toJson(), addBlob: false), 'REF_NOT_FOUND',
          'missing blob');
      refused(_withMask(p.toJson(), role: 'original'), 'RESOURCE_ROLE_MISMATCH',
          'role');

      // PEC G46 migration (G46 plan §4 #1): static identity mask + G13
      // keyframed crop / transform2d is now admitted by G34 spec and skippable.
      final kc = _maskedWith((c) => [crop]);
      final cropEff = (kc['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'crop');
      cropEff['keyframes'] = [
        {
          'id': 'kc1',
          'param': 'left',
          'localTime': {'n': '0', 'd': 1},
          'value': 0.1,
          'interpolation': 'linear',
          'easing': null,
        },
      ];
      expect(clipMaskWithSameClipEffectsSpec(kc, _clipId(kc)), isNotNull,
          reason: 'G46 migrated crop keyframes spec');
      expect(isSkippableClipMask(kc, _clip(kc), _maskOf(kc)), isTrue,
          reason: 'G46 migrated crop keyframes skippable');
      expect(() => admittedClipEffects(kc, _clip(kc)), returnsNormally);

      final kt = _maskedWith((c) => [
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5}),
          ]);
      final tfEff = (kt['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'transform2d');
      tfEff['keyframes'] = [
        {
          'id': 'kt1',
          'param': 'scaleX',
          'localTime': {'n': '0', 'd': 1},
          'value': 0.5,
          'interpolation': 'linear',
          'easing': null,
        },
      ];
      expect(clipMaskWithSameClipEffectsSpec(kt, _clipId(kt)), isNotNull,
          reason: 'G46 migrated transform keyframes spec');
      expect(isSkippableClipMask(kt, _clip(kt), _maskOf(kt)), isTrue,
          reason: 'G46 migrated transform keyframes skippable');
      expect(() => admittedClipEffects(kt, _clip(kt)), returnsNormally);
    });

    test('D4: all-255 mask + scale 0.5 / crop left 0.25 / exposure +1 / rotation 30 matches native-formula oracle', () {
      const w = 32, h = 18;
      final src = _fill(
          w,
          h,
          (x, y) =>
              [(x * 7) % 256, (y * 13 + 40) % 256, (x * 3 + y * 5) % 256, 255]);
      final full = Uint8List.fromList(List<int>.filled(w * h, 255));
      final variants = <String,
          ({Map<String, double>? tf, Map<String, Map<String, double>>? raster})>{
        'scale': (
          tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5},
          raster: null
        ),
        'crop': (
          tf: null,
          raster: {'crop': {...identityCrop, 'left': 0.25}}
        ),
        'exposure': (
          tf: null,
          raster: {
            'colorBasic': {...identityColorBasic, 'exposureStops': 1.0}
          }
        ),
        'rotate': (
          tf: {...identityTransform2d, 'rotationDeg': 30.0},
          raster: null
        ),
        'rotate+crop': (
          tf: {...identityTransform2d, 'rotationDeg': 30.0},
          raster: {'crop': {...identityCrop, 'left': 0.25}}
        ),
      };
      variants.forEach((name, v) {
        final crop = v.raster?['crop'];
        final color = v.raster?['colorBasic'];
        for (final coverage in [true, false]) {
          final out = resampleMaskedSourceWithEffects(
            sourceRgba: src,
            maskGray: full,
            maskWidth: w,
            maskHeight: h,
            invert: false,
            width: w,
            height: h,
            transform2d: v.tf,
            rasterEffects: v.raster,
            layerCoverage: coverage,
          );
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final o = _oracleCoverage(src, w, h, x, y,
                  tf: v.tf, crop: crop, color: color);
              List<int> exp;
              if (coverage) {
                exp = [...o];
                if (exp[3] == 0) exp = [0, 0, 0, 0];
              } else if (o[3] == 0) {
                exp = [0, 0, 0, 255];
              } else {
                final a = o[3] / 255.0;
                exp = [
                  _enc(_dec(o[0]) * a),
                  _enc(_dec(o[1]) * a),
                  _enc(_dec(o[2]) * a),
                  255,
                ];
              }
              _expectClose(_at(out, w, x, y), exp,
                  tol: 1, reason: '$name coverage=$coverage ($x,$y)');
            }
          }
        }
      });
    });

    test('D5: left 0 / right 255 mask follows source coordinates through crop left 0.25 and scale 0.5', () {
      const w = 16, h = 8;
      final src = _fill(w, h, (x, y) => [200, 120, 60, 255]);
      final half = Uint8List.fromList([
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
      ]);
      Uint8List run({
        Map<String, double>? tf,
        Map<String, Map<String, double>>? raster,
        bool invert = false,
        bool coverage = false,
      }) =>
          resampleMaskedSourceWithEffects(
            sourceRgba: src,
            maskGray: half,
            maskWidth: w,
            maskHeight: h,
            invert: invert,
            width: w,
            height: h,
            transform2d: tf,
            rasterEffects: raster,
            layerCoverage: coverage,
          );

      // crop left 0.25: x < 4 cropped; 4 <= x < 8 masked out; x >= 8 visible.
      final cropped = run(raster: {
        'crop': {...identityCrop, 'left': 0.25}
      });
      for (final x in [0, 2, 3, 4, 5, 6, 7]) {
        expect(_at(cropped, w, x, 4), [0, 0, 0, 255], reason: 'crop black x=$x');
      }
      for (final x in [8, 12, 15]) {
        expect(_at(cropped, w, x, 4), [200, 120, 60, 255],
            reason: 'crop visible x=$x');
      }
      final croppedCov = run(raster: {
        'crop': {...identityCrop, 'left': 0.25}
      }, coverage: true);
      expect(_at(croppedCov, w, 6, 4), [0, 0, 0, 0]);
      expect(_at(croppedCov, w, 10, 4), [200, 120, 60, 255]);

      // scale 0.5 about centre (8, 4): output x -> u = 2x - 7.5.
      // x <= 7 masked, 8..11 visible, x >= 12 outside the scaled source.
      final scaled = run(
          tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5});
      for (final x in [0, 3, 4, 5, 6, 7, 12, 13, 15]) {
        expect(_at(scaled, w, x, 4), [0, 0, 0, 255],
            reason: 'scale black x=$x');
      }
      for (final x in [8, 9, 10, 11]) {
        expect(_at(scaled, w, x, 4), [200, 120, 60, 255],
            reason: 'scale visible x=$x');
      }

      // invert: left visible, right masked.
      final inv = run(invert: true);
      expect(_at(inv, w, 2, 4), [200, 120, 60, 255]);
      expect(_at(inv, w, 12, 4), [0, 0, 0, 255]);
    });

    test('D6: mask size mismatch / bad buffer -> UNSUPPORTED_EDIT_TECHNIQUE; invert semantics', () {
      const w = 8, h = 4;
      final src = _fill(w, h, (x, y) => [90, 140, 210, 255]);
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear clamp).
      final scaledG34 = resampleMaskedSourceWithEffects(
        sourceRgba: src,
        maskGray: Uint8List(4 * 4),
        maskWidth: 4,
        maskHeight: 4,
        invert: false,
        width: w,
        height: h,
      );
      expect(scaledG34, orderedEquals(Uint8List(w * h * 4)));
      expect(
        () => resampleMaskedSourceWithEffects(
          sourceRgba: Uint8List(3),
          maskGray: Uint8List(w * h),
          maskWidth: w,
          maskHeight: h,
          invert: false,
          width: w,
          height: h,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      // Gradient mask, geometry identity: coverage alpha = g (invert: 255 - g).
      final grad =
          Uint8List.fromList([for (var i = 0; i < w * h; i++) (i * 8) % 256]);
      for (final invert in [false, true]) {
        final out = resampleMaskedSourceWithEffects(
          sourceRgba: src,
          maskGray: grad,
          maskWidth: w,
          maskHeight: h,
          invert: invert,
          width: w,
          height: h,
          rasterEffects: {'colorBasic': {...identityColorBasic}},
          layerCoverage: true,
        );
        for (var i = 0; i < w * h; i++) {
          final m = invert ? 255 - grad[i] : grad[i];
          final p = _at(out, w, i % w, i ~/ w);
          expect(p[3], m, reason: 'invert=$invert i=$i');
          if (m == 0) {
            expect(p.sublist(0, 3), [0, 0, 0]);
          } else {
            expect(p.sublist(0, 3), [90, 140, 210],
                reason: 'invert=$invert i=$i');
          }
        }
      }
    });
  });
}
