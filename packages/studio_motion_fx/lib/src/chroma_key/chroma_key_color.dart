/// 8-bit RGB color used as a key or solid replacement.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'chroma_key_exceptions.dart';
import 'chroma_key_json.dart';

/// Immutable 8-bit RGB triple. Channels are integers in `[0, 255]`.
///
/// JSON keys are `b`, `g`, `r` in lexicographic order. Web-safe: no
/// `dart:io`.
final class ChromaKeyRgb {
  /// Creates a color after validating each channel.
  factory ChromaKeyRgb({required int r, required int g, required int b}) {
    return ChromaKeyRgb._(
      r: _requireChannel(r, 'r'),
      g: _requireChannel(g, 'g'),
      b: _requireChannel(b, 'b'),
    );
  }

  /// Creates a color from a `0xRRGGBB` integer (the top 8 bits must be 0).
  factory ChromaKeyRgb.fromHex(int hexRrggbb) {
    if (hexRrggbb < 0 || hexRrggbb > 0xFFFFFF) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'hexRrggbb must be in [0, 0xFFFFFF], got $hexRrggbb',
      );
    }
    return ChromaKeyRgb(
      r: (hexRrggbb >> 16) & 0xFF,
      g: (hexRrggbb >> 8) & 0xFF,
      b: hexRrggbb & 0xFF,
    );
  }

  const ChromaKeyRgb._({required this.r, required this.g, required this.b});

  /// Studio-primary green (`0x00FF00`).
  static const studioGreen = ChromaKeyRgb._(r: 0, g: 255, b: 0);

  /// Studio-primary blue (`0x0000FF`).
  static const studioBlue = ChromaKeyRgb._(r: 0, g: 0, b: 255);

  /// Default solid replacement (deep indigo `0x2040C0`).
  static const defaultReplacement = ChromaKeyRgb._(r: 32, g: 64, b: 192);

  /// Red channel, 0–255.
  final int r;

  /// Green channel, 0–255.
  final int g;

  /// Blue channel, 0–255.
  final int b;

  /// Packed `0xRRGGBB` integer.
  int get hexRrggbb => (r << 16) | (g << 8) | b;

  /// FFmpeg color literal such as `0x00FF00`.
  String get ffmpegColor {
    final hex = hexRrggbb.toRadixString(16).padLeft(6, '0').toUpperCase();
    return '0x$hex';
  }

  /// Whether this color is clearly a green screen (G dominates R and B).
  bool get isGreenDominant => g >= r + 40 && g >= b + 40;

  /// Whether this color is clearly a blue screen (B dominates R and G).
  bool get isBlueDominant => b >= r + 40 && b >= g + 40;

  /// Canonical JSON object (`b`, `g`, `r`).
  Map<String, dynamic> toJson() => {'b': b, 'g': g, 'r': r};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a color from canonical or caller-supplied JSON.
  factory ChromaKeyRgb.fromJson(Object? json, [String name = 'color']) {
    final object = requireObject(json, name);
    return ChromaKeyRgb(
      r: _requireChannel(requireInt(requireField(object, 'r'), '$name.r'), 'r'),
      g: _requireChannel(requireInt(requireField(object, 'g'), '$name.g'), 'g'),
      b: _requireChannel(requireInt(requireField(object, 'b'), '$name.b'), 'b'),
    );
  }

  static int _requireChannel(int value, String name) {
    if (value < 0 || value > 255) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'channel $name must be in [0, 255], got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is ChromaKeyRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'ChromaKeyRgb($ffmpegColor)';
}
