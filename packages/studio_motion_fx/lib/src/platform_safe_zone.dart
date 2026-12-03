import 'dart:math' as math;

import 'json_values.dart';

/// Conservative UI occlusion reserves for vertical (9:16) posts.
///
/// These are geometric estimates informed by publicly described chrome,
/// not official platform safe-area certification, and they do not embed
/// or reproduce any third-party brand icon, font or artwork.
enum PlatformSafeZoneId { youtubeShorts, tiktok, instagramReels, x }

/// sRGB 8-bit color used only for WCAG contrast metadata.
final class Srgb8Color {
  Srgb8Color(this.r, this.g, this.b) {
    if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255) {
      throw ArgumentError('Channel outside 0–255');
    }
  }
  factory Srgb8Color.fromHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '').replaceFirst('0x', '');
    if (cleaned.length != 6 ||
        int.tryParse(cleaned, radix: 16) == null ||
        !RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(cleaned)) {
      throw FormatException('Invalid hex color: $hex');
    }
    final value = int.parse(cleaned, radix: 16);
    return Srgb8Color((value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff);
  }
  final int r, g, b;
  String toHex() =>
      '#${r.toRadixString(16).padLeft(2, '0')}'
      '${g.toRadixString(16).padLeft(2, '0')}'
      '${b.toRadixString(16).padLeft(2, '0')}';
  List<int> toJson() => [r, g, b];
  factory Srgb8Color.fromJson(Object? j) {
    if (j is String) return Srgb8Color.fromHex(j);
    final l = j as List;
    if (l.length != 3) throw const FormatException('Invalid color');
    return Srgb8Color(
      number(l[0]).round(),
      number(l[1]).round(),
      number(l[2]).round(),
    );
  }
}

/// WCAG 2.1 relative-luminance and contrast-ratio helpers (AA ≥ 4.5:1).
final class WcagContrast {
  static const minimumAa = 4.5;
  static const standard = 'WCAG 2.1 AA';

  static double relativeLuminance(Srgb8Color color) {
    double lin(int channel) {
      final v = channel / 255.0;
      return v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * lin(color.r) +
        0.7152 * lin(color.g) +
        0.0722 * lin(color.b);
  }

  static double ratio(Srgb8Color a, Srgb8Color b) {
    final l1 = relativeLuminance(a), l2 = relativeLuminance(b);
    final hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  static ContrastCheckMetadata evaluate(
    Srgb8Color foreground,
    Srgb8Color background, {
    double minimum = minimumAa,
  }) {
    finite(minimum, 'minimum');
    if (minimum <= 0) throw ArgumentError('Contrast minimum must be positive');
    final l1 = relativeLuminance(foreground),
        l2 = relativeLuminance(background);
    final value = ratio(foreground, background);
    return ContrastCheckMetadata(
      foreground: foreground,
      background: background,
      foregroundLuminance: l1,
      backgroundLuminance: l2,
      ratio: value,
      minimum: minimum,
      passesAa: value + 1e-12 >= minimum,
      standard: standard,
    );
  }
}

/// Structured WCAG contrast result, serializable as export / overlay metadata.
final class ContrastCheckMetadata {
  const ContrastCheckMetadata({
    required this.foreground,
    required this.background,
    required this.foregroundLuminance,
    required this.backgroundLuminance,
    required this.ratio,
    required this.minimum,
    required this.passesAa,
    required this.standard,
  });
  final Srgb8Color foreground, background;
  final double foregroundLuminance, backgroundLuminance, ratio, minimum;
  final bool passesAa;
  final String standard;
  Map<String, dynamic> toJson() => {
    'foreground': foreground.toHex(),
    'background': background.toHex(),
    'foregroundLuminance': foregroundLuminance,
    'backgroundLuminance': backgroundLuminance,
    'ratio': ratio,
    'minimum': minimum,
    'passesAa': passesAa,
    'standard': standard,
  };
  factory ContrastCheckMetadata.fromJson(Map<String, dynamic> j) =>
      ContrastCheckMetadata(
        foreground: Srgb8Color.fromHex(j['foreground'] as String),
        background: Srgb8Color.fromHex(j['background'] as String),
        foregroundLuminance: number(j['foregroundLuminance']),
        backgroundLuminance: number(j['backgroundLuminance']),
        ratio: number(j['ratio']),
        minimum: number(j['minimum']),
        passesAa: j['passesAa'] as bool,
        standard: j['standard'] as String,
      );
}

/// Normalized axis-aligned rectangle in a unit frame. All edges stay in [0, 1].
final class NormalizedRect {
  NormalizedRect(this.x, this.y, this.width, this.height) {
    finite(x, 'x');
    finite(y, 'y');
    finite(width, 'width');
    finite(height, 'height');
    if (x < 0 ||
        y < 0 ||
        width <= 0 ||
        height <= 0 ||
        x + width > 1 + 1e-12 ||
        y + height > 1 + 1e-12) {
      throw ArgumentError('Rectangle escapes the unit frame');
    }
  }
  final double x, y, width, height;
  double get right => x + width;
  double get bottom => y + height;
  List<double> toJson() => [x, y, width, height];
  factory NormalizedRect.fromJson(Object? j) {
    final l = j as List;
    if (l.length != 4) throw const FormatException('Invalid rect');
    return NormalizedRect(
      number(l[0]),
      number(l[1]),
      number(l[2]),
      number(l[3]),
    );
  }
}

/// Insets as fractions of the *target* (output) frame.
final class SafeZoneInsets {
  SafeZoneInsets({
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
  }) {
    for (final entry in {
      'top': top,
      'bottom': bottom,
      'left': left,
      'right': right,
    }.entries) {
      finite(entry.value, entry.key);
      if (entry.value < 0 || entry.value >= 1) {
        throw ArgumentError('Inset ${entry.key} outside [0, 1)');
      }
    }
    if (top + bottom >= 1 || left + right >= 1) {
      throw ArgumentError('Insets leave no safe rectangle');
    }
  }
  final double top, bottom, left, right;
  NormalizedRect get safeRect =>
      NormalizedRect(left, top, 1 - left - right, 1 - top - bottom);
  Map<String, dynamic> toJson() => {
    'top': top,
    'bottom': bottom,
    'left': left,
    'right': right,
  };
  factory SafeZoneInsets.fromJson(Map<String, dynamic> j) => SafeZoneInsets(
    top: number(j['top']),
    bottom: number(j['bottom']),
    left: number(j['left']),
    right: number(j['right']),
  );
}

/// One platform's anti-occlusion reserve and contrast-check helpers.
final class PlatformSafeZoneSpec {
  const PlatformSafeZoneSpec._({
    required this.id,
    required this.displayName,
    required this.targetAspectWidth,
    required this.targetAspectHeight,
    required this.insets,
    required this.occlusionNotes,
    required this.disclaimer,
  });

  final PlatformSafeZoneId id;
  final String displayName;
  final int targetAspectWidth, targetAspectHeight;
  final SafeZoneInsets insets;
  final String occlusionNotes, disclaimer;

  NormalizedRect get safeRect => insets.safeRect;

  /// Overlay (caption / badge) vs safe-zone plate contrast, as export metadata.
  ContrastCheckMetadata checkOverlayContrast(
    Srgb8Color foreground,
    Srgb8Color background, {
    double minimum = WcagContrast.minimumAa,
  }) => WcagContrast.evaluate(foreground, background, minimum: minimum);

  static final youtubeShorts = PlatformSafeZoneSpec._(
    id: PlatformSafeZoneId.youtubeShorts,
    displayName: 'YouTube Shorts',
    targetAspectWidth: 9,
    targetAspectHeight: 16,
    insets: SafeZoneInsets(top: 0.10, bottom: 0.22, left: 0.04, right: 0.16),
    occlusionNotes:
        'Top reserve covers status and channel chrome; bottom covers title, '
        'description and progress; right covers the engagement rail.',
    disclaimer: _disclaimer,
  );

  static final tiktok = PlatformSafeZoneSpec._(
    id: PlatformSafeZoneId.tiktok,
    displayName: 'TikTok',
    targetAspectWidth: 9,
    targetAspectHeight: 16,
    insets: SafeZoneInsets(top: 0.14, bottom: 0.28, left: 0.04, right: 0.18),
    occlusionNotes:
        'Top reserve covers status and identity chrome; bottom covers caption, '
        'audio attribution and navigation; right covers the engagement rail.',
    disclaimer: _disclaimer,
  );

  static final instagramReels = PlatformSafeZoneSpec._(
    id: PlatformSafeZoneId.instagramReels,
    displayName: 'Instagram Reels',
    targetAspectWidth: 9,
    targetAspectHeight: 16,
    insets: SafeZoneInsets(top: 0.12, bottom: 0.26, left: 0.04, right: 0.16),
    occlusionNotes:
        'Top reserve covers status and navigation chrome; bottom covers caption '
        'and audio attribution; right covers the engagement rail.',
    disclaimer: _disclaimer,
  );

  static final x = PlatformSafeZoneSpec._(
    id: PlatformSafeZoneId.x,
    displayName: 'X',
    targetAspectWidth: 9,
    targetAspectHeight: 16,
    insets: SafeZoneInsets(top: 0.10, bottom: 0.18, left: 0.06, right: 0.06),
    occlusionNotes:
        'Vertical-post reserve: top covers identity chrome; bottom covers '
        'actions and view counts. Landscape 16:9 posts are out of scope here.',
    disclaimer: _disclaimer,
  );

  static const _disclaimer =
      'Conservative geometric reserve informed by publicly described UI chrome. '
      'Not official platform safe-area certification. No third-party brand '
      'icons, fonts or artwork are embedded.';

  static final List<PlatformSafeZoneSpec> all = List.unmodifiable([
    youtubeShorts,
    tiktok,
    instagramReels,
    x,
  ]);

  static PlatformSafeZoneSpec of(PlatformSafeZoneId id) => switch (id) {
    PlatformSafeZoneId.youtubeShorts => youtubeShorts,
    PlatformSafeZoneId.tiktok => tiktok,
    PlatformSafeZoneId.instagramReels => instagramReels,
    PlatformSafeZoneId.x => x,
  };

  Map<String, dynamic> toJson() => {
    'version': 1,
    'id': id.name,
    'displayName': displayName,
    'targetAspect': [targetAspectWidth, targetAspectHeight],
    'insets': insets.toJson(),
    'safeRect': safeRect.toJson(),
    'occlusionNotes': occlusionNotes,
    'disclaimer': disclaimer,
  };

  factory PlatformSafeZoneSpec.fromJson(Map<String, dynamic> j) {
    version(j);
    final id = PlatformSafeZoneId.values.byName(j['id'] as String);
    final spec = PlatformSafeZoneSpec.of(id);
    final aspect = j['targetAspect'] as List;
    if (aspect.length != 2 ||
        number(aspect[0]).round() != spec.targetAspectWidth ||
        number(aspect[1]).round() != spec.targetAspectHeight) {
      throw const FormatException('Safe-zone aspect does not match builtin');
    }
    return spec;
  }
}
