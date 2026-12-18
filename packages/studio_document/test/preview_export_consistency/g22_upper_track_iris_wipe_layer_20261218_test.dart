import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G22 document-layer tests (D1-D8): pure-Dart upper-track irisWipe
/// transition layer with geometric coverage, hard-edged centered circle
/// per-pixel leg selection identical to irisWipeSelectsIncoming / native
/// render_iris_wipe_frame.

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

bool _same(List<int> a, List<int> b) => a.length == b.length && List.generate(a.length, (i) => a[i] == b[i]).every((v) => v);

const _sizes = [(16, 12), (15, 11)];
const _ps = [0.1, 0.25, 0.5, 0.75, 0.9];

Uint8List _run(int w, int h, Uint8List l, Uint8List r, double p, String mode, {int oR = 65536}) =>
    composeIrisWipeCoverageLayer(width: w, height: h, left: l, right: r, progress: p, mode: mode, rightOpacityQ16: oR);

void main() {
  group('PEC G22 upper-track irisWipe layer (D1-D8)', () {
    test('D1: isIrisWipeTransitionPoint true iff secondary != null && irisWipe != null; others false', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final half = Q(BigInt.one, BigInt.two);
      final iris = IrisWipeTransitionSample(progress: half, mode: 'open');
      final irisPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, iris);
      final irisNoSec = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, null, 0, null, null, null, null, null, null, iris);
      final dissolvePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final pushPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final slidePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final wipePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final dipPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final clockPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null,
          ClockWipeTransitionSample(progress: half, direction: 'cw'));
      final lumaPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null,
          LumaWipeSample(progress: half, softness: 0.1, invert: false));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));

      expect(isIrisWipeTransitionPoint(irisPt), isTrue);
      expect(isIrisWipeTransitionPoint(irisNoSec), isFalse);
      for (final p in [dissolvePt, pushPt, slidePt, wipePt, dipPt, clockPt, lumaPt, plain]) {
        expect(isIrisWipeTransitionPoint(p), isFalse);
      }
      expect(isCrossDissolvePoint(irisPt), isFalse);
      expect(isWipeTransitionPoint(irisPt), isFalse);
      expect(isDipToColorTransitionPoint(irisPt), isFalse);
    });

    test('D2: progress ratio; open/close, p in {0.1..0.9}, even 16x12 & odd 15x11: per-pixel side == irisWipeSelectsIncoming', () {
      final q = IrisWipeTransitionSample(progress: Q(BigInt.one, BigInt.from(4)), mode: 'close');
      expect(irisWipeSampleProgressAsDouble(q), closeTo(0.25, 1e-12));
      expect(irisWipeSampleProgressAsDouble(IrisWipeTransitionSample(progress: Q(BigInt.from(9), BigInt.from(10)), mode: 'open')),
          closeTo(0.9, 1e-12));

      for (final (w, h) in _sizes) {
        final left = _coordRgba(w, h, blueTag: 40, alpha: (x, y) => (x + y) % 3 == 0 ? 0 : ((x % 2 == 0) ? 255 : 128));
        final right = _coordRgba(w, h, blueTag: 220, alpha: (x, y) => (x * y) % 4 == 0 ? 64 : 255);
        for (final mode in ['open', 'close']) {
          for (final p in _ps) {
            final out = _run(w, h, left, right, p, mode);
            var inc = 0;
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                final incoming = irisWipeSelectsIncoming(x, y, w, h, p, mode);
                if (incoming) inc++;
                final o = _px(out, w, x, y);
                final src = _px(incoming ? right : left, w, x, y);
                if (src[3] == 0) {
                  expect(o, equals([0, 0, 0, 0]), reason: '$w x $h $mode p=$p ($x,$y) incoming=$incoming');
                } else {
                  expect(o, equals(src), reason: '$w x $h $mode p=$p ($x,$y) incoming=$incoming');
                }
              }
            }
            expect(inc, greaterThan(0), reason: '$mode p=$p has incoming pixels');
            expect(inc, lessThan(w * h), reason: '$mode p=$p has outgoing pixels');
          }
        }
      }
    });

    test('D3: p=0 byte-exact left (incl. PiP coverage); p=1 right opacity 1 byte-exact right; p=1 right opacity 0.5 scales coverage, RGB unchanged', () {
      const w = 12, h = 8;
      int pipAlpha(int x, int y) => (x >= 2 && x < 10 && y >= 2 && y < 6) ? 255 : (x == 1 ? 128 : 0);
      final left = _coordRgba(w, h, blueTag: 40, alpha: pipAlpha);
      final right = _coordRgba(w, h, blueTag: 220, alpha: (x, y) => (x >= 4 && x < 9) ? 255 : 64);
      for (final mode in ['open', 'close']) {
        expect(_run(w, h, left, right, 0.0, mode), equals(left), reason: '$mode p=0');
        expect(_run(w, h, left, right, 1.0, mode), equals(right), reason: '$mode p=1');
        final half = _run(w, h, left, right, 1.0, mode, oR: 32768);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final r = _px(right, w, x, y);
            final o = _px(half, w, x, y);
            final c = (r[3] * 0.5).round();
            expect(o[3], c, reason: '$mode ($x,$y) coverage * 0.5');
            expect(o.sublist(0, 3), equals(c == 0 ? [0, 0, 0] : r.sublist(0, 3)), reason: '$mode ($x,$y) RGB');
          }
        }
      }
    });

    test('D4: four-quadrant mirror symmetry at p=0.5; open center->right & corner->left, close reversed', () {
      for (final (w, h) in _sizes) {
        final left = _coordRgba(w, h, blueTag: 40);
        final right = _coordRgba(w, h, blueTag: 220);
        for (final mode in ['open', 'close']) {
          final out = _run(w, h, left, right, 0.5, mode);
          bool isRight(int x, int y) => _px(out, w, x, y)[2] == 220;
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final s = isRight(x, y);
              expect(isRight(w - 1 - x, y), s, reason: '$w x $h $mode horizontal mirror ($x,$y)');
              expect(isRight(x, h - 1 - y), s, reason: '$w x $h $mode vertical mirror ($x,$y)');
              expect(isRight(w - 1 - x, h - 1 - y), s, reason: '$w x $h $mode point mirror ($x,$y)');
            }
          }
          final cx = w ~/ 2, cy = h ~/ 2;
          if (mode == 'open') {
            expect(isRight(0, 0), isFalse, reason: 'open corner left');
            // p=0.5 radius = rMax/2; central pixel(s) are well inside the circle for
            // both even and odd canvases -> right leg.
            expect(isRight(cx, cy), isTrue, reason: 'open center right');
          } else {
            expect(isRight(0, 0), isTrue, reason: 'close corner right');
            expect(isRight(cx, cy), isFalse, reason: 'close center left');
          }
        }
      }
    });

    test('D5: boundary d^2 == r^2 ownership (open -> right, close -> left) when present; else per-pixel parity with irisWipeSelectsIncoming', () {
      var boundariesFound = 0;
      for (final (w, h) in _sizes) {
        final left = _coordRgba(w, h, blueTag: 40, alpha: (x, y) => x < w ~/ 2 ? 255 : 200);
        final right = _coordRgba(w, h, blueTag: 220, alpha: (x, y) => y < h ~/ 2 ? 180 : 255);
        final cx = w * 0.5, cy = h * 0.5;
        final rMax = math.sqrt(cx * cx + cy * cy);
        for (final mode in ['open', 'close']) {
          for (var k = 1; k < 40; k++) {
            final p = k / 40.0;
            final radius = mode == 'open' ? p * rMax : (1 - p) * rMax;
            final r2 = radius * radius;
            final out = _run(w, h, left, right, p, mode);
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
                final d2 = dx * dx + dy * dy;
                final incoming = irisWipeSelectsIncoming(x, y, w, h, p, mode);
                final o = _px(out, w, x, y);
                expect(o, equals(_px(incoming ? right : left, w, x, y)), reason: '$w x $h $mode p=$p ($x,$y)');
                if (d2 == r2) {
                  boundariesFound++;
                  expect(o[2], mode == 'open' ? 220 : 40, reason: 'boundary $mode p=$p ($x,$y)');
                }
              }
            }
          }
        }
      }
      print('G22 D5 exact d^2 == r^2 boundary pixels found: $boundariesFound');
    });

    test('D6: PiP: selected leg C=0 -> out C=0 RGB cleared; right opacity 0.5 with C_R=255 selected right -> C=128; partial kept', () {
      // 16x12 at p = 0.5: center inside circle, corners outside.
      const w = 16, h = 12;
      final leftZero = _solidRgba(w, h, 0, 0, 0, 0);
      final rightZero = _solidRgba(w, h, 0, 0, 0, 0);
      final leftFull = _solidRgba(w, h, 20, 60, 220, 255);
      final rightFull = _solidRgba(w, h, 30, 200, 40, 255);

      // open p=0.5: corner (0,0) selects left.
      final o1 = _run(w, h, leftZero, rightFull, 0.5, 'open');
      expect(_px(o1, w, 0, 0), equals([0, 0, 0, 0]), reason: 'left C=0 selected left');
      // open p=0.5: center selects right.
      final o2 = _run(w, h, leftFull, rightZero, 0.5, 'open');
      expect(_px(o2, w, 8, 6), equals([0, 0, 0, 0]), reason: 'right C=0 selected right');
      // close p=0.5: center selects left, corner selects right.
      final c1 = _run(w, h, leftZero, rightFull, 0.5, 'close');
      expect(_px(c1, w, 8, 6), equals([0, 0, 0, 0]), reason: 'close: left C=0 selected left');
      final c2 = _run(w, h, leftFull, rightZero, 0.5, 'close');
      expect(_px(c2, w, 0, 0), equals([0, 0, 0, 0]), reason: 'close: right C=0 selected right');

      final half = _run(w, h, leftFull, rightFull, 0.5, 'open', oR: 32768);
      expect(_px(half, w, 8, 6), equals([30, 200, 40, 128]), reason: 'right opacity 0.5 selected right');
      expect(_px(half, w, 0, 0), equals([20, 60, 220, 255]), reason: 'left unaffected by right opacity');

      final rightPartial = _solidRgba(w, h, 30, 200, 40, 100);
      final leftPartial = _solidRgba(w, h, 20, 60, 220, 77);
      final part = _run(w, h, leftPartial, rightPartial, 0.5, 'open');
      expect(_px(part, w, 8, 6), equals([30, 200, 40, 100]), reason: 'partial right kept');
      expect(_px(part, w, 0, 0), equals([20, 60, 220, 77]), reason: 'partial left kept');
    });

    test('D7: upperTrackIrisWipeAdmitted & admitMultiTrackLayerTransition(isIrisWipeTransition); defaults & G17-G21 unchanged', () {
      final tracks = [
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(upperTrackIrisWipeAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isIrisWipeTransition: true), isTrue);
      expect(upperTrackIrisWipeAdmitted(visibleVideoTracks: tracks, trackId: 'v0', isIrisWipeTransition: true), isFalse);
      expect(upperTrackIrisWipeAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isIrisWipeTransition: false), isFalse);

      for (final fn in [
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isIrisWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isCrossDissolve: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isPushTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isSlideTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isDipToColorTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v0', hasTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: false),
      ]) {
        expect(fn, returnsNormally);
      }
      for (final fn in [
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isIrisWipeTransition: false),
      ]) {
        expect(fn, throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED')));
      }
      // _same referenced to keep helper used.
      expect(_same([1], [1]), isTrue);
    });

    test('D8: fail-closed on invalid size, buffer mismatch, out-of-range/non-finite progress, illegal mode', () {
      final ok = _solidRgba(8, 8, 10, 20, 30, 255);
      Matcher code(String c) => throwsA(isA<StudioException>().having((e) => e.code, 'code', c));
      Uint8List run({int w = 8, int h = 8, Uint8List? l, Uint8List? r, double p = 0.25, Object? mode = 'open'}) =>
          composeIrisWipeCoverageLayer(width: w, height: h, left: l ?? ok, right: r ?? ok, progress: p, mode: mode, rightOpacityQ16: 65536);

      expect(() => run(w: 0, l: Uint8List(0), r: Uint8List(0)), code('FRAME_SIZE_LIMIT'));
      expect(() => run(h: -1), code('FRAME_SIZE_LIMIT'));
      expect(() => run(l: Uint8List(4)), code('S5_TRACK_STACK_SIZE_MISMATCH'));
      expect(() => run(r: Uint8List(300)), code('S5_TRACK_STACK_SIZE_MISMATCH'));
      for (final badP in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(() => run(p: badP), code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'p=$badP');
      }
      for (final badM in <Object?>[null, 1, 'Open', 'in', '', true]) {
        expect(() => run(mode: badM), code('UNSUPPORTED_EDIT_TECHNIQUE'), reason: 'mode=$badM');
      }
      expect(() => run(mode: 'close'), returnsNormally);
    });
  });
}
