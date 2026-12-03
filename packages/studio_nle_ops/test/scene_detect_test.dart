import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

/// Representative `studio.localSceneCutDetect.v1` document matching the
/// field set emitted by `tools/local_scene/detect_scenes.py`.
Map<String, dynamic> sampleRunnerReport({
  bool available = true,
  List<int> cutTimestampsMs = const [2000, 4000],
  double fps = 25,
  int durationMs = 6000,
  int frameCount = 150,
  int sceneCount = 3,
  String? reasonCode,
  String message = 'Detected 2 cut(s) / 3 scene(s) over 150 frames at 25 fps.',
}) => {
  'schemaVersion': localSceneCutDetectSchemaVersion,
  'available': available,
  'status': available ? 'available' : 'unavailable',
  'engineId': localSceneCutDetectEngineId,
  'performsModelInference': false,
  'fps': fps,
  'durationMs': durationMs,
  'frameCount': frameCount,
  'threshold': 0.35,
  'minSceneDurationMs': 400,
  'cutTimestampsMs': available ? cutTimestampsMs : const <int>[],
  'cuts': [
    if (available)
      for (var i = 0; i < cutTimestampsMs.length; i++)
        {
          'timestampMs': cutTimestampsMs[i],
          'frameIndex': (cutTimestampsMs[i] * fps / 1000).round(),
          'score': i == 0 ? 0.7563591503267973 : 0.8018397058823529,
          'histDiff': 1.0,
          'frameDiff': i == 0 ? 0.18786383442265794 : 0.3394656862745098,
          'confidence': i == 0 ? 0.7563591503267973 : 0.8018397058823529,
        },
  ],
  'sceneCount': available ? sceneCount : 0,
  'message': message,
  'honestyNote': SceneCutDetectResult.defaultHonesty,
  'mediaRef': 'scenes.mp4',
  'reasonCode': ?reasonCode,
};

void main() {
  group('SceneCutDetectRequest', () {
    test('accepts legal values and round-trips through JSON', () {
      final request = SceneCutDetectRequest(
        mediaRef: 'clip-a',
        sensitivityThreshold: 0.35,
        minSceneDurationMs: 400,
        startMs: 0,
        endMs: 6000,
      );
      request.validate();
      expect(request.mediaRef, 'clip-a');
      final copy = SceneCutDetectRequest.fromJson(
        jsonDecode(jsonEncode(request.toJson())) as Map<String, dynamic>,
      );
      expect(copy, request);
      expect(copy.toJson(), request.toJson());
    });

    test('applies defaults and accepts snake_case aliases', () {
      final parsed = SceneCutDetectRequest.fromJson({
        'media_ref': 'alias-clip',
        'threshold': 0.5,
        'min_scene_duration_ms': 250,
        'start_ms': 100,
        'end_ms': 900,
      });
      expect(parsed.mediaRef, 'alias-clip');
      expect(parsed.sensitivityThreshold, 0.5);
      expect(parsed.minSceneDurationMs, 250);
      expect(parsed.startMs, 100);
      expect(parsed.endMs, 900);

      final defaults = SceneCutDetectRequest(mediaRef: 'only-ref');
      expect(
        defaults.sensitivityThreshold,
        SceneCutDetectRequest.defaultSensitivityThreshold,
      );
      expect(
        defaults.minSceneDurationMs,
        SceneCutDetectRequest.defaultMinSceneDurationMs,
      );
    });

    test('rejects empty mediaRef, out-of-range threshold and durations', () {
      expect(() => SceneCutDetectRequest(mediaRef: ''), throwsArgumentError);
      expect(
        () => SceneCutDetectRequest(mediaRef: 'x', sensitivityThreshold: 0),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectRequest(mediaRef: 'x', sensitivityThreshold: 1.01),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectRequest(
          mediaRef: 'x',
          sensitivityThreshold: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectRequest(mediaRef: 'x', minSceneDurationMs: 0),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectRequest(mediaRef: 'x', startMs: -1),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectRequest(mediaRef: 'x', endMs: 0),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectRequest(mediaRef: 'x', startMs: 500, endMs: 500),
        throwsArgumentError,
      );
    });

    test('threshold of 1.0 is legal (closed upper bound)', () {
      final request = SceneCutDetectRequest(
        mediaRef: 'x',
        sensitivityThreshold: 1,
      );
      expect(request.sensitivityThreshold, 1);
    });
  });

  group('SceneCutPoint', () {
    test('round-trips and compares equal', () {
      final point = SceneCutPoint(
        timestampMs: 2000,
        confidence: 0.75,
        frameIndex: 50,
        score: 0.75,
        histDiff: 1,
        frameDiff: 0.18,
        reason: 'hard-cut',
      );
      final copy = SceneCutPoint.fromJson(
        jsonDecode(jsonEncode(point.toJson())) as Map<String, dynamic>,
      );
      expect(copy, point);
      expect(copy.toJson(), point.toJson());
      expect(point == SceneCutPoint.fromTimestamp(2000), isFalse);
    });

    test('rejects illegal timestamps and ranges', () {
      expect(
        () => SceneCutPoint(timestampMs: -1, confidence: 0.5),
        throwsArgumentError,
      );
      expect(
        () => SceneCutPoint(timestampMs: 0, confidence: 1.2),
        throwsArgumentError,
      );
      expect(
        () => SceneCutPoint(timestampMs: 0, confidence: -0.01),
        throwsArgumentError,
      );
      expect(
        () => SceneCutPoint(timestampMs: 0, confidence: 0, frameIndex: -1),
        throwsArgumentError,
      );
      expect(
        () => SceneCutPoint(timestampMs: 0, confidence: 0, histDiff: 1.1),
        throwsArgumentError,
      );
    });

    test(
      'parses snake_case runner fields and falls back score to confidence',
      () {
        final parsed = SceneCutPoint.fromJson({
          'timestamp_ms': 4000,
          'frame_index': 100,
          'score': 0.8,
          'hist_diff': 1.0,
          'frame_diff': 0.3,
        });
        expect(parsed.timestampMs, 4000);
        expect(parsed.frameIndex, 100);
        expect(parsed.confidence, 0.8);
        expect(parsed.histDiff, 1.0);
        expect(parsed.frameDiff, 0.3);
      },
    );
  });

  group('SceneCutDetectResult', () {
    test('parses detect_scenes.py-style JSON and round-trips', () {
      final parsed = LocalSceneCutDetectJsonParser.parse(sampleRunnerReport());
      expect(parsed.schemaVersion, localSceneCutDetectSchemaVersion);
      expect(parsed.available, isTrue);
      expect(parsed.status, SceneCutDetectStatus.available);
      expect(parsed.engineId, localSceneCutDetectEngineId);
      expect(parsed.performsModelInference, isFalse);
      expect(parsed.fps, 25);
      expect(parsed.durationMs, 6000);
      expect(parsed.frameCount, 150);
      expect(parsed.sceneCount, 3);
      expect(parsed.cutTimestampsMs, [2000, 4000]);
      expect(parsed.cuts, hasLength(2));
      expect(parsed.cuts.first.frameIndex, 50);
      expect(parsed.cuts.last.frameIndex, 100);
      expect(parsed.cuts.first.histDiff, 1);
      final again = SceneCutDetectResult.fromJson(
        jsonDecode(jsonEncode(parsed.toJson())) as Map<String, dynamic>,
      );
      expect(again, parsed);
      expect(again.toJson(), parsed.toJson());
    });

    test('derives timestamps or cuts when only one side is present', () {
      final fromCuts = LocalSceneCutDetectJsonParser.parse({
        'schemaVersion': localSceneCutDetectSchemaVersion,
        'available': true,
        'status': 'available',
        'engineId': localSceneCutDetectEngineId,
        'fps': 25,
        'durationMs': 6000,
        'cuts': [
          {'timestampMs': 2000, 'confidence': 0.9},
          {'timestampMs': 4000, 'confidence': 0.8},
        ],
      });
      expect(fromCuts.cutTimestampsMs, [2000, 4000]);
      expect(fromCuts.sceneCount, 3);

      final fromTs = LocalSceneCutDetectJsonParser.parse({
        'schemaVersion': localSceneCutDetectSchemaVersion,
        'available': true,
        'engineId': localSceneCutDetectEngineId,
        'fps': 25,
        'durationMs': 6000,
        'cutTimestampsMs': [2000, 4000],
      });
      expect(fromTs.cuts.map((c) => c.timestampMs), [2000, 4000]);
      expect(fromTs.sceneCount, 3);
    });

    test('rejects schema, consistency and range errors', () {
      expect(
        () => LocalSceneCutDetectJsonParser.parse({'schemaVersion': 'nope'}),
        throwsFormatException,
      );
      expect(
        () => LocalSceneCutDetectJsonParser.parse({
          ...sampleRunnerReport(),
          'cutTimestampsMs': [2000, 1500],
        }),
        throwsArgumentError,
      );
      expect(
        () => LocalSceneCutDetectJsonParser.parse({
          ...sampleRunnerReport(),
          'sceneCount': 99,
        }),
        throwsArgumentError,
      );
      expect(
        () => LocalSceneCutDetectJsonParser.parse({
          ...sampleRunnerReport(),
          'cuts': [
            {'timestampMs': 2000, 'confidence': 0.5},
          ],
        }),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectResult(
          available: true,
          status: SceneCutDetectStatus.unavailable,
          engineId: 'x',
          fps: 25,
          durationMs: 1000,
          sceneCount: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectResult(
          available: false,
          status: SceneCutDetectStatus.unavailable,
          engineId: 'x',
          fps: 0,
          durationMs: 0,
          sceneCount: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SceneCutDetectResult(
          available: true,
          status: SceneCutDetectStatus.available,
          engineId: '',
          fps: 25,
          durationMs: 1000,
          sceneCount: 1,
          performsModelInference: true,
        ),
        throwsArgumentError,
      );
    });

    test('unavailable factory is empty and honest', () {
      final result = SceneCutDetectResult.unavailable(
        reasonCode: SceneCutUnavailableReasons.webUnsupported,
        message: 'Web cannot run the OpenCV detector.',
      );
      expect(result.available, isFalse);
      expect(result.cutTimestampsMs, isEmpty);
      expect(result.cuts, isEmpty);
      expect(result.sceneCount, 0);
      expect(result.performsModelInference, isFalse);
      expect(result.honestyNote, contains('No cut points were invented'));
    });
  });

  group('UnavailableLocalSceneCutDetector', () {
    test('honestly degrades and does not invent cuts', () async {
      final detector = UnavailableLocalSceneCutDetector(
        reasonCode: SceneCutUnavailableReasons.webUnsupported,
      );
      expect(detector.isAvailable, isFalse);
      expect(detector.performsModelInference, isFalse);
      expect(detector.engineId, 'studio.local_scene.unavailable');

      final result = await detector.detect(
        SceneCutDetectRequest(
          mediaRef: 'web-clip',
          sensitivityThreshold: 0.4,
          minSceneDurationMs: 300,
        ),
      );
      expect(result.available, isFalse);
      expect(result.status, SceneCutDetectStatus.unavailable);
      expect(result.cutTimestampsMs, isEmpty);
      expect(result.cuts, isEmpty);
      expect(result.sceneCount, 0);
      expect(result.performsModelInference, isFalse);
      expect(result.reasonCode, SceneCutUnavailableReasons.webUnsupported);
      expect(result.mediaRef, 'web-clip');
      expect(result.threshold, 0.4);
      expect(result.minSceneDurationMs, 300);
      expect(result.message, contains('not available'));
      expect(result.honestyNote, contains('No cut points were invented'));
    });
  });

  group('SceneCutSplitPlanner', () {
    const planner = SceneCutSplitPlanner();

    test(
      'splits a clip at multiple in-range cuts into contiguous segments',
      () {
        final result = LocalSceneCutDetectJsonParser.parse(
          sampleRunnerReport(),
        );
        final plan = planner.plan(
          result: result,
          clipId: 'clip-a',
          trackId: 'V1',
          clipStartMs: 10000,
          durationMs: 6000,
        );
        expect(plan.hasSplits, isTrue);
        expect(plan.available, isTrue);
        expect(plan.segments, hasLength(3));
        expect(plan.steps, hasLength(2));
        expect(plan.acceptedCuts.map((c) => c.timestampMs), [2000, 4000]);
        expect(plan.segments.map((s) => [s.startMs, s.endMs, s.durationMs]), [
          [0, 2000, 2000],
          [2000, 4000, 2000],
          [4000, 6000, 2000],
        ]);
        expect(plan.segments.map((s) => s.clipId), [
          'clip-a-scene-1',
          'clip-a-scene-2',
          'clip-a-scene-3',
        ]);
        expect(plan.segments.first.timelineStartMs, 10000);
        expect(plan.segments.last.timelineEndMs, 16000);
        expect(plan.steps[0].sourceClipId, 'clip-a');
        expect(plan.steps[0].atOriginalMs, 2000);
        expect(plan.steps[0].atSourceMs, 2000);
        expect(plan.steps[0].leftClipId, 'clip-a-scene-1');
        expect(plan.steps[0].rightClipId, 'clip-a-right-1');
        expect(plan.steps[1].sourceClipId, 'clip-a-right-1');
        expect(plan.steps[1].atOriginalMs, 4000);
        expect(plan.steps[1].atSourceMs, 2000);
        expect(plan.steps[1].leftClipId, 'clip-a-scene-2');
        expect(plan.steps[1].rightClipId, 'clip-a-scene-3');

        final copy = SceneCutSplitPlan.fromJson(
          jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>,
        );
        expect(copy, plan);
        expect(copy.toJson(), plan.toJson());
      },
    );

    test('sorts unordered cuts and dedupes exact and tolerance-neighbours', () {
      final plan = planner.plan(
        durationMs: 6000,
        clipId: 'clip-b',
        minClipDurationMs: 200,
        dedupeToleranceMs: 40,
        cuts: [
          SceneCutPoint(timestampMs: 4000, confidence: 0.5, reason: 'late'),
          SceneCutPoint(timestampMs: 2000, confidence: 0.4, reason: 'low'),
          SceneCutPoint(timestampMs: 2000, confidence: 0.9, reason: 'keep'),
          SceneCutPoint(timestampMs: 2030, confidence: 0.6, reason: 'near'),
          SceneCutPoint(timestampMs: 0, confidence: 1, reason: 'head'),
          SceneCutPoint(timestampMs: 6000, confidence: 1, reason: 'tail'),
          SceneCutPoint(timestampMs: 9000, confidence: 1, reason: 'oob'),
        ],
      );
      expect(plan.acceptedCuts.map((c) => c.timestampMs), [2000, 4000]);
      expect(plan.acceptedCuts.first.confidence, 0.9);
      expect(plan.acceptedCuts.first.reason, 'keep');
      expect(plan.segments, hasLength(3));
      expect(
        plan.skippedCuts.map((s) => s.reasonCode).toSet(),
        containsAll([
          SceneCutSkipReasons.outOfRange,
          SceneCutSkipReasons.duplicate,
          SceneCutSkipReasons.mergedWithinTolerance,
        ]),
      );
      expect(
        plan.skippedCuts.where(
          (s) => s.reasonCode == SceneCutSkipReasons.outOfRange,
        ),
        hasLength(3),
      );
    });

    test(
      'protects minimum clip duration near the head, tail and neighbours',
      () {
        final plan = planner.plan(
          durationMs: 6000,
          clipId: 'clip-c',
          minClipDurationMs: 400,
          cutTimestampsMs: [100, 2000, 2200, 5800],
        );
        expect(plan.acceptedCuts.map((c) => c.timestampMs), [2000]);
        expect(plan.segments, hasLength(2));
        expect(plan.segments.first.endMs, 2000);
        expect(
          plan.skippedCuts.map((s) => [s.timestampMs, s.reasonCode]),
          containsAll([
            [100, SceneCutSkipReasons.minDurationHead],
            [2200, SceneCutSkipReasons.minDurationHead],
            [5800, SceneCutSkipReasons.minDurationTail],
          ]),
        );
      },
    );

    test('returns a single unsplit plan when the detector is unavailable', () {
      final plan = planner.plan(
        durationMs: 6000,
        clipId: 'clip-d',
        clipStartMs: 500,
        result: SceneCutDetectResult.unavailable(
          reasonCode: SceneCutUnavailableReasons.runnerUnavailable,
        ),
        cutTimestampsMs: [2000, 4000],
      );
      expect(plan.hasSplits, isFalse);
      expect(plan.available, isFalse);
      expect(plan.segments, hasLength(1));
      expect(plan.segments.single.clipId, 'clip-d');
      expect(plan.segments.single.startMs, 0);
      expect(plan.segments.single.endMs, 6000);
      expect(plan.segments.single.timelineStartMs, 500);
      expect(plan.segments.single.timelineEndMs, 6500);
      expect(plan.steps, isEmpty);
      expect(plan.acceptedCuts, isEmpty);
      expect(plan.reasonCode, SceneCutUnavailableReasons.runnerUnavailable);
      expect(
        plan.skippedCuts.every(
          (s) => s.reasonCode == SceneCutSkipReasons.detectorUnavailable,
        ),
        isTrue,
      );
    });

    test('is deterministic across repeated invocations', () {
      final cuts = [
        SceneCutPoint(timestampMs: 2500, confidence: 0.7),
        SceneCutPoint(timestampMs: 1200, confidence: 0.4),
        SceneCutPoint(timestampMs: 1210, confidence: 0.9),
        SceneCutPoint(timestampMs: 5000, confidence: 0.5),
      ];
      final first = planner.plan(
        durationMs: 8000,
        clipId: 'clip-e',
        trackId: 'V2',
        clipStartMs: 120,
        cuts: cuts,
        minClipDurationMs: 300,
        dedupeToleranceMs: 50,
      );
      final second = planner.plan(
        durationMs: 8000,
        clipId: 'clip-e',
        trackId: 'V2',
        clipStartMs: 120,
        cuts: cuts,
        minClipDurationMs: 300,
        dedupeToleranceMs: 50,
      );
      expect(second, first);
      expect(second.toJson(), first.toJson());
      expect(first.acceptedCuts.map((c) => c.timestampMs), [1210, 2500, 5000]);
    });
  });

  test('parses a real detect_scenes.py report when STUDIO_LOCAL_SCENE_E2E_JSON is set', () {
    const envName = 'STUDIO_LOCAL_SCENE_E2E_JSON';
    final path = Platform.environment[envName];
    if (path == null || path.isEmpty) {
      return;
    }
    final file = File(path);
    expect(file.existsSync(), isTrue, reason: 'missing report $path');
    final parsed = LocalSceneCutDetectJsonParser.parseString(
      file.readAsStringSync(),
    );
    expect(parsed.schemaVersion, localSceneCutDetectSchemaVersion);
    expect(parsed.available, isTrue);
    expect(parsed.engineId, localSceneCutDetectEngineId);
    expect(parsed.performsModelInference, isFalse);
    expect(parsed.fps, greaterThan(0));
    expect(parsed.durationMs, greaterThan(0));
    expect(parsed.sceneCount, 3);
    expect(parsed.cutTimestampsMs, hasLength(2));
    const expected = [2000, 4000];
    for (var i = 0; i < expected.length; i++) {
      expect(
        (parsed.cutTimestampsMs[i] - expected[i]).abs(),
        lessThanOrEqualTo(200),
        reason:
            'cut ${parsed.cutTimestampsMs[i]} is more than 200ms from ${expected[i]}',
      );
    }
    final again = SceneCutDetectResult.fromJson(
      jsonDecode(jsonEncode(parsed.toJson())) as Map<String, dynamic>,
    );
    expect(again.toJson(), parsed.toJson());

    final plan = const SceneCutSplitPlanner().plan(
      result: parsed,
      clipId: 'e2e-clip',
      durationMs: parsed.durationMs,
      minClipDurationMs: 400,
    );
    expect(plan.segments, hasLength(3));
    expect(plan.steps, hasLength(2));
    expect(plan.segments.first.startMs, 0);
    expect(plan.segments.last.endMs, parsed.durationMs);
    expect(
      plan.segments.fold<int>(0, (sum, s) => sum + s.durationMs),
      parsed.durationMs,
    );
  });
}
