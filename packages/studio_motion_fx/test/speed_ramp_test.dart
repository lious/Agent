import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  test(
    'extreme admitted positive rates retain logarithmic integral precision',
    () {
      final map = TimeRemapEvaluator(
        SpeedRampCurve(
          points: [
            SpeedRampPoint(0, .0001, easing: EasingPreset.linear),
            SpeedRampPoint(1, 1000),
          ],
        ),
      );
      expect(map.totalDuration, closeTo(.016118097262768055, 1e-8));
    },
  );

  test('constant 2x duration/inverse/velocity analytical golden', () {
    final curve = SpeedRampCurve(
          points: [SpeedRampPoint(0, 2), SpeedRampPoint(8, 2)],
        ),
        map = TimeRemapEvaluator(curve);
    expect(map.totalDuration, closeTo(4, 1e-12));
    for (var i = 0; i <= 8; i++) {
      expect(map.sourceToTimeline(i.toDouble()), closeTo(i / 2, 1e-10));
      expect(map.timelineToSource(i / 2), closeTo(i, 1e-10));
    }
    expect(map.sourceVelocity(2), closeTo(2, 1e-12));
  });
  test('linear speed ramp integrates logarithm and is strictly monotonic', () {
    // rate = 1+s, integral ds/(1+s)=ln(1+s).
    final map = TimeRemapEvaluator(
      SpeedRampCurve(
        points: [
          SpeedRampPoint(0, 1, easing: EasingPreset.linear),
          SpeedRampPoint(1, 2),
        ],
      ),
    );
    expect(map.totalDuration, closeTo(.6931471805599453, 1e-9));
    var prior = -1.0;
    for (var i = 0; i <= 20; i++) {
      final source = i / 20, t = map.sourceToTimeline(source);
      expect(t, greaterThan(prior));
      expect(map.timelineToSource(t), closeTo(source, 1e-8));
      prior = t;
    }
  });
  for (final preset in SpeedRampPreset.values) {
    test('${preset.name} smooth preset positive/invertible/JSON roundtrip', () {
      final c = SpeedRampCurve.preset(
            preset,
            sourceDuration: 4,
            preservePitch: true,
          ),
          copy = SpeedRampCurve.fromJson(
            jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
          ),
          map = TimeRemapEvaluator(copy);
      expect(copy.toJson(), c.toJson());
      expect(copy.requiresPitchProcessing, isTrue);
      expect(copy.performsAudioProcessing, isFalse);
      for (var i = 0; i <= 8; i++) {
        expect(copy.rateAtProgress(i / 2), greaterThan(0));
        expect(
          map.timelineToSource(map.sourceToTimeline(i / 2)),
          closeTo(i / 2, 1e-7),
        );
      }
      if (preset != SpeedRampPreset.jumpCut) {
        expect(
          copy.rateAtProgress(1 - 1e-6),
          closeTo(copy.rateAtProgress(1 + 1e-6), 1e-4),
        );
      }
    });
  }
  for (final reverse in [false, true]) {
    test(
      'reverse=$reverse explicit multiple freezes, inverse ambiguity and duration',
      () {
        final c = SpeedRampCurve(
              points: [SpeedRampPoint(0, 1), SpeedRampPoint(4, 1)],
              reverse: reverse,
              freezes: [
                FreezeFrameSegment(sourceTime: 1, duration: 2),
                FreezeFrameSegment(sourceTime: 3, duration: 1),
              ],
            ),
            map = TimeRemapEvaluator(c);
        expect(map.totalDuration, closeTo(7, 1e-10));
        expect(map.timelineToSource(0), closeTo(reverse ? 4 : 0, 1e-10));
        expect(map.timelineToSource(7), closeTo(reverse ? 0 : 4, 1e-10));
        for (final f in c.freezes) {
          final start = map.sourceToTimeline(f.sourceTime);
          expect(
            map.sourceToTimeline(f.sourceTime, afterFreeze: true) - start,
            closeTo(f.duration, 1e-10),
          );
          expect(map.timelineToSource(start + f.duration / 2), f.sourceTime);
          expect(map.sourceVelocity(start + .1), 0);
        }
        for (final s in [.25, .5, 1.5, 2.0, 2.5, 3.5]) {
          expect(
            map.timelineToSource(map.sourceToTimeline(s)),
            closeTo(s, 1e-9),
          );
        }
        expect(map.sourceVelocity(.1), reverse ? -1 : 1);
        final copy = SpeedRampCurve.fromJson(
          jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
        );
        expect(copy.toJson(), c.toJson());
      },
    );
  }
  test('endpoint freezes and out-of-range policy are explicit', () {
    final map = TimeRemapEvaluator(
      SpeedRampCurve(
        points: [SpeedRampPoint(0, 1), SpeedRampPoint(1, 1)],
        freezes: [
          FreezeFrameSegment(sourceTime: 0, duration: 1),
          FreezeFrameSegment(sourceTime: 1, duration: 1),
        ],
      ),
    );
    expect(map.totalDuration, 3);
    expect(map.timelineToSource(-5), 0);
    expect(map.timelineToSource(8), 1);
    expect(map.sourceVelocity(8), 0);
    expect(() => map.sourceToTimeline(2), throwsRangeError);
  });
  test(
    'invalid rates, duplicate keys/freezes and malformed version rejected',
    () {
      expect(() => SpeedRampPoint(0, 0), throwsArgumentError);
      expect(() => SpeedRampPoint(0, -1), throwsArgumentError);
      expect(
        () => SpeedRampCurve(
          points: [SpeedRampPoint(1, 1), SpeedRampPoint(2, 1)],
        ),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampCurve(
          points: [SpeedRampPoint(0, 1), SpeedRampPoint(0, 2)],
        ),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampCurve(
          points: [SpeedRampPoint(0, 1), SpeedRampPoint(1, 1)],
          freezes: [FreezeFrameSegment(sourceTime: 2, duration: 1)],
        ),
        throwsArgumentError,
      );
      expect(
        () => FreezeFrameSegment(sourceTime: 0, duration: 0),
        throwsArgumentError,
      );
      final c = SpeedRampCurve(
        points: [SpeedRampPoint(0, 1), SpeedRampPoint(1, 1)],
      );
      expect(
        () => SpeedRampCurve.fromJson(c.toJson()..['version'] = 4),
        throwsFormatException,
      );
      expect(
        () => TimeRemapEvaluator(c).timelineToSource(double.nan),
        throwsArgumentError,
      );
    },
  );
}
