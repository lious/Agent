part of 'caption_burnin.dart';

/// Vertical placement of the caption block inside the safe rectangle.
enum CaptionVerticalAnchor {
  /// Center the block on the safe-rectangle midpoint (TikTok centre).
  center,

  /// Sit the block on the lower edge of the safe rectangle (Reels /
  /// YouTube open caption / audiogram lower third).
  bottom,
}

/// Built-in karaoke / open-caption style preset.
final class CaptionStylePreset {
  CaptionStylePreset._({
    required this.id,
    required this.displayName,
    required this.referenceFrame,
    required this.safeInsets,
    required this.insetSource,
    required this.verticalAnchor,
    required this.fontFamily,
    required this.fontSizePx,
    required this.bold,
    required this.outlinePx,
    required this.unreadColor,
    required this.highlightColor,
    required this.readColor,
    required this.outlineColor,
    required this.notes,
  });

  /// Stable wire id, e.g. `tiktok_center`.
  final String id;

  /// Human-readable label.
  final String displayName;

  /// Default output frame used when the request omits one.
  final CaptionFrameSize referenceFrame;

  /// Anti-occlusion insets (normalized).
  final CaptionSafeInsets safeInsets;

  /// Short citation of where [safeInsets] came from.
  final String insetSource;

  /// Vertical block anchor inside the safe rectangle.
  final CaptionVerticalAnchor verticalAnchor;

  /// ASS Fontname. `DejaVu Sans` is present on typical Linux desktops
  /// and is the font the E2E burn-in pins via `fontsdir`.
  final String fontFamily;

  /// Font size at [referenceFrame], in pixels.
  final int fontSizePx;

  /// Bold face flag.
  final bool bold;

  /// Outline width at [referenceFrame], in pixels.
  final int outlinePx;

  /// Not-yet-played colour.
  final CaptionRgbColor unreadColor;

  /// Current-word highlight colour.
  final CaptionRgbColor highlightColor;

  /// Already-played colour.
  final CaptionRgbColor readColor;

  /// Outline / border colour.
  final CaptionRgbColor outlineColor;

  /// Designer notes for the preset.
  final String notes;

  /// Central karaoke style for vertical TikTok posts.
  ///
  /// Insets recites `PlatformSafeZoneSpec.tiktok`:
  /// top 0.14, bottom 0.28, left 0.04, right 0.18.
  static final tiktokCenter = CaptionStylePreset._(
    id: 'tiktok_center',
    displayName: 'TikTok centre karaoke',
    referenceFrame: CaptionFrameSize(width: 1080, height: 1920),
    safeInsets: CaptionSafeInsets(
      top: 0.14,
      bottom: 0.28,
      left: 0.04,
      right: 0.18,
    ),
    insetSource: 'PlatformSafeZoneSpec.tiktok (recited, source unchanged)',
    verticalAnchor: CaptionVerticalAnchor.center,
    fontFamily: 'DejaVu Sans',
    fontSizePx: 64,
    bold: true,
    outlinePx: 5,
    unreadColor: CaptionRgbColor.fromHex('#8b93a1'),
    highlightColor: CaptionRgbColor.fromHex('#ffd400'),
    readColor: CaptionRgbColor.fromHex('#ffffff'),
    outlineColor: CaptionRgbColor.fromHex('#000000'),
    notes:
        'Large centre-safe karaoke for 9:16, left of the engagement rail, '
        'clear of TikTok top/bottom chrome.',
  );

  /// Bottom karaoke style that clears Instagram Reels chrome.
  ///
  /// Insets recites `PlatformSafeZoneSpec.instagramReels`:
  /// top 0.12, bottom 0.26, left 0.04, right 0.16.
  static final reelsBottom = CaptionStylePreset._(
    id: 'reels_bottom',
    displayName: 'Reels bottom karaoke',
    referenceFrame: CaptionFrameSize(width: 1080, height: 1920),
    safeInsets: CaptionSafeInsets(
      top: 0.12,
      bottom: 0.26,
      left: 0.04,
      right: 0.16,
    ),
    insetSource:
        'PlatformSafeZoneSpec.instagramReels (recited, source unchanged)',
    verticalAnchor: CaptionVerticalAnchor.bottom,
    fontFamily: 'DejaVu Sans',
    fontSizePx: 60,
    bold: true,
    outlinePx: 5,
    unreadColor: CaptionRgbColor.fromHex('#8a8a96'),
    highlightColor: CaptionRgbColor.fromHex('#ff4fa3'),
    readColor: CaptionRgbColor.fromHex('#ffffff'),
    outlineColor: CaptionRgbColor.fromHex('#000000'),
    notes:
        'Sits on the bottom edge of the Reels safe rectangle so captions '
        'stay above the caption/audio chrome and left of the rail.',
  );

  /// Landscape YouTube open-caption style (not Shorts).
  ///
  /// `platform_safe_zone` only documents 9:16 reserves; this preset
  /// uses a conservative 16:9 title-safe reserve: 8% top, 12% bottom,
  /// 6.7% left/right (classic 4:3 title-safe inside 16:9, plus bottom
  /// player chrome).
  static final youtubeOpenCaption = CaptionStylePreset._(
    id: 'youtube_open_caption',
    displayName: 'YouTube open caption',
    referenceFrame: CaptionFrameSize(width: 1920, height: 1080),
    safeInsets: CaptionSafeInsets(
      top: 0.08,
      bottom: 0.12,
      left: 0.067,
      right: 0.067,
    ),
    insetSource:
        'Documented 16:9 title-safe reserve (platform_safe_zone is 9:16 only)',
    verticalAnchor: CaptionVerticalAnchor.bottom,
    fontFamily: 'DejaVu Sans',
    fontSizePx: 52,
    bold: true,
    outlinePx: 4,
    unreadColor: CaptionRgbColor.fromHex('#a8a8a8'),
    highlightColor: CaptionRgbColor.fromHex('#ffd166'),
    readColor: CaptionRgbColor.fromHex('#ffffff'),
    outlineColor: CaptionRgbColor.fromHex('#000000'),
    notes:
        'Lower-third open captions for 16:9 YouTube, above the player '
        'progress chrome, with a classic high-contrast outline.',
  );

  /// Square podcast audiogram, lower-third band.
  ///
  /// 10% insets on every side recite the square title-safe convention
  /// (`TitleSafeAreaSpec` 1:1 numbers: 0.10 all sides). The titles
  /// module itself is not modified or imported.
  static final podcastAudiogramLower = CaptionStylePreset._(
    id: 'podcast_audiogram_lower',
    displayName: 'Podcast audiogram lower third',
    referenceFrame: CaptionFrameSize(width: 1080, height: 1080),
    safeInsets: CaptionSafeInsets(
      top: 0.10,
      bottom: 0.10,
      left: 0.10,
      right: 0.10,
    ),
    insetSource: 'Square title-safe 10% insets (recited, titles/ unchanged)',
    verticalAnchor: CaptionVerticalAnchor.bottom,
    fontFamily: 'DejaVu Sans',
    fontSizePx: 60,
    bold: true,
    outlinePx: 4,
    unreadColor: CaptionRgbColor.fromHex('#7f8a99'),
    highlightColor: CaptionRgbColor.fromHex('#3dffef'),
    readColor: CaptionRgbColor.fromHex('#f4f7fa'),
    outlineColor: CaptionRgbColor.fromHex('#102018'),
    notes:
        'Lower-third band inside a 1:1 audiogram, keeping a 10% posting '
        'reserve on every side.',
  );

  /// The four built-in presets, in documented order.
  static final List<CaptionStylePreset> all = List.unmodifiable([
    tiktokCenter,
    reelsBottom,
    youtubeOpenCaption,
    podcastAudiogramLower,
  ]);

  /// Looks up a builtin preset by wire id.
  static CaptionStylePreset byId(String id) {
    for (final preset in all) {
      if (preset.id == id) return preset;
    }
    throw CaptionBurninException(
      CaptionBurninCodes.invalidPreset,
      path: 'presetId',
      message: 'unknown preset: $id',
    );
  }

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {
    'bold': bold,
    'displayName': displayName,
    'fontFamily': fontFamily,
    'fontSizePx': fontSizePx,
    'highlightColor': highlightColor.toJson(),
    'id': id,
    'insetSource': insetSource,
    'notes': notes,
    'outlineColor': outlineColor.toJson(),
    'outlinePx': outlinePx,
    'readColor': readColor.toJson(),
    'referenceFrame': referenceFrame.toJson(),
    'safeInsets': safeInsets.toJson(),
    'unreadColor': unreadColor.toJson(),
    'verticalAnchor': verticalAnchor.name,
  };
}
