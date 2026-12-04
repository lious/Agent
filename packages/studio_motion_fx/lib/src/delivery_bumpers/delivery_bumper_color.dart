/// 8-bit RGB color used by Brand Kit plates, bars and type.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'delivery_bumper_exceptions.dart';
import 'delivery_bumper_json.dart';

/// Immutable 8-bit RGB triple. Channels are integers in `[0, 255]`.
///
/// JSON keys are `b`, `g`, `r` in lexicographic order. Web-safe: no
/// `dart:io`.
final class DeliveryBumperRgb {
  /// Creates a color after validating each channel.
  factory DeliveryBumperRgb({required int r, required int g, required int b}) {
    return DeliveryBumperRgb._(
      r: _requireChannel(r, 'r'),
      g: _requireChannel(g, 'g'),
      b: _requireChannel(b, 'b'),
    );
  }

  /// Creates a color from a `0xRRGGBB` integer (the top 8 bits must be 0).
  factory DeliveryBumperRgb.fromHex(int hexRrggbb) {
    if (hexRrggbb < 0 || hexRrggbb > 0xFFFFFF) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'hexRrggbb must be in [0, 0xFFFFFF], got $hexRrggbb',
      );
    }
    return DeliveryBumperRgb(
      r: (hexRrggbb >> 16) & 0xFF,
      g: (hexRrggbb >> 8) & 0xFF,
      b: hexRrggbb & 0xFF,
    );
  }

  const DeliveryBumperRgb._({required this.r, required this.g, required this.b});

  /// Default Brand Kit primary (`0xE63946`).
  static const defaultPrimary = DeliveryBumperRgb._(r: 230, g: 57, b: 70);

  /// Default Brand Kit accent (`0x457B9D`).
  static const defaultAccent = DeliveryBumperRgb._(r: 69, g: 123, b: 157);

  /// Default Brand Kit plate (`0x1D3557`).
  static const defaultBackground = DeliveryBumperRgb._(r: 29, g: 53, b: 87);

  /// Default Brand Kit type (`0xF1FAEE`).
  static const defaultText = DeliveryBumperRgb._(r: 241, g: 250, b: 238);

  /// Red channel, 0–255.
  final int r;

  /// Green channel, 0–255.
  final int g;

  /// Blue channel, 0–255.
  final int b;

  /// Packed `0xRRGGBB` integer.
  int get hexRrggbb => (r << 16) | (g << 8) | b;

  /// FFmpeg / drawbox color literal such as `0xE63946`.
  String get ffmpegColor {
    final hex = hexRrggbb.toRadixString(16).padLeft(6, '0').toUpperCase();
    return '0x$hex';
  }

  /// ASS `&HAABBGGRR` primary colour (opaque).
  String get assColour {
    final bgr = (b << 16) | (g << 8) | r;
    final hex = bgr.toRadixString(16).padLeft(6, '0').toUpperCase();
    return '&H00$hex';
  }

  /// Canonical JSON object (`b`, `g`, `r`).
  Map<String, dynamic> toJson() => {'b': b, 'g': g, 'r': r};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a color from canonical or caller-supplied JSON.
  factory DeliveryBumperRgb.fromJson(Object? json, [String name = 'color']) {
    final object = requireObject(json, name);
    return DeliveryBumperRgb(
      r: _requireChannel(requireInt(requireField(object, 'r'), '$name.r'), 'r'),
      g: _requireChannel(requireInt(requireField(object, 'g'), '$name.g'), 'g'),
      b: _requireChannel(requireInt(requireField(object, 'b'), '$name.b'), 'b'),
    );
  }

  static int _requireChannel(int value, String name) {
    if (value < 0 || value > 255) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'channel $name must be in [0, 255], got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'DeliveryBumperRgb($ffmpegColor)';
}
