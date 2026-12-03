/// Normalized and pixel rectangles for data-driven graphics layout.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_exceptions.dart';
import 'data_graphic_json.dart';

/// Axis-aligned rectangle in a unit (0..1) frame.
///
/// [left], [top], [width], and [height] are finite and in `[0.0, 1.0]`.
/// The box stays inside the unit square (`right`/`bottom` ≤ `1`). Zero
/// area is allowed; `-0.0` is folded to `0.0`. `NaN` and `±Infinity`
/// are rejected.
final class DataGraphicNormRect {
  /// Creates a normalized rectangle after applying the documented
  /// guard-rails.
  factory DataGraphicNormRect({
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    final l = requireRange(left, 'left', 0.0, 1.0);
    final t = requireRange(top, 'top', 0.0, 1.0);
    final w = requireRange(width, 'width', 0.0, 1.0);
    final h = requireRange(height, 'height', 0.0, 1.0);
    if (l + w > 1.0 + _unitEpsilon) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidLayout,
        'left + width must be <= 1.0, got ${l + w}',
      );
    }
    if (t + h > 1.0 + _unitEpsilon) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidLayout,
        'top + height must be <= 1.0, got ${t + h}',
      );
    }
    return DataGraphicNormRect._(
      left: l,
      top: t,
      width: l + w > 1.0 ? canonicalDouble(1.0 - l, 'width') : w,
      height: t + h > 1.0 ? canonicalDouble(1.0 - t, 'height') : h,
    );
  }

  /// Creates a rectangle from left/top/right/bottom edges.
  factory DataGraphicNormRect.fromLTRB({
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    final l = requireRange(left, 'left', 0.0, 1.0);
    final t = requireRange(top, 'top', 0.0, 1.0);
    final r = requireRange(right, 'right', 0.0, 1.0);
    final b = requireRange(bottom, 'bottom', 0.0, 1.0);
    if (r + _unitEpsilon < l || b + _unitEpsilon < t) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidLayout,
        'right/bottom must be >= left/top',
      );
    }
    return DataGraphicNormRect(
      left: l,
      top: t,
      width: r < l ? 0.0 : canonicalDouble(r - l, 'width'),
      height: b < t ? 0.0 : canonicalDouble(b - t, 'height'),
    );
  }

  const DataGraphicNormRect._({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// The full unit frame `[0, 0, 1, 1]`.
  static const unit = DataGraphicNormRect._(
    left: 0.0,
    top: 0.0,
    width: 1.0,
    height: 1.0,
  );

  static const _unitEpsilon = 1e-12;

  /// Left edge, in `[0.0, 1.0]`.
  final double left;

  /// Top edge, in `[0.0, 1.0]`.
  final double top;

  /// Width, in `[0.0, 1.0]`.
  final double width;

  /// Height, in `[0.0, 1.0]`.
  final double height;

  /// Right edge (`left + width`).
  double get right => canonicalDouble(left + width, 'right');

  /// Bottom edge (`top + height`).
  double get bottom => canonicalDouble(top + height, 'bottom');

  /// Horizontal center.
  double get centerX => canonicalDouble(left + width / 2.0, 'centerX');

  /// Vertical center.
  double get centerY => canonicalDouble(top + height / 2.0, 'centerY');

  /// Whether this rectangle has a strictly positive area.
  bool get hasArea => width > 0.0 && height > 0.0;

  /// Whether this rectangle lies entirely inside [container]
  /// (edges may coincide). A `1e-12` tolerance absorbs floating-point
  /// dust from layout arithmetic.
  bool isInside(DataGraphicNormRect container) {
    return left + _unitEpsilon >= container.left &&
        top + _unitEpsilon >= container.top &&
        right <= container.right + _unitEpsilon &&
        bottom <= container.bottom + _unitEpsilon;
  }

  /// Converts this normalized rectangle to pixel space for a canvas
  /// of [canvasWidth] × [canvasHeight] CSS/device pixels.
  ///
  /// Each edge is `normalized * canvasSize` (finite double, `-0.0`
  /// folded). The mapping is strictly proportional, so
  /// `pixel.left / canvasWidth == left` when [canvasWidth] ≠ 0.
  DataGraphicPixelRect toPixelRect(int canvasWidth, int canvasHeight) {
    if (canvasWidth <= 0 || canvasHeight <= 0) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidLayout,
        'canvas size must be positive, got ${canvasWidth}x$canvasHeight',
      );
    }
    return DataGraphicPixelRect(
      left: canonicalDouble(left * canvasWidth, 'left'),
      top: canonicalDouble(top * canvasHeight, 'top'),
      width: canonicalDouble(width * canvasWidth, 'width'),
      height: canonicalDouble(height * canvasHeight, 'height'),
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'height': height,
    'left': left,
    'top': top,
    'width': width,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a normalized rectangle.
  factory DataGraphicNormRect.fromJson(Object? json) {
    final map = requireObject(json, 'normRect');
    return DataGraphicNormRect(
      left: requireFinite(requireField(map, 'left'), 'left'),
      top: requireFinite(requireField(map, 'top'), 'top'),
      width: requireFinite(requireField(map, 'width'), 'width'),
      height: requireFinite(requireField(map, 'height'), 'height'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicNormRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'DataGraphicNormRect(left: $left, top: $top, '
      'width: $width, height: $height)';
}

/// Axis-aligned rectangle in canvas pixel space.
///
/// Coordinates are finite doubles (`-0.0` folded). Origins may be
/// zero; extents must be ≥ 0. Pixel coordinates may exceed `1.0`.
final class DataGraphicPixelRect {
  /// Creates a pixel rectangle after folding `-0.0` and rejecting
  /// non-finite or negative extents.
  factory DataGraphicPixelRect({
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    return DataGraphicPixelRect._(
      left: canonicalDouble(left, 'left'),
      top: canonicalDouble(top, 'top'),
      width: requireNonNegative(width, 'width'),
      height: requireNonNegative(height, 'height'),
    );
  }

  const DataGraphicPixelRect._({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Left edge in canvas pixels.
  final double left;

  /// Top edge in canvas pixels.
  final double top;

  /// Width in canvas pixels, always ≥ 0.
  final double width;

  /// Height in canvas pixels, always ≥ 0.
  final double height;

  /// Right edge (`left + width`).
  double get right => canonicalDouble(left + width, 'right');

  /// Bottom edge (`top + height`).
  double get bottom => canonicalDouble(top + height, 'bottom');

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'height': height,
    'left': left,
    'top': top,
    'width': width,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a pixel rectangle.
  factory DataGraphicPixelRect.fromJson(Object? json) {
    final map = requireObject(json, 'pixelRect');
    return DataGraphicPixelRect(
      left: requireFinite(requireField(map, 'left'), 'left'),
      top: requireFinite(requireField(map, 'top'), 'top'),
      width: requireFinite(requireField(map, 'width'), 'width'),
      height: requireFinite(requireField(map, 'height'), 'height'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicPixelRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'DataGraphicPixelRect(left: $left, top: $top, '
      'width: $width, height: $height)';
}
