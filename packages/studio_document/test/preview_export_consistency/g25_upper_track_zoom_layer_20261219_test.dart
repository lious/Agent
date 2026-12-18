import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G25 document-layer tests (D1-D8):
/// Pure-Dart Web-safe upper-track zoom transition layer with premultiplied
/// linear RGB + geometric coverage bilinear resampling (outside-source
/// neighbors = P=0, K=0) and premultiplied coverage linear blend.

Uint8List _rampRgba(
  int w,
  int h, {
  required int blueOffset,
  int Function(int x, int y)? alpha,
}) {
  final buf = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final t = w <= 1 ? 0 : (x * 255 ~/ (w - 1));
      buf[i] = t;
      buf[i + 1] = ((t * 3 + y * 17) ~/ 4).clamp(0, 255);
      buf[i + 2] = (blueOffset + t ~/ 2).clamp(0, 255);
      buf[i + 3] = alpha == null ? 255 : alpha(x, y);
    }
  }
  return buf;
}

List<double> _toLinearRgb(Uint8List rgba, int w, int h) {
  final out = List<double>.filled(w * h * 3, 0.0);
  for (var i = 0; i < w * h; i++) {
    final c = rgba[i * 4 + 3] / 255.0;
    out[i * 3 + 0] = decodeBt709(rgba[i * 4 + 0]) * c;
    out[i * 3 + 1] = decodeBt709(rgba[i * 4 + 1]) * c;
    out[i * 3 + 2] = decodeBt709(rgba[i * 4 + 2]) * c;
  }
  return out;
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  group('PEC G25 upper-track zoom layer (D1-D8)', () {
    test('D1: isZoomTransitionPoint true iff secondary != null && zoom != null; others false', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final half = Q(BigInt.one, BigInt.two);
      final zm = ZoomTransitionSample(progress: half, mode: 'zoomIn');
      final zoomPt = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null, null, zm,
      );
      final zoomNoSec = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, null, 0, null, null, null, null, null, null, null, null, zm,
      );
      final dissolvePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final lumaPt = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null,
        LumaWipeSample(progress: half, softness: 0.1, invert: false),
      );
      final pushPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final slidePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final wipePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final dipPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final irisPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null,
          IrisWipeTransitionSample(progress: half, mode: 'open'));
      final clockPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null,
          ClockWipeTransitionSample(progress: half, direction: 'clockwise'));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));

      expect(isZoomTransitionPoint(zoomPt), isTrue);
      expect(isZoomTransitionPoint(zoomNoSec), isFalse);
      for (final p in [dissolvePt, lumaPt, pushPt, slidePt, wipePt, dipPt, irisPt, clockPt, plain]) {
        expect(isZoomTransitionPoint(p), isFalse);
      }
      expect(isCrossDissolvePoint(zoomPt), isFalse);
      expect(isLumaWipeTransitionPoint(zoomPt), isFalse);
    });

    test('D2: zoomSampleProgressAsDouble matches Q ratio; zoomTransitionScales matches G11 table', () {
      for (final frac in [(0, 1), (1, 4), (1, 2), (3, 4), (1, 1)]) {
        final sample = ZoomTransitionSample(
          progress: Q(BigInt.from(frac.$1), BigInt.from(frac.$2)),
          mode: 'zoomIn',
        );
        expect(zoomSampleProgressAsDouble(sample), closeTo(frac.$1 / frac.$2, 1e-12));
      }
      expect(zoomTransitionScales(0.25, 'zoomIn').scaleA, closeTo(1.25, 1e-12));
      expect(zoomTransitionScales(0.25, 'zoomIn').scaleB, closeTo(1.75, 1e-12));
      expect(zoomTransitionScales(0.5, 'zoomIn').scaleA, closeTo(1.5, 1e-12));
      expect(zoomTransitionScales(0.5, 'zoomIn').scaleB, closeTo(1.5, 1e-12));
      expect(zoomTransitionScales(0.75, 'zoomIn').scaleA, closeTo(1.75, 1e-12));
      expect(zoomTransitionScales(0.75, 'zoomIn').scaleB, closeTo(1.25, 1e-12));
      expect(zoomTransitionScales(0.25, 'zoomOut').scaleA, closeTo(0.875, 1e-12));
      expect(zoomTransitionScales(0.25, 'zoomOut').scaleB, closeTo(0.625, 1e-12));
      expect(zoomTransitionScales(0.5, 'zoomOut').scaleA, closeTo(0.75, 1e-12));
      expect(zoomTransitionScales(0.5, 'zoomOut').scaleB, closeTo(0.75, 1e-12));
      expect(zoomTransitionScales(0.75, 'zoomOut').scaleA, closeTo(0.625, 1e-12));
      expect(zoomTransitionScales(0.75, 'zoomOut').scaleB, closeTo(0.875, 1e-12));
    });

    test('D3: endpoints p=0 byte-exact left; p=1 oR=1 byte-exact right; p=1 oR=0.5 halves right coverage and clears RGB when C==0', () {
      const w = 12, h = 8;
      final left = _rampRgba(w, h, blueOffset: 20, alpha: (x, y) => x < 6 ? 200 : 0);
      final right = _rampRgba(w, h, blueOffset: 100, alpha: (x, y) => y < 4 ? 255 : (x == 0 ? 1 : 0));

      final out0 = composeZoomCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.0, mode: 'zoomIn', rightOpacityQ16: 32768,
      );
      expect(_bytesEqual(out0, left), isTrue);

      final out1Full = composeZoomCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 1.0, mode: 'zoomOut', rightOpacityQ16: 65536,
      );
      expect(_bytesEqual(out1Full, right), isTrue);

      final out1Half = composeZoomCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 1.0, mode: 'zoomIn', rightOpacityQ16: 32768,
      );
      for (var i = 0; i < w * h * 4; i += 4) {
        final expectedC = (right[i + 3] * 0.5).round().clamp(0, 255);
        expect(out1Half[i + 3], expectedC);
        if (expectedC == 0) {
          expect(out1Half[i], 0);
          expect(out1Half[i + 1], 0);
          expect(out1Half[i + 2], 0);
        } else {
          expect(out1Half[i], right[i]);
          expect(out1Half[i + 1], right[i + 1]);
          expect(out1Half[i + 2], right[i + 2]);
        }
      }
    });

    test('D4: full-frame C=255 opacity=1 matches single-track bilinear and zoomTransitionBlendPixelLinear (including odd 127x71)', () {
      for (final dims in const [(16, 10), (127, 71)]) {
        final w = dims.$1, h = dims.$2;
        final left = _rampRgba(w, h, blueOffset: 10);
        final right = _rampRgba(w, h, blueOffset: 90);
        final linA = _toLinearRgb(left, w, h);
        final linB = _toLinearRgb(right, w, h);

        for (final uv in [(w * 0.25, h * 0.35), (w * 0.5, h * 0.5), (w - 1.3, h - 1.7)]) {
          final cov = samplePremultipliedCoverageBilinear(left, w, h, uv.$1, uv.$2);
          final ref = zoomTransitionSampleLinearBilinear(linA, w, h, uv.$1, uv.$2);
          expect(cov.coverage, closeTo(1.0, 1e-12));
          expect(cov.r, closeTo(ref[0], 1e-12));
          expect(cov.g, closeTo(ref[1], 1e-12));
          expect(cov.b, closeTo(ref[2], 1e-12));
        }

        for (final mode in const ['zoomIn', 'zoomOut']) {
          for (final p in const [0.25, 0.5, 0.75]) {
            final out = composeZoomCoverageLayer(
              width: w, height: h, left: left, right: right,
              progress: p, mode: mode, rightOpacityQ16: 65536,
            );
            var maxDelta = 0;
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                final i = (y * w + x) * 4;
                final refLin = zoomTransitionBlendPixelLinear(linA, linB, x, y, w, h, p, mode);
                final c = out[i + 3] / 255.0;
                for (var ch = 0; ch < 3; ch++) {
                  final gotBlackBacked = encodeBt709(decodeBt709(out[i + ch]) * c);
                  final refEncoded = encodeBt709(refLin[ch]);
                  final d = (gotBlackBacked - refEncoded).abs();
                  if (d > maxDelta) maxDelta = d;
                }
              }
            }
            expect(maxDelta, lessThanOrEqualTo(1),
                reason: 'dims=${w}x$h mode=$mode p=$p maxDelta=$maxDelta');
          }
        }
      }
    });

    test('D5: outside-source neighbors on zoomOut (s < 1): corners K=0 P=0 RGB=0; straddling edge K == sum of in-bounds weights', () {
      const w = 16, h = 16;
      final left = _rampRgba(w, h, blueOffset: 40);
      final right = _rampRgba(w, h, blueOffset: 120);

      final cCorner = samplePremultipliedCoverageBilinear(left, w, h, -2.5, -2.5);
      expect(cCorner.coverage, 0.0);
      expect(cCorner.r, 0.0);
      expect(cCorner.g, 0.0);
      expect(cCorner.b, 0.0);

      final out = composeZoomCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.5, mode: 'zoomOut', rightOpacityQ16: 65536,
      );
      for (final xy in const [(0, 0), (15, 0), (0, 15), (15, 15)]) {
        final i = (xy.$2 * w + xy.$1) * 4;
        expect(out[i], 0);
        expect(out[i + 1], 0);
        expect(out[i + 2], 0);
        expect(out[i + 3], 0);
      }

      final straddle = samplePremultipliedCoverageBilinear(left, w, h, -0.25, 4.0);
      expect(straddle.coverage, closeTo(0.75, 1e-12));
    });

    test('D6: PiP coverage: zero-alpha left contributes 0; rightOpacity attenuates coverage; PiP edge has no dark fringe', () {
      const w = 16, h = 16;
      final left = Uint8List(w * h * 4);
      final right = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          final inPip = x >= 5 && x < 11 && y >= 5 && y < 11;
          if (inPip) {
            left[i] = 0; left[i + 1] = 220; left[i + 2] = 0; left[i + 3] = 255;
            right[i] = 0; right[i + 1] = 220; right[i + 2] = 0; right[i + 3] = 255;
          } else {
            left[i] = 255; left[i + 1] = 0; left[i + 2] = 0; left[i + 3] = 0;
            right[i] = 255; right[i + 1] = 0; right[i + 2] = 0; right[i + 3] = 0;
          }
        }
      }

      final out = composeZoomCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.25, mode: 'zoomIn', rightOpacityQ16: 65536,
      );
      expect(out[3], 0);
      expect(out[0], 0);

      var partialCount = 0;
      for (var i = 0; i < w * h * 4; i += 4) {
        final c = out[i + 3];
        if (c > 0 && c < 255) {
          partialCount++;
          expect(out[i], 0, reason: 'no red bleed from uncovered neighbor');
          expect((out[i + 1] - 220).abs(), lessThanOrEqualTo(1),
              reason: 'no dark fringe on premultiplied edge pixel');
          expect(out[i + 2], 0);
        }
      }
      expect(partialCount, greaterThan(0), reason: 'must exercise partial-coverage PiP edge pixels');

      final outRightHalf = composeZoomCoverageLayer(
        width: w, height: h, left: Uint8List(w * h * 4), right: right,
        progress: 0.9, mode: 'zoomIn', rightOpacityQ16: 32768,
      );
      final centerOff = (8 * w + 8) * 4;
      expect(outRightHalf[centerOff + 3], closeTo((0.9 * 0.5 * 255).round(), 1));
    });

    test('D7: upperTrackZoomAdmitted & admitMultiTrackLayerTransition; default unknown upper transition still refused', () {
      final tracks = <Map<String, dynamic>>[
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(upperTrackZoomAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isZoomTransition: true), isTrue);
      expect(upperTrackZoomAdmitted(visibleVideoTracks: tracks, trackId: 'v0', isZoomTransition: true), isFalse);
      expect(upperTrackZoomAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isZoomTransition: false), isFalse);

      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isZoomTransition: true,
        ),
        returnsNormally,
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED')),
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isLumaWipeTransition: true,
        ),
        returnsNormally,
      );
    });

    test('D8: fail-closed validation on invalid size, buffer length, progress, mode', () {
      final ok = Uint8List(4 * 4 * 4);
      Matcher code(String c) => throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

      expect(
        () => composeZoomCoverageLayer(width: 0, height: 4, left: ok, right: ok, progress: 0.5, mode: 'zoomIn', rightOpacityQ16: 65536),
        code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeZoomCoverageLayer(width: 4, height: -1, left: ok, right: ok, progress: 0.5, mode: 'zoomIn', rightOpacityQ16: 65536),
        code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeZoomCoverageLayer(width: 4, height: 4, left: Uint8List(4), right: ok, progress: 0.5, mode: 'zoomIn', rightOpacityQ16: 65536),
        code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      expect(
        () => composeZoomCoverageLayer(width: 4, height: 4, left: ok, right: Uint8List(4), progress: 0.5, mode: 'zoomIn', rightOpacityQ16: 65536),
        code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      for (final badP in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(
          () => composeZoomCoverageLayer(width: 4, height: 4, left: ok, right: ok, progress: badP, mode: 'zoomIn', rightOpacityQ16: 65536),
          code('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
      }
      expect(
        () => composeZoomCoverageLayer(width: 4, height: 4, left: ok, right: ok, progress: 0.5, mode: 'zoomSideways', rightOpacityQ16: 65536),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });
  });
}
