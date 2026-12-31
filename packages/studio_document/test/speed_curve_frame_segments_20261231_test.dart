import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  int expectedMinFrames(int sampleRate) {
    var m = (sampleRate * 0.020).round();
    if (m < 2) m = 2;
    if (m.isOdd) m += 1;
    return m;
  }

  void expectStructuralInvariants(
    List<
      ({
        int srcStartFrame,
        int srcEndFrame,
        int destStartFrame,
        int destEndFrame,
      })
    >
    segs, {
    required int srcFrames,
    required int destFrames,
  }) {
    expect(segs, isNotEmpty);
    expect(segs.first.destStartFrame, 0);
    expect(segs.last.destEndFrame, destFrames);
    expect(segs.first.srcStartFrame, 0);
    expect(segs.last.srcEndFrame, srcFrames);
    for (var i = 0; i < segs.length; i++) {
      final s = segs[i];
      expect(s.destEndFrame, greaterThan(s.destStartFrame));
      expect(s.srcStartFrame, greaterThanOrEqualTo(0));
      expect(s.srcEndFrame, greaterThanOrEqualTo(s.srcStartFrame));
      expect(s.srcEndFrame, lessThanOrEqualTo(srcFrames));
      if (i > 0) {
        expect(s.destStartFrame, segs[i - 1].destEndFrame);
        expect(s.srcStartFrame, segs[i - 1].srcEndFrame);
      }
    }
  }

  group('T1: SpeedCurveMap.toFrameSegments basic properties & constant-rate collapse', () {
    test('non-positive srcFrames / destFrames / sampleRate returns empty', () {
      final curve = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(2), Q.of(2)),
      ]);
      expect(
        curve.toFrameSegments(srcFrames: 0, destFrames: 4800, sampleRate: 48000),
        isEmpty,
      );
      expect(
        curve.toFrameSegments(srcFrames: 4800, destFrames: 0, sampleRate: 48000),
        isEmpty,
      );
      expect(
        curve.toFrameSegments(srcFrames: 4800, destFrames: 4800, sampleRate: 0),
        isEmpty,
      );
      expect(
        curve.toFrameSegments(srcFrames: -1, destFrames: 4800, sampleRate: 48000),
        isEmpty,
      );
    });

    test('2-point and 3+-point constant-rate curves return exactly 1 segment', () {
      final twoPt = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(2)),
        SpeedCurvePoint(Q.of(2), Q.of(2)),
      ]);
      final threePt = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(2)),
        SpeedCurvePoint(Q.of(1), Q.of(2)),
        SpeedCurvePoint(Q.of(2), Q.of(2)),
      ]);
      final fivePt = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(1, 2), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(1), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(3, 2), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(2), Q.of(1, 2)),
      ]);

      for (final curve in [twoPt, threePt]) {
        final segs = curve.toFrameSegments(
          srcFrames: 192000,
          destFrames: 96000,
          sampleRate: 48000,
        );
        expect(segs.length, 1);
        expect(
          segs.single,
          equals((
            srcStartFrame: 0,
            srcEndFrame: 192000,
            destStartFrame: 0,
            destEndFrame: 96000,
          )),
        );
      }
      final segs5 = fivePt.toFrameSegments(
        srcFrames: 48000,
        destFrames: 96000,
        sampleRate: 48000,
      );
      expect(segs5.length, 1);
      expect(
        segs5.single,
        equals((
          srcStartFrame: 0,
          srcEndFrame: 48000,
          destStartFrame: 0,
          destEndFrame: 96000,
        )),
      );
    });

    test('redundant intermediate equal-rate control points are collapsed', () {
      final withRedundant = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(1), Q.of(1)),
        SpeedCurvePoint(Q.of(2), Q.of(1)),
        SpeedCurvePoint(Q.of(4), Q.of(2)),
      ]);
      final minimal = SpeedCurveMap.fromPoints([
        SpeedCurvePoint(Q.of(0), Q.of(1)),
        SpeedCurvePoint(Q.of(2), Q.of(1)),
        SpeedCurvePoint(Q.of(4), Q.of(2)),
      ]);
      final srcFrames = sampleIndex(
        minimal.sourceDuration,
        48000,
        Rounding.tiesToEven,
      ).toInt();
      final a = withRedundant.toFrameSegments(
        srcFrames: srcFrames,
        destFrames: 192000,
        sampleRate: 48000,
      );
      final b = minimal.toFrameSegments(
        srcFrames: srcFrames,
        destFrames: 192000,
        sampleRate: 48000,
      );
      expect(a, equals(b));
      // First constant-rate interval [0, 2s] is a single unsplit segment.
      expect(a.first.destStartFrame, 0);
      expect(a.first.destEndFrame, 96000);
    });
  });

  group('T2: All 5 presets + slow curve at 48 kHz & 44.1 kHz, short intervals & ultra-short fallback', () {
    final presets = <String, List<(Q uNorm, Q rate)>>{
      'ease-in-accel': [
        (Q.of(0), Q.of(1, 4)),
        (Q.of(1, 2), Q.of(1)),
        (Q.of(1), Q.of(2)),
      ],
      'climax-slow': [
        (Q.of(0), Q.of(2)),
        (Q.of(2, 3), Q.of(1)),
        (Q.of(1), Q.of(1, 2)),
      ],
      'montage-cut': [
        (Q.of(0), Q.of(1)),
        (Q.of(1, 4), Q.of(3)),
        (Q.of(1, 2), Q.of(3)),
        (Q.of(3, 4), Q.of(1)),
        (Q.of(1), Q.of(1)),
      ],
      'hero-moment': [
        (Q.of(0), Q.of(1)),
        (Q.of(1, 3), Q.of(1)),
        (Q.of(1, 2), Q.of(1, 2)),
        (Q.of(2, 3), Q.of(1)),
        (Q.of(1), Q.of(1)),
      ],
      'bullet-time': [
        (Q.of(0), Q.of(1)),
        (Q.of(1, 4), Q.of(1)),
        (Q.of(1, 3), Q.of(1, 4)),
        (Q.of(2, 3), Q.of(1, 4)),
        (Q.of(3, 4), Q.of(1)),
        (Q.of(1), Q.of(1)),
      ],
      'slow-continuous-0.25-0.3-0.25': [
        (Q.of(0), Q.of(1, 4)),
        (Q.of(1, 2), Q.of(3, 10)),
        (Q.of(1), Q.of(1, 4)),
      ],
    };

    for (final sampleRate in const [48000, 44100]) {
      final minFrames = expectedMinFrames(sampleRate);
      test('4 s clip at $sampleRate Hz: zero WSOLA degradation across all 5 presets + slow curve', () {
        final dur = Q.of(4);
        final destFrames = 4 * sampleRate;
        for (final entry in presets.entries) {
          final curve = SpeedCurveMap.fromPoints([
            for (final p in entry.value) SpeedCurvePoint(p.$1 * dur, p.$2),
          ]);
          final srcFrames = sampleIndex(
            curve.sourceDuration,
            sampleRate,
            Rounding.tiesToEven,
          ).toInt();
          final segs = curve.toFrameSegments(
            srcFrames: srcFrames,
            destFrames: destFrames,
            sampleRate: sampleRate,
          );
          expectStructuralInvariants(
            segs,
            srcFrames: srcFrames,
            destFrames: destFrames,
          );
          expect(segs.length, greaterThan(1), reason: entry.key);
          for (final s in segs) {
            final dLen = s.destEndFrame - s.destStartFrame;
            final sLen = s.srcEndFrame - s.srcStartFrame;
            expect(
              dLen,
              greaterThanOrEqualTo(minFrames),
              reason: '${entry.key}@$sampleRate destLen=$dLen < $minFrames',
            );
            expect(
              sLen,
              greaterThanOrEqualTo(minFrames),
              reason: '${entry.key}@$sampleRate srcLen=$sLen < $minFrames',
            );
          }
          // Every interior boundary lies on exact sampleIndex(sourceAt(u)).
          for (var i = 1; i < segs.length; i++) {
            final dBoundary = segs[i].destStartFrame;
            var u = Q.of(dBoundary, sampleRate);
            if (u > curve.duration) u = curve.duration;
            final expectedSrc = sampleIndex(
              curve.sourceAt(u),
              sampleRate,
              Rounding.tiesToEven,
            ).toInt().clamp(0, srcFrames);
            expect(
              segs[i].srcStartFrame,
              expectedSrc,
              reason: '${entry.key}@$sampleRate boundary $i',
            );
          }
        }
      });

      test('short 5 ms control interval is merged by step-8 post-pass at $sampleRate Hz', () {
        final curve = SpeedCurveMap.fromPoints([
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(Q.of(1, 2), Q.of(1)),
          SpeedCurvePoint(Q.of(505, 1000), Q.of(1, 4)),
          SpeedCurvePoint(Q.of(1), Q.of(2)),
        ]);
        final destFrames = sampleRate;
        final srcFrames = sampleIndex(
          curve.sourceDuration,
          sampleRate,
          Rounding.tiesToEven,
        ).toInt();
        final segs = curve.toFrameSegments(
          srcFrames: srcFrames,
          destFrames: destFrames,
          sampleRate: sampleRate,
        );
        expectStructuralInvariants(
          segs,
          srcFrames: srcFrames,
          destFrames: destFrames,
        );
        for (final s in segs) {
          expect(s.destEndFrame - s.destStartFrame, greaterThanOrEqualTo(minFrames));
          expect(s.srcEndFrame - s.srcStartFrame, greaterThanOrEqualTo(minFrames));
        }
      });

      test('ultra-short 30 ms and 10 ms clips fall back safely without throwing at $sampleRate Hz', () {
        for (final ms in const [30, 10]) {
          final dur = Q.of(ms, 1000);
          final curve = SpeedCurveMap.fromPoints([
            SpeedCurvePoint(Q.of(0), Q.of(1, 4)),
            SpeedCurvePoint(dur / Q.of(2), Q.of(1)),
            SpeedCurvePoint(dur, Q.of(2)),
          ]);
          final destFrames = sampleIndex(dur, sampleRate, Rounding.tiesToEven).toInt();
          final srcFrames = sampleIndex(
            curve.sourceDuration,
            sampleRate,
            Rounding.tiesToEven,
          ).toInt();
          final segs = curve.toFrameSegments(
            srcFrames: srcFrames,
            destFrames: destFrames,
            sampleRate: sampleRate,
          );
          expectStructuralInvariants(
            segs,
            srcFrames: srcFrames,
            destFrames: destFrames,
          );
        }
      });
    }
  });
}
