import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

VisionTrackResult inferenceTrack({
  List<(int, double, double, double, double, double)> frames = const [
    (0, 0.20, 0.25, 0.18, 0.50, 0.91),
    (400, 0.35, 0.25, 0.18, 0.50, 0.88),
    (800, 0.55, 0.25, 0.18, 0.50, 0.93),
    (1200, 0.70, 0.25, 0.18, 0.50, 0.90),
  ],
  bool available = true,
  bool performsModelInference = true,
  String runnerId = 'studio.local_vision.track_subject.v1',
  String modelId = 'opencv-zoo/face_detection_yunet_2023mar+opencv/hog_default_people_detector',
  String source = VisionDetectionSources.hog,
}) => VisionTrackResult(
  available: available,
  status: available
      ? VisionTrackStatus.available
      : VisionTrackStatus.unavailable,
  runnerId: runnerId,
  modelId: modelId,
  modelLicense: 'Apache-2.0',
  backend: 'opencv/yunet-onnx+hog',
  performsModelInference: performsModelInference,
  honesty: VisionTrackResult.inferenceHonesty,
  frames: [
    for (final f in frames)
      VisionTrackFrame(
        timeMs: f.$1,
        box: VisionDetectionBox(f.$2, f.$3, f.$4, f.$5),
        confidence: f.$6,
        label: 'person',
        source: source,
      ),
  ],
);

void expectMonotonicFollow(AutoReframePlan plan, {double minTravel = 0.05}) {
  for (var i = 1; i < plan.keys.length; i++) {
    expect(
      plan.keys[i].rect.x + 1e-12,
      greaterThanOrEqualTo(plan.keys[i - 1].rect.x),
      reason: 'crop x should not jump backwards at t=${plan.keys[i].time}',
    );
  }
  expect(
    plan.keys.last.rect.x,
    greaterThan(plan.keys.first.rect.x + minTravel),
    reason:
        'crop should travel left-to-right '
        '(${plan.keys.first.rect.x} -> ${plan.keys.last.rect.x})',
  );
}

void main() {
  test('request and box JSON roundtrip, clamping and validation', () {
    final request = VisionTrackRequest(
      mediaRef: 'clip-001',
      startTimeMs: 0,
      endTimeMs: 2500,
      sampleFps: 25,
      subjectPreference: VisionSubjectPreference.person,
      confidenceThreshold: 0.4,
      preferredRunnerId: 'studio.local_vision.track_subject.v1',
    );
    final copy = VisionTrackRequest.fromJson(
      jsonDecode(jsonEncode(request.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), request.toJson());
    expect(
      () => VisionTrackRequest(mediaRef: '', confidenceThreshold: 0.5),
      throwsArgumentError,
    );
    expect(
      () => VisionTrackRequest(mediaRef: 'x', confidenceThreshold: 1.2),
      throwsArgumentError,
    );
    final clamped = VisionDetectionBox.clamped(-0.2, 0.1, 0.4, 0.2);
    expect(clamped.x, 0);
    expect(clamped.width, closeTo(0.2, 1e-12));
    expect(clamped.centerY, closeTo(0.2, 1e-12));
    expect(
      () => VisionDetectionBox.clamped(0.9, 0.9, 0.2, 0.2),
      returnsNormally,
    );
    expect(
      () => VisionDetectionBox.clamped(1.2, 0.1, 0.2, 0.2),
      throwsArgumentError,
    );
  });

  test(
    'UnavailableLocalVisionTracker degrades honestly without inventing boxes',
    () async {
      const tracker = UnavailableLocalVisionTracker();
      expect(tracker.isAvailable, isFalse);
      expect(tracker.performsModelInference, isFalse);
      final result = await tracker.track(
        VisionTrackRequest(mediaRef: 'web-clip'),
      );
      expect(result.available, isFalse);
      expect(result.status, VisionTrackStatus.unavailable);
      expect(result.performsModelInference, isFalse);
      expect(result.frames, isEmpty);
      expect(result.canClaimModelInference, isFalse);
      expect(
        result.unavailableReasonCode,
        VisionUnavailableReasons.runnerUnavailable,
      );
      expect(result.mediaRef, 'web-clip');
      expect(result.honesty, contains('No detection boxes were invented'));
      expect(result.tryToMotionTrackPath(), isNull);
      expect(result.toMotionTrackPath, throwsArgumentError);
    },
  );

  test('parser accepts studio.localVisionTrack.v1 and rejects forgeries', () {
    final json = {
      'schemaVersion': localVisionTrackSchemaVersion,
      'available': true,
      'status': 'available',
      'runnerId': 'studio.local_vision.track_subject.v1',
      'modelId': 'opencv/hog_default_people_detector',
      'modelLicense': 'Apache-2.0',
      'backend': 'opencv/hog',
      'performsModelInference': true,
      'honesty': VisionTrackResult.inferenceHonesty,
      'averageConfidence': 0.9,
      'mediaRef': 'clip',
      'sourceWidth': 1280,
      'sourceHeight': 720,
      'frames': [
        {
          'timeMs': 0,
          'ptsUs': 0,
          'x': 0.1,
          'y': 0.2,
          'width': 0.2,
          'height': 0.4,
          'confidence': 0.8,
          'label': 'person',
          'source': 'hog',
          'available': true,
        },
        {
          'timeMs': 40,
          'box': [0.15, 0.2, 0.2, 0.4],
          'confidence': 0.85,
          'label': 'person',
          'source': 'hog',
          'available': true,
        },
      ],
    };
    final parsed = LocalVisionTrackJsonParser.parse(json);
    expect(parsed.canClaimModelInference, isTrue);
    expect(parsed.frames, hasLength(2));
    expect(parsed.frames.first.box!.centerX, closeTo(0.2, 1e-12));
    expect(parsed.frames[1].timeMs, 40);
    expect(parsed.frames[1].ptsUs, 40000);
    final viaString = LocalVisionTrackJsonParser.parseString(jsonEncode(json));
    expect(viaString.toJson(), parsed.toJson());
    final copy = VisionTrackResult.fromJson(
      jsonDecode(jsonEncode(parsed.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), parsed.toJson());

    expect(
      () => LocalVisionTrackJsonParser.parse({
        'schemaVersion': 'studio.localVisionTrack.v0',
        'frames': [],
      }),
      throwsFormatException,
    );
    expect(
      () => LocalVisionTrackJsonParser.parse({
        ...json,
        'performsModelInference': true,
        'runnerId': '',
        'modelId': '',
      }),
      throwsArgumentError,
    );
    expect(
      () => LocalVisionTrackJsonParser.parse({
        ...json,
        'frames': [
          {
            'timeMs': 10,
            'box': [0.1, 0.1, 0.1, 0.1],
            'confidence': 0.5,
            'available': true,
          },
          {
            'timeMs': 10,
            'box': [0.2, 0.1, 0.1, 0.1],
            'confidence': 0.5,
            'available': true,
          },
        ],
      }),
      throwsArgumentError,
    );
  });

  test('toMotionTrackPath uses seconds and box centers with localVision provenance', () {
    final result = inferenceTrack();
    final path = result.toMotionTrackPath();
    expect(path.provenance, TrackingProvenance.localVision);
    expect(path.performsModelInference, isFalse);
    expect(path.samples, hasLength(4));
    expect(path.samples.first.time, 0);
    expect(path.samples[1].time, closeTo(0.4, 1e-12));
    expect(path.samples.first.position.x, closeTo(0.20 + 0.18 / 2, 1e-12));
    expect(path.samples.last.position.x, closeTo(0.70 + 0.18 / 2, 1e-12));
    expect(path.samples.first.confidence, 0.91);
  });

  test(
    'planFromVisionTrack claims inference only for a validated runner result',
    () {
      const planner = AutoReframePlanner();
      final vision = inferenceTrack();
      for (final target in AdmittedAspects.targets) {
        final plan = planner.planFromVisionTrack(
          targetAspect: target,
          vision: vision,
          smoothing: const ReframeSmoothing.none(),
        );
        expect(plan.metadata.performsModelInference, isTrue);
        expect(plan.metadata.runnerId, vision.runnerId);
        expect(plan.metadata.modelId, vision.modelId);
        expect(plan.metadata.modelLicense, 'Apache-2.0');
        expect(plan.metadata.backend, 'opencv/yunet-onnx+hog');
        expect(plan.metadata.inferenceDeclaration, contains(vision.runnerId));
        expect(plan.metadata.inferenceDeclaration, contains(vision.modelId));
        expect(plan.metadata.honesty, AutoReframeMetadata.localVisionHonesty);
        expect(plan.metadata.driver, ReframeDriver.motionTrackPath);
        expectMonotonicFollow(plan);
        final copy = AutoReframePlan.fromJson(
          jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>,
        );
        expect(copy.toJson(), plan.toJson());
      }
    },
  );

  test(
    'unavailable or non-inference vision results do not claim model inference',
    () async {
      const planner = AutoReframePlanner();
      const tracker = UnavailableLocalVisionTracker();
      final unavailable = await tracker.track(
        VisionTrackRequest(mediaRef: 'missing'),
      );
      final unavailablePlan = planner.planFromVisionTrack(
        targetAspect: AdmittedAspects.nineBySixteen,
        vision: unavailable,
        smoothing: const ReframeSmoothing.none(),
      );
      expect(unavailablePlan.metadata.performsModelInference, isFalse);
      expect(unavailablePlan.metadata.runnerId, isEmpty);
      expect(unavailablePlan.metadata.driver, ReframeDriver.centeredFallback);
      expect(
        unavailablePlan.metadata.honesty,
        AutoReframeMetadata.defaultHonesty,
      );
      final window = planner.cropWindow(
        sourceAspect: AdmittedAspects.source16x9,
        targetAspect: AdmittedAspects.nineBySixteen,
      );
      expect(
        unavailablePlan.keys.single.rect.x,
        closeTo((1 - window.width) / 2, 1e-15),
      );

      final heuristic = inferenceTrack(performsModelInference: false);
      final heuristicPlan = planner.planFromVisionTrack(
        targetAspect: AdmittedAspects.oneByOne,
        vision: heuristic,
        smoothing: const ReframeSmoothing.none(),
      );
      expect(heuristicPlan.metadata.performsModelInference, isFalse);
      expect(heuristicPlan.metadata.runnerId, isEmpty);
      expect(heuristicPlan.metadata.driver, ReframeDriver.motionTrackPath);
      expectMonotonicFollow(heuristicPlan);

      final nameless = inferenceTrack(
        runnerId: '',
        modelId: '',
        performsModelInference: false,
      );
      expect(nameless.canClaimModelInference, isFalse);
    },
  );

  test('existing plan() API never claims inference even given a vision-derived path', () {
    const planner = AutoReframePlanner();
    final path = inferenceTrack().toMotionTrackPath();
    final plan = planner.plan(
      targetAspect: AdmittedAspects.fourByFive,
      path: path,
      times: const [0, 0.4, 0.8, 1.2],
      smoothing: const ReframeSmoothing.none(),
    );
    expect(plan.metadata.performsModelInference, isFalse);
    expect(plan.metadata.runnerId, isEmpty);
    expect(plan.metadata.honesty, AutoReframeMetadata.defaultHonesty);
    expect(plan.metadata.driver, ReframeDriver.motionTrackPath);
    expectMonotonicFollow(plan);
  });

  test(
    'metadata still refuses a bare inference claim and accepts a named runner',
    () {
      final source = AdmittedAspects.source16x9;
      expect(
        () => AutoReframeMetadata(
          sourceAspect: source,
          targetAspect: AdmittedAspects.oneByOne,
          suggestedExportResolution: ExportResolutionSuggestion.forAspect(
            AdmittedAspects.oneByOne,
          ),
          smoothing: const ReframeSmoothing.none(),
          driver: ReframeDriver.centeredFallback,
          honesty: AutoReframeMetadata.defaultHonesty,
          safeZonePlatforms: const [],
          performsModelInference: true,
        ),
        throwsArgumentError,
      );
      final ok = AutoReframeMetadata(
        sourceAspect: source,
        targetAspect: AdmittedAspects.oneByOne,
        suggestedExportResolution: ExportResolutionSuggestion.forAspect(
          AdmittedAspects.oneByOne,
        ),
        smoothing: const ReframeSmoothing.none(),
        driver: ReframeDriver.motionTrackPath,
        honesty: AutoReframeMetadata.localVisionHonesty,
        safeZonePlatforms: const [],
        performsModelInference: true,
        runnerId: 'studio.local_vision.track_subject.v1',
        modelId: 'opencv/hog_default_people_detector',
      );
      expect(ok.performsModelInference, isTrue);
      expect(ok.toJson()['runnerId'], isNotEmpty);
    },
  );
}
