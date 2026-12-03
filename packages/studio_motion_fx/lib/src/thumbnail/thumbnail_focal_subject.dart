/// Focal subjects and typography layout requests for thumbnail composition.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'platform_thumbnail_preset.dart';
import 'thumbnail_color.dart';
import 'thumbnail_exceptions.dart';
import 'thumbnail_geometry.dart';
import 'thumbnail_json.dart';

/// A subject (face, product, hero frame) the typography must avoid.
final class ThumbnailFocalSubject {
  /// Creates a subject after validating bounds, weight, and focal point.
  ///
  /// [bounds] must have a strictly positive area. [weight] defaults to
  /// `1.0` and must be `> 0`. [focalPointX] / [focalPointY] default to
  /// the bounds center and must lie in `[0.0, 1.0]`.
  factory ThumbnailFocalSubject({
    required ThumbnailNormRect bounds,
    String? label,
    double weight = 1.0,
    double? focalPointX,
    double? focalPointY,
  }) {
    if (!bounds.hasArea) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'subject bounds must have a strictly positive area',
      );
    }
    final finiteWeight = canonicalDouble(weight, 'weight');
    if (finiteWeight <= 0.0) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'weight must be > 0, got $weight',
      );
    }
    final trimmedLabel = label?.trim();
    final resolvedLabel = (trimmedLabel == null || trimmedLabel.isEmpty)
        ? null
        : trimmedLabel;
    return ThumbnailFocalSubject._(
      bounds: bounds,
      label: resolvedLabel,
      weight: finiteWeight,
      focalPointX: requireRange(
        focalPointX ?? bounds.centerX,
        'focalPointX',
        0.0,
        1.0,
      ),
      focalPointY: requireRange(
        focalPointY ?? bounds.centerY,
        'focalPointY',
        0.0,
        1.0,
      ),
    );
  }

  const ThumbnailFocalSubject._({
    required this.bounds,
    required this.label,
    required this.weight,
    required this.focalPointX,
    required this.focalPointY,
  });

  /// Normalized subject box. Area is always strictly positive.
  final ThumbnailNormRect bounds;

  /// Optional short identifier used in collision details.
  final String? label;

  /// Importance weight. Always `> 0`. Defaults to `1.0`.
  final double weight;

  /// Preferred focal X, in `[0.0, 1.0]`. Defaults to [bounds] center X.
  final double focalPointX;

  /// Preferred focal Y, in `[0.0, 1.0]`. Defaults to [bounds] center Y.
  final double focalPointY;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'bounds': bounds.toJson(),
    'focalPointX': focalPointX,
    'focalPointY': focalPointY,
    if (label != null) 'label': label,
    'weight': weight,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless subject object.
  factory ThumbnailFocalSubject.fromJson(Object? json) {
    final map = requireObject(json, 'subject');
    return ThumbnailFocalSubject(
      bounds: ThumbnailNormRect.fromJson(requireField(map, 'bounds')),
      label: _optionalNonEmptyString(optionalField(map, 'label'), 'label'),
      weight: optionalField(map, 'weight') == null
          ? 1.0
          : requireFinite(map['weight'], 'weight'),
      focalPointX: optionalField(map, 'focalPointX') == null
          ? null
          : requireFinite(map['focalPointX'], 'focalPointX'),
      focalPointY: optionalField(map, 'focalPointY') == null
          ? null
          : requireFinite(map['focalPointY'], 'focalPointY'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailFocalSubject &&
      other.bounds == bounds &&
      other.label == label &&
      other.weight == weight &&
      other.focalPointX == focalPointX &&
      other.focalPointY == focalPointY;

  @override
  int get hashCode =>
      Object.hash(bounds, label, weight, focalPointX, focalPointY);

  @override
  String toString() =>
      'ThumbnailFocalSubject(${label ?? 'unlabeled'}, weight: $weight)';
}

/// Input contract for [ThumbnailLayoutEngine.compose].
final class ThumbnailLayoutRequest {
  /// Creates a layout request.
  ///
  /// Provide either a single [subject] or a non-empty [subjects] list
  /// (not both). [headline] must be non-empty after trim. Optional
  /// typography fractions override the engine's adaptive defaults and
  /// must lie in `(0.0, 1.0]`.
  factory ThumbnailLayoutRequest({
    required PlatformThumbnailPreset preset,
    ThumbnailFocalSubject? subject,
    List<ThumbnailFocalSubject>? subjects,
    required String headline,
    String? subtitle,
    String? badgeText,
    required ThumbnailRgbColor foregroundColor,
    required ThumbnailRgbColor backgroundColor,
    double? headlineWidthNorm,
    double? headlineHeightNorm,
    double? subtitleWidthNorm,
    double? subtitleHeightNorm,
    double? badgeWidthNorm,
    double? badgeHeightNorm,
  }) {
    if (subject != null && subjects != null) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidLayout,
        'Provide subject or subjects, not both',
      );
    }
    final resolved = <ThumbnailFocalSubject>[
      ?subject,
      ...?subjects,
    ];
    if (resolved.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidLayout,
        'At least one subject is required',
      );
    }
    final trimmedHeadline = headline.trim();
    if (trimmedHeadline.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidLayout,
        'headline must be a non-empty string',
      );
    }
    return ThumbnailLayoutRequest._(
      preset: preset,
      subjects: unmodifiableList(resolved),
      headline: trimmedHeadline,
      subtitle: _optionalNonEmptyString(subtitle, 'subtitle'),
      badgeText: _optionalNonEmptyString(badgeText, 'badgeText'),
      foregroundColor: foregroundColor,
      backgroundColor: backgroundColor,
      headlineWidthNorm: _optionalUnitFraction(
        headlineWidthNorm,
        'headlineWidthNorm',
      ),
      headlineHeightNorm: _optionalUnitFraction(
        headlineHeightNorm,
        'headlineHeightNorm',
      ),
      subtitleWidthNorm: _optionalUnitFraction(
        subtitleWidthNorm,
        'subtitleWidthNorm',
      ),
      subtitleHeightNorm: _optionalUnitFraction(
        subtitleHeightNorm,
        'subtitleHeightNorm',
      ),
      badgeWidthNorm: _optionalUnitFraction(badgeWidthNorm, 'badgeWidthNorm'),
      badgeHeightNorm: _optionalUnitFraction(
        badgeHeightNorm,
        'badgeHeightNorm',
      ),
    );
  }

  const ThumbnailLayoutRequest._({
    required this.preset,
    required this.subjects,
    required this.headline,
    required this.subtitle,
    required this.badgeText,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.headlineWidthNorm,
    required this.headlineHeightNorm,
    required this.subtitleWidthNorm,
    required this.subtitleHeightNorm,
    required this.badgeWidthNorm,
    required this.badgeHeightNorm,
  });

  /// Target platform cover specification.
  final PlatformThumbnailPreset preset;

  /// One or more subjects to avoid. The list is unmodifiable.
  final List<ThumbnailFocalSubject> subjects;

  /// Convenience accessor for the first (or only) subject.
  ThumbnailFocalSubject get subject => subjects.first;

  /// Required main title. Non-empty.
  final String headline;

  /// Optional subtitle. `null` when omitted or blank.
  final String? subtitle;

  /// Optional badge / kicker copy. `null` when omitted or blank.
  final String? badgeText;

  /// Foreground (type) color used for WCAG contrast.
  final ThumbnailRgbColor foregroundColor;

  /// Background / plate color used for WCAG contrast.
  final ThumbnailRgbColor backgroundColor;

  /// Optional headline width as a fraction of the canvas, in `(0, 1]`.
  final double? headlineWidthNorm;

  /// Optional headline height as a fraction of the canvas, in `(0, 1]`.
  final double? headlineHeightNorm;

  /// Optional subtitle width as a fraction of the canvas, in `(0, 1]`.
  final double? subtitleWidthNorm;

  /// Optional subtitle height as a fraction of the canvas, in `(0, 1]`.
  final double? subtitleHeightNorm;

  /// Optional badge width as a fraction of the canvas, in `(0, 1]`.
  final double? badgeWidthNorm;

  /// Optional badge height as a fraction of the canvas, in `(0, 1]`.
  final double? badgeHeightNorm;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    if (badgeHeightNorm != null) 'badgeHeightNorm': badgeHeightNorm,
    if (badgeText != null) 'badgeText': badgeText,
    if (badgeWidthNorm != null) 'badgeWidthNorm': badgeWidthNorm,
    'backgroundColor': backgroundColor.toJson(),
    'foregroundColor': foregroundColor.toJson(),
    'headline': headline,
    if (headlineHeightNorm != null) 'headlineHeightNorm': headlineHeightNorm,
    if (headlineWidthNorm != null) 'headlineWidthNorm': headlineWidthNorm,
    'preset': preset.toJson(),
    'subjects': [for (final item in subjects) item.toJson()],
    if (subtitle != null) 'subtitle': subtitle,
    if (subtitleHeightNorm != null) 'subtitleHeightNorm': subtitleHeightNorm,
    if (subtitleWidthNorm != null) 'subtitleWidthNorm': subtitleWidthNorm,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned layout request.
  factory ThumbnailLayoutRequest.fromJson(Object? json) {
    final map = requireObject(json, 'layoutRequest');
    requireVersion(map);
    final subjects = [
      for (final item in requireList(requireField(map, 'subjects'), 'subjects'))
        ThumbnailFocalSubject.fromJson(item),
    ];
    return ThumbnailLayoutRequest(
      preset: PlatformThumbnailPreset.fromJson(requireField(map, 'preset')),
      subjects: subjects,
      headline: requireString(requireField(map, 'headline'), 'headline'),
      subtitle: _optionalNonEmptyString(optionalField(map, 'subtitle'), 'subtitle'),
      badgeText: _optionalNonEmptyString(
        optionalField(map, 'badgeText'),
        'badgeText',
      ),
      foregroundColor: ThumbnailRgbColor.fromJson(
        requireField(map, 'foregroundColor'),
      ),
      backgroundColor: ThumbnailRgbColor.fromJson(
        requireField(map, 'backgroundColor'),
      ),
      headlineWidthNorm: _optionalFinite(map, 'headlineWidthNorm'),
      headlineHeightNorm: _optionalFinite(map, 'headlineHeightNorm'),
      subtitleWidthNorm: _optionalFinite(map, 'subtitleWidthNorm'),
      subtitleHeightNorm: _optionalFinite(map, 'subtitleHeightNorm'),
      badgeWidthNorm: _optionalFinite(map, 'badgeWidthNorm'),
      badgeHeightNorm: _optionalFinite(map, 'badgeHeightNorm'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailLayoutRequest &&
      other.preset == preset &&
      listEquals(other.subjects, subjects) &&
      other.headline == headline &&
      other.subtitle == subtitle &&
      other.badgeText == badgeText &&
      other.foregroundColor == foregroundColor &&
      other.backgroundColor == backgroundColor &&
      other.headlineWidthNorm == headlineWidthNorm &&
      other.headlineHeightNorm == headlineHeightNorm &&
      other.subtitleWidthNorm == subtitleWidthNorm &&
      other.subtitleHeightNorm == subtitleHeightNorm &&
      other.badgeWidthNorm == badgeWidthNorm &&
      other.badgeHeightNorm == badgeHeightNorm;

  @override
  int get hashCode => Object.hash(
    preset,
    Object.hashAll(subjects),
    headline,
    subtitle,
    badgeText,
    foregroundColor,
    backgroundColor,
    Object.hash(
      headlineWidthNorm,
      headlineHeightNorm,
      subtitleWidthNorm,
      subtitleHeightNorm,
      badgeWidthNorm,
      badgeHeightNorm,
    ),
  );
}

String? _optionalNonEmptyString(Object? value, String name) {
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw ThumbnailComposerException(
      ThumbnailComposerErrorCode.invalidJson,
      'Field "$name" must be a string',
    );
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

double? _optionalUnitFraction(double? value, String name) {
  if (value == null) {
    return null;
  }
  return requireRange(value, name, _minFraction, 1.0);
}

double? _optionalFinite(Map<String, dynamic> json, String name) {
  final raw = optionalField(json, name);
  if (raw == null) {
    return null;
  }
  return requireFinite(raw, name);
}

const _minFraction = 1e-6;
