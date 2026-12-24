import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G36 document-layer tests (D1-D6): non-identity clip mask transform
/// (Canvas/SVG [a, b, c, d, e, f] pixel affine matrix mapping mask
/// coordinates to source frame coordinates, inverse-mapped bilinear
/// sampling) admission and coverage application.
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
  newId: () => 'g26-edit-${_serial++}',
  nextVersion: (id) => '90',
);

Map<String, dynamic> _maskEffect(
  String clipId, {
  String id = 'g26-mask-1',
  String blobHash = _maskHash,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  bool enabled = true,
  String pluginVersion = '1.0.0',
  Map<String, dynamic>? extensions,
  List<dynamic>? keyframes,
  Map<String, dynamic>? extraParams,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': pluginVersion,
  'enabled': enabled,
  'keyframes': keyframes ?? <dynamic>[],
  'extensions': extensions ?? <String, dynamic>{},
  'type': 'mask',
  'parameters': {
    'blobHash': blobHash,
    'transform': transform,
    'invert': invert,
    ...?extraParams,
  },
};

/// Adds a mask blob + clip mask effect to [d] (mutates and returns it).
Map<String, dynamic> _withMask(
  Map<String, dynamic> d, {
  String role = 'mask',
  bool attach = true,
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
      'packagePath': role == 'original'
          ? 'originals/${(e['parameters']['blobHash'] as String).substring(7)}'
          : 'assets/g26-mask.png',
      'role': role,
    });
  }
  (d['effects'] as List).add(e);
  if (attach) (_clip(d)['effectIds'] as List).add(e['id']);
  return d;
}

Uint8List _ramp(int w, int h) {
  final b = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    b[i * 4] = (i * 37) % 256;
    b[i * 4 + 1] = (i * 91 + 20) % 256;
    b[i * 4 + 2] = (255 - i * 13) % 256;
    b[i * 4 + 3] = (i * 53 + 7) % 256;
  }
  return b;
}

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}


const _identity = <double>[1, 0, 0, 1, 0, 0];

Map<String, dynamic> _tx(List<num> t, {bool invert = false, List<dynamic>? keyframes}) =>
    _withMask(_base(),
        effect: _maskEffect(_clipId(_base()), transform: t, invert: invert, keyframes: keyframes));

Map<String, dynamic> _withEffect(Map<String, dynamic> d, EditOperation op) =>
    _withMask(_edit(ProjectDocument.fromJson(d), op).toJson(),
        effect: _maskEffect(_clipId(d), transform: const [1, 0, 0, 1, 4, 0]));

Map _maskOf(Map<String, dynamic> d) =>
    (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'mask');

/// Independent oracle: inverse-mapped bilinear sampling per plan §3.3.
double _oracle(List<int> g, int mw, int mh, List<num> t, bool invert, int x, int y) {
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
  final m = val / 255.0;
  return invert ? 1.0 - m : m;
}

Uint8List _gray(int w, int h, int Function(int x, int y) f) =>
    Uint8List.fromList([for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) f(x, y)]);

void main() {
  group('PEC G36 clip mask transform document layer (D1-D6)', () {
    test('D1: non-identity invertible transform admitted by clipMaskTransformSpec; isSkippableClipMask true; admittedClipEffects ok; clipMaskSpec still refuses', () {
      for (final t in <List<num>>[
        [1, 0, 0, 1, 4, 0],
        [2, 0, 0, 2, 0, 0],
        [0.5, 0, 0, 0.5, 0, 0],
        [0.8660254, 0.5, -0.5, 0.8660254, 3, 2],
        [1, 0, 0.5, 1, 0, 0],
      ]) {
        final d = _tx(t);
        final cid = _clipId(d);
        final spec = clipMaskTransformSpec(d, cid);
        expect(spec, isNotNull, reason: '$t');
        expect(spec!.blobHash, _maskHash);
        expect(spec.invert, isFalse);
        expect(spec.transform, t.map((v) => v.toDouble()).toList());
        expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue, reason: '$t');
        expect(() => admittedClipEffects(d, _clip(d)), returnsNormally, reason: '$t');
        expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
            returnsNormally, reason: '$t');
        expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: '$t');
      }
      final di = _tx([1, 0, 0, 1, 0, 4], invert: true);
      expect(clipMaskTransformSpec(di, _clipId(di))!.invert, isTrue);
      expect(clipMaskTransformSpec(_base(), _clipId(_base())), isNull);
      final dd = _withMask(_base(),
          effect: _maskEffect(_clipId(_base()), enabled: false, transform: [1, 0, 0, 1, 4, 0]));
      expect(clipMaskTransformSpec(dd, _clipId(dd)), isNull);
    });

    test('D2: identity transform -> null; identity application byte-equal to G26 (incl. invert)', () {
      final d = _withMask(_base());
      expect(clipMaskTransformSpec(d, _clipId(d)), isNull);
      final df = _tx([1.0, 0.0, 0.0, 1.0, 0.0, 0.0]);
      expect(clipMaskTransformSpec(df, _clipId(df)), isNull);
      expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue);
      const w = 16, h = 9;
      final src = _ramp(w, h);
      final black = Uint8List.fromList(src);
      for (var i = 0; i < w * h; i++) {
        black[i * 4 + 3] = 255;
      }
      final mask = _gray(w, h, (x, y) => (x * 17 + y * 29) % 256);
      for (final inv in [false, true]) {
        expect(
            _eq(
                applyTransformedClipMaskToCoverageLayer(
                    rgba: src, width: w, height: h, maskGray: mask,
                    maskWidth: w, maskHeight: h, transform: _identity, invert: inv),
                applyClipMaskToCoverageLayer(
                    rgba: src, width: w, height: h, maskGray: mask,
                    maskWidth: w, maskHeight: h, invert: inv)),
            isTrue,
            reason: 'coverage identity invert=$inv');
        expect(
            _eq(
                applyTransformedClipMaskToBlackComposite(
                    rgba: black, width: w, height: h, maskGray: mask,
                    maskWidth: w, maskHeight: h, transform: _identity, invert: inv),
                applyClipMaskToBlackComposite(
                    rgba: black, width: w, height: h, maskGray: mask,
                    maskWidth: w, maskHeight: h, invert: inv)),
            isTrue,
            reason: 'black identity invert=$inv');
      }
    });

    test('D3: integer translation [1,0,0,1,4,0] on 0/255 half mask == manually shifted G26 output; +x moves right', () {
      const w = 16, h = 4;
      final src = _ramp(w, h);
      final black = Uint8List.fromList(src);
      for (var i = 0; i < w * h; i++) {
        black[i * 4 + 3] = 255;
      }
      final half = _gray(w, h, (x, y) => x < w ~/ 2 ? 0 : 255);
      for (final shift in [4, -3]) {
        final shifted = _gray(w, h, (x, y) {
          final sx = x - shift;
          return (sx < 0 || sx >= w) ? 0 : half[y * w + sx];
        });
        final t = <double>[1, 0, 0, 1, shift.toDouble(), 0];
        expect(
            _eq(
                applyTransformedClipMaskToCoverageLayer(
                    rgba: src, width: w, height: h, maskGray: half,
                    maskWidth: w, maskHeight: h, transform: t, invert: false),
                applyClipMaskToCoverageLayer(
                    rgba: src, width: w, height: h, maskGray: shifted,
                    maskWidth: w, maskHeight: h, invert: false)),
            isTrue,
            reason: 'coverage shift $shift');
        expect(
            _eq(
                applyTransformedClipMaskToBlackComposite(
                    rgba: black, width: w, height: h, maskGray: half,
                    maskWidth: w, maskHeight: h, transform: t, invert: false),
                applyClipMaskToBlackComposite(
                    rgba: black, width: w, height: h, maskGray: shifted,
                    maskWidth: w, maskHeight: h, invert: false)),
            isTrue,
            reason: 'black shift $shift');
      }
      final out = applyTransformedClipMaskToCoverageLayer(
          rgba: src, width: w, height: h, maskGray: half,
          maskWidth: w, maskHeight: h, transform: const [1, 0, 0, 1, 4, 0], invert: false);
      expect(out[(0 * w + 11) * 4 + 3], 0);
      expect(out[(0 * w + 12) * 4 + 3], src[(0 * w + 12) * 4 + 3]);
      final vmask = _gray(w, h, (x, y) => y < 2 ? 0 : 255);
      final vout = applyTransformedClipMaskToCoverageLayer(
          rgba: src, width: w, height: h, maskGray: vmask,
          maskWidth: w, maskHeight: h, transform: const [1, 0, 0, 1, 0, 1], invert: false);
      expect(vout[(2 * w + 3) * 4 + 3], 0);
      expect(vout[(3 * w + 3) * 4 + 3], src[(3 * w + 3) * 4 + 3]);
    });

    test('D4: scale 2, rotation 30deg, shear: coverage matches §3.3 inverse-mapped hand calc; outside -> 0 (invert -> 1)', () {
      const w = 16, h = 12;
      final grad = _gray(w, h, (x, y) => (x * 255) ~/ (w - 1));
      final half = _gray(w, h, (x, y) => x < w ~/ 2 ? 0 : 255);
      final rot = 30 * 3.141592653589793 / 180;
      final cs = math.cos(rot), sn = math.sin(rot);
      final cases = <String, (List<double>, Uint8List)>{
        'scale2': ([2, 0, 0, 2, 0, 0], half),
        'scaleHalf': ([0.5, 0, 0, 0.5, 0, 0], grad),
        'rot30': ([cs, sn, -sn, cs, 4, 1], grad),
        'shear': ([1, 0, 0.5, 1, 0, 0], grad),
      };
      cases.forEach((name, c) {
        for (final inv in [false, true]) {
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final got = clipMaskCoverageAt(c.$2, w, h, c.$1, inv, x, y);
              final want = _oracle(c.$2, w, h, c.$1, inv, x, y);
              expect((got - want).abs(), lessThan(1e-9), reason: '$name inv=$inv $x,$y');
            }
          }
        }
      });
      // Scale 2 around origin: source x maps to mask ~x/2, so the right half
      // of the source (mask x >= 8 -> 255) becomes visible; left stays 0.
      for (var x = 0; x < w; x++) {
        final m = clipMaskCoverageAt(half, w, h, const [2, 0, 0, 2, 0, 0], false, x, 3);
        if (x <= 13) expect(m, 0.0, reason: 'scale2 x=$x');
        // x == 14, 15 straddle the bilinear edge at source ~15.5.
      }
      final white = _gray(w, h, (x, y) => 255);
      expect(clipMaskCoverageAt(white, w, h, const [0.5, 0, 0, 0.5, 0, 0], false, 12, 3), 0.0);
      expect(clipMaskCoverageAt(white, w, h, const [0.5, 0, 0, 0.5, 0, 0], true, 12, 3), 1.0);
      expect(clipMaskCoverageAt(white, w, h, const [0.5, 0, 0, 0.5, 0, 0], false, 2, 3), 1.0);
      var fractional = 0;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final m = clipMaskCoverageAt(half, w, h, [cs, sn, -sn, cs, 4, 1], false, x, y);
          if (m > 0.001 && m < 0.999) fractional++;
        }
      }
      expect(fractional, greaterThan(0));
    });

    test('D5: out-of-subset stays refused with unchanged error codes', () {
      final cid = _clipId(_base());
      final bad = <String, Map<String, dynamic>>{
        'singular': _tx([1, 2, 2, 4, 0, 0]),
        'singular zero scale': _tx([0, 0, 0, 1, 0, 0]),
        'not 6': _tx([1, 0, 0, 1, 4]),
        'non-numeric': _withMask(_base(), effect: {
          ..._maskEffect(cid),
          'parameters': {'blobHash': _maskHash, 'transform': [1, 0, 0, 1, 'a', 0], 'invert': false},
        }),
        'keyframes': _tx([1, 0, 0, 1, 4, 0], keyframes: [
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
        expect(() => clipMaskTransformSpec(d, _clipId(d)),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: name);
      });
      final two = _tx([1, 0, 0, 1, 4, 0]);
      (two['effects'] as List).add(_maskEffect(cid, id: 'g26-mask-2'));
      (_clip(two)['effectIds'] as List).add('g26-mask-2');
      expect(() => clipMaskTransformSpec(two, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: 'two masks');
      for (final op in <EditOperation>[
        SetClipCrop(cid, {...identityCrop, 'left': 0.1}),
        SetClipTransform(cid, {...identityTransform2d, 'scaleX': 0.5}),
        SetClipColorBasic(cid, {...identityColorBasic, 'exposureStops': 1}),
      ]) {
        final d = _withEffect(_base(), op);
        expect(() => clipMaskTransformSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: '\${op.runtimeType}');
        // PEC G38 migration (plan §3.8 #2): admittedClipEffects now admits
        // non-identity mask transform + non-identity static effect;
        // clipMaskTransformSpec (G36) still refuses it (above).
        expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue,
            reason: '\${op.runtimeType} (G38 admitted)');
        expect(() => admittedClipEffects(d, _clip(d)), returnsNormally,
            reason: '\${op.runtimeType} (G38 admitted)');
      }
      final miss = _withMask(_base(), addBlob: false,
          effect: _maskEffect(cid, transform: [1, 0, 0, 1, 4, 0]));
      expect(() => clipMaskTransformSpec(miss, cid), _code('REF_NOT_FOUND'));
      final orig = _withMask(_base(), role: 'original',
          effect: _maskEffect(cid, transform: [1, 0, 0, 1, 4, 0]));
      expect(() => clipMaskTransformSpec(orig, cid), _code('RESOURCE_ROLE_MISMATCH'));
    });

    test('D6: coverage C-prime = round(C * m), C-prime == 0 clears RGB; black composite linear-light * m; size/buffer mismatch refused', () {
      const w = 16, h = 6;
      final src = _ramp(w, h);
      final black = Uint8List.fromList(src);
      for (var i = 0; i < w * h; i++) {
        black[i * 4 + 3] = 255;
      }
      final grad = _gray(w, h, (x, y) => (x * 255) ~/ (w - 1));
      const t = <double>[1, 0, 0.5, 1, 1, 0];
      for (final inv in [false, true]) {
        final cov = applyTransformedClipMaskToCoverageLayer(
            rgba: src, width: w, height: h, maskGray: grad,
            maskWidth: w, maskHeight: h, transform: t, invert: inv);
        final bc = applyTransformedClipMaskToBlackComposite(
            rgba: black, width: w, height: h, maskGray: grad,
            maskWidth: w, maskHeight: h, transform: t, invert: inv);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final m = _oracle(grad, w, h, t, inv, x, y);
            final o = (y * w + x) * 4;
            final c = (src[o + 3] * m).round().clamp(0, 255);
            expect(cov[o + 3], c, reason: 'cov $x,$y');
            if (c == 0) {
              expect(cov.sublist(o, o + 3), [0, 0, 0]);
            } else {
              expect(cov.sublist(o, o + 3), src.sublist(o, o + 3));
            }
            for (var ch = 0; ch < 3; ch++) {
              final e = m == 1.0
                  ? black[o + ch]
                  : (m == 0.0 ? 0 : encodeBt709(decodeBt709(black[o + ch]) * m));
              expect((bc[o + ch] - e).abs(), lessThanOrEqualTo(1), reason: 'bc $x,$y');
            }
            expect(bc[o + 3], 255);
          }
        }
      }
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear scaled).
      final scaledG36 = applyTransformedClipMaskToCoverageLayer(
          rgba: src, width: w, height: h, maskGray: Uint8List(8 * h),
          maskWidth: 8, maskHeight: h, transform: t, invert: false);
      expect(scaledG36, orderedEquals(Uint8List(w * h * 4)));
      for (final f in [
        () => applyTransformedClipMaskToBlackComposite(
            rgba: black, width: w, height: h, maskGray: Uint8List(w * h - 1),
            maskWidth: w, maskHeight: h, transform: t, invert: false),
        () => applyTransformedClipMaskToCoverageLayer(
            rgba: src.sublist(0, 10), width: w, height: h, maskGray: grad,
            maskWidth: w, maskHeight: h, transform: t, invert: false),
      ]) {
        expect(f, _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      }
    });
  });
}
