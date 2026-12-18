import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G21 document-layer tests (D1-D8): pure-Dart upper-track dipToColor
/// transition layer with geometric coverage, two-phase premultiplied BT.709
/// linear-light blend toward an opaque solid colorRgb.

Uint8List _solidRgba(int w, int h, int r, int g, int b, int a) {
  final buf = Uint8List(w * h * 4);
  for (var i = 0; i < buf.length; i += 4) {
    buf[i] = r;
    buf[i + 1] = g;
    buf[i + 2] = b;
    buf[i + 3] = a;
  }
  return buf;
}

/// Coordinate ramp so per-pixel identity is verifiable.
Uint8List _coordRgba(int w, int h, {required int blueTag, int Function(int x, int y)? alpha}) {
  final buf = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      buf[i] = (x * 16 + 3).clamp(0, 255);
      buf[i + 1] = (y * 24 + 5).clamp(0, 255);
      buf[i + 2] = blueTag;
      buf[i + 3] = alpha == null ? 255 : alpha(x, y);
    }
  }
  return buf;
}

List<int> _px(Uint8List buf, int w, int x, int y) {
  final i = (y * w + x) * 4;
  return [buf[i], buf[i + 1], buf[i + 2], buf[i + 3]];
}

/// Independent reference of §2.3 step 6 (premultiplied linear interpolation).
List<int> _refDip(List<int> x, double aX, double u, List<int> color) {
  final cOut = (1.0 - u) * aX + u;
  if (cOut <= 0.0) return [0, 0, 0, 0];
  return [
    for (var ch = 0; ch < 3; ch++)
      encodeBt709(((1.0 - u) * aX * decodeBt709(x[ch]) + u * decodeBt709(color[ch])) / cOut),
    (cOut * 255.0).round().clamp(0, 255),
  ];
}

void main() {
  group('PEC G21 upper-track dipToColor layer (D1-D8)', () {
    test('D1: isDipToColorTransitionPoint true iff secondary != null && dipToColor != null', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final half = Q(BigInt.one, BigInt.two);
      final dipPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final dipNoSec = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, null, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final dissolvePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final pushPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final slidePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final wipePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));

      expect(isDipToColorTransitionPoint(dipPt), isTrue);
      expect(isDipToColorTransitionPoint(dipNoSec), isFalse);
      for (final p in [dissolvePt, pushPt, slidePt, wipePt, plain]) {
        expect(isDipToColorTransitionPoint(p), isFalse);
      }
      expect(isCrossDissolvePoint(dipPt), isFalse);
      expect(isSlideTransitionPoint(dipPt), isFalse);
    });

    test('D2: dipToColorSampleProgressAsDouble & phase weights: p=0.25 -> u=0.5 (phase 1), p=0.75 -> u=0.5 (phase 2)', () {
      final q1 = DipToColorTransitionSample(progress: Q(BigInt.one, BigInt.from(4)), colorRgb: const [0, 0, 0]);
      final q3 = DipToColorTransitionSample(progress: Q(BigInt.from(3), BigInt.from(4)), colorRgb: const [0, 0, 0]);
      expect(dipToColorSampleProgressAsDouble(q1), closeTo(0.25, 1e-12));
      expect(dipToColorSampleProgressAsDouble(q3), closeTo(0.75, 1e-12));

      final w1 = dipToColorPhaseWeights(dipToColorSampleProgressAsDouble(q1));
      expect(w1.phase, 1);
      expect(w1.colorWeight, closeTo(0.5, 1e-12));
      expect(w1.leftWeight, closeTo(0.5, 1e-12));
      final w2 = dipToColorPhaseWeights(dipToColorSampleProgressAsDouble(q3));
      expect(w2.phase, 2);
      expect(w2.rightWeight, closeTo(0.5, 1e-12));
      expect(w2.colorWeight, closeTo(0.5, 1e-12));
      expect(dipToColorPhaseWeights(0.5).colorWeight, 1.0);
    });

    test('D3: p=0 byte-exact left layer (incl. PiP coverage); p=1 right opacity 1 byte-exact right; p=1 right opacity 0.5 scales coverage, RGB unchanged', () {
      const w = 12, h = 8;
      int pipAlpha(int x, int y) => (x >= 2 && x < 10 && y >= 2 && y < 6) ? 255 : (x == 1 ? 128 : 0);
      final left = _coordRgba(w, h, blueTag: 40, alpha: pipAlpha);
      final right = _coordRgba(w, h, blueTag: 220, alpha: (x, y) => (x >= 4 && x < 9) ? 255 : 64);

      final at0 = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.0, colorRgb: const [200, 30, 90], rightOpacityQ16: 65536,
      );
      expect(at0, equals(left));

      final at1 = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 1.0, colorRgb: const [200, 30, 90], rightOpacityQ16: 65536,
      );
      expect(at1, equals(right));

      final at1Half = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 1.0, colorRgb: const [200, 30, 90], rightOpacityQ16: 32768,
      );
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final r = _px(right, w, x, y);
          final o = _px(at1Half, w, x, y);
          expect(o.sublist(0, 3), equals(r.sublist(0, 3)), reason: '($x,$y) RGB unchanged');
          expect(o[3], (r[3] * 0.5).round(), reason: '($x,$y) coverage * 0.5');
        }
      }
    });

    test('D4: p=0.5 every pixel byte-exact (colorRgb, 255) for black/white/custom, independent of both legs', () {
      const w = 10, h = 6;
      final leftA = _coordRgba(w, h, blueTag: 10, alpha: (x, y) => x < 5 ? 255 : 0);
      final rightA = _coordRgba(w, h, blueTag: 250);
      final leftB = _solidRgba(w, h, 255, 255, 0, 128);
      final rightB = _solidRgba(w, h, 0, 0, 0, 0);
      for (final color in [const [0, 0, 0], const [255, 255, 255], const [200, 30, 90]]) {
        for (final legs in [(leftA, rightA), (leftB, rightB)]) {
          final mid = composeDipToColorCoverageLayer(
            width: w, height: h, left: legs.$1, right: legs.$2,
            progress: 0.5, colorRgb: color, rightOpacityQ16: 65536,
          );
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              expect(_px(mid, w, x, y), equals([color[0], color[1], color[2], 255]),
                  reason: 'color $color ($x,$y)');
            }
          }
        }
      }
    });

    test('D5: full coverage phases: p=0.25 / p=0.75 equal E((1-u) D(X) + u K), C=255; other leg irrelevant per phase', () {
      const w = 8, h = 6;
      const color = [200, 30, 90];
      final left = _solidRgba(w, h, 20, 60, 220, 255);
      final right = _solidRgba(w, h, 30, 200, 40, 255);
      final leftAlt = _solidRgba(w, h, 250, 10, 10, 255);
      final rightAlt = _solidRgba(w, h, 5, 5, 250, 255);

      final p1 = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.25, colorRgb: color, rightOpacityQ16: 65536,
      );
      final expP1 = _refDip([20, 60, 220, 255], 1.0, 0.5, color);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          expect(_px(p1, w, x, y), equals(expP1), reason: 'phase1 ($x,$y)');
        }
      }
      final p1AltRight = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: rightAlt,
        progress: 0.25, colorRgb: color, rightOpacityQ16: 65536,
      );
      expect(p1AltRight, equals(p1), reason: 'phase 1 ignores right leg');

      final p2 = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.75, colorRgb: color, rightOpacityQ16: 65536,
      );
      final expP2 = _refDip([30, 200, 40, 255], 1.0, 0.5, color);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          expect(_px(p2, w, x, y), equals(expP2), reason: 'phase2 ($x,$y)');
        }
      }
      final p2AltLeft = composeDipToColorCoverageLayer(
        width: w, height: h, left: leftAlt, right: right,
        progress: 0.75, colorRgb: color, rightOpacityQ16: 65536,
      );
      expect(p2AltLeft, equals(p2), reason: 'phase 2 ignores left leg');

      // Phase 2 with right opacity 0.5: aX = 0.5, u = 0.5 => cOut = 0.75.
      final p2Half = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.75, colorRgb: color, rightOpacityQ16: 32768,
      );
      expect(_px(p2Half, w, 3, 3), equals(_refDip([30, 200, 40, 255], 0.5, 0.5, color)));
    });

    test('D5b: asymmetric phase 2 uses color weight uColor = 2(1 - p): p = 0.625 / 0.875, and approaches right leg as p -> 1', () {
      const w = 8, h = 6;
      const color = [200, 30, 90];
      final left = _solidRgba(w, h, 20, 60, 220, 255);
      final right = _solidRgba(w, h, 30, 200, 40, 255);
      for (final p in [0.625, 0.875]) {
        final uColor = 2.0 * (1.0 - p);
        final out = composeDipToColorCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: p, colorRgb: color, rightOpacityQ16: 65536,
        );
        final exp = _refDip([30, 200, 40, 255], 1.0, uColor, color);
        final inverted = _refDip([30, 200, 40, 255], 1.0, 2.0 * (p - 0.5), color);
        expect(exp, isNot(equals(inverted)), reason: 'p=$p distinguishes uColor from inverted weight');
        expect(_px(out, w, 3, 3), equals(exp), reason: 'phase 2 p=$p uColor=$uColor');
        // PiP uncovered right pixel: cOut = uColor, RGB = color.
        final rightPip = _solidRgba(w, h, 30, 200, 40, 0);
        final outPip = composeDipToColorCoverageLayer(
          width: w, height: h, left: left, right: rightPip,
          progress: p, colorRgb: color, rightOpacityQ16: 65536,
        );
        final pip = _px(outPip, w, 3, 3);
        expect(pip[3], (uColor * 255.0).round(), reason: 'phase 2 PiP coverage p=$p');
        expect(pip.sublist(0, 3), equals(color));
      }
      // Right opacity 0.5 at p = 0.875: aX = 0.5, uColor = 0.25.
      final half = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.875, colorRgb: color, rightOpacityQ16: 32768,
      );
      expect(_px(half, w, 3, 3), equals(_refDip([30, 200, 40, 255], 0.5, 0.25, color)));
      // p -> 1 approaches the right leg (p == 1 handled by D3).
      final near1 = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.999, colorRgb: color, rightOpacityQ16: 65536,
      );
      final n = _px(near1, w, 3, 3);
      expect((n[0] - 30).abs(), lessThanOrEqualTo(2));
      expect((n[1] - 200).abs(), lessThanOrEqualTo(2));
      expect((n[2] - 40).abs(), lessThanOrEqualTo(2));
      expect(n[3], 255);
    });

    test('D6: PiP: C_L=0 at p=0.25 -> cOut=0.5 (~128) RGB = color; C_L=255 blends as D5; C_L=128 premultiplied', () {
      const w = 12, h = 8;
      const color = [200, 30, 90];
      final left = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          final a = x < 4 ? 0 : (x < 8 ? 128 : 255);
          left[i] = a == 0 ? 0 : 20;
          left[i + 1] = a == 0 ? 0 : 60;
          left[i + 2] = a == 0 ? 0 : 220;
          left[i + 3] = a;
        }
      }
      final right = _solidRgba(w, h, 30, 200, 40, 255);
      final out = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.25, colorRgb: color, rightOpacityQ16: 65536,
      );
      final uncovered = _px(out, w, 1, 3);
      expect(uncovered[3], inInclusiveRange(127, 128), reason: 'cOut=0.5 $uncovered');
      expect(uncovered.sublist(0, 3), equals(color), reason: 'uncovered pixel shows dip color');
      expect(_px(out, w, 10, 3), equals(_refDip([20, 60, 220, 255], 1.0, 0.5, color)));
      final partial = _px(out, w, 5, 3);
      expect(partial, equals(_refDip([20, 60, 220, 255], 128 / 255.0, 0.5, color)));
      expect(partial[3], inInclusiveRange(191, 192), reason: 'cOut = 0.5*(128/255)+0.5 $partial');

      // Phase 2 symmetric: right PiP uncovered, p = 0.75 -> cOut = 0.5, RGB = color.
      final rightPip = _solidRgba(w, h, 30, 200, 40, 0);
      final out2 = composeDipToColorCoverageLayer(
        width: w, height: h, left: left, right: rightPip,
        progress: 0.75, colorRgb: color, rightOpacityQ16: 65536,
      );
      final u2 = _px(out2, w, 6, 4);
      expect(u2[3], inInclusiveRange(127, 128));
      expect(u2.sublist(0, 3), equals(color));
    });

    test('D7: upperTrackDipToColorAdmitted & admitMultiTrackLayerTransition(isDipToColorTransition) admission; defaults & G17-G20 unchanged', () {
      final tracks = [
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(upperTrackDipToColorAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isDipToColorTransition: true), isTrue);
      expect(upperTrackDipToColorAdmitted(visibleVideoTracks: tracks, trackId: 'v0', isDipToColorTransition: true), isFalse);
      expect(upperTrackDipToColorAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isDipToColorTransition: false), isFalse);

      for (final fn in [
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isDipToColorTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isCrossDissolve: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isPushTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isSlideTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v0', hasTransition: true),
      ]) {
        expect(fn, returnsNormally);
      }
      expect(
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED')),
      );
      expect(
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isDipToColorTransition: false),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED')),
      );
    });

    test('D8: fail-closed on invalid size, buffer mismatch, out-of-range/non-finite progress, illegal colorRgb', () {
      final ok = _solidRgba(8, 8, 10, 20, 30, 255);
      Matcher code(String c) => throwsA(isA<StudioException>().having((e) => e.code, 'code', c));
      Uint8List run({int w = 8, int h = 8, Uint8List? l, Uint8List? r, double p = 0.25, List<int> c = const [0, 0, 0]}) =>
          composeDipToColorCoverageLayer(width: w, height: h, left: l ?? ok, right: r ?? ok, progress: p, colorRgb: c, rightOpacityQ16: 65536);

      expect(() => run(w: 0, l: Uint8List(0), r: Uint8List(0)), code('FRAME_SIZE_LIMIT'));
      expect(() => run(h: -1), code('FRAME_SIZE_LIMIT'));
      expect(() => run(l: Uint8List(4)), code('S5_TRACK_STACK_SIZE_MISMATCH'));
      expect(() => run(r: Uint8List(300)), code('S5_TRACK_STACK_SIZE_MISMATCH'));
      for (final badP in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(() => run(p: badP), code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'p=$badP');
      }
      for (final badC in [<int>[0, 0], <int>[0, 0, 0, 0], <int>[-1, 0, 0], <int>[0, 256, 0]]) {
        expect(() => run(c: badC), code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'color=$badC');
      }
      // Non-int element: requireValidDipToColorRgb takes Object?.
      expect(
        () => composeDipToColorCoverageLayer(width: 8, height: 8, left: ok, right: ok, progress: 0.25,
            colorRgb: const <int>[0, 0, 0], rightOpacityQ16: 65536),
        returnsNormally,
      );
    });
  });
}
