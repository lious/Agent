import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  group('ExportBudgetPreset builtins', () {
    test('exposes five platform caps with distinct budgets', () {
      expect(ExportBudgetPreset.builtInPresets, [
        ExportBudgetPreset.discord25Mb,
        ExportBudgetPreset.email50Mb,
        ExportBudgetPreset.tiktokVertical1080p,
        ExportBudgetPreset.youtube4kHdr,
        ExportBudgetPreset.archiveMasterProres,
      ]);
      expect(
        ExportBudgetPreset.byId('discord_25mb'),
        ExportBudgetPreset.discord25Mb,
      );
      expect(
        ExportBudgetPreset.byId('email_50mb'),
        ExportBudgetPreset.email50Mb,
      );
      expect(
        ExportBudgetPreset.byId('tiktok_vertical_1080p'),
        ExportBudgetPreset.tiktokVertical1080p,
      );
      expect(
        ExportBudgetPreset.byId('youtube_4k_hdr'),
        ExportBudgetPreset.youtube4kHdr,
      );
      expect(
        ExportBudgetPreset.byId('archive_master_prores'),
        ExportBudgetPreset.archiveMasterProres,
      );

      final discord = ExportBudgetPreset.discord25Mb;
      expect(discord.presetId, 'discord_25mb');
      expect(discord.displayName, 'Discord 25 MB');
      expect(discord.container, ExportContainerFormat.mp4);
      expect(discord.defaultCodec, ExportVideoCodec.h264);
      expect(discord.maxFileSizeMb, 25);
      expect(discord.audioBitrateKbps, 128);
      expect(discord.minAudioBitrateKbps, 96);
      expect(discord.minAcceptableBpp, 0.070);
      expect(discord.maxWidth, 1920);
      expect(discord.maxHeight, 1080);
      expect(discord.maxFps, 60);
      expect(discord.muxingOverheadRatio, 0.018);

      final email = ExportBudgetPreset.email50Mb;
      expect(email.maxFileSizeMb, 50);
      expect(email.defaultCodec, ExportVideoCodec.h264);
      expect(email.container, ExportContainerFormat.mp4);
      expect(email.audioBitrateKbps, 128);
      expect(email.maxWidth, 1920);
      expect(email.maxHeight, 1080);
      expect(email.maxFps, 30);
      expect(email.maxFps, lessThan(discord.maxFps));
      expect(email.maxFileSizeMb, greaterThan(discord.maxFileSizeMb));

      final tiktok = ExportBudgetPreset.tiktokVertical1080p;
      expect(tiktok.presetId, 'tiktok_vertical_1080p');
      expect(tiktok.container, ExportContainerFormat.mp4);
      expect(tiktok.maxWidth, 1080);
      expect(tiktok.maxHeight, 1920);
      expect(tiktok.maxFps, 60);
      expect(tiktok.maxFileSizeMb, 287);
      expect(tiktok.audioBitrateKbps, inInclusiveRange(128, 192));
      expect(tiktok.minAudioBitrateKbps, 128);
      expect(tiktok.compatibleCodecs, [
        ExportVideoCodec.h264,
        ExportVideoCodec.h265,
      ]);

      final youtube = ExportBudgetPreset.youtube4kHdr;
      expect(youtube.presetId, 'youtube_4k_hdr');
      expect(youtube.defaultCodec, ExportVideoCodec.h265);
      expect(youtube.maxWidth, 3840);
      expect(youtube.maxHeight, 2160);
      expect(youtube.maxFps, 60);
      expect(youtube.maxFileSizeMb, 2048);
      expect(youtube.audioBitrateKbps, inInclusiveRange(192, 320));
      expect(youtube.minAcceptableBpp, greaterThan(tiktok.minAcceptableBpp));
      expect(youtube.compatibleCodecs, contains(ExportVideoCodec.av1));
      expect(youtube.compatibleCodecs, contains(ExportVideoCodec.h265));

      final archive = ExportBudgetPreset.archiveMasterProres;
      expect(archive.presetId, 'archive_master_prores');
      expect(archive.container, ExportContainerFormat.mov);
      expect(archive.defaultCodec, ExportVideoCodec.prores);
      expect(archive.audioBitrateKbps, 1536);
      expect(archive.minAudioBitrateKbps, 1536);
      expect(archive.minAcceptableBpp, greaterThan(youtube.minAcceptableBpp));
      expect(archive.maxWidth, 3840);
      expect(archive.maxHeight, 2160);
      expect(archive.maxFps, 60);
      expect(archive.compatibleCodecs, [ExportVideoCodec.prores]);
    });

    test('byId rejects unknown or blank identifiers', () {
      expect(
        () => ExportBudgetPreset.byId('netflix_imf'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => ExportBudgetPreset.byId('  '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('custom presets enforce parameter guards', () {
      expect(
        () => _customPreset(presetId: '  '),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(maxFileSizeMb: 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(maxFileSizeMb: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(maxFileSizeMb: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(minAcceptableBpp: 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(muxingOverheadRatio: -0.01),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(muxingOverheadRatio: 1.0),
        throwsA(isA<ArgumentError>()),
      );
      expect(() => _customPreset(maxWidth: 1), throwsA(isA<ArgumentError>()));
      expect(() => _customPreset(maxFps: 0), throwsA(isA<ArgumentError>()));
      expect(
        () => _customPreset(minAudioBitrateKbps: 256),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customPreset(compatibleCodecs: const []),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('folds -0.0 and round-trips canonical JSON with sorted keys', () {
      final preset = _customPreset(muxingOverheadRatio: -0.0);
      expect(preset.muxingOverheadRatio, 0.0);
      expect(preset.muxingOverheadRatio.isNegative, isFalse);
      _expectCanonicalRoundTrip(
        preset.toCanonicalJsonString(),
        ExportBudgetPreset.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      expect(ExportBudgetPreset.fromJson(preset.toJson()), preset);
      _expectLexicographicKeys(jsonDecode(preset.toCanonicalJsonString()));

      for (final builtIn in ExportBudgetPreset.builtInPresets) {
        _expectCanonicalRoundTrip(
          builtIn.toCanonicalJsonString(),
          ExportBudgetPreset.fromJson,
          (value) => value.toCanonicalJsonString(),
        );
        expect(ExportBudgetPreset.fromJson(builtIn.toJson()), builtIn);
        _expectLexicographicKeys(jsonDecode(builtIn.toCanonicalJsonString()));
      }
    });
  });

  group('ExportBudgetRequest validation', () {
    test('accepts durationSeconds or durationMs and agrees when both set', () {
      final fromSeconds = ExportBudgetRequest(
        durationSeconds: 180,
        sourceWidth: 1920,
        sourceHeight: 1080,
        sourceFps: 30,
        sceneComplexity: ExportSceneComplexity.standardVlog,
        preset: ExportBudgetPreset.discord25Mb,
      );
      expect(fromSeconds.durationSeconds, 180);
      expect(fromSeconds.durationMs, 180000);

      final fromMs = ExportBudgetRequest(
        durationMs: 180000,
        sourceWidth: 1920,
        sourceHeight: 1080,
        sourceFps: 30,
        sceneComplexity: ExportSceneComplexity.standardVlog,
        preset: ExportBudgetPreset.discord25Mb,
      );
      expect(fromMs.durationSeconds, 180);
      expect(fromMs.durationMs, 180000);

      final both = ExportBudgetRequest(
        durationSeconds: 180,
        durationMs: 180000,
        sourceWidth: 1920,
        sourceHeight: 1080,
        sourceFps: 30,
        sceneComplexity: ExportSceneComplexity.standardVlog,
        preset: ExportBudgetPreset.discord25Mb,
      );
      expect(both.durationMs, 180000);

      expect(
        () => ExportBudgetRequest(
          sourceWidth: 1920,
          sourceHeight: 1080,
          sourceFps: 30,
          sceneComplexity: ExportSceneComplexity.standardVlog,
          preset: ExportBudgetPreset.discord25Mb,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => ExportBudgetRequest(
          durationSeconds: 180,
          durationMs: 1000,
          sourceWidth: 1920,
          sourceHeight: 1080,
          sourceFps: 30,
          sceneComplexity: ExportSceneComplexity.standardVlog,
          preset: ExportBudgetPreset.discord25Mb,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => ExportBudgetRequest(
          durationSeconds: double.nan,
          sourceWidth: 1920,
          sourceHeight: 1080,
          sourceFps: 30,
          sceneComplexity: ExportSceneComplexity.standardVlog,
          preset: ExportBudgetPreset.discord25Mb,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('folds -0.0 fps and orders candidate codecs canonically', () {
      final request = ExportBudgetRequest(
        durationSeconds: 10,
        sourceWidth: 1280,
        sourceHeight: 720,
        sourceFps: 24,
        sceneComplexity: ExportSceneComplexity.standardVlog,
        preset: ExportBudgetPreset.email50Mb,
        candidateCodecs: const [
          ExportVideoCodec.av1,
          ExportVideoCodec.h264,
          ExportVideoCodec.h265,
          ExportVideoCodec.h264,
        ],
      );
      expect(request.candidateCodecs, [
        ExportVideoCodec.h264,
        ExportVideoCodec.h265,
        ExportVideoCodec.av1,
      ]);
      expect(request.requiredEffectiveBpp, closeTo(0.080, 1e-12));
      _expectCanonicalRoundTrip(
        request.toCanonicalJsonString(),
        ExportBudgetRequest.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
    });
  });

  group('ExportBudgetPlanner tradeoffs', () {
    const planner = ExportBudgetPlanner();

    test('tight Discord 4K60 gaming downscales, drops fps, stays in budget, and recommends 2-pass', () {
      final request = _discordTightGaming();
      final plan = planner.plan(request: request, codec: ExportVideoCodec.h264);

      expect(plan.container, ExportContainerFormat.mp4);
      expect(plan.codec, ExportVideoCodec.h264);
      expect(plan.downscaledResolution, isTrue);
      expect(plan.reducedFrameRate, isTrue);
      expect(plan.outputFps, 30);
      expect(plan.outputWidth, lessThan(3840));
      expect(plan.outputHeight, lessThan(2160));
      expect(plan.outputWidth.isEven, isTrue);
      expect(plan.outputHeight.isEven, isTrue);
      expect(plan.outputWidth / plan.outputHeight, closeTo(16 / 9, 0.02));
      expect(plan.videoBitrateKbps, greaterThan(0));
      expect(plan.audioBitrateKbps, greaterThan(0));
      expect(plan.estimatedTotalSizeMb, lessThanOrEqualTo(25));
      expect(plan.recommendTwoPass, isTrue);
      expect(plan.twoPassReason, isNotEmpty);
      expect(plan.tradeoffReason, contains('Frame rate reduced'));
      expect(plan.tradeoffReason, contains('resolution reduced'));
      expect(
        plan.effectiveBpp,
        greaterThanOrEqualTo(plan.requiredEffectiveBpp),
      );
      expect(plan.meetsMinAcceptableBpp, isTrue);
      expect(plan.isFeasible, isTrue);
      expect(plan.qualityScore, inInclusiveRange(0, 100));
      expect(plan.estimatedVmafLow, lessThanOrEqualTo(plan.estimatedVmafHigh));
      expect(plan.estimatedVmafLow, inInclusiveRange(0, 100));
      expect(plan.estimatedVmafHigh, inInclusiveRange(0, 100));
    });

    test('talking-head scores and VMAF proxy exceed high-motion at the same budget', () {
      final talking = planner.plan(
        request: _discordTight(scene: ExportSceneComplexity.staticTalkingHead),
        codec: ExportVideoCodec.h264,
      );
      final gaming = planner.plan(
        request: _discordTight(scene: ExportSceneComplexity.highMotionGaming),
        codec: ExportVideoCodec.h264,
      );

      expect(talking.qualityScore, greaterThan(gaming.qualityScore));
      expect(talking.estimatedVmafLow, greaterThan(gaming.estimatedVmafLow));
      expect(talking.estimatedVmafHigh, greaterThan(gaming.estimatedVmafHigh));
      expect(
        talking.requiredEffectiveBpp,
        lessThan(gaming.requiredEffectiveBpp),
      );
    });

    test('AV1 and H.265 beat H.264 on tight-budget quality or resolution', () {
      final report = planner.compare(
        ExportBudgetRequest(
          durationSeconds: 180,
          sourceWidth: 3840,
          sourceHeight: 2160,
          sourceFps: 60,
          sceneComplexity: ExportSceneComplexity.highMotionGaming,
          preset: ExportBudgetPreset.discord25Mb,
          candidateCodecs: const [
            ExportVideoCodec.h264,
            ExportVideoCodec.h265,
            ExportVideoCodec.av1,
          ],
        ),
      );

      expect(report.plans.map((plan) => plan.codec), [
        ExportVideoCodec.h264,
        ExportVideoCodec.h265,
        ExportVideoCodec.av1,
      ]);
      final h264 = report.plans[0];
      final h265 = report.plans[1];
      final av1 = report.plans[2];

      expect(av1.qualityScore, greaterThan(h264.qualityScore));
      expect(h265.qualityScore, greaterThan(h264.qualityScore));
      expect(av1.estimatedVmafLow, greaterThanOrEqualTo(h264.estimatedVmafLow));
      expect(av1.estimatedVmafHigh, greaterThan(h264.estimatedVmafHigh));
      expect(
        av1.outputWidth * av1.outputHeight,
        greaterThanOrEqualTo(h264.outputWidth * h264.outputHeight),
      );
      expect(
        h265.outputWidth * h265.outputHeight,
        greaterThanOrEqualTo(h264.outputWidth * h264.outputHeight),
      );
      for (final plan in report.plans) {
        expect(plan.estimatedTotalSizeMb, lessThanOrEqualTo(25));
        expect(plan.videoBitrateKbps, greaterThanOrEqualTo(0));
      }
      expect(report.recommendedCodec, ExportVideoCodec.av1);
      expect(report.recommendedPlanIndex, 2);
      expect(report.recommendationReason, contains('AV1'));
    });

    test('TikTok vertical 1080x1920 keeps portrait aspect and even size', () {
      final plan = planner.plan(
        request: ExportBudgetRequest(
          durationSeconds: 45,
          sourceWidth: 1080,
          sourceHeight: 1920,
          sourceFps: 60,
          sceneComplexity: ExportSceneComplexity.standardVlog,
          preset: ExportBudgetPreset.tiktokVertical1080p,
        ),
        codec: ExportVideoCodec.h264,
      );

      expect(plan.outputWidth.isEven, isTrue);
      expect(plan.outputHeight.isEven, isTrue);
      expect(plan.outputWidth, lessThanOrEqualTo(1080));
      expect(plan.outputHeight, lessThanOrEqualTo(1920));
      expect(plan.outputHeight, greaterThan(plan.outputWidth));
      expect(plan.outputHeight / plan.outputWidth, closeTo(1920 / 1080, 0.03));
      expect(plan.container, ExportContainerFormat.mp4);
      expect(plan.estimatedTotalSizeMb, lessThanOrEqualTo(287));
    });

    test(
      'archive ProRes stays MOV, keeps mezzanine rate, and skips 2-pass',
      () {
        final plan = planner.plan(
          request: ExportBudgetRequest(
            durationSeconds: 20,
            sourceWidth: 3840,
            sourceHeight: 2160,
            sourceFps: 24,
            sceneComplexity: ExportSceneComplexity.standardVlog,
            preset: ExportBudgetPreset.archiveMasterProres,
          ),
          codec: ExportVideoCodec.prores,
        );

        expect(plan.container, ExportContainerFormat.mov);
        expect(plan.codec, ExportVideoCodec.prores);
        expect(plan.recommendTwoPass, isFalse);
        expect(plan.twoPassReason, contains('ProRes'));
        expect(plan.outputWidth, 3840);
        expect(plan.outputHeight, 2160);
        expect(plan.outputFps, 24);
        expect(plan.downscaledResolution, isFalse);
        expect(plan.reducedFrameRate, isFalse);
        expect(plan.audioBitrateKbps, 1536);
        expect(plan.estimatedTotalSizeMb, lessThanOrEqualTo(65536));
        expect(plan.isFeasible, isTrue);
        expect(plan.qualityScore, greaterThan(80));
      },
    );

    test('impossible 1 MB long-form budget warns and never goes negative', () {
      final plan = planner.plan(
        request: ExportBudgetRequest(
          durationSeconds: 3600,
          sourceWidth: 3840,
          sourceHeight: 2160,
          sourceFps: 60,
          sceneComplexity: ExportSceneComplexity.highMotionGaming,
          preset: ExportBudgetPreset.discord25Mb,
          targetFileSizeMb: 1,
        ),
        codec: ExportVideoCodec.h264,
      );

      expect(plan.videoBitrateKbps, greaterThanOrEqualTo(0));
      expect(plan.audioBitrateKbps, greaterThanOrEqualTo(0));
      expect(plan.audioBytes, greaterThanOrEqualTo(0));
      expect(plan.videoBytes, greaterThanOrEqualTo(0));
      expect(plan.muxingOverheadBytes, greaterThanOrEqualTo(0));
      expect(plan.estimatedTotalSizeMb, greaterThanOrEqualTo(0));
      expect(plan.isFeasible, isFalse);
      expect(plan.warnings, isNotEmpty);
      expect(
        plan.warnings.join(' '),
        anyOf(contains('cannot accommodate'), contains('exceeds')),
      );
    });

    test('generous YouTube 4K HDR uses saturation bitrate without 2-pass', () {
      final plan = planner.plan(
        request: ExportBudgetRequest(
          durationSeconds: 30,
          sourceWidth: 3840,
          sourceHeight: 2160,
          sourceFps: 60,
          sceneComplexity: ExportSceneComplexity.standardVlog,
          preset: ExportBudgetPreset.youtube4kHdr,
        ),
        codec: ExportVideoCodec.h265,
      );

      expect(plan.outputWidth, 3840);
      expect(plan.outputHeight, 2160);
      expect(plan.outputFps, 60);
      expect(plan.recommendTwoPass, isFalse);
      expect(plan.estimatedTotalSizeMb, lessThan(2048));
      expect(plan.isFeasible, isTrue);
      expect(plan.qualityScore, greaterThan(70));
    });
  });

  group('ExportQualityComparisonReport determinism', () {
    const planner = ExportBudgetPlanner();

    test('JSON key order is stable and Markdown is byte-identical', () {
      final report = planner.compare(_discordTightGaming());
      _expectCanonicalRoundTrip(
        report.toCanonicalJsonString(),
        ExportQualityComparisonReport.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      expect(ExportQualityComparisonReport.fromJson(report.toJson()), report);
      _expectLexicographicKeys(jsonDecode(report.toCanonicalJsonString()));

      final first = report.toMarkdown();
      final second = report.toMarkdown();
      expect(first, second);
      expect(first, report.toMarkdown());
      expect(first, contains('# Export Quality Comparison'));
      expect(first, contains('## Codec comparison'));
      expect(first, contains('| Codec | Container | Resolution |'));
      expect(first, contains('H.264'));
      expect(first, contains('H.265'));
      expect(first, contains('AV1'));
      expect(first, contains('VMAF proxy'));
      expect(
        first,
        contains('deterministic model estimate, not a measured VMAF run'),
      );
      expect(first.endsWith('\n'), isTrue);

      final again = planner.compare(_discordTightGaming());
      expect(again.toCanonicalJsonString(), report.toCanonicalJsonString());
      expect(again.toMarkdown(), first);
      expect(again.recommendedPlanIndex, report.recommendedPlanIndex);
    });

    test('rejects incomplete or non-finite JSON', () {
      expect(
        () => ExportBudgetPreset.fromJson({'presetId': 'only'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ExportQualityComparisonReport.fromJson({'plans': []}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ExportBudgetPreset.fromJson({
          ...ExportBudgetPreset.discord25Mb.toJson(),
          'maxFileSizeMb': double.nan,
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

ExportBudgetRequest _discordTightGaming() {
  return _discordTight(scene: ExportSceneComplexity.highMotionGaming);
}

ExportBudgetRequest _discordTight({required ExportSceneComplexity scene}) {
  return ExportBudgetRequest(
    durationSeconds: 180,
    sourceWidth: 3840,
    sourceHeight: 2160,
    sourceFps: 60,
    sceneComplexity: scene,
    preset: ExportBudgetPreset.discord25Mb,
    candidateCodecs: const [
      ExportVideoCodec.h264,
      ExportVideoCodec.h265,
      ExportVideoCodec.av1,
    ],
  );
}

ExportBudgetPreset _customPreset({
  String presetId = 'custom_cap',
  double maxFileSizeMb = 12,
  double minAcceptableBpp = 0.05,
  double muxingOverheadRatio = 0.02,
  int maxWidth = 1280,
  double maxFps = 30,
  int minAudioBitrateKbps = 64,
  List<ExportVideoCodec>? compatibleCodecs,
}) {
  return ExportBudgetPreset(
    presetId: presetId,
    displayName: 'Custom cap',
    container: ExportContainerFormat.mp4,
    defaultCodec: ExportVideoCodec.h264,
    maxFileSizeMb: maxFileSizeMb,
    audioBitrateKbps: 128,
    minAudioBitrateKbps: minAudioBitrateKbps,
    minAcceptableBpp: minAcceptableBpp,
    maxWidth: maxWidth,
    maxHeight: 720,
    maxFps: maxFps,
    muxingOverheadRatio: muxingOverheadRatio,
    compatibleCodecs: compatibleCodecs,
  );
}

void _expectCanonicalRoundTrip<T>(
  String encoded,
  T Function(Object? json) fromJson,
  String Function(T value) toString,
) {
  final once = fromJson(jsonDecode(encoded));
  expect(toString(once), encoded);
  final twice = fromJson(jsonDecode(toString(once)));
  expect(toString(twice), encoded);
}

void _expectLexicographicKeys(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList();
    final sorted = [...keys]..sort();
    expect(keys, sorted);
    for (final entry in value.values) {
      _expectLexicographicKeys(entry);
    }
  } else if (value is List) {
    for (final item in value) {
      _expectLexicographicKeys(item);
    }
  }
}
