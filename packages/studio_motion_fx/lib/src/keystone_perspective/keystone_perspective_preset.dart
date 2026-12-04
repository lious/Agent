/// Built-in and custom keystone-perspective presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'keystone_perspective_enums.dart';
import 'keystone_perspective_exceptions.dart';
import 'keystone_perspective_json.dart';

/// Built-in preset id for a mild bottom-edge keystone.
const String keystoneMildId = 'keystone_mild';

/// Built-in preset id for a medium bottom-edge keystone.
const String keystoneMediumId = 'keystone_medium';

/// Built-in preset id for a strong top-and-bottom keystone.
const String keystoneStrongId = 'keystone_strong';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from the other planners' `*ReportOnlyId`
/// constants so every planner can be imported from the package
/// barrel without a collision. The wire id remains `report_only`.
const String keystonePerspectiveReportOnlyId = 'report_only';

/// Reference width, in pixels, on which documented inset amounts are
/// defined. Insets scale linearly with the request width so a 640×360
/// fixture gets the documented whole-pixel corners, and other even
/// sizes keep the same proportions.
const double keystoneInsetReferenceWidth = 640.0;

/// Documented top-edge inset for [KeystonePerspectivePreset.keystoneMild]
/// on a 640 px wide frame (flush with the top corners).
const double keystoneMildTopInsetPx = 0.0;

/// Documented bottom-edge left/right inset for
/// [KeystonePerspectivePreset.keystoneMild] on a 640 px wide frame:
/// 16 px each side. On 640×360 this yields corners
/// `(0,0)`, `(640,0)`, `(16,360)`, `(624,360)`.
const double keystoneMildBottomInsetPx = 16.0;

/// Documented top-edge inset for [KeystonePerspectivePreset.keystoneMedium]
/// on a 640 px wide frame (flush with the top corners).
const double keystoneMediumTopInsetPx = 0.0;

/// Documented bottom-edge left/right inset for
/// [KeystonePerspectivePreset.keystoneMedium] on a 640 px wide frame:
/// 40 px each side. On 640×360 this yields corners
/// `(0,0)`, `(640,0)`, `(40,360)`, `(600,360)`.
const double keystoneMediumBottomInsetPx = 40.0;

/// Documented top-edge left/right inset for
/// [KeystonePerspectivePreset.keystoneStrong] on a 640 px wide frame:
/// 16 px each side. On 640×360 this yields top corners `(16,0)`,
/// `(624,0)`.
const double keystoneStrongTopInsetPx = 16.0;

/// Documented bottom-edge left/right inset for
/// [KeystonePerspectivePreset.keystoneStrong] on a 640 px wide frame:
/// 64 px each side. On 640×360 this yields bottom corners
/// `(64,360)`, `(576,360)`.
const double keystoneStrongBottomInsetPx = 64.0;

/// Default FFmpeg interpolation for built-in apply presets.
const KeystonePerspectiveInterpolation keystonePerspectiveDefaultInterpolation =
    KeystonePerspectiveInterpolation.linear;

/// Immutable keystone-perspective settings: documented horizontal
/// insets (on [keystoneInsetReferenceWidth]), interpolation, and
/// whether the planner must wait for caller-supplied corners.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [keystoneMild] / `keystone_mild`: bottom inset 16 px at 640 wide
/// - [keystoneMedium] / `keystone_medium`: bottom inset 40 px at 640 wide
/// - [keystoneStrong] / `keystone_strong`: top 16 px + bottom 64 px at 640 wide
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// `NaN` / `Infinity` are rejected and `-0.0` is folded to `0.0`.
/// Web-safe: no `dart:io`.
final class KeystonePerspectivePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory KeystonePerspectivePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    double topInsetPx = 0.0,
    double bottomInsetPx = 0.0,
    KeystonePerspectiveInterpolation interpolation =
        keystonePerspectiveDefaultInterpolation,
    bool reportOnly = false,
    bool requireCallerCorners = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final top = requireSafeFinite(topInsetPx, 'topInsetPx');
    final bottom = requireSafeFinite(bottomInsetPx, 'bottomInsetPx');
    if (top < 0.0) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'topInsetPx must be >= 0',
      );
    }
    if (bottom < 0.0) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'bottomInsetPx must be >= 0',
      );
    }
    if (reportOnly && requireCallerCorners) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'reportOnly presets cannot require caller corners',
      );
    }
    return KeystonePerspectivePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      topInsetPx: top,
      bottomInsetPx: bottom,
      interpolation: interpolation,
      reportOnly: reportOnly,
      requireCallerCorners: requireCallerCorners,
    );
  }

  const KeystonePerspectivePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.topInsetPx,
    required this.bottomInsetPx,
    required this.interpolation,
    required this.reportOnly,
    required this.requireCallerCorners,
  });

  /// Mild bottom-only keystone (16 px each side at 640 wide).
  static const keystoneMild = KeystonePerspectivePreset._(
    id: keystoneMildId,
    nameEn: 'Keystone Mild',
    nameZh: '轻度梯形校正',
    topInsetPx: keystoneMildTopInsetPx,
    bottomInsetPx: keystoneMildBottomInsetPx,
    interpolation: keystonePerspectiveDefaultInterpolation,
    reportOnly: false,
    requireCallerCorners: false,
  );

  /// Medium bottom-only keystone (40 px each side at 640 wide).
  static const keystoneMedium = KeystonePerspectivePreset._(
    id: keystoneMediumId,
    nameEn: 'Keystone Medium',
    nameZh: '中度梯形校正',
    topInsetPx: keystoneMediumTopInsetPx,
    bottomInsetPx: keystoneMediumBottomInsetPx,
    interpolation: keystonePerspectiveDefaultInterpolation,
    reportOnly: false,
    requireCallerCorners: false,
  );

  /// Strong top-and-bottom keystone (16 px top, 64 px bottom at 640 wide).
  static const keystoneStrong = KeystonePerspectivePreset._(
    id: keystoneStrongId,
    nameEn: 'Keystone Strong',
    nameZh: '强度梯形校正',
    topInsetPx: keystoneStrongTopInsetPx,
    bottomInsetPx: keystoneStrongBottomInsetPx,
    interpolation: keystonePerspectiveDefaultInterpolation,
    reportOnly: false,
    requireCallerCorners: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = KeystonePerspectivePreset._(
    id: keystonePerspectiveReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    topInsetPx: 0.0,
    bottomInsetPx: 0.0,
    interpolation: keystonePerspectiveDefaultInterpolation,
    reportOnly: true,
    requireCallerCorners: false,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    keystoneMild,
    keystoneMedium,
    keystoneStrong,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static KeystonePerspectivePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.unknownPreset,
      'Unknown keystone-perspective preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Top-edge left/right inset, in pixels, on [keystoneInsetReferenceWidth].
  final double topInsetPx;

  /// Bottom-edge left/right inset, in pixels, on [keystoneInsetReferenceWidth].
  final double bottomInsetPx;

  /// Default FFmpeg interpolation.
  final KeystonePerspectiveInterpolation interpolation;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// When true the planner ignores documented insets and requires a
  /// complete caller-supplied quad; otherwise it reports
  /// [KeystonePerspectiveErrorCode.insufficientKeystoneSpec].
  final bool requireCallerCorners;

  /// Whether this preset can compute a quad from documented insets.
  bool get hasDocumentedInsets => !reportOnly && !requireCallerCorners;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'bottomInsetPx': bottomInsetPx,
    'id': id,
    'interpolation': interpolation.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'requireCallerCorners': requireCallerCorners,
    'topInsetPx': topInsetPx,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets.
  factory KeystonePerspectivePreset.fromJson(
    Object? json, [
    String name = 'preset',
  ]) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return KeystonePerspectivePreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      topInsetPx: requireFinite(
        requireField(object, 'topInsetPx'),
        '$name.topInsetPx',
      ),
      bottomInsetPx: requireFinite(
        requireField(object, 'bottomInsetPx'),
        '$name.bottomInsetPx',
      ),
      interpolation: KeystonePerspectiveInterpolation.fromId(
        requireNonEmptyString(
          requireField(object, 'interpolation'),
          '$name.interpolation',
        ),
        '$name.interpolation',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
      requireCallerCorners: requireBool(
        requireField(object, 'requireCallerCorners'),
        '$name.requireCallerCorners',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeystonePerspectivePreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.topInsetPx == topInsetPx &&
      other.bottomInsetPx == bottomInsetPx &&
      other.interpolation == interpolation &&
      other.reportOnly == reportOnly &&
      other.requireCallerCorners == requireCallerCorners;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    topInsetPx,
    bottomInsetPx,
    interpolation,
    reportOnly,
    requireCallerCorners,
  );
}
