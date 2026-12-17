import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// G3 speed-curve pure-Q math (plan 2026-12-17).
/// invert(v) must use BigInt isqrt — never double.sqrt.
void main() {
  group('SpeedCurveMap trapezoid / quadratic', () {
    test('constant-rate two points degenerates to linear sourceAt', () {
      final map = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(2)),
        SpeedCurvePoint(Q.of(4), Q.of(2)),
      ]);
      expect(map.sourceDuration, Q.of(8));
      expect(map.averageRate, Q.of(2));
      expect(map.sourceAt(Q.of(0)), Q.of(0));
      expect(map.sourceAt(Q.of(2)), Q.of(4));
      expect(map.sourceAt(Q.of(4)), Q.of(8));
      expect(map.invert(Q.of(0)), Q.of(0));
      expect(map.invert(Q.of(4)), Q.of(2));
      expect(map.invert(Q.of(8)), Q.of(4));
    });

    test('ramp 0.5→2 over 2s integrates exact trapezoid sourceDuration', () {
      // Δv = 2 * (0.5+2)/2 = 2.5
      final map = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(2), Q.of(2)),
      ]);
      expect(map.sourceDuration, Q.of(5, 2));
      expect(map.averageRate, Q.of(5, 4)); // 2.5/2
      // Midpoint u=1: v = 0 + 1*(1/2) + 1^2*(2-1/2)/(2*2)
      //        = 1/2 + (3/2)/4 = 1/2 + 3/8 = 7/8
      expect(map.sourceAt(Q.of(1)), Q.of(7, 8));
    });

    test('invert(sourceAt(u)) recovers endpoints and mid exactly for constant', () {
      final map = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(3), Q.of(1)),
        SpeedCurvePoint(Q.of(6), Q.of(1)),
      ]);
      for (final u in [Q.of(0), Q.of(1), Q.of(3), Q.of(5), Q.of(6)]) {
        expect(map.invert(map.sourceAt(u)), u);
      }
    });

    test('invert endpoints exact; mid monotone for ramp; no double.sqrt', () {
      final map = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(2), Q.of(2)),
        SpeedCurvePoint(Q.of(4), Q.of(1)),
      ]);
      expect(map.invert(Q.of(0)), Q.of(0));
      expect(map.invert(map.sourceDuration), Q.of(4));
      // Monotone: increasing v → increasing u
      final samples = [
        for (var i = 0; i <= 8; i++) map.invert(map.sourceDuration * Q.of(i, 8)),
      ];
      for (var i = 1; i < samples.length; i++) {
        expect(samples[i] >= samples[i - 1], isTrue);
      }
      // Round-trip within clamp domain for several interior points
      for (final u in [Q.of(0), Q.of(1), Q.of(2), Q.of(3), Q.of(4)]) {
        final v = map.sourceAt(u);
        final u2 = map.invert(v);
        expect(u2, u); // endpoints + knots exact; interior exact when disc perfect
      }
    });

    test('domain refuse INVALID_RANGE', () {
      final map = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(1), Q.of(1)),
      ]);
      expect(
        () => map.sourceAt(Q.of(-1)),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_RANGE')),
      );
      expect(
        () => map.invert(Q.of(2)),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_RANGE')),
      );
    });
  });

  group('SpeedCurveMap parameter validation', () {
    test('rate window 1/4..4 inclusive', () {
      expect(
        () => SpeedCurveMap.fromPoints([
          SpeedCurvePoint(Q.of(0), Q.of(1, 5)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
      expect(
        () => SpeedCurveMap.fromPoints([
          SpeedCurvePoint(Q.of(0), Q.of(5)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
      // Boundaries OK
      SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1, 4)),
        SpeedCurvePoint(Q.of(1), Q.of(4)),
      ]);
    });

    test('point count 2..64, strict monotone u, starts at 0', () {
      expect(
        () => SpeedCurveMap.fromPoints([SpeedCurvePoint(Q.of(0), Q.of(1))]),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
      expect(
        () => SpeedCurveMap.fromPoints([
          SpeedCurvePoint(Q.of(1), Q.of(1)),
          SpeedCurvePoint(Q.of(2), Q.of(1)),
        ]),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
      expect(
        () => SpeedCurveMap.fromPoints([
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(0), Q.of(2)),
        ]),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
      final tooMany = [
        for (var i = 0; i < 65; i++) SpeedCurvePoint(Q.of(i), Q.of(1)),
      ];
      expect(
        () => SpeedCurveMap.fromPoints(tooMany),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
    });

    test('rate must be > 0 (no freeze)', () {
      expect(
        () => SpeedCurveMap.fromPoints([
          SpeedCurvePoint(Q.of(0), Q.of(0)),
          SpeedCurvePoint(Q.of(1), Q.of(1)),
        ]),
        throwsA(isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        )),
      );
    });
  });

  group('bigintIsqrt deterministic', () {
    test('perfect squares and floor', () {
      expect(bigintIsqrt(BigInt.from(0)), BigInt.zero);
      expect(bigintIsqrt(BigInt.from(1)), BigInt.one);
      expect(bigintIsqrt(BigInt.from(15)), BigInt.from(3));
      expect(bigintIsqrt(BigInt.from(16)), BigInt.from(4));
      expect(bigintIsqrt(BigInt.from(17)), BigInt.from(4));
    });
  });

  test('sourceAt at audio sample granularity does not TIME_OVERFLOW', () {
    final map = SpeedCurveMap.fromPoints([
      SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
      SpeedCurvePoint(Q.of(2), Q.of(3, 2)),
    ]);
    // 48000 Hz sample times across the ramp — previously overflowed on du².
    for (final i in [0, 1, 24000, 47999, 48000, 96000]) {
      final u = Q.of(i, 48000);
      if (u > map.duration) continue;
      final v = map.sourceAt(u);
      expect(v >= Q.of(0), isTrue, reason: 'i=$i');
      expect(v <= map.sourceDuration, isTrue, reason: 'i=$i');
    }
  });

}
