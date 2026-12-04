/// Built-in and custom chroma-key / despill presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'chroma_key_color.dart';
import 'chroma_key_enums.dart';
import 'chroma_key_exceptions.dart';
import 'chroma_key_json.dart';

/// Inclusive lower bound for [ChromaKeyPreset.similarity].
///
/// FFmpeg accepts down to `1e-5`; this planner tightens the floor to
/// `0.0001` so filter-graph numbers stay four-decimal and legal.
const double chromaKeyMinSimilarity = 0.0001;

/// Inclusive upper bound for [ChromaKeyPreset.similarity].
const double chromaKeyMaxSimilarity = 1.0;

/// Inclusive lower bound for blend, edge shrink and despill strength.
const double chromaKeyUnitMin = 0.0;

/// Inclusive upper bound for blend, edge shrink and despill strength.
const double chromaKeyUnitMax = 1.0;

/// Pixel scale applied to [ChromaKeyPreset.edgeShrink] (`0..1` → `0..8`).
const int chromaKeyEdgeShrinkPixelScale = 8;

/// Immutable chroma-key settings: screen color, similarity, blend,
/// edge shrink (choke) and despill strength.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [studioGreen] / `studio_green`: standard green screen
/// - [studioBlue] / `studio_blue`: standard blue screen
/// - [unevenGreen] / `uneven_green`: wider similarity, stronger choke
///   and despill for uneven lighting
/// - [hairEdgeSafe] / `hair_edge_safe`: higher (softer) blend so fine
///   hair is less likely to be cut out of the matte
///
/// `NaN` / `Infinity` are rejected and `-0.0` is folded to `0.0`.
/// Web-safe: no `dart:io`.
final class ChromaKeyPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory ChromaKeyPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required ChromaKeyScreenKind screenKind,
    required ChromaKeyRgb screenColor,
    required double similarity,
    required double blend,
    required double edgeShrink,
    required double despillStrength,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    return ChromaKeyPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      screenKind: screenKind,
      screenColor: screenColor,
      similarity: requireRange(
        similarity,
        'similarity',
        chromaKeyMinSimilarity,
        chromaKeyMaxSimilarity,
      ),
      blend: requireRange(blend, 'blend', chromaKeyUnitMin, chromaKeyUnitMax),
      edgeShrink: requireRange(
        edgeShrink,
        'edgeShrink',
        chromaKeyUnitMin,
        chromaKeyUnitMax,
      ),
      despillStrength: requireRange(
        despillStrength,
        'despillStrength',
        chromaKeyUnitMin,
        chromaKeyUnitMax,
      ),
    );
  }

  const ChromaKeyPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.screenKind,
    required this.screenColor,
    required this.similarity,
    required this.blend,
    required this.edgeShrink,
    required this.despillStrength,
  });

  /// Standard studio green screen (`0x00FF00`).
  static const studioGreen = ChromaKeyPreset._(
    id: studioGreenId,
    nameEn: 'Studio Green',
    nameZh: '标准绿幕',
    screenKind: ChromaKeyScreenKind.green,
    screenColor: ChromaKeyRgb.studioGreen,
    similarity: 0.30,
    blend: 0.10,
    edgeShrink: 0.25,
    despillStrength: 0.45,
  );

  /// Standard studio blue screen (`0x0000FF`).
  static const studioBlue = ChromaKeyPreset._(
    id: studioBlueId,
    nameEn: 'Studio Blue',
    nameZh: '标准蓝幕',
    screenKind: ChromaKeyScreenKind.blue,
    screenColor: ChromaKeyRgb.studioBlue,
    similarity: 0.30,
    blend: 0.10,
    edgeShrink: 0.25,
    despillStrength: 0.45,
  );

  /// Uneven / poorly lit green screen: wider key, stronger choke and
  /// despill.
  static const unevenGreen = ChromaKeyPreset._(
    id: unevenGreenId,
    nameEn: 'Uneven Green',
    nameZh: '不均匀绿幕',
    screenKind: ChromaKeyScreenKind.green,
    screenColor: ChromaKeyRgb.studioGreen,
    similarity: 0.50,
    blend: 0.12,
    edgeShrink: 0.55,
    despillStrength: 0.75,
  );

  /// Softer blend and milder choke so fine hair is less likely to be
  /// bitten out of the matte.
  static const hairEdgeSafe = ChromaKeyPreset._(
    id: hairEdgeSafeId,
    nameEn: 'Hair Edge Safe',
    nameZh: '发丝安全',
    screenKind: ChromaKeyScreenKind.green,
    screenColor: ChromaKeyRgb.studioGreen,
    similarity: 0.22,
    blend: 0.28,
    edgeShrink: 0.10,
    despillStrength: 0.40,
  );

  /// Wire id for [studioGreen].
  static const studioGreenId = 'studio_green';

  /// Wire id for [studioBlue].
  static const studioBlueId = 'studio_blue';

  /// Wire id for [unevenGreen].
  static const unevenGreenId = 'uneven_green';

  /// Wire id for [hairEdgeSafe].
  static const hairEdgeSafeId = 'hair_edge_safe';

  /// Built-in presets in documented order.
  static const List<ChromaKeyPreset> builtInPresets = [
    studioGreen,
    studioBlue,
    unevenGreen,
    hairEdgeSafe,
  ];

  /// Looks up a built-in preset by [id] (trimmed). Throws
  /// [ChromaKeyErrorCode.unknownPreset] when the id is not built in,
  /// or [ChromaKeyErrorCode.invalidField] when [id] is empty.
  static ChromaKeyPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw ChromaKeyException(
      ChromaKeyErrorCode.unknownPreset,
      'Unknown chroma-key preset: $trimmed',
    );
  }

  /// Stable non-empty identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Screen-color family.
  final ChromaKeyScreenKind screenKind;

  /// Key color in 8-bit RGB.
  final ChromaKeyRgb screenColor;

  /// FFmpeg `similarity` in [[chromaKeyMinSimilarity], [chromaKeyMaxSimilarity]].
  final double similarity;

  /// FFmpeg `blend` in `[0.0, 1.0]`. Higher is a softer edge.
  final double blend;

  /// Matte choke strength in `[0.0, 1.0]`, mapped to
  /// `0..[chromaKeyEdgeShrinkPixelScale]` erosion iterations.
  final double edgeShrink;

  /// Spill-suppression strength in `[0.0, 1.0]`. `0` omits the despill
  /// chain.
  final double despillStrength;

  /// Integer choke radius in pixels derived from [edgeShrink].
  int get edgeShrinkPixels {
    final scaled = (edgeShrink * chromaKeyEdgeShrinkPixelScale).round();
    if (scaled <= 0) {
      return 0;
    }
    if (scaled >= chromaKeyEdgeShrinkPixelScale) {
      return chromaKeyEdgeShrinkPixelScale;
    }
    return scaled;
  }

  /// Despill family implied by [screenKind] or, for custom colors, by
  /// which of G or B dominates.
  ChromaKeyDespillType get despillType {
    switch (screenKind) {
      case ChromaKeyScreenKind.green:
        return ChromaKeyDespillType.green;
      case ChromaKeyScreenKind.blue:
        return ChromaKeyDespillType.blue;
      case ChromaKeyScreenKind.custom:
        return screenColor.g >= screenColor.b
            ? ChromaKeyDespillType.green
            : ChromaKeyDespillType.blue;
    }
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'blend': blend,
    'despillStrength': despillStrength,
    'edgeShrink': edgeShrink,
    'id': id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'screenColor': screenColor.toJson(),
    'screenKind': screenKind.id,
    'similarity': similarity,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset (built-in or custom) from JSON.
  factory ChromaKeyPreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    return ChromaKeyPreset(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      screenKind: ChromaKeyScreenKind.fromId(
        requireNonEmptyString(
          requireField(object, 'screenKind'),
          '$name.screenKind',
        ),
      ),
      screenColor: ChromaKeyRgb.fromJson(
        requireField(object, 'screenColor'),
        '$name.screenColor',
      ),
      similarity: requireFinite(
        requireField(object, 'similarity'),
        '$name.similarity',
      ),
      blend: requireFinite(requireField(object, 'blend'), '$name.blend'),
      edgeShrink: requireFinite(
        requireField(object, 'edgeShrink'),
        '$name.edgeShrink',
      ),
      despillStrength: requireFinite(
        requireField(object, 'despillStrength'),
        '$name.despillStrength',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromaKeyPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.screenKind == screenKind &&
      other.screenColor == screenColor &&
      other.similarity == similarity &&
      other.blend == blend &&
      other.edgeShrink == edgeShrink &&
      other.despillStrength == despillStrength;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    screenKind,
    screenColor,
    similarity,
    blend,
    edgeShrink,
    despillStrength,
  );
}
