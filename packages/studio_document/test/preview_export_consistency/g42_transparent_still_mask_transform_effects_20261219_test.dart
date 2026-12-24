import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G42 document-layer tests (D1-D5): transparent still (G27 / G29 / G31
/// subset) + non-identity, invertible, static mask.transform + same-clip
/// non-identity static crop / transform2d / colorBasic (outside transition
/// windows). New pure-Dart pixel function in
/// s5_still_alpha_mask_transform_effects.dart.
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

Map<String, dynamic> _asStill(Map<String, dynamic> d) {
  final assetId = (_clip(d)['source'] as Map)['id'];
  final asset =
      (d['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId);
  asset['kind'] = 'image';
  return d;
}

Map<String, dynamic> _withMaskAndCrop(
  Map<String, dynamic> d,
  List<num> t, {
  bool invert = false,
  double cropLeft = 0.25,
}) {
  final clipId = _clipId(d);
  (d['blobs'] as List).add({
    'hash': _maskHash,
    'bytes': '100',
    'mime': 'image/png',
    'packagePath': 'assets/g26-mask.png',
    'role': 'mask',
  });
  (d['effects'] as List).addAll([
    {
      'id': 'g42-mask-1',
      'version': '1',
      'owner': {'kind': 'clip', 'id': clipId},
      'pluginVersion': '1.0.0',
      'enabled': true,
      'keyframes': <dynamic>[],
      'extensions': <String, dynamic>{},
      'type': 'mask',
      'parameters': {'blobHash': _maskHash, 'transform': t, 'invert': invert},
    },
    {
      'id': 'g42-crop-1',
      'version': '1',
      'owner': {'kind': 'clip', 'id': clipId},
      'pluginVersion': '1.0.0',
      'enabled': true,
      'keyframes': <dynamic>[],
      'extensions': <String, dynamic>{},
      'type': 'crop',
      'parameters': {
        'left': cropLeft,
        'top': 0.0,
        'right': 1.0,
        'bottom': 1.0,
      },
    },
  ]);
  (_clip(d)['effectIds'] as List).addAll(['g42-mask-1', 'g42-crop-1']);
  return d;
}

Map _maskOf(Map<String, dynamic> d) =>
    (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'mask');

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

const int _w = 16, _h = 8;

/// Straight RGBA with varying colour and a left-quarter alpha 0, middle
/// semi-transparent, right opaque.
Uint8List _still() {
  final b = Uint8List(_w * _h * 4);
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      final o = (y * _w + x) * 4;
      b[o] = (x * 37 + y * 11) % 256;
      b[o + 1] = (x * 91 + 20 + y * 5) % 256;
      b[o + 2] = (255 - x * 13 + y * 3) % 256;
      b[o + 3] = x < _w ~/ 4 ? 0 : (x < _w ~/ 2 ? 128 : 255);
    }
  }
  return b;
}

Uint8List _gray(int w, int h, int Function(int x, int y) f) => Uint8List.fromList([
      for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++) f(x, y),
    ]);

Uint8List _half() => _gray(_w, _h, (x, y) => x < _w ~/ 2 ? 0 : 255);
Uint8List _all255() => _gray(_w, _h, (x, y) => 255);
Uint8List _grad() => _gray(
      _w,
      _h,
      (x, y) => ((x * 255) ~/ (_w - 1) + (y * 3) % 17).clamp(0, 255),
    );

/// Independent inverse-mapped mask coverage oracle (G36 §3.3).
double _maskOracle(
  List<int> g,
  int mw,
  int mh,
  List<num> t,
  bool invert,
  int x,
  int y,
) {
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

/// Independent full-pipeline oracle for G42 (inverse-mapped mask * still alpha
/// in source coords -> crop -> transform2d bilinear BT.709 -> colorBasic).
Uint8List _fullOracle({
  required Uint8List rgba,
  required int w,
  required int h,
  required Uint8List maskGray,
  required List<num> maskTransform,
  required bool invert,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
}) {
  final tx = transform2d?['translateX'] ?? 0.0;
  final ty = transform2d?['translateY'] ?? 0.0;
  final sx = transform2d?['scaleX'] ?? 1.0;
  final sy = transform2d?['scaleY'] ?? 1.0;
  final deg = transform2d?['rotationDeg'] ?? 0.0;
  final ax = (transform2d?['anchorX'] ?? 0.5) * w;
  final ay = (transform2d?['anchorY'] ?? 0.5) * h;
  final crop = rasterEffects?['crop'];
  final cl = (crop?['left'] ?? 0.0) * w;
  final ct = (crop?['top'] ?? 0.0) * h;
  final cr = (crop?['right'] ?? 1.0) * w;
  final cb = (crop?['bottom'] ?? 1.0) * h;
  final hasCrop = (crop?['left'] ?? 0.0) != 0.0 ||
      (crop?['top'] ?? 0.0) != 0.0 ||
      (crop?['right'] ?? 1.0) != 1.0 ||
      (crop?['bottom'] ?? 1.0) != 1.0;
  final color = rasterEffects?['colorBasic'];
  final expStops = color?['exposureStops'] ?? 0.0;
  final contrast = color?['contrast'] ?? 1.0;
  final sat = color?['saturation'] ?? 1.0;
  final hasColor = expStops != 0.0 || contrast != 1.0 || sat != 1.0;
  final transformed =
      tx != 0.0 || ty != 0.0 || sx != 1.0 || sy != 1.0 || deg != 0.0;
  final angle = deg.remainder(360.0) * math.pi / 180.0;
  final cosA = math.cos(angle), sinA = math.sin(angle);
  final exposure = hasColor ? math.pow(2.0, expStops).toDouble() : 1.0;

  double cropCov(int px, int py) {
    if (px < 0 || py < 0 || px >= w || py >= h) return 0.0;
    if (!hasCrop) return 1.0;
    final cx = math.max(0.0, math.min(px + 1.0, cr) - math.max(px.toDouble(), cl));
    if (cx == 0.0) return 0.0;
    final cy = math.max(0.0, math.min(py + 1.0, cb) - math.max(py.toDouble(), ct));
    return cx * cy;
  }

  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final double u, v;
      if (transformed) {
        final dx = x + 0.5 - tx - ax;
        final dy = y + 0.5 - ty - ay;
        u = (cosA * dx + sinA * dy) / sx + ax - 0.5;
        v = (-sinA * dx + cosA * dy) / sy + ay - 0.5;
      } else {
        u = x.toDouble();
        v = y.toDouble();
      }
      var rAcc = 0.0, gAcc = 0.0, bAcc = 0.0, aAcc = 0.0;
      if (u > -1.0 && v > -1.0 && u < w && v < h) {
        final ix = u.floor(), iy = v.floor();
        final fx = u - ix, fy = v - iy;
        for (var j = 0; j < 2; j++) {
          final wy = j == 1 ? fy : 1.0 - fy;
          if (wy == 0.0) continue;
          final py = iy + j;
          for (var i = 0; i < 2; i++) {
            final wx = i == 1 ? fx : 1.0 - fx;
            if (wx == 0.0) continue;
            final px = ix + i;
            final cov = cropCov(px, py);
            if (cov == 0.0) continue;
            final off = (py * w + px) * 4;
            final srcA = rgba[off + 3];
            if (srcA == 0) continue;
            final m = _maskOracle(maskGray, w, h, maskTransform, invert, px, py);
            if (m == 0.0) continue;
            final wt = cov * wx * wy * (srcA / 255.0) * m;
            aAcc += wt;
            rAcc += decodeBt709(rgba[off]) * wt;
            gAcc += decodeBt709(rgba[off + 1]) * wt;
            bAcc += decodeBt709(rgba[off + 2]) * wt;
          }
        }
      }
      if (aAcc > 0.0) {
        final cA = (aAcc * 255.0).round().clamp(0, 255);
        if (cA == 0) continue;
        var r = rAcc / aAcc, g = gAcc / aAcc, b = bAcc / aAcc;
        if (hasColor) {
          r = (r * exposure - 0.18) * contrast + 0.18;
          g = (g * exposure - 0.18) * contrast + 0.18;
          b = (b * exposure - 0.18) * contrast + 0.18;
          final luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
          r = luma + sat * (r - luma);
          g = luma + sat * (g - luma);
          b = luma + sat * (b - luma);
        }
        final at = (y * w + x) * 4;
        out[at] = encodeBt709(r);
        out[at + 1] = encodeBt709(g);
        out[at + 2] = encodeBt709(b);
        out[at + 3] = cA;
      }
    }
  }
  return out;
}

void main() {
  final still = _still();
  final half = _half();
  final all255 = _all255();
  final grad = _grad();
  const id = <num>[1, 0, 0, 1, 0, 0];
  const tr = <num>[1, 0, 0, 1, 4, 0];
  const rot30 = <num>[0.8660254, 0.5, -0.5, 0.8660254, 2, -1];
  const shear = <num>[1, 0.25, 0.5, 1, 0, 0];
  const scale2 = <num>[2, 0, 0, 2, 0, 0];

  group('PEC G42 transparent still + non-identity mask.transform + same-clip effects document layer (D1-D5)', () {
    test('D1: transparent still project + non-identity mask.transform + non-identity crop: G38 spec admitted; active & skippable true; clipMaskSpec / clipMaskTransformSpec refuse', () {
      for (final t in <List<num>>[tr, scale2, rot30, shear, [0.5, 0, 0, 0.5, 0, 0]]) {
        final d = _asStill(_withMaskAndCrop(_base(), t));
        final cid = _clipId(d);
        final spec = clipMaskTransformWithSameClipEffectsSpec(d, cid);
        expect(spec, isNotNull, reason: '$t');
        expect(spec!.blobHash, _maskHash);
        expect(spec.transform, t.map((v) => v.toDouble()).toList());
        expect(clipMaskSameClipEffectsActive(d, cid), isTrue, reason: '$t');
        expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue, reason: '$t');
        expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: '$t');
        expect(() => clipMaskTransformSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: '$t');
      }
    });

    test('D2: degenerations: identity maskTransform == G35 byte-for-byte; all-255 non-inverted == G33 byte-for-byte; integer translation [1,0,0,1,4,0] + crop == shifted-mask G35', () {
      const tf = {'translateX': 1.5, 'translateY': -0.5, 'scaleX': 0.8, 'scaleY': 0.9, 'rotationDeg': 15.0};
      const fx = {
        'crop': {'left': 0.25, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
        'colorBasic': {'exposureStops': 0.5, 'contrast': 1.15, 'saturation': 0.85},
      };

      // 1. Identity maskTransform == G35 byte-for-byte.
      for (final invert in [false, true]) {
        for (final mask in [half, grad]) {
          final g42 = resampleStillAlphaTransformedMaskWithEffects(
            rgba: still, width: _w, height: _h,
            maskGray: mask, maskWidth: _w, maskHeight: _h,
            maskTransform: id, invert: invert,
            transform2d: tf, rasterEffects: fx,
          );
          final g35 = resampleStillAlphaMaskWithEffects(
            rgba: still, width: _w, height: _h,
            maskGray: mask, maskWidth: _w, maskHeight: _h,
            invert: invert, transform2d: tf, rasterEffects: fx,
          );
          expect(_eq(g42, g35), isTrue, reason: 'identity mt == G35 invert=$invert');
        }
      }

      // 2. All-255 non-inverted mask with non-identity transform that maps
      // every source pixel centre strictly inside [0.5, w-0.5] x [0.5, h-0.5]
      // (avoiding out-of-mask zero border falloff at x=0,y=0) == G33 byte-for-byte.
      final g42All = resampleStillAlphaTransformedMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: all255, maskWidth: _w, maskHeight: _h,
        maskTransform: const <num>[2, 0, 0, 2, -2, -2], invert: false,
        transform2d: tf, rasterEffects: fx,
      );
      final g33 = resampleStillAlphaWithEffects(
        rgba: still, width: _w, height: _h,
        transform2d: tf, rasterEffects: fx,
      );
      expect(_eq(g42All, g33), isTrue, reason: 'all-255 inside mask == G33');

      // 3. Integer translation [1,0,0,1,4,0] + crop == G35 with shifted mask.
      final shiftedHalf = _gray(_w, _h, (x, y) => x < 4 ? 0 : half[y * _w + (x - 4)]);
      const cropOnly = {
        'crop': {'left': 0.25, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
      };
      final g42Shift = resampleStillAlphaTransformedMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: half, maskWidth: _w, maskHeight: _h,
        maskTransform: tr, invert: false,
        rasterEffects: cropOnly,
      );
      final g35Shift = resampleStillAlphaMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: shiftedHalf, maskWidth: _w, maskHeight: _h,
        invert: false, rasterEffects: cropOnly,
      );
      expect(_eq(g42Shift, g35Shift), isTrue, reason: 'integer translate + crop == shifted G35');
    });

    test('D3: scale / rot30 / shear mask.transform + transform2d rot/translate + colorBasic match independent inverse-map oracle; invert and zero-coverage clearing', () {
      const tf = {'translateX': 1.0, 'translateY': -1.0, 'scaleX': 0.75, 'scaleY': 0.75, 'rotationDeg': 20.0};
      const fx = {
        'crop': {'left': 0.125, 'top': 0.0, 'right': 0.9375, 'bottom': 1.0},
        'colorBasic': {'exposureStops': 0.75, 'contrast': 1.2, 'saturation': 1.1},
      };
      for (final mt in <List<num>>[scale2, rot30, shear, [0.5, 0, 0, 0.5, 1, 1]]) {
        for (final invert in [false, true]) {
          for (final mask in [half, grad]) {
            final got = resampleStillAlphaTransformedMaskWithEffects(
              rgba: still, width: _w, height: _h,
              maskGray: mask, maskWidth: _w, maskHeight: _h,
              maskTransform: mt, invert: invert,
              transform2d: tf, rasterEffects: fx,
            );
            final expected = _fullOracle(
              rgba: still, w: _w, h: _h,
              maskGray: mask, maskTransform: mt, invert: invert,
              transform2d: tf, rasterEffects: fx,
            );
            expect(_eq(got, expected), isTrue, reason: 'mt=$mt invert=$invert');
            for (var i = 0; i < _w * _h; i++) {
              final o = i * 4;
              if (got[o + 3] == 0) {
                expect([got[o], got[o + 1], got[o + 2]], [0, 0, 0],
                    reason: 'cleared RGB when C==0');
              }
            }
          }
        }
      }
      // Without transform2d, pixels where A == 0 or m == 0 must have C == 0.
      const colorOnly = {
        'colorBasic': {'exposureStops': 0.5, 'contrast': 1.0, 'saturation': 1.0},
      };
      final got = resampleStillAlphaTransformedMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: half, maskWidth: _w, maskHeight: _h,
        maskTransform: tr, invert: false,
        rasterEffects: colorOnly,
      );
      for (var y = 0; y < _h; y++) {
        for (var x = 0; x < _w; x++) {
          final o = (y * _w + x) * 4;
          final srcA = still[o + 3];
          final m = _maskOracle(half, _w, _h, tr, false, x, y);
          if (srcA == 0 || m == 0.0) {
            expect(got.sublist(o, o + 4), [0, 0, 0, 0], reason: 'zero at ($x,$y)');
          }
        }
      }
    });

    test('D4: identity geometry & color + non-identity maskTransform == G40 coverage & black-composite byte-for-byte', () {
      for (final mt in <List<num>>[tr, scale2, rot30, shear]) {
        for (final invert in [false, true]) {
          final covG42 = resampleStillAlphaTransformedMaskWithEffects(
            rgba: still, width: _w, height: _h,
            maskGray: grad, maskWidth: _w, maskHeight: _h,
            maskTransform: mt, invert: invert,
          );
          final covG40 = composeStillAlphaTransformedMaskCoverageLayer(
            rgba: still, width: _w, height: _h,
            maskGray: grad, maskWidth: _w, maskHeight: _h,
            transform: mt, invert: invert,
          );
          expect(_eq(covG42, covG40), isTrue, reason: 'coverage == G40 mt=$mt invert=$invert');

          // Half mask + integer translation: m in {0, 1}, so C = A*m is exact
          // and black-composite matches G40 byte-for-byte.
          if (identical(mt, tr)) {
            final covHalf = resampleStillAlphaTransformedMaskWithEffects(
              rgba: still, width: _w, height: _h,
              maskGray: half, maskWidth: _w, maskHeight: _h,
              maskTransform: mt, invert: invert,
            );
            for (final opQ16 in [65536, 32768, 0]) {
              final blkG42 = composeStillAlphaBlackComposite(
                rgba: covHalf, width: _w, height: _h, opacityQ16: opQ16,
              );
              final blkG40 = composeStillAlphaTransformedMaskBlackComposite(
                rgba: still, width: _w, height: _h,
                maskGray: half, maskWidth: _w, maskHeight: _h,
                transform: mt, opacityQ16: opQ16, invert: invert,
              );
              expect(_eq(blkG42, blkG40), isTrue,
                  reason: 'half+tr black == G40 byte-for-byte invert=$invert op=$opQ16');
            }
          }
          // Gradient mask: coverage is byte-identical; black-composite differs
          // by at most 1/255 because G42/G35 quantizes coverage C = round(A*m)
          // before composeStillAlphaBlackComposite while G40 uses unquantized (A/255)*m.
          for (final opQ16 in [65536, 32768, 0]) {
            final blkG42 = composeStillAlphaBlackComposite(
              rgba: covG42, width: _w, height: _h, opacityQ16: opQ16,
            );
            final blkG40 = composeStillAlphaTransformedMaskBlackComposite(
              rgba: still, width: _w, height: _h,
              maskGray: grad, maskWidth: _w, maskHeight: _h,
              transform: mt, opacityQ16: opQ16, invert: invert,
            );
            var maxDiff = 0;
            for (var i = 0; i < blkG42.length; i++) {
              final d = (blkG42[i] - blkG40[i]).abs();
              if (d > maxDiff) maxDiff = d;
            }
            // Also verify byte-identical black composite when both start from coverage layer.
            final blkFromCov40 = composeStillAlphaBlackComposite(
              rgba: covG40, width: _w, height: _h, opacityQ16: opQ16,
            );
            expect(_eq(blkG42, blkFromCov40), isTrue,
                reason: 'black(covG42) == black(covG40) byte-for-byte');
            // Relative to G40 unquantized (A/255)*m black composite, BT.709 dark-end
            // slope (4.5x) on 0.5/255 coverage quantization yields maxDiff <= 2.
            expect(maxDiff, lessThanOrEqualTo(2),
                reason: 'grad black vs G40 unquantized maxDiff=$maxDiff mt=$mt invert=$invert op=$opQ16');
          }
        }
      }
    });

    test('D5: invalid dimensions / buffer lengths / maskTransform length != 6 / non-finite / singular -> UNSUPPORTED_EDIT_TECHNIQUE', () {
      expect(
        () => resampleStillAlphaTransformedMaskWithEffects(
          rgba: Uint8List(10), width: _w, height: _h,
          maskGray: half, maskWidth: _w, maskHeight: _h, maskTransform: tr,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => resampleStillAlphaTransformedMaskWithEffects(
          rgba: still, width: 0, height: _h,
          maskGray: half, maskWidth: 0, maskHeight: _h, maskTransform: tr,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear scaled).
      final scaledG42 = resampleStillAlphaTransformedMaskWithEffects(
        rgba: still, width: _w, height: _h,
        maskGray: Uint8List(4 * 4), maskWidth: 4, maskHeight: 4, maskTransform: tr,
      );
      expect(scaledG42, orderedEquals(Uint8List(_w * _h * 4)));
      expect(
        () => resampleStillAlphaTransformedMaskWithEffects(
          rgba: still, width: _w, height: _h,
          maskGray: Uint8List(10), maskWidth: _w, maskHeight: _h, maskTransform: tr,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      for (final bad in <List<num>>[
        [1, 0, 0, 1, 0],
        [1, 0, 0, 1, 0, 0, 0],
        [double.nan, 0, 0, 1, 0, 0],
        [double.infinity, 0, 0, 1, 0, 0],
        [1, 2, 2, 4, 0, 0],
        [0, 0, 0, 0, 0, 0],
      ]) {
        expect(
          () => resampleStillAlphaTransformedMaskWithEffects(
            rgba: still, width: _w, height: _h,
            maskGray: half, maskWidth: _w, maskHeight: _h, maskTransform: bad,
          ),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: 'bad=$bad',
        );
      }
    });
  });
}
