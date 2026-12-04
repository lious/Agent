/// 8-bit RGB color used by letterbox / pillarbox pads.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'social_fit_exceptions.dart';
import 'social_fit_json.dart';

/// Immutable 8-bit RGB triple. Channels are integers in `[0, 255]`.
///
/// JSON keys are `b`, `g`, `r` in lexicographic order. Web-safe: no
/// `dart:io`.
final class SocialFitRgb {
  /// Creates a color after validating each channel.
  factory SocialFitRgb({required int r, required int g, required int b}) {
    return SocialFitRgb._(
      r: _requireChannel(r, 'r'),
      g: _requireChannel(g, 'g'),
      b: _requireChannel(b, 'b'),
    );
  }

  /// Creates a color from a `0xRRGGBB` integer (the top 8 bits must be 0).
  factory SocialFitRgb.fromHex(int hexRrggbb) {
    if (hexRrggbb < 0 || hexRrggbb > 0xFFFFFF) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        'hexRrggbb must be in [0, 0xFFFFFF], got $hexRrggbb',
      );
    }
    return SocialFitRgb(
      r: (hexRrggbb >> 16) & 0xFF,
      g: (hexRrggbb >> 8) & 0xFF,
      b: hexRrggbb & 0xFF,
    );
  }

  const SocialFitRgb._({required this.r, required this.g, required this.b});

  /// Default pad color (opaque black).
  static const black = SocialFitRgb._(r: 0, g: 0, b: 0);

  /// Red channel, 0–255.
  final int r;

  /// Green channel, 0–255.
  final int g;

  /// Blue channel, 0–255.
  final int b;

  /// Packed `0xRRGGBB` integer.
  int get hexRrggbb => (r << 16) | (g << 8) | b;

  /// FFmpeg `pad` color literal such as `0x000000`.
  String get ffmpegColor {
    final hex = hexRrggbb.toRadixString(16).padLeft(6, '0').toUpperCase();
    return '0x$hex';
  }

  /// Canonical JSON object (`b`, `g`, `r`).
  Map<String, dynamic> toJson() => {'b': b, 'g': g, 'r': r};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a color from canonical or caller-supplied JSON.
  factory SocialFitRgb.fromJson(Object? json, [String name = 'color']) {
    final object = requireObject(json, name);
    return SocialFitRgb(
      r: _requireChannel(requireInt(requireField(object, 'r'), '$name.r'), 'r'),
      g: _requireChannel(requireInt(requireField(object, 'g'), '$name.g'), 'g'),
      b: _requireChannel(requireInt(requireField(object, 'b'), '$name.b'), 'b'),
    );
  }

  static int _requireChannel(int value, String name) {
    if (value < 0 || value > 255) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        'channel $name must be in [0, 255], got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'SocialFitRgb($ffmpegColor)';
}
