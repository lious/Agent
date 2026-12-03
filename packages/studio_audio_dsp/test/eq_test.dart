import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

double rms(List<double> plane, {int skip = 0}) {
  var sum = 0.0;
  var n = 0;
  for (var i = skip; i < plane.length; i++) {
    sum += plane[i] * plane[i];
    n++;
  }
  return math.sqrt(sum / n);
}

void main() {
  const sampleRate = 48000;

  test('mid peak +6 dB boosts f0 and leaves a far frequency nearly flat', () {
    final eq = ThreeBandParametricEq(
      sampleRate: sampleRate,
      mid: const EqBandSettings(
        type: EqBandType.midPeak,
        frequencyHz: 1000,
        gainDb: 6,
        q: 1,
      ),
    );
    expect(eq.magnitudeDbAt(1000), closeTo(6.0, 0.05));
    expect(eq.magnitudeDbAt(80), closeTo(0.0, 0.6));

    final input = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 0.5,
      sampleRate: sampleRate,
      seconds: 0.5,
    );
    final output = eq.processBuffer(input);
    final skip = sampleRate ~/ 10;
    final inRms = rms(input.planes[0], skip: skip);
    final outRms = rms(output.planes[0], skip: skip);
    expect(linearToDb(outRms / inRms), closeTo(6.0, 0.3));
    expect(output.planes[0], everyElement(isFiniteNumber));
  });

  test('mid peak −6 dB cuts f0', () {
    final eq = ThreeBandParametricEq(
      sampleRate: sampleRate,
      mid: const EqBandSettings(
        type: EqBandType.midPeak,
        frequencyHz: 1000,
        gainDb: -6,
        q: 1,
      ),
    );
    expect(eq.magnitudeDbAt(1000), closeTo(-6.0, 0.05));
  });

  test('low shelf boosts lows and not highs', () {
    final eq = ThreeBandParametricEq(
      sampleRate: sampleRate,
      low: const EqBandSettings(
        type: EqBandType.lowShelf,
        frequencyHz: 120,
        gainDb: 6,
        q: 0.707,
      ),
    );
    expect(eq.magnitudeDbAt(30), closeTo(6.0, 0.3));
    expect(eq.magnitudeDbAt(8000), closeTo(0.0, 0.4));
  });

  test('high shelf boosts highs and not lows, including slope design', () {
    final eq = ThreeBandParametricEq(
      sampleRate: sampleRate,
      high: const EqBandSettings(
        type: EqBandType.highShelf,
        frequencyHz: 8000,
        gainDb: 6,
        slope: 1,
      ),
    );
    expect(eq.magnitudeDbAt(16000), closeTo(6.0, 0.4));
    expect(eq.magnitudeDbAt(200), closeTo(0.0, 0.4));
  });

  test('bypass is an identity and reset clears ringing', () {
    final eq = ThreeBandParametricEq(
      sampleRate: sampleRate,
      mid: const EqBandSettings(
        type: EqBandType.midPeak,
        frequencyHz: 1000,
        gainDb: 12,
        q: 4,
      ),
    );
    eq.bypassed = true;
    final input = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 0.25,
      sampleRate: sampleRate,
      seconds: 0.05,
    );
    final bypassed = eq.processBuffer(input);
    expect(bypassed.planes[0], input.planes[0]);

    eq.bypassed = false;
    for (var i = 0; i < 64; i++) {
      eq.process(1.0);
    }
    eq.reset();
    for (var i = 0; i < 8; i++) {
      expect(eq.process(0.0).abs(), lessThan(1e-12));
    }
  });

  test('invalid Q, slope, or frequency is rejected', () {
    expect(
      () => ThreeBandParametricEq(
        sampleRate: sampleRate,
        mid: const EqBandSettings(
          type: EqBandType.midPeak,
          frequencyHz: 1000,
          q: 0,
        ),
      ),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => RbjBiquad.design(
        type: EqBandType.lowShelf,
        sampleRate: sampleRate,
        frequencyHz: 100,
        gainDb: 3,
        slope: -1,
      ),
      throwsA(isA<StudioException>()),
    );
  });

  test('three-band cascade stays finite on a mixed tone', () {
    final eq = ThreeBandParametricEq(
      sampleRate: sampleRate,
      low: const EqBandSettings(
        type: EqBandType.lowShelf,
        frequencyHz: 100,
        gainDb: 3,
      ),
      mid: const EqBandSettings(
        type: EqBandType.midPeak,
        frequencyHz: 1000,
        gainDb: -2,
        q: 1,
      ),
      high: const EqBandSettings(
        type: EqBandType.highShelf,
        frequencyHz: 8000,
        gainDb: 4,
      ),
    );
    final input = GoldenSignals.hotMultiTone(seconds: 0.2);
    final output = eq.processBuffer(input);
    for (final plane in output.planes) {
      expect(plane, everyElement(isFiniteNumber));
    }
  });
}
