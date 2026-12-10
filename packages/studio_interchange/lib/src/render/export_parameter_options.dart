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

/// Positive rational frame rate for export parameters. Keeps non-integer
/// sequence rates such as 30000/1001; not restricted to integers.
final class ExportRational {
  const ExportRational(this.n, this.d)
      : assert(n > 0),
        assert(d > 0);

  final int n;
  final int d;

  @override
  bool operator ==(Object other) =>
      other is ExportRational && other.n * d == n * other.d;

  @override
  int get hashCode {
    final g = n.gcd(d);
    return Object.hash(n ~/ g, d ~/ g);
  }

  @override
  String toString() => '$n/$d';
}

/// Resolution / frame-rate / video-bitrate choices carried by one export.
///
/// [resolution] null means no output-size choice: the export keeps the
/// program canvas size. [customWidth]/[customHeight] are only for custom.
/// [videoBitrateTier] is a label only; it does not change [ExportPreset]
/// bitrates, and the second-hand 6/16/25 Mbit/s figures are not applied.
final class ExportOutputSelection {
  factory ExportOutputSelection({
    ExportResolutionOption? resolution,
    bool portrait = false,
    int? customWidth,
    int? customHeight,
    ExportFrameRateOption frameRate = ExportFrameRateOption.followSequence,
    ExportVideoBitrateTier? videoBitrateTier,
  }) {
    if (resolution != null &&
        resolution.id != ExportResolutionPresetId.custom &&
        (customWidth != null || customHeight != null)) {
      throw ArgumentError('custom size is only for the custom resolution option');
    }
    return ExportOutputSelection.raw(
      resolution: resolution,
      portrait: portrait,
      customWidth: customWidth,
      customHeight: customHeight,
      frameRate: frameRate,
      videoBitrateTier: videoBitrateTier,
    );
  }

  const ExportOutputSelection.raw({
    this.resolution,
    this.portrait = false,
    this.customWidth,
    this.customHeight,
    this.frameRate = ExportFrameRateOption.followSequence,
    this.videoBitrateTier,
  });

  final ExportResolutionOption? resolution;
  final bool portrait;
  final int? customWidth;
  final int? customHeight;
  final ExportFrameRateOption frameRate;
  final ExportVideoBitrateTier? videoBitrateTier;

  /// Output width×height, or null when no resolution was chosen.
  (int, int)? resolveOutputSize() {
    final r = resolution;
    if (r == null) return null;
    if (r.id == ExportResolutionPresetId.custom) {
      final w = customWidth, h = customHeight;
      if (w == null || h == null || w < 1 || h < 1) {
        throw ArgumentError('custom export resolution needs width and height');
      }
      return (w, h);
    }
    if (customWidth != null || customHeight != null) {
      throw ArgumentError('custom size is only for the custom resolution option');
    }
    return portrait ? r.portrait : r.landscape;
  }

  /// Output frame rate. followSequence returns [sequenceFrameRate] unchanged.
  ExportRational resolveFrameRate(ExportRational sequenceFrameRate) {
    final fps = frameRate.fps;
    if (fps == null) return sequenceFrameRate;
    return ExportRational(fps, 1);
  }

  @override
  bool operator ==(Object other) =>
      other is ExportOutputSelection &&
      other.resolution?.id == resolution?.id &&
      other.portrait == portrait &&
      other.customWidth == customWidth &&
      other.customHeight == customHeight &&
      other.frameRate == frameRate &&
      other.videoBitrateTier == videoBitrateTier;

  @override
  int get hashCode => Object.hash(
        resolution?.id,
        portrait,
        customWidth,
        customHeight,
        frameRate,
        videoBitrateTier,
      );
}
