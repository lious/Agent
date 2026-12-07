/// Built-in color finisher-bake chain presets and segment catalog.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'finisher_bake_codes.dart';
import 'finisher_bake_hash.dart';

/// Which in-package planner produces an applied bake segment.
enum ColorFinisherBakeSegmentFamily {
  exposure('exposure'),
  colorhold('colorhold');

  const ColorFinisherBakeSegmentFamily(this.id);
  final String id;
}

/// Catalogued bake-chain identifiers for [ColorFinisherBakePlanner].
/// Wire ids are stable snake_case strings matching Increment 36.03.
/// The workbench default suggestion is [colorBakeColorholdRed].
enum ColorFinisherBakePresetId {
  colorBakeColorholdRed(
    'color_bake_colorhold_red',
    '红色选色保留烘焙',
    'Colorhold Red Bake',
  ),
  colorBakeColorholdBlue(
    'color_bake_colorhold_blue',
    '蓝色选色保留烘焙',
    'Colorhold Blue Bake',
  ),
  colorBakeExposurePlusHalf(
    'color_bake_exposure_plus_half',
    '半挡曝光烘焙',
    'Exposure Plus Half Bake',
  ),
  colorBakeExposurePlusOne(
    'color_bake_exposure_plus_1',
    '一挡曝光烘焙',
    'Exposure Plus One Bake',
  ),
  colorBakeExposureHalfThenColorholdRed(
    'color_bake_exposure_half_then_colorhold_red',
    '半挡曝光后红色选色保留烘焙',
    'Exposure Half Then Colorhold Red Bake',
  ),
  reportOnly('report_only', '仅报告', 'Report Only');

  const ColorFinisherBakePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<ColorFinisherBakePresetId> catalog =
      <ColorFinisherBakePresetId>[
    ColorFinisherBakePresetId.colorBakeColorholdRed,
    ColorFinisherBakePresetId.colorBakeColorholdBlue,
    ColorFinisherBakePresetId.colorBakeExposurePlusHalf,
    ColorFinisherBakePresetId.colorBakeExposurePlusOne,
    ColorFinisherBakePresetId.colorBakeExposureHalfThenColorholdRed,
    ColorFinisherBakePresetId.reportOnly,
  ];

  static ColorFinisherBakePresetId fromId(String id) {
    return ColorFinisherBakePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throwInvalid(colorFinisherBakeUnknownPreset, 'presetId'),
    );
  }
}

/// Segment ids resolved through [ExposurePlanner].
const Set<String> colorFinisherBakeExposureSegmentIds = <String>{
  'exposure_plus_half',
  'exposure_plus_1',
  'exposure_minus_1',
};

/// Segment ids resolved through [ColorholdPlanner].
const Set<String> colorFinisherBakeColorholdSegmentIds = <String>{
  'colorhold_red',
  'colorhold_blue',
};

/// Shared skip token (empty contribution). Named the same wire id
/// as sibling planners' report-only presets.
const String colorFinisherBakeSkipSegmentId = 'report_only';

/// Minimum required applied segment ids (Increment 36.03 brief).
const Set<String> colorFinisherBakeRequiredSegmentIds = <String>{
  'exposure_plus_half',
  'exposure_plus_1',
  'colorhold_red',
  'colorhold_blue',
};

/// Returns the in-package planner family for a known segment [id],
/// or null when the id is the shared `report_only` skip token.
///
/// Unknown ids throw via [throwInvalid] with
/// [colorFinisherBakeUnknownPreset] so the planner can surface
/// [invalidBakeSpec] instead of inventing a substitute filter.
ColorFinisherBakeSegmentFamily? tryResolveColorFinisherBakeSegmentFamily(
  String id,
) {
  final trimmed = id.trim();
  if (trimmed.isEmpty) {
    throwInvalid(colorFinisherBakeInvalid, 'segmentId');
  }
  if (trimmed == colorFinisherBakeSkipSegmentId) {
    return null;
  }
  if (colorFinisherBakeExposureSegmentIds.contains(trimmed)) {
    return ColorFinisherBakeSegmentFamily.exposure;
  }
  if (colorFinisherBakeColorholdSegmentIds.contains(trimmed)) {
    return ColorFinisherBakeSegmentFamily.colorhold;
  }
  throwInvalid(colorFinisherBakeUnknownPreset, 'segmentId');
}

/// Whether [id] is a documented skippable / applied color bake
/// segment.
bool isKnownColorFinisherBakeSegmentId(String id) {
  final trimmed = id.trim();
  return trimmed == colorFinisherBakeSkipSegmentId ||
      colorFinisherBakeExposureSegmentIds.contains(trimmed) ||
      colorFinisherBakeColorholdSegmentIds.contains(trimmed);
}

/// Immutable ordered bake-chain preset.
///
/// Built-in presets expose an ordered list of already-landed
/// in-package planner segment ids. The bake planner calls those
/// planners and rewrites pads; it never hand-writes a second
/// `exposure=` / `colorhold=` semantic.
final class ColorFinisherBakePreset {
  ColorFinisherBakePreset({
    required this.id,
    required this.segmentPresetIds,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameEn',
    'nameZh',
    'reportOnly',
    'segmentPresetIds',
  ];

  final ColorFinisherBakePresetId id;

  /// Ordered child planner preset ids.
  final List<String> segmentPresetIds;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Workbench default: single-segment `colorhold_red` bake.
  static final colorBakeColorholdRed = ColorFinisherBakePreset(
    id: ColorFinisherBakePresetId.colorBakeColorholdRed,
    segmentPresetIds: const <String>['colorhold_red'],
    reportOnly: false,
  );

  static final colorBakeColorholdBlue = ColorFinisherBakePreset(
    id: ColorFinisherBakePresetId.colorBakeColorholdBlue,
    segmentPresetIds: const <String>['colorhold_blue'],
    reportOnly: false,
  );

  static final colorBakeExposurePlusHalf = ColorFinisherBakePreset(
    id: ColorFinisherBakePresetId.colorBakeExposurePlusHalf,
    segmentPresetIds: const <String>['exposure_plus_half'],
    reportOnly: false,
  );

  static final colorBakeExposurePlusOne = ColorFinisherBakePreset(
    id: ColorFinisherBakePresetId.colorBakeExposurePlusOne,
    segmentPresetIds: const <String>['exposure_plus_1'],
    reportOnly: false,
  );

  /// Dual-segment: exposure_plus_half then colorhold_red.
  static final colorBakeExposureHalfThenColorholdRed =
      ColorFinisherBakePreset(
    id: ColorFinisherBakePresetId.colorBakeExposureHalfThenColorholdRed,
    segmentPresetIds: const <String>[
      'exposure_plus_half',
      'colorhold_red',
    ],
    reportOnly: false,
  );

  /// Report only; never emit a filter or change pixels.
  static final reportOnlyPreset = ColorFinisherBakePreset(
    id: ColorFinisherBakePresetId.reportOnly,
    segmentPresetIds: const <String>[],
    reportOnly: true,
  );

  static final List<ColorFinisherBakePreset> catalog =
      <ColorFinisherBakePreset>[
    colorBakeColorholdRed,
    colorBakeColorholdBlue,
    colorBakeExposurePlusHalf,
    colorBakeExposurePlusOne,
    colorBakeExposureHalfThenColorholdRed,
    reportOnlyPreset,
  ];

  static ColorFinisherBakePreset byId(ColorFinisherBakePresetId id) {
    switch (id) {
      case ColorFinisherBakePresetId.colorBakeColorholdRed:
        return colorBakeColorholdRed;
      case ColorFinisherBakePresetId.colorBakeColorholdBlue:
        return colorBakeColorholdBlue;
      case ColorFinisherBakePresetId.colorBakeExposurePlusHalf:
        return colorBakeExposurePlusHalf;
      case ColorFinisherBakePresetId.colorBakeExposurePlusOne:
        return colorBakeExposurePlusOne;
      case ColorFinisherBakePresetId.colorBakeExposureHalfThenColorholdRed:
        return colorBakeExposureHalfThenColorholdRed;
      case ColorFinisherBakePresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static ColorFinisherBakePreset fromId(String id) =>
      byId(ColorFinisherBakePresetId.fromId(id));

  /// The workbench default suggestion.
  static ColorFinisherBakePreset get workbenchDefault =>
      colorBakeColorholdRed;

  void _validate() {
    if (reportOnly) {
      if (segmentPresetIds.isNotEmpty) {
        throwInvalid(colorFinisherBakeInvalid, 'segmentPresetIds');
      }
      return;
    }
    if (segmentPresetIds.isEmpty) {
      throwInvalid(colorFinisherBakeInvalid, 'segmentPresetIds');
    }
    var seenColorhold = false;
    for (final raw in segmentPresetIds) {
      if (raw.isEmpty) {
        throwInvalid(colorFinisherBakeInvalid, 'segmentPresetIds');
      }
      final family = tryResolveColorFinisherBakeSegmentFamily(raw);
      if (family == null) {
        // report_only segments are allowed inside a chain and are
        // skipped at plan time; catalog applied presets do not
        // embed them.
        continue;
      }
      if (family == ColorFinisherBakeSegmentFamily.colorhold) {
        seenColorhold = true;
      } else if (seenColorhold &&
          family == ColorFinisherBakeSegmentFamily.exposure) {
        throwInvalid(colorFinisherBakeInvalid, 'segmentPresetIds');
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'segmentPresetIds': List<String>.from(segmentPresetIds),
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => colorFinisherBakeCanonicalHash(toJson());

  factory ColorFinisherBakePreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(
      json['id'],
      'id',
      code: colorFinisherBakeInvalid,
    );
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(colorFinisherBakeInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: colorFinisherBakeInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: colorFinisherBakeInvalid,
    );
    final rawSegments = requireList(
      json['segmentPresetIds'],
      'segmentPresetIds',
      code: colorFinisherBakeInvalid,
    );
    final segments = <String>[
      for (var i = 0; i < rawSegments.length; i++)
        requireNonEmptyString(
          rawSegments[i],
          'segmentPresetIds[$i]',
          code: colorFinisherBakeInvalid,
        ),
    ];
    final preset = ColorFinisherBakePreset(
      id: ColorFinisherBakePresetId.fromId(id),
      segmentPresetIds: segments,
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(colorFinisherBakeInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(colorFinisherBakeInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is ColorFinisherBakePreset &&
        other.id == id &&
        other.reportOnly == reportOnly &&
        _listEquals(other.segmentPresetIds, segmentPresetIds);
  }

  @override
  int get hashCode => Object.hash(
    id,
    reportOnly,
    Object.hashAll(segmentPresetIds),
  );
}

bool _listEquals(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
