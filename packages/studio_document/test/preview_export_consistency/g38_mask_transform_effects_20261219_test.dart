import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G38 document-layer tests (D1-D6): non-identity invertible static clip
/// mask transform combined with non-identity static same-clip crop /
/// colorBasic / transform2d (outside transition windows).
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
  newId: () => 'g38-edit-${_serial++}',
  nextVersion: (id) => '90',
);

Map<String, dynamic> _maskEffect(
  String clipId, {
  String id = 'g26-mask-1',
  String blobHash = _maskHash,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  bool enabled = true,
  List<dynamic>? keyframes,
  Map<String, dynamic>? extraParams,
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
    'invert': invert,
    ...?extraParams,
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

/// Base project with [ops] applied, then a mask with [transform] attached.
Map<String, dynamic> _combo(
  List<EditOperation> Function(String cid) ops, {
  List<num> transform = const [1, 0, 0, 1, 4, 0],
  bool invert = false,
  String role = 'mask',
  bool addBlob = true,
  List<dynamic>? keyframes,
  Map<String, dynamic>? extraParams,
}) {
  final cid = _clipId(_base());
  var p = ProjectDocument.fromJson(_base());
  for (final op in ops(cid)) {
    p = _edit(p, op);
  }
  return _withMask(p.toJson(),
      role: role,
      addBlob: addBlob,
      effect: _maskEffect(cid,
          transform: transform,
          invert: invert,
          keyframes: keyframes,
          extraParams: extraParams));
}

Map _maskOf(Map<String, dynamic> d) =>
    (d['effects'] as List).cast<Map>().firstWhere((e) => e['type'] == 'mask');

Map<String, dynamic> _nonNumeric() {
  final d = _combo(_crop);
  (_maskOf(d)['parameters'] as Map)['transform'] = [1, 0, 0, 1, 'a', 0];
  return d;
}

List<EditOperation> _crop(String c) => [SetClipCrop(c, {...identityCrop, 'left': 0.25})];
List<EditOperation> _scale(String c) => [
      SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5})
    ];
List<EditOperation> _exposure(String c) => [
      SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0})
    ];
List<EditOperation> _all(String c) => [
      SetClipCrop(c, {...identityCrop, 'left': 0.25}),
      SetClipTransform(c, {...identityTransform2d, 'rotationDeg': 30.0}),
      SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0}),
    ];

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

Uint8List _src(int w, int h) {
  final b = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    b[i * 4] = (i * 37) % 256;
    b[i * 4 + 1] = (i * 91 + 20) % 256;
    b[i * 4 + 2] = (255 - i * 13) % 256;
    b[i * 4 + 3] = 255;
  }
  return b;
}

Uint8List _gray(int w, int h, int Function(int x, int y) f) =>
    Uint8List.fromList(
        [for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) f(x, y)]);

/// Independent oracle for mask coverage at source pixel (x, y): the source
/// pixel centre is inverse-mapped by the mask transform into mask
/// coordinates, shifted by -0.5 and sampled bilinearly (outside -> 0).
double _maskOracle(
    List<int> g, int mw, int mh, List<num> t, bool invert, int x, int y) {
  final a = t[0].toDouble(), b = t[1].toDouble(), c = t[2].toDouble();
  final dd = t[3].toDouble(), e = t[4].toDouble(), f = t[5].toDouble();
  final det = a * dd - b * c;
  final xp = x + 0.5, yp = y + 0.5;
  final mx = (dd * (xp - e) - c * (yp - f)) / det;
  final my = (-b * (xp - e) + a * (yp - f)) / det;
  final u = mx - 0.5, v = my - 0.5;
  final u0 = u.floor(), v0 = v.floor();
  final fu = u - u0, fv = v - v0;
  double s(int i, int j) =>
      (i < 0 || j < 0 || i >= mw || j >= mh) ? 0.0 : g[j * mw + i].toDouble();
  final val = (1 - fu) * (1 - fv) * s(u0, v0) +
      fu * (1 - fv) * s(u0 + 1, v0) +
      (1 - fu) * fv * s(u0, v0 + 1) +
      fu * fv * s(u0 + 1, v0 + 1);
  final m = (val / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - m : m;
}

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

/// Independent oracle: mask.transform -> source-coordinate coverage -> crop
/// coverage -> inverse transform2d bilinear -> colorBasic (plan §1.4).
List<int> _oracle(
  Uint8List src,
  Uint8List mask,
  int w,
  int h,
  int x,
  int y, {
  required List<num> maskTransform,
  required bool invert,
  Map<String, double>? tf,
  Map<String, double>? crop,
  Map<String, double>? color,
  required bool coverage,
}) {
  final tx = tf?['translateX'] ?? 0.0, ty = tf?['translateY'] ?? 0.0;
  final sx = tf?['scaleX'] ?? 1.0, sy = tf?['scaleY'] ?? 1.0;
  final deg = tf?['rotationDeg'] ?? 0.0;
  final ax = (tf?['anchorX'] ?? 0.5) * w, ay = (tf?['anchorY'] ?? 0.5) * h;
  final transformed = tx != 0 || ty != 0 || sx != 1 || sy != 1 || deg % 360 != 0;
  final ang = (deg % 360) * math.pi / 180;
  double u = x.toDouble(), v = y.toDouble();
  if (transformed) {
    final dx = x + 0.5 - tx - ax, dy = y + 0.5 - ty - ay;
    u = (math.cos(ang) * dx + math.sin(ang) * dy) / sx + ax - 0.5;
    v = (-math.sin(ang) * dx + math.cos(ang) * dy) / sy + ay - 0.5;
  }
  double cropCov(int px, int py) {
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
        if (px < 0 || py < 0 || px >= w || py >= h) continue;
        final ww = cropCov(px, py) *
            _maskOracle(mask, w, h, maskTransform, invert, px, py) *
            (i == 1 ? fx : 1 - fx) *
            (j == 1 ? fy : 1 - fy);
        if (ww == 0) continue;
        alpha += ww;
        final o = (py * w + px) * 4;
        for (var c = 0; c < 3; c++) {
          rgb[c] += _dec(src[o + c]) * ww;
        }
      }
    }
  }
  if (alpha <= 0) return coverage ? [0, 0, 0, 0] : [0, 0, 0, 255];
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
  if (coverage) {
    final ca = (alpha * 255).round().clamp(0, 255);
    if (ca == 0) return [0, 0, 0, 0];
    return [_enc(r), _enc(g), _enc(b), ca];
  }
  return [_enc(r * alpha), _enc(g * alpha), _enc(b * alpha), 255];
}

void _expectClose(List<int> a, List<int> b, {int tol = 1, String? reason}) {
  for (var c = 0; c < 4; c++) {
    expect((a[c] - b[c]).abs(), lessThanOrEqualTo(tol),
        reason: '$reason actual=$a expected=$b');
  }
}

void main() {
  group('PEC G38 mask transform + same-clip effects document layer (D1-D6)',
      () {
    test(
        'D1: non-identity mask.transform + non-identity crop/transform2d/colorBasic admitted by G38 query; isSkippableClipMask true; admittedClipEffects ok; G26/G34/G36 queries still refuse',
        () {
      final cases = <String, List<EditOperation> Function(String)>{
        'crop': _crop,
        'transform': _scale,
        'colorBasic': _exposure,
        'all': _all,
      };
      for (final t in <List<num>>[
        [1, 0, 0, 1, 4, 0],
        [2, 0, 0, 2, 0, 0],
        [0.8660254, 0.5, -0.5, 0.8660254, 3, 2],
        [1, 0, 0.5, 1, 0, 0],
      ]) {
        cases.forEach((name, ops) {
          final d = _combo(ops, transform: t);
          final cid = _clipId(d);
          final spec = clipMaskTransformWithSameClipEffectsSpec(d, cid);
          expect(spec, isNotNull, reason: '$name $t');
          expect(spec!.blobHash, _maskHash, reason: '$name $t');
          expect(spec.invert, isFalse, reason: '$name $t');
          expect(spec.transform, t.map((v) => v.toDouble()).toList(),
              reason: '$name $t');
          expect(clipMaskSameClipEffectsActive(d, cid), isTrue);
          expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue,
              reason: '$name $t');
          expect(() => admittedClipEffects(d, _clip(d)), returnsNormally,
              reason: '$name $t');
          expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
              returnsNormally,
              reason: '$name $t');
          expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
              reason: '$name $t');
          expect(() => clipMaskWithSameClipEffectsSpec(d, cid),
              _code('UNSUPPORTED_EDIT_TECHNIQUE'),
              reason: '$name $t');
          expect(() => clipMaskTransformSpec(d, cid),
              _code('UNSUPPORTED_EDIT_TECHNIQUE'),
              reason: '$name $t');
        });
      }
      final di = _combo(_crop, invert: true);
      expect(clipMaskTransformWithSameClipEffectsSpec(di, _clipId(di))!.invert,
          isTrue);
      expect(clipMaskTransformWithSameClipEffectsSpec(_base(), _clipId(_base())),
          isNull);
      final none = _combo((c) => [], transform: const [1, 0, 0, 1, 4, 0]);
      (_maskOf(none))['enabled'] = false;
      expect(clipMaskTransformWithSameClipEffectsSpec(none, _clipId(none)),
          isNull);
    });

    test(
        'D2: degeneracy: identity mask transform -> G38 null; identity/absent effects stay on G36; maskTransform null / identity byte-equal to G34 (incl. invert)',
        () {
      // Identity mask transform + non-identity crop: G34, G38 null.
      final ident = _combo(_crop, transform: const [1, 0, 0, 1, 0, 0]);
      expect(
          clipMaskTransformWithSameClipEffectsSpec(ident, _clipId(ident)),
          isNull);
      expect(isSkippableClipMask(ident, _clip(ident), _maskOf(ident)), isTrue);
      // Non-identity transform + identity / absent effects: G36 decides.
      final g36 = _combo((c) => [], transform: const [1, 0, 0, 1, 4, 0]);
      expect(clipMaskTransformSpec(g36, _clipId(g36)), isNotNull);
      expect(isSkippableClipMask(g36, _clip(g36), _maskOf(g36)), isTrue);
      expect(clipMaskSameClipEffectsActive(g36, _clipId(g36)), isFalse);
      final g36i = _combo(
          (c) => [
                SetClipCrop(c, {...identityCrop}),
                SetClipTransform(c, {...identityTransform2d}),
              ],
          transform: const [2, 0, 0, 2, 0, 0]);
      expect(isSkippableClipMask(g36i, _clip(g36i), _maskOf(g36i)), isTrue);
      expect(clipMaskTransformSpec(g36i, _clipId(g36i)), isNotNull);

      const w = 32, h = 18;
      final src = _src(w, h);
      final mask = _gray(w, h, (x, y) => (x * 8 + y * 5) % 256);
      final variants = <({Map<String, double>? tf, Map<String, Map<String, double>>? raster})>[
        (tf: null, raster: null),
        (tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}, raster: null),
        (tf: {...identityTransform2d, 'rotationDeg': 30.0}, raster: {'crop': {...identityCrop, 'left': 0.25}}),
        (tf: null, raster: {'colorBasic': {...identityColorBasic, 'exposureStops': 1.0}}),
      ];
      for (final v in variants) {
        for (final inv in [false, true]) {
          for (final cov in [true, false]) {
            final base = resampleMaskedSourceWithEffects(
              sourceRgba: src,
              maskGray: mask,
              maskWidth: w,
              maskHeight: h,
              invert: inv,
              width: w,
              height: h,
              transform2d: v.tf,
              rasterEffects: v.raster,
              layerCoverage: cov,
            );
            final withNull = resampleMaskedSourceWithEffects(
              sourceRgba: src,
              maskGray: mask,
              maskWidth: w,
              maskHeight: h,
              invert: inv,
              width: w,
              height: h,
              transform2d: v.tf,
              rasterEffects: v.raster,
              layerCoverage: cov,
              maskTransform: null,
            );
            expect(_eq(base, withNull), isTrue,
                reason: 'null maskTransform inv=$inv cov=$cov');
            final withIdent = resampleMaskedSourceWithEffects(
              sourceRgba: src,
              maskGray: mask,
              maskWidth: w,
              maskHeight: h,
              invert: inv,
              width: w,
              height: h,
              transform2d: v.tf,
              rasterEffects: v.raster,
              layerCoverage: cov,
              maskTransform: const [1, 0, 0, 1, 0, 0],
            );
            expect(_eq(base, withIdent), isTrue,
                reason: 'identity maskTransform inv=$inv cov=$cov');
          }
        }
      }
    });

    test(
        'D3: integer translation [1,0,0,1,4,0] + crop left 0.25 / scale 0.5 == shifted 0/255 halfMask G34 output, byte-equal',
        () {
      const w = 32, h = 18;
      final src = _src(w, h);
      final half = _gray(w, h, (x, y) => x < w ~/ 2 ? 0 : 255);
      for (final shift in [4, -3]) {
        final shifted = _gray(w, h, (x, y) {
          final sx = x - shift;
          return (sx < 0 || sx >= w) ? 0 : half[y * w + sx];
        });
        final t = <num>[1, 0, 0, 1, shift, 0];
        final variants = <({Map<String, double>? tf, Map<String, Map<String, double>>? raster})>[
          (tf: null, raster: {'crop': {...identityCrop, 'left': 0.25}}),
          (tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}, raster: null),
        ];
        for (final v in variants) {
          for (final cov in [true, false]) {
            final got = resampleMaskedSourceWithEffects(
              sourceRgba: src,
              maskGray: half,
              maskWidth: w,
              maskHeight: h,
              invert: false,
              width: w,
              height: h,
              transform2d: v.tf,
              rasterEffects: v.raster,
              layerCoverage: cov,
              maskTransform: t,
            );
            final want = resampleMaskedSourceWithEffects(
              sourceRgba: src,
              maskGray: shifted,
              maskWidth: w,
              maskHeight: h,
              invert: false,
              width: w,
              height: h,
              transform2d: v.tf,
              rasterEffects: v.raster,
              layerCoverage: cov,
            );
            expect(_eq(got, want), isTrue,
                reason: 'shift $shift tf=${v.tf} raster=${v.raster} cov=$cov');
          }
        }
      }
    });

    test(
        'D4: scale / rotation 30deg / shear mask.transform + transform2d rotation / translation match inverse-mapped hand calc; invert correct',
        () {
      const w = 32, h = 18;
      final src = _src(w, h);
      final grad = _gray(w, h, (x, y) => (x * 255) ~/ (w - 1));
      final half = _gray(w, h, (x, y) => x < w ~/ 2 ? 0 : 255);
      final rot = 30 * math.pi / 180;
      final cs = math.cos(rot), sn = math.sin(rot);
      final cases = <String,
          ({List<num> mt, Uint8List mask, Map<String, double>? tf, Map<String, Map<String, double>>? raster})>{
        'scale2+rot20': (
          mt: [2, 0, 0, 2, 0, 0],
          mask: grad,
          tf: {...identityTransform2d, 'rotationDeg': 20.0},
          raster: null
        ),
        'scaleHalf+translate': (
          mt: [0.5, 0, 0, 0.5, 0, 0],
          mask: grad,
          tf: {...identityTransform2d, 'translateX': 3.0, 'translateY': -2.0},
          raster: null
        ),
        'rot30+rot-15': (
          mt: [cs, sn, -sn, cs, 4, 1],
          mask: half,
          tf: {...identityTransform2d, 'rotationDeg': -15.0},
          raster: {'crop': {...identityCrop, 'left': 0.1}}
        ),
        'shear+scale0.75': (
          mt: [1, 0, 0.5, 1, 0, 0],
          mask: grad,
          tf: {...identityTransform2d, 'scaleX': 0.75, 'scaleY': 0.75},
          raster: {'colorBasic': {...identityColorBasic, 'exposureStops': 0.5}}
        ),
      };
      cases.forEach((name, c) {
        for (final inv in [false, true]) {
          for (final cov in [true, false]) {
            final out = resampleMaskedSourceWithEffects(
              sourceRgba: src,
              maskGray: c.mask,
              maskWidth: w,
              maskHeight: h,
              invert: inv,
              width: w,
              height: h,
              transform2d: c.tf,
              rasterEffects: c.raster,
              layerCoverage: cov,
              maskTransform: c.mt,
            );
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                final exp = _oracle(src, c.mask, w, h, x, y,
                    maskTransform: c.mt,
                    invert: inv,
                    tf: c.tf,
                    crop: c.raster?['crop'],
                    color: c.raster?['colorBasic'],
                    coverage: cov);
                _expectClose(_at(out, w, x, y), exp,
                    tol: 1, reason: '$name inv=$inv cov=$cov ($x,$y)');
              }
            }
          }
        }
      });
    });

    test('D5: out-of-subset stays refused with unchanged error codes', () {
      final cid = _clipId(_base());
      final bad = <String, Map<String, dynamic>>{
        'singular': _combo(_crop, transform: const [1, 2, 2, 4, 0, 0]),
        'singular zero scale': _combo(_crop, transform: const [0, 0, 0, 1, 0, 0]),
        'not 6': _combo(_crop, transform: const [1, 0, 0, 1, 4]),
        'non-finite': _combo(_crop, transform: [1, 0, 0, 1, double.infinity, 0]),
        'non-numeric': _nonNumeric(),
        'extra param feather': _combo(_crop, extraParams: {'feather': 2}),
        'mask keyframes': _combo(_crop, keyframes: [
          {
            'id': 'k1',
            'param': 'invert',
            'localTime': {'n': '0', 'd': 1},
            'value': 1,
            'interpolation': 'hold',
            'easing': null,
          },
        ]),
      };
      bad.forEach((name, d) {
        expect(() => clipMaskTransformWithSameClipEffectsSpec(d, cid),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: name);
        if (name != 'non-numeric' && name != 'non-finite') {
          expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isFalse,
              reason: name);
          expect(() => admittedClipEffects(d, _clip(d)),
              _code('UNSUPPORTED_EDIT_TECHNIQUE'),
              reason: name);
        }
      });
      final two = _combo(_crop);
      (two['effects'] as List).add(_maskEffect(cid, id: 'g26-mask-2'));
      (_clip(two)['effectIds'] as List).add('g26-mask-2');
      expect(() => clipMaskTransformWithSameClipEffectsSpec(two, cid),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: 'two masks');
      expect(isSkippableClipMask(two, _clip(two), _maskOf(two)), isFalse);

      final kc = _combo(_crop);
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
      // PEC G47 migration (G47 plan §4.1 #1): non-identity mask.transform +
      // G13 keyframed crop is now admitted by the G38 query and skippable.
      expect(clipMaskTransformWithSameClipEffectsSpec(kc, cid), isNotNull,
          reason: 'G47 migrated crop keyframes spec');
      expect(isSkippableClipMask(kc, _clip(kc), _maskOf(kc)), isTrue,
          reason: 'G47 migrated crop keyframes skippable');
      expect(() => admittedClipEffects(kc, _clip(kc)), returnsNormally);

      final miss = _combo(_crop, addBlob: false);
      expect(() => clipMaskTransformWithSameClipEffectsSpec(miss, cid),
          _code('REF_NOT_FOUND'));
      expect(() => isSkippableClipMask(miss, _clip(miss), _maskOf(miss)),
          _code('REF_NOT_FOUND'));
      final role = _combo(_crop, role: 'original');
      expect(() => clipMaskTransformWithSameClipEffectsSpec(role, cid),
          _code('RESOURCE_ROLE_MISMATCH'));
      expect(() => isSkippableClipMask(role, _clip(role), _maskOf(role)),
          _code('RESOURCE_ROLE_MISMATCH'));
    });

    test(
        'D6: mask size / buffer mismatch -> UNSUPPORTED_EDIT_TECHNIQUE; invalid maskTransform refused; coverage and black conventions follow G34',
        () {
      const w = 16, h = 8;
      final src = _src(w, h);
      final half = _gray(w, h, (x, y) => x < w ~/ 2 ? 0 : 255);
      final crop = {'crop': {...identityCrop, 'left': 0.25}};
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear scaled).
      final scaledG38 = resampleMaskedSourceWithEffects(
          sourceRgba: src,
          maskGray: Uint8List(8 * 4),
          maskWidth: 8,
          maskHeight: 4,
          invert: false,
          width: w,
          height: h,
          rasterEffects: crop,
          maskTransform: const [1, 0, 0, 1, 4, 0]);
      expect(scaledG38, orderedEquals(Uint8List(w * h * 4)));
      for (final f in <void Function()>[
        () => resampleMaskedSourceWithEffects(
            sourceRgba: Uint8List(3),
            maskGray: half,
            maskWidth: w,
            maskHeight: h,
            invert: false,
            width: w,
            height: h,
            rasterEffects: crop,
            maskTransform: const [1, 0, 0, 1, 4, 0]),
        () => resampleMaskedSourceWithEffects(
            sourceRgba: src,
            maskGray: half,
            maskWidth: w,
            maskHeight: h,
            invert: false,
            width: w,
            height: h,
            rasterEffects: crop,
            maskTransform: const [1, 2, 2, 4, 0, 0]),
        () => resampleMaskedSourceWithEffects(
            sourceRgba: src,
            maskGray: half,
            maskWidth: w,
            maskHeight: h,
            invert: false,
            width: w,
            height: h,
            rasterEffects: crop,
            maskTransform: const [1, 0, 0, 1, 4]),
        () => resampleMaskedSourceWithEffects(
            sourceRgba: src,
            maskGray: half,
            maskWidth: w,
            maskHeight: h,
            invert: false,
            width: w,
            height: h,
            rasterEffects: crop,
            maskTransform: [1, 0, 0, 1, double.nan, 0]),
      ]) {
        expect(f, _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      }
      final grad = _gray(w, h, (x, y) => (x * 17 + y * 9) % 256);
      final rot = 30 * math.pi / 180;
      for (final inv in [false, true]) {
        for (final cov in [true, false]) {
          final out = resampleMaskedSourceWithEffects(
            sourceRgba: src,
            maskGray: grad,
            maskWidth: w,
            maskHeight: h,
            invert: inv,
            width: w,
            height: h,
            transform2d: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5},
            rasterEffects: {
              'crop': {...identityCrop, 'right': 0.8},
              'colorBasic': {...identityColorBasic, 'contrast': 1.2},
            },
            layerCoverage: cov,
            maskTransform: [math.cos(rot), math.sin(rot), -math.sin(rot), math.cos(rot), 2, 0],
          );
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final p = _at(out, w, x, y);
              if (cov) {
                if (p[3] == 0) expect(p.sublist(0, 3), [0, 0, 0]);
              } else {
                expect(p[3], 255, reason: 'black alpha ($x,$y)');
              }
              final exp = _oracle(src, grad, w, h, x, y,
                  maskTransform: [math.cos(rot), math.sin(rot), -math.sin(rot), math.cos(rot), 2, 0],
                  invert: inv,
                  tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5},
                  crop: {...identityCrop, 'right': 0.8},
                  color: {...identityColorBasic, 'contrast': 1.2},
                  coverage: cov);
              _expectClose(p, exp, tol: 1, reason: 'D6 inv=$inv cov=$cov ($x,$y)');
            }
          }
        }
      }
    });
  });
}
