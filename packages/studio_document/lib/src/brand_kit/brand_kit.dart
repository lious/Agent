/// Brand-kit profile specification and compliance audit engine
/// (Increment 16.04).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`.
library;

import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'brand_kit_profile.dart';
part 'brand_compliance_auditor.dart';

/// Schema id written into brand-kit documents (Increment 16.04).
const String brandKitSchemaVersion = 'studio.brandKit.v1';

/// Default WCAG 2.1 AA contrast threshold for body text.
const double brandKitDefaultMinContrastRatio = 4.5;

/// Stable error / rule codes for the brand-kit engine.
abstract final class BrandKitCodes {
  static const invalidId = 'BRAND_KIT_INVALID_ID';
  static const invalidHex = 'BRAND_KIT_INVALID_HEX';
  static const invalidPalette = 'BRAND_KIT_INVALID_PALETTE';
  static const invalidTypography = 'BRAND_KIT_INVALID_TYPOGRAPHY';
  static const invalidWatermark = 'BRAND_KIT_INVALID_WATERMARK';
  static const invalidBumper = 'BRAND_KIT_INVALID_BUMPER';
  static const invalidContrast = 'BRAND_KIT_INVALID_CONTRAST';
  static const invalidStructure = 'BRAND_KIT_INVALID_STRUCTURE';
  static const invalidUsage = 'BRAND_KIT_INVALID_USAGE';
  static const selfCheckFailed = 'BRAND_KIT_SELF_CHECK_FAILED';

  static const colorDeviation = 'BRAND_COLOR_DEVIATION';
  static const colorPaletteOk = 'BRAND_COLOR_PALETTE_OK';
  static const contrastInsufficient = 'BRAND_CONTRAST_INSUFFICIENT';
  static const contrastOk = 'BRAND_CONTRAST_OK';
  static const fontUnauthorized = 'BRAND_FONT_UNAUTHORIZED';
  static const fontOk = 'BRAND_FONT_OK';
  static const watermarkOutOfSafeArea = 'BRAND_WATERMARK_OUT_OF_SAFE_AREA';
  static const watermarkSizeOutOfRange = 'BRAND_WATERMARK_SIZE_OUT_OF_RANGE';
  static const watermarkOpacityExceeded = 'BRAND_WATERMARK_OPACITY_EXCEEDED';
  static const watermarkAnchorUnauthorized =
      'BRAND_WATERMARK_ANCHOR_UNAUTHORIZED';
  static const watermarkOk = 'BRAND_WATERMARK_OK';
  static const introDurationExceeded = 'BRAND_INTRO_DURATION_EXCEEDED';
  static const outroDurationExceeded = 'BRAND_OUTRO_DURATION_EXCEEDED';
  static const introDurationBelowMin = 'BRAND_INTRO_DURATION_BELOW_MIN';
  static const outroDurationBelowMin = 'BRAND_OUTRO_DURATION_BELOW_MIN';
  static const bumperOk = 'BRAND_BUMPER_OK';
}

/// Deterministic brand-kit failure with a stable [code].
final class BrandKitException implements Exception {
  const BrandKitException(this.code, {this.path = '', this.message = ''});

  final String code;
  final String path;
  final String message;

  @override
  String toString() {
    final buf = StringBuffer(code);
    if (path.isNotEmpty) buf.write(' at $path');
    if (message.isNotEmpty) buf.write(': $message');
    return buf.toString();
  }
}

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$');
final _hex6Pattern = RegExp(r'^#([0-9A-Fa-f]{6})$');
final _hex8Pattern = RegExp(r'^#([0-9A-Fa-f]{8})$');

const _maxPaletteExtras = 64;
const _maxFontFamilies = 64;
const _maxUsageColors = 256;
const _maxUsageFonts = 64;
const _maxContrastPairs = 256;
const _maxTextChars = 1024;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw BrandKitException(
    BrandKitCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw BrandKitException(
        BrandKitCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw BrandKitException(
    BrandKitCodes.invalidStructure,
    path: field,
    message: 'expected an integer, got $value',
  );
}

int? _asIntOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asInt(value, field: field);
}

double _asDouble(Object? value, {double? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: 'missing number',
    );
  }
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  if (value is String && value.trim().isNotEmpty) {
    return double.parse(value.trim());
  }
  throw BrandKitException(
    BrandKitCodes.invalidStructure,
    path: field,
    message: 'expected a number, got $value',
  );
}

double? _asDoubleOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asDouble(value, field: field);
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: 'missing string',
    );
  }
  if (value is String) return value;
  return value.toString();
}

String? _asStringOrNull(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

String? _emptyToNull(String? value) {
  if (value == null) return null;
  return value.isEmpty ? null : value;
}

List<String> _asStringList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw BrandKitException(
          BrandKitCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw BrandKitException(
          BrandKitCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw BrandKitException(
      BrandKitCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegativeInt(int value, {required String field}) {
  if (value < 0) {
    throw BrandKitException(
      BrandKitCodes.invalidUsage,
      path: field,
      message: '$field must be >= 0',
    );
  }
}

void _validateFinitePositive(double value, {required String field}) {
  if (!value.isFinite || value <= 0) {
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: '$field must be a finite number > 0, got $value',
    );
  }
}

void _validateText(String value, {required String field}) {
  if (value.contains('\u0000') || value.length > _maxTextChars) {
    throw BrandKitException(
      BrandKitCodes.invalidStructure,
      path: field,
      message: '$field is empty-illegal or exceeds $_maxTextChars characters',
    );
  }
}

String _normalizeFontKey(String family) => family.trim().toLowerCase();

/// Normalize a legal brand hex into uppercase `#RRGGBB`.
///
/// Accepts `#RRGGBB` and `#RRGGBBAA` (alpha is discarded). Any other
/// spelling is rejected.
String normalizeBrandHex(String raw, {String field = 'hex'}) {
  final trimmed = raw.trim();
  final match6 = _hex6Pattern.firstMatch(trimmed);
  if (match6 != null) {
    return '#${match6.group(1)!.toUpperCase()}';
  }
  final match8 = _hex8Pattern.firstMatch(trimmed);
  if (match8 != null) {
    return '#${match8.group(1)!.substring(0, 6).toUpperCase()}';
  }
  throw BrandKitException(
    BrandKitCodes.invalidHex,
    path: field,
    message: 'expected #RRGGBB or #RRGGBBAA, got "$raw"',
  );
}

/// Immutable sRGB triplet parsed from a normalized brand hex.
final class BrandRgb {
  BrandRgb._(this.r, this.g, this.b, this.hex);

  factory BrandRgb.parse(String raw, {String field = 'hex'}) {
    final hex = normalizeBrandHex(raw, field: field);
    final value = int.parse(hex.substring(1), radix: 16);
    return BrandRgb._(
      (value >> 16) & 0xff,
      (value >> 8) & 0xff,
      value & 0xff,
      hex,
    );
  }

  /// Channel values in 0–255 inclusive; [hex] is uppercase `#RRGGBB`.
  final int r, g, b;
  final String hex;

  /// Euclidean distance in 8-bit RGB space.
  double euclideanDistance(BrandRgb other) {
    final dr = r - other.r;
    final dg = g - other.g;
    final db = b - other.b;
    return math.sqrt(dr * dr + dg * dg + db * db);
  }

  @override
  bool operator ==(Object other) => other is BrandRgb && other.hex == hex;

  @override
  int get hashCode => hex.hashCode;

  @override
  String toString() => hex;
}

/// WCAG 2.1 relative-luminance and contrast-ratio helpers.
final class BrandContrast {
  static const minimumAa = brandKitDefaultMinContrastRatio;

  /// Relative luminance in 0–1, using the sRGB transfer and Rec. 709
  /// weights from WCAG 2.1 § relative luminance.
  static double relativeLuminance(BrandRgb color) {
    double lin(int channel) {
      final v = channel.clamp(0, 255) / 255.0;
      return v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * lin(color.r) +
        0.7152 * lin(color.g) +
        0.0722 * lin(color.b);
  }

  /// Contrast ratio of two hex colors, always ≥ 1.
  static double contrastRatio(String hexA, String hexB) {
    final a = BrandRgb.parse(hexA, field: 'hexA');
    final b = BrandRgb.parse(hexB, field: 'hexB');
    return ratio(a, b);
  }

  static double ratio(BrandRgb a, BrandRgb b) {
    final l1 = relativeLuminance(a);
    final l2 = relativeLuminance(b);
    final hi = l1 > l2 ? l1 : l2;
    final lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }
}

/// Normalized safe-zone insets `[left, top, right, bottom]`, each in `[0, 0.5)`.
final class BrandSafeInsets {
  BrandSafeInsets({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  }) {
    _validate();
  }

  factory BrandSafeInsets.uniform(double inset) =>
      BrandSafeInsets(left: inset, top: inset, right: inset, bottom: inset);

  factory BrandSafeInsets.fromJson(
    Map<Object?, Object?> json, {
    String field = 'safeInsets',
  }) {
    final map = _asStringKeyed(json);
    return BrandSafeInsets(
      left: _asDouble(map['left'], field: '$field.left'),
      top: _asDouble(map['top'], field: '$field.top'),
      right: _asDouble(map['right'], field: '$field.right'),
      bottom: _asDouble(map['bottom'], field: '$field.bottom'),
    );
  }

  final double left, top, right, bottom;

  double get contentMinX => left;
  double get contentMinY => top;
  double get contentMaxX => 1 - right;
  double get contentMaxY => 1 - bottom;
  double get contentWidth => contentMaxX - contentMinX;
  double get contentHeight => contentMaxY - contentMinY;

  void _validate() {
    bool ok(double value) => value.isFinite && value >= 0 && value < 0.5;
    if (!ok(left) ||
        !ok(top) ||
        !ok(right) ||
        !ok(bottom) ||
        contentWidth <= 0 ||
        contentHeight <= 0) {
      throw BrandKitException(
        BrandKitCodes.invalidWatermark,
        path: 'safeInsets',
        message: 'insets must be finite in [0, 0.5) and leave a positive content area',
      );
    }
  }

  /// Whether the normalized rectangle sits fully inside this safe area.
  bool containsRect(BrandNormalizedRect rect) {
    const epsilon = 1e-12;
    return rect.x + epsilon >= contentMinX &&
        rect.y + epsilon >= contentMinY &&
        rect.right - epsilon <= contentMaxX &&
        rect.bottom - epsilon <= contentMaxY;
  }

  Map<String, Object?> toJson() => {
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandSafeInsets && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Axis-aligned rectangle in normalized image coordinates (`x,y` = top-left).
final class BrandNormalizedRect {
  BrandNormalizedRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  }) {
    if (!x.isFinite ||
        !y.isFinite ||
        !width.isFinite ||
        !height.isFinite ||
        width < 0 ||
        height < 0) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'rect',
        message: 'rect channels must be finite and width/height must be >= 0',
      );
    }
  }

  factory BrandNormalizedRect.fromJson(
    Map<Object?, Object?> json, {
    String field = 'rect',
  }) {
    final map = _asStringKeyed(json);
    return BrandNormalizedRect(
      x: _asDouble(map['x'], field: '$field.x'),
      y: _asDouble(map['y'], field: '$field.y'),
      width: _asDouble(map['width'], field: '$field.width'),
      height: _asDouble(map['height'], field: '$field.height'),
    );
  }

  final double x, y, width, height;
  double get right => x + width;
  double get bottom => y + height;

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandNormalizedRect && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Allowed logo / watermark anchors.
enum BrandWatermarkAnchor {
  topLeft,
  topCenter,
  topRight,
  centerLeft,
  center,
  centerRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

BrandWatermarkAnchor _parseAnchor(Object? value, {required String field}) {
  final name = _asString(value, field: field);
  for (final anchor in BrandWatermarkAnchor.values) {
    if (anchor.name == name) return anchor;
  }
  throw BrandKitException(
    BrandKitCodes.invalidWatermark,
    path: field,
    message: 'unknown watermark anchor "$name"',
  );
}

/// Place a width×height box against [anchor] inside [insets].
BrandNormalizedRect placeWatermarkRect({
  required BrandWatermarkAnchor anchor,
  required double width,
  required double height,
  required BrandSafeInsets insets,
}) {
  final minX = insets.contentMinX;
  final minY = insets.contentMinY;
  final maxX = insets.contentMaxX;
  final maxY = insets.contentMaxY;
  final availW = insets.contentWidth;
  final availH = insets.contentHeight;
  final w = math.min(width, availW);
  final h = math.min(height, availH);

  double x;
  double y;
  switch (anchor) {
    case BrandWatermarkAnchor.topLeft:
      x = minX;
      y = minY;
    case BrandWatermarkAnchor.topCenter:
      x = minX + (availW - w) / 2;
      y = minY;
    case BrandWatermarkAnchor.topRight:
      x = maxX - w;
      y = minY;
    case BrandWatermarkAnchor.centerLeft:
      x = minX;
      y = minY + (availH - h) / 2;
    case BrandWatermarkAnchor.center:
      x = minX + (availW - w) / 2;
      y = minY + (availH - h) / 2;
    case BrandWatermarkAnchor.centerRight:
      x = maxX - w;
      y = minY + (availH - h) / 2;
    case BrandWatermarkAnchor.bottomLeft:
      x = minX;
      y = maxY - h;
    case BrandWatermarkAnchor.bottomCenter:
      x = minX + (availW - w) / 2;
      y = maxY - h;
    case BrandWatermarkAnchor.bottomRight:
      x = maxX - w;
      y = maxY - h;
  }
  return BrandNormalizedRect(x: x, y: y, width: w, height: h);
}

/// Clamp [rect] into [insets], optionally bounding width to `[minWidth, maxWidth]`.
BrandNormalizedRect clampRectToSafeArea(
  BrandNormalizedRect rect,
  BrandSafeInsets insets, {
  double? minWidth,
  double? maxWidth,
}) {
  final availW = insets.contentWidth;
  final availH = insets.contentHeight;
  var w = rect.width;
  var h = rect.height;
  if (maxWidth != null) w = math.min(w, maxWidth);
  if (minWidth != null) w = math.max(w, minWidth);
  w = w.clamp(0.0, availW).toDouble();
  h = h.clamp(0.0, availH).toDouble();
  final x = rect.x.clamp(insets.contentMinX, insets.contentMaxX - w).toDouble();
  final y = rect.y.clamp(insets.contentMinY, insets.contentMaxY - h).toDouble();
  return BrandNormalizedRect(x: x, y: y, width: w, height: h);
}
