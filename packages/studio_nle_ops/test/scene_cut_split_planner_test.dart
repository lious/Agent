import 'dart:convert';

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  // Inspect only top-level keys so nested objects (e.g. config.fps
  // versus plan.fps) cannot false-fail a lexicographic order check.
  final map = jsonDecode(encoded) as Map;
  expect(map.keys.toList(), keys, reason: 'top-level key order of $encoded');
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip<T>(
  T value,
  String encoded,
  List<String> keys,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) toCanonical,
) {
  expectKeyOrder(encoded, keys);
  final restored = fromJson(decodeMap(encoded));
  expect(restored, value);
  expect(toCanonical(restored), encoded);
  expect(toCanonical(value), encoded);
}

/// 9.0 s / 30 fps fixture matching the E2E four-shot source:
/// 0–2.0 s, 2.0–4.5 s, 4.5–7.0 s, 7.0–9.0 s.
List<FrameChangeSample> fourShotHardCutSamples({
  int durationMs = 9000,
  double fps = 30,
  double baseScore = 0.02,
  double cutScore = 0.85,
  double baseLuma = 0.45,
  List<int> cutTimestampsMs = const [2000, 4500, 7000],
}) {
  final frameCount = (durationMs / 1000.0 * fps).round();
  final cutFrames = {
    for (final stamp in cutTimestampsMs) (stamp / 1000.0 * fps).round(),
  };
  return [
    for (var i = 0; i < frameCount; i++)
      FrameChangeSample(
        frameIndex: i,
        timestampMs: (i / fps * 1000.0).round(),
        sceneScore: cutFrames.contains(i) ? cutScore : baseScore,
        lumaMean: baseLuma,
        histogramDiff: cutFrames.contains(i) ? cutScore : baseScore,
      ),
  ];
}

FrameChangeSample replaceSample(
  List<FrameChangeSample> samples, {
  required int frameIndex,
  double? sceneScore,
  double? lumaMean,
  double? histogramDiff,
}) {
  final current = samples[frameIndex];
  final next = current.copyWith(
    sceneScore: sceneScore ?? current.sceneScore,
    lumaMean: lumaMean ?? current.lumaMean,
    histogramDiff: histogramDiff ?? sceneScore ?? current.histogramDiff,
  );
  samples[frameIndex] = next;
  return next;
}

void expectSeamlessShots(
  SceneCutDetectorPlan plan, {
  required int sourceDurationMs,
  required int shotCount,
}) {
  expect(plan.shots, hasLength(shotCount));
  expect(plan.cuts, hasLength(shotCount - 1));
  expect(plan.nleSplitActions, hasLength(shotCount - 1));
  expect(plan.ffmpegSliceCommands, hasLength(shotCount));
  expect(plan.shots.first.startMs, 0);
  expect(plan.shots.last.endMs, sourceDurationMs);
  for (var i = 1; i < plan.shots.length; i++) {
    expect(plan.shots[i].startMs, plan.shots[i - 1].endMs);
    expect(plan.shots[i].startFrame, plan.shots[i - 1].endFrame);
    expect(plan.shots[i].entryCutKind, plan.cuts[i - 1].kind);
  }
}

void main() {
  const planner = SceneCutDetectorPlanner();

  group('SceneCutConfig presets', () {
    test('exposes three bilingual sensitivity grades in threshold order', () {
      expect(SceneCutSensitivityPreset.catalog, hasLength(3));
      expect(
        SceneCutSensitivityPreset.fastCutMusicVideo.id,
        'fast_cut_music_video',
      );
      expect(
        SceneCutSensitivityPreset.fastCutMusicVideo.nameEn,
        'Fast Cut Music Video',
      );
      expect(SceneCutSensitivityPreset.fastCutMusicVideo.nameZh, '快节奏 MV 切点');
      expect(
        SceneCutSensitivityPreset.standardEditorial.id,
        'standard_editorial',
      );
      expect(
        SceneCutSensitivityPreset.standardEditorial.nameEn,
        'Standard Editorial',
      );
      expect(SceneCutSensitivityPreset.standardEditorial.nameZh, '标准剪辑切点');
      expect(
        SceneCutSensitivityPreset.conservativeLongTake.id,
        'conservative_long_take',
      );
      expect(
        SceneCutSensitivityPreset.conservativeLongTake.nameEn,
        'Conservative Long Take',
      );
      expect(SceneCutSensitivityPreset.conservativeLongTake.nameZh, '长镜头保守切点');
      expect(
        SceneCutSensitivityPreset.fromId('standard_editorial'),
        SceneCutSensitivityPreset.standardEditorial,
      );
      expect(
        () => SceneCutSensitivityPreset.fromId('unknown_preset'),
        throwsArgumentError,
      );
    });

    test('built-in presets publish the required thresholds and names', () {
      final presets = SceneCutConfig.builtInPresets;
      expect(presets, hasLength(3));

      final fast = SceneCutConfig.fastCutMusicVideo();
      final standard = SceneCutConfig.standardEditorial();
      final conservative = SceneCutConfig.conservativeLongTake();

      expect(presets[0], fast);
      expect(presets[1], standard);
      expect(presets[2], conservative);
      expect(SceneCutConfig.byId('fast_cut_music_video'), fast);
      expect(
        SceneCutConfig.forPreset(SceneCutSensitivityPreset.standardEditorial),
        standard,
      );

      expect(fast.sceneScoreThreshold, 0.24);
      expect(fast.dissolveThreshold, 0.10);
      expect(fast.minShotDurationMs, 500);
      expect(fast.flashDebounceWindowMs, 120);
      expect(fast.dissolveMinFrames, 3);
      expect(fast.fps, 30);

      expect(standard.sceneScoreThreshold, 0.35);
      expect(standard.dissolveThreshold, 0.14);
      expect(standard.minShotDurationMs, 1000);
      expect(standard.flashDebounceWindowMs, 200);

      expect(conservative.sceneScoreThreshold, 0.50);
      expect(conservative.dissolveThreshold, 0.20);
      expect(conservative.minShotDurationMs, 2500);
      expect(conservative.flashDebounceWindowMs, 300);

      expect(fast.sceneScoreThreshold, lessThan(standard.sceneScoreThreshold));
      expect(
        standard.sceneScoreThreshold,
        lessThan(conservative.sceneScoreThreshold),
      );
      expect(fast.minShotDurationMs, lessThan(standard.minShotDurationMs));
      expect(
        standard.minShotDurationMs,
        lessThan(conservative.minShotDurationMs),
      );
      expect(
        fast.flashDebounceWindowMs,
        lessThan(standard.flashDebounceWindowMs),
      );
      expect(
        standard.flashDebounceWindowMs,
        lessThan(conservative.flashDebounceWindowMs),
      );
      expect(fast.dissolveThreshold, lessThan(standard.dissolveThreshold));
      expect(
        standard.dissolveThreshold,
        lessThan(conservative.dissolveThreshold),
      );
      expect(fast.nameEn, 'Fast Cut Music Video');
      expect(fast.nameZh, '快节奏 MV 切点');
      expect(standard.nameEn, 'Standard Editorial');
      expect(standard.nameZh, '标准剪辑切点');
      expect(conservative.nameEn, 'Conservative Long Take');
      expect(conservative.nameZh, '长镜头保守切点');
    });

    test('rejects illegal thresholds, fps, and luma guardrails', () {
      expect(
        () =>
            SceneCutConfig.standardEditorial().copyWith(sceneScoreThreshold: 0),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(
          sceneScoreThreshold: 1.2,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(
          dissolveThreshold: 0.35,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(dissolveThreshold: 0),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(minShotDurationMs: 0),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(
          flashDebounceWindowMs: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(fps: 48),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(
          flashLumaLowThreshold: 0.95,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(
          sceneScoreThreshold: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutConfig.standardEditorial().copyWith(fps: double.infinity),
        throwsArgumentError,
      );
    });

    test('accepts NTSC fractional frame rates and canonicalizes them', () {
      final ntsc = SceneCutConfig.standardEditorial().copyWith(
        fps: 24000 / 1001,
      );
      expect(ntsc.fps, 23.976);
      expect(
        SceneCutConfig.standardEditorial().copyWith(fps: 30000 / 1001).fps,
        29.97,
      );
      expect(
        SceneCutConfig.standardEditorial().copyWith(fps: 60000 / 1001).fps,
        59.94,
      );
      expect(SceneCutConfig.standardEditorial().copyWith(fps: 24).fps, 24);
      expect(SceneCutConfig.standardEditorial().copyWith(fps: 25).fps, 25);
      expect(SceneCutConfig.standardEditorial().copyWith(fps: 60).fps, 60);
    });

    test('config JSON round-trip is lexicographic and byte-identical', () {
      final config = SceneCutConfig.standardEditorial();
      final encoded = config.toCanonicalJson();
      expectCanonicalRoundTrip(
        config,
        encoded,
        SceneCutConfig.jsonKeys,
        SceneCutConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });
  });

  group('hard-cut detection and frame alignment', () {
    test('detects three hard cuts and four seamless 9s shots at 30 fps', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples();
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );

      expectSeamlessShots(plan, sourceDurationMs: 9000, shotCount: 4);
      expect(plan.cuts.map((cut) => cut.timestampMs).toList(), [
        2000,
        4500,
        7000,
      ]);
      expect(plan.cuts.map((cut) => cut.frameIndex).toList(), [60, 135, 210]);
      expect(
        plan.cuts.every((cut) => cut.kind == SceneCutKind.hardCut),
        isTrue,
      );
      expect(plan.cuts.every((cut) => cut.dissolveSpanMs == 0), isTrue);
      expect(plan.cuts.every((cut) => cut.score == 0.85), isTrue);
      expect(plan.fps, 30);
      expect(plan.frameCount, 270);

      expect(plan.shots[0].durationMs, 2000);
      expect(plan.shots[1].durationMs, 2500);
      expect(plan.shots[2].durationMs, 2500);
      expect(plan.shots[3].durationMs, 2000);
      expect(plan.shots.map((shot) => shot.shotId).toList(), [
        'shot_001',
        'shot_002',
        'shot_003',
        'shot_004',
      ]);
      expect(plan.shots.first.entryCutKind, isNull);
      expect(
        plan.shots
            .skip(1)
            .every((shot) => shot.entryCutKind == SceneCutKind.hardCut),
        isTrue,
      );
    });

    test('snaps off-grid cut timestamps onto the fps frame boundary', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples();
      // Nudge the middle cut 12 ms off the 4.500 s frame boundary.
      final index = samples.indexWhere((sample) => sample.frameIndex == 135);
      samples[index] = samples[index].copyWith(timestampMs: 4512);
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );
      expect(plan.cuts[1].rawTimestampMs, 4512);
      expect(plan.cuts[1].timestampMs, 4500);
      expect(plan.cuts[1].frameIndex, 135);
    });

    test('rejects non-monotonic samples and non-positive durations', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples();
      expect(
        () =>
            planner.plan(config: config, sourceDurationMs: 0, samples: samples),
        throwsArgumentError,
      );
      final disordered = [...samples]
        ..[10] = samples[10].copyWith(frameIndex: 2);
      expect(
        () => planner.plan(
          config: config,
          sourceDurationMs: 9000,
          samples: disordered,
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          config: config,
          sourceDurationMs: 9000,
          samples: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('flash-white / flash-black debounce', () {
    test('suppresses mid-shot flash pulses and keeps a single shot', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples(
        cutTimestampsMs: const [],
        cutScore: 0.02,
      );
      // Mid-timeline flash white (2 frames) then recovery, and a flash
      // black pulse later in the same long take.
      replaceSample(samples, frameIndex: 30, sceneScore: 0.95, lumaMean: 0.98);
      replaceSample(samples, frameIndex: 31, sceneScore: 0.90, lumaMean: 0.45);
      replaceSample(samples, frameIndex: 90, sceneScore: 0.93, lumaMean: 0.02);
      replaceSample(samples, frameIndex: 91, sceneScore: 0.88, lumaMean: 0.45);

      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );

      expectSeamlessShots(plan, sourceDurationMs: 9000, shotCount: 1);
      expect(plan.cuts, isEmpty);
      expect(plan.suppressedCandidates.map((item) => item.reason).toSet(), {
        SuppressedCutReason.flashWhiteDebounce,
        SuppressedCutReason.flashBlackDebounce,
      });
      expect(
        plan.suppressedCandidates.any(
          (item) =>
              item.frameIndex == 30 &&
              item.reason == SuppressedCutReason.flashWhiteDebounce,
        ),
        isTrue,
      );
      expect(
        plan.suppressedCandidates.any(
          (item) =>
              item.frameIndex == 90 &&
              item.reason == SuppressedCutReason.flashBlackDebounce,
        ),
        isTrue,
      );
    });

    test('does not suppress a hard cut that stays at extreme luma', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples(cutTimestampsMs: const [2000]);
      // Cut to a held white title card: luma stays high, no recovery.
      for (var i = 60; i < samples.length; i++) {
        samples[i] = samples[i].copyWith(
          lumaMean: 0.96,
          sceneScore: i == 60 ? 0.9 : 0.02,
        );
      }
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.timestampMs, 2000);
      expect(plan.cuts.single.kind, SceneCutKind.hardCut);
      expect(
        plan.suppressedCandidates.where(
          (item) =>
              item.reason == SuppressedCutReason.flashWhiteDebounce ||
              item.reason == SuppressedCutReason.flashBlackDebounce,
        ),
        isEmpty,
      );
    });
  });

  group('dissolve detection', () {
    test('classifies a mid-amplitude ramp as a dissolve with a span', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples(cutTimestampsMs: const []);
      // 8-frame mid-amplitude ramp around 3.000 s (frames 86–93).
      for (var i = 86; i <= 93; i++) {
        replaceSample(
          samples,
          frameIndex: i,
          sceneScore: 0.22,
          lumaMean: 0.45 + (i - 86) * 0.02,
          histogramDiff: 0.20,
        );
      }
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.kind, SceneCutKind.dissolve);
      expect(plan.cuts.single.dissolveSpanMs, greaterThan(0));
      expect(plan.cuts.single.dissolveSpanMs, 267); // 8 frames at 30 fps
      expect(plan.cuts.single.timestampMs, inInclusiveRange(2800, 3200));
      expectSeamlessShots(plan, sourceDurationMs: 9000, shotCount: 2);
    });
  });

  group('minimum shot duration suppression', () {
    test('suppresses a short competing pulse as too_short_shot', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples(cutTimestampsMs: const [2000]);
      // A weaker pulse 200 ms after the real cut (frame 66 @ 2200 ms).
      replaceSample(
        samples,
        frameIndex: 66,
        sceneScore: 0.60,
        histogramDiff: 0.60,
      );
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.timestampMs, 2000);
      expect(plan.cuts.single.score, 0.85);
      expect(
        plan.suppressedCandidates.any(
          (item) =>
              item.frameIndex == 66 &&
              item.reason == SuppressedCutReason.tooShortShot,
        ),
        isTrue,
      );
    });

    test('keeps the higher-score candidate inside a short window', () {
      final config = SceneCutConfig.standardEditorial();
      final samples = fourShotHardCutSamples(cutTimestampsMs: const [2000]);
      replaceSample(
        samples,
        frameIndex: 66,
        sceneScore: 0.99,
        histogramDiff: 0.99,
      );
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: samples,
      );
      expect(plan.cuts, hasLength(1));
      expect(plan.cuts.single.timestampMs, 2200);
      expect(plan.cuts.single.score, 0.99);
      expect(
        plan.suppressedCandidates.any(
          (item) =>
              item.frameIndex == 60 &&
              item.reason == SuppressedCutReason.tooShortShot,
        ),
        isTrue,
      );
    });

    test('conservative long take keeps fewer cuts than fast-cut MV', () {
      // Pulses every 800 ms: fast-cut (min 500 ms) should keep many,
      // conservative (min 2500 ms) should keep far fewer.
      final stamps = [800, 1600, 2400, 3200, 4000, 4800, 5600, 6400, 7200];
      final samples = fourShotHardCutSamples(cutTimestampsMs: stamps);
      final fast = planner.plan(
        config: SceneCutConfig.fastCutMusicVideo(),
        sourceDurationMs: 9000,
        samples: samples,
      );
      final conservative = planner.plan(
        config: SceneCutConfig.conservativeLongTake(),
        sourceDurationMs: 9000,
        samples: samples,
      );
      expect(fast.cuts.length, greaterThan(conservative.cuts.length));
      expect(fast.cuts.length, greaterThanOrEqualTo(6));
      expect(conservative.cuts.length, lessThanOrEqualTo(3));
      expect(
        conservative.suppressedCandidates.where(
          (item) => item.reason == SuppressedCutReason.tooShortShot,
        ),
        isNotEmpty,
      );
    });
  });

  group('NLE split actions, FFmpeg slice commands, and JSON', () {
    test('emits accurate NLE actions and FFmpeg slice commands', () {
      final config = SceneCutConfig.standardEditorial();
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 9000,
        samples: fourShotHardCutSamples(),
      );

      expect(plan.nleSplitActions, hasLength(3));
      expect(plan.nleSplitActions[0].splitOrder, 0);
      expect(plan.nleSplitActions[0].cutTimestampMs, 2000);
      expect(plan.nleSplitActions[0].cutFrameIndex, 60);
      expect(plan.nleSplitActions[0].cutKind, SceneCutKind.hardCut);
      expect(
        plan.nleSplitActions[0].leftClipRangeMs,
        ClipRangeMs(startMs: 0, endMs: 2000),
      );
      expect(
        plan.nleSplitActions[0].rightClipRangeMs,
        ClipRangeMs(startMs: 2000, endMs: 4500),
      );
      expect(plan.nleSplitActions[1].leftClipRangeMs.endMs, 4500);
      expect(plan.nleSplitActions[2].rightClipRangeMs.endMs, 9000);

      expect(plan.ffmpegSliceCommands, hasLength(4));
      expect(plan.ffmpegSliceCommands[0].startSec, '0.000');
      expect(plan.ffmpegSliceCommands[0].durationSec, '2.000');
      expect(plan.ffmpegSliceCommands[0].endSec, '2.000');
      expect(plan.ffmpegSliceCommands[0].outputFilename, 'shot_001.mp4');
      expect(plan.ffmpegSliceCommands[1].startSec, '2.000');
      expect(plan.ffmpegSliceCommands[1].durationSec, '2.500');
      expect(plan.ffmpegSliceCommands[1].endSec, '4.500');
      expect(plan.ffmpegSliceCommands[2].startSec, '4.500');
      expect(plan.ffmpegSliceCommands[2].durationSec, '2.500');
      expect(plan.ffmpegSliceCommands[3].startSec, '7.000');
      expect(plan.ffmpegSliceCommands[3].durationSec, '2.000');
      expect(plan.ffmpegSliceCommands[3].endSec, '9.000');

      for (final command in plan.ffmpegSliceCommands) {
        expect(command.args, containsAllInOrder(['-i', 'INPUT']));
        expect(command.args, containsAllInOrder(['-ss', command.startSec]));
        expect(command.args, containsAllInOrder(['-t', command.durationSec]));
        expect(command.args.last, command.outputFilename);
        // Frame-accurate seek: -ss comes after -i.
        expect(
          command.args.indexOf('-i'),
          lessThan(command.args.indexOf('-ss')),
        );
      }
    });

    test('every model round-trips with fixed lexicographic key order', () {
      final plan = planner.plan(
        config: SceneCutConfig.standardEditorial(),
        sourceDurationMs: 9000,
        samples: fourShotHardCutSamples(),
      );
      expectCanonicalRoundTrip(
        plan,
        plan.toCanonicalJson(),
        SceneCutDetectorPlan.jsonKeys,
        SceneCutDetectorPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.config,
        plan.config.toCanonicalJson(),
        SceneCutConfig.jsonKeys,
        SceneCutConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.cuts.first,
        plan.cuts.first.toCanonicalJson(),
        DetectedSceneCut.jsonKeys,
        DetectedSceneCut.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.shots.first,
        plan.shots.first.toCanonicalJson(),
        DetectedShotSegment.jsonKeys,
        DetectedShotSegment.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.nleSplitActions.first,
        plan.nleSplitActions.first.toCanonicalJson(),
        NleClipSplitAction.jsonKeys,
        NleClipSplitAction.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.ffmpegSliceCommands.first,
        plan.ffmpegSliceCommands.first.toCanonicalJson(),
        FfmpegShotSliceCommand.jsonKeys,
        FfmpegShotSliceCommand.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final sample = fourShotHardCutSamples().first;
      expectCanonicalRoundTrip(
        sample,
        sample.toCanonicalJson(),
        FrameChangeSample.jsonKeys,
        FrameChangeSample.fromJson,
        (value) => value.toCanonicalJson(),
      );

      // A plan that includes suppressed candidates also survives a
      // byte-identical round trip.
      final flashSamples = fourShotHardCutSamples();
      replaceSample(
        flashSamples,
        frameIndex: 30,
        sceneScore: 0.95,
        lumaMean: 0.98,
      );
      replaceSample(
        flashSamples,
        frameIndex: 31,
        sceneScore: 0.90,
        lumaMean: 0.45,
      );
      final flashPlan = planner.plan(
        config: SceneCutConfig.standardEditorial(),
        sourceDurationMs: 9000,
        samples: flashSamples,
      );
      expect(flashPlan.suppressedCandidates, isNotEmpty);
      expectCanonicalRoundTrip(
        flashPlan,
        flashPlan.toCanonicalJson(),
        SceneCutDetectorPlan.jsonKeys,
        SceneCutDetectorPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        flashPlan.suppressedCandidates.first,
        flashPlan.suppressedCandidates.first.toCanonicalJson(),
        SuppressedCutCandidate.jsonKeys,
        SuppressedCutCandidate.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });
  });

  group('legacy SceneCutSplitPlanner coexistence', () {
    test('existing scene-detect planner is still exported and callable', () {
      const legacy = SceneCutSplitPlanner();
      expect(legacy, isA<SceneCutSplitPlanner>());
      expect(SceneCutDetectorPlanner, isNot(equals(SceneCutSplitPlanner)));
      expect(SceneCutDetectorPlan, isNot(equals(SceneCutSplitPlan)));
    });
  });
}
