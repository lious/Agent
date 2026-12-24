import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G35 document-layer tests (D1-D6): transparent still self alpha x G26
/// clip mask in source coordinates, combined with non-identity same-clip
/// crop / colorBasic / transform2d, resampled with the G33 premultiplied
/// BT.709 math.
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
  newId: () => 'g35-edit-${_serial++}',
  nextVersion: (id) => '90',
);

Map<String, dynamic> _withMask(Map<String, dynamic> d) {
  final clipId = _clipId(d);
  final e = <String, dynamic>{
    'id': 'g35-mask-1',
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': 'mask',
    'parameters': {
      'blobHash': _maskHash,
      'transform': [1, 0, 0, 1, 0, 0],
      'invert': false,
    },
  };
  (d['blobs'] as List).add({
    'hash': _maskHash,
    'bytes': '100',
    'mime': 'image/png',
    'packagePath': 'assets/g26-mask.png',
    'role': 'mask',
  });
  (d['effects'] as List).add(e);
  (_clip(d)['effectIds'] as List).add(e['id']);
  // Transparent still: mark the clip asset as an image.
  final assetId = (_clip(d)['source'] as Map)['id'];
  for (final a in d['assets'] as List) {
    if (a is Map && a['id'] == assetId) a['kind'] = 'image';
  }
  return d;
}

Map<String, dynamic> _maskedWith(List<EditOperation> Function(String cid) ops) {
  final cid = _clipId(_base());
  var p = ProjectDocument.fromJson(_base());
  for (final op in ops(cid)) {
    p = _edit(p, op);
  }
  return _withMask(p.toJson());
}

const int _w = 64, _h = 32;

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

Uint8List _gray(int w, int h, int Function(int x, int y) fn) {
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      out[y * w + x] = fn(x, y);
    }
  }
  return out;
}

List<int> _at(Uint8List rgba, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2], rgba[o + 3]];
}

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

int _maxDiff(List<int> a, List<int> b) {
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

void main() {
  // Transparent still: left half alpha 0, right half opaque red.
  final halfAlpha = _fill(_w, _h, (x, y) => [230, 40, 60, x < _w ~/ 2 ? 0 : 255]);
  // Semi-transparent gradient alpha with varying colour.
  final gradient = _fill(
    _w,
    _h,
    (x, y) => [40 + x * 3, 200 - y * 4, 90 + (x + y) % 100, (x * 7 + y * 3) % 256],
  );
  final leftZeroMask = _gray(_w, _h, (x, y) => x < _w ~/ 2 ? 0 : 255);
  final partialMask = _gray(_w, _h, (x, y) => (x * 5 + y * 11) % 256);
  final fullMask = _gray(_w, _h, (x, y) => 255);

  group('PEC G35 transparent still + clip mask + effects document layer (D1-D6)', () {
    test('D1: transparent still + legal mask + non-identity crop/colorBasic/transform2d admitted by G34 query; clipMaskSpec still refuses', () {
      final cases = <String, List<EditOperation> Function(String)>{
        'crop': (c) => [SetClipCrop(c, {...identityCrop, 'left': 0.25})],
        'transform': (c) => [
              SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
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
        final assetId = (_clip(d)['source'] as Map)['id'] as String;
        expect(
          (d['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId)['kind'],
          'image',
        );
        final spec = clipMaskWithSameClipEffectsSpec(d, cid);
        expect(spec, isNotNull, reason: name);
        expect(spec!.blobHash, _maskHash, reason: name);
        expect(clipMaskSameClipEffectsActive(d, cid), isTrue, reason: name);
        expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: name);
      });
    });

    test('D2: all-255 mask output byte-identical to G33 resampleStillAlphaWithEffects', () {
      final variants = <String, ({Map<String, double>? tf, Map<String, Map<String, double>>? rf})>{
        'scale': (tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}, rf: null),
        'crop': (tf: null, rf: {'crop': {...identityCrop, 'left': 0.25}}),
        'exposure': (tf: null, rf: {'colorBasic': {...identityColorBasic, 'exposureStops': 1.0}}),
        'rotate': (tf: {...identityTransform2d, 'rotationDeg': 30.0}, rf: null),
        'combo': (
          tf: {...identityTransform2d, 'scaleX': 0.7, 'rotationDeg': 15.0, 'translateX': 3.0},
          rf: {
            'crop': {...identityCrop, 'left': 0.1, 'bottom': 0.9},
            'colorBasic': {'exposureStops': 0.5, 'contrast': 1.1, 'saturation': 0.8},
          },
        ),
      };
      for (final src in [halfAlpha, gradient]) {
        variants.forEach((name, v) {
          final g33 = resampleStillAlphaWithEffects(
            rgba: src,
            width: _w,
            height: _h,
            transform2d: v.tf,
            rasterEffects: v.rf,
          );
          final g35 = resampleStillAlphaMaskWithEffects(
            rgba: src,
            width: _w,
            height: _h,
            maskGray: fullMask,
            maskWidth: _w,
            maskHeight: _h,
            invert: false,
            transform2d: v.tf,
            rasterEffects: v.rf,
          );
          expect(_eq(g33, g35), isTrue, reason: name);
          // Default null mask on the G33 function stays G33.
          final g33b = resampleStillAlphaWithEffects(
            rgba: src,
            width: _w,
            height: _h,
            transform2d: v.tf,
            rasterEffects: v.rf,
            maskGray: null,
          );
          expect(_eq(g33, g33b), isTrue, reason: '$name null mask');
        });
      }
    });

    test('D3: identity effects output byte-identical to G28 composeStillAlphaMaskCoverageLayer; invert semantics', () {
      for (final src in [halfAlpha, gradient]) {
        for (final mask in [leftZeroMask, partialMask, fullMask]) {
          for (final invert in [false, true]) {
            final g28 = composeStillAlphaMaskCoverageLayer(
              rgba: src,
              width: _w,
              height: _h,
              maskGray: mask,
              maskWidth: _w,
              maskHeight: _h,
              invert: invert,
            );
            final g35 = resampleStillAlphaMaskWithEffects(
              rgba: src,
              width: _w,
              height: _h,
              maskGray: mask,
              maskWidth: _w,
              maskHeight: _h,
              invert: invert,
            );
            expect(_eq(g28, g35), isTrue, reason: 'invert=$invert');
            final g35b = resampleStillAlphaMaskWithEffects(
              rgba: src,
              width: _w,
              height: _h,
              maskGray: mask,
              maskWidth: _w,
              maskHeight: _h,
              invert: invert,
              transform2d: {...identityTransform2d},
              rasterEffects: {
                'crop': {...identityCrop},
                'colorBasic': {...identityColorBasic},
              },
            );
            expect(_eq(g28, g35b), isTrue, reason: 'explicit identity invert=$invert');
          }
        }
      }
      // invert: left 0 mask inverted keeps left half visible.
      final inv = resampleStillAlphaMaskWithEffects(
        rgba: _fill(_w, _h, (x, y) => [20, 60, 220, 255]),
        width: _w,
        height: _h,
        maskGray: leftZeroMask,
        maskWidth: _w,
        maskHeight: _h,
        invert: true,
      );
      expect(_at(inv, _w, 4, 4), [20, 60, 220, 255]);
      expect(_at(inv, _w, _w - 4, 4), [0, 0, 0, 0]);
    });

    test('D4: opaque source (A == 255) within 1 of G34 resampleMaskedSourceWithEffects coverage', () {
      final opaque = _fill(_w, _h, (x, y) => [20 + x * 2, 60 + y * 3, 220 - x, 255]);
      final variants = <String, ({Map<String, double>? tf, Map<String, Map<String, double>>? rf})>{
        'scale': (tf: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}, rf: null),
        'crop': (tf: null, rf: {'crop': {...identityCrop, 'left': 0.25}}),
        'exposure': (tf: null, rf: {'colorBasic': {...identityColorBasic, 'exposureStops': 1.0}}),
        'rotate': (tf: {...identityTransform2d, 'rotationDeg': 30.0}, rf: null),
        'combo': (
          tf: {...identityTransform2d, 'scaleX': 0.7, 'rotationDeg': 15.0},
          rf: {
            'crop': {...identityCrop, 'left': 0.1},
            'colorBasic': {'exposureStops': 0.5, 'contrast': 1.1, 'saturation': 0.8},
          },
        ),
      };
      variants.forEach((name, v) {
        for (final invert in [false, true]) {
          final g34 = resampleMaskedSourceWithEffects(
            sourceRgba: opaque,
            maskGray: partialMask,
            maskWidth: _w,
            maskHeight: _h,
            invert: invert,
            width: _w,
            height: _h,
            transform2d: v.tf,
            rasterEffects: v.rf,
            layerCoverage: true,
          );
          final g35 = resampleStillAlphaMaskWithEffects(
            rgba: opaque,
            width: _w,
            height: _h,
            maskGray: partialMask,
            maskWidth: _w,
            maskHeight: _h,
            invert: invert,
            transform2d: v.tf,
            rasterEffects: v.rf,
          );
          final d = _maxDiff(g34, g35);
          // ignore: avoid_print
          print('D4 $name invert=$invert maxChannelDiff=$d');
          expect(d, lessThanOrEqualTo(1), reason: '$name invert=$invert');
        }
      });
    });

    test('D5: still-transparent and mask boundaries follow source coordinates through crop left 0.25 and scale 0.5', () {
      // Still transparent for x < 16; mask 0 for x < 40.
      final still = _fill(_w, _h, (x, y) => [230, 40, 60, x < 16 ? 0 : 255]);
      final mask = _gray(_w, _h, (x, y) => x < 40 ? 0 : 255);
      final out = resampleStillAlphaMaskWithEffects(
        rgba: still,
        width: _w,
        height: _h,
        maskGray: mask,
        maskWidth: _w,
        maskHeight: _h,
        transform2d: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5},
        rasterEffects: {'crop': {...identityCrop, 'left': 0.25}},
      );
      final y = _h ~/ 2;
      // scale 0.5 about centre 32: output x = 32 + (u - 32) * 0.5.
      // cropped region u < 16 -> x < 24; visible only for u >= 40 -> x >= 36;
      // outside scaled source u >= 64 -> x >= 48.
      for (final x in [2, 20, 23, 26, 30, 34]) {
        expect(_at(out, _w, x, y), [0, 0, 0, 0], reason: 'hidden x=$x');
      }
      for (final x in [38, 42, 46]) {
        expect(_at(out, _w, x, y), [230, 40, 60, 255], reason: 'visible x=$x');
      }
      for (final x in [50, 60]) {
        expect(_at(out, _w, x, y), [0, 0, 0, 0], reason: 'outside x=$x');
      }
      // Effective alpha 0 clears RGB everywhere it is 0.
      for (var i = 0; i < _w * _h; i++) {
        if (out[i * 4 + 3] == 0) {
          expect([out[i * 4], out[i * 4 + 1], out[i * 4 + 2]], [0, 0, 0]);
        }
      }
    });

    test('D6: still buffer length / mask size / mask buffer length mismatch -> UNSUPPORTED_EDIT_TECHNIQUE', () {
      expect(
        () => resampleStillAlphaMaskWithEffects(
          rgba: Uint8List(10),
          width: _w,
          height: _h,
          maskGray: fullMask,
          maskWidth: _w,
          maskHeight: _h,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear clamp).
      final scaledG35 = resampleStillAlphaMaskWithEffects(
        rgba: halfAlpha,
        width: _w,
        height: _h,
        maskGray: Uint8List(_w * _h ~/ 4),
        maskWidth: _w ~/ 2,
        maskHeight: _h ~/ 2,
      );
      expect(scaledG35, orderedEquals(Uint8List(_w * _h * 4)));
      expect(
        () => resampleStillAlphaMaskWithEffects(
          rgba: halfAlpha,
          width: _w,
          height: _h,
          maskGray: Uint8List(_w * _h - 1),
          maskWidth: _w,
          maskHeight: _h,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });
  });
}
