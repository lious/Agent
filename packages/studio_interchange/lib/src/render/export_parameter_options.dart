/// Export resolution / frame-rate / video-bitrate option tables (design 3.10).
/// Web-safe: this library does not import the dart IO library.
library;

/// Named export resolution presets aligned with common Jianying sizes.
enum ExportResolutionPresetId { p720, p1080, p2k, p4k, custom }

/// One export resolution choice. Named presets store landscape width×height;
/// [portrait] swaps them. Custom carries no fixed size.
final class ExportResolutionOption {
  const ExportResolutionOption({
    required this.id,
    required this.width,
    required this.height,
  });

  final ExportResolutionPresetId id;
  final int width;
  final int height;

  (int, int) get landscape => (width, height);
  (int, int) get portrait => (height, width);

  static const p720 = ExportResolutionOption(
    id: ExportResolutionPresetId.p720,
    width: 1280,
    height: 720,
  );
  static const p1080 = ExportResolutionOption(
    id: ExportResolutionPresetId.p1080,
    width: 1920,
    height: 1080,
  );
  static const p2k = ExportResolutionOption(
    id: ExportResolutionPresetId.p2k,
    width: 2560,
    height: 1440,
  );
  static const p4k = ExportResolutionOption(
    id: ExportResolutionPresetId.p4k,
    width: 3840,
    height: 2160,
  );
  static const custom = ExportResolutionOption(
    id: ExportResolutionPresetId.custom,
    width: 0,
    height: 0,
  );

  static const List<ExportResolutionOption> named = [p720, p1080, p2k, p4k];
}

/// Export frame-rate choices. Default follows the sequence rate; engineering
/// [Rate] remains a rational and is not restricted to these integers.
enum ExportFrameRateOption {
  followSequence,
  fps24,
  fps25,
  fps30,
  fps50,
  fps60;

  static const ExportFrameRateOption defaultOption = followSequence;

  static const List<int> fixedFpsValues = [24, 25, 30, 50, 60];

  int? get fps => switch (this) {
        ExportFrameRateOption.followSequence => null,
        ExportFrameRateOption.fps24 => 24,
        ExportFrameRateOption.fps25 => 25,
        ExportFrameRateOption.fps30 => 30,
        ExportFrameRateOption.fps50 => 50,
        ExportFrameRateOption.fps60 => 60,
      };
}

/// Video bitrate tier labels aligned with Jianying lower/recommended/higher/custom.
enum ExportVideoBitrateTier { lower, recommended, higher, custom }

/// Textbook SDR Mbps figures transcribed second-hand; not product-measured.
abstract final class ExportVideoBitrateGuide {
  static const int sdrLowerApproxMbps = 6;
  static const int sdrRecommendedApproxMbps = 16;
  static const int sdrHigherApproxMbps = 25;

  static const String sourceNoteZh =
      '教材转述的 SDR 更低约 6、推荐约 16、更高约 25 Mbit/s，这是二手，不是实测。';
  static const String sourceNoteEn =
      'Textbook SDR approx 6 / 16 / 25 Mbit/s is a second-hand transcription, '
      'not a measured menu.';
}
