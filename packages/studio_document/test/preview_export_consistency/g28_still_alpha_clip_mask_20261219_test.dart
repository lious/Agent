import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G28 document-layer tests (D1-D8): transparent still (G27 subset) combined
/// with an admitted G26 clip mask: joint admission and pure-Dart composition
/// coverage = still alpha x mask coverage.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHash =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';

var _serial = 0;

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
  d['sequences'][0]['tracks'][0]['items'][0]['source']['streamId'] = null;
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

ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g28-edit-${_serial++}',
  nextVersion: (id) => '90',
);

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

Uint8List _mask(List<int> g) => Uint8List.fromList(g);

void main() {
  test('D1: image clip + admitted G26 mask without transform/raster/transition -> eligible; no mask -> false; video + mask -> false', () {
    final masked = _withMask(_asImage(_base()));
    final c = _clipId(masked), a = _assetId(masked);
    expect(
      stillImageAlphaMaskEligible(project: masked, clipId: c, assetId: a),
      isTrue,
    );
    final plain = _asImage(_base());
    expect(
      stillImageAlphaMaskEligible(project: plain, clipId: c, assetId: a),
      isFalse,
    );
    final video = _withMask(_base());
    expect(
      stillImageAlphaMaskEligible(project: video, clipId: c, assetId: a),
      isFalse,
    );
  });

  test('D2: masked image clip keeps stillImageAlphaEligible false; sampled transform2d / crop / colorBasic / transition -> stillImageAlphaMaskEligible false', () {
    final masked = _withMask(_asImage(_base()));
    final c = _clipId(masked), a = _assetId(masked);
    expect(
      stillImageAlphaEligible(project: masked, clipId: c, assetId: a),
      isFalse,
    );
    expect(
      stillImageAlphaMaskEligible(
        project: masked,
        clipId: c,
        assetId: a,
        transform2d: {...identityTransform2d, 'scaleX': 0.5},
      ),
      isFalse,
    );
    expect(
      stillImageAlphaMaskEligible(
        project: masked,
        clipId: c,
        assetId: a,
        rasterEffects: {
          'crop': {'left': 0.1, 'top': 0.0, 'right': 1.0, 'bottom': 1.0},
        },
      ),
      isFalse,
    );
    expect(
      stillImageAlphaMaskEligible(
        project: masked,
        clipId: c,
        assetId: a,
        rasterEffects: {
          'colorBasic': {'exposureStops': 1.0},
        },
      ),
      isFalse,
    );
    expect(
      stillImageAlphaMaskEligible(
        project: masked,
        clipId: c,
        assetId: a,
        inTransitionWindow: true,
      ),
      isFalse,
    );
  });

  test('D3: coverage frame: m=1 equals G27 coverage; A=0 or m=0 -> C=0 and RGB cleared; A=128,m=0.5 -> 64; invert complements', () {
    final src = _px([
      [200, 100, 50, 255],
      [200, 100, 50, 0],
      [200, 100, 50, 128],
      [10, 20, 30, 128],
      [10, 20, 30, 200],
    ]);
    final white = composeStillAlphaMaskCoverageLayer(
      rgba: src,
      width: 5,
      height: 1,
      maskGray: _mask([255, 255, 255, 255, 255]),
      maskWidth: 5,
      maskHeight: 1,
    );
    expect(white, composeStillAlphaCoverageLayer(rgba: src, width: 5, height: 1));
    final out = composeStillAlphaMaskCoverageLayer(
      rgba: src,
      width: 5,
      height: 1,
      maskGray: _mask([0, 255, 128, 128, 64]),
      maskWidth: 5,
      maskHeight: 1,
    );
    expect(out.sublist(0, 4), [0, 0, 0, 0], reason: 'm=0 clears');
    expect(out.sublist(4, 8), [0, 0, 0, 0], reason: 'A=0 clears');
    expect(out[11], 64, reason: 'round(128*128/255)=64');
    expect(out.sublist(8, 11), [200, 100, 50]);
    expect(out[15], (128 * 128 / 255).round());
    expect(out[19], (200 * 64 / 255).round());
    final inv = composeStillAlphaMaskCoverageLayer(
      rgba: src,
      width: 5,
      height: 1,
      maskGray: _mask([255, 0, 127, 127, 191]),
      maskWidth: 5,
      maskHeight: 1,
      invert: true,
    );
    expect(inv, out, reason: 'invert of complement mask');
    final invWhite = composeStillAlphaMaskCoverageLayer(
      rgba: src,
      width: 5,
      height: 1,
      maskGray: _mask([0, 0, 0, 0, 0]),
      maskWidth: 5,
      maskHeight: 1,
      invert: true,
    );
    expect(invWhite, white);
  });

  test('D4: black composite: m=1 full opacity equals G27 black composite; A=0 or m=0 -> RGB 0; mid == a_eff hand calc; alpha 255; opacity 0.5 once', () {
    final src = _px([
      [200, 100, 50, 255],
      [200, 100, 50, 0],
      [200, 100, 50, 128],
      [10, 20, 30, 128],
    ]);
    final white = composeStillAlphaMaskBlackComposite(
      rgba: src,
      width: 4,
      height: 1,
      maskGray: _mask([255, 255, 255, 255]),
      maskWidth: 4,
      maskHeight: 1,
      opacityQ16: 65536,
    );
    expect(
      white,
      composeStillAlphaBlackComposite(
        rgba: src,
        width: 4,
        height: 1,
        opacityQ16: 65536,
      ),
    );
    final out = composeStillAlphaMaskBlackComposite(
      rgba: src,
      width: 4,
      height: 1,
      maskGray: _mask([0, 255, 128, 64]),
      maskWidth: 4,
      maskHeight: 1,
      opacityQ16: 65536,
    );
    expect(out.sublist(0, 4), [0, 0, 0, 255]);
    expect(out.sublist(4, 8), [0, 0, 0, 255]);
    for (final (base, m) in [(8, 128 / 255), (12, 64 / 255)]) {
      for (var ch = 0; ch < 3; ch++) {
        final e = _enc(_dec(src[base + ch]) * (128 / 255) * m);
        expect((out[base + ch] - e).abs(), lessThanOrEqualTo(1));
      }
      expect(out[base + 3], 255);
    }
    final half = composeStillAlphaMaskBlackComposite(
      rgba: src,
      width: 4,
      height: 1,
      maskGray: _mask([255, 255, 128, 255]),
      maskWidth: 4,
      maskHeight: 1,
      opacityQ16: 32768,
    );
    for (final (base, m) in [(0, 1.0), (8, 128 / 255), (12, 1.0)]) {
      for (var ch = 0; ch < 3; ch++) {
        final e = _enc(_dec(src[base + ch]) * (src[base + 3] / 255) * m * 0.5);
        expect((half[base + ch] - e).abs(), lessThanOrEqualTo(1));
      }
    }
    final inv = composeStillAlphaMaskBlackComposite(
      rgba: src,
      width: 4,
      height: 1,
      maskGray: _mask([255, 0, 127, 191]),
      maskWidth: 4,
      maskHeight: 1,
      opacityQ16: 65536,
      invert: true,
    );
    expect(inv, out);
  });

  test('D5: GA expanded to RGBA follows the same joint math', () {
    final ga = Uint8List.fromList([90, 255, 200, 0, 17, 128, 240, 128]);
    final rgba = expandStillGrayAlphaToRgba(ga: ga, width: 4, height: 1);
    final m = _mask([255, 128, 64, 128]);
    final cov = composeStillAlphaMaskCoverageLayer(
      rgba: rgba,
      width: 4,
      height: 1,
      maskGray: m,
      maskWidth: 4,
      maskHeight: 1,
    );
    expect(cov.sublist(0, 4), [90, 90, 90, 255]);
    expect(cov.sublist(4, 8), [0, 0, 0, 0]);
    expect(cov[11], (128 * 64 / 255).round());
    expect(cov.sublist(8, 11), [17, 17, 17]);
    expect(cov[15], (128 * 128 / 255).round());
    final blk = composeStillAlphaMaskBlackComposite(
      rgba: rgba,
      width: 4,
      height: 1,
      maskGray: m,
      maskWidth: 4,
      maskHeight: 1,
      opacityQ16: 65536,
    );
    expect(blk.sublist(0, 4), [90, 90, 90, 255]);
    expect(blk.sublist(4, 8), [0, 0, 0, 255]);
    expect((blk[8] - _enc(_dec(17) * 128 / 255 * 64 / 255)).abs(), lessThanOrEqualTo(1));
    expect(blk[8], blk[9]);
    expect(blk[9], blk[10]);
  });

  test('D6: buffer length mismatch, opacityQ16 out of range, mask size mismatch fail closed', () {
    final ok = _px([
      [1, 2, 3, 128],
      [4, 5, 6, 200],
    ]);
    final m = _mask([255, 128]);
    expect(
      () => composeStillAlphaMaskCoverageLayer(
        rgba: Uint8List(9),
        width: 2,
        height: 1,
        maskGray: m,
        maskWidth: 2,
        maskHeight: 1,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => composeStillAlphaMaskCoverageLayer(
        rgba: ok,
        width: 2,
        height: 1,
        maskGray: _mask([255]),
        maskWidth: 2,
        maskHeight: 1,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => composeStillAlphaMaskCoverageLayer(
        rgba: ok,
        width: 2,
        height: 1,
        maskGray: m,
        maskWidth: 1,
        maskHeight: 1,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => composeStillAlphaMaskBlackComposite(
        rgba: ok,
        width: 2,
        height: 1,
        maskGray: m,
        maskWidth: 2,
        maskHeight: 2,
        opacityQ16: 65536,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    // PEC G53 migration: valid mask size != frame size now admitted (M1 bilinear clamp).
    final scaledCov = composeStillAlphaMaskCoverageLayer(
      rgba: ok,
      width: 2,
      height: 1,
      maskGray: _mask([255]),
      maskWidth: 1,
      maskHeight: 1,
    );
    expect(scaledCov, orderedEquals(ok));
    for (final q in [-1, 65537]) {
      expect(
        () => composeStillAlphaMaskBlackComposite(
          rgba: ok,
          width: 2,
          height: 1,
          maskGray: m,
          maskWidth: 2,
          maskHeight: 1,
          opacityQ16: q,
        ),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    }
  });

  test('D7: masked still with non-identity same-clip crop / colorBasic / transform2d still refused by clipMaskSpec', () {
    final cid = _clipId(_base());
    for (final op in <EditOperation>[
      SetClipCrop(cid, {...identityCrop, 'left': 0.1}),
      SetClipTransform(cid, {...identityTransform2d, 'scaleX': 0.5}),
      SetClipColorBasic(cid, {...identityColorBasic, 'exposureStops': 1}),
    ]) {
      final p = _edit(ProjectDocument.fromJson(_asImage(_base())), op);
      final d = _withMask(p.toJson());
      expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: '${op.runtimeType}');
    }
  });

  test('D8: visualEffectOrder stays 4 items; requireLocalEditingWritable admits masked transparent still', () {
    expect(visualEffectOrder, ['crop', 'transform2d', 'colorBasic', 'opacity']);
    final masked = _withMask(_asImage(_base()));
    expect(
      () => requireLocalEditingWritable(ProjectDocument.fromJson(masked)),
      returnsNormally,
    );
  });
}
