import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G53 document-layer tests (D1-D6): clip mask vs frame size mismatch
/// alignment (M1 stretch-to-frame + bilinear sampling; identity clamp-to-edge,
/// non-identity inverse-map-then-scale with out-of-bounds 0; same-size
/// structural fast path byte-identical).
/// Redo after the unpushed G53 implementation was lost in the cloud computer
/// outage.
/// Linux host Dart VM CPU verification only (dart2js/wasm may differ by up to
/// 1 ULP on trig/half-way rounding); preview/export remain inconsistent overall.

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

/// Independent reference implementation of R1 §3.2 formula A:
/// identity mask bilinear + clamp-to-edge.
double _refFormulaA(
  Uint8List maskGray,
  int mw,
  int mh,
  int w,
  int h,
  bool invert,
  int x,
  int y,
) {
  final u = (x + 0.5) * mw / w - 0.5;
  final v = (y + 0.5) * mh / h - 0.5;
  final u0 = u.floor();
  final v0 = v.floor();
  final fu = u - u0;
  final fv = v - v0;
  double s(int i, int j) {
    final ci = i < 0 ? 0 : (i >= mw ? mw - 1 : i);
    final cj = j < 0 ? 0 : (j >= mh ? mh - 1 : j);
    return maskGray[cj * mw + ci].toDouble();
  }

  final g = (1.0 - fu) * (1.0 - fv) * s(u0, v0) +
      fu * (1.0 - fv) * s(u0 + 1, v0) +
      (1.0 - fu) * fv * s(u0, v0 + 1) +
      fu * fv * s(u0 + 1, v0 + 1);
  final cov = (g / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - cov : cov;
}

/// Independent reference implementation of R1 §3.2 formula B:
/// non-identity transform inverse-map first, then scale, out-of-bounds = 0.
double _refFormulaB(
  Uint8List maskGray,
  int mw,
  int mh,
  int w,
  int h,
  List<num> t,
  bool invert,
  int x,
  int y,
) {
  final a = t[0].toDouble();
  final b = t[1].toDouble();
  final c = t[2].toDouble();
  final d = t[3].toDouble();
  final e = t[4].toDouble();
  final f = t[5].toDouble();
  final det = a * d - b * c;
  final xp = x + 0.5;
  final yp = y + 0.5;
  final mx = (d * (xp - e) - c * (yp - f)) / det;
  final my = (-b * (xp - e) + a * (yp - f)) / det;
  final u = mx * mw / w - 0.5;
  final v = my * mh / h - 0.5;
  final u0 = u.floor();
  final v0 = v.floor();
  final fu = u - u0;
  final fv = v - v0;
  double s(int i, int j) =>
      (i < 0 || j < 0 || i >= mw || j >= mh)
          ? 0.0
          : maskGray[j * mw + i].toDouble();
  final g = (1.0 - fu) * (1.0 - fv) * s(u0, v0) +
      fu * (1.0 - fv) * s(u0 + 1, v0) +
      (1.0 - fu) * fv * s(u0, v0 + 1) +
      fu * fv * s(u0 + 1, v0 + 1);
  final cov = (g / 255.0).clamp(0.0, 1.0);
  return invert ? 1.0 - cov : cov;
}

Uint8List _solidRgba(int w, int h, int r, int g, int b, int a) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    out[i * 4] = r;
    out[i * 4 + 1] = g;
    out[i * 4 + 2] = b;
    out[i * 4 + 3] = a;
  }
  return out;
}

Uint8List _gradientMask(int w, int h) {
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final gx = w > 1 ? (x * 200) ~/ (w - 1) : 100;
      final gy = h > 1 ? (y * 55) ~/ (h - 1) : 25;
      out[y * w + x] = (gx + gy).clamp(0, 255);
    }
  }
  return out;
}

void main() {
  test('D1: identity mask upscale (2x1 -> 4x1 and 64x36 -> 128x72) matches formula A', () {
    // 2x1 -> 4x1 hand-verified case:
    // mask = [0, 255]. Centers:
    // x=0: u = 0.5*2/4 - 0.5 = -0.25 -> clamp(-1,0)=0, s(0)=0 -> g=0
    // x=1: u = 1.5*2/4 - 0.5 = 0.25 -> 0.75*0 + 0.25*255 = 63.75 -> m=0.25 -> C=64
    // x=2: u = 2.5*2/4 - 0.5 = 0.75 -> 0.25*0 + 0.75*255 = 191.25 -> m=0.75 -> C=191
    // x=3: u = 3.5*2/4 - 0.5 = 1.25 -> clamp(2,1)=1 -> g=255 -> C=255
    final rgba4x1 = _solidRgba(4, 1, 200, 120, 60, 255);
    final mask2x1 = Uint8List.fromList([0, 255]);

    final covOut = applyClipMaskToCoverageLayer(
      rgba: rgba4x1,
      width: 4,
      height: 1,
      maskGray: mask2x1,
      maskWidth: 2,
      maskHeight: 1,
      invert: false,
    );
    expect([covOut[3], covOut[7], covOut[11], covOut[15]], [0, 64, 191, 255]);
    expect(covOut.sublist(0, 3), [0, 0, 0]);
    expect(covOut.sublist(4, 7), [200, 120, 60]);
    expect(covOut.sublist(12, 15), [200, 120, 60]);

    final blkOut = applyClipMaskToBlackComposite(
      rgba: rgba4x1,
      width: 4,
      height: 1,
      maskGray: mask2x1,
      maskWidth: 2,
      maskHeight: 1,
      invert: false,
    );
    for (var x = 0; x < 4; x++) {
      final m = _refFormulaA(mask2x1, 2, 1, 4, 1, false, x, 0);
      for (var ch = 0; ch < 3; ch++) {
        final expected = m == 0.0
            ? 0
            : (m == 1.0
                ? rgba4x1[x * 4 + ch]
                : encodeBt709(decodeBt709(rgba4x1[x * 4 + ch]) * m));
        expect(blkOut[x * 4 + ch], expected, reason: 'x=$x ch=$ch');
      }
      expect(blkOut[x * 4 + 3], 255);
    }

    final frame = _solidRgba(128, 72, 180, 90, 210, 240);
    final mask = _gradientMask(64, 36);
    for (final inv in [false, true]) {
      final out = applyClipMaskToCoverageLayer(
        rgba: frame,
        width: 128,
        height: 72,
        maskGray: mask,
        maskWidth: 64,
        maskHeight: 36,
        invert: inv,
      );
      for (var y = 0; y < 72; y++) {
        for (var x = 0; x < 128; x++) {
          final m = _refFormulaA(mask, 64, 36, 128, 72, inv, x, y);
          final o = (y * 128 + x) * 4;
          final expC = (240 * m).round().clamp(0, 255);
          expect(out[o + 3], expC, reason: 'inv=$inv ($x,$y)');
        }
      }
    }
  });

  test('D2: identity mask downscale & non-uniform aspect (256x72, 512x512 -> 128x72) with clamp-to-edge', () {
    final allWhite = Uint8List.fromList([255, 255, 255, 255]);
    final frame16 = _solidRgba(16, 16, 100, 150, 200, 255);
    final clamped = applyClipMaskToCoverageLayer(
      rgba: frame16,
      width: 16,
      height: 16,
      maskGray: allWhite,
      maskWidth: 2,
      maskHeight: 2,
      invert: false,
    );
    expect(clamped, orderedEquals(frame16));

    final frame = _solidRgba(128, 72, 190, 110, 50, 255);
    for (final dims in [
      [256, 72],
      [512, 512],
      [32, 144],
    ]) {
      final mw = dims[0];
      final mh = dims[1];
      final mask = _gradientMask(mw, mh);
      final out = applyClipMaskToBlackComposite(
        rgba: frame,
        width: 128,
        height: 72,
        maskGray: mask,
        maskWidth: mw,
        maskHeight: mh,
        invert: false,
      );
      for (final pt in [
        [0, 0],
        [127, 0],
        [0, 71],
        [127, 71],
        [63, 35],
        [17, 53],
      ]) {
        final x = pt[0];
        final y = pt[1];
        final m = _refFormulaA(mask, mw, mh, 128, 72, false, x, y);
        final o = (y * 128 + x) * 4;
        for (var ch = 0; ch < 3; ch++) {
          final expected = m == 0.0
              ? 0
              : (m == 1.0
                  ? frame[o + ch]
                  : encodeBt709(decodeBt709(frame[o + ch]) * m));
          expect(out[o + ch], expected, reason: 'dims=$dims ($x,$y) ch=$ch');
        }
      }
    }
  });

  test('D3: non-identity transform (translate/scale/rotate) + size mismatch matches formula B & invert', () {
    final frame = _solidRgba(16, 12, 220, 140, 80, 255);
    final mask = _gradientMask(8, 6);
    const transforms = <List<num>>[
      [1, 0, 0, 1, 4, -2],
      [0.8, 0, 0, 1.25, 2, 1],
      [0.8660254, 0.5, -0.5, 0.8660254, 3, -1],
    ];

    for (final tf in transforms) {
      final outNorm = applyTransformedClipMaskToCoverageLayer(
        rgba: frame,
        width: 16,
        height: 12,
        maskGray: mask,
        maskWidth: 8,
        maskHeight: 6,
        transform: tf,
        invert: false,
      );
      final outInv = applyTransformedClipMaskToCoverageLayer(
        rgba: frame,
        width: 16,
        height: 12,
        maskGray: mask,
        maskWidth: 8,
        maskHeight: 6,
        transform: tf,
        invert: true,
      );
      final outBlk = applyTransformedClipMaskToBlackComposite(
        rgba: frame,
        width: 16,
        height: 12,
        maskGray: mask,
        maskWidth: 8,
        maskHeight: 6,
        transform: tf,
        invert: false,
      );
      final outEff = resampleMaskedSourceWithEffects(
        sourceRgba: frame,
        maskGray: mask,
        maskWidth: 8,
        maskHeight: 6,
        invert: false,
        width: 16,
        height: 12,
        maskTransform: tf,
        layerCoverage: true,
      );
      expect(outEff, orderedEquals(outNorm));

      for (var y = 0; y < 12; y++) {
        for (var x = 0; x < 16; x++) {
          final m = _refFormulaB(mask, 8, 6, 16, 12, tf, false, x, y);
          final mInv = _refFormulaB(mask, 8, 6, 16, 12, tf, true, x, y);
          expect(m + mInv, closeTo(1.0, 1e-12));
          final o = (y * 16 + x) * 4;
          expect(outNorm[o + 3], (255 * m).round().clamp(0, 255));
          expect(outInv[o + 3], (255 * mInv).round().clamp(0, 255));
          for (var ch = 0; ch < 3; ch++) {
            final expBlk = m == 0.0
                ? 0
                : (m == 1.0
                    ? frame[o + ch]
                    : encodeBt709(decodeBt709(frame[o + ch]) * m));
            expect(outBlk[o + ch], expBlk);
          }
        }
      }
    }

    final allWhite2x2 = Uint8List.fromList([255, 255, 255, 255]);
    final idEff = resampleMaskedSourceWithEffects(
      sourceRgba: frame,
      maskGray: allWhite2x2,
      maskWidth: 2,
      maskHeight: 2,
      invert: false,
      width: 16,
      height: 12,
      maskTransform: const [1, 0, 0, 1, 0, 0],
      layerCoverage: true,
    );
    expect(idEff, orderedEquals(frame));
  });

  test('D4: transparent still paths (G28/G35/G40/G42) with size mismatch preserve still alpha', () {
    final still = Uint8List(8 * 6 * 4);
    for (var y = 0; y < 6; y++) {
      for (var x = 0; x < 8; x++) {
        final o = (y * 8 + x) * 4;
        still[o] = 210;
        still[o + 1] = 100;
        still[o + 2] = 50;
        still[o + 3] = x < 2 ? 0 : (x < 5 ? 128 : 255);
      }
    }
    final mask = _gradientMask(4, 3);
    const tf = <num>[1, 0, 0, 1, 2, 0];

    final g28Cov = composeStillAlphaMaskCoverageLayer(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      invert: false,
    );
    final g28Blk = composeStillAlphaMaskBlackComposite(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      opacityQ16: 32768,
      invert: false,
    );
    for (var y = 0; y < 6; y++) {
      for (var x = 0; x < 8; x++) {
        final o = (y * 8 + x) * 4;
        final a = still[o + 3];
        final m = _refFormulaA(mask, 4, 3, 8, 6, false, x, y);
        expect(g28Cov[o + 3], (a * m).round().clamp(0, 255));
        if (a == 0) expect(g28Cov[o + 3], 0);
        final aEff = (a / 255.0) * m * (32768 / 65536.0);
        expect(
          g28Blk[o],
          aEff == 0 ? 0 : encodeBt709(decodeBt709(still[o]) * aEff),
        );
      }
    }

    final g35Id = resampleStillAlphaMaskWithEffects(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      invert: false,
    );
    expect(g35Id, orderedEquals(g28Cov));

    final g35Crop = resampleStillAlphaWithEffects(
      rgba: still,
      width: 8,
      height: 6,
      rasterEffects: const {
        'crop': {'left': 0.0, 'top': 0.0, 'right': 0.75, 'bottom': 1.0},
      },
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      invert: false,
    );
    for (var y = 0; y < 6; y++) {
      expect(g35Crop[(y * 8 + 0) * 4 + 3], 0);
      expect(g35Crop[(y * 8 + 7) * 4 + 3], 0);
    }

    final g40Cov = composeStillAlphaTransformedMaskCoverageLayer(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      transform: tf,
      invert: false,
    );
    final g40Blk = composeStillAlphaTransformedMaskBlackComposite(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      transform: tf,
      opacityQ16: 65536,
      invert: false,
    );
    for (var y = 0; y < 6; y++) {
      for (var x = 0; x < 8; x++) {
        final o = (y * 8 + x) * 4;
        final a = still[o + 3];
        final m = _refFormulaB(mask, 4, 3, 8, 6, tf, false, x, y);
        expect(g40Cov[o + 3], (a * m).round().clamp(0, 255));
        expect(g40Blk[o + 3], 255);
      }
    }

    final g42Id = resampleStillAlphaTransformedMaskWithEffects(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      maskTransform: tf,
      invert: false,
    );
    expect(g42Id, orderedEquals(g40Cov));

    final g42Crop = resampleStillAlphaTransformedMaskWithEffects(
      rgba: still,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 4,
      maskHeight: 3,
      maskTransform: tf,
      invert: false,
      rasterEffects: const {
        'crop': {'left': 0.0, 'top': 0.0, 'right': 0.75, 'bottom': 1.0},
      },
    );
    expect(g42Crop[(0 * 8 + 7) * 4 + 3], 0);
  });

  test('D5: same-size degeneration (Mw==W && Mh==H) across all pixel functions', () {
    final frame = _solidRgba(8, 6, 175, 85, 225, 200);
    final mask = _gradientMask(8, 6);
    const idTf = <num>[1, 0, 0, 1, 0, 0];
    const nonIdTf = <num>[1, 0, 0, 1, 2, -1];

    expect(
      applyTransformedClipMaskToCoverageLayer(
        rgba: frame,
        width: 8,
        height: 6,
        maskGray: mask,
        maskWidth: 8,
        maskHeight: 6,
        transform: idTf,
        invert: false,
      ),
      orderedEquals(
        applyClipMaskToCoverageLayer(
          rgba: frame,
          width: 8,
          height: 6,
          maskGray: mask,
          maskWidth: 8,
          maskHeight: 6,
          invert: false,
        ),
      ),
    );
    expect(
      applyTransformedClipMaskToBlackComposite(
        rgba: frame,
        width: 8,
        height: 6,
        maskGray: mask,
        maskWidth: 8,
        maskHeight: 6,
        transform: idTf,
        invert: false,
      ),
      orderedEquals(
        applyClipMaskToBlackComposite(
          rgba: frame,
          width: 8,
          height: 6,
          maskGray: mask,
          maskWidth: 8,
          maskHeight: 6,
          invert: false,
        ),
      ),
    );
    final tfOut = applyTransformedClipMaskToCoverageLayer(
      rgba: frame,
      width: 8,
      height: 6,
      maskGray: mask,
      maskWidth: 8,
      maskHeight: 6,
      transform: nonIdTf,
      invert: false,
    );
    for (var y = 0; y < 6; y++) {
      for (var x = 0; x < 8; x++) {
        final m = clipMaskCoverageAt(mask, 8, 6, nonIdTf, false, x, y);
        expect(tfOut[(y * 8 + x) * 4 + 3], (200 * m).round().clamp(0, 255));
      }
    }
  });

  test('D6: fail-closed preserved for buffer mismatch, zero dimensions, and invalid transform', () {
    final frame = _solidRgba(4, 4, 100, 100, 100, 255);
    final mask4x4 = Uint8List(16);

    expect(
      () => applyClipMaskToCoverageLayer(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(0),
        maskWidth: 0,
        maskHeight: 4,
        invert: false,
      ),
      _code('PREVIEW_FRAME_INVALID'),
    );
    expect(
      () => applyClipMaskToCoverageLayer(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(5),
        maskWidth: 2,
        maskHeight: 2,
        invert: false,
      ),
      _code('PREVIEW_FRAME_INVALID'),
    );

    expect(
      () => applyTransformedClipMaskToCoverageLayer(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(0),
        maskWidth: 2,
        maskHeight: 0,
        transform: const [1, 0, 0, 1, 0, 0],
        invert: false,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => applyTransformedClipMaskToCoverageLayer(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: mask4x4,
        maskWidth: 4,
        maskHeight: 4,
        transform: const [1, 0, 0],
        invert: false,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    expect(
      () => resampleMaskedSourceWithEffects(
        sourceRgba: frame,
        maskGray: Uint8List(4),
        maskWidth: 2,
        maskHeight: 2,
        invert: false,
        width: 4,
        height: 4,
        maskTransform: const [0, 0, 0, 0, 0, 0],
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => resampleMaskedSourceWithEffects(
        sourceRgba: frame,
        maskGray: Uint8List(3),
        maskWidth: 2,
        maskHeight: 2,
        invert: false,
        width: 4,
        height: 4,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    expect(
      () => composeStillAlphaMaskCoverageLayer(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(0),
        maskWidth: 0,
        maskHeight: 2,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => resampleStillAlphaMaskWithEffects(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(3),
        maskWidth: 2,
        maskHeight: 2,
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => composeStillAlphaTransformedMaskCoverageLayer(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(3),
        maskWidth: 2,
        maskHeight: 2,
        transform: const [1, 0, 0, 1, 1, 0],
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => resampleStillAlphaTransformedMaskWithEffects(
        rgba: frame,
        width: 4,
        height: 4,
        maskGray: Uint8List(0),
        maskWidth: 0,
        maskHeight: 2,
        maskTransform: const [1, 0, 0, 1, 1, 0],
      ),
      _code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });
}
