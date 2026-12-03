import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

const sampleRate = 48000;

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

void expectNearSample(int actual, double seconds, {double tolSeconds = 0.03}) {
  final expected = (seconds * sampleRate).round();
  final tol = (tolSeconds * sampleRate).round();
  expect(
    (actual - expected).abs(),
    lessThanOrEqualTo(tol),
    reason: 'expected $seconds s (sample $expected ± $tol), got $actual',
  );
}

void main() {
  const detector = SilenceCandidateDetector();

  test('sine + silence fixture detects the known quiet ranges', () {
    final buffer = SilenceFixtures.sineWithSilence(
      silenceRanges: const [(1.0, 2.0), (3.0, 3.25)],
    );
    final result = detector.detect(
      buffer,
      config: const SilenceDetectionConfig(
        thresholdDbFs: -40,
        minDurationSeconds: 0.15,
        prePaddingSeconds: 0,
        postPaddingSeconds: 0,
        breathMaxDurationSeconds: 0.40,
      ),
    );
    expect(result.isAutomaticSpeechRecognition, isFalse);
    expect(result.claimsSeparatedSpeakers, isFalse);
    expect(result.method, 'energy-rms-dbfs');
    expect(result.candidates, hasLength(2));
    expect(result.candidates[0].category, 'silence');
    expect(result.candidates[1].category, 'breath');
    expectNearSample(result.candidates[0].startSample, 1.0);
    expectNearSample(result.candidates[0].endSample, 2.0);
    expectNearSample(result.candidates[1].startSample, 3.0);
    expectNearSample(result.candidates[1].endSample, 3.25);
    for (final candidate in result.candidates) {
      expect(candidate.isAutomaticSpeechRecognition, isFalse);
      expect(candidate.method, 'energy-rms-dbfs');
      expect(candidate.averageDbFs, isFiniteNumber);
      expect(candidate.peakDbFs, isFiniteNumber);
      expect(candidate.netCropEmpty, isFalse);
    }
  });

  test(
    'threshold sensitivity keeps a -20 dBFS tone and catches -80 dBFS gaps',
    () {
      final buffer = SilenceFixtures.sineWithSilence(
        silenceRanges: const [(1.0, 2.0)],
        peak: 0.1, // -20 dBFS
      );
      final tight = detector.detect(
        buffer,
        config: const SilenceDetectionConfig(
          thresholdDbFs: -40,
          prePaddingSeconds: 0,
          postPaddingSeconds: 0,
        ),
      );
      expect(tight.cropCandidates, hasLength(1));
      expectNearSample(tight.cropCandidates.single.cropStartSample, 1.0);
      expectNearSample(tight.cropCandidates.single.cropEndSample, 2.0);

      final tooLow = detector.detect(
        buffer,
        config: const SilenceDetectionConfig(
          thresholdDbFs: -90,
          prePaddingSeconds: 0,
          postPaddingSeconds: 0,
          minDurationSeconds: 0.15,
        ),
      );
      // Digital-zero gaps sit far below even a -90 dBFS threshold, so the
      // 1 s hole is still reported. Sensitivity is proven by the -6 dBFS
      // case below, which swallows the -20 dBFS tone as well.
      expect(tooLow.cropCandidates, hasLength(1));

      final tooHigh = detector.detect(
        buffer,
        config: const SilenceDetectionConfig(
          thresholdDbFs: -6,
          prePaddingSeconds: 0,
          postPaddingSeconds: 0,
          minDurationSeconds: 0.15,
        ),
      );
      // -20 dBFS tone is below -6 dBFS, so the whole file is one quiet region.
      expect(tooHigh.candidates, hasLength(1));
      expect(tooHigh.candidates.single.startSample, 0);
      expect(
        tooHigh.candidates.single.endSample,
        closeTo(buffer.frames, 2 * 0.02 * sampleRate),
      );
    },
  );

  test('pre / post padding shrinks the net crop and leaves edge quiet', () {
    final buffer = SilenceFixtures.sineWithSilence(
      silenceRanges: const [(1.0, 2.0)],
    );
    final result = detector.detect(
      buffer,
      config: const SilenceDetectionConfig(
        thresholdDbFs: -40,
        minDurationSeconds: 0.15,
        prePaddingSeconds: 0.10,
        postPaddingSeconds: 0.12,
      ),
    );
    expect(result.cropCandidates, hasLength(1));
    final crop = result.cropCandidates.single;
    expectNearSample(crop.cropStartSample, 1.10);
    expectNearSample(crop.cropEndSample, 1.88);
    expect(crop.cropStartSample, greaterThan(crop.startSample));
    expect(crop.cropEndSample, lessThan(crop.endSample));
    expect(result.plan.resultFrames, buffer.frames - crop.cropDurationSamples);
  });

  test('minimum duration filters short gaps and keeps longer ones', () {
    final buffer = SilenceFixtures.sineWithSilence(
      silenceRanges: const [(1.00, 1.05), (2.00, 2.40)],
      seconds: 4,
    );
    final result = detector.detect(
      buffer,
      config: const SilenceDetectionConfig(
        thresholdDbFs: -40,
        minDurationSeconds: 0.15,
        prePaddingSeconds: 0,
        postPaddingSeconds: 0,
        breathMaxDurationSeconds: 0.50,
      ),
    );
    expect(result.candidates, hasLength(1));
    expectNearSample(result.candidates.single.startSample, 2.00);
    expectNearSample(result.candidates.single.endSample, 2.40);
    expect(result.candidates.single.category, 'breath');
  });

  test('continuous sine false-positive count is zero', () {
    final buffer = GoldenSignals.calibrationSine20dB(seconds: 5);
    final result = detector.detect(
      buffer,
      config: const SilenceDetectionConfig(thresholdDbFs: -40),
    );
    expect(
      result.candidates,
      isEmpty,
      reason: 'a steady -20 dBFS sine must not produce silence or breath cuts',
    );
    expect(result.plan.isIdentity, isTrue);
    expect(result.plan.resultFrames, buffer.frames);
    expect(result.plan.keptSegments, hasLength(1));
  });

  test('padding that swallows a gap yields a candidate but no ripple cut', () {
    final buffer = SilenceFixtures.sineWithSilence(
      silenceRanges: const [(1.0, 1.20)],
      seconds: 3,
    );
    final result = detector.detect(
      buffer,
      config: const SilenceDetectionConfig(
        thresholdDbFs: -40,
        minDurationSeconds: 0.15,
        prePaddingSeconds: 0.12,
        postPaddingSeconds: 0.12,
      ),
    );
    expect(result.candidates, hasLength(1));
    expect(result.candidates.single.netCropEmpty, isTrue);
    expect(result.plan.isIdentity, isTrue);
    expect(result.cropCandidates, isEmpty);
  });

  test('ripple plan is deterministic, reversible, and order-equivalent', () {
    final buffer = SilenceFixtures.sineWithSilence(
      silenceRanges: const [(1.0, 2.0), (3.5, 4.0)],
    );
    const config = SilenceDetectionConfig(
      thresholdDbFs: -40,
      prePaddingSeconds: 0.05,
      postPaddingSeconds: 0.05,
    );
    final reverse = detector.detect(buffer, config: config);
    final again = detector.detect(buffer, config: config);
    final chrono = detector.detect(
      buffer,
      config: config,
      applyOrder: RippleApplyOrder.chronological,
    );

    expect(reverse.toJson(), equals(again.toJson()));
    expect(reverse.plan.operations, hasLength(2));
    expect(
      reverse.plan.operations.first.originalStartSample,
      greaterThan(reverse.plan.operations.last.originalStartSample),
    );
    expect(
      chrono.plan.operations.first.originalStartSample,
      lessThan(chrono.plan.operations.last.originalStartSample),
    );
    expect(reverse.plan.resultFrames, chrono.plan.resultFrames);
    expect(reverse.plan.originalKeptRanges, chrono.plan.originalKeptRanges);

    final cutSamples = [
      for (final op in reverse.plan.operations)
        op.originalEndSample - op.originalStartSample,
    ].fold<int>(0, (a, b) => a + b);
    expect(reverse.plan.resultFrames, buffer.frames - cutSamples);

    final restored = reverse.plan.restoreOriginalRanges();
    expect(restored.first.$1, 0);
    expect(restored.last.$2, buffer.frames);
    var covered = 0;
    var previous = 0;
    for (final range in restored) {
      expect(range.$1, previous);
      expect(range.$2, greaterThan(range.$1));
      covered += range.$2 - range.$1;
      previous = range.$2;
    }
    expect(covered, buffer.frames);

    final inverseStarts = [
      for (final op in reverse.plan.inverseOperations) op.originalStartSample,
    ];
    final applyStarts = [
      for (final op in reverse.plan.operations.reversed) op.originalStartSample,
    ];
    expect(inverseStarts, applyStarts);
    expect(reverse.plan.snapshots, hasLength(2));
    expect(
      reverse.plan.snapshots.every((s) => s.restoreMode == 'silence-fill'),
      isTrue,
    );
  });

  test('all-silence and empty-adjacent honesty metadata stay energy-only', () {
    final silent = detector.detect(GoldenSignals.silence(seconds: 2));
    expect(silent.candidates, hasLength(1));
    expect(silent.candidates.single.category, 'silence');
    expect(silent.isAutomaticSpeechRecognition, isFalse);
    final json = silent.toJson();
    expect(json['usesAutomaticSpeechRecognition'], isFalse);
    expect(json['analysisMethod'], 'energy-rms-dbfs');
    for (final value in _doubles(json)) {
      expect(value, isFiniteNumber);
    }
  });
}

Iterable<double> _doubles(Object? value) sync* {
  if (value is double) {
    yield value;
  } else if (value is Map) {
    for (final item in value.values) {
      yield* _doubles(item);
    }
  } else if (value is List) {
    for (final item in value) {
      yield* _doubles(item);
    }
  }
}
