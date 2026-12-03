import '../json_values.dart';

/// Background replacement modes applied after a portrait matte is extracted.
enum BackgroundReplacementMode { solidColor, gaussianBlur, customImage }

final _hexColor = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// Spec for how the cut-out background should be replaced.
///
/// This is a data contract only: it never loads images or imports `dart:io`.
final class BackgroundReplacementSpec {
  BackgroundReplacementSpec._({
    required this.mode,
    this.solidColor,
    this.blurRadius,
    this.imageRef,
  });

  /// Solid fill; [color] must be `#RRGGBB` (case-insensitive, stored uppercase).
  factory BackgroundReplacementSpec.solidColor(String color) =>
      BackgroundReplacementSpec._(
        mode: BackgroundReplacementMode.solidColor,
        solidColor: normalizeHexColor(color),
      );

  /// Blur the original frame and use it as the background.
  factory BackgroundReplacementSpec.gaussianBlur({required double blurRadius}) {
    finite(blurRadius, 'blurRadius');
    if (blurRadius <= 0) {
      throw ArgumentError('blurRadius must be > 0');
    }
    return BackgroundReplacementSpec._(
      mode: BackgroundReplacementMode.gaussianBlur,
      blurRadius: blurRadius,
    );
  }

  /// Use a caller-supplied background image, referenced by an opaque string.
  factory BackgroundReplacementSpec.customImage({required String imageRef}) {
    if (imageRef.isEmpty) {
      throw ArgumentError('imageRef must not be empty');
    }
    return BackgroundReplacementSpec._(
      mode: BackgroundReplacementMode.customImage,
      imageRef: imageRef,
    );
  }

  final BackgroundReplacementMode mode;
  final String? solidColor;
  final double? blurRadius;
  final String? imageRef;

  /// Normalize and validate a `#RRGGBB` color; throws [ArgumentError] if invalid.
  static String normalizeHexColor(String color) {
    final trimmed = color.trim();
    if (!_hexColor.hasMatch(trimmed)) {
      throw ArgumentError.value(
        color,
        'solidColor',
        'must be a #RRGGBB hex color',
      );
    }
    return trimmed.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    if (solidColor != null) 'solidColor': solidColor,
    if (blurRadius != null) 'blurRadius': blurRadius,
    if (imageRef != null) 'imageRef': imageRef,
  };

  factory BackgroundReplacementSpec.fromJson(Map<String, dynamic> j) {
    final rawMode = (j['mode'] as String? ?? '').trim();
    final mode = _parseMode(rawMode);
    switch (mode) {
      case BackgroundReplacementMode.solidColor:
        final color = j['solidColor'] as String? ?? j['solid_color'] as String?;
        if (color == null) {
          throw const FormatException(
            'solidColor background requires a solidColor field',
          );
        }
        return BackgroundReplacementSpec.solidColor(color);
      case BackgroundReplacementMode.gaussianBlur:
        final radius = j['blurRadius'] ?? j['blur_radius'];
        if (radius == null) {
          throw const FormatException(
            'gaussianBlur background requires a blurRadius field',
          );
        }
        return BackgroundReplacementSpec.gaussianBlur(
          blurRadius: number(radius),
        );
      case BackgroundReplacementMode.customImage:
        final ref = j['imageRef'] as String? ?? j['image_ref'] as String? ?? '';
        return BackgroundReplacementSpec.customImage(imageRef: ref);
    }
  }

  static BackgroundReplacementMode _parseMode(String raw) {
    switch (raw) {
      case 'solidColor':
      case 'solid_color':
        return BackgroundReplacementMode.solidColor;
      case 'gaussianBlur':
      case 'gaussian_blur':
        return BackgroundReplacementMode.gaussianBlur;
      case 'customImage':
      case 'custom_image':
        return BackgroundReplacementMode.customImage;
      default:
        throw FormatException('Unknown background replacement mode: $raw');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is BackgroundReplacementSpec &&
      other.mode == mode &&
      other.solidColor == solidColor &&
      other.blurRadius == blurRadius &&
      other.imageRef == imageRef;

  @override
  int get hashCode => Object.hash(mode, solidColor, blurRadius, imageRef);
}
