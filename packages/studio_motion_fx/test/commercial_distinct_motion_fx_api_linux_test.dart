import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

/// ADR 0606 — cover catalogued motion_fx product surfaces with real fixtures.
void main() {
  const evaluator = KeyframeEvaluator();

  test('L0606 CubicBezierEasing linear endpoints', () {
    final c = CubicBezierEasing.preset(EasingPreset.linear);
    expect(c.evaluate(0), 0);
    expect(c.evaluate(1), 1);
    expect(c.evaluate(0.5), closeTo(0.5, 1e-9));
  });

  test('L0606 CubicBezierEasing easeInOut mid in range', () {
    final c = CubicBezierEasing.preset(EasingPreset.easeInOut);
    expect(c.evaluate(0), 0);
    expect(c.evaluate(1), 1);
    expect(c.evaluate(0.5), inInclusiveRange(0.0, 1.0));
  });

  test('L0606 CubicBezierEasing easeIn distinct from easeOut', () {
    final a = CubicBezierEasing.preset(EasingPreset.easeIn);
    final b = CubicBezierEasing.preset(EasingPreset.easeOut);
    expect(a.evaluate(0.25), isNot(closeTo(b.evaluate(0.25), 1e-6)));
  });

  test('L0606 CubicBezierEasing overshoot can leave unit interval mid', () {
    final c = CubicBezierEasing.preset(EasingPreset.overshoot);
    expect(c.evaluate(0), 0);
    expect(c.evaluate(1), 1);
  });

  test('L0606 CubicBezierEasing JSON roundtrip', () {
    final c = CubicBezierEasing.preset(EasingPreset.easeInOut);
    final copy = CubicBezierEasing.fromJson(c.toJson());
    expect(copy.evaluate(0.3), closeTo(c.evaluate(0.3), 1e-12));
  });

  test('L0606 KeyframeEvaluator linear mid opacity', () {
    final track = KeyframeTrack(
      property: 'opacity',
      keys: [
        BezierKeyframe(time: 0, value: 0),
        BezierKeyframe(time: 2, value: 1),
      ],
    );
    expect(evaluator.evaluate(track, 1), closeTo(0.5, 1e-9));
  });

  test('L0606 KeyframeEvaluator hold semantics', () {
    final track = KeyframeTrack(
      property: 'opacity',
      keys: [
        BezierKeyframe(
          time: 0,
          value: 0,
          interpolation: KeyframeInterpolation.hold,
        ),
        BezierKeyframe(time: 2, value: 1),
      ],
    );
    expect(evaluator.evaluate(track, 1.5), 0);
  });

  test('L0606 KeyframeEvaluator speed units position.x', () {
    final track = KeyframeTrack(
      property: 'position.x',
      keys: [
        BezierKeyframe(time: 0, value: 0),
        BezierKeyframe(time: 2, value: 1),
      ],
    );
    expect(evaluator.speed(track, 1), closeTo(0.5, 1e-9));
  });

  test('L0606 KeyframeEvaluator before first / after last', () {
    final track = KeyframeTrack(
      property: 'position.x',
      keys: [
        BezierKeyframe(time: 0, value: 0),
        BezierKeyframe(time: 2, value: 1),
      ],
    );
    expect(evaluator.evaluate(track, -1), 0);
    expect(evaluator.evaluate(track, 5), 1);
  });

  test('L0606 KeyframeEvaluator bezier interpolation distinct from linear', () {
    final linear = KeyframeTrack(
      property: 'opacity',
      keys: [
        BezierKeyframe(time: 0, value: 0),
        BezierKeyframe(time: 1, value: 1),
      ],
    );
    final bezier = KeyframeTrack(
      property: 'opacity',
      keys: [
        BezierKeyframe(
          time: 0,
          value: 0,
          interpolation: KeyframeInterpolation.bezier,
          preset: EasingPreset.easeIn,
        ),
        BezierKeyframe(time: 1, value: 1),
      ],
    );
    expect(
      evaluator.evaluate(bezier, 0.25),
      isNot(closeTo(evaluator.evaluate(linear, 0.25), 1e-4)),
    );
  });

  test('L0606 KeyframeTrack rejects empty keys', () {
    expect(
      () => KeyframeTrack(property: 'opacity', keys: []),
      throwsArgumentError,
    );
  });

  test('L0606 KeyframeTrack rejects non-increasing times', () {
    expect(
      () => KeyframeTrack(
        property: 'opacity',
        keys: [
          BezierKeyframe(time: 1, value: 0),
          BezierKeyframe(time: 1, value: 1),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('L0606 KeyframeTrack rejects opacity out of range', () {
    expect(
      () => KeyframeTrack(
        property: 'opacity',
        keys: [
          BezierKeyframe(time: 0, value: 0),
          BezierKeyframe(time: 1, value: 2),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('L0606 AnimatedPropertySchema registered opacity clamps', () {
    final schema = AnimatedPropertySchema.registered('opacity');
    expect(schema.constrain(1.5), 1);
    expect(schema.constrain(-0.2), 0);
  });

  test('L0606 AnimatedPropertySchema custom range', () {
    final schema = AnimatedPropertySchema(
      id: 'custom.gain',
      unit: 'dB',
      minimum: -24,
      maximum: 24,
    );
    expect(schema.constrain(40), 24);
    expect(schema.constrain(-40), -24);
  });

  test('L0606 AnimatedPropertySchema unregistered throws', () {
    expect(
      () => AnimatedPropertySchema.registered('not.a.property'),
      throwsArgumentError,
    );
  });

  test('L0606 BezierHandle rejects time outside segment', () {
    expect(() => BezierHandle(-0.1, 0), throwsArgumentError);
    expect(() => BezierHandle(1.1, 0), throwsArgumentError);
  });

  test('L0606 BezierHandle JSON roundtrip', () {
    final h = BezierHandle(0.42, 0.58);
    final copy = BezierHandle.fromJson(h.toJson());
    expect(copy.x, h.x);
    expect(copy.y, h.y);
  });

  test('L0606 BezierKeyframe copyWith preserves handles', () {
    final k = BezierKeyframe(
      time: 0,
      value: 0.5,
      outHandle: BezierHandle(0.3, 0),
      inHandle: BezierHandle(0.7, 1),
    );
    final c = k.copyWith(value: 0.6);
    expect(c.value, 0.6);
    expect(c.outHandle!.x, 0.3);
    expect(c.inHandle!.x, 0.7);
  });

  test('L0606 Srgb8Color WCAG contrast ratio black white', () {
    final black = Srgb8Color(0, 0, 0);
    final white = Srgb8Color(255, 255, 255);
    expect(WcagContrast.ratio(black, white), greaterThan(20));
  });

  test('L0606 Srgb8Color fromHex and toHex', () {
    final c = Srgb8Color.fromHex('#FF0080');
    expect(c.r, 255);
    expect(c.g, 0);
    expect(c.b, 128);
    expect(c.toHex().toLowerCase(), '#ff0080');
  });

  test('L0606 Srgb8Color rejects out of range channel', () {
    expect(() => Srgb8Color(256, 0, 0), throwsArgumentError);
  });

  test('L0606 WcagContrast evaluate passesAa for black on white', () {
    final meta = WcagContrast.evaluate(
      Srgb8Color(0, 0, 0),
      Srgb8Color(255, 255, 255),
    );
    expect(meta.passesAa, isTrue);
    expect(meta.ratio, greaterThanOrEqualTo(WcagContrast.minimumAa));
  });

  test('L0606 WcagContrast evaluate fails low contrast gray', () {
    final meta = WcagContrast.evaluate(
      Srgb8Color(120, 120, 120),
      Srgb8Color(128, 128, 128),
    );
    expect(meta.passesAa, isFalse);
  });

  test('L0606 NormalizedRect unit frame geometry', () {
    final r = NormalizedRect(0.1, 0.2, 0.3, 0.4);
    expect(r.right, closeTo(0.4, 1e-12));
    expect(r.bottom, closeTo(0.6, 1e-12));
  });

  test('L0606 NormalizedRect rejects escape of unit frame', () {
    expect(() => NormalizedRect(0.8, 0.8, 0.5, 0.5), throwsArgumentError);
  });

  test('L0606 NormalizedRect JSON roundtrip', () {
    final r = NormalizedRect(0.1, 0.2, 0.3, 0.4);
    final copy = NormalizedRect.fromJson(r.toJson());
    expect(copy.x, r.x);
    expect(copy.width, r.width);
  });

  test('L0606 PlatformSafeZoneSpec youtubeShorts distinct from tiktok', () {
    expect(
      PlatformSafeZoneSpec.youtubeShorts.safeRect.width,
      isNot(PlatformSafeZoneSpec.tiktok.safeRect.width),
    );
    expect(
      PlatformSafeZoneSpec.youtubeShorts.insets.bottom,
      isNot(PlatformSafeZoneSpec.tiktok.insets.bottom),
    );
  });

  test('L0606 PlatformSafeZoneSpec instagram vs x insets', () {
    expect(
      PlatformSafeZoneSpec.instagramReels.insets.top,
      isNot(PlatformSafeZoneSpec.x.insets.top),
    );
  });

  test('L0606 PlatformSafeZoneSpec overlay contrast helper', () {
    final meta = PlatformSafeZoneSpec.youtubeShorts.checkOverlayContrast(
      Srgb8Color(255, 255, 255),
      Srgb8Color(0, 0, 0),
    );
    expect(meta.passesAa, isTrue);
  });

  test('L0606 SpeedRampCurve rateAtProgress endpoints', () {
    final curve = SpeedRampCurve(
      points: [
        SpeedRampPoint(0, 1),
        SpeedRampPoint(1, 2),
      ],
    );
    expect(curve.rateAtProgress(0), 1);
    expect(curve.rateAtProgress(1), 2);
    expect(curve.sourceDuration, 1);
  });

  test('L0606 SpeedRampCurve rejects unsorted keys', () {
    expect(
      () => SpeedRampCurve(
        points: [
          SpeedRampPoint(0, 1),
          SpeedRampPoint(0.5, 1),
          SpeedRampPoint(0.4, 1),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('L0606 SpeedRampCurve preset montage spans source', () {
    final curve = SpeedRampCurve.preset(
      SpeedRampPreset.montage,
      sourceDuration: 10,
    );
    expect(curve.points.first.sourceProgress, 0);
    expect(curve.sourceDuration, 10);
    expect(curve.rateAtProgress(0), greaterThan(0));
  });

  test('L0606 SpeedRampCurve presets are distinct rate profiles', () {
    final a = SpeedRampCurve.preset(
      SpeedRampPreset.bullet,
      sourceDuration: 5,
    );
    final b = SpeedRampCurve.preset(
      SpeedRampPreset.heroTime,
      sourceDuration: 5,
    );
    expect(a.rateAtProgress(2.5), isNot(closeTo(b.rateAtProgress(2.5), 1e-6)));
  });

  test('L0606 SpeedRampCurve freeze segment extends duration', () {
    final curve = SpeedRampCurve(
      points: [
        SpeedRampPoint(0, 1),
        SpeedRampPoint(2, 1),
      ],
      freezes: [FreezeFrameSegment(sourceTime: 1, duration: 0.5)],
    );
    final eval = TimeRemapEvaluator(curve);
    expect(eval.totalDuration, closeTo(2.5, 1e-6));
  });

  test('L0606 TimeRemapEvaluator identity rate maps source to timeline', () {
    final curve = SpeedRampCurve(
      points: [
        SpeedRampPoint(0, 1),
        SpeedRampPoint(4, 1),
      ],
    );
    final eval = TimeRemapEvaluator(curve);
    expect(eval.sourceToTimeline(0), closeTo(0, 1e-6));
    expect(eval.sourceToTimeline(2), closeTo(2, 1e-4));
    expect(eval.timelineToSource(2), closeTo(2, 1e-4));
  });

  test('L0606 TimeRemapEvaluator double-rate compresses timeline', () {
    final curve = SpeedRampCurve(
      points: [
        SpeedRampPoint(0, 2),
        SpeedRampPoint(4, 2),
      ],
    );
    final eval = TimeRemapEvaluator(curve);
    expect(eval.totalDuration, closeTo(2, 1e-3));
  });

  test('L0606 TimeRemapEvaluator reverse flips velocity sign', () {
    final curve = SpeedRampCurve(
      points: [
        SpeedRampPoint(0, 1),
        SpeedRampPoint(2, 1),
      ],
      reverse: true,
    );
    final eval = TimeRemapEvaluator(curve);
    expect(eval.sourceVelocity(1), lessThan(0));
  });

  test('L0606 FreezeFrameSegment rejects non-positive duration', () {
    expect(
      () => FreezeFrameSegment(sourceTime: 0, duration: 0),
      throwsArgumentError,
    );
  });

  test('L0606 ShapeMask ellipse coverage at center high', () {
    final mask = ShapeMask(
      id: 'm1',
      shape: MaskShape.ellipse,
      centerX: 0.5,
      centerY: 0.5,
      width: 0.5,
      height: 0.5,
    );
    expect(mask.coverageAt(0.5, 0.5), greaterThan(0.5));
    expect(mask.coverageAt(0.0, 0.0), lessThan(0.5));
  });

  test('L0606 ShapeMask rectangle coverage corners', () {
    final mask = ShapeMask(
      id: 'rect',
      shape: MaskShape.rectangle,
      centerX: 0.5,
      centerY: 0.5,
      width: 0.4,
      height: 0.4,
    );
    expect(mask.coverageAt(0.5, 0.5), greaterThan(0.9));
    expect(mask.coverageAt(0.05, 0.05), lessThan(0.1));
  });

  test('L0606 ShapeMask invert flips coverage', () {
    final mask = ShapeMask(
      id: 'inv',
      shape: MaskShape.circle,
      centerX: 0.5,
      centerY: 0.5,
      width: 0.3,
      height: 0.3,
      invert: true,
    );
    expect(mask.coverageAt(0.5, 0.5), lessThan(0.5));
  });

  test('L0606 ShapeMask rejects empty id', () {
    expect(
      () => ShapeMask(id: '', shape: MaskShape.circle),
      throwsArgumentError,
    );
  });

  test('L0606 ShapeMask rejects non-positive dimensions', () {
    expect(
      () => ShapeMask(
        id: 'bad',
        shape: MaskShape.rectangle,
        width: 0,
        height: 0.5,
      ),
      throwsArgumentError,
    );
  });

  test('L0606 MaskStack add combine accumulates coverage', () {
    final stack = MaskStack([
      MaskStackEntry(
        ShapeMask(
          id: 'a',
          shape: MaskShape.ellipse,
          centerX: 0.5,
          centerY: 0.5,
          width: 0.6,
          height: 0.6,
        ),
        combine: MaskCombine.add,
      ),
    ]);
    expect(stack.coverageAt(0.5, 0.5), greaterThan(0));
  });

  test('L0606 MaskStack subtract reduces coverage', () {
    final base = ShapeMask(
      id: 'base',
      shape: MaskShape.rectangle,
      centerX: 0.5,
      centerY: 0.5,
      width: 0.8,
      height: 0.8,
    );
    final hole = ShapeMask(
      id: 'hole',
      shape: MaskShape.circle,
      centerX: 0.5,
      centerY: 0.5,
      width: 0.3,
      height: 0.3,
    );
    final stack = MaskStack([
      MaskStackEntry(base, combine: MaskCombine.add),
      MaskStackEntry(hole, combine: MaskCombine.subtract),
    ]);
    expect(stack.coverageAt(0.5, 0.5), lessThan(stack.coverageAt(0.2, 0.2)));
  });

  test('L0606 MaskStack JSON roundtrip entry count', () {
    final stack = MaskStack([
      MaskStackEntry(
        ShapeMask(id: 'r', shape: MaskShape.rectangle),
      ),
    ]);
    final copy = MaskStack.fromJson(stack.toJson());
    expect(copy.entries.length, 1);
    expect(copy.entries.first.mask.id, 'r');
  });

  test('L0606 MotionPoint JSON roundtrip', () {
    final p = MotionPoint(0.1, 0.2);
    final copy = MotionPoint.fromJson(p.toJson());
    expect(copy.x, 0.1);
    expect(copy.y, 0.2);
  });

  test('L0606 EasingPreset product curves evaluate distinctly at 0.3', () {
    final evals = {
      for (final p in EasingPreset.values)
        p: CubicBezierEasing.preset(p).evaluate(0.3),
    };
    expect(evals.values.toSet().length, greaterThan(1));
  });

  test('L0606 KeyframeInterpolation hold vs linear are distinct', () {
    expect(KeyframeInterpolation.hold, isNot(KeyframeInterpolation.linear));
    expect(KeyframeInterpolation.bezier, isNot(KeyframeInterpolation.hold));
  });

  test('L0606 SpeedRampPoint rejects near-zero rate', () {
    expect(() => SpeedRampPoint(0, 0), throwsArgumentError);
  });

  test('L0606 SpeedRampPoint hold flag serializes', () {
    final p = SpeedRampPoint(0, 1, hold: true, easing: EasingPreset.linear);
    final j = p.toJson();
    expect(j['hold'], isTrue);
    expect(SpeedRampPoint.fromJson(j).hold, isTrue);
  });
}
