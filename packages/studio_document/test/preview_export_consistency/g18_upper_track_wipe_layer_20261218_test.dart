import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G18: pure-Dart upper-track directional wipe coverage layer (D1-D8).

Uint8List _solidLayer(int w, int h, List<int> rgb, int c) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = rgb[0];
    out[i + 1] = rgb[1];
    out[i + 2] = rgb[2];
    out[i + 3] = c;
  }
  return out;
}

List<int> _px(Uint8List rgba, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2], rgba[o + 3]];
}

Matcher _code(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void main() {
  const leftRgb = [20, 60, 220];
  const rightRgb = [30, 210, 70];

  group('PEC G18 pure-Dart upper-track wipe coverage layer (D1-D8)', () {
    test('D1: isWipeTransitionPoint is true only for wipe points with secondary', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));
      final dissolve = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final half = Q(BigInt.one, BigInt.two);
      TimelineVideoPoint wipe(String dir, {bool withSecondary = true}) =>
          TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, withSecondary ? sec : null, 0,
              null, null, null, null, WipeTransitionSample(progress: half, direction: dir));
      final luma = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null,
          LumaWipeSample(progress: half, softness: 0.1, invert: false));
      final push = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final slide = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final dip = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final iris = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null,
          IrisWipeTransitionSample(progress: half, mode: 'open'));
      final clock = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null,
          ClockWipeTransitionSample(progress: half, direction: 'cw'));
      final zoom = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null, null,
          ZoomTransitionSample(progress: half, mode: 'in'));

      expect(isWipeTransitionPoint(plain), isFalse);
      expect(isWipeTransitionPoint(dissolve), isFalse);
      for (final dir in ['left', 'right', 'up', 'down']) {
        expect(isWipeTransitionPoint(wipe(dir)), isTrue, reason: dir);
      }
      expect(isWipeTransitionPoint(wipe('left', withSecondary: false)), isFalse);
      for (final p in [luma, push, slide, dip, iris, clock, zoom]) {
        expect(isWipeTransitionPoint(p), isFalse);
      }
    });

    test('D2: wipeUsesIncomingPixel matches G7 hard-edge rule for all four directions', () {
      const w = 8, h = 6;
      for (final p in [0.25, 0.5, 0.75]) {
        final hb = wipeEvenBoundary(p: p, extent: w);
        final vb = wipeEvenBoundary(p: p, extent: h);
        expect(hb.isEven, isTrue);
        expect(vb.isEven, isTrue);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            bool sel(String dir, int b) => wipeUsesIncomingPixel(
                x: x, y: y, width: w, height: h, boundary: b, direction: dir);
            expect(sel('left', hb), x < hb, reason: 'left p=$p ($x,$y)');
            expect(sel('right', hb), x >= w - hb, reason: 'right p=$p ($x,$y)');
            expect(sel('up', vb), y < vb, reason: 'up p=$p ($x,$y)');
            expect(sel('down', vb), y >= h - vb, reason: 'down p=$p ($x,$y)');
          }
        }
      }
    });

    test('D3: progress 0 equals left layer and progress 1 equals right layer (oR=1)', () {
      const w = 8, h = 4;
      final left = _solidLayer(w, h, leftRgb, 255);
      final right = _solidLayer(w, h, rightRgb, 255);
      left.setRange(0, 4, [0, 0, 0, 0]); // one uncovered left pixel (RGB cleared)
      for (final dir in ['left', 'right', 'up', 'down']) {
        final at0 = composeWipeCoverageLayer(
            width: w, height: h, left: left, right: right,
            progress: 0, direction: dir, rightOpacityQ16: 65536);
        expect(at0, left, reason: '$dir p=0');
        final at1 = composeWipeCoverageLayer(
            width: w, height: h, left: left, right: right,
            progress: 1, direction: dir, rightOpacityQ16: 65536);
        expect(at1, right, reason: '$dir p=1');
      }
    });

    test('D4: fully covered layers at midpoint select left/right pixels per direction with C=255', () {
      const w = 8, h = 8;
      final left = _solidLayer(w, h, leftRgb, 255);
      final right = _solidLayer(w, h, rightRgb, 255);
      final hb = wipeEvenBoundary(p: 0.5, extent: w);
      final vb = wipeEvenBoundary(p: 0.5, extent: h);
      for (final dir in ['left', 'right', 'up', 'down']) {
        final out = composeWipeCoverageLayer(
            width: w, height: h, left: left, right: right,
            progress: 0.5, direction: dir, rightOpacityQ16: 65536);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final incoming = switch (dir) {
              'left' => x < hb,
              'right' => x >= w - hb,
              'up' => y < vb,
              _ => y >= h - vb,
            };
            expect(_px(out, w, x, y), [...(incoming ? rightRgb : leftRgb), 255],
                reason: '$dir ($x,$y)');
          }
        }
      }
    });

    test('D5: PiP coverage: left-selected uncovered pixel has outC=0 and RGB cleared; right-selected has outC=255', () {
      const w = 8, h = 4;
      final left = _solidLayer(w, h, [0, 0, 0], 0); // PiP padding: uncovered
      final right = _solidLayer(w, h, rightRgb, 255);
      final b = wipeEvenBoundary(p: 0.5, extent: w);
      expect(b, greaterThan(0));
      expect(b, lessThan(w));
      final out = composeWipeCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: 0.5, direction: 'left', rightOpacityQ16: 65536);
      expect(_px(out, w, 0, 1), [30, 210, 70, 255]); // x=0 < b -> incoming right
      expect(_px(out, w, w - 1, 1), [0, 0, 0, 0]); // x=W-1 >= b -> left, uncovered
    });

    test('D6: right clip opacity 0.5 attenuates incoming coverage only, RGB unchanged', () {
      const w = 8, h = 4;
      final left = _solidLayer(w, h, leftRgb, 255);
      final right = _solidLayer(w, h, rightRgb, 200);
      final out = composeWipeCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: 0.5, direction: 'left', rightOpacityQ16: 32768);
      expect(_px(out, w, 0, 1), [30, 210, 70, (200 * 0.5).round()]);
      expect(_px(out, w, w - 1, 1), [20, 60, 220, 255]);
      final full = composeWipeCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: 1, direction: 'left', rightOpacityQ16: 32768);
      expect(_px(full, w, 3, 2), [30, 210, 70, 100]);
    });

    test('D7: admission admits upper-track wipe and still refuses upper-track push', () {
      final tracks = <Map<String, dynamic>>[
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(upperTrackWipeAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isWipeTransition: true), isTrue);
      expect(upperTrackWipeAdmitted(visibleVideoTracks: tracks, trackId: 'v0', isWipeTransition: true), isFalse);
      expect(upperTrackWipeAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isWipeTransition: false), isFalse);
      admitMultiTrackLayerTransition(
        visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isWipeTransition: true);
      // Default (upper push / other non-dissolve, non-wipe) still refused.
      expect(
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true),
        _code('S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
      );
      // G17 dissolve admission unchanged.
      admitMultiTrackLayerTransition(
        visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isCrossDissolve: true);
    });

    test('D8: invalid inputs fail closed with planned codes', () {
      final ok = Uint8List(8 * 4 * 4);
      expect(
        () => composeWipeCoverageLayer(
            width: 8, height: 4, left: ok, right: Uint8List(4),
            progress: 0.5, direction: 'left', rightOpacityQ16: 65536),
        _code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      for (final badDir in ['diagonal', '', 'LEFT']) {
        expect(
          () => composeWipeCoverageLayer(
              width: 8, height: 4, left: ok, right: ok,
              progress: 0.5, direction: badDir, rightOpacityQ16: 65536),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: badDir,
        );
      }
      for (final badP in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(
          () => composeWipeCoverageLayer(
              width: 8, height: 4, left: ok, right: ok,
              progress: badP, direction: 'left', rightOpacityQ16: 65536),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: '$badP',
        );
      }
      // Odd horizontal extent (width=7).
      final odd = Uint8List(7 * 4 * 4);
      expect(
        () => composeWipeCoverageLayer(
            width: 7, height: 4, left: odd, right: odd,
            progress: 0.5, direction: 'left', rightOpacityQ16: 65536),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      // Odd vertical extent (height=5) for a vertical direction.
      final oddV = Uint8List(8 * 5 * 4);
      expect(
        () => composeWipeCoverageLayer(
            width: 8, height: 5, left: oddV, right: oddV,
            progress: 0.5, direction: 'down', rightOpacityQ16: 65536),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => composeWipeCoverageLayer(
            width: 0, height: 4, left: Uint8List(0), right: Uint8List(0),
            progress: 0.5, direction: 'left', rightOpacityQ16: 65536),
        _code('FRAME_SIZE_LIMIT'),
      );
    });
  });
}
