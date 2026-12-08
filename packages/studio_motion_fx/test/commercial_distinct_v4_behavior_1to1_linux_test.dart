/// ADR 0608 — v4 1:1 BEHAVIOR coverage (named test title = catalog id).
import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_motion_fx.CubicBezierEasing distinct product assert', () {
    final c = CubicBezierEasing.preset(EasingPreset.easeInOut);
    expect(c.evaluate(0), 0);
    expect(c.evaluate(1), 1);
  });

  test('BEHAVIOR.type.studio_motion_fx.KeyframeEvaluator distinct product assert', () {
    const ev = KeyframeEvaluator();
    final track = KeyframeTrack(property: 'opacity', keys: [
    BezierKeyframe(time: 0, value: 0),
    BezierKeyframe(time: 2, value: 1),
    ]);
    expect(ev.evaluate(track, 1), closeTo(0.5, 1e-9));
  });

  test('BEHAVIOR.type.studio_motion_fx.KeyframeTrack distinct product assert', () {
    final track = KeyframeTrack(property: 'position.x', keys: [
    BezierKeyframe(time: 0, value: 0),
    BezierKeyframe(time: 1, value: 10),
    ]);
    expect(track.keys.length, 2);
  });

  test('BEHAVIOR.type.studio_motion_fx.BezierKeyframe distinct product assert', () {
    final k = BezierKeyframe(time: 0, value: 0.5, interpolation: KeyframeInterpolation.hold);
    expect(k.interpolation, KeyframeInterpolation.hold);
  });

  test('BEHAVIOR.type.studio_motion_fx.BezierHandle distinct product assert', () {
    final h = BezierHandle(0.42, 0);
    expect(h.x, 0.42);
  });

  test('BEHAVIOR.type.studio_motion_fx.AnimatedPropertySchema distinct product assert', () {
    final s = AnimatedPropertySchema.registered('opacity');
    expect(s.constrain(2), 1);
  });

  test('BEHAVIOR.type.studio_motion_fx.SpeedRampCurve distinct product assert', () {
    final c = SpeedRampCurve(points: [SpeedRampPoint(0, 1), SpeedRampPoint(2, 2)]);
    expect(c.rateAtProgress(0), 1);
  });

  test('BEHAVIOR.type.studio_motion_fx.SpeedRampPoint distinct product assert', () {
    final p = SpeedRampPoint(0, 1.5, hold: true);
    expect(p.hold, isTrue);
  });

  test('BEHAVIOR.type.studio_motion_fx.TimeRemapEvaluator distinct product assert', () {
    final c = SpeedRampCurve(points: [SpeedRampPoint(0, 1), SpeedRampPoint(2, 1)]);
    final e = TimeRemapEvaluator(c);
    expect(e.sourceToTimeline(1), closeTo(1, 1e-3));
  });

  test('BEHAVIOR.type.studio_motion_fx.FreezeFrameSegment distinct product assert', () {
    final f = FreezeFrameSegment(sourceTime: 1, duration: 0.5);
    expect(f.duration, 0.5);
  });

  test('BEHAVIOR.type.studio_motion_fx.ShapeMask distinct product assert', () {
    final m = ShapeMask(id: 'm', shape: MaskShape.ellipse, width: 0.4, height: 0.4);
    expect(m.coverageAt(0.5, 0.5), greaterThan(0));
  });

  test('BEHAVIOR.type.studio_motion_fx.MaskStack distinct product assert', () {
    final s = MaskStack([MaskStackEntry(ShapeMask(id: 'm', shape: MaskShape.circle))]);
    expect(s.coverageAt(0.5, 0.5), greaterThan(0));
  });

  test('BEHAVIOR.type.studio_motion_fx.Srgb8Color distinct product assert', () {
    final c = Srgb8Color.fromHex('#112233');
    expect(c.r, 0x11);
  });

  test('BEHAVIOR.type.studio_motion_fx.WcagContrast distinct product assert', () {
    expect(WcagContrast.ratio(Srgb8Color(0,0,0), Srgb8Color(255,255,255)), greaterThan(20));
  });

  test('BEHAVIOR.type.studio_motion_fx.NormalizedRect distinct product assert', () {
    final r = NormalizedRect(0.1, 0.1, 0.2, 0.2);
    expect(r.right, closeTo(0.3, 1e-12));
  });

  test('BEHAVIOR.type.studio_motion_fx.PlatformSafeZoneSpec distinct product assert', () {
    expect(PlatformSafeZoneSpec.youtubeShorts.safeRect.width, lessThan(1));
  });

  test('BEHAVIOR.type.studio_motion_fx.MotionPoint distinct product assert', () {
    final p = MotionPoint(0.2, 0.3);
    expect(p.toJson(), [0.2, 0.3]);
  });

}
