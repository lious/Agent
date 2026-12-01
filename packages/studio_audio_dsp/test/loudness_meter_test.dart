import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>((value) => value.isFinite, 'a finite number');

void main() {
  test('48 kHz K-weighting matches the ITU-R BS.1770-4 table', () {
    final k = KWeighting.forSampleRate(48000);
    expect(k.pre.b0, closeTo(1.53512485958697, 1e-12));
    expect(k.pre.b1, closeTo(-2.69169618940638, 1e-12));
    expect(k.pre.b2, closeTo(1.19839281085285, 1e-12));
    expect(k.pre.a1, closeTo(-1.69065929318241, 1e-12));
    expect(k.pre.a2, closeTo(0.73248077421585, 1e-12));
    expect(k.rlb.b0, closeTo(1.0, 1e-12));
    expect(k.rlb.b1, closeTo(-2.0, 1e-12));
    expect(k.rlb.b2, closeTo(1.0, 1e-12));
    expect(k.rlb.a1, closeTo(-1.99004745483398, 1e-12));
    expect(k.rlb.a2, closeTo(0.99007225036621, 1e-12));
  });

  test('1 kHz −20 dBFS stereo 48 kHz calibrates to −20 LUFS', () {
    final meter = LoudnessMeter();
    final reading = meter.analyze(GoldenSignals.calibrationSine20dB());
    expect(reading.isSilence, isFalse);
    expect(reading.integratedLufs, closeTo(-20.0, 0.1));
    expect(reading.momentaryLufs, closeTo(-20.0, 0.1));
    expect(reading.shortTermLufs, closeTo(-20.0, 0.1));
    expect(reading.truePeakDbTp, closeTo(-20.0, 0.2));
    expect(reading.toJson().values.whereType<double>(), everyElement(isFiniteNumber));
  });

  test('1 kHz −23 dBFS stereo 48 kHz calibrates to −23 LUFS', () {
    final reading = LoudnessMeter().analyze(GoldenSignals.calibrationSine23dB());
    expect(reading.integratedLufs, closeTo(-23.0, 0.1));
    expect(reading.momentaryLufs, closeTo(-23.0, 0.1));
  });

  test('1 kHz −20 dBFS at 44.1 kHz also calibrates within 0.15 LU', () {
    final reading = LoudnessMeter().analyze(
      GoldenSignals.calibrationSine20dB(sampleRate: 44100),
    );
    expect(reading.integratedLufs, closeTo(-20.0, 0.15));
    expect(reading.isSilence, isFalse);
  });

  test('silence is flagged and never leaks NaN or Inf into JSON', () {
    final reading = LoudnessMeter().analyze(GoldenSignals.silence());
    expect(reading.isSilence, isTrue);
    expect(reading.integratedLufs, isNull);
    expect(reading.display(reading.integratedLufs), 'silence');
    final json = reading.toJson();
    expect(json['isSilence'], isTrue);
    expect(json['silenceFloorLufs'], -70.0);
    for (final value in json.values) {
      if (value is double) expect(value, isFiniteNumber);
    }
  });

  test('inter-sample peak exceeds the sample peak', () {
    final buffer = GoldenSignals.interSamplePeak();
    final reading = LoudnessMeter().analyze(buffer);
    expect(reading.truePeakDbTp, isNotNull);
    expect(reading.samplePeakDb, isNotNull);
    expect(reading.truePeakDbTp! > reading.samplePeakDb! + 0.05, isTrue);
  });

  test('speech-like bursts produce a finite gated integrated loudness', () {
    final reading = LoudnessMeter().analyze(GoldenSignals.speechLikeBurst());
    expect(reading.isSilence, isFalse);
    expect(reading.integratedLufs, isNotNull);
    expect(reading.integratedLufs, isFiniteNumber);
    expect(reading.integratedLufs! < reading.maxMomentaryLufs!, isTrue);
  });
}
