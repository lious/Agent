import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

AudioBuffer filled(double value, {int frames = 48000, int sampleRate = 48000}) {
  return AudioBuffer.stereo(
    List<double>.filled(frames, value),
    List<double>.filled(frames, value),
    sampleRate: sampleRate,
  );
}

void main() {
  const sr = 48000;

  test('silent sidechain leaves the programme unchanged', () {
    final ducker = AutoDuckingProcessor(
      sampleRate: sr,
      thresholdDb: -32,
      reductionDb: 12,
      attackMs: 5,
      releaseMs: 20,
      holdMs: 0,
    );
    final program = filled(0.4, frames: 2048);
    final (output, trace) = ducker.process(
      program: program,
      sidechain: filled(0, frames: 2048),
    );
    expect(output.planes[0], program.planes[0]);
    expect(trace.maxReductionDb, closeTo(0, 0.2));
    expect(trace.gainLinear, everyElement(closeTo(1, 1e-9)));
  });

  test('loud sidechain ducks by the requested reduction after the attack', () {
    final ducker = AutoDuckingProcessor(
      sampleRate: sr,
      thresholdDb: -40,
      reductionDb: 12,
      attackMs: 1,
      releaseMs: 5,
      holdMs: 0,
    );
    final program = filled(0.5, frames: sr ~/ 5);
    final voice = GoldenSignals.sine(
      frequencyHz: 400,
      peak: 0.6,
      sampleRate: sr,
      seconds: 0.2,
    );
    final (output, trace) = ducker.process(program: program, sidechain: voice);
    final settled = trace.gainLinear.skip(sr ~/ 20).first;
    expect(linearToDb(settled), closeTo(-12, 0.6));
    expect(trace.maxReductionDb, closeTo(12, 0.6));
    expect(output.planes[0][sr ~/ 10], closeTo(0.5 * settled, 1e-6));
    expect(output.planes[0], everyElement(isFiniteNumber));
  });

  test('sidechain below the threshold does not duck', () {
    final ducker = AutoDuckingProcessor(
      sampleRate: sr,
      thresholdDb: -6,
      reductionDb: 18,
      attackMs: 1,
      releaseMs: 5,
      holdMs: 0,
    );
    final program = filled(0.4, frames: 2048);
    final quiet = filled(0.05, frames: 2048); // ≈ −26 dB
    final (_, trace) = ducker.process(program: program, sidechain: quiet);
    expect(trace.maxReductionDb, lessThan(0.3));
  });

  test('attack ramps down and release restores after the hold', () {
    final ducker = AutoDuckingProcessor(
      sampleRate: sr,
      thresholdDb: -30,
      reductionDb: 12,
      attackMs: 40,
      releaseMs: 60,
      holdMs: 20,
    );
    final frames = (sr * 0.4).round();
    final key = List<double>.generate(frames, (i) {
      // Voice present for the first 80 ms only.
      return i < (sr * 0.08).round() ? 0.7 : 0.0;
    });
    final sidechain = AudioBuffer.stereo(
      key,
      List<double>.from(key),
      sampleRate: sr,
    );
    final program = filled(0.5, frames: frames);
    final (_, trace) = ducker.process(program: program, sidechain: sidechain);

    final early = trace.gainLinear[(0.005 * sr).round()];
    final mid = trace.gainLinear[(0.075 * sr).round()];
    // Still in hold just after the voice ends at 80 ms.
    final held = trace.gainLinear[(0.090 * sr).round()];
    final recovered = trace.gainLinear[(0.38 * sr).round()];

    expect(mid, lessThan(early * 0.7));
    expect(held, closeTo(mid, 0.05));
    expect(recovered, greaterThan(0.9));
    expect(trace.gainLinear, everyElement(isFiniteNumber));

    // Gain steps stay smooth — no single-sample clicks.
    for (var i = 1; i < trace.gainLinear.length; i++) {
      expect(
        (trace.gainLinear[i] - trace.gainLinear[i - 1]).abs(),
        lessThan(0.05),
      );
    }
  });

  test('processSample and reset stay finite', () {
    final ducker = AutoDuckingProcessor(sampleRate: sr, reductionDb: 9);
    expect(
      ducker.processSample(program: 0.3, sidechain: 0),
      closeTo(0.3, 1e-12),
    );
    ducker.processSample(program: 0.3, sidechain: 0.9);
    ducker.reset();
    expect(
      ducker.processSample(program: 0.3, sidechain: 0),
      closeTo(0.3, 1e-12),
    );
  });
}
