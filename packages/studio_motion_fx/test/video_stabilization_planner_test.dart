import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void expectCode(StabilizationErrorCode code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<StabilizationException>().having((error) => error.code, 'code', code),
    ),
  );
}

void expectNear(double actual, double expected, {double eps = 1e-9}) {
  expect(
    (actual - expected).abs(),
    lessThan(eps),
    reason: 'expected $expected, got $actual',
  );
}

void expectCanonicalRoundTripProfile(StabilizationProfile profile) {
  final encoded = profile.toCanonicalJson();
  final restored = StabilizationProfile.fromJson(jsonDecode(encoded));
  expect(restored.toCanonicalJson(), encoded);
  expect(restored, profile);
}

void expectCanonicalRoundTripTransform(StabilizedFrameTransform frame) {
  final encoded = frame.toCanonicalJson();
  final restored = StabilizedFrameTransform.fromJson(jsonDecode(encoded));
  expect(restored.toCanonicalJson(), encoded);
  expect(restored, frame);
}

void expectCanonicalRoundTripReport(StabilizationPlanReport report) {
  final encoded = report.toCanonicalJson();
  final restored = StabilizationPlanReport.fromJson(jsonDecode(encoded));
  expect(restored.toCanonicalJson(), encoded);
  expect(restored, report);
}

const planner = StabilizationTrajectoryPlanner();

List<CameraMotionFrameSample> stillTrajectory({int frames = 48}) {
  return [
    for (var i = 0; i < frames; i++) CameraMotionFrameSample(frameIndex: i),
  ];
}

List<CameraMotionFrameSample> panWithJitter({
  int frames = 60,
  double panDx = 0.003,
  double jitterAmp = 0.012,
  double period = 5.0,
  double rotAmpDeg = 0.45,
  double phase = 0.4,
}) {
  return [
    for (var i = 0; i < frames; i++)
      CameraMotionFrameSample(
        frameIndex: i,
        dx: panDx + jitterAmp * math.sin(2 * math.pi * i / period),
        dy: jitterAmp * 0.55 * math.sin(2 * math.pi * i / period + 1.2),
        rotationDeg: rotAmpDeg * math.sin(2 * math.pi * i / period + phase),
      ),
  ];
}

List<CameraMotionFrameSample> spikeTrajectory({
  int frames = 48,
  int spikeAt = 24,
  double spikeDx = 0.22,
  double spikeRotDeg = 8.0,
}) {
  return [
    for (var i = 0; i < frames; i++)
      CameraMotionFrameSample(
        frameIndex: i,
        dx: i == spikeAt ? spikeDx : 0.0,
        dy: i == spikeAt ? 0.04 : 0.0,
        rotationDeg: i == spikeAt ? spikeRotDeg : 0.0,
      ),
  ];
}

void main() {
  group('StabilizationProfile built-in presets', () {
    test(
      'four unique ids, bilingual names, crop range, and fill strategies',
      () {
        final presets = StabilizationProfile.builtInPresets;
        expect(presets, hasLength(4));
        expect(presets.map((profile) => profile.id).toSet(), {
          'handheld_natural',
          'gimbal_smooth',
          'locked_tripod',
          'action_fast',
        });
        expect(presets.map((profile) => profile.kind).toSet(), {
          StabilizationPresetKind.handheldNatural,
          StabilizationPresetKind.gimbalSmooth,
          StabilizationPresetKind.lockedTripod,
          StabilizationPresetKind.actionFast,
        });

        final handheld = StabilizationProfile.handheldNatural();
        expect(handheld.nameEn, 'Handheld Natural');
        expect(handheld.nameZh, '手持自然防抖');
        expect(handheld.smoothingRadiusFrames, 8);
        expect(handheld.maxCropScale, 1.10);
        expect(handheld.rollingShutterCompensation, isTrue);
        expect(
          handheld.borderFillStrategy,
          StabilizationBorderFillStrategy.autoZoom,
        );
        expect(handheld.filterKind, StabilizationFilterKind.gaussian);
        expectNear(handheld.gaussianSigma, 4.0);

        final gimbal = StabilizationProfile.gimbalSmooth();
        expect(gimbal.nameEn, 'Gimbal Smooth');
        expect(gimbal.nameZh, '云台电影级顺滑');
        expect(gimbal.smoothingRadiusFrames, 16);
        expect(gimbal.maxCropScale, 1.18);
        expect(
          gimbal.borderFillStrategy,
          StabilizationBorderFillStrategy.autoZoom,
        );

        final tripod = StabilizationProfile.lockedTripod();
        expect(tripod.nameEn, 'Locked Tripod');
        expect(tripod.nameZh, '固定三脚架锁定');
        expect(tripod.smoothingRadiusFrames, 30);
        expect(tripod.maxCropScale, 1.25);
        expect(
          tripod.borderFillStrategy,
          StabilizationBorderFillStrategy.clampCrop,
        );

        final action = StabilizationProfile.actionFast();
        expect(action.nameEn, 'Action Fast');
        expect(action.nameZh, '运动快切防抖');
        expect(action.smoothingRadiusFrames, 4);
        expect(action.maxCropScale, 1.05);
        expect(
          action.borderFillStrategy,
          StabilizationBorderFillStrategy.reflectEdge,
        );

        for (final profile in presets) {
          expect(profile.maxCropScale, inInclusiveRange(1.05, 1.25));
          expect(profile.smoothingRadiusFrames, inInclusiveRange(1, 120));
          expect(profile.rollingShutterCompensation, isTrue);
          expect(profile.translationWeight, 1.0);
          expect(profile.rotationWeight, 1.0);
          expect(profile.scaleWeight, 1.0);
        }

        expect(
          StabilizationProfile.byId('gimbal_smooth'),
          StabilizationProfile.gimbalSmooth(),
        );
        expect(
          StabilizationProfile.forKind(StabilizationPresetKind.actionFast),
          StabilizationProfile.actionFast(),
        );
        expectCode(
          StabilizationErrorCode.unknownPreset,
          () => StabilizationProfile.byId('not_a_preset'),
        );
      },
    );

    test(
      'rejects illegal identifiers, radii, crop scales, and non-finite numbers',
      () {
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(id: '  '),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(nameEn: ''),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(nameZh: '   '),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(smoothingRadiusFrames: 0),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () =>
              StabilizationProfile.handheldNatural(smoothingRadiusFrames: 121),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(maxCropScale: 0.99),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(maxCropScale: 2.01),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(gaussianSigma: 0.0),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(translationWeight: -0.1),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.handheldNatural(
            rollingShutterReadoutRatio: double.nan,
          ),
        );
        expectCode(
          StabilizationErrorCode.invalidField,
          () => StabilizationProfile.gimbalSmooth(
            rotationWeight: double.infinity,
          ),
        );
        expectCode(
          StabilizationErrorCode.unknownKind,
          () => StabilizationPresetKind.parse('not-a-kind'),
        );
        expect(
          StabilizationProfile.actionFast()
              .copyWith(maxCropScale: 1.08)
              .maxCropScale,
          1.08,
        );
      },
    );

    test(
      'built-in profiles survive canonical JSON round-trip byte for byte',
      () {
        for (final profile in StabilizationProfile.builtInPresets) {
          expectCanonicalRoundTripProfile(profile);
          expect(profile.toCanonicalJson(), profile.toCanonicalJson());
        }
      },
    );
  });

  group('high-frequency jitter smoothing', () {
    test('gaussian and movingAverage both cut jitter RMS by more than 50%', () {
      final samples = panWithJitter();
      for (final filter in StabilizationFilterKind.values) {
        final report = planner.plan(
          samples: samples,
          profile: StabilizationProfile.handheldNatural(filterKind: filter),
        );
        expect(
          report.jitterRmsReductionPercent,
          greaterThan(50.0),
          reason:
              '${filter.wireKey} reduction '
              '${report.jitterRmsReductionPercent}',
        );
        expect(report.rawJitterRms, greaterThan(0.0));
        expect(report.stabilizedJitterRms, lessThan(report.rawJitterRms));
        expect(report.frames, hasLength(60));
      }
    });

    test('larger smoothing radius yields a stronger jitter reduction', () {
      final samples = panWithJitter();
      final action = planner.plan(
        samples: samples,
        profile: StabilizationProfile.actionFast(),
      );
      final handheld = planner.plan(
        samples: samples,
        profile: StabilizationProfile.handheldNatural(),
      );
      final gimbal = planner.plan(
        samples: samples,
        profile: StabilizationProfile.gimbalSmooth(),
      );
      expect(action.jitterRmsReductionPercent, greaterThan(50.0));
      expect(
        handheld.jitterRmsReductionPercent,
        greaterThan(action.jitterRmsReductionPercent),
      );
      expect(
        gimbal.jitterRmsReductionPercent,
        greaterThan(handheld.jitterRmsReductionPercent),
      );
    });
  });

  group('still zero-jitter trajectory', () {
    test(
      'emits zero compensation, unit zoom, zero reduction, and no alerts',
      () {
        final report = planner.plan(
          samples: stillTrajectory(),
          profile: StabilizationProfile.gimbalSmooth(),
        );
        expect(report.frameCount, 48);
        expect(report.jitterRmsReductionPercent, 0.0);
        expect(report.rawJitterRms, 0.0);
        expect(report.stabilizedJitterRms, 0.0);
        expect(report.requiredMinZoom, 1.0);
        expect(report.appliedGlobalZoom, 1.0);
        expect(report.hasBudgetOverflow, isFalse);
        expect(report.budgetAlertFrames, isEmpty);
        for (final frame in report.frames) {
          expect(frame.compensateDx, 0.0);
          expect(frame.compensateDy, 0.0);
          expect(frame.compensateRotationDeg, 0.0);
          expect(frame.requiredZoomForFrame, 1.0);
          expect(frame.appliedZoom, 1.0);
          expect(frame.clampRatio, 1.0);
          expect(frame.wasBudgetClamped, isFalse);
          expect(frame.rollingShutterSkew, 0.0);
          expect(frame.compensateScale, 1.0);
        }
        expect(
          StabilizationTrajectoryPlanner.requiredZoomForCompensation(
            compensateDx: 0.0,
            compensateDy: 0.0,
            compensateRotationDeg: 0.0,
            aspectRatio: 16 / 9,
          ),
          1.0,
        );
      },
    );
  });

  group('crop budget clamping', () {
    test(
      'large spike frames overflow a tight 1.05x budget and are clamped',
      () {
        final profile = StabilizationProfile.handheldNatural(
          maxCropScale: 1.05,
        );
        final report = planner.plan(
          samples: spikeTrajectory(),
          profile: profile,
        );
        expect(report.hasBudgetOverflow, isTrue);
        expect(report.budgetAlertFrames, isNotEmpty);
        expect(report.requiredMinZoom, greaterThan(1.05));
        expect(report.appliedGlobalZoom, lessThanOrEqualTo(1.05));

        final alertIndexes = report.budgetAlertFrames
            .map((alert) => alert.frameIndex)
            .toList();
        expect(alertIndexes, contains(24));
        expect(alertIndexes.first, lessThanOrEqualTo(alertIndexes.last));
        for (var i = 1; i < alertIndexes.length; i++) {
          expect(alertIndexes[i], greaterThan(alertIndexes[i - 1]));
        }
        for (final alert in report.budgetAlertFrames) {
          expect(alert.unclampedRequiredZoom, greaterThan(alert.maxCropScale));
          expect(alert.maxCropScale, 1.05);
          expect(alert.overflowRatio, greaterThan(1.0));
          expect(alert.reasonCode, cropBudgetExceededReasonCode);
          expect(alert.messageEn, isNotEmpty);
          expect(alert.messageZh, isNotEmpty);
          // Isolated spike at frame 24; distant frames must not alert.
          expect((alert.frameIndex - 24).abs(), lessThanOrEqualTo(16));
        }

        final farFromSpike = report.frames.where(
          (frame) => (frame.frameIndex - 24).abs() > 20,
        );
        expect(farFromSpike, isNotEmpty);
        for (final frame in farFromSpike) {
          expect(frame.wasBudgetClamped, isFalse);
          expect(frame.appliedZoom, lessThanOrEqualTo(1.05));
        }

        final clamped = report.frames.where((frame) => frame.wasBudgetClamped);
        expect(clamped, isNotEmpty);
        for (final frame in report.frames) {
          expect(frame.appliedZoom, lessThanOrEqualTo(1.05));
          expect(frame.requiredZoomForFrame, lessThanOrEqualTo(1.05 + 1e-12));
          if (frame.wasBudgetClamped) {
            expect(frame.clampRatio, lessThan(1.0));
            expect(frame.clampRatio, greaterThanOrEqualTo(0.0));
          } else {
            expect(frame.clampRatio, 1.0);
          }
        }
      },
    );
  });

  group('rolling shutter compensation', () {
    test('enabled motion frames emit non-zero skew; disabled is always 0', () {
      final samples = panWithJitter();
      final enabled = planner.plan(
        samples: samples,
        profile: StabilizationProfile.handheldNatural(),
      );
      final disabled = planner.plan(
        samples: samples,
        profile: StabilizationProfile.handheldNatural(
          rollingShutterCompensation: false,
        ),
      );

      var movingEnabled = 0;
      for (var i = 0; i < samples.length; i++) {
        final sample = samples[i];
        final moving =
            sample.dx != 0.0 || sample.dy != 0.0 || sample.rotationDeg != 0.0;
        expect(disabled.frames[i].rollingShutterSkew, 0.0);
        if (moving) {
          expect(enabled.frames[i].rollingShutterSkew, isNot(0.0));
          movingEnabled++;
        }
      }
      expect(movingEnabled, greaterThan(0));
    });
  });

  group('smoothness trade-off curve', () {
    test('sorted budgets relax clamps and never reduce jitter gains', () {
      final report = planner.plan(
        samples: spikeTrajectory(),
        profile: StabilizationProfile.handheldNatural(maxCropScale: 1.10),
      );
      final curve = report.tradeoffCurve;
      expect(curve, hasLength(7));
      expect(curve.map((point) => point.maxCropScale).toList(), [
        1.02,
        1.05,
        1.10,
        1.15,
        1.20,
        1.25,
        1.30,
      ]);
      for (var i = 1; i < curve.length; i++) {
        expect(
          curve[i].clampedFrameCount,
          lessThanOrEqualTo(curve[i - 1].clampedFrameCount),
        );
        expect(
          curve[i].jitterRmsReductionPercent,
          greaterThanOrEqualTo(curve[i - 1].jitterRmsReductionPercent),
        );
        expect(curve[i].maxCropScale, greaterThan(curve[i - 1].maxCropScale));
        expect(
          curve[i].effectiveRequiredZoom,
          inInclusiveRange(1.0, curve[i].maxCropScale),
        );
      }
      expect(curve.first.clampedFrameCount, greaterThan(0));
      expect(
        curve.last.clampedFrameCount,
        lessThan(curve.first.clampedFrameCount),
      );
    });
  });

  group('determinism and canonical JSON', () {
    test('identical inputs produce byte-identical canonical reports', () {
      final samples = panWithJitter();
      final profile = StabilizationProfile.gimbalSmooth();
      final first = planner.plan(samples: samples, profile: profile);
      final second = planner.plan(samples: samples, profile: profile);
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expectCanonicalRoundTripProfile(profile);
      expectCanonicalRoundTripTransform(first.frames[12]);
      expectCanonicalRoundTripReport(first);
      expectCanonicalRoundTripReport(
        planner.plan(
          samples: stillTrajectory(),
          profile: StabilizationProfile.actionFast(),
        ),
      );
    });

    test('rejects empty, non-monotonic, and non-finite trajectories', () {
      expectCode(
        StabilizationErrorCode.invalidTrajectory,
        () => planner.plan(
          samples: const [],
          profile: StabilizationProfile.actionFast(),
        ),
      );
      expectCode(
        StabilizationErrorCode.invalidTrajectory,
        () => planner.plan(
          samples: [
            CameraMotionFrameSample(frameIndex: 2),
            CameraMotionFrameSample(frameIndex: 2, dx: 0.01),
          ],
          profile: StabilizationProfile.actionFast(),
        ),
      );
      expectCode(
        StabilizationErrorCode.invalidField,
        () => CameraMotionFrameSample(frameIndex: 0, dx: double.nan),
      );
      expectCode(
        StabilizationErrorCode.invalidField,
        () => CameraMotionFrameSample(frameIndex: 0, scale: 0.0),
      );
      expectCode(
        StabilizationErrorCode.invalidField,
        () => CameraMotionFrameSample(frameIndex: -1),
      );
    });
  });
}
