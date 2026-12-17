/// Export resolution / frame-rate / video-bitrate option tables (design 3.10).
/// Web-safe: this library does not import the dart IO library.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'export_preset.dart';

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

/// Export file audio sample rate (design 3.10 two layers).
/// Program sound stays evaluated at 48 kHz; 44.1 kHz is a post-compose
/// conversion of that PCM before/at file encode — not a second evaluation.
enum ExportAudioSampleRate {
  hz48000,
  hz44100;

  static const ExportAudioSampleRate defaultOption = hz48000;

  int get hz => switch (this) {
    ExportAudioSampleRate.hz48000 => 48000,
    ExportAudioSampleRate.hz44100 => 44100,
  };
}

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
  const ExportRational(this.n, this.d) : assert(n > 0), assert(d > 0);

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
/// [videoBitrateTier] selects an H.264 CRF quality tier for S1 encode
/// (plan 2026-12-17): null keeps encoder default (CRF 23, no `-crf` arg);
/// recommended=23, lower=28, higher=18; custom uses [customVideoCrf] (1–51).
/// The second-hand 6/16/25 Mbit/s figures are still not applied as `-b:v`.
/// [audioSampleRate] is the export file rate after the 48 kHz program sound
/// is evaluated. [audioBitrateBps] stays null: audio bitrate tiers are not
/// aligned yet (design 3.10).
final class ExportOutputSelection {
  factory ExportOutputSelection({
    ExportResolutionOption? resolution,
    bool portrait = false,
    int? customWidth,
    int? customHeight,
    ExportFrameRateOption frameRate = ExportFrameRateOption.followSequence,
    ExportVideoBitrateTier? videoBitrateTier,
    int? customVideoCrf,
    ExportAudioSampleRate audioSampleRate = ExportAudioSampleRate.hz48000,
    int? audioBitrateBps,
  }) {
    if (resolution != null &&
        resolution.id != ExportResolutionPresetId.custom &&
        (customWidth != null || customHeight != null)) {
      throw ArgumentError(
        'custom size is only for the custom resolution option',
      );
    }
    if (audioBitrateBps != null) {
      throw ArgumentError(
        'audio bitrate tiers are not aligned yet; do not set audioBitrateBps',
      );
    }
    return ExportOutputSelection.raw(
      resolution: resolution,
      portrait: portrait,
      customWidth: customWidth,
      customHeight: customHeight,
      frameRate: frameRate,
      videoBitrateTier: videoBitrateTier,
      customVideoCrf: customVideoCrf,
      audioSampleRate: audioSampleRate,
      audioBitrateBps: audioBitrateBps,
    );
  }

  const ExportOutputSelection.raw({
    this.resolution,
    this.portrait = false,
    this.customWidth,
    this.customHeight,
    this.frameRate = ExportFrameRateOption.followSequence,
    this.videoBitrateTier,
    this.customVideoCrf,
    this.audioSampleRate = ExportAudioSampleRate.hz48000,
    this.audioBitrateBps,
  });

  final ExportResolutionOption? resolution;
  final bool portrait;
  final int? customWidth;
  final int? customHeight;
  final ExportFrameRateOption frameRate;
  final ExportVideoBitrateTier? videoBitrateTier;

  /// Integer CRF for [ExportVideoBitrateTier.custom] only (legal range 1–51).
  /// libx264 `-profile:v main -crf 0` refuses lossless on this Linux host
  /// ("main profile doesn't support lossless"), so 0 is not admitted.
  final int? customVideoCrf;
  final ExportAudioSampleRate audioSampleRate;

  /// Always null until design aligns audio bitrate tiers; callers must not set.
  final int? audioBitrateBps;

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
      throw ArgumentError(
        'custom size is only for the custom resolution option',
      );
    }
    return portrait ? r.portrait : r.landscape;
  }

  /// Output frame rate. followSequence returns [sequenceFrameRate] unchanged.
  ExportRational resolveFrameRate(ExportRational sequenceFrameRate) {
    final fps = frameRate.fps;
    if (fps == null) return sequenceFrameRate;
    return ExportRational(fps, 1);
  }

  /// File audio sample rate in Hz. Program evaluation stays 48 kHz.
  int resolveAudioSampleRateHz() => audioSampleRate.hz;

  @override
  bool operator ==(Object other) =>
      other is ExportOutputSelection &&
      other.resolution?.id == resolution?.id &&
      other.portrait == portrait &&
      other.customWidth == customWidth &&
      other.customHeight == customHeight &&
      other.frameRate == frameRate &&
      other.videoBitrateTier == videoBitrateTier &&
      other.customVideoCrf == customVideoCrf &&
      other.audioSampleRate == audioSampleRate &&
      other.audioBitrateBps == audioBitrateBps;

  @override
  int get hashCode => Object.hash(
    resolution?.id,
    portrait,
    customWidth,
    customHeight,
    frameRate,
    videoBitrateTier,
    customVideoCrf,
    audioSampleRate,
    audioBitrateBps,
  );
}

/// Result of mapping [ExportOutputSelection.videoBitrateTier] to H.264 CRF.
final class H264CrfResolution {
  const H264CrfResolution({
    required this.explicitCrf,
    required this.h264CrfLabel,
    required this.videoBitrateTierApplied,
  });

  /// CRF to pass as `-crf` when non-null; null means omit `-crf` (libx264 default 23).
  final int? explicitCrf;

  /// Receipt label: `"default-23"` when no explicit CRF, else the integer string.
  final String h264CrfLabel;

  /// True when a non-null tier selected an explicit CRF.
  final bool videoBitrateTierApplied;
}

/// Legal custom CRF range after Linux measure of libx264 main+crf0 refusal.
const int kH264CustomCrfMin = 1;
const int kH264CustomCrfMax = 51;

/// Map video bitrate tier → H.264 CRF. Throws
/// [S1_VIDEO_BITRATE_CUSTOM_INVALID] for illegal custom values.
H264CrfResolution resolveH264CrfFromVideoBitrateTier(
  ExportOutputSelection selection,
) {
  final tier = selection.videoBitrateTier;
  final custom = selection.customVideoCrf;
  if (tier != ExportVideoBitrateTier.custom && custom != null) {
    throw const StudioException('S1_VIDEO_BITRATE_CUSTOM_INVALID');
  }
  if (tier == null) {
    return const H264CrfResolution(
      explicitCrf: null,
      h264CrfLabel: 'default-23',
      videoBitrateTierApplied: false,
    );
  }
  switch (tier) {
    case ExportVideoBitrateTier.recommended:
      return const H264CrfResolution(
        explicitCrf: 23,
        h264CrfLabel: '23',
        videoBitrateTierApplied: true,
      );
    case ExportVideoBitrateTier.lower:
      return const H264CrfResolution(
        explicitCrf: 28,
        h264CrfLabel: '28',
        videoBitrateTierApplied: true,
      );
    case ExportVideoBitrateTier.higher:
      return const H264CrfResolution(
        explicitCrf: 18,
        h264CrfLabel: '18',
        videoBitrateTierApplied: true,
      );
    case ExportVideoBitrateTier.custom:
      if (custom == null ||
          custom < kH264CustomCrfMin ||
          custom > kH264CustomCrfMax) {
        throw const StudioException('S1_VIDEO_BITRATE_CUSTOM_INVALID');
      }
      return H264CrfResolution(
        explicitCrf: custom,
        h264CrfLabel: '$custom',
        videoBitrateTierApplied: true,
      );
  }
}

/// ProRes / WebM refuse any non-null video bitrate tier.
void requireH264VideoBitrateTierForPreset(
  ExportPreset preset,
  ExportOutputSelection selection,
) {
  if (selection.videoBitrateTier == null) return;
  if (preset.id == ExportPresetId.h264) return;
  throw const StudioException('S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED');
}

/// Map product-shell export control choices to [ExportOutputSelection].
/// Keys match the studio_editor_ui export dropdown values.
ExportOutputSelection buildExportOutputSelectionFromUi({
  required String resolutionKey,
  bool portrait = false,
  int? customWidth,
  int? customHeight,
  required String frameRateKey,
  required String audioSampleRateKey,
  String? videoBitrateTierKey,
  int? customVideoCrf,
}) {
  ExportResolutionOption? resolution;
  int? cw = customWidth;
  int? ch = customHeight;
  switch (resolutionKey) {
    case 'followCanvas':
      resolution = null;
      cw = null;
      ch = null;
    case '720':
      resolution = ExportResolutionOption.p720;
      cw = null;
      ch = null;
    case '1080':
      resolution = ExportResolutionOption.p1080;
      cw = null;
      ch = null;
    case '2k':
      resolution = ExportResolutionOption.p2k;
      cw = null;
      ch = null;
    case '4k':
      resolution = ExportResolutionOption.p4k;
      cw = null;
      ch = null;
    case 'custom':
      resolution = ExportResolutionOption.custom;
    default:
      throw ArgumentError('unknown export resolution key: $resolutionKey');
  }
  final frameRate = switch (frameRateKey) {
    'followSequence' => ExportFrameRateOption.followSequence,
    '24' => ExportFrameRateOption.fps24,
    '25' => ExportFrameRateOption.fps25,
    '30' => ExportFrameRateOption.fps30,
    '50' => ExportFrameRateOption.fps50,
    '60' => ExportFrameRateOption.fps60,
    _ => throw ArgumentError('unknown export frame-rate key: $frameRateKey'),
  };
  final audioSampleRate = switch (audioSampleRateKey) {
    '48000' => ExportAudioSampleRate.hz48000,
    '44100' => ExportAudioSampleRate.hz44100,
    _ => throw ArgumentError(
      'unknown export audio sample-rate key: $audioSampleRateKey',
    ),
  };
  final tier = switch (videoBitrateTierKey) {
    null || '' => null,
    'lower' => ExportVideoBitrateTier.lower,
    'recommended' => ExportVideoBitrateTier.recommended,
    'higher' => ExportVideoBitrateTier.higher,
    'custom' => ExportVideoBitrateTier.custom,
    _ => throw ArgumentError(
      'unknown video bitrate tier key: $videoBitrateTierKey',
    ),
  };
  return ExportOutputSelection(
    resolution: resolution,
    portrait: portrait,
    customWidth: cw,
    customHeight: ch,
    frameRate: frameRate,
    videoBitrateTier: tier,
    customVideoCrf: customVideoCrf,
    audioSampleRate: audioSampleRate,
  );
}
