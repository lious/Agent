/// sRGB colors and WCAG 2.1 contrast for thumbnail typography.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'thumbnail_exceptions.dart';
import 'thumbnail_json.dart';

/// 8-bit sRGB color used by the thumbnail composer.
///
/// Channels [r], [g], and [b] are integers in `[0, 255]`. Hex
/// serialization is the uppercase `#RRGGBB` form. Relative luminance
/// and contrast follow WCAG 2.1.
final class ThumbnailRgbColor {
  /// Creates a color after validating each channel.
  factory ThumbnailRgbColor({required int r, required int g, required int b}) {
    return ThumbnailRgbColor._(
      r: _requireChannel(r, 'r'),
      g: _requireChannel(g, 'g'),
      b: _requireChannel(b, 'b'),
    );
  }

  /// Parses an `#RRGGBB`, `RRGGBB`, or `0xRRGGBB` string (any case).
  factory ThumbnailRgbColor.fromHex(String hex) {
    final cleaned = hex.trim().replaceFirst(RegExp(r'^(#|0x)'), '');
    if (cleaned.length != 6 || !_hex6.hasMatch(cleaned)) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'Invalid hex color: $hex',
      );
    }
    final value = int.parse(cleaned, radix: 16);
    return ThumbnailRgbColor(
      r: (value >> 16) & 0xff,
      g: (value >> 8) & 0xff,
      b: value & 0xff,
    );
  }

  const ThumbnailRgbColor._({required this.r, required this.g, required this.b});

  static final _hex6 = RegExp(r'^[0-9A-Fa-f]{6}$');

  /// Opaque black `#000000`.
  static const black = ThumbnailRgbColor._(r: 0, g: 0, b: 0);

  /// Opaque white `#FFFFFF`.
  static const white = ThumbnailRgbColor._(r: 255, g: 255, b: 255);

  /// Red channel, in `[0, 255]`.
  final int r;

  /// Green channel, in `[0, 255]`.
  final int g;

  /// Blue channel, in `[0, 255]`.
  final int b;

  /// Uppercase `#RRGGBB` serialization.
  String toHex() {
    String byte(int channel) =>
        channel.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '#${byte(r)}${byte(g)}${byte(b)}';
  }

  /// WCAG 2.1 relative luminance in `[0.0, 1.0]`.
  ///
  /// Uses the sRGB transfer: `C <= 0.04045 ? C/12.92 : ((C+0.055)/1.055)^2.4`,
  /// then `L = 0.2126 R + 0.7152 G + 0.0722 B`.
  double get relativeLuminance {
    double linear(int channel) {
      final value = channel / 255.0;
      if (value <= 0.04045) {
        return value / 12.92;
      }
      return math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    }

    final luminance =
        0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b);
    return clampRange(luminance, 'relativeLuminance', 0.0, 1.0);
  }

  /// WCAG 2.1 contrast ratio against [other]:
  /// `(L1 + 0.05) / (L2 + 0.05)` with `L1 >= L2`, in `[1.0, 21.0]`.
  ///
  /// Identical colors yield `1.0`. Black vs white yields `21.0`.
  double contrastRatio(ThumbnailRgbColor other) {
    final first = relativeLuminance;
    final second = other.relativeLuminance;
    final lighter = first > second ? first : second;
    final darker = first > second ? second : first;
    final ratio = (lighter + 0.05) / (darker + 0.05);
    return clampRange(ratio, 'contrastRatio', 1.0, 21.0);
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {'b': b, 'g': g, 'hex': toHex(), 'r': r};

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a color object (`hex` and/or `r,g,b`). When both are
  /// present they must agree.
  factory ThumbnailRgbColor.fromJson(Object? json) {
    if (json is String) {
      return ThumbnailRgbColor.fromHex(json);
    }
    final map = requireObject(json, 'color');
    final hexRaw = optionalField(map, 'hex');
    ThumbnailRgbColor? fromHex;
    if (hexRaw != null) {
      fromHex = ThumbnailRgbColor.fromHex(requireString(hexRaw, 'hex'));
    }
    if (map.containsKey('r') || map.containsKey('g') || map.containsKey('b')) {
      final color = ThumbnailRgbColor(
        r: requireInt(requireField(map, 'r'), 'r'),
        g: requireInt(requireField(map, 'g'), 'g'),
        b: requireInt(requireField(map, 'b'), 'b'),
      );
      if (fromHex != null && fromHex != color) {
        throw ThumbnailComposerException(
          ThumbnailComposerErrorCode.invalidField,
          'hex ${fromHex.toHex()} does not match r,g,b '
          '${color.r},${color.g},${color.b}',
        );
      }
      return color;
    }
    if (fromHex != null) {
      return fromHex;
    }
    throw const ThumbnailComposerException(
      ThumbnailComposerErrorCode.missingField,
      'Color requires "hex" or "r","g","b"',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailRgbColor &&
      other.r == r &&
      other.g == g &&
      other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'ThumbnailRgbColor(${toHex()})';
}

int _requireChannel(int value, String name) {
  if (value < 0 || value > 255) {
    throw ThumbnailComposerException(
      ThumbnailComposerErrorCode.invalidField,
      '$name must be in [0, 255], got $value',
    );
  }
  return value;
}
