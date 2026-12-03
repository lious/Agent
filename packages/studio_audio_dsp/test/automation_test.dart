import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  test('linear interpolation of gain (dB) and pan', () {
    final env = VolumePanAutomation([
      const AutomationKeyframe(
        timeSeconds: 0,
        gainDb: 0,
        pan: -1,
        interp: AutomationInterp.linear,
      ),
      const AutomationKeyframe(timeSeconds: 2, gainDb: -12, pan: 1),
    ]);
    expect(env.gainDbAt(0), closeTo(0, 1e-12));
    expect(env.gainDbAt(1), closeTo(-6, 1e-12));
    expect(env.gainLinearAt(1), closeTo(dbToLinear(-6), 1e-12));
    expect(env.panAt(1), closeTo(0, 1e-12));
    expect(env.panAt(2), closeTo(1, 1e-12));
  });

  test('hold interpolation stays at the left key until the next', () {
    final env = VolumePanAutomation([
      const AutomationKeyframe(
        timeSeconds: 0,
        gainDb: -3,
        pan: -0.5,
        interp: AutomationInterp.hold,
      ),
      const AutomationKeyframe(timeSeconds: 1, gainDb: 3, pan: 0.5),
    ]);
    expect(env.gainDbAt(0.99), closeTo(-3, 1e-12));
    expect(env.panAt(0.99), closeTo(-0.5, 1e-12));
    expect(env.gainDbAt(1), closeTo(3, 1e-12));
  });

  test(
    'empty keys are unity; times before the first and after the last hold',
    () {
      expect(VolumePanAutomation([]).gainLinearAt(1.5), 1);
      expect(VolumePanAutomation([]).panAt(-4), 0);

      final env = VolumePanAutomation([
        const AutomationKeyframe(timeSeconds: 1, gainDb: -6, pan: 0.25),
        const AutomationKeyframe(timeSeconds: 3, gainDb: -12, pan: -0.25),
      ]);
      expect(env.gainDbAt(-10), closeTo(-6, 1e-12));
      expect(env.panAt(0), closeTo(0.25, 1e-12));
      expect(env.gainDbAt(9), closeTo(-12, 1e-12));
      expect(env.panAt(9), closeTo(-0.25, 1e-12));
    },
  );

  test('unsorted keys are sorted and same-timestamp keys keep the last', () {
    final env = VolumePanAutomation([
      const AutomationKeyframe(timeSeconds: 2, gainDb: 0, pan: 0),
      const AutomationKeyframe(timeSeconds: 0, gainDb: -3, pan: -1),
      const AutomationKeyframe(timeSeconds: 2, gainDb: 6, pan: 1),
    ]);
    expect(env.keys.length, 2);
    expect(env.keys.first.timeSeconds, 0);
    expect(env.gainDbAt(2), closeTo(6, 1e-12));
    expect(env.panAt(2), closeTo(1, 1e-12));
  });

  test('out-of-range pan is clamped and non-finite keys are dropped', () {
    final env = VolumePanAutomation([
      const AutomationKeyframe(timeSeconds: 0, pan: -4),
      const AutomationKeyframe(timeSeconds: double.nan, gainDb: 12),
      const AutomationKeyframe(
        timeSeconds: 1,
        pan: 8,
        interp: AutomationInterp.linear,
      ),
    ]);
    expect(env.panAt(0), closeTo(-1, 1e-12));
    expect(env.panAt(1), closeTo(1, 1e-12));
    expect(env.keys.length, 2);
  });

  test('sample-index query matches the seconds timeline', () {
    final env = VolumePanAutomation([
      const AutomationKeyframe(timeSeconds: 0, gainDb: 0),
      const AutomationKeyframe(timeSeconds: 1, gainDb: -20),
    ]);
    const sr = 48000;
    final mid = env.atSample(sr ~/ 2, sr);
    expect(mid.gainDb, closeTo(-10, 1e-9));
    final offset = env.atSample(0, sr, originSeconds: 1);
    expect(offset.gainDb, closeTo(-20, 1e-12));
  });
}
