import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G20 document-layer tests (D1-D8): pure-Dart upper-track directional
/// slide transition layer with geometric coverage and linear-light source-over
/// compositing (incoming slides in over stationary outgoing).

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

/// Horizontal/vertical ramp encoding (x, y) in R/G channels so exact source
/// coordinates are verifiable pixel by pixel.
Uint8List _coordRgba(int w, int h, {required int blueTag, int alpha = 255}) {
  final buf = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      buf[i] = (x * 16).clamp(0, 255);
      buf[i + 1] = (y * 24).clamp(0, 255);
      buf[i + 2] = blueTag;
      buf[i + 3] = alpha;
    }
  }
  return buf;
}

List<int> _px(Uint8List buf, int w, int x, int y) {
  final i = (y * w + x) * 4;
  return [buf[i], buf[i + 1], buf[i + 2], buf[i + 3]];
}

void main() {
  group('PEC G20 upper-track slide layer (D1-D8)', () {
    test('D1: isSlideTransitionPoint true iff secondary != null && slide != null', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final half = Q(BigInt.one, BigInt.two);
      final slidePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final pushPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final wipePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final dissolvePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final noSecondary = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, null, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));

      expect(isSlideTransitionPoint(slidePt), isTrue);
      expect(slideSampleProgressAsDouble(slidePt.slide!), 0.5);
      expect(isSlideTransitionPoint(pushPt), isFalse);
      expect(isSlideTransitionPoint(wipePt), isFalse);
      expect(isSlideTransitionPoint(dissolvePt), isFalse);
      expect(isSlideTransitionPoint(noSecondary), isFalse);
    });

    test('D2: four directions x early/mid/late coverage region, incoming source coords, even non-negative s', () {
      const w = 16, h = 10;
      for (final dir in ['left', 'right', 'up', 'down']) {
        final horiz = dir == 'left' || dir == 'right';
        final extent = horiz ? w : h;
        for (final p in [0.2, 0.5, 0.8]) {
          final s = slideEvenDisplacement(p: p, extent: extent);
          expect(s.isEven, isTrue);
          expect(s, greaterThanOrEqualTo(0));
          expect(s, lessThanOrEqualTo(extent));

          var coveredCount = 0;
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final src = slideSourceForPixel(
                x: x,
                y: y,
                width: w,
                height: h,
                s: s,
                direction: dir,
              );
              final expectedCovered = switch (dir) {
                'left' => x < s,
                'right' => x >= w - s,
                'up' => y < s,
                'down' => y >= h - s,
                _ => false,
              };
              if (!expectedCovered) {
                expect(src, isNull, reason: '$dir p=$p ($x,$y) should not be covered');
              } else {
                coveredCount++;
                expect(src, isNotNull, reason: '$dir p=$p ($x,$y) should be covered');
                final expSx = switch (dir) {
                  'left' => x + w - s,
                  'right' => x - w + s,
                  _ => x,
                };
                final expSy = switch (dir) {
                  'up' => y + h - s,
                  'down' => y - h + s,
                  _ => y,
                };
                expect(src!.sx, expSx, reason: '$dir p=$p ($x,$y) sx');
                expect(src.sy, expSy, reason: '$dir p=$p ($x,$y) sy');
              }
            }
          }
          expect(coveredCount, horiz ? s * h : s * w,
              reason: '$dir p=$p covered area must equal s * cross-extent');
        }
      }
    });

    test('D3: progress=0 equals outgoing; progress=1 with full incoming coverage & opacity=1 equals incoming', () {
      const w = 12, h = 8;
      final outLeg = _coordRgba(w, h, blueTag: 40);
      final inLeg = _coordRgba(w, h, blueTag: 220);

      for (final dir in ['left', 'right', 'up', 'down']) {
        final at0 = composeSlideCoverageLayer(
          width: w,
          height: h,
          outgoing: outLeg,
          incoming: inLeg,
          progress: 0.0,
          direction: dir,
          incomingOpacityQ16: 65536,
        );
        expect(at0, equals(outLeg), reason: '$dir p=0 must equal outgoing');

        final at1 = composeSlideCoverageLayer(
          width: w,
          height: h,
          outgoing: outLeg,
          incoming: inLeg,
          progress: 1.0,
          direction: dir,
          incomingOpacityQ16: 65536,
        );
        expect(at1, equals(inLeg), reason: '$dir p=1 must equal incoming');
      }
    });

    test('D4: full coverage midpoint: covered region has shifted incoming, uncovered keeps stationary outgoing, differs from push', () {
      const w = 12, h = 8;
      final outLeg = _coordRgba(w, h, blueTag: 30);
      final inLeg = _coordRgba(w, h, blueTag: 210);

      final slid = composeSlideCoverageLayer(
        width: w,
        height: h,
        outgoing: outLeg,
        incoming: inLeg,
        progress: 0.5,
        direction: 'left',
        incomingOpacityQ16: 65536,
      );
      // s = 6: x in [0, 6) covered by incoming sx = x + 6; x in [6, 12) keeps outgoing (x, y).
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < 6; x++) {
          expect(_px(slid, w, x, y), equals(_px(inLeg, w, x + 6, y)));
        }
        for (var x = 6; x < w; x++) {
          expect(_px(slid, w, x, y), equals(_px(outLeg, w, x, y)));
        }
      }

      // Same inputs through push must produce a different frame (anti-misuse).
      final pushed = composePushCoverageLayer(
        width: w,
        height: h,
        left: outLeg,
        right: inLeg,
        progress: 0.5,
        direction: 'left',
        rightOpacityQ16: 65536,
      );
      expect(slid, isNot(equals(pushed)));
    });

    test('D5: PiP: covered region with incoming C_I=0 keeps outgoing; both uncovered outputs C=0 and zeroed RGB', () {
      const w = 12, h = 8;
      // Outgoing covers only y in [2, 6), x in [2, 10) with blue.
      final outLeg = Uint8List(w * h * 4);
      for (var y = 2; y < 6; y++) {
        for (var x = 2; x < 10; x++) {
          final i = (y * w + x) * 4;
          outLeg[i] = 10;
          outLeg[i + 1] = 20;
          outLeg[i + 2] = 200;
          outLeg[i + 3] = 255;
        }
      }
      // Incoming covers only x in [8, 10), y in [2, 6) with green.
      final inLeg = Uint8List(w * h * 4);
      for (var y = 2; y < 6; y++) {
        for (var x = 8; x < 10; x++) {
          final i = (y * w + x) * 4;
          inLeg[i] = 15;
          inLeg[i + 1] = 210;
          inLeg[i + 2] = 25;
          inLeg[i + 3] = 255;
        }
      }
      // Set non-zero stale RGB on an uncovered pixel to prove RGB is cleared when C=0.
      outLeg[0] = 99;
      outLeg[1] = 88;
      outLeg[2] = 77;
      outLeg[3] = 0;

      // left, p=0.5 => s=6. Covered x in [0,6) samples incoming sx = x + 6 in [6,12).
      final slid = composeSlideCoverageLayer(
        width: w,
        height: h,
        outgoing: outLeg,
        incoming: inLeg,
        progress: 0.5,
        direction: 'left',
        incomingOpacityQ16: 65536,
      );

      // (0, 0): covered (sx=6, sy=0), incoming C_I=0, outgoing C_O=0 => [0,0,0,0].
      expect(_px(slid, w, 0, 0), equals([0, 0, 0, 0]));
      // (4, 3): covered (sx=10, sy=3), incoming C_I=0, outgoing C_O=255 => keeps outgoing blue!
      expect(_px(slid, w, 4, 3), equals([10, 20, 200, 255]));
      // (2, 3): covered (sx=8, sy=3), incoming C_I=255 => incoming green covers outgoing blue!
      expect(_px(slid, w, 2, 3), equals([15, 210, 25, 255]));
      // (8, 3): uncovered (x >= 6) => keeps outgoing blue!
      expect(_px(slid, w, 8, 3), equals([10, 20, 200, 255]));
      // (11, 7): uncovered, outgoing C_O=0 => [0,0,0,0].
      expect(_px(slid, w, 11, 7), equals([0, 0, 0, 0]));
    });

    test('D6: incoming opacity 0.5 blends over outgoing in linear light inside covered region; uncovered region unchanged', () {
      const w = 12, h = 8;
      final outLeg = _solidRgba(w, h, 0, 0, 200, 255);
      final inLeg = _solidRgba(w, h, 0, 200, 0, 255);

      final slid = composeSlideCoverageLayer(
        width: w,
        height: h,
        outgoing: outLeg,
        incoming: inLeg,
        progress: 0.5,
        direction: 'left',
        incomingOpacityQ16: 32768,
      );

      // Covered (2, 4): aI=0.5, cO=1.0 => cOut=1.0, linear 50/50 blend of green over blue.
      final expG = encodeBt709(decodeBt709(200) * 0.5);
      final expB = encodeBt709(decodeBt709(200) * 0.5);
      expect(_px(slid, w, 2, 4), equals([0, expG, expB, 255]));

      // Uncovered (8, 4): outgoing blue unchanged.
      expect(_px(slid, w, 8, 4), equals([0, 0, 200, 255]));
    });

    test('D7: upperTrackSlideAdmitted & admitMultiTrackLayerTransition preserve G17/G18/G19 and default refusal', () {
      final tracks = [
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(
        upperTrackSlideAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          isSlideTransition: true,
        ),
        isTrue,
      );
      expect(
        upperTrackSlideAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v0',
          isSlideTransition: true,
        ),
        isFalse,
      );
      expect(
        upperTrackSlideAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          isSlideTransition: false,
        ),
        isFalse,
      );

      // Admitted with isSlideTransition: true
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          hasTransition: true,
          isSlideTransition: true,
        ),
        returnsNormally,
      );
      // G17 / G18 / G19 still admitted
      for (final fn in [
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isCrossDissolve: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isWipeTransition: true),
        () => admitMultiTrackLayerTransition(visibleVideoTracks: tracks, trackId: 'v1', hasTransition: true, isPushTransition: true),
      ]) {
        expect(fn, returnsNormally);
      }
      // Default parameters still refuse upper-track transition
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          hasTransition: true,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED')),
      );
    });

    test('D8: fail-closed on invalid size, buffer length mismatch, out-of-range/non-finite progress, unknown direction, odd extent, out-of-bounds source', () {
      final ok = _solidRgba(8, 8, 10, 20, 30, 255);
      Matcher code(String c) => throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

      expect(
        () => composeSlideCoverageLayer(width: 0, height: 8, outgoing: Uint8List(0), incoming: Uint8List(0), progress: 0.5, direction: 'left', incomingOpacityQ16: 65536),
        code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeSlideCoverageLayer(width: 8, height: 8, outgoing: Uint8List(4), incoming: ok, progress: 0.5, direction: 'left', incomingOpacityQ16: 65536),
        code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      for (final badP in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(
          () => composeSlideCoverageLayer(width: 8, height: 8, outgoing: ok, incoming: ok, progress: badP, direction: 'left', incomingOpacityQ16: 65536),
          code('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
      }
      expect(
        () => composeSlideCoverageLayer(width: 8, height: 8, outgoing: ok, incoming: ok, progress: 0.5, direction: 'diagonal', incomingOpacityQ16: 65536),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => composeSlideCoverageLayer(width: 7, height: 8, outgoing: _solidRgba(7, 8, 0, 0, 0, 255), incoming: _solidRgba(7, 8, 0, 0, 0, 255), progress: 0.5, direction: 'left', incomingOpacityQ16: 65536),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => slideSourceForPixel(x: 0, y: 0, width: 8, height: 8, s: 10, direction: 'left'),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(
        () => slideSourceForPixel(x: 0, y: 0, width: 8, height: 8, s: 4, direction: 'diagonal'),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    });
  });
}
