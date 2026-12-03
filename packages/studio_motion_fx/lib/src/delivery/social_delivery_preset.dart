import '../auto_reframe.dart';
import '../json_values.dart';
import '../platform_safe_zone.dart';

/// Built-in multi-platform social delivery presets.
///
/// Identifiers are stable for JSON and planning. Specs are conservative
/// generic delivery estimates, not official platform API certification.
enum SocialDeliveryPresetId {
  youtube16x9,
  youtubeShorts9x16,
  tiktok9x16,
  instagramReels9x16,
  instagramFeed4x5,
  instagramFeed1x1,
  bilibili16x9At60fps,
}

/// Conservative anti-occlusion reserve for a delivery target frame.
///
/// Vertical 9:16 presets reuse [PlatformSafeZoneSpec] insets. Landscape
/// 16:9 and feed 4:5 / 1:1 reserves live here so 6.03 safe-zone contracts
/// stay backward compatible (that enum is 9:16-only).
final class DeliverySafeZone {
  DeliverySafeZone({
    required this.displayName,
    required this.targetAspect,
    required this.insets,
    required this.occlusionNotes,
    this.platformSafeZoneId,
    this.disclaimer = defaultDisclaimer,
  }) {
    if (platformSafeZoneId != null) {
      final builtin = PlatformSafeZoneSpec.of(platformSafeZoneId!);
      if (builtin.targetAspectWidth != targetAspect.width ||
          builtin.targetAspectHeight != targetAspect.height) {
        throw ArgumentError(
          'platformSafeZoneId aspect does not match targetAspect',
        );
      }
    }
  }

  final String displayName;
  final AspectRatio targetAspect;
  final SafeZoneInsets insets;
  final String occlusionNotes;
  final PlatformSafeZoneId? platformSafeZoneId;
  final String disclaimer;

  NormalizedRect get safeRect => insets.safeRect;

  /// Linked 6.03 spec when this zone reuses a built-in vertical platform.
  PlatformSafeZoneSpec? get platformSpec => platformSafeZoneId == null
      ? null
      : PlatformSafeZoneSpec.of(platformSafeZoneId!);

  static const defaultDisclaimer =
      'Conservative geometric reserve informed by publicly described UI chrome. '
      'Not official platform safe-area certification. No third-party brand '
      'icons, fonts or artwork are embedded or fetched.';

  /// YouTube 16:9 landscape player chrome (title, controls, end cards).
  static final youtubeLandscape = DeliverySafeZone(
    displayName: 'YouTube 16:9 landscape',
    targetAspect: AdmittedAspects.source16x9,
    insets: SafeZoneInsets(top: 0.08, bottom: 0.12, left: 0.04, right: 0.08),
    occlusionNotes:
        'Top reserve covers title and channel chrome; bottom covers playback '
        'controls and end-screen suggestions; right covers cards and teaser UI.',
  );

  /// Bilibili 16:9 landscape player chrome.
  static final bilibiliLandscape = DeliverySafeZone(
    displayName: 'Bilibili 16:9 landscape',
    targetAspect: AdmittedAspects.source16x9,
    insets: SafeZoneInsets(top: 0.10, bottom: 0.14, left: 0.04, right: 0.06),
    occlusionNotes:
        'Top reserve covers title and membership chrome; bottom covers playback '
        'controls and recommendations. Danmaku is not reserved as a full-frame '
        'overlay in this conservative estimate.',
  );

  /// Instagram feed 4:5 still / video chrome.
  static final instagramFeed4x5 = DeliverySafeZone(
    displayName: 'Instagram Feed 4:5',
    targetAspect: AdmittedAspects.fourByFive,
    insets: SafeZoneInsets(top: 0.10, bottom: 0.16, left: 0.04, right: 0.04),
    occlusionNotes:
        'Top reserve covers identity chrome; bottom covers caption, likes and '
        'actions. Conservative feed estimate, not Reels chrome.',
  );

  /// Instagram feed 1:1 still / video chrome.
  static final instagramFeed1x1 = DeliverySafeZone(
    displayName: 'Instagram Feed 1:1',
    targetAspect: AdmittedAspects.oneByOne,
    insets: SafeZoneInsets(top: 0.10, bottom: 0.16, left: 0.04, right: 0.04),
    occlusionNotes:
        'Top reserve covers identity chrome; bottom covers caption, likes and '
        'actions. Conservative square-feed estimate.',
  );

  static DeliverySafeZone fromPlatformSpec(PlatformSafeZoneSpec spec) =>
      DeliverySafeZone(
        displayName: spec.displayName,
        targetAspect: AspectRatio(
          spec.targetAspectWidth,
          spec.targetAspectHeight,
        ),
        insets: spec.insets,
        occlusionNotes: spec.occlusionNotes,
        platformSafeZoneId: spec.id,
        disclaimer: spec.disclaimer,
      );

  Map<String, dynamic> toJson() => {
    'version': 1,
    'displayName': displayName,
    'targetAspect': targetAspect.toJson(),
    'insets': insets.toJson(),
    'safeRect': safeRect.toJson(),
    'occlusionNotes': occlusionNotes,
    'disclaimer': disclaimer,
    if (platformSafeZoneId != null)
      'platformSafeZoneId': platformSafeZoneId!.name,
  };

  factory DeliverySafeZone.fromJson(Map<String, dynamic> j) {
    version(j);
    final idRaw = j['platformSafeZoneId'] as String?;
    return DeliverySafeZone(
      displayName: j['displayName'] as String,
      targetAspect: AspectRatio.fromJson(j['targetAspect']),
      insets: SafeZoneInsets.fromJson(object(j['insets'])),
      occlusionNotes: j['occlusionNotes'] as String,
      platformSafeZoneId: idRaw == null
          ? null
          : PlatformSafeZoneId.values.byName(idRaw),
      disclaimer: j['disclaimer'] as String,
    );
  }
}

/// One built-in social delivery export profile.
///
/// Numbers are conservative generic estimates (loudness, duration caps,
/// accepted frame rates) and are not an official platform certification.
final class SocialDeliveryPreset {
  SocialDeliveryPreset._({
    required this.id,
    required this.platformName,
    required this.displayName,
    required this.targetAspect,
    required this.width,
    required this.height,
    required this.targetFps,
    required List<double> preferredFrameRates,
    required this.minFrameRate,
    required this.maxFrameRate,
    required this.targetLoudnessLufs,
    required this.loudnessToleranceLu,
    required this.loudnessBlockingDeviationLu,
    required this.truePeakLimitDb,
    required this.truePeakBlockingDb,
    required this.maxDurationMs,
    required this.safeZone,
    required this.durationNotes,
    this.classicDurationLimitMs,
  }) : preferredFrameRates = List.unmodifiable(preferredFrameRates) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Export resolution must be positive');
    }
    finite(targetFps, 'targetFps');
    finite(minFrameRate, 'minFrameRate');
    finite(maxFrameRate, 'maxFrameRate');
    finite(targetLoudnessLufs, 'targetLoudnessLufs');
    finite(loudnessToleranceLu, 'loudnessToleranceLu');
    finite(loudnessBlockingDeviationLu, 'loudnessBlockingDeviationLu');
    finite(truePeakLimitDb, 'truePeakLimitDb');
    finite(truePeakBlockingDb, 'truePeakBlockingDb');
    if (targetFps <= 0 || minFrameRate <= 0 || maxFrameRate <= 0) {
      throw ArgumentError('Frame rates must be positive');
    }
    if (minFrameRate > maxFrameRate) {
      throw ArgumentError('minFrameRate must be <= maxFrameRate');
    }
    if (targetFps + 1e-9 < minFrameRate || targetFps - 1e-9 > maxFrameRate) {
      throw ArgumentError('targetFps must lie within the accepted range');
    }
    if (loudnessToleranceLu < 0 || loudnessBlockingDeviationLu < 0) {
      throw ArgumentError('Loudness tolerances must be >= 0');
    }
    if (loudnessBlockingDeviationLu < loudnessToleranceLu) {
      throw ArgumentError(
        'loudnessBlockingDeviationLu must be >= loudnessToleranceLu',
      );
    }
    if (truePeakBlockingDb < truePeakLimitDb) {
      throw ArgumentError('truePeakBlockingDb must be >= truePeakLimitDb');
    }
    if (maxDurationMs <= 0) {
      throw ArgumentError('maxDurationMs must be positive');
    }
    if (classicDurationLimitMs != null && classicDurationLimitMs! <= 0) {
      throw ArgumentError('classicDurationLimitMs must be positive');
    }
    if (targetAspect.width * height != targetAspect.height * width) {
      throw ArgumentError('Resolution does not match targetAspect');
    }
  }

  final SocialDeliveryPresetId id;
  final String platformName;
  final String displayName;
  final AspectRatio targetAspect;
  final int width, height;
  final double targetFps;
  final List<double> preferredFrameRates;
  final double minFrameRate, maxFrameRate;
  final double targetLoudnessLufs;
  final double loudnessToleranceLu;
  final double loudnessBlockingDeviationLu;
  final double truePeakLimitDb;
  final double truePeakBlockingDb;
  final int maxDurationMs;

  /// Older / classic documented cap when a platform later raised the limit.
  /// Instagram Reels: 90s classic, 180s current documented ceiling used as
  /// [maxDurationMs]. YouTube Shorts: 60s classic, 180s current.
  final int? classicDurationLimitMs;
  final DeliverySafeZone safeZone;
  final String durationNotes;
  String get disclaimer => defaultDisclaimer;

  NormalizedRect get safeZoneRect => safeZone.safeRect;

  static const defaultDisclaimer =
      'Conservative generic delivery estimates informed by publicly described '
      'platform guidance. Not official platform API certification. No '
      'third-party brand assets are embedded or fetched.';

  static const _streamingLoudness = -14.0;
  static const _loudnessTolerance = 1.0;
  static const _loudnessBlocking = 6.0;
  static const _truePeakLimit = -1.0;
  static const _truePeakBlocking = 0.0;

  /// YouTube 16:9 landscape, 1920×1080, 30/60 fps, −14 LUFS.
  static final youtube16x9 = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.youtube16x9,
    platformName: 'YouTube',
    displayName: 'YouTube 16:9',
    targetAspect: AdmittedAspects.source16x9,
    width: 1920,
    height: 1080,
    targetFps: 30,
    preferredFrameRates: const [30, 60],
    minFrameRate: 24,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 12 * 60 * 60 * 1000,
    safeZone: DeliverySafeZone.youtubeLandscape,
    durationNotes:
        'Conservative long-form ceiling of 12 hours. New accounts may face a '
        'shorter official cap; this is not a YouTube API limit.',
  );

  /// YouTube Shorts 9:16, 1080×1920, 30/60 fps, −14 LUFS, 180s current cap.
  static final youtubeShorts9x16 = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.youtubeShorts9x16,
    platformName: 'YouTube Shorts',
    displayName: 'YouTube Shorts 9:16',
    targetAspect: AdmittedAspects.nineBySixteen,
    width: 1080,
    height: 1920,
    targetFps: 30,
    preferredFrameRates: const [30, 60],
    minFrameRate: 24,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 180 * 1000,
    classicDurationLimitMs: 60 * 1000,
    safeZone: DeliverySafeZone.fromPlatformSpec(
      PlatformSafeZoneSpec.youtubeShorts,
    ),
    durationNotes:
        'Current documented Shorts ceiling used here is 180s. The classic '
        'Shorts cap of 60s is retained as classicDurationLimitMs for a '
        'preflight warning. Not official API certification.',
  );

  /// TikTok 9:16, 1080×1920, 30/60 fps, −14 LUFS, 600s cap.
  static final tiktok9x16 = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.tiktok9x16,
    platformName: 'TikTok',
    displayName: 'TikTok 9:16',
    targetAspect: AdmittedAspects.nineBySixteen,
    width: 1080,
    height: 1920,
    targetFps: 30,
    preferredFrameRates: const [30, 60],
    minFrameRate: 24,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 600 * 1000,
    safeZone: DeliverySafeZone.fromPlatformSpec(PlatformSafeZoneSpec.tiktok),
    durationNotes:
        'Conservative 10-minute (600s) upload ceiling used here. Some regions '
        'or account types may differ. Not official API certification.',
  );

  /// Instagram Reels 9:16, 1080×1920, 30 fps, −14 LUFS.
  ///
  /// [maxDurationMs] is the current 180s ceiling; [classicDurationLimitMs]
  /// records the earlier 90s Reels cap.
  static final instagramReels9x16 = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.instagramReels9x16,
    platformName: 'Instagram Reels',
    displayName: 'Instagram Reels 9:16',
    targetAspect: AdmittedAspects.nineBySixteen,
    width: 1080,
    height: 1920,
    targetFps: 30,
    preferredFrameRates: const [30],
    minFrameRate: 24,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 180 * 1000,
    classicDurationLimitMs: 90 * 1000,
    safeZone: DeliverySafeZone.fromPlatformSpec(
      PlatformSafeZoneSpec.instagramReels,
    ),
    durationNotes:
        'Current documented Reels ceiling used here is 180s. The classic '
        'Reels cap of 90s is retained as classicDurationLimitMs for a '
        'preflight warning. Not official API certification.',
  );

  /// Instagram Feed 4:5, 1080×1350, 30 fps, −14 LUFS, 60s cap.
  static final instagramFeed4x5 = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.instagramFeed4x5,
    platformName: 'Instagram Feed',
    displayName: 'Instagram Feed 4:5',
    targetAspect: AdmittedAspects.fourByFive,
    width: 1080,
    height: 1350,
    targetFps: 30,
    preferredFrameRates: const [30],
    minFrameRate: 24,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 60 * 1000,
    safeZone: DeliverySafeZone.instagramFeed4x5,
    durationNotes:
        'Conservative 60s in-feed video ceiling used here. Not official API '
        'certification.',
  );

  /// Instagram Feed 1:1, 1080×1080, 30 fps, −14 LUFS, 60s cap.
  static final instagramFeed1x1 = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.instagramFeed1x1,
    platformName: 'Instagram Feed',
    displayName: 'Instagram Feed 1:1',
    targetAspect: AdmittedAspects.oneByOne,
    width: 1080,
    height: 1080,
    targetFps: 30,
    preferredFrameRates: const [30],
    minFrameRate: 24,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 60 * 1000,
    safeZone: DeliverySafeZone.instagramFeed1x1,
    durationNotes:
        'Conservative 60s square in-feed video ceiling used here. Not official '
        'API certification.',
  );

  /// Bilibili 16:9, 1920×1080, 60 fps target, −14 LUFS.
  static final bilibili16x9At60fps = SocialDeliveryPreset._(
    id: SocialDeliveryPresetId.bilibili16x9At60fps,
    platformName: 'Bilibili',
    displayName: 'Bilibili 16:9 60fps',
    targetAspect: AdmittedAspects.source16x9,
    width: 1920,
    height: 1080,
    targetFps: 60,
    preferredFrameRates: const [60],
    minFrameRate: 30,
    maxFrameRate: 60,
    targetLoudnessLufs: _streamingLoudness,
    loudnessToleranceLu: _loudnessTolerance,
    loudnessBlockingDeviationLu: _loudnessBlocking,
    truePeakLimitDb: _truePeakLimit,
    truePeakBlockingDb: _truePeakBlocking,
    maxDurationMs: 4 * 60 * 60 * 1000,
    safeZone: DeliverySafeZone.bilibiliLandscape,
    durationNotes:
        'Conservative 4-hour upload ceiling used here for long-form 60fps '
        'delivery. Not official API certification.',
  );

  static final List<SocialDeliveryPreset> all = List.unmodifiable([
    youtube16x9,
    youtubeShorts9x16,
    tiktok9x16,
    instagramReels9x16,
    instagramFeed4x5,
    instagramFeed1x1,
    bilibili16x9At60fps,
  ]);

  static SocialDeliveryPreset of(SocialDeliveryPresetId id) => switch (id) {
    SocialDeliveryPresetId.youtube16x9 => youtube16x9,
    SocialDeliveryPresetId.youtubeShorts9x16 => youtubeShorts9x16,
    SocialDeliveryPresetId.tiktok9x16 => tiktok9x16,
    SocialDeliveryPresetId.instagramReels9x16 => instagramReels9x16,
    SocialDeliveryPresetId.instagramFeed4x5 => instagramFeed4x5,
    SocialDeliveryPresetId.instagramFeed1x1 => instagramFeed1x1,
    SocialDeliveryPresetId.bilibili16x9At60fps => bilibili16x9At60fps,
  };

  /// True when [fps] is within [epsilon] of any rate in [rates].
  static bool matchesFrameRate(
    double fps,
    Iterable<double> rates, {
    double epsilon = 0.05,
  }) {
    finite(fps, 'fps');
    finite(epsilon, 'epsilon');
    for (final rate in rates) {
      if ((fps - rate).abs() <= epsilon) return true;
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'id': id.name,
    'platformName': platformName,
    'displayName': displayName,
    'targetAspect': targetAspect.toJson(),
    'width': width,
    'height': height,
    'targetFps': targetFps,
    'preferredFrameRates': preferredFrameRates,
    'minFrameRate': minFrameRate,
    'maxFrameRate': maxFrameRate,
    'targetLoudnessLufs': targetLoudnessLufs,
    'loudnessToleranceLu': loudnessToleranceLu,
    'loudnessBlockingDeviationLu': loudnessBlockingDeviationLu,
    'truePeakLimitDb': truePeakLimitDb,
    'truePeakBlockingDb': truePeakBlockingDb,
    'maxDurationMs': maxDurationMs,
    if (classicDurationLimitMs != null)
      'classicDurationLimitMs': classicDurationLimitMs,
    'durationNotes': durationNotes,
    'safeZone': safeZone.toJson(),
    'disclaimer': disclaimer,
  };

  factory SocialDeliveryPreset.fromJson(Map<String, dynamic> j) {
    version(j);
    final preset = SocialDeliveryPreset.of(
      SocialDeliveryPresetId.values.byName(j['id'] as String),
    );
    if (number(j['width']).round() != preset.width ||
        number(j['height']).round() != preset.height ||
        number(j['maxDurationMs']).round() != preset.maxDurationMs) {
      throw const FormatException('Preset fields do not match builtin');
    }
    return preset;
  }
}
