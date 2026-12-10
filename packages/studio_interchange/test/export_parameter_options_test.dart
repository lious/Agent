import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

/// Design 3.10 / user t552u: resolution, frame-rate, and video-bitrate tiers.
/// Does not change existing ExportPreset audio bitrate numbers.
void main() {
  test('resolution presets match Jianying-common sizes; portrait swaps', () {
    expect(ExportResolutionOption.p720.landscape, (1280, 720));
    expect(ExportResolutionOption.p1080.landscape, (1920, 1080));
    expect(ExportResolutionOption.p2k.landscape, (2560, 1440));
    expect(ExportResolutionOption.p4k.landscape, (3840, 2160));
    expect(ExportResolutionOption.p720.portrait, (720, 1280));
    expect(ExportResolutionOption.p4k.portrait, (2160, 3840));
    expect(ExportResolutionOption.named.map((e) => e.id), [
      ExportResolutionPresetId.p720,
      ExportResolutionPresetId.p1080,
      ExportResolutionPresetId.p2k,
      ExportResolutionPresetId.p4k,
    ]);
    expect(ExportResolutionOption.custom.id, ExportResolutionPresetId.custom);
  });

  test(
    'frame-rate options are 24/25/30/50/60 plus follow-sequence default',
    () {
      expect(
        ExportFrameRateOption.defaultOption,
        ExportFrameRateOption.followSequence,
      );
      expect(ExportFrameRateOption.fixedFpsValues, [24, 25, 30, 50, 60]);
      expect(ExportFrameRateOption.fps30.fps, 30);
      expect(ExportFrameRateOption.followSequence.fps, isNull);
    },
  );

  test(
    'video bitrate tiers expose textbook SDR Mbps as secondary, not measured',
    () {
      expect(ExportVideoBitrateTier.values.map((e) => e.name).toList(), [
        'lower',
        'recommended',
        'higher',
        'custom',
      ]);
      expect(ExportVideoBitrateGuide.sdrLowerApproxMbps, 6);
      expect(ExportVideoBitrateGuide.sdrRecommendedApproxMbps, 16);
      expect(ExportVideoBitrateGuide.sdrHigherApproxMbps, 25);
      expect(ExportVideoBitrateGuide.sourceNoteZh, contains('二手'));
      expect(
        ExportVideoBitrateGuide.sourceNoteEn.toLowerCase(),
        contains('second'),
      );
    },
  );

  test('existing ExportPreset audio bitrates stay unchanged', () {
    expect(ExportPreset.h264.audioBitrateKbps, 320);
    expect(ExportPreset.webm.audioBitrateKbps, 160);
    expect(ExportPreset.audioOnly.audioBitrateKbps, 256);
    expect(ExportPreset.h264.videoBitrateKbps, 12000);
    expect(ExportPreset.webm.videoBitrateKbps, 8000);
  });
}
