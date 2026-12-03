import 'dart:math' as math;

import 'package:studio_audio_dsp/src/sha256.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

void expectCeiling(AudioBuffer output, {double ceilingDbTp = -1.0}) {
  final tp = TruePeakEstimator().peakLinearBuffer(output.planes);
  final db = TruePeakEstimator.toDbTp(tp);
  expect(db, isFiniteNumber);
  expect(db, lessThanOrEqualTo(ceilingDbTp + 0.1));
}

void main() {
  final planner = PlatformLoudnessPlanner();

  test('FIPS 180-4 SHA-256 vectors used by the fingerprint digest', () {
    expect(
      Sha256.hashUtf8(''),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
    expect(
      Sha256.hashUtf8('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('known calibration sine measures within the official error bounds', () {
    final plan = planner.plan(GoldenSignals.calibrationSine20dB());
    expect(plan.isSilence, isFalse);
    expect(plan.pass1.integratedLufs, closeTo(-20.0, 0.1));
    expect(plan.pass1.truePeakDbTp, closeTo(-20.0, 0.2));
    expect(plan.pass1.lra, isNotNull);
    expect(plan.pass1.lra, closeTo(0.0, 0.15));
    expect(plan.pass1.thresholdLufs, isNotNull);
    expect(plan.pass1.thresholdLufs, isFiniteNumber);
    expect(plan.pass2.gainDb, closeTo(6.0, 0.1));
    expect(plan.pass2.limiterEngaged, isFalse);
    expect(plan.pass2.linear, isTrue);
    expect(plan.pass2.method, 'two-pass-gain-plus-true-peak-limiter');
    expect(plan.platformReviewClaimed, isFalse);
    expect(planner.v024Claimed, isFalse);
    expect(planner.defaultExportUsesLimiter, isFalse);
  });

  test(
    'YouTube preset normalizes to −14 LUFS and stays at or under −1 dBTP',
    () {
      final (output, report, plan) = planner.normalizeTwoPass(
        GoldenSignals.calibrationSine20dB(),
        preset: PlatformLoudnessPreset.youtube,
      );
      expect(plan.preset.targetLufs, -14.0);
      expect(plan.preset.ceilingDbTp, -1.0);
      expect(report.output.integratedLufs, closeTo(-14.0, 0.15));
      expect(report.targetReached, isTrue);
      expectCeiling(output, ceilingDbTp: -1.0);
    },
  );

  test('Apple Podcasts preset normalizes to −16 LUFS and stays at or under −1 dBTP', () {
    final (output, report, plan) = planner.normalizeTwoPass(
      GoldenSignals.calibrationSine20dB(),
      preset: PlatformLoudnessPreset.applePodcasts,
    );
    expect(plan.preset.id, 'apple-podcasts');
    expect(plan.preset.targetLufs, -16.0);
    expect(report.output.integratedLufs, closeTo(-16.0, 0.15));
    expectCeiling(output, ceilingDbTp: -1.0);
  });

  test(
    'EBU R128 preset normalizes to −23 LUFS and stays at or under −1 dBTP',
    () {
      final (output, report, plan) = planner.normalizeTwoPass(
        GoldenSignals.calibrationSine20dB(),
        preset: PlatformLoudnessPreset.ebuR128,
      );
      expect(plan.preset.id, 'ebu-r128');
      expect(plan.preset.targetLufs, -23.0);
      expect(report.output.integratedLufs, closeTo(-23.0, 0.15));
      expectCeiling(output, ceilingDbTp: -1.0);
    },
  );

  test('FFmpeg loudnorm parameters are deterministic and key-ordered', () {
    final input = GoldenSignals.calibrationSine20dB();
    final first = planner.plan(input, preset: PlatformLoudnessPreset.youtube);
    final second = planner.plan(input, preset: PlatformLoudnessPreset.youtube);
    expect(first.loudnorm, isNotNull);
    expect(first.loudnorm!.filterString, second.loudnorm!.filterString);
    expect(
      first.loudnorm!.orderedFields.keys.toList(),
      LoudnormParameters.keyOrder,
    );
    final filter = first.loudnorm!.filterString;
    expect(filter, startsWith('loudnorm='));
    expect(
      filter,
      matches(
        r'^loudnorm=I=-14\.0:TP=-1\.0:LRA=11\.0:measured_I=-?\d+\.\d{2}:measured_LRA=\d+\.\d{2}:measured_TP=-?\d+\.\d{2}:measured_thresh=-?\d+\.\d{2}:offset=0\.00:linear=true:print_format=json$',
      ),
    );
    expect(first.loudnorm!.fields['linear'], 'true');
    expect(first.loudnorm!.fields['print_format'], 'json');
    expect(first.loudnorm!.colonArguments.contains(' '), isFalse);
    expect(
      double.parse(first.loudnorm!.fields['measured_I']!),
      closeTo(-20.0, 0.15),
    );
    expect(
      double.parse(first.loudnorm!.fields['measured_TP']!),
      closeTo(-20.0, 0.2),
    );
    expect(
      double.parse(first.loudnorm!.fields['measured_LRA']!),
      closeTo(0.0, 0.15),
    );
  });

  test(
    'SmartRenderCache fingerprint is stable and changes with the preset',
    () {
      final input = GoldenSignals.calibrationSine20dB();
      final youtubeA = planner.plan(
        input,
        preset: PlatformLoudnessPreset.youtube,
      );
      final youtubeB = planner.plan(
        input,
        preset: PlatformLoudnessPreset.youtube,
      );
      final podcast = planner.plan(
        input,
        preset: PlatformLoudnessPreset.applePodcasts,
      );
      expect(youtubeA.fingerprint.sha256Hex, youtubeB.fingerprint.sha256Hex);
      expect(
        youtubeA.fingerprint.canonicalPayload,
        youtubeB.fingerprint.canonicalPayload,
      );
      expect(
        youtubeA.fingerprint.sha256Hex,
        isNot(podcast.fingerprint.sha256Hex),
      );
      expect(youtubeA.fingerprint.sha256Hex, matches(r'^[0-9a-f]{64}$'));
      expect(
        youtubeA.fingerprint.sha256Hex,
        Sha256.hashUtf8(youtubeA.fingerprint.canonicalPayload),
      );

      // The payload is compact JSON with lexicographically sorted keys.
      expect(youtubeA.fingerprint.canonicalPayload.startsWith('{'), isTrue);
      expect(
        youtubeA.fingerprint.canonicalPayload,
        contains('"presetId":"youtube"'),
      );
      expect(
        youtubeA.fingerprint.canonicalFields.keys,
        containsAll([
          'kind',
          'schemaVersion',
          'presetId',
          'targetLufs',
          'targetTruePeakDbTp',
          'targetLra',
          'linear',
          'inputIsSilence',
          'measuredIntegratedLufs',
          'measuredTruePeakDbTp',
          'measuredLra',
          'measuredThresholdLufs',
          'gainDb',
          'limiterEngaged',
        ]),
      );
      final cache = youtubeA.fingerprint.smartRenderCacheFields;
      expect(cache['loudness.presetId'], 'youtube');
      expect(cache['loudness.targetLufs'], '-14.00');
      expect(cache['loudness.targetTruePeakDbTp'], '-1.00');
      expect(cache['loudness.targetLra'], '11.00');
      expect(cache['loudness.linear'], 'true');
      expect(cache['loudness.sha256'], youtubeA.fingerprint.sha256Hex);
      expect(cache.containsKey('loudness.kind'), isTrue);
      for (final value in _doubles(youtubeA.toJson())) {
        expect(value, isFiniteNumber);
      }
    },
  );

  test('peaky low-loudness material plans a true-peak limiter engagement', () {
    final input = _sparsePulses();
    final plan = planner.plan(input, preset: PlatformLoudnessPreset.youtube);
    expect(plan.isSilence, isFalse);
    expect(plan.pass1.integratedLufs, isNotNull);
    expect(plan.pass1.truePeakDbTp, isNotNull);
    final predicted =
        plan.pass1.truePeakDbTp! +
        (plan.preset.targetLufs - plan.pass1.integratedLufs!);
    expect(
      plan.pass2.gainDb,
      closeTo(plan.preset.targetLufs - plan.pass1.integratedLufs!, 1e-9),
    );
    expect(plan.pass2.predictedTruePeakDbTp, closeTo(predicted, 1e-9));
    expect(predicted, greaterThan(plan.preset.ceilingDbTp));
    expect(plan.pass2.limiterEngaged, isTrue);
  });

  test(
    'silence is a no-op plan with a stable fingerprint and no loudnorm filter',
    () {
      final first = planner.plan(GoldenSignals.silence());
      final second = planner.plan(GoldenSignals.silence());
      expect(first.isSilence, isTrue);
      expect(first.loudnorm, isNull);
      expect(first.pass2.method, 'silence-no-op');
      expect(first.pass2.gainDb, 0.0);
      expect(first.pass2.limiterEngaged, isFalse);
      expect(first.fingerprint.sha256Hex, second.fingerprint.sha256Hex);
      expect(first.fingerprint.canonicalFields['inputIsSilence'], 'true');
      expect(
        first.fingerprint.canonicalFields['measuredIntegratedLufs'],
        'n/a',
      );
      for (final value in _doubles(first.toJson())) {
        expect(value, isFiniteNumber);
      }
    },
  );

  test(
    'a two-level programme has a larger LRA than a constant calibration sine',
    () {
      final steady = planner.plan(
        GoldenSignals.calibrationSine20dB(seconds: 10),
      );
      // 5 s at -20 dBFS then 5 s at -32 dBFS: 3 s short-term windows see
      // both plateaus, so Tech 3342 LRA must open up.
      final stepped = planner.plan(_twoLevelSine());
      expect(steady.pass1.lra, closeTo(0.0, 0.15));
      expect(stepped.isSilence, isFalse);
      expect(stepped.pass1.lra, isNotNull);
      expect(stepped.pass1.lra!, greaterThan(4.0));
    },
  );
}

/// 10 s stereo sine: first half at -20 dBFS peak, second half at -32 dBFS.
AudioBuffer _twoLevelSine({int sampleRate = 48000, double seconds = 10}) {
  final frames = (sampleRate * seconds).round();
  final mid = frames ~/ 2;
  final high = math.pow(10, -20 / 20).toDouble();
  final low = math.pow(10, -32 / 20).toDouble();
  final omega = 2 * math.pi * 1000 / sampleRate;
  final plane = [
    for (var i = 0; i < frames; i++)
      (i < mid ? high : low) * math.sin(omega * i),
  ];
  return AudioBuffer.stereo(
    plane,
    List<double>.from(plane),
    sampleRate: sampleRate,
  );
}

/// Sparse full-scale-ish pulses in a 5 s bed: integrated loudness is
/// low, true peak stays high, so a boost to −14 LUFS must plan a limiter.
AudioBuffer _sparsePulses({int sampleRate = 48000, double seconds = 5}) {
  final frames = (sampleRate * seconds).round();
  final plane = List<double>.filled(frames, 0);
  final pulse = math.max(1, (0.01 * sampleRate).round());
  for (var start = 0; start < frames; start += sampleRate) {
    for (var i = 0; i < pulse && start + i < frames; i++) {
      plane[start + i] = 0.95 * math.sin(2 * math.pi * 1000 * i / sampleRate);
    }
  }
  return AudioBuffer.stereo(
    plane,
    List<double>.from(plane),
    sampleRate: sampleRate,
  );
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
