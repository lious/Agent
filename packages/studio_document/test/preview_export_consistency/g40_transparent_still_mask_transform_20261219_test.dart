import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G40 document-layer tests (D1-D5): transparent still (G27 / G29 / G31
/// subset) + non-identity, invertible, static mask.transform, same-clip
/// effects identity / absent. New pure-Dart pixel functions in
/// s5_still_alpha_mask_transform.dart.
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

Map<String, dynamic> _withMask(Map<String, dynamic> d, List<num> t,
    {bool invert = false}) {
  final clipId = _clipId(d);
  (d['blobs'] as List).add({
    'hash': _maskHash,
    'bytes': '100',
    'mime': 'image/png',
    'packagePath': 'assets/g26-mask.png',
    'role': 'mask',
  });
  (d['effects'] as List).add({
    'id': 'g40-mask-1',
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': 'mask',
    'parameters': {'blobHash': _maskHash, 'transform': t, 'invert': invert},
  });
  (_clip(d)['effectIds'] as List).add('g40-mask-1');
  return d;
}

Map _maskOf(Map<String, dynamic> d) =>
    (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'mask');

/// Make the first clip's asset a transparent PNG still at document level.
Map<String, dynamic> _asStill(Map<String, dynamic> d) {
  final assetId = (_clip(d)['source'] as Map)['id'];
  final asset =
      (d['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId);
  asset['kind'] = 'image';
  return d;
}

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

Uint8List _gray(int w, int h, int Function(int x, int y) f) =>
    Uint8List.fromList([for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) f(x, y)]);

Uint8List _half() => _gray(_w, _h, (x, y) => x < _w ~/ 2 ? 0 : 255);
Uint8List _grad() => _gray(_w, _h, (x, y) => (x * 255) ~/ (_w - 1) + (y * 3) % 17 > 255 ? 255 : (x * 255) ~/ (_w - 1) + (y * 3) % 17);

/// Independent oracle: inverse-mapped bilinear sampling per G36 §3.3.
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
  final m = (val / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - m : m;
}

void main() {
  final still = _still();
  final half = _half();
  final grad = _grad();
  const tr = <num>[1, 0, 0, 1, 3, 0];
  const rot = <num>[0.8660254, 0.5, -0.5, 0.8660254, 2, -1];
  const shear = <num>[1, 0.25, 0.5, 1, 0, 0];
  const scale = <num>[2, 0, 0, 2, 0, 0];

  group('PEC G40 transparent still + non-identity mask.transform document layer (D1-D5)', () {
    test('D1: transparent still project + non-identity invertible static mask.transform: clipMaskTransformSpec returns spec; isSkippableClipMask true; clipMaskSpec still refuses', () {
      for (final t in <List<num>>[tr, scale, rot, shear, [0.5, 0, 0, 0.5, 0, 0]]) {
        final d = _asStill(_withMask(_base(), t));
        final cid = _clipId(d);
        final spec = clipMaskTransformSpec(d, cid);
        expect(spec, isNotNull, reason: '$t');
        expect(spec!.blobHash, _maskHash);
        expect(spec.transform, t.map((v) => v.toDouble()).toList());
        expect(isSkippableClipMask(d, _clip(d), _maskOf(d)), isTrue, reason: '$t');
        expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: '$t');
      }
    });

    test('D2: coverage C-prime = round(A * m); C-prime == 0 clears RGB; integer translation == G28 with shifted mask', () {
      for (final t in <List<num>>[tr, scale, rot, shear, [0.5, 0, 0, 0.5, 0, 0]]) {
        for (final invert in [false, true]) {
          for (final mask in [half, grad]) {
            final out = composeStillAlphaTransformedMaskCoverageLayer(
              rgba: still, width: _w, height: _h,
              maskGray: mask, maskWidth: _w, maskHeight: _h,
              transform: t, invert: invert,
            );
            for (var y = 0; y < _h; y++) {
              for (var x = 0; x < _w; x++) {
                final o = (y * _w + x) * 4;
                final m = _oracle(mask, _w, _h, t, invert, x, y);
                final c = (still[o + 3] * m).round().clamp(0, 255);
                expect(out[o + 3], c, reason: 'alpha t=$t inv=$invert ($x,$y)');
                if (c == 0) {
                  expect(out.sublist(o, o + 3), [0, 0, 0], reason: 'cleared ($x,$y)');
                } else {
                  expect(out.sublist(o, o + 3), still.sublist(o, o + 3), reason: 'rgb ($x,$y)');
                }
              }
            }
          }
        }
      }
      // Integer translation [1,0,0,1,3,0] on half mask == G28 with mask shifted right by 3 (0 outside).
      for (final invert in [false, true]) {
        final shifted = _gray(_w, _h, (x, y) {
          final sx = x - 3;
          if (sx < 0 || sx >= _w) return 0;
          return sx < _w ~/ 2 ? 0 : 255;
        });
        final got = composeStillAlphaTransformedMaskCoverageLayer(
          rgba: still, width: _w, height: _h,
          maskGray: half, maskWidth: _w, maskHeight: _h,
          transform: tr, invert: invert,
        );
        final want = composeStillAlphaMaskCoverageLayer(
          rgba: still, width: _w, height: _h,
          maskGray: shifted, maskWidth: _w, maskHeight: _h, invert: invert,
        );
        expect(_eq(got, want), isTrue, reason: 'translated coverage == shifted G28 invert=$invert');
      }
    });

    test('D3: black composite a_eff = (A/255) * m * opacity; opacity once; alpha output 255', () {
      for (final t in <List<num>>[tr, scale, rot, shear]) {
        for (final invert in [false, true]) {
          for (final op in [65536, 32768, 0]) {
            final out = composeStillAlphaTransformedMaskBlackComposite(
              rgba: still, width: _w, height: _h,
              maskGray: grad, maskWidth: _w, maskHeight: _h,
              transform: t, opacityQ16: op, invert: invert,
            );
            for (var y = 0; y < _h; y++) {
              for (var x = 0; x < _w; x++) {
                final o = (y * _w + x) * 4;
                final m = _oracle(grad, _w, _h, t, invert, x, y);
                final aEff = (still[o + 3] / 255) * m * (op / 65536);
                expect(out[o + 3], 255, reason: 'alpha out ($x,$y)');
                for (var ch = 0; ch < 3; ch++) {
                  final want = aEff == 0 ? 0 : encodeBt709(decodeBt709(still[o + ch]) * aEff);
                  expect((out[o + ch] - want).abs(), lessThanOrEqualTo(0),
                      reason: 'ch$ch t=$t inv=$invert op=$op ($x,$y)');
                }
              }
            }
          }
        }
      }
    });

    test('D4: degeneracy: identity transform == G28 byte-for-byte; A == 255 coverage == applyTransformedClipMaskToCoverageLayer; invert correct', () {
      const id = <num>[1, 0, 0, 1, 0, 0];
      for (final invert in [false, true]) {
        for (final mask in [half, grad]) {
          final cov = composeStillAlphaTransformedMaskCoverageLayer(
            rgba: still, width: _w, height: _h,
            maskGray: mask, maskWidth: _w, maskHeight: _h,
            transform: id, invert: invert,
          );
          final g28 = composeStillAlphaMaskCoverageLayer(
            rgba: still, width: _w, height: _h,
            maskGray: mask, maskWidth: _w, maskHeight: _h, invert: invert,
          );
          expect(_eq(cov, g28), isTrue, reason: 'identity coverage == G28 inv=$invert');
          for (final op in [65536, 32768]) {
            final bc = composeStillAlphaTransformedMaskBlackComposite(
              rgba: still, width: _w, height: _h,
              maskGray: mask, maskWidth: _w, maskHeight: _h,
              transform: id, opacityQ16: op, invert: invert,
            );
            final g28b = composeStillAlphaMaskBlackComposite(
              rgba: still, width: _w, height: _h,
              maskGray: mask, maskWidth: _w, maskHeight: _h,
              opacityQ16: op, invert: invert,
            );
            expect(_eq(bc, g28b), isTrue, reason: 'identity black == G28 inv=$invert op=$op');
          }
        }
      }
      final opaque = Uint8List.fromList(still);
      for (var i = 0; i < _w * _h; i++) {
        opaque[i * 4 + 3] = 255;
      }
      for (final t in <List<num>>[tr, scale, rot, shear]) {
        for (final invert in [false, true]) {
          final got = composeStillAlphaTransformedMaskCoverageLayer(
            rgba: opaque, width: _w, height: _h,
            maskGray: grad, maskWidth: _w, maskHeight: _h,
            transform: t, invert: invert,
          );
          final want = applyTransformedClipMaskToCoverageLayer(
            rgba: opaque, width: _w, height: _h,
            maskGray: grad, maskWidth: _w, maskHeight: _h,
            transform: t, invert: invert,
          );
          expect(_eq(got, want), isTrue, reason: 'A==255 coverage == G36 t=$t inv=$invert');
        }
      }
      // invert: full-255 mask inverted -> fully transparent (coverage 0).
      final full = _gray(_w, _h, (x, y) => 255);
      final inv = composeStillAlphaTransformedMaskCoverageLayer(
        rgba: still, width: _w, height: _h,
        maskGray: full, maskWidth: _w, maskHeight: _h,
        transform: tr, invert: true,
      );
      expect(inv.every((v) => v == 0), isTrue, reason: 'invert of full mask clears all');
      final plain = composeStillAlphaTransformedMaskCoverageLayer(
        rgba: still, width: _w, height: _h,
        maskGray: full, maskWidth: _w, maskHeight: _h,
        transform: tr,
      );
      // m == 1 inside the mapped range; pixels mapping outside the mask get 0.
      for (var y = 0; y < _h; y++) {
        for (var x = 3; x < _w; x++) {
          final o = (y * _w + x) * 4;
          expect(plain[o + 3], still[o + 3], reason: 'full mask keeps A ($x,$y)');
        }
      }
    });

    test('D5: input checks: mask size mismatch and buffer length mismatch refused with UNSUPPORTED_EDIT_TECHNIQUE', () {
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear scaled).
      final small = _gray(8, 4, (x, y) => 255);
      final scaledCov = composeStillAlphaTransformedMaskCoverageLayer(
        rgba: still, width: _w, height: _h,
        maskGray: small, maskWidth: 8, maskHeight: 4, transform: tr,
      );
      expect(scaledCov.length, still.length);
      final scaledBlk = composeStillAlphaTransformedMaskBlackComposite(
        rgba: still, width: _w, height: _h,
        maskGray: small, maskWidth: 8, maskHeight: 4,
        transform: tr, opacityQ16: 65536,
      );
      expect(scaledBlk.length, still.length);
      expect(
        () => composeStillAlphaTransformedMaskCoverageLayer(
          rgba: still.sublist(0, still.length - 4), width: _w, height: _h,
          maskGray: half, maskWidth: _w, maskHeight: _h, transform: tr,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => composeStillAlphaTransformedMaskCoverageLayer(
          rgba: still, width: _w, height: _h,
          maskGray: half.sublist(0, half.length - 1), maskWidth: _w, maskHeight: _h,
          transform: tr,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => composeStillAlphaTransformedMaskBlackComposite(
          rgba: still, width: _w, height: _h,
          maskGray: half, maskWidth: _w, maskHeight: _h,
          transform: tr, opacityQ16: 70000,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });
  });
}
