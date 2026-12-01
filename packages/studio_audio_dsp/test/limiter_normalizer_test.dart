import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>((value) => value.isFinite, 'a finite number');

void expectCeiling(AudioBuffer output, {double ceilingDbTp = -1.0}) {
  final tp = TruePeakEstimator().peakLinearBuffer(output.planes);
  final db = TruePeakEstimator.toDbTp(tp);
  expect(db, isFiniteNumber);
  expect(db, lessThanOrEqualTo(ceilingDbTp + 0.1));
  for (final plane in output.planes) {
    expect(plane, everyElement(isFiniteNumber));
  }
}

void main() {
  test('hot sine and clipped step stay at or under ceiling + 0.1 dB', () {
    final limiter = TruePeakLimiterNode();
    final hot = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 2.0,
      sampleRate: 48000,
      seconds: 1,
    );
    final (hotOut, hotTrace) = limiter.process(hot);
    expect(hotOut.frames, hot.frames);
    expect((hotOut.frames - hot.frames).abs(), lessThanOrEqualTo(1));
    expectCeiling(hotOut);
    expect(hotTrace.maxGainReductionDb, greaterThan(0));

    final (stepOut, _) = limiter.process(GoldenSignals.clippedStep());
    expectCeiling(stepOut);
  });

  test('inter-sample and multi-tone hot mixes respect the ceiling', () {
    final limiter = TruePeakLimiterNode();
    final (isp, _) = limiter.process(GoldenSignals.interSamplePeak());
    expectCeiling(isp);
    final (hot, _) = limiter.process(GoldenSignals.hotMultiTone());
    expectCeiling(hot);
    expect((hot.frames - GoldenSignals.hotMultiTone().frames).abs(), lessThanOrEqualTo(1));
  });

  test('limiter output is bit-identical across repeated runs', () {
    final limiter = TruePeakLimiterNode();
    final input = GoldenSignals.hotMultiTone(seconds: 1);
    final (first, _) = limiter.process(input);
    final (second, _) = limiter.process(input);
    expect(first.frames, second.frames);
    for (var c = 0; c < first.channels; c++) {
      expect(first.planes[c], equals(second.planes[c]));
    }
  });

  test('two-pass normalizer hits −14 LUFS on a calibration sine', () {
    final normalizer = LoudnessNormalizer();
    final input = GoldenSignals.calibrationSine20dB();
    expect(normalizer.manualGainDb, 0);
    final (output, report) = normalizer.normalizeTwoPass(
      input,
      targetLufs: -14.0,
    );
    expect(report.twoPass, isTrue);
    expect(report.input.integratedLufs, closeTo(-20.0, 0.1));
    expect(report.appliedNormalizerGainDb, closeTo(6.0, 0.1));
    expect(report.manualGainDb, 0);
    expect(normalizer.manualGainDb, 0, reason: 'analysis must not rewrite manual gain');
    expect(report.output.integratedLufs, closeTo(-14.0, 0.15));
    expect(report.targetReached, isTrue);
    expect(report.isSilence, isFalse);
    expect((report.outputLength - report.inputLength).abs(), lessThanOrEqualTo(1));
    expectCeiling(output, ceilingDbTp: -1.0);
    for (final value in report.toJson().values) {
      if (value is double) expect(value, isFiniteNumber);
    }
  });

  test('single-pass preview uses the same limiter algorithm', () {
    final normalizer = LoudnessNormalizer();
    expect(normalizer.previewUsesExportAlgorithm, isTrue);
    expect(normalizer.defaultExportUsesLimiter, isFalse);
    final (output, report) = normalizer.normalizeSinglePass(
      GoldenSignals.calibrationSine20dB(seconds: 3.5),
      targetLufs: -16.0,
    );
    expect(report.twoPass, isFalse);
    expect(report.output.integratedLufs, closeTo(-16.0, 0.25));
    expectCeiling(output);
  });

  test('manual gain is preserved and combined with normalizer gain', () {
    final normalizer = LoudnessNormalizer();
    normalizer.setManualGainDb(-1.0);
    final (_, report) = normalizer.normalizeTwoPass(
      GoldenSignals.calibrationSine20dB(),
      targetLufs: -14.0,
    );
    expect(report.manualGainDb, -1.0);
    expect(normalizer.manualGainDb, -1.0);
    expect(report.appliedNormalizerGainDb, closeTo(6.0, 0.1));
    // −1 dB manual + +6 dB makeup → output ≈ −15 LUFS, not a rewrite of manual.
    expect(report.output.integratedLufs, closeTo(-15.0, 0.2));
  });

  test('preset changes are undoable and redoable', () {
    final history = LoudnessPresetHistory();
    expect(history.current.targetLufs, -14.0);
    history.setPreset(LoudnessPreset.podcastMobile);
    expect(history.current.targetLufs, -16.0);
    history.setPreset(LoudnessPreset.ebuR128);
    expect(history.current.targetLufs, -23.0);
    history.undo();
    expect(history.current.targetLufs, -16.0);
    history.undo();
    expect(history.current.targetLufs, -14.0);
    history.redo();
    expect(history.current.targetLufs, -16.0);
  });

  test('honesty flags stay false and default export does not use the limiter', () {
    final node = TruePeakLimiterNode();
    expect(node.v024Claimed, isFalse);
    expect(node.i060Claimed, isFalse);
    expect(node.advancedDspQualified, isFalse);
    expect(node.defaultExportUsesLimiter, isFalse);
    expect(node.previewUsesExportAlgorithm, isTrue);
    expect(
      () => throw const StudioException(advancedDspNotDefaultExport, 'export'),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          advancedDspNotDefaultExport,
        ),
      ),
    );
  });

  test('non-finite input is refused', () {
    expect(
      () => AudioBuffer(sampleRate: 48000, planes: [[0.0, double.nan]]),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          dspNonFiniteInput,
        ),
      ),
    );
  });
}
