import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G33 document-layer tests (D1-D6): still-image self alpha with
/// non-identity crop / colorBasic / transform2d admission and pure-Dart
/// premultiplied resampling.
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

String _assetId(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0]['source']['id'] as String;

Map<String, dynamic> _asImage(Map<String, dynamic> d) {
  for (final a in d['assets'] as List) {
    if ((a as Map)['id'] == _assetId(d)) {
      a['kind'] = 'image';
      a['streams'] = <dynamic>[];
    }
  }
  return d;
}

Map<String, dynamic> _withMask(Map<String, dynamic> d) {
  final clipId = _clipId(d);
  (d['blobs'] as List).add({
    'hash': _maskHash,
    'bytes': '100',
    'mime': 'image/png',
    'packagePath': 'assets/g26-mask.png',
    'role': 'mask',
  });
  (d['effects'] as List).add({
    'id': 'g26-mask-1',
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
  });
  (d['sequences'][0]['tracks'][0]['items'][0]['effectIds'] as List)
      .add('g26-mask-1');
  return d;
}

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

void main() {
  test('D1: image asset with non-identity transform2d/crop/colorBasic is eligible; video is not', () {
    final img = _asImage(_base());
    final c = _clipId(img), a = _assetId(img);
    final tf = {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5};
    final crop = {'crop': {...identityCrop, 'left': 0.25}};
    final color = {'colorBasic': {...identityColorBasic, 'exposureStops': 1.0}};

    expect(
      stillImageAlphaEffectsEligible(
        project: img,
        clipId: c,
        assetId: a,
        transform2d: tf,
      ),
      isTrue,
    );
    expect(
      stillImageAlphaEffectsEligible(
        project: img,
        clipId: c,
        assetId: a,
        rasterEffects: crop,
      ),
      isTrue,
    );
    expect(
      stillImageAlphaEffectsEligible(
        project: img,
        clipId: c,
        assetId: a,
        rasterEffects: color,
      ),
      isTrue,
    );
    expect(
      stillImageAlphaEffectsEligible(
        project: img,
        clipId: c,
        assetId: a,
        transform2d: tf,
        rasterEffects: {...crop, ...color},
      ),
      isTrue,
    );

    final vid = _base();
    expect(
      stillImageAlphaEffectsEligible(
        project: vid,
        clipId: _clipId(vid),
        assetId: _assetId(vid),
        transform2d: tf,
      ),
      isFalse,
    );
  });

  test('D2: no effects, transition window, or G26 mask -> not eligible', () {
    final img = _asImage(_base());
    final c = _clipId(img), a = _assetId(img);
    final tf = {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5};

    // Both transform2d and rasterEffects null -> belongs to G27, not G33.
    expect(
      stillImageAlphaEffectsEligible(
        project: img,
        clipId: c,
        assetId: a,
      ),
      isFalse,
    );
    // Transition window -> false.
    expect(
      stillImageAlphaEffectsEligible(
        project: img,
        clipId: c,
        assetId: a,
        transform2d: tf,
        inTransitionWindow: true,
      ),
      isFalse,
    );
    // With G26 mask -> false (G28 fail-closed boundary preserved).
    final masked = _withMask(_asImage(_base()));
    expect(
      stillImageAlphaEffectsEligible(
        project: masked,
        clipId: _clipId(masked),
        assetId: _assetId(masked),
        transform2d: tf,
      ),
      isFalse,
    );
  });

  test('D3: identity resampling equals input straight RGBA with A=0 RGB cleared', () {
    final src = _fill(4, 2, (x, y) {
      if (x == 0) return [230, 40, 60, 0];
      if (x == 1) return [230, 40, 60, 128];
      return [20 + x * 30, 80 + y * 40, 190, 255];
    });
    final out = resampleStillAlphaWithEffects(
      rgba: src,
      width: 4,
      height: 2,
      transform2d: identityTransform2d,
      rasterEffects: {
        'crop': identityCrop,
        'colorBasic': identityColorBasic,
      },
    );
    for (var y = 0; y < 2; y++) {
      for (var x = 0; x < 4; x++) {
        final p = _at(src, 4, x, y);
        final expected = p[3] == 0 ? [0, 0, 0, 0] : p;
        expect(_at(out, 4, x, y), expected, reason: 'pixel ($x,$y)');
      }
    }
  });

  test('D4: opaque input with scale 0.5 / crop / colorBasic matches hand calculation', () {
    // 8x4 opaque [120, 160, 200, 255]
    final src = _fill(8, 4, (x, y) => [120, 160, 200, 255]);

    // Scale 0.5 around center (anchor 0.5, 0.5): covered region is x in [2, 6), y in [1, 3)
    final scaled = resampleStillAlphaWithEffects(
      rgba: src,
      width: 8,
      height: 4,
      transform2d: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5},
    );
    expect(_at(scaled, 8, 0, 0), [0, 0, 0, 0]);
    expect(_at(scaled, 8, 7, 3), [0, 0, 0, 0]);
    expect(_at(scaled, 8, 3, 1), [120, 160, 200, 255]);
    expect(_at(scaled, 8, 4, 2), [120, 160, 200, 255]);

    // Crop left 0.25 -> x < 2 cropped (cov 0), x >= 2 full (cov 1)
    final cropped = resampleStillAlphaWithEffects(
      rgba: src,
      width: 8,
      height: 4,
      rasterEffects: {'crop': {...identityCrop, 'left': 0.25}},
    );
    expect(_at(cropped, 8, 0, 1), [0, 0, 0, 0]);
    expect(_at(cropped, 8, 1, 1), [0, 0, 0, 0]);
    expect(_at(cropped, 8, 2, 1), [120, 160, 200, 255]);

    // ColorBasic: exposureStops +1, contrast 1.2, saturation 0.5
    final colored = resampleStillAlphaWithEffects(
      rgba: src,
      width: 8,
      height: 4,
      rasterEffects: {
        'colorBasic': {
          'exposureStops': 1.0,
          'contrast': 1.2,
          'saturation': 0.5,
        },
      },
    );
    final e = math.pow(2.0, 1.0).toDouble();
    final r0 = (_dec(120) * e - 0.18) * 1.2 + 0.18;
    final g0 = (_dec(160) * e - 0.18) * 1.2 + 0.18;
    final b0 = (_dec(200) * e - 0.18) * 1.2 + 0.18;
    final luma = 0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0;
    final expRgb = [
      _enc(luma + 0.5 * (r0 - luma)),
      _enc(luma + 0.5 * (g0 - luma)),
      _enc(luma + 0.5 * (b0 - luma)),
      255,
    ];
    expect(_at(colored, 8, 4, 2), expRgb);
  });

  test('D5: left-transparent right-opaque with scale 0.5 and crop left 0.25', () {
    // 16x8: left half [230, 40, 60, 0], right half [230, 40, 60, 255]
    final src = _fill(16, 8, (x, y) => [230, 40, 60, x < 8 ? 0 : 255]);

    // Scale 0.5 around center (8, 4):
    // output x in [4, 8) maps to source u in [0, 8) (transparent) -> C=0, RGB cleared
    // output x in [8, 12) maps to source u in [8, 16) (opaque) -> [230, 40, 60, 255]
    final scaled = resampleStillAlphaWithEffects(
      rgba: src,
      width: 16,
      height: 8,
      transform2d: {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5},
    );
    for (final x in [4, 5, 6]) {
      expect(_at(scaled, 16, x, 4), [0, 0, 0, 0], reason: 'transparent scaled x=$x');
    }
    for (final x in [9, 10, 11]) {
      expect(_at(scaled, 16, x, 4), [230, 40, 60, 255], reason: 'opaque scaled x=$x');
    }
    // Outside transform bounds
    expect(_at(scaled, 16, 0, 0), [0, 0, 0, 0]);
    expect(_at(scaled, 16, 15, 7), [0, 0, 0, 0]);

    // Crop left 0.25 -> x in [0, 4) cropped (C=0), x in [4, 8) retained transparent (C=0), x in [8, 16) opaque
    final cropped = resampleStillAlphaWithEffects(
      rgba: src,
      width: 16,
      height: 8,
      rasterEffects: {'crop': {...identityCrop, 'left': 0.25}},
    );
    for (final x in [0, 1, 2, 3, 4, 5, 6, 7]) {
      expect(_at(cropped, 16, x, 4), [0, 0, 0, 0], reason: 'crop/transparent x=$x');
    }
    for (final x in [8, 12, 15]) {
      expect(_at(cropped, 16, x, 4), [230, 40, 60, 255], reason: 'opaque x=$x');
    }
  });

  test('D6: invalid dimensions or mismatched buffer length -> UNSUPPORTED_EDIT_TECHNIQUE', () {
    expect(
      () => resampleStillAlphaWithEffects(
        rgba: Uint8List(4),
        width: 0,
        height: 1,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => resampleStillAlphaWithEffects(
        rgba: Uint8List(4),
        width: 1,
        height: 0,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => resampleStillAlphaWithEffects(
        rgba: Uint8List(3),
        width: 1,
        height: 1,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });
}
