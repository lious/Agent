import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

KeyframeTrack track({
  String property = 'position.x',
  KeyframeInterpolation interpolation = KeyframeInterpolation.linear,
  EasingPreset preset = EasingPreset.linear,
}) => KeyframeTrack(
  property: property,
  keys: [
    BezierKeyframe(
      time: 0,
      value: 0,
      interpolation: interpolation,
      preset: preset,
    ),
    BezierKeyframe(time: 2, value: 1),
  ],
);
void main() {
  const evaluator = KeyframeEvaluator();
  for (final preset in EasingPreset.values) {
    test(
      '${preset.name} endpoints, JSON and numerical inversion precision',
      () {
        final c = CubicBezierEasing.preset(preset),
            copy = CubicBezierEasing.fromJson(
              jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
            );
        expect(c.evaluate(0), 0);
        expect(c.evaluate(1), 1);
        for (var i = 1; i < 100; i++) {
          final x = i / 100,
              t = c.parameterAt(x),
              a = c.outHandle.x,
              b = c.inHandle.x;
          final reconstructed =
              3 * (1 - t) * (1 - t) * t * a +
              3 * (1 - t) * t * t * b +
              t * t * t;
          expect(reconstructed, closeTo(x, 1e-10));
          expect(copy.evaluate(x), c.evaluate(x));
          final numerical =
              (c.evaluate(x + 1e-6) - c.evaluate(x - 1e-6)) / 2e-6;
          expect(c.derivative(x), closeTo(numerical, 2e-5));
        }
      },
    );
    if (preset != EasingPreset.overshoot) {
      test('${preset.name} monotonic admitted value curve', () {
        final c = CubicBezierEasing.preset(preset);
        var previous = 0.0;
        for (var i = 0; i <= 100; i++) {
          final v = c.evaluate(i / 100);
          expect(v, greaterThanOrEqualTo(previous - 1e-12));
          previous = v;
        }
      });
    }
  }
  test(
    'Bezier time handles allow crossing, still invert deterministically',
    () {
      final c = CubicBezierEasing(BezierHandle(1, 0), BezierHandle(0, 1));
      expect(c.evaluate(.5), closeTo(.5, 1e-12));
      expect(c.derivative(.5).isFinite, isTrue);
      expect(c.evaluate(.5001), greaterThan(c.evaluate(.4999)));
    },
  );
  test('linear and hold semantics, boundaries and speed units', () {
    final linear = track(),
        hold = track(interpolation: KeyframeInterpolation.hold);
    expect(evaluator.evaluate(linear, -5), 0);
    expect(evaluator.evaluate(linear, 1), .5);
    expect(evaluator.evaluate(linear, 3), 1);
    expect(evaluator.speed(linear, 1), .5);
    expect(evaluator.speed(linear, 3), 0);
    expect(evaluator.evaluate(hold, 1.999), 0);
    expect(evaluator.evaluate(hold, 2), 1);
    expect(evaluator.speed(hold, 1), 0);
  });
  for (final property in [
    'position.x',
    'position.y',
    'anchor.x',
    'anchor.y',
    'scale.x',
    'scale.y',
    'rotation',
    'opacity',
    'crop.left',
    'crop.right',
    'crop.top',
    'crop.bottom',
    'audio.gainDb',
  ]) {
    test('$property supported explicitly with full JSON roundtrip', () {
      final t = track(
        property: property,
        interpolation: KeyframeInterpolation.bezier,
        preset: EasingPreset.easeInOut,
      );
      final copy = KeyframeTrack.fromJson(
        jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>,
      );
      expect(copy.toJson(), t.toJson());
      expect(evaluator.evaluate(copy, 1), closeTo(.5, 1e-10));
    });
  }
  test('effect parameters require explicit schema; bounded output clamps overshoot', () {
    expect(() => track(property: 'effect.fake'), throwsArgumentError);
    final schema = AnimatedPropertySchema(
      id: 'effect.blur.radius',
      unit: 'px',
      minimum: 0,
      maximum: 100,
    );
    final t = KeyframeTrack(
      property: schema.id,
      schema: schema,
      keys: [
        BezierKeyframe(time: 0, value: 0),
        BezierKeyframe(time: 1, value: 20),
      ],
    );
    expect(evaluator.evaluate(t, .5), 10);
    final opacity = track(
      property: 'opacity',
      interpolation: KeyframeInterpolation.bezier,
      preset: EasingPreset.overshoot,
    );
    expect(evaluator.evaluate(opacity, 1.5), 1);
    expect(evaluator.speed(opacity, 1.5), 0);
    expect(
      evaluator.evaluate(
        track(
          interpolation: KeyframeInterpolation.bezier,
          preset: EasingPreset.overshoot,
        ),
        1.5,
      ),
      greaterThan(1),
    );
  });
  test('incoming and outgoing handles influence interval independently', () {
    final t = track(interpolation: KeyframeInterpolation.bezier);
    final custom = t
        .replaceKey(0, t.keys.first.copyWith(outHandle: BezierHandle(.2, .8)))
        .replaceKey(1, t.keys.last.copyWith(inHandle: BezierHandle(.8, .9)));
    expect(evaluator.evaluate(custom, 1), greaterThan(.5));
    final copy = KeyframeTrack.fromJson(
      jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), custom.toJson());
  });
  test(
    'singleton holds and invalid input/schema/version refuses atomically',
    () {
      final single = KeyframeTrack(
        property: 'opacity',
        keys: [BezierKeyframe(time: 0, value: .4)],
      );
      expect(evaluator.evaluate(single, 10), .4);
      expect(evaluator.speed(single, 0), 0);
      expect(
        () => KeyframeTrack(property: 'opacity', keys: []),
        throwsArgumentError,
      );
      expect(
        () => KeyframeTrack(
          property: 'opacity',
          keys: [
            BezierKeyframe(time: 0, value: 0),
            BezierKeyframe(time: 0, value: 1),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => KeyframeTrack(
          property: 'opacity',
          keys: [BezierKeyframe(time: 0, value: 2)],
        ),
        throwsArgumentError,
      );
      expect(
        () => BezierKeyframe(time: double.nan, value: 0),
        throwsArgumentError,
      );
      expect(() => BezierHandle(1.1, 0), throwsArgumentError);
      expect(
        () => evaluator.evaluate(single, double.infinity),
        throwsArgumentError,
      );
      final j = single.toJson()..['version'] = 2;
      expect(() => KeyframeTrack.fromJson(j), throwsFormatException);
      expect(single.toJson()['keys'], hasLength(1));
    },
  );
}
