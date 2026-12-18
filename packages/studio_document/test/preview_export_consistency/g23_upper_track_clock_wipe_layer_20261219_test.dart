import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G23 document-layer tests (D1-D8): pure-Dart upper-track clockWipe
/// transition layer with geometric coverage, hard-edged 12-o'clock polar
/// sector per-pixel leg selection identical to clockWipeSelectsIncoming /
/// native render_clock_wipe_frame.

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
Uint8List _coordRgba(
  int w,
  int h, {
  required int blueTag,
  int Function(int x, int y)? alpha,
}) {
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

bool _same(List<int> a, List<int> b) =>
    a.length == b.length &&
    List.generate(a.length, (i) => a[i] == b[i]).every((v) => v);

const _sizes = [(16, 12), (15, 11)];
const _ps = [0.1, 0.25, 0.5, 0.75, 0.9];

Uint8List _run(
  int w,
  int h,
  Uint8List l,
  Uint8List r,
  double p,
  String direction, {
  int oR = 65536,
}) =>
    composeClockWipeCoverageLayer(
      width: w,
      height: h,
      left: l,
      right: r,
      progress: p,
      direction: direction,
      rightOpacityQ16: oR,
    );

void main() {
  group('PEC G23 upper-track clockWipe layer (D1-D8)', () {
    test('D1: isClockWipeTransitionPoint true iff secondary != null && clockWipe != null; others false', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final half = Q(BigInt.one, BigInt.two);
      final cw = ClockWipeTransitionSample(progress: half, direction: 'clockwise');
      final clockPt = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null, cw,
      );
      final clockNoSec = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, null, 0, null, null, null, null, null, null, null, cw,
      );
      final dissolvePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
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
      final zoomPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null, null,
          ZoomTransitionSample(progress: half, mode: 'zoomIn'));
      final lumaPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null,
          LumaWipeSample(progress: half, softness: 0.1, invert: false));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));

      expect(isClockWipeTransitionPoint(clockPt), isTrue);
      expect(isClockWipeTransitionPoint(clockNoSec), isFalse);
      for (final p in [dissolvePt, pushPt, slidePt, wipePt, dipPt, irisPt, zoomPt, lumaPt, plain]) {
        expect(isClockWipeTransitionPoint(p), isFalse);
      }
      expect(isCrossDissolvePoint(clockPt), isFalse);
      expect(isIrisWipeTransitionPoint(clockPt), isFalse);
    });

    test('D2: clockWipeSampleProgressAsDouble & pixel-exact leg selection vs clockWipeSelectsIncoming (even & odd)', () {
      final sample = ClockWipeTransitionSample(
        progress: Q(BigInt.from(3), BigInt.from(8)),
        direction: 'clockwise',
      );
      expect(clockWipeSampleProgressAsDouble(sample), closeTo(0.375, 1e-12));

      for (final (w, h) in _sizes) {
        final l = _coordRgba(w, h, blueTag: 10);
        final r = _coordRgba(w, h, blueTag: 220);
        for (final dir in ['clockwise', 'counterClockwise']) {
          for (final p in _ps) {
            final out = _run(w, h, l, r, p, dir);
            var incCount = 0;
            var outCount = 0;
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                final inc = clockWipeSelectsIncoming(x, y, w, h, p, dir);
                final px = _px(out, w, x, y);
                final expected = inc ? _px(r, w, x, y) : _px(l, w, x, y);
                expect(px, expected, reason: 'size=${w}x$h dir=$dir p=$p ($x,$y) inc=$inc');
                if (inc) {
                  incCount++;
                } else {
                  outCount++;
                }
              }
            }
            expect(incCount, greaterThan(0), reason: 'dir=$dir p=$p must have incoming pixels');
            expect(outCount, greaterThan(0), reason: 'dir=$dir p=$p must have outgoing pixels');
          }
        }
      }
    });

    test('D3: endpoints p=0 byte-exact left (with PiP); p=1 right (oR=1 byte-exact, oR=0.5 scaled coverage)', () {
      const w = 16, h = 12;
      final l = _coordRgba(w, h, blueTag: 20, alpha: (x, y) => (x >= 4 && x < 12) ? 200 : 0);
      final r = _coordRgba(w, h, blueTag: 200, alpha: (x, y) => (y >= 3 && y < 9) ? 255 : 0);

      for (final dir in ['clockwise', 'counterClockwise']) {
        final out0 = _run(w, h, l, r, 0.0, dir, oR: 32768);
        expect(out0, l, reason: 'p=0 must be byte-exact copy of left');

        final out1Full = _run(w, h, l, r, 1.0, dir, oR: 65536);
        expect(out1Full, r, reason: 'p=1 oR=1 must be byte-exact copy of right');

        final out1Half = _run(w, h, l, r, 1.0, dir, oR: 32768);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final rp = _px(r, w, x, y);
            final op = _px(out1Half, w, x, y);
            if (rp[3] == 0) {
              expect(op, [0, 0, 0, 0], reason: 'zero coverage clears RGB');
            } else {
              expect(op[0], rp[0]);
              expect(op[1], rp[1]);
              expect(op[2], rp[2]);
              expect(op[3], 128);
            }
          }
        }
      }
    });

    test('D4: counterClockwise is horizontal mirror of clockwise; quadrant & half-plane sweeps', () {
      for (final (w, h) in _sizes) {
        final l = _solidRgba(w, h, 10, 20, 30, 255);
        final r = _solidRgba(w, h, 200, 210, 220, 255);
        for (final p in _ps) {
          final cw = _run(w, h, l, r, p, 'clockwise');
          final ccw = _run(w, h, l, r, p, 'counterClockwise');
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final mx = w - 1 - x;
              expect(_px(ccw, w, x, y), _px(cw, w, mx, y),
                  reason: 'mirror mismatch size=${w}x$h p=$p ($x,$y) vs ($mx,$y)');
            }
          }
        }
      }

      // 16x12 even canvas: cx=8, cy=6.
      const w = 16, h = 12;
      final l = _solidRgba(w, h, 10, 20, 30, 255);
      final r = _solidRgba(w, h, 200, 210, 220, 255);
      final cw25 = _run(w, h, l, r, 0.25, 'clockwise');
      // Upper-right quadrant (x >= 8, y < 6) -> right; other quadrants -> left.
      expect(_px(cw25, w, 12, 2), [200, 210, 220, 255]); // upper-right -> B
      expect(_px(cw25, w, 12, 9), [10, 20, 30, 255]);    // lower-right -> A
      expect(_px(cw25, w, 3, 9), [10, 20, 30, 255]);     // lower-left -> A
      expect(_px(cw25, w, 3, 2), [10, 20, 30, 255]);     // upper-left -> A

      // clockwise p=0.5: 12-to-6 o'clock clockwise side (right half x >= 8) -> B; left half (x < 8) -> A.
      final cw50 = _run(w, h, l, r, 0.5, 'clockwise');
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          expect(_px(cw50, w, x, y), x >= 8 ? [200, 210, 220, 255] : [10, 20, 30, 255]);
        }
      }

      // Odd canvas 15x11: center pixel (7, 5) has dx=0, dy=0 -> theta=0 < sweep -> right for any p > 0.
      final lOdd = _solidRgba(15, 11, 10, 20, 30, 255);
      final rOdd = _solidRgba(15, 11, 200, 210, 220, 255);
      for (final dir in ['clockwise', 'counterClockwise']) {
        final outOdd = _run(15, 11, lOdd, rOdd, 0.1, dir);
        expect(_px(outOdd, 15, 7, 5), [200, 210, 220, 255],
            reason: 'odd center pixel theta=0 selects incoming for p>0');
      }
    });

    test('D5: boundary ownership at p=0.25/0.5/0.75 (theta == sweep -> outgoing A) and byte-exact RGB+coverage', () {
      // Odd 15x11 has pixel centers directly on the 3/6/9 o'clock axes:
      // cx=7.5, cy=5.5 -> y=5 gives dy=0 (3 o'clock x>7, 9 o'clock x<7); x=7 gives dx=0 (6 o'clock y>5).
      const w = 15, h = 11;
      final l = _coordRgba(w, h, blueTag: 33, alpha: (x, y) => 211);
      final r = _coordRgba(w, h, blueTag: 199, alpha: (x, y) => 177);

      final checks = <(String, double, int, int, String)>[
        ('clockwise', 0.25, 10, 5, "3 o'clock ray"),
        ('clockwise', 0.5, 7, 8, "6 o'clock ray"),
        ('clockwise', 0.75, 3, 5, "9 o'clock ray"),
        ('counterClockwise', 0.25, 3, 5, "ccw 9 o'clock ray"),
        ('counterClockwise', 0.5, 7, 8, "ccw 6 o'clock ray"),
        ('counterClockwise', 0.75, 10, 5, "ccw 3 o'clock ray"),
      ];
      for (final (dir, p, bx, by, label) in checks) {
        final out = _run(w, h, l, r, p, dir);
        // Verify exact reference agreement and theta == sweep -> outgoing A.
        final refIncoming = clockWipeSelectsIncoming(bx, by, w, h, p, dir);
        expect(refIncoming, isFalse, reason: '$label ($dir p=$p) must have theta == sweep -> outgoing A');
        expect(_px(out, w, bx, by), _px(l, w, bx, by),
            reason: '$label ($dir p=$p) must copy left byte-for-byte');
        // Full frame byte-exact check against clockWipeSelectsIncoming.
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final inc = clockWipeSelectsIncoming(x, y, w, h, p, dir);
            expect(_px(out, w, x, y), inc ? _px(r, w, x, y) : _px(l, w, x, y));
          }
        }
      }
    });

    test('D6: PiP coverage preservation, C=0 RGB clearing, rightOpacity attenuation, partial coverage kept', () {
      const w = 16, h = 12;
      // Left has coverage only in x in [2, 6), partial alpha 123 at x=2, 255 elsewhere in strip.
      final l = _coordRgba(w, h, blueTag: 40, alpha: (x, y) {
        if (x < 2 || x >= 6) return 0;
        return x == 2 ? 123 : 255;
      });
      // Right has coverage only in x in [10, 14), partial alpha 140 at x=10, 255 elsewhere in strip.
      final r = _coordRgba(w, h, blueTag: 210, alpha: (x, y) {
        if (x < 10 || x >= 14) return 0;
        return x == 10 ? 140 : 255;
      });

      // clockwise p=0.5: x < 8 -> left, x >= 8 -> right.
      final out = _run(w, h, l, r, 0.5, 'clockwise', oR: 32768);
      // Left selected & C_L == 0 -> [0,0,0,0]
      expect(_px(out, w, 0, 4), [0, 0, 0, 0]);
      // Left selected & partial coverage 123 -> preserved verbatim
      expect(_px(out, w, 2, 4), _px(l, w, 2, 4));
      expect(_px(out, w, 2, 4)[3], 123);
      // Right selected & C_R == 0 -> [0,0,0,0]
      expect(_px(out, w, 9, 4), [0, 0, 0, 0]);
      // Right selected & C_R == 255 & oR=0.5 -> C = 128, RGB from right
      final rFull = _px(r, w, 12, 4);
      expect(_px(out, w, 12, 4), [rFull[0], rFull[1], rFull[2], 128]);
      // Right selected & partial C_R == 140 & oR=0.5 -> C = 70, RGB from right
      final rPart = _px(r, w, 10, 4);
      expect(_px(out, w, 10, 4), [rPart[0], rPart[1], rPart[2], 70]);
    });

    test('D7: upperTrackClockWipeAdmitted & admitMultiTrackLayerTransition; G17-G22 unchanged', () {
      final tracks = <Map<String, dynamic>>[
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(
        upperTrackClockWipeAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          isClockWipeTransition: true,
        ),
        isTrue,
      );
      expect(
        upperTrackClockWipeAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v0',
          isClockWipeTransition: true,
        ),
        isFalse,
      );
      expect(
        upperTrackClockWipeAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          isClockWipeTransition: false,
        ),
        isFalse,
      );

      for (final fn in [
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isClockWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isCrossDissolve: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isPushTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isSlideTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isDipToColorTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isIrisWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v0', hasTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: false),
      ]) {
        expect(fn, returnsNormally);
      }

      for (final fn in [
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isClockWipeTransition: false),
      ]) {
        expect(
          fn,
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED',
            ),
          ),
        );
      }
      expect(_same([1], [1]), isTrue);
    });

    test('D8: fail-closed on invalid size, buffer mismatch, out-of-range/non-finite progress, illegal direction', () {
      final ok = _solidRgba(8, 8, 10, 20, 30, 255);
      Matcher code(String c) =>
          throwsA(isA<StudioException>().having((e) => e.code, 'code', c));
      Uint8List run({
        int w = 8,
        int h = 8,
        Uint8List? l,
        Uint8List? r,
        double p = 0.25,
        Object? direction = 'clockwise',
      }) =>
          composeClockWipeCoverageLayer(
            width: w,
            height: h,
            left: l ?? ok,
            right: r ?? ok,
            progress: p,
            direction: direction,
            rightOpacityQ16: 65536,
          );

      expect(() => run(w: 0, l: Uint8List(0), r: Uint8List(0)), code('FRAME_SIZE_LIMIT'));
      expect(() => run(h: -1), code('FRAME_SIZE_LIMIT'));
      expect(() => run(l: Uint8List(4)), code('S5_TRACK_STACK_SIZE_MISMATCH'));
      expect(() => run(r: Uint8List(300)), code('S5_TRACK_STACK_SIZE_MISMATCH'));
      for (final badP in [-0.1, 1.1, double.nan, double.infinity, double.negativeInfinity]) {
        expect(() => run(p: badP), code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'p=$badP');
      }
      for (final badDir in <Object?>[null, 1, 'cw', 'ccw', 'Clockwise', 'counterclockwise', '', true]) {
        expect(() => run(direction: badDir), code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'direction=$badDir');
      }
      expect(() => run(direction: 'clockwise'), returnsNormally);
      expect(() => run(direction: 'counterClockwise'), returnsNormally);
    });
  });
}
