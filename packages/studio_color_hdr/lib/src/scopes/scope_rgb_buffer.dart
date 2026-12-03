import '../optical/optical_validate.dart';
import 'scopes_codes.dart';

/// Deterministic packed RGB pixel buffer used as input to
/// [VideoScopeAnalyzer].
///
/// Channels are stored as finite doubles with length
/// `width * height * 3` in packed RGB order (R, G, B per pixel, row
/// major). Values may leave `[0, 1]` so gamut audits can observe
/// super-range samples. Web-safe: no `dart:io`.
final class ScopeRgbBuffer {
  factory ScopeRgbBuffer._validated({
    required int width,
    required int height,
    required List<double> rgb,
  }) {
    if (width <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'width');
    }
    if (height <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'height');
    }
    final expected = width * height * 3;
    if (rgb.length != expected) {
      throwInvalid(videoScopeAnalysisInvalid, 'rgb.length');
    }
    final copy = List<double>.filled(expected, 0);
    for (var i = 0; i < expected; i++) {
      final value = rgb[i];
      if (!value.isFinite) {
        throwInvalid(videoScopeAnalysisInvalid, 'rgb');
      }
      copy[i] = value;
    }
    return ScopeRgbBuffer._(
      width: width,
      height: height,
      rgb: List<double>.unmodifiable(copy),
    );
  }

  const ScopeRgbBuffer._({
    required this.width,
    required this.height,
    required this.rgb,
  });

  /// Build from already-normalized (or super-range) RGB doubles.
  factory ScopeRgbBuffer.fromNormalizedRgb(
    int width,
    int height,
    List<double> rgb,
  ) {
    return ScopeRgbBuffer._validated(width: width, height: height, rgb: rgb);
  }

  /// Build from packed 8-bit RGB integers, converted as `v / 255`.
  /// Values outside `0 ..= 255` are not rejected so a gamut audit can
  /// still observe them after conversion.
  factory ScopeRgbBuffer.fromRgb8(int width, int height, List<int> rgb8) {
    if (width <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'width');
    }
    if (height <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'height');
    }
    final expected = width * height * 3;
    if (rgb8.length != expected) {
      throwInvalid(videoScopeAnalysisInvalid, 'rgb8.length');
    }
    final rgb = List<double>.filled(expected, 0);
    for (var i = 0; i < expected; i++) {
      rgb[i] = rgb8[i] / 255.0;
    }
    return ScopeRgbBuffer._validated(width: width, height: height, rgb: rgb);
  }

  /// Fill a solid color (normalized RGB).
  factory ScopeRgbBuffer.solid({
    required int width,
    required int height,
    required double r,
    required double g,
    required double b,
  }) {
    final rgb = List<double>.filled(width * height * 3, 0);
    for (var i = 0; i < width * height; i++) {
      final o = i * 3;
      rgb[o] = r;
      rgb[o + 1] = g;
      rgb[o + 2] = b;
    }
    return ScopeRgbBuffer.fromNormalizedRgb(width, height, rgb);
  }

  final int width;
  final int height;

  /// Packed RGB doubles, length `width * height * 3`.
  final List<double> rgb;

  int get pixelCount => width * height;

  (double, double, double) pixelAt(int x, int y) {
    if (x < 0 || x >= width || y < 0 || y >= height) {
      throwInvalid(videoScopeAnalysisInvalid, 'pixel');
    }
    final o = (y * width + x) * 3;
    return (rgb[o], rgb[o + 1], rgb[o + 2]);
  }

  Map<String, dynamic> toJson() => {
    'height': height,
    'rgb': List<double>.from(rgb),
    'width': width,
  };

  factory ScopeRgbBuffer.fromJson(Map<String, dynamic> json) {
    final raw = json['rgb'];
    if (raw is! List) {
      throwInvalid(videoScopeAnalysisInvalid, 'rgb');
    }
    final rgb = <double>[
      for (var i = 0; i < raw.length; i++)
        requireFinite(raw[i], 'rgb[$i]', code: videoScopeAnalysisInvalid),
    ];
    return ScopeRgbBuffer.fromNormalizedRgb(
      requireIntInRange(
        json['width'],
        'width',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0x7FFFFFFF,
      ),
      requireIntInRange(
        json['height'],
        'height',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0x7FFFFFFF,
      ),
      rgb,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ScopeRgbBuffer) return false;
    if (other.width != width || other.height != height) return false;
    if (other.rgb.length != rgb.length) return false;
    for (var i = 0; i < rgb.length; i++) {
      if (other.rgb[i] != rgb[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(width, height, Object.hashAll(rgb));
}
