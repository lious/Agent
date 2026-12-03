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

DeliveryMasterSpec compliantMaster({
  String projectId = 'master-compliant',
  int durationMs = 10000,
  int sourceWidth = 3840,
  int sourceHeight = 2160,
  double sourceFps = 30,
  double? measuredLoudnessLufs = -14,
  double? measuredTruePeakDb = -2,
  MotionTrackPath? motionTrackPath,
  VisionTrackResult? visionTrackResult,
  List<DeliveryOverlay> overlays = const [],
  List<String> offlineMediaRefs = const [],
  int? preferredCoverFrameTimestampMs,
  List<int> candidateCoverFrameTimestampsMs = const [],
  List<int> blackFrameTimestampsMs = const [],
}) => DeliveryMasterSpec(
  projectId: projectId,
  sourceAspect: AdmittedAspects.source16x9,
  sourceWidth: sourceWidth,
  sourceHeight: sourceHeight,
  sourceFps: sourceFps,
  durationMs: durationMs,
  measuredLoudnessLufs: measuredLoudnessLufs,
  measuredTruePeakDb: measuredTruePeakDb,
  motionTrackPath: motionTrackPath,
  visionTrackResult: visionTrackResult,
  overlays: overlays,
  offlineMediaRefs: offlineMediaRefs,
  preferredCoverFrameTimestampMs: preferredCoverFrameTimestampMs,
  candidateCoverFrameTimestampsMs: candidateCoverFrameTimestampsMs,
  blackFrameTimestampsMs: blackFrameTimestampsMs,
);

Map<String, dynamic> roundtrip(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void main() {
  const planner = BatchDeliveryMatrixPlanner();
  const checker = DeliveryPreflightChecker();

  group('SocialDeliveryPreset', () {
    test('exposes all seven builtin presets with documented attributes', () {
      expect(SocialDeliveryPreset.all, hasLength(7));
      expect(SocialDeliveryPreset.all.map((p) => p.id), [
        SocialDeliveryPresetId.youtube16x9,
        SocialDeliveryPresetId.youtubeShorts9x16,
        SocialDeliveryPresetId.tiktok9x16,
        SocialDeliveryPresetId.instagramReels9x16,
        SocialDeliveryPresetId.instagramFeed4x5,
        SocialDeliveryPresetId.instagramFeed1x1,
        SocialDeliveryPresetId.bilibili16x9At60fps,
      ]);

      final youtube = SocialDeliveryPreset.youtube16x9;
      expect(youtube.platformName, 'YouTube');
      expect(youtube.displayName, 'YouTube 16:9');
      expect(youtube.targetAspect, AdmittedAspects.source16x9);
      expect(youtube.width, 1920);
      expect(youtube.height, 1080);
      expect(youtube.targetFps, 30);
      expect(youtube.preferredFrameRates, [30, 60]);
      expect(youtube.minFrameRate, 24);
      expect(youtube.maxFrameRate, 60);
      expect(youtube.targetLoudnessLufs, -14);
      expect(youtube.loudnessToleranceLu, 1);
      expect(youtube.truePeakLimitDb, -1);
      expect(youtube.maxDurationMs, 12 * 60 * 60 * 1000);
      expect(youtube.safeZone.insets.top, 0.08);
      expect(youtube.safeZone.platformSafeZoneId, isNull);
      expect(youtube.disclaimer, contains('Not official'));

      final shorts = SocialDeliveryPreset.youtubeShorts9x16;
      expect(shorts.targetAspect, AdmittedAspects.nineBySixteen);
      expect(shorts.width, 1080);
      expect(shorts.height, 1920);
      expect(shorts.preferredFrameRates, [30, 60]);
      expect(shorts.maxDurationMs, 180 * 1000);
      expect(shorts.classicDurationLimitMs, 60 * 1000);
      expect(
        shorts.safeZone.platformSafeZoneId,
        PlatformSafeZoneId.youtubeShorts,
      );
      expect(
        shorts.safeZoneRect.toJson(),
        PlatformSafeZoneSpec.youtubeShorts.safeRect.toJson(),
      );
      expect(shorts.durationNotes, contains('180s'));
      expect(shorts.durationNotes, contains('60s'));

      final tiktok = SocialDeliveryPreset.tiktok9x16;
      expect(tiktok.targetAspect, AdmittedAspects.nineBySixteen);
      expect((tiktok.width, tiktok.height), (1080, 1920));
      expect(tiktok.maxDurationMs, 600 * 1000);
      expect(tiktok.safeZone.platformSafeZoneId, PlatformSafeZoneId.tiktok);
      expect(
        tiktok.safeZoneRect.toJson(),
        PlatformSafeZoneSpec.tiktok.safeRect.toJson(),
      );

      final reels = SocialDeliveryPreset.instagramReels9x16;
      expect(reels.targetFps, 30);
      expect((reels.width, reels.height), (1080, 1920));
      expect(reels.maxDurationMs, 180 * 1000);
      expect(reels.classicDurationLimitMs, 90 * 1000);
      expect(
        reels.safeZone.platformSafeZoneId,
        PlatformSafeZoneId.instagramReels,
      );
      expect(
        reels.safeZoneRect.toJson(),
        PlatformSafeZoneSpec.instagramReels.safeRect.toJson(),
      );
      expect(reels.durationNotes, contains('180s'));
      expect(reels.durationNotes, contains('90s'));

      final feed45 = SocialDeliveryPreset.instagramFeed4x5;
      expect(feed45.targetAspect, AdmittedAspects.fourByFive);
      expect((feed45.width, feed45.height), (1080, 1350));
      expect(feed45.targetFps, 30);
      expect(feed45.maxDurationMs, 60 * 1000);
      expect(feed45.safeZone.insets.top, 0.10);
      expect(feed45.safeZone.insets.bottom, 0.16);

      final feed11 = SocialDeliveryPreset.instagramFeed1x1;
      expect(feed11.targetAspect, AdmittedAspects.oneByOne);
      expect((feed11.width, feed11.height), (1080, 1080));
      expect(feed11.maxDurationMs, 60 * 1000);
      expect(feed11.safeZone.targetAspect, AdmittedAspects.oneByOne);

      final bili = SocialDeliveryPreset.bilibili16x9At60fps;
      expect(bili.platformName, 'Bilibili');
      expect(bili.displayName, 'Bilibili 16:9 60fps');
      expect(bili.targetAspect, AdmittedAspects.source16x9);
      expect((bili.width, bili.height), (1920, 1080));
      expect(bili.targetFps, 60);
      expect(bili.preferredFrameRates, [60]);
      expect(bili.minFrameRate, 30);
      expect(bili.maxFrameRate, 60);
      expect(bili.maxDurationMs, 4 * 60 * 60 * 1000);
      expect(bili.safeZone.insets.top, 0.10);

      for (final preset in SocialDeliveryPreset.all) {
        expect(preset.targetLoudnessLufs, -14);
        expect(preset.disclaimer, contains('Not official'));
        expect(preset.disclaimer, contains('No third-party brand'));
        expect(preset.safeZone.disclaimer, contains('Not official'));
        expect(preset.durationNotes, isNotEmpty);
        expect(SocialDeliveryPreset.of(preset.id), same(preset));
      }
    });

    test('every builtin preset and safe zone round-trips through JSON', () {
      for (final preset in SocialDeliveryPreset.all) {
        final copy = SocialDeliveryPreset.fromJson(roundtrip(preset.toJson()));
        expect(copy, same(preset));
        expect(copy.toJson(), preset.toJson());
        final zone = DeliverySafeZone.fromJson(
          roundtrip(preset.safeZone.toJson()),
        );
        expect(zone.toJson(), preset.safeZone.toJson());
        expect(zone.safeRect.toJson(), preset.safeZoneRect.toJson());
      }
    });
  });

  group('BatchDeliveryMatrixPlanner', () {
    test('rejects an empty preset list and deduplicates by id', () {
      final master = compliantMaster();
      expect(
        () => planner.plan(master: master, presets: const []),
        throwsArgumentError,
      );
      final matrix = planner.plan(
        master: master,
        presets: [
          SocialDeliveryPreset.youtube16x9,
          SocialDeliveryPreset.youtube16x9,
          SocialDeliveryPreset.tiktok9x16,
        ],
      );
      expect(matrix.variants, hasLength(2));
      expect(matrix.variants.map((v) => v.preset.id), [
        SocialDeliveryPresetId.youtube16x9,
        SocialDeliveryPresetId.tiktok9x16,
      ]);
    });

    test('derives 16:9 / 9:16 / 4:5 / 1:1 / Bilibili 60fps variants from one 16:9 master', () {
      final path = pathOf([(0.0, 0.20, 0.50), (10.0, 0.80, 0.50)]);
      final master = compliantMaster(
        projectId: 'master-reframe',
        durationMs: 10000,
        measuredLoudnessLufs: -20,
        measuredTruePeakDb: -2,
        motionTrackPath: path,
        preferredCoverFrameTimestampMs: 2500,
      );
      final presets = [
        SocialDeliveryPreset.youtube16x9,
        SocialDeliveryPreset.youtubeShorts9x16,
        SocialDeliveryPreset.instagramFeed4x5,
        SocialDeliveryPreset.instagramFeed1x1,
        SocialDeliveryPreset.bilibili16x9At60fps,
      ];
      final matrix = planner.plan(master: master, presets: presets);
      expect(matrix.variants, hasLength(5));
      expect(matrix.disclaimer, contains('Not official'));

      DeliveryMatrixVariant variant(SocialDeliveryPresetId id) =>
          matrix.variants.singleWhere((v) => v.preset.id == id);

      final landscape = variant(SocialDeliveryPresetId.youtube16x9);
      expect(landscape.reframePlan.keys, hasLength(2));
      for (final key in landscape.reframePlan.keys) {
        expect(key.rect.toJson(), [0, 0, 1, 1]);
      }
      expect(
        landscape.reframePlan.metadata.honesty,
        contains('no crop is applied'),
      );
      expect(landscape.reframePlan.metadata.performsModelInference, isFalse);
      expect(
        landscape.reframePlan.metadata.suggestedExportResolution.width,
        1920,
      );
      expect(
        landscape.reframePlan.metadata.suggestedExportResolution.height,
        1080,
      );
      expect(landscape.suggestedGainDb, closeTo(6, 1e-12));
      expect(landscape.loudnessGainAvailable, isTrue);
      expect(landscape.coverFrameTimestampMs, 2500);
      expect(
        landscape.safeZoneRect.toJson(),
        landscape.safeZone.safeRect.toJson(),
      );
      expect(landscape.targetLoudnessLufs, -14);

      final bili = variant(SocialDeliveryPresetId.bilibili16x9At60fps);
      expect(bili.preset.targetFps, 60);
      expect(bili.reframePlan.keys.first.rect.toJson(), [0, 0, 1, 1]);
      expect(bili.suggestedGainDb, closeTo(6, 1e-12));
      expect(bili.coverFrameTimestampMs, 2500);

      final shorts = variant(SocialDeliveryPresetId.youtubeShorts9x16);
      expect(
        shorts.reframePlan.metadata.targetAspect,
        AdmittedAspects.nineBySixteen,
      );
      expect(shorts.reframePlan.metadata.driver, ReframeDriver.motionTrackPath);
      expect(shorts.reframePlan.metadata.performsModelInference, isFalse);
      expect(
        shorts.safeZone.platformSafeZoneId,
        PlatformSafeZoneId.youtubeShorts,
      );
      final first = shorts.reframePlan.keys.first.rect;
      final last = shorts.reframePlan.keys.last.rect;
      expect(first.height, closeTo(1, 1e-12));
      expect(first.width, closeTo(81 / 256, 1e-12));
      expect(last.x, greaterThan(first.x));

      final feed45 = variant(SocialDeliveryPresetId.instagramFeed4x5);
      expect(
        feed45.reframePlan.metadata.targetAspect,
        AdmittedAspects.fourByFive,
      );
      expect(feed45.reframePlan.keys.first.rect.width, closeTo(9 / 20, 1e-12));
      expect(
        feed45.reframePlan.keys.last.rect.x,
        greaterThan(feed45.reframePlan.keys.first.rect.x),
      );

      final feed11 = variant(SocialDeliveryPresetId.instagramFeed1x1);
      expect(
        feed11.reframePlan.metadata.targetAspect,
        AdmittedAspects.oneByOne,
      );
      expect(feed11.reframePlan.keys.first.rect.width, closeTo(9 / 16, 1e-12));
      expect(
        feed11.reframePlan.keys.last.rect.x,
        greaterThan(feed11.reframePlan.keys.first.rect.x),
      );

      final copy = BatchDeliveryMatrix.fromJson(roundtrip(matrix.toJson()));
      expect(copy.toJson(), matrix.toJson());
      expect(copy.master.projectId, 'master-reframe');
      expect(copy.variants, hasLength(5));
      expect(
        copy.variants
            .singleWhere(
              (v) => v.preset.id == SocialDeliveryPresetId.youtubeShorts9x16,
            )
            .reframePlan
            .keys
            .last
            .rect
            .x,
        closeTo(last.x, 1e-12),
      );
    });

    test('wires VisionTrackResult through AutoReframePlanner', () {
      final vision = VisionTrackResult(
        available: true,
        status: VisionTrackStatus.available,
        runnerId: 'local-vision-test',
        modelId: 'test-detector',
        performsModelInference: true,
        frames: [
          VisionTrackFrame(
            timeMs: 0,
            box: VisionDetectionBox(0.10, 0.40, 0.20, 0.20),
            confidence: 0.9,
            source: VisionDetectionSources.yunet,
          ),
          VisionTrackFrame(
            timeMs: 8000,
            box: VisionDetectionBox(0.70, 0.40, 0.20, 0.20),
            confidence: 0.9,
            source: VisionDetectionSources.yunet,
          ),
        ],
      );
      final matrix = planner.plan(
        master: compliantMaster(durationMs: 8000, visionTrackResult: vision),
        presets: [SocialDeliveryPreset.tiktok9x16],
      );
      final plan = matrix.variants.single.reframePlan;
      expect(plan.metadata.performsModelInference, isTrue);
      expect(plan.metadata.runnerId, 'local-vision-test');
      expect(plan.metadata.modelId, 'test-detector');
      expect(plan.keys.last.rect.x, greaterThan(plan.keys.first.rect.x));
      final copy = BatchDeliveryMatrix.fromJson(roundtrip(matrix.toJson()));
      expect(copy.master.visionTrackResult!.runnerId, 'local-vision-test');
      expect(copy.master.visionTrackResult!.modelId, 'test-detector');
      expect(copy.master.visionTrackResult!.performsModelInference, isTrue);
      expect(
        copy.variants.single.reframePlan.metadata.performsModelInference,
        isTrue,
      );
      expect(
        copy.variants.single.reframePlan.keys.last.rect.x,
        closeTo(plan.keys.last.rect.x, 1e-12),
      );
      // A second encode is byte-stable even if runner boxes carry binary float tails.
      expect(
        BatchDeliveryMatrix.fromJson(roundtrip(copy.toJson())).toJson(),
        copy.toJson(),
      );
    });

    test('cover frame honors explicit time, avoids edges and black frames', () {
      expect(
        BatchDeliveryMatrixPlanner.resolveCoverFrameTimestampMs(
          compliantMaster(durationMs: 0),
        ),
        0,
      );
      expect(
        BatchDeliveryMatrixPlanner.resolveCoverFrameTimestampMs(
          compliantMaster(
            durationMs: 10000,
            preferredCoverFrameTimestampMs: 99999,
          ),
        ),
        10000,
      );
      expect(
        BatchDeliveryMatrixPlanner.resolveCoverFrameTimestampMs(
          compliantMaster(durationMs: 10000),
        ),
        1500,
      );
      expect(
        BatchDeliveryMatrixPlanner.resolveCoverFrameTimestampMs(
          compliantMaster(
            durationMs: 10000,
            candidateCoverFrameTimestampsMs: [50, 3200, 9900],
          ),
        ),
        3200,
      );
      expect(
        BatchDeliveryMatrixPlanner.resolveCoverFrameTimestampMs(
          compliantMaster(
            durationMs: 10000,
            candidateCoverFrameTimestampsMs: [50, 3200],
            blackFrameTimestampsMs: [3200],
          ),
        ),
        50,
      );
      expect(
        BatchDeliveryMatrixPlanner.resolveCoverFrameTimestampMs(
          compliantMaster(durationMs: 800),
        ),
        400,
      );
    });

    test('suggested gain is zero when loudness was not measured', () {
      final matrix = planner.plan(
        master: compliantMaster(measuredLoudnessLufs: null),
        presets: [SocialDeliveryPreset.youtube16x9],
      );
      expect(matrix.variants.single.suggestedGainDb, 0);
      expect(matrix.variants.single.loudnessGainAvailable, isFalse);
    });
  });

  group('DeliveryPreflightChecker', () {
    test('compliant master against every preset can export with no issues', () {
      final overlays = [
        DeliveryOverlay(
          id: 'caption-safe',
          kind: DeliveryOverlayKind.caption,
          rect: NormalizedRect(0.20, 0.40, 0.40, 0.08),
        ),
      ];
      final thirty = planner.plan(
        master: compliantMaster(overlays: overlays),
        presets: [
          for (final preset in SocialDeliveryPreset.all)
            if (preset.id != SocialDeliveryPresetId.bilibili16x9At60fps) preset,
        ],
      );
      final sixty = planner.plan(
        master: compliantMaster(sourceFps: 60, overlays: overlays),
        presets: [
          SocialDeliveryPreset.youtube16x9,
          SocialDeliveryPreset.bilibili16x9At60fps,
        ],
      );
      for (final report in [
        checker.checkMatrix(thirty),
        checker.checkMatrix(sixty),
      ]) {
        expect(report.canExport, isTrue);
        expect(report.blockingCount, 0);
        expect(report.warningCount, 0);
        expect(report.issues, isEmpty);
        final copy = DeliveryPreflightReport.fromJson(
          roundtrip(report.toJson()),
        );
        expect(copy.toJson(), report.toJson());
        expect(copy.canExport, isTrue);
      }
      expect(thirty.variants, hasLength(6));
      expect(sixty.variants.map((v) => v.preset.id), [
        SocialDeliveryPresetId.youtube16x9,
        SocialDeliveryPresetId.bilibili16x9At60fps,
      ]);
    });

    test('offline media is a blocking finding on every variant', () {
      final matrix = planner.plan(
        master: compliantMaster(
          offlineMediaRefs: ['clip/missing-a', 'clip/missing-b'],
        ),
        presets: [
          SocialDeliveryPreset.youtube16x9,
          SocialDeliveryPreset.tiktok9x16,
        ],
      );
      final report = checker.checkMatrix(matrix);
      expect(report.canExport, isFalse);
      expect(report.blockingCount, 2);
      expect(report.issues.every((i) => i.code == 'offline_media'), isTrue);
      expect(
        report.issues.every((i) => i.severity == PreflightSeverity.blocking),
        isTrue,
      );
      expect(
        report.issues.every(
          (i) => i.category == PreflightCategory.offlineMedia,
        ),
        isTrue,
      );
      for (final issue in report.issues) {
        expect(issue.messageZh, isNotEmpty);
        expect(issue.messageEn, isNotEmpty);
        expect(issue.fixSuggestionZh, isNotEmpty);
        expect(issue.fixSuggestionEn, isNotEmpty);
        expect(issue.details['count'], 2);
        expect(issue.details['offlineMediaRefs'], [
          'clip/missing-a',
          'clip/missing-b',
        ]);
      }
    });

    test('safe-zone caption and logo overflows distinguish severe vs edge', () {
      final matrix = planner.plan(
        master: compliantMaster(
          overlays: [
            DeliveryOverlay(
              id: 'logo-bottom-right',
              kind: DeliveryOverlayKind.logo,
              rect: NormalizedRect(0.80, 0.88, 0.18, 0.10),
            ),
            DeliveryOverlay(
              id: 'caption-edge',
              kind: DeliveryOverlayKind.caption,
              // TikTok safe bottom is 0.72; 0.005 overflow and ~4% area
              // outside stay in the edge-warning band.
              rect: NormalizedRect(0.20, 0.60, 0.30, 0.125),
            ),
          ],
        ),
        presets: [SocialDeliveryPreset.tiktok9x16],
      );
      final report = checker.checkMatrix(matrix);
      expect(report.canExport, isFalse);
      final byCode = {for (final i in report.issues) i.code: i};
      expect(byCode.keys, contains('safe_zone_occlusion_severe'));
      expect(byCode.keys, contains('safe_zone_occlusion_edge'));

      final severe = byCode['safe_zone_occlusion_severe']!;
      expect(severe.severity, PreflightSeverity.blocking);
      expect(severe.category, PreflightCategory.safeZone);
      expect(severe.details['overlayId'], 'logo-bottom-right');
      expect(severe.details['edges'], contains('bottom'));
      expect(severe.details['edges'], contains('right'));
      expect(severe.details['maxOverflow'], greaterThan(0.01));
      expect(severe.messageZh, contains('Logo 水印'));
      expect(severe.messageEn.toLowerCase(), contains('logo'));
      expect(severe.fixSuggestionZh, isNotEmpty);
      expect(severe.fixSuggestionEn, isNotEmpty);

      final edge = byCode['safe_zone_occlusion_edge']!;
      expect(edge.severity, PreflightSeverity.warning);
      expect(edge.details['overlayId'], 'caption-edge');
      expect(edge.details['edges'], contains('bottom'));
      expect(edge.details['maxOverflow'], lessThanOrEqualTo(0.01));
      expect(edge.messageZh, contains('字幕'));
      expect(edge.messageEn.toLowerCase(), contains('caption'));
    });

    test(
      'duration over the platform cap is blocking and reports overflow ms',
      () {
        final matrix = planner.plan(
          master: compliantMaster(durationMs: 70000),
          presets: [SocialDeliveryPreset.instagramFeed1x1],
        );
        final report = checker.checkMatrix(matrix);
        final issue = report.issues.singleWhere(
          (i) => i.code == 'duration_exceeds_limit',
        );
        expect(issue.severity, PreflightSeverity.blocking);
        expect(issue.category, PreflightCategory.duration);
        expect(issue.details['durationMs'], 70000);
        expect(issue.details['maxDurationMs'], 60000);
        expect(issue.details['overflowMs'], 10000);
        expect(issue.messageZh, contains('10000ms'));
        expect(issue.messageEn, contains('10000ms'));
        expect(report.canExport, isFalse);
      },
    );

    test('duration between classic and current Reels caps is a warning', () {
      final matrix = planner.plan(
        master: compliantMaster(durationMs: 120000),
        presets: [SocialDeliveryPreset.instagramReels9x16],
      );
      final report = checker.checkMatrix(matrix);
      expect(report.canExport, isTrue);
      final issue = report.issues.singleWhere(
        (i) => i.code == 'duration_exceeds_classic_limit',
      );
      expect(issue.severity, PreflightSeverity.warning);
      expect(issue.details['classicDurationLimitMs'], 90000);
      expect(issue.details['overflowMs'], 30000);
      expect(issue.messageZh, contains('90'));
      expect(issue.messageEn, contains('90'));
    });

    test('loudness tolerance, severe deviation and true-peak limits', () {
      final warningMatrix = planner.plan(
        master: compliantMaster(
          measuredLoudnessLufs: -16.5,
          measuredTruePeakDb: -0.4,
        ),
        presets: [SocialDeliveryPreset.youtube16x9],
      );
      final warningReport = checker.checkMatrix(warningMatrix);
      expect(warningReport.canExport, isTrue);
      expect(
        warningReport.issues.map((i) => i.code),
        unorderedEquals([
          'loudness_out_of_tolerance',
          'true_peak_exceeds_limit',
        ]),
      );
      final lufsWarn = warningReport.issues.singleWhere(
        (i) => i.code == 'loudness_out_of_tolerance',
      );
      expect(lufsWarn.severity, PreflightSeverity.warning);
      expect(lufsWarn.details['measuredLoudnessLufs'], -16.5);
      expect(lufsWarn.details['targetLoudnessLufs'], -14);
      expect(lufsWarn.details['suggestedGainDb'], closeTo(2.5, 1e-12));
      expect(lufsWarn.messageZh, contains('LUFS'));
      expect(lufsWarn.messageEn, contains('LUFS'));
      expect(lufsWarn.fixSuggestionZh, contains('2.50 dB'));
      expect(lufsWarn.fixSuggestionEn, contains('2.50 dB'));
      final peakWarn = warningReport.issues.singleWhere(
        (i) => i.code == 'true_peak_exceeds_limit',
      );
      expect(peakWarn.severity, PreflightSeverity.warning);
      expect(peakWarn.details['measuredTruePeakDb'], -0.4);

      final blockingMatrix = planner.plan(
        master: compliantMaster(
          measuredLoudnessLufs: -22,
          measuredTruePeakDb: 0.3,
        ),
        presets: [SocialDeliveryPreset.youtube16x9],
      );
      final blockingReport = checker.checkMatrix(blockingMatrix);
      expect(blockingReport.canExport, isFalse);
      expect(
        blockingReport.issues.map((i) => i.code),
        unorderedEquals(['loudness_severe_deviation', 'true_peak_clipping']),
      );
      final severe = blockingReport.issues.singleWhere(
        (i) => i.code == 'loudness_severe_deviation',
      );
      expect(severe.severity, PreflightSeverity.blocking);
      expect(severe.details['suggestedGainDb'], closeTo(8, 1e-12));
      expect(
        blockingReport.issues
            .singleWhere((i) => i.code == 'true_peak_clipping')
            .severity,
        PreflightSeverity.blocking,
      );
    });

    test(
      'frame-rate mismatch is a warning in-range and blocking out-of-range',
      () {
        final warnMatrix = planner.plan(
          master: compliantMaster(sourceFps: 24),
          presets: [SocialDeliveryPreset.bilibili16x9At60fps],
        );
        // 24 is below Bilibili's min of 30 — blocking.
        final warnAsBlock = checker.checkMatrix(warnMatrix);
        expect(warnAsBlock.canExport, isFalse);
        final outOfRange = warnAsBlock.issues.singleWhere(
          (i) => i.code == 'frame_rate_out_of_range',
        );
        expect(outOfRange.severity, PreflightSeverity.blocking);
        expect(outOfRange.category, PreflightCategory.frameRate);
        expect(outOfRange.details['sourceFps'], 24);
        expect(outOfRange.details['minFrameRate'], 30);
        expect(outOfRange.details['targetFps'], 60);
        expect(outOfRange.messageZh, contains('24'));
        expect(outOfRange.messageEn, contains('24'));
        expect(outOfRange.fixSuggestionZh, isNotEmpty);
        expect(outOfRange.fixSuggestionEn, isNotEmpty);

        final preferredWarning = checker.checkMatrix(
          planner.plan(
            master: compliantMaster(sourceFps: 30),
            presets: [SocialDeliveryPreset.bilibili16x9At60fps],
          ),
        );
        expect(preferredWarning.canExport, isTrue);
        final notPreferred = preferredWarning.issues.singleWhere(
          (i) => i.code == 'frame_rate_not_preferred',
        );
        expect(notPreferred.severity, PreflightSeverity.warning);
        expect(notPreferred.details['sourceFps'], 30);
        expect(notPreferred.details['targetFps'], 60);

        final tooHigh = checker.checkMatrix(
          planner.plan(
            master: compliantMaster(sourceFps: 120),
            presets: [SocialDeliveryPreset.youtube16x9],
          ),
        );
        expect(tooHigh.canExport, isFalse);
        expect(
          tooHigh.issues
              .singleWhere((i) => i.code == 'frame_rate_out_of_range')
              .details['sourceFps'],
          120,
        );
      },
    );

    test('resolution below the export target is a warning', () {
      final report = checker.checkMatrix(
        planner.plan(
          master: compliantMaster(sourceWidth: 1280, sourceHeight: 720),
          presets: [SocialDeliveryPreset.youtube16x9],
        ),
      );
      expect(report.canExport, isTrue);
      final issue = report.issues.singleWhere(
        (i) => i.code == 'resolution_upscale',
      );
      expect(issue.severity, PreflightSeverity.warning);
      expect(issue.category, PreflightCategory.resolution);
      expect(issue.details['sourceWidth'], 1280);
      expect(issue.details['sourceHeight'], 720);
      expect(issue.details['targetWidth'], 1920);
      expect(issue.details['targetHeight'], 1080);
      expect(issue.messageZh, contains('放大降质'));
      expect(issue.messageEn.toLowerCase(), contains('upscal'));
      expect(issue.fixSuggestionZh, isNotEmpty);
      expect(issue.fixSuggestionEn, isNotEmpty);
    });

    test('report JSON round-trips with grouped issues and bilingual text', () {
      final matrix = planner.plan(
        master: compliantMaster(
          durationMs: 70000,
          sourceWidth: 1280,
          sourceHeight: 720,
          sourceFps: 24,
          measuredLoudnessLufs: -16.5,
          measuredTruePeakDb: -0.4,
          offlineMediaRefs: ['clip/offline'],
          overlays: [
            DeliveryOverlay(
              id: 'logo-blocked',
              kind: DeliveryOverlayKind.logo,
              rect: NormalizedRect(0.02, 0.02, 0.2, 0.2),
            ),
          ],
        ),
        presets: [
          SocialDeliveryPreset.instagramFeed4x5,
          SocialDeliveryPreset.instagramReels9x16,
        ],
      );
      final report = checker.checkMatrix(matrix);
      expect(report.canExport, isFalse);
      expect(report.blockingCount, greaterThan(0));
      expect(report.warningCount, greaterThan(0));
      expect(report.issuesByPreset.keys, hasLength(2));
      for (final issue in report.issues) {
        expect(issue.messageZh, isNotEmpty);
        expect(issue.messageEn, isNotEmpty);
        expect(issue.fixSuggestionZh, isNotEmpty);
        expect(issue.fixSuggestionEn, isNotEmpty);
      }
      expect(
        report.issues.map((i) => i.category).toSet(),
        containsAll([
          PreflightCategory.offlineMedia,
          PreflightCategory.safeZone,
          PreflightCategory.duration,
          PreflightCategory.loudness,
          PreflightCategory.frameRate,
          PreflightCategory.resolution,
        ]),
      );
      final copy = DeliveryPreflightReport.fromJson(roundtrip(report.toJson()));
      expect(copy.toJson(), report.toJson());
      expect(copy.canExport, report.canExport);
      expect(copy.blockingCount, report.blockingCount);
      expect(copy.warningCount, report.warningCount);
    });
  });
}
