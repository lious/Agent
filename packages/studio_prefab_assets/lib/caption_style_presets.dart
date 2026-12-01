import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';

/// Starter caption layout preset aligned with AssFontLayoutPolicy and
/// I-010 safe-area insets. This does not embed a font file and does
/// not admit refused timeline style / speaker / burn-in fields.
final class CaptionStylePreset {
  const CaptionStylePreset({
    required this.id,
    required this.styleName,
    required this.label,
    required this.requestedFontFamily,
    required this.fontSize,
    required this.primaryColour,
    required this.outlineColour,
    required this.backColour,
    required this.outline,
    required this.shadow,
    required this.alignment,
    required this.marginL,
    required this.marginR,
    required this.marginV,
    required this.playResX,
    required this.playResY,
    required this.safeAreaInsets,
    required this.layoutNormalized,
    required this.minContrast,
    required this.largeText,
    required this.accessibilityPreset,
    this.subcategory = '',
    this.tags = const [],
    this.accentColour,
    this.highlightFill,
    this.gradientEndColour,
    this.outlineInner = 0,
    this.glow = 0,
    this.letterSpacing = 0,
    this.lineHeight = 1.2,
    this.cornerRadius = 0,
    this.padding = const [0, 0, 0, 0],
  });

  final String id, styleName, label, requestedFontFamily;
  final String primaryColour, outlineColour, backColour;
  final int fontSize, outline, shadow, alignment;
  final int marginL, marginR, marginV, playResX, playResY;
  final List<double> safeAreaInsets, layoutNormalized;
  final double minContrast;
  final bool largeText, accessibilityPreset;
  final String subcategory;
  final List<String> tags;
  final String? accentColour, highlightFill, gradientEndColour;
  final int outlineInner, glow;
  final double letterSpacing, lineHeight, cornerRadius;
  final List<double> padding;

  bool get fontFileEmbedded => false;
  bool get admitsTimelineStyleFields => false;
  bool get burnInOpened => false;

  factory CaptionStylePreset.fromJson(Map<String, Object?> json) {
    List<double> nums(String key) {
      final value = json[key];
      if (value is! List || value.length != 4) {
        throw StudioException(prefabManifestInvalid, key);
      }
      return [for (final item in value) (item as num).toDouble()];
    }

    int asInt(String key, [int fallback = 0]) {
      final value = json[key];
      if (value is int) return value;
      if (value is num) return value.toInt();
      return fallback;
    }

    double asDouble(String key, [double fallback = 0]) {
      final value = json[key];
      if (value is num) return value.toDouble();
      return fallback;
    }

    List<double> paddingOf() {
      final value = json['padding'];
      if (value is! List || value.length != 4) {
        return const [0, 0, 0, 0];
      }
      return [for (final item in value) (item as num).toDouble()];
    }

    final tagsJson = json['tags'];
    final style = CaptionStylePreset(
      id: json['id'] as String,
      styleName: json['styleName'] as String,
      label: json['label'] as String,
      requestedFontFamily: json['requestedFontFamily'] as String,
      fontSize: asInt('fontSize'),
      primaryColour: json['primaryColour'] as String,
      outlineColour: json['outlineColour'] as String,
      backColour: json['backColour'] as String,
      outline: asInt('outline'),
      shadow: asInt('shadow'),
      alignment: asInt('alignment'),
      marginL: asInt('marginL'),
      marginR: asInt('marginR'),
      marginV: asInt('marginV'),
      playResX: asInt('playResX'),
      playResY: asInt('playResY'),
      safeAreaInsets: nums('safeAreaInsets'),
      layoutNormalized: nums('layoutNormalized'),
      minContrast: (json['minContrast'] as num).toDouble(),
      largeText: json['largeText'] == true,
      accessibilityPreset: json['accessibilityPreset'] == true,
      subcategory: json['subcategory'] as String? ?? '',
      tags: [
        if (tagsJson is List)
          for (final item in tagsJson)
            if (item is String) item,
      ],
      accentColour: json['accentColour'] as String?,
      highlightFill: json['highlightFill'] as String?,
      gradientEndColour: json['gradientEndColour'] as String?,
      outlineInner: asInt('outlineInner'),
      glow: asInt('glow'),
      letterSpacing: asDouble('letterSpacing'),
      lineHeight: asDouble('lineHeight', 1.2),
      cornerRadius: asDouble('cornerRadius'),
      padding: paddingOf(),
    );
    style.assertSafeArea();
    if (style.fontSize <= 0 ||
        style.playResX <= 0 ||
        style.playResY <= 0 ||
        style.minContrast + 1e-9 < 4.5) {
      throw StudioException(prefabManifestInvalid, style.id);
    }
    return style;
  }

  /// Same inset rule as CaptionSafeAreaAdmission: layout stays inside
  /// the inner rectangle defined by [safeAreaInsets].
  void assertSafeArea() {
    final insets = safeAreaInsets;
    final layout = layoutNormalized;
    if (insets.length != 4 ||
        layout.length != 4 ||
        insets.any((value) => !value.isFinite || value < 0 || value > 1) ||
        insets[0] + insets[2] >= 1 ||
        insets[1] + insets[3] >= 1 ||
        layout[0] >= layout[2] ||
        layout[1] >= layout[3]) {
      throw StudioException(prefabSafeAreaViolation, id);
    }
    final left = insets[0];
    final top = insets[1];
    final right = 1 - insets[2];
    final bottom = 1 - insets[3];
    if (layout[0] < left ||
        layout[1] < top ||
        layout[2] > right ||
        layout[3] > bottom) {
      throw StudioException(prefabSafeAreaViolation, id);
    }
  }
}

final class CaptionStylePack {
  CaptionStylePack({required this.schema, required List<CaptionStylePreset> styles})
    : styles = List.unmodifiable(styles);

  final String schema;
  final List<CaptionStylePreset> styles;
  bool get fontFilesEmbedded => false;
  bool get admitsTimelineStyleFields => false;

  factory CaptionStylePack.parse(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const StudioException(prefabManifestInvalid, 'captions');
    }
    if (decoded['fontFilesEmbedded'] == true ||
        decoded['admitsTimelineStyleFields'] == true) {
      throw const StudioException(prefabLicenseInvalid, 'captions');
    }
    final items = decoded['styles'];
    if (items is! List || items.isEmpty) {
      throw const StudioException(prefabManifestInvalid, 'styles');
    }
    return CaptionStylePack(
      schema: decoded['schema'] as String? ?? '',
      styles: [
        for (final item in items)
          CaptionStylePreset.fromJson(Map<String, Object?>.from(item as Map)),
      ],
    );
  }
}
