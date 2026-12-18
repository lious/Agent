import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// G10 clock / radial wipe transition progress, 12-o'clock pixel-center
/// polar sweep geometry, and closed 8-key parameter validation (plan 2026-12-18).
void main() {
  Matcher throwsUnsupported() => throwsA(
    isA<StudioException>().having(
      (e) => e.code,
      'code',
      'UNSUPPORTED_EDIT_TECHNIQUE',
    ),
  );

  group('clockWipeTransitionProgress', () {
    test('endpoints, quarters, midpoint, and out-of-bounds clamping are exact', () {
      final cut = Q.of(1);
      final before = Q.of(1, 5);
      final after = Q.of(1, 5);
      expect(
        clockWipeTransitionProgress(cut - before - Q.of(1, 10), cut, before, after),
        Q.of(0),
      );
      expect(
        clockWipeTransitionProgress(cut - before, cut, before, after),
        Q.of(0),
      );
      expect(
        clockWipeTransitionProgress(cut - Q.of(1, 10), cut, before, after),
        Q.of(1, 4),
      );
      expect(
        clockWipeTransitionProgress(cut, cut, before, after),
        Q.of(1, 2),
      );
      expect(
        clockWipeTransitionProgress(cut + Q.of(1, 10), cut, before, after),
        Q.of(3, 4),
      );
      expect(
        clockWipeTransitionProgress(cut + after, cut, before, after),
        Q.of(1),
      );
      expect(
        clockWipeTransitionProgress(cut + after + Q.of(1, 10), cut, before, after),
        Q.of(1),
      );
    });

    test('non-integer NTSC frame rate 30000/1001 stays exact rational', () {
      final fps = FrameRate(30000, 1001);
      final cut = fps.frameTime(BigInt.from(30));
      final before = fps.frameTime(BigInt.from(6));
      final after = fps.frameTime(BigInt.from(6));
      expect(
        clockWipeTransitionProgress(cut - before, cut, before, after),
        Q.of(0),
      );
      expect(
        clockWipeTransitionProgress(cut, cut, before, after),
        Q.of(1, 2),
      );
      expect(
        clockWipeTransitionProgress(cut + after, cut, before, after),
        Q.of(1),
      );
    });
  });

  group('clockWipeSelectsIncoming', () {
    test('p=0.25 / 0.50 / 0.75 four-quadrant anti-impersonation matrix', () {
      const w = 128;
      const h = 72;
      // Interior sample points in each quadrant:
      // Q1 top-right (dx>0, dy<0), Q2 bottom-right (dx>0, dy>0),
      // Q3 bottom-left (dx<0, dy>0), Q4 top-left (dx<0, dy<0).
      const q1 = (96, 18);
      const q2 = (96, 54);
      const q3 = (32, 54);
      const q4 = (32, 18);

      // p = 0.25 (sweep = pi/2): CW only Q1=B; CCW only Q4=B.
      expect(clockWipeSelectsIncoming(q1.$1, q1.$2, w, h, 0.25, 'clockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q2.$1, q2.$2, w, h, 0.25, 'clockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q3.$1, q3.$2, w, h, 0.25, 'clockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q4.$1, q4.$2, w, h, 0.25, 'clockwise'), isFalse);

      expect(clockWipeSelectsIncoming(q1.$1, q1.$2, w, h, 0.25, 'counterClockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q2.$1, q2.$2, w, h, 0.25, 'counterClockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q3.$1, q3.$2, w, h, 0.25, 'counterClockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q4.$1, q4.$2, w, h, 0.25, 'counterClockwise'), isTrue);

      // p = 0.50 (sweep = pi): CW right half (Q1+Q2)=B; CCW left half (Q4+Q3)=B.
      expect(clockWipeSelectsIncoming(q1.$1, q1.$2, w, h, 0.50, 'clockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q2.$1, q2.$2, w, h, 0.50, 'clockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q3.$1, q3.$2, w, h, 0.50, 'clockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q4.$1, q4.$2, w, h, 0.50, 'clockwise'), isFalse);

      expect(clockWipeSelectsIncoming(q1.$1, q1.$2, w, h, 0.50, 'counterClockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q2.$1, q2.$2, w, h, 0.50, 'counterClockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q3.$1, q3.$2, w, h, 0.50, 'counterClockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q4.$1, q4.$2, w, h, 0.50, 'counterClockwise'), isTrue);

      // p = 0.75 (sweep = 3*pi/2): CW Q1+Q2+Q3=B, only Q4=A; CCW Q4+Q3+Q2=B, only Q1=A.
      expect(clockWipeSelectsIncoming(q1.$1, q1.$2, w, h, 0.75, 'clockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q2.$1, q2.$2, w, h, 0.75, 'clockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q3.$1, q3.$2, w, h, 0.75, 'clockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q4.$1, q4.$2, w, h, 0.75, 'clockwise'), isFalse);

      expect(clockWipeSelectsIncoming(q1.$1, q1.$2, w, h, 0.75, 'counterClockwise'), isFalse);
      expect(clockWipeSelectsIncoming(q2.$1, q2.$2, w, h, 0.75, 'counterClockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q3.$1, q3.$2, w, h, 0.75, 'counterClockwise'), isTrue);
      expect(clockWipeSelectsIncoming(q4.$1, q4.$2, w, h, 0.75, 'counterClockwise'), isTrue);
    });

    test('clockwise vs counterClockwise horizontal mirror symmetry holds for interior pixels', () {
      for (final (w, h) in [(128, 72), (17, 13)]) {
        for (final p in [0.25, 0.5, 0.75]) {
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final dx = (x + 0.5) - (w * 0.5);
              final dy = (y + 0.5) - (h * 0.5);
              // Skip exact axis rays (dx==0 or dy==0) where boundary < vs >= breaks tie.
              if (dx == 0.0 || dy == 0.0) continue;
              final cw = clockWipeSelectsIncoming(x, y, w, h, p, 'clockwise');
              final ccwMirror = clockWipeSelectsIncoming(
                w - 1 - x,
                y,
                w,
                h,
                p,
                'counterClockwise',
              );
              expect(ccwMirror, cw, reason: 'w=$w h=$h p=$p ($x,$y)');
            }
          }
        }
      }
    });

    test('odd-canvas exact center (dx==0 && dy==0) deterministically selects B for 0 < p < 1', () {
      for (final dir in ['clockwise', 'counterClockwise']) {
        expect(clockWipeSelectsIncoming(8, 6, 17, 13, 0.0, dir), isFalse);
        expect(clockWipeSelectsIncoming(8, 6, 17, 13, 0.001, dir), isTrue);
        expect(clockWipeSelectsIncoming(8, 6, 17, 13, 0.5, dir), isTrue);
        expect(clockWipeSelectsIncoming(8, 6, 17, 13, 0.999, dir), isTrue);
        expect(clockWipeSelectsIncoming(8, 6, 17, 13, 1.0, dir), isTrue);
      }
    });

    test('endpoints p<=0 and p>=1 select A and B respectively across all quadrants', () {
      for (final dir in ['clockwise', 'counterClockwise']) {
        for (final (x, y) in [(96, 18), (96, 54), (32, 54), (32, 18)]) {
          expect(clockWipeSelectsIncoming(x, y, 128, 72, 0.0, dir), isFalse);
          expect(clockWipeSelectsIncoming(x, y, 128, 72, 1.0, dir), isTrue);
        }
      }
    });

    test('out-of-range p or illegal direction refuses UNSUPPORTED_EDIT_TECHNIQUE', () {
      expect(
        () => clockWipeSelectsIncoming(0, 0, 16, 16, -0.01, 'clockwise'),
        throwsUnsupported(),
      );
      expect(
        () => clockWipeSelectsIncoming(0, 0, 16, 16, 1.01, 'clockwise'),
        throwsUnsupported(),
      );
      expect(
        () => clockWipeSelectsIncoming(0, 0, 16, 16, double.nan, 'clockwise'),
        throwsUnsupported(),
      );
      expect(
        () => clockWipeSelectsIncoming(0, 0, 16, 16, 0.5, 'cw'),
        throwsUnsupported(),
      );
    });
  });

  group('requireClosedClockWipeParameters & direction', () {
    Map<String, dynamic> validParams({Object? direction}) => {
      'sequenceId': 'seq-1',
      'trackId': 'track-1',
      'leftClipId': 'clip-a',
      'rightClipId': 'clip-b',
      'cut': Q.of(1).toJson(),
      'before': Q.of(1, 5).toJson(),
      'after': Q.of(1, 5).toJson(),
      'direction': direction ?? clockWipeTransitionDefaultDirection,
    };

    test('accepts clockwise and counterClockwise directions', () {
      expect(
        () => requireClosedClockWipeParameters(
          validParams(direction: 'clockwise'),
        ),
        returnsNormally,
      );
      expect(
        () => requireClosedClockWipeParameters(
          validParams(direction: 'counterClockwise'),
        ),
        returnsNormally,
      );
    });

    test('refuses illegal direction values', () {
      for (final bad in [
        'cw',
        'ccw',
        'left',
        'right',
        'CLOCKWISE',
        'counterclockwise',
        '',
        1,
        true,
        null,
        const ['clockwise'],
      ]) {
        final p = validParams()..['direction'] = bad;
        expect(
          () => requireClosedClockWipeParameters(p),
          throwsUnsupported(),
          reason: 'Expected refusal for direction=$bad',
        );
      }
    });

    test('refuses unapproved extension keys, missing keys, and empty ids', () {
      for (final extra in [
        'startAngle',
        'centerX',
        'centerY',
        'feather',
        'softness',
        'mode',
        'colorRgb',
        'easing',
        'invert',
        'spokes',
        'aspect',
      ]) {
        final p = validParams();
        p[extra] = 0.5;
        expect(
          () => requireClosedClockWipeParameters(p),
          throwsUnsupported(),
          reason: 'Expected refusal for extra key $extra',
        );
      }
      final missing = validParams()..remove('direction');
      expect(
        () => requireClosedClockWipeParameters(missing),
        throwsUnsupported(),
      );
      final emptyId = validParams()..['leftClipId'] = '';
      expect(
        () => requireClosedClockWipeParameters(emptyId),
        throwsUnsupported(),
      );
    });

    test('ClockWipeTransitionSample.toRecipe emits p and direction', () {
      final sample = ClockWipeTransitionSample(
        progress: Q.of(1, 4),
        direction: 'counterClockwise',
      );
      expect(sample.toRecipe(), {
        'p': Q.of(1, 4).toJson(),
        'direction': 'counterClockwise',
      });
    });
  });
}
