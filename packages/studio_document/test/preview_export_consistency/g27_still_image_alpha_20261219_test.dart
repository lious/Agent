import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G27 document-layer tests (D1-D8): still-image self alpha admission and
/// pure-Dart coverage / black-composite composition.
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
  return e < 0.081 ? e / 4.5 : math.pow((e + 0.099) / 1.099, 1 / 0.45).toDouble();
}

int _enc(double l) {
  final c = l < 0 ? 0.0 : (l > 1 ? 1.0 : l);
  final v = c < 0.018 ? 4.5 * c : 1.099 * math.pow(c, 0.45).toDouble() - 0.099;
  return (v * 255.0).round().clamp(0, 255);
}

Uint8List _px(List<List<int>> pixels) =>
    Uint8List.fromList([for (final p in pixels) ...p]);

void main() {
  test('D1: image asset without transform/raster/transition/mask is eligible; video asset is not', () {
    final img = _asImage(_base());
    expect(
      stillImageAlphaEligible(
        project: img,
        clipId: _clipId(img),
        assetId: _assetId(img),
      ),
      isTrue,
    );
    final vid = _base();
    expect(
      stillImageAlphaEligible(
        project: vid,
        clipId: _clipId(vid),
        assetId: _assetId(vid),
      ),
      isFalse,
    );
  });

  test('D2: transform2d, crop/colorBasic raster effects, transition window, G26 mask -> not eligible', () {
    final img = _asImage(_base());
    final c = _clipId(img), a = _assetId(img);
    expect(
      stillImageAlphaEligible(
        project: img,
        clipId: c,
        assetId: a,
        transform2d: {...identityTransform2d, 'scaleX': 0.5},
      ),
      isFalse,
    );
    expect(
      stillImageAlphaEligible(
        project: img,
        clipId: c,
        assetId: a,
        rasterEffects: {
          'crop': {'left': 0.1, 'top': 0.0, 'right': 0.0, 'bottom': 0.0},
        },
      ),
      isFalse,
    );
    expect(
      stillImageAlphaEligible(
        project: img,
        clipId: c,
        assetId: a,
        rasterEffects: {
          'colorBasic': {'brightness': 0.1},
        },
      ),
      isFalse,
    );
    expect(
      stillImageAlphaEligible(
        project: img,
        clipId: c,
        assetId: a,
        inTransitionWindow: true,
      ),
      isFalse,
    );
    final masked = _withMask(_asImage(_base()));
    expect(
      stillImageAlphaEligible(project: masked, clipId: c, assetId: a),
      isFalse,
    );
  });

  test('D3: coverage frame keeps straight RGB/alpha; A=0 clears RGB; A=128 keeps straight RGB', () {
    final src = _px([
      [200, 100, 50, 255],
      [200, 100, 50, 0],
      [200, 100, 50, 128],
      [10, 20, 30, 128],
    ]);
    final out = composeStillAlphaCoverageLayer(rgba: src, width: 4, height: 1);
    expect(out.sublist(0, 4), [200, 100, 50, 255]);
    expect(out.sublist(4, 8), [0, 0, 0, 0]);
    expect(out.sublist(8, 12), [200, 100, 50, 128]);
    expect(out.sublist(12, 16), [10, 20, 30, 128]);
  });

  test('D4: black composite: A=255 opacity 1 -> source RGB; A=0 -> black; A=128 == linear-light hand calc; alpha 255', () {
    final src = _px([
      [200, 100, 50, 255],
      [200, 100, 50, 0],
      [200, 100, 50, 128],
      [10, 20, 30, 128],
    ]);
    final out = composeStillAlphaBlackComposite(
      rgba: src,
      width: 4,
      height: 1,
      opacityQ16: 65536,
    );
    expect(out.sublist(0, 4), [200, 100, 50, 255]);
    expect(out.sublist(4, 8), [0, 0, 0, 255]);
    for (final base in [8, 12]) {
      for (var ch = 0; ch < 3; ch++) {
        final expect_ = _enc(_dec(src[base + ch]) * 128 / 255);
        expect((out[base + ch] - expect_).abs(), lessThanOrEqualTo(1));
      }
      expect(out[base + 3], 255);
    }
    // Sanity: half alpha is visibly darker than the source.
    expect(out[8], lessThan(200));
  });

  test('D5: opacity x alpha multiplied once: black composite opacity 0.5 & A=128; coverage ignores opacity', () {
    final src = _px([
      [200, 100, 50, 128],
      [30, 220, 90, 255],
    ]);
    final out = composeStillAlphaBlackComposite(
      rgba: src,
      width: 2,
      height: 1,
      opacityQ16: 32768,
    );
    for (var i = 0; i < 2; i++) {
      for (var ch = 0; ch < 3; ch++) {
        final e = _enc(_dec(src[i * 4 + ch]) * 0.5 * src[i * 4 + 3] / 255);
        expect((out[i * 4 + ch] - e).abs(), lessThanOrEqualTo(1));
      }
      expect(out[i * 4 + 3], 255);
    }
    final cov = composeStillAlphaCoverageLayer(rgba: src, width: 2, height: 1);
    expect(cov, src);
  });

  test('D6: GA input expands to R = G = B = gray with its alpha', () {
    final ga = Uint8List.fromList([90, 255, 200, 0, 17, 128]);
    final rgba = expandStillGrayAlphaToRgba(ga: ga, width: 3, height: 1);
    expect(rgba, [90, 90, 90, 255, 200, 200, 200, 0, 17, 17, 17, 128]);
    expect(
      () => expandStillGrayAlphaToRgba(ga: ga, width: 4, height: 1),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('D7: buffer length mismatch with width/height fails closed', () {
    final bad = Uint8List(4 * 3 + 1);
    expect(
      () => composeStillAlphaCoverageLayer(rgba: bad, width: 2, height: 2),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => composeStillAlphaBlackComposite(
        rgba: bad,
        width: 2,
        height: 2,
        opacityQ16: 65536,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => composeStillAlphaCoverageLayer(rgba: Uint8List(0), width: 0, height: 2),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('D8: G26 clipMaskSpec is null for unmasked clips; admission independent of G26', () {
    final img = _asImage(_base());
    final c = _clipId(img);
    expect(clipMaskSpec(img, c), isNull);
    expect(
      stillImageAlphaEligible(project: img, clipId: c, assetId: _assetId(img)),
      isTrue,
    );
    final masked = _withMask(_asImage(_base()));
    expect(clipMaskSpec(masked, c), isNotNull);
    expect(
      stillImageAlphaEligible(project: masked, clipId: c, assetId: _assetId(masked)),
      isFalse,
    );
  });
}
