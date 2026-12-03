/// Built-in cross-platform thumbnail cover presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'thumbnail_exceptions.dart';
import 'thumbnail_geometry.dart';
import 'thumbnail_json.dart';

/// Identifiers for the four built-in platform thumbnail presets.
enum PlatformThumbnailPresetKind {
  /// YouTube landscape 16:9 cover (`1280×720`).
  youtube16x9,

  /// YouTube Shorts / TikTok portrait 9:16 cover (`1080×1920`).
  shortsTiktok9x16,

  /// Instagram Feed 4:5 cover (`1080×1350`).
  instagramFeed4x5,

  /// X (Twitter) card 16:9 cover (`1200×675`).
  xCard16x9,
}

/// Stable wire id for [kind], for example `youtube_16x9`.
String platformThumbnailPresetId(PlatformThumbnailPresetKind kind) {
  switch (kind) {
    case PlatformThumbnailPresetKind.youtube16x9:
      return 'youtube_16x9';
    case PlatformThumbnailPresetKind.shortsTiktok9x16:
      return 'shorts_tiktok_9x16';
    case PlatformThumbnailPresetKind.instagramFeed4x5:
      return 'instagram_feed_4x5';
    case PlatformThumbnailPresetKind.xCard16x9:
      return 'x_card_16x9';
  }
}

/// Parses a stable platform thumbnail preset id.
PlatformThumbnailPresetKind parsePlatformThumbnailPresetId(String id) {
  switch (id) {
    case 'youtube_16x9':
      return PlatformThumbnailPresetKind.youtube16x9;
    case 'shorts_tiktok_9x16':
      return PlatformThumbnailPresetKind.shortsTiktok9x16;
    case 'instagram_feed_4x5':
      return PlatformThumbnailPresetKind.instagramFeed4x5;
    case 'x_card_16x9':
      return PlatformThumbnailPresetKind.xCard16x9;
    default:
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.unknownPreset,
        'Unknown platform thumbnail preset id: $id',
      );
  }
}

/// One platform UI region that typography must not cover.
///
/// Geometry is a conservative estimate informed by publicly described
/// chrome, not an official platform safe-area certification. No
/// third-party brand icon, font, or artwork is embedded.
final class PlatformExclusionZone {
  /// Creates an exclusion zone after validating identity and bounds.
  factory PlatformExclusionZone({
    required String id,
    required String labelEn,
    required String labelZh,
    required ThumbnailNormRect bounds,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'exclusion zone id must be a non-empty string',
      );
    }
    final trimmedEn = labelEn.trim();
    final trimmedZh = labelZh.trim();
    if (trimmedEn.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'labelEn must be a non-empty string',
      );
    }
    if (trimmedZh.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'labelZh must be a non-empty string',
      );
    }
    return PlatformExclusionZone._(
      id: trimmedId,
      labelEn: trimmedEn,
      labelZh: trimmedZh,
      bounds: bounds,
    );
  }

  const PlatformExclusionZone._({
    required this.id,
    required this.labelEn,
    required this.labelZh,
    required this.bounds,
  });

  /// Stable machine-readable zone id, for example `youtube_duration_badge`.
  final String id;

  /// English label.
  final String labelEn;

  /// Chinese label.
  final String labelZh;

  /// Normalized rectangle of the reserved chrome.
  final ThumbnailNormRect bounds;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'bounds': bounds.toJson(),
    'id': id,
    'labelEn': labelEn,
    'labelZh': labelZh,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless exclusion-zone object.
  factory PlatformExclusionZone.fromJson(Object? json) {
    final map = requireObject(json, 'exclusionZone');
    return PlatformExclusionZone(
      id: requireString(requireField(map, 'id'), 'id'),
      labelEn: requireString(requireField(map, 'labelEn'), 'labelEn'),
      labelZh: requireString(requireField(map, 'labelZh'), 'labelZh'),
      bounds: ThumbnailNormRect.fromJson(requireField(map, 'bounds')),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlatformExclusionZone &&
      other.id == id &&
      other.labelEn == labelEn &&
      other.labelZh == labelZh &&
      other.bounds == bounds;

  @override
  int get hashCode => Object.hash(id, labelEn, labelZh, bounds);

  @override
  String toString() => 'PlatformExclusionZone($id, $labelEn / $labelZh)';
}

/// Immutable built-in (or reconstructed) platform thumbnail cover spec.
///
/// Each preset records canvas pixels, a conservative typography
/// [safeArea], and [exclusionZones] that typography must not occlude.
final class PlatformThumbnailPreset {
  /// Creates a preset after validating identity, canvas size, and zones.
  factory PlatformThumbnailPreset({
    required PlatformThumbnailPresetKind kind,
    required String nameEn,
    required String nameZh,
    required int widthPx,
    required int heightPx,
    required ThumbnailNormRect safeArea,
    required List<PlatformExclusionZone> exclusionZones,
  }) {
    final trimmedEn = nameEn.trim();
    final trimmedZh = nameZh.trim();
    if (trimmedEn.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    if (trimmedZh.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    if (widthPx <= 0 || heightPx <= 0) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'canvas size must be positive, got ${widthPx}x$heightPx',
      );
    }
    if (!safeArea.hasArea) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'safeArea must have a strictly positive area',
      );
    }
    final zones = unmodifiableList(exclusionZones);
    final seen = <String>{};
    for (final zone in zones) {
      if (!seen.add(zone.id)) {
        throw ThumbnailComposerException(
          ThumbnailComposerErrorCode.invalidField,
          'Duplicate exclusion zone id: ${zone.id}',
        );
      }
    }
    return PlatformThumbnailPreset._(
      kind: kind,
      nameEn: trimmedEn,
      nameZh: trimmedZh,
      widthPx: widthPx,
      heightPx: heightPx,
      safeArea: safeArea,
      exclusionZones: zones,
    );
  }

  const PlatformThumbnailPreset._({
    required this.kind,
    required this.nameEn,
    required this.nameZh,
    required this.widthPx,
    required this.heightPx,
    required this.safeArea,
    required this.exclusionZones,
  });

  /// Built-in kind. The stable [id] is derived from this value.
  final PlatformThumbnailPresetKind kind;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Canvas width, in pixels.
  final int widthPx;

  /// Canvas height, in pixels.
  final int heightPx;

  /// Normalized typography safe area (inside the canvas).
  final ThumbnailNormRect safeArea;

  /// Platform UI regions that typography must not cover, in definition
  /// order. The list is unmodifiable and ids are unique.
  final List<PlatformExclusionZone> exclusionZones;

  /// Stable wire id, for example `youtube_16x9`.
  String get id => platformThumbnailPresetId(kind);

  /// The four built-in presets, in the documented order.
  static final List<PlatformThumbnailPreset> builtInPresets =
      List.unmodifiable([
        youtube16x9,
        shortsTiktok9x16,
        instagramFeed4x5,
        xCard16x9,
      ]);

  /// Looks up a built-in preset by stable [id].
  static PlatformThumbnailPreset byId(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    throw ThumbnailComposerException(
      ThumbnailComposerErrorCode.unknownPreset,
      'Unknown platform thumbnail preset id: $id',
    );
  }

  /// Returns the built-in preset for [kind].
  static PlatformThumbnailPreset forKind(PlatformThumbnailPresetKind kind) {
    switch (kind) {
      case PlatformThumbnailPresetKind.youtube16x9:
        return youtube16x9;
      case PlatformThumbnailPresetKind.shortsTiktok9x16:
        return shortsTiktok9x16;
      case PlatformThumbnailPresetKind.instagramFeed4x5:
        return instagramFeed4x5;
      case PlatformThumbnailPresetKind.xCard16x9:
        return xCard16x9;
    }
  }

  /// YouTube 16:9 / YouTube 16:9 横版封面 (`1280×720`).
  ///
  /// Safe margin is 5% on every side. The reserved chrome is the
  /// bottom-right duration badge.
  static final youtube16x9 = PlatformThumbnailPreset(
    kind: PlatformThumbnailPresetKind.youtube16x9,
    nameEn: 'YouTube 16:9',
    nameZh: 'YouTube 16:9 横版封面',
    widthPx: 1280,
    heightPx: 720,
    safeArea: ThumbnailNormRect(
      left: 0.05,
      top: 0.05,
      width: 0.90,
      height: 0.90,
    ),
    exclusionZones: [
      PlatformExclusionZone(
        id: 'youtube_duration_badge',
        labelEn: 'YouTube duration badge (bottom-right)',
        labelZh: 'YouTube 右下角时长角标',
        bounds: ThumbnailNormRect(
          left: 0.80,
          top: 0.82,
          width: 0.19,
          height: 0.16,
        ),
      ),
    ],
  );

  /// Shorts / TikTok 9:16 / Shorts / TikTok 9:16 竖版封面 (`1080×1920`).
  ///
  /// Reserved chrome covers the top status/navigation bar, the right
  /// engagement rail, and the bottom caption / audio bar.
  static final shortsTiktok9x16 = PlatformThumbnailPreset(
    kind: PlatformThumbnailPresetKind.shortsTiktok9x16,
    nameEn: 'Shorts / TikTok 9:16',
    nameZh: 'Shorts / TikTok 9:16 竖版封面',
    widthPx: 1080,
    heightPx: 1920,
    safeArea: ThumbnailNormRect(
      left: 0.04,
      top: 0.06,
      width: 0.92,
      height: 0.86,
    ),
    exclusionZones: [
      PlatformExclusionZone(
        id: 'top_status_nav',
        labelEn: 'Top status / navigation bar',
        labelZh: '顶部状态/导航栏',
        bounds: ThumbnailNormRect(
          left: 0.00,
          top: 0.00,
          width: 1.00,
          height: 0.10,
        ),
      ),
      PlatformExclusionZone(
        id: 'right_engagement_rail',
        labelEn: 'Right engagement rail (like / comment / share)',
        labelZh: '右侧交互栏（点赞/评论/分享）',
        bounds: ThumbnailNormRect(
          left: 0.82,
          top: 0.22,
          width: 0.16,
          height: 0.50,
        ),
      ),
      PlatformExclusionZone(
        id: 'bottom_caption_audio',
        labelEn: 'Bottom caption and audio bar',
        labelZh: '底部文案与音频栏',
        bounds: ThumbnailNormRect(
          left: 0.00,
          top: 0.80,
          width: 1.00,
          height: 0.20,
        ),
      ),
    ],
  );

  /// Instagram Feed 4:5 / Instagram Feed 4:5 封面 (`1080×1350`).
  ///
  /// Reserved chrome covers the top and bottom 8% 1:1 grid-crop bands
  /// and a top-right corner badge / carousel affordance.
  static final instagramFeed4x5 = PlatformThumbnailPreset(
    kind: PlatformThumbnailPresetKind.instagramFeed4x5,
    nameEn: 'Instagram Feed 4:5',
    nameZh: 'Instagram Feed 4:5 封面',
    widthPx: 1080,
    heightPx: 1350,
    safeArea: ThumbnailNormRect(
      left: 0.05,
      top: 0.05,
      width: 0.90,
      height: 0.90,
    ),
    exclusionZones: [
      PlatformExclusionZone(
        id: 'top_grid_crop',
        labelEn: 'Top 8% 1:1 grid crop',
        labelZh: '顶部 8% 的 1:1 网格裁切区',
        bounds: ThumbnailNormRect(
          left: 0.00,
          top: 0.00,
          width: 1.00,
          height: 0.08,
        ),
      ),
      PlatformExclusionZone(
        id: 'bottom_grid_crop',
        labelEn: 'Bottom 8% 1:1 grid crop',
        labelZh: '底部 8% 的 1:1 网格裁切区',
        bounds: ThumbnailNormRect(
          left: 0.00,
          top: 0.92,
          width: 1.00,
          height: 0.08,
        ),
      ),
      PlatformExclusionZone(
        id: 'corner_badge',
        labelEn: 'Corner badge / carousel affordance',
        labelZh: '角落角标区',
        bounds: ThumbnailNormRect(
          left: 0.82,
          top: 0.08,
          width: 0.14,
          height: 0.10,
        ),
      ),
    ],
  );

  /// X Card 16:9 / X 卡片 16:9 封面 (`1200×675`).
  ///
  /// Reserved chrome covers the bottom-left domain / card title tag
  /// and the bottom-right media badge.
  static final xCard16x9 = PlatformThumbnailPreset(
    kind: PlatformThumbnailPresetKind.xCard16x9,
    nameEn: 'X Card 16:9',
    nameZh: 'X 卡片 16:9 封面',
    widthPx: 1200,
    heightPx: 675,
    safeArea: ThumbnailNormRect(
      left: 0.05,
      top: 0.05,
      width: 0.90,
      height: 0.90,
    ),
    exclusionZones: [
      PlatformExclusionZone(
        id: 'bottom_left_attribution',
        labelEn: 'Bottom-left domain / card title tag',
        labelZh: '左下角域名/卡片标题标签',
        bounds: ThumbnailNormRect(
          left: 0.02,
          top: 0.84,
          width: 0.36,
          height: 0.14,
        ),
      ),
      PlatformExclusionZone(
        id: 'bottom_right_media_badge',
        labelEn: 'Bottom-right media badge',
        labelZh: '右下角媒体角标',
        bounds: ThumbnailNormRect(
          left: 0.82,
          top: 0.84,
          width: 0.16,
          height: 0.14,
        ),
      ),
    ],
  );

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'exclusionZones': [for (final zone in exclusionZones) zone.toJson()],
    'heightPx': heightPx,
    'id': id,
    'kind': kind.name,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'safeArea': safeArea.toJson(),
    'version': 1,
    'widthPx': widthPx,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned preset. [id] / [kind] must name one of the
  /// four built-in covers; geometry fields are reconstructed as written
  /// so a round-trip is byte-stable.
  factory PlatformThumbnailPreset.fromJson(Object? json) {
    final map = requireObject(json, 'platformThumbnailPreset');
    requireVersion(map);
    final id = requireString(requireField(map, 'id'), 'id');
    final kind = parsePlatformThumbnailPresetId(id);
    final kindName = requireString(requireField(map, 'kind'), 'kind');
    if (kindName != kind.name) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'kind "$kindName" does not match id "$id"',
      );
    }
    final zones = [
      for (final item in requireList(
        requireField(map, 'exclusionZones'),
        'exclusionZones',
      ))
        PlatformExclusionZone.fromJson(item),
    ];
    return PlatformThumbnailPreset(
      kind: kind,
      nameEn: requireString(requireField(map, 'nameEn'), 'nameEn'),
      nameZh: requireString(requireField(map, 'nameZh'), 'nameZh'),
      widthPx: requireInt(requireField(map, 'widthPx'), 'widthPx'),
      heightPx: requireInt(requireField(map, 'heightPx'), 'heightPx'),
      safeArea: ThumbnailNormRect.fromJson(requireField(map, 'safeArea')),
      exclusionZones: zones,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlatformThumbnailPreset &&
      other.kind == kind &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.widthPx == widthPx &&
      other.heightPx == heightPx &&
      other.safeArea == safeArea &&
      listEquals(other.exclusionZones, exclusionZones);

  @override
  int get hashCode => Object.hash(
    kind,
    nameEn,
    nameZh,
    widthPx,
    heightPx,
    safeArea,
    Object.hashAll(exclusionZones),
  );

  @override
  String toString() =>
      'PlatformThumbnailPreset($id, $nameEn / $nameZh, ${widthPx}x$heightPx)';
}
