import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

MotionTrackPath pathOf(List<(double, double, double)> samples) =>
    MotionTrackPath(
      samples: [
        for (final s in samples)
          MotionTrackSample(time: s.$1, position: MotionPoint(s.$2, s.$3)),
      ],
    );

void main() {
  const planner = AutoReframePlanner();
  final source = AdmittedAspects.source16x9;

  test(
    'crop windows for 9:16, 1:1 and 4:5 are exact full-height fractions',
    () {
      expect(
        planner
            .cropWindow(
              sourceAspect: source,
              targetAspect: AdmittedAspects.nineBySixteen,
            )
            .width,
        closeTo(81 / 256, 1e-15),
      );
      expect(
        planner
            .cropWindow(
              sourceAspect: source,
              targetAspect: AdmittedAspects.nineBySixteen,
            )
            .height,
        1,
      );
      expect(
        planner
            .cropWindow(
              sourceAspect: source,
              targetAspect: AdmittedAspects.oneByOne,
            )
            .width,
        closeTo(9 / 16, 1e-15),
      );
      expect(
        planner
            .cropWindow(
              sourceAspect: source,
              targetAspect: AdmittedAspects.fourByFive,
            )
            .width,
        closeTo(9 / 20, 1e-15),
      );
    },
  );

  test('centered subject goldens for 9:16, 1:1 and 4:5 stay in frame', () {
    final path = pathOf([(0, 0.5, 0.5)]);
    const times = [0.0];
    final expected = <AspectRatio, (double, double)>{
      AdmittedAspects.nineBySixteen: (175 / 512, 81 / 256),
      AdmittedAspects.oneByOne: ((1 - 9 / 16) / 2, 9 / 16),
      AdmittedAspects.fourByFive: ((1 - 9 / 20) / 2, 9 / 20),
    };
    for (final entry in expected.entries) {
      final plan = planner.plan(
        targetAspect: entry.key,
        path: path,
        times: times,
        smoothing: const ReframeSmoothing.none(),
      );
      final rect = plan.keys.single.rect;
      expect(
        rect.x,
        closeTo(entry.value.$1, 1e-15),
        reason: entry.key.toJson().toString(),
      );
      expect(rect.y, 0);
      expect(rect.width, closeTo(entry.value.$2, 1e-15));
      expect(rect.height, 1);
      expect(rect.right, lessThanOrEqualTo(1 + 1e-15));
      expect(plan.metadata.driver, ReframeDriver.motionTrackPath);
      expect(plan.metadata.performsModelInference, isFalse);
    }
  });

  test(
    'edge-subject goldens clamp 9:16, 1:1 and 4:5 crops to the source border',
    () {
      final left = pathOf([(0, 0.05, 0.5)]);
      final right = pathOf([(0, 0.95, 0.5)]);
      for (final target in AdmittedAspects.targets) {
        final window = planner.cropWindow(
          sourceAspect: source,
          targetAspect: target,
        );
        final leftPlan = planner.plan(
          targetAspect: target,
          path: left,
          times: const [0],
          smoothing: const ReframeSmoothing.none(),
        );
        final rightPlan = planner.plan(
          targetAspect: target,
          path: right,
          times: const [0],
          smoothing: const ReframeSmoothing.none(),
        );
        expect(
          leftPlan.keys.single.rect.x,
          0,
          reason: target.toJson().toString(),
        );
        expect(leftPlan.keys.single.rect.y, 0);
        expect(leftPlan.keys.single.rect.width, closeTo(window.width, 1e-15));
        expect(
          rightPlan.keys.single.rect.x,
          closeTo(1 - window.width, 1e-15),
          reason: target.toJson().toString(),
        );
        expect(rightPlan.keys.single.rect.right, closeTo(1, 1e-15));
      }
    },
  );

  test('no MotionTrackPath falls back to a centered crop for every admitted target', () {
    for (final target in AdmittedAspects.targets) {
      final plan = planner.plan(
        targetAspect: target,
        times: const [0, 1],
        smoothing: const ReframeSmoothing.none(),
      );
      final window = planner.cropWindow(
        sourceAspect: source,
        targetAspect: target,
      );
      expect(plan.metadata.driver, ReframeDriver.centeredFallback);
      expect(plan.metadata.honesty, AutoReframeMetadata.defaultHonesty);
      expect(plan.metadata.performsModelInference, isFalse);
      for (final key in plan.keys) {
        expect(key.rect.x, closeTo((1 - window.width) / 2, 1e-15));
        expect(key.rect.y, 0);
        expect(key.rect.width, closeTo(window.width, 1e-15));
      }
    }
  });

  test('exponential damping is a deterministic first-order follow of the crop origin', () {
    final path = pathOf([(0, 0.5, 0.5), (1, 0.05, 0.5)]);
    const damping = 0.5;
    final plan = planner.plan(
      targetAspect: AdmittedAspects.nineBySixteen,
      path: path,
      times: const [0, 1],
      smoothing: ReframeSmoothing.exponential(damping: damping),
    );
    const width = 81 / 256;
    const centerX = (1 - width) / 2;
    const edgeDesired = 0.05 - width / 2;
    final smoothed = damping * centerX + (1 - damping) * edgeDesired;
    expect(plan.keys[0].rect.x, closeTo(centerX, 1e-15));
    expect(plan.keys[1].rect.x, closeTo(smoothed, 1e-15));
    expect(plan.keys[1].rect.x, greaterThan(0));
    expect(plan.keys[1].rect.x, lessThan(centerX));
  });

  test('trailing-window average is deterministic and still clamped', () {
    final path = pathOf([(0, 0.5, 0.5), (1, 0.05, 0.5), (2, 0.05, 0.5)]);
    final plan = planner.plan(
      targetAspect: AdmittedAspects.nineBySixteen,
      path: path,
      times: const [0, 1, 2],
      smoothing: ReframeSmoothing.trailingWindow(windowSize: 2),
    );
    const width = 81 / 256;
    const centerX = (1 - width) / 2;
    const edgeDesired = 0.05 - width / 2;
    expect(plan.keys[0].rect.x, closeTo(centerX, 1e-15));
    final mid = ((centerX + edgeDesired) / 2).clamp(0.0, 1 - width);
    expect(plan.keys[1].rect.x, closeTo(mid, 1e-15));
    expect(plan.keys[2].rect.x, 0);
  });

  test('unusable samples hold the last usable subject instead of inventing AI detections', () {
    final path = MotionTrackPath(
      samples: [
        MotionTrackSample(time: 0, position: MotionPoint(0.8, 0.5)),
        MotionTrackSample(
          time: 1,
          position: MotionPoint(0.1, 0.5),
          occluded: true,
          confidence: 0.1,
        ),
      ],
    );
    final plan = planner.plan(
      targetAspect: AdmittedAspects.oneByOne,
      path: path,
      times: const [0, 1],
      smoothing: const ReframeSmoothing.none(),
    );
    expect(plan.keys[0].rect.x, closeTo(plan.keys[1].rect.x, 1e-15));
    expect(plan.metadata.usableSampleCount, 1);
    expect(plan.metadata.heldUnusableCount, 1);
    expect(plan.metadata.performsModelInference, isFalse);
  });

  test('plan metadata records export resolution, safe zones and honesty, and roundtrips', () {
    final plan = planner.plan(
      targetAspect: AdmittedAspects.nineBySixteen,
      path: pathOf([(0, 0.5, 0.5)]),
      times: const [0],
    );
    expect(plan.metadata.suggestedExportResolution.width, 1080);
    expect(plan.metadata.suggestedExportResolution.height, 1920);
    expect(plan.metadata.safeZonePlatforms, [
      'youtubeShorts',
      'tiktok',
      'instagramReels',
      'x',
    ]);
    expect(plan.metadata.honesty, contains('does not perform'));
    expect(plan.metadata.honesty, contains('AI subject detection'));
    final copy = AutoReframePlan.fromJson(
      jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), plan.toJson());
    expect(
      ExportResolutionSuggestion.forAspect(AdmittedAspects.oneByOne).toJson(),
      {
        'width': 1080,
        'height': 1080,
        'note': ExportResolutionSuggestion(width: 1, height: 1).note,
      },
    );
    expect(
      ExportResolutionSuggestion.forAspect(AdmittedAspects.fourByFive).height,
      1350,
    );
  });

  test(
    'metadata refuses to claim model inference and rejects invalid requests',
    () {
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
      expect(
        () => planner.plan(
          targetAspect: AdmittedAspects.oneByOne,
          times: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          targetAspect: AdmittedAspects.oneByOne,
          times: const [1, 0],
        ),
        throwsArgumentError,
      );
      expect(() => AspectRatio(16, 0), throwsArgumentError);
      expect(
        () => ReframeSmoothing.exponential(damping: 1),
        throwsArgumentError,
      );
      expect(
        () => ReframeSmoothing.trailingWindow(windowSize: 0),
        throwsArgumentError,
      );
    },
  );
}
