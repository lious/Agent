import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

double peakOf(AudioBuffer buffer, {int skip = 0}) {
  var peak = 0.0;
  for (final plane in buffer.planes) {
    for (var i = skip; i < plane.length; i++) {
      final a = plane[i].abs();
      if (a > peak) peak = a;
    }
  }
  return peak;
}

void main() {
  const sampleRate = 48000;

  test('signal below threshold is not reduced', () {
    final comp = DynamicsCompressor(
      sampleRate: sampleRate,
      thresholdDb: -6,
      ratio: 8,
      attackMs: 0.1,
      releaseMs: 10,
    );
    final input = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 0.1, // about −20 dB
      sampleRate: sampleRate,
      seconds: 0.2,
    );
    final output = comp.processBuffer(input);
    expect(
      linearToDb(peakOf(output, skip: sampleRate ~/ 20) / 0.1).abs(),
      lessThan(0.3),
    );
    expect(comp.lastGainReductionDb, lessThan(0.2));
  });

  test('signal well above threshold follows the ratio and makeup', () {
    final comp = DynamicsCompressor(
      sampleRate: sampleRate,
      thresholdDb: -20,
      ratio: 4,
      attackMs: 0.5,
      releaseMs: 20,
      makeupDb: 0,
    );
    final input = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 1.0,
      sampleRate: sampleRate,
      seconds: 0.3,
    );
    final output = comp.processBuffer(input);
    // 0 dBFS vs −20 dB thresh, 4:1 → 15 dB of reduction, peak ≈ −15 dBFS.
    final settled = peakOf(output, skip: sampleRate ~/ 10);
    expect(linearToDb(settled), closeTo(-15.0, 1.0));

    final madeUp = DynamicsCompressor(
      sampleRate: sampleRate,
      thresholdDb: -20,
      ratio: 4,
      attackMs: 0.5,
      releaseMs: 20,
      makeupDb: 6,
    ).processBuffer(input);
    expect(
      peakOf(madeUp, skip: sampleRate ~/ 10) / settled,
      closeTo(dbToLinear(6), 0.15),
    );
  });

  test('attack delays full reduction and release restores gain', () {
    final comp = DynamicsCompressor(
      sampleRate: sampleRate,
      thresholdDb: -24,
      ratio: 10,
      attackMs: 40,
      releaseMs: 80,
    );
    // 60 ms loud, then 200 ms quiet.
    final frames = (sampleRate * 0.3).round();
    final plane = List<double>.generate(frames, (i) {
      return i < sampleRate * 0.06 ? 0.9 : 0.01;
    });
    final reductions = <double>[];
    for (var i = 0; i < frames; i++) {
      comp.process(plane[i]);
      reductions.add(comp.lastGainReductionDb);
    }
    final early = reductions[(0.005 * sampleRate).round()];
    final mid = reductions[(0.055 * sampleRate).round()];
    final late = reductions[(0.28 * sampleRate).round()];
    expect(mid, greaterThan(early + 3));
    expect(late, lessThan(mid * 0.4));
    expect(reductions, everyElement(isFiniteNumber));
  });

  test('bypass is identity and silence stays finite', () {
    final comp = DynamicsCompressor(
      sampleRate: sampleRate,
      bypassed: true,
      makeupDb: 12,
    );
    final input = GoldenSignals.sine(
      frequencyHz: 440,
      peak: 0.4,
      sampleRate: sampleRate,
      seconds: 0.05,
    );
    final output = comp.processBuffer(input);
    expect(output.planes[0], input.planes[0]);
    final active = DynamicsCompressor(sampleRate: sampleRate)..process(0);
    expect(active.lastGainReductionDb, isFiniteNumber);
    expect(active.process(0), isFiniteNumber);
  });

  test('noise gate attenuates below the threshold and passes above it', () {
    final gate = NoiseGate(
      sampleRate: sampleRate,
      thresholdDb: -20,
      attackMs: 1,
      releaseMs: 5,
      rangeDb: 40,
    );
    // Start closed: feed a long quiet run, then a loud tone.
    final quiet = List<double>.filled(sampleRate ~/ 10, 0.001);
    for (final sample in quiet) {
      gate.process(sample);
    }
    expect(linearToDb(gate.lastGainLinear), closeTo(-40, 2));

    final loud = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 0.5,
      sampleRate: sampleRate,
      seconds: 0.15,
    );
    final opened = gate.processBuffer(loud);
    final skip = sampleRate ~/ 20;
    expect(
      peakOf(opened, skip: skip) / peakOf(loud, skip: skip),
      closeTo(1.0, 0.05),
    );
  });

  test('gate bypass is identity and reset restores an open gate', () {
    final gate = NoiseGate(
      sampleRate: sampleRate,
      thresholdDb: -10,
      releaseMs: 2,
      rangeDb: 60,
      bypassed: true,
    );
    expect(gate.process(0.001), closeTo(0.001, 1e-12));
    gate.bypassed = false;
    for (var i = 0; i < 4000; i++) {
      gate.process(0);
    }
    expect(gate.lastGainLinear, lessThan(0.01));
    gate.reset();
    expect(gate.lastGainLinear, closeTo(1, 1e-9));
  });

  test('compressor and gate reject non-finite or illegal parameters', () {
    expect(
      () => DynamicsCompressor(sampleRate: sampleRate, ratio: 0.5),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => NoiseGate(sampleRate: sampleRate, rangeDb: -1),
      throwsA(isA<StudioException>()),
    );
  });
}
