import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G19: pure-Dart upper-track directional push coverage layer (D1-D8).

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

/// Layer whose RGB encodes its own source coordinate: R = 10*x, G = 10*y,
/// B = leg marker. Coverage C constant.
Uint8List _coordLayer(int w, int h, int marker, int c) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final o = (y * w + x) * 4;
      out[o] = 10 * x;
      out[o + 1] = 10 * y;
      out[o + 2] = marker;
      out[o + 3] = c;
    }
  }
  return out;
}

List<int> _px(Uint8List rgba, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2], rgba[o + 3]];
}

Matcher _code(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

/// Independent reference of native render_push_frame source-coordinate rule
/// (studio_media.cpp:790-826). Returns (fromRight, srcX, srcY) or null.
({bool fromRight, int sx, int sy})? _refSource(
    int x, int y, int w, int h, double p, String dir) {
  final horizontal = dir == 'left' || dir == 'right';
  final extent = horizontal ? w : h;
  var s = pushEvenDisplacement(p: p, extent: extent);
  if (dir == 'right' || dir == 'down') s = -s;
  if (horizontal) {
    final sx = x + s;
    final ox = dir == 'left' ? x + s - w : x + s + w;
    if (sx >= 0 && sx < w) return (fromRight: false, sx: sx, sy: y);
    if (ox >= 0 && ox < w) return (fromRight: true, sx: ox, sy: y);
    return null;
  }
  final sy = y + s;
  final oy = dir == 'up' ? y + s - h : y + s + h;
  if (sy >= 0 && sy < h) return (fromRight: false, sx: x, sy: sy);
  if (oy >= 0 && oy < h) return (fromRight: true, sx: x, sy: oy);
  return null;
}

void main() {
  const leftRgb = [20, 60, 220];
  const rightRgb = [30, 210, 70];
  const dirs = ['left', 'right', 'up', 'down'];

  group('PEC G19 pure-Dart upper-track push coverage layer (D1-D8)', () {
    test('D1: isPushTransitionPoint is true only for push points with secondary', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));
      final dissolve = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final half = Q(BigInt.one, BigInt.two);
      TimelineVideoPoint push(String dir, {bool withSecondary = true}) =>
          TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, withSecondary ? sec : null, 0, null, null,
              PushTransitionSample(progress: half, direction: dir));
      final wipe = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0,
          null, null, null, null, WipeTransitionSample(progress: half, direction: 'left'));
      final slide = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));

      expect(isPushTransitionPoint(plain), isFalse);
      expect(isPushTransitionPoint(dissolve), isFalse);
      for (final dir in dirs) {
        expect(isPushTransitionPoint(push(dir)), isTrue, reason: dir);
      }
      expect(isPushTransitionPoint(push('left', withSecondary: false)), isFalse);
      for (final p in [wipe, slide]) {
        expect(isPushTransitionPoint(p), isFalse);
      }
    });

    test('D2: four directions x early/mid/late: per-pixel leg and source coordinate match native push rule, displacement even', () {
      const w = 8, h = 6;
      final left = _coordLayer(w, h, 10, 255);
      final right = _coordLayer(w, h, 200, 255);
      for (final p in [0.2, 0.5, 0.8]) {
        for (final dir in dirs) {
          final horizontal = dir == 'left' || dir == 'right';
          final s = pushEvenDisplacement(p: p, extent: horizontal ? w : h);
          expect(s.isEven, isTrue, reason: '$dir p=$p s=$s');
          final out = composePushCoverageLayer(
              width: w, height: h, left: left, right: right,
              progress: p, direction: dir, rightOpacityQ16: 65536);
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final ref = _refSource(x, y, w, h, p, dir);
              expect(ref, isNotNull, reason: '$dir p=$p ($x,$y) reference uncovered');
              expect(_px(out, w, x, y),
                  [10 * ref!.sx, 10 * ref.sy, ref.fromRight ? 200 : 10, 255],
                  reason: '$dir p=$p ($x,$y)');
            }
          }
        }
      }
    });

    test('D3: progress 0 equals left layer and progress 1 equals right layer (oR=1)', () {
      const w = 8, h = 4;
      final left = _solidLayer(w, h, leftRgb, 255);
      final right = _solidLayer(w, h, rightRgb, 255);
      left.setRange(0, 4, [0, 0, 0, 0]); // one uncovered left pixel (RGB cleared)
      for (final dir in dirs) {
        final at0 = composePushCoverageLayer(
            width: w, height: h, left: left, right: right,
            progress: 0, direction: dir, rightOpacityQ16: 65536);
        expect(at0, left, reason: '$dir p=0');
        final at1 = composePushCoverageLayer(
            width: w, height: h, left: left, right: right,
            progress: 1, direction: dir, rightOpacityQ16: 65536);
        expect(at1, right, reason: '$dir p=1');
      }
    });

    test('D4: fully covered layers at midpoint place both legs by the even displacement', () {
      const w = 8, h = 8;
      final left = _solidLayer(w, h, leftRgb, 255);
      final right = _solidLayer(w, h, rightRgb, 255);
      final s = pushEvenDisplacement(p: 0.5, extent: w);
      expect(s, 4);
      for (final dir in dirs) {
        final out = composePushCoverageLayer(
            width: w, height: h, left: left, right: right,
            progress: 0.5, direction: dir, rightOpacityQ16: 65536);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            // left: outgoing occupies [0, extent-s); right/down: incoming occupies [0, s).
            final incoming = switch (dir) {
              'left' => x >= w - s,
              'right' => x < s,
              'up' => y >= h - s,
              _ => y < s,
            };
            expect(_px(out, w, x, y), [...(incoming ? rightRgb : leftRgb), 255],
                reason: '$dir ($x,$y)');
          }
        }
      }
    });

    test('D5: PiP coverage: pixel moved from an uncovered source has outC=0 and RGB cleared', () {
      const w = 8, h = 4;
      final left = _solidLayer(w, h, [0, 0, 0], 0); // PiP padding: uncovered
      final right = _solidLayer(w, h, rightRgb, 255);
      final out = composePushCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: 0.5, direction: 'left', rightOpacityQ16: 65536);
      // s=4: x in [0,4) shows left moved from x+4 (uncovered); x in [4,8) shows right.
      expect(_px(out, w, 1, 1), [0, 0, 0, 0]);
      expect(_px(out, w, 6, 1), [30, 210, 70, 255]);

      // Partially covered left: covered only for source x >= 4.
      final partial = _coordLayer(w, h, 10, 255);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < 4; x++) {
          final o = (y * w + x) * 4;
          partial[o] = 0;
          partial[o + 1] = 0;
          partial[o + 2] = 0;
          partial[o + 3] = 0;
        }
      }
      final out2 = composePushCoverageLayer(
          width: w, height: h, left: partial, right: right,
          progress: 0.25, direction: 'left', rightOpacityQ16: 65536);
      // s=2: x in [0,6) shows left at x+2; x in [6,8) shows right at x-6.
      expect(_px(out2, w, 1, 2), [0, 0, 0, 0]); // source x=3 uncovered
      expect(_px(out2, w, 2, 2), [40, 20, 10, 255]); // source x=4 covered
      expect(_px(out2, w, 7, 2), [30, 210, 70, 255]);
    });

    test('D6: right clip opacity 0.5 attenuates coverage taken from right layer only, RGB unchanged', () {
      const w = 8, h = 4;
      final left = _solidLayer(w, h, leftRgb, 255);
      final right = _solidLayer(w, h, rightRgb, 200);
      final out = composePushCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: 0.5, direction: 'left', rightOpacityQ16: 32768);
      expect(_px(out, w, 1, 1), [20, 60, 220, 255]);
      expect(_px(out, w, 6, 1), [30, 210, 70, 100]);
      final full = composePushCoverageLayer(
          width: w, height: h, left: left, right: right,
          progress: 1, direction: 'up', rightOpacityQ16: 32768);
      expect(_px(full, w, 3, 2), [30, 210, 70, 100]);
    });

    test('D7: admission admits upper-track push and still refuses upper-track slide', () {
      final tracks = <Map<String, dynamic>>[
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(upperTrackPushAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isPushTransition: true), isTrue);
      expect(upperTrackPushAdmitted(visibleVideoTracks: tracks, trackId: 'v0', isPushTransition: true), isFalse);
      expect(upperTrackPushAdmitted(visibleVideoTracks: tracks, trackId: 'v1', isPushTransition: false), isFalse);
      admitMultiTrackLayerTransition(
        visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isPushTransition: true);
      // Upper slide / other non-dissolve, non-wipe, non-push still refused.
      expect(
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true),
        _code('S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
      );
      // G17 dissolve and G18 wipe admission unchanged.
      admitMultiTrackLayerTransition(
        visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isCrossDissolve: true);
      admitMultiTrackLayerTransition(
        visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isWipeTransition: true);
      // Bottom track push admitted as before.
      admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v0', hasTransition: true);
    });

    test('D8: invalid inputs fail closed with planned codes', () {
      final ok = Uint8List(8 * 4 * 4);
      expect(
        () => composePushCoverageLayer(
            width: 8, height: 4, left: ok, right: Uint8List(4),
            progress: 0.5, direction: 'left', rightOpacityQ16: 65536),
        _code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      for (final badDir in ['diagonal', '', 'LEFT']) {
        expect(
          () => composePushCoverageLayer(
              width: 8, height: 4, left: ok, right: ok,
              progress: 0.5, direction: badDir, rightOpacityQ16: 65536),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: badDir,
        );
      }
      for (final badP in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(
          () => composePushCoverageLayer(
              width: 8, height: 4, left: ok, right: ok,
              progress: badP, direction: 'left', rightOpacityQ16: 65536),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'),
          reason: '$badP',
        );
      }
      final odd = Uint8List(7 * 4 * 4);
      expect(
        () => composePushCoverageLayer(
            width: 7, height: 4, left: odd, right: odd,
            progress: 0.5, direction: 'left', rightOpacityQ16: 65536),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      final oddV = Uint8List(8 * 5 * 4);
      expect(
        () => composePushCoverageLayer(
            width: 8, height: 5, left: oddV, right: oddV,
            progress: 0.5, direction: 'down', rightOpacityQ16: 65536),
        _code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => composePushCoverageLayer(
            width: 0, height: 4, left: Uint8List(0), right: Uint8List(0),
            progress: 0.5, direction: 'left', rightOpacityQ16: 65536),
        _code('FRAME_SIZE_LIMIT'),
      );
    });
  });
}
