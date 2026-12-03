import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

AudioBuffer constantStereo(
  double left,
  double right, {
  int frames = 128,
  int sampleRate = 48000,
}) {
  return AudioBuffer.stereo(
    List<double>.filled(frames, left),
    List<double>.filled(frames, right),
    sampleRate: sampleRate,
  );
}

double mean(List<double> plane) => plane.reduce((a, b) => a + b) / plane.length;

void main() {
  const sr = 48000;

  test('two tracks sum on the master bus', () {
    final mixer = AudioMixerGraph(
      sampleRate: sr,
      tracks: [
        MixerTrack(id: 'a'),
        MixerTrack(id: 'b'),
      ],
    );
    final result = mixer.mix({
      'a': constantStereo(0.25, 0.25),
      'b': constantStereo(0.10, 0.20),
    });
    expect(mean(result.master.planes[0]), closeTo(0.35, 1e-12));
    expect(mean(result.master.planes[1]), closeTo(0.45, 1e-12));
    expect(result.master.frames, 128);
  });

  test('fader dB scales a track', () {
    final mixer = AudioMixerGraph(
      sampleRate: sr,
      tracks: [MixerTrack(id: 'a', faderDb: -6)],
    );
    final result = mixer.mix({'a': constantStereo(1, 1)});
    expect(mean(result.master.planes[0]), closeTo(dbToLinear(-6), 1e-12));
  });

  test('equal-power pan is unity at centre, hard-left silences the right', () {
    final (cL, cR) = equalPowerPanGains(0);
    expect(cL, closeTo(1, 1e-12));
    expect(cR, closeTo(1, 1e-12));
    final (lL, lR) = equalPowerPanGains(-1);
    expect(lR, closeTo(0, 1e-12));
    expect(linearToDb(lL), closeTo(3, 0.05));

    final mixer = AudioMixerGraph(
      sampleRate: sr,
      tracks: [MixerTrack(id: 'mono', pan: -1)],
    );
    final mono = AudioBuffer(
      sampleRate: sr,
      planes: [List<double>.filled(64, 0.5)],
    );
    final result = mixer.mix({'mono': mono});
    expect(mean(result.master.planes[1]).abs(), lessThan(1e-12));
    expect(mean(result.master.planes[0]), closeTo(0.5 * lL, 1e-12));
  });

  test('mute always silences; solo isolates; mute wins over solo', () {
    final a = MixerTrack(id: 'a');
    final b = MixerTrack(id: 'b');
    final c = MixerTrack(id: 'c', muted: true);
    final mixer = AudioMixerGraph(sampleRate: sr, tracks: [a, b, c]);
    final inputs = {
      'a': constantStereo(0.3, 0.3),
      'b': constantStereo(0.4, 0.4),
      'c': constantStereo(0.9, 0.9),
    };

    var result = mixer.mix(inputs);
    expect(result.audibleTrackIds, {'a', 'b'});
    expect(mean(result.master.planes[0]), closeTo(0.7, 1e-12));

    a.solo = true;
    result = mixer.mix(inputs);
    expect(result.audibleTrackIds, {'a'});
    expect(mean(result.master.planes[0]), closeTo(0.3, 1e-12));

    b.solo = true;
    result = mixer.mix(inputs);
    expect(result.audibleTrackIds, {'a', 'b'});
    expect(mean(result.master.planes[0]), closeTo(0.7, 1e-12));

    a.muted = true;
    result = mixer.mix(inputs);
    expect(result.audibleTrackIds, {'b'});
    expect(mean(result.master.planes[0]), closeTo(0.4, 1e-12));
  });

  test('sub-bus fader sums into the master', () {
    final mixer = AudioMixerGraph(
      sampleRate: sr,
      tracks: [
        MixerTrack(id: 'music', busId: 'bed'),
        MixerTrack(id: 'vox', busId: MixerBus.masterId),
      ],
      buses: [MixerBus(id: 'bed', faderDb: -6)],
    );
    final result = mixer.mix({
      'music': constantStereo(0.8, 0.8),
      'vox': constantStereo(0.1, 0.1),
    });
    expect(
      mean(result.master.planes[0]),
      closeTo(0.8 * dbToLinear(-6) + 0.1, 1e-12),
    );
    expect(mean(result.buses['bed']!.planes[0]), closeTo(0.8, 1e-12));
  });

  test('attached automation combines with the static fader and pan', () {
    final mixer = AudioMixerGraph(
      sampleRate: sr,
      tracks: [
        MixerTrack(
          id: 'a',
          faderDb: -6,
          pan: 0,
          automation: VolumePanAutomation([
            const AutomationKeyframe(timeSeconds: 0, gainDb: -6, pan: -1),
          ]),
        ),
      ],
    );
    final result = mixer.mix({'a': constantStereo(1, 1, frames: 32)});
    final (gL, gR) = equalPowerPanGains(-1);
    expect(mean(result.master.planes[0]), closeTo(dbToLinear(-12) * gL, 1e-12));
    expect(mean(result.master.planes[1]).abs(), lessThan(1e-12));
    expect(gR, closeTo(0, 1e-12));
  });

  test(
    'channel-strip gate, EQ and compressor run in order and stay finite',
    () {
      final mixer = AudioMixerGraph(
        sampleRate: sr,
        tracks: [
          MixerTrack(
            id: 'a',
            gate: NoiseGate(sampleRate: sr, thresholdDb: -80, rangeDb: 12),
            eq: ThreeBandParametricEq(
              sampleRate: sr,
              mid: const EqBandSettings(
                type: EqBandType.midPeak,
                frequencyHz: 1000,
                gainDb: 3,
                q: 1,
              ),
            ),
            compressor: DynamicsCompressor(
              sampleRate: sr,
              thresholdDb: 0,
              ratio: 2,
              attackMs: 1,
              releaseMs: 10,
            ),
          ),
        ],
      );
      final input = GoldenSignals.sine(
        frequencyHz: 1000,
        peak: 0.2,
        sampleRate: sr,
        seconds: 0.05,
      );
      final result = mixer.mix({'a': input});
      expect(result.master.frames, input.frames);
      for (final plane in result.master.planes) {
        expect(plane, everyElement(isFiniteNumber));
      }
      expect(mean(result.master.planes[0]).abs(), greaterThan(0));
    },
  );

  test('master fader applies after the sum', () {
    final mixer = AudioMixerGraph(
      sampleRate: sr,
      tracks: [
        MixerTrack(id: 'a'),
        MixerTrack(id: 'b'),
      ],
      buses: [MixerBus(id: MixerBus.masterId, faderDb: -6)],
    );
    final result = mixer.mix({
      'a': constantStereo(0.2, 0.2),
      'b': constantStereo(0.2, 0.2),
    });
    expect(mean(result.master.planes[0]), closeTo(0.4 * dbToLinear(-6), 1e-12));
  });
}
