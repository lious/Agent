/// Normalized and pixel rectangles for thumbnail layout.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'thumbnail_exceptions.dart';
import 'thumbnail_json.dart';

/// Axis-aligned rectangle in a unit (0..1) frame.
///
/// [left], [top], [width], and [height] are finite and in `[0.0, 1.0]`.
/// The box stays inside the unit square (`right`/`bottom` ≤ `1`). Zero
/// area is allowed (for example empty intersections); `-0.0` is folded
/// to `0.0`. `NaN` and `±Infinity` are rejected.
final class ThumbnailNormRect {
  /// Creates a normalized rectangle after applying the documented
  /// guard-rails.
  factory ThumbnailNormRect({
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
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'left + width must be <= 1.0, got ${l + w}',
      );
    }
    if (t + h > 1.0 + _unitEpsilon) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'top + height must be <= 1.0, got ${t + h}',
      );
    }
    return ThumbnailNormRect._(
      left: l,
      top: t,
      width: l + w > 1.0 ? canonicalDouble(1.0 - l, 'width') : w,
      height: t + h > 1.0 ? canonicalDouble(1.0 - t, 'height') : h,
    );
  }

  /// Creates a rectangle from left/top/right/bottom edges.
  factory ThumbnailNormRect.fromLTRB({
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
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'right/bottom must be >= left/top',
      );
    }
    return ThumbnailNormRect(
      left: l,
      top: t,
      width: r < l ? 0.0 : canonicalDouble(r - l, 'width'),
      height: b < t ? 0.0 : canonicalDouble(b - t, 'height'),
    );
  }

  const ThumbnailNormRect._({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// The full unit frame `[0, 0, 1, 1]`.
  static const unit = ThumbnailNormRect._(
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

  /// Area (`width * height`), always ≥ 0.
  double get area => canonicalDouble(width * height, 'area');

  /// Horizontal center.
  double get centerX => canonicalDouble(left + width / 2.0, 'centerX');

  /// Vertical center.
  double get centerY => canonicalDouble(top + height / 2.0, 'centerY');

  /// Whether this rectangle has a strictly positive area.
  bool get hasArea => area > 0.0;

  /// Whether this and [other] share a strictly positive intersection area.
  bool intersects(ThumbnailNormRect other) => intersectionArea(other) > 0.0;

  /// Area of the intersection with [other], or `0.0` when they only
  /// touch or are disjoint.
  double intersectionArea(ThumbnailNormRect other) {
    final overlapX = _overlap(left, right, other.left, other.right);
    final overlapY = _overlap(top, bottom, other.top, other.bottom);
    if (overlapX <= 0.0 || overlapY <= 0.0) {
      return 0.0;
    }
    return canonicalDouble(overlapX * overlapY, 'intersectionArea');
  }

  /// Intersection rectangle, or `null` when the boxes do not overlap
  /// with a strictly positive area.
  ThumbnailNormRect? intersection(ThumbnailNormRect other) {
    final l = left > other.left ? left : other.left;
    final t = top > other.top ? top : other.top;
    final r = right < other.right ? right : other.right;
    final b = bottom < other.bottom ? bottom : other.bottom;
    if (r - l <= 0.0 || b - t <= 0.0) {
      return null;
    }
    return ThumbnailNormRect.fromLTRB(left: l, top: t, right: r, bottom: b);
  }

  /// Whether this rectangle lies entirely inside [container]
  /// (edges may coincide). A `1e-12` tolerance absorbs floating-point
  /// dust from layout arithmetic.
  bool isInside(ThumbnailNormRect container) {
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
  ThumbnailPixelRect toPixelRect(int canvasWidth, int canvasHeight) {
    if (canvasWidth <= 0 || canvasHeight <= 0) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'canvas size must be positive, got ${canvasWidth}x$canvasHeight',
      );
    }
    return ThumbnailPixelRect(
      left: canonicalDouble(left * canvasWidth, 'left'),
      top: canonicalDouble(top * canvasHeight, 'top'),
      width: canonicalDouble(width * canvasWidth, 'width'),
      height: canonicalDouble(height * canvasHeight, 'height'),
    );
  }

  /// Builds a rectangle, clamping it into the unit square and then
  /// into [bounds]. Out-of-range origins and sizes are accepted and
  /// folded rather than rejected, so callers can pass raw slot anchors.
  factory ThumbnailNormRect.placed({
    required double left,
    required double top,
    required double width,
    required double height,
    required ThumbnailNormRect bounds,
  }) {
    var l = canonicalDouble(left, 'left');
    var t = canonicalDouble(top, 'top');
    var w = canonicalDouble(width, 'width');
    var h = canonicalDouble(height, 'height');
    if (w < 0.0) {
      w = 0.0;
    }
    if (h < 0.0) {
      h = 0.0;
    }
    // Pin the origin inside the target bounds, then shrink the size
    // to fit the remaining space. We never shift the origin back to
    // preserve size — that would undo a deliberate obstacle nudge.
    if (l < bounds.left) {
      l = bounds.left;
    }
    if (t < bounds.top) {
      t = bounds.top;
    }
    if (l > bounds.right) {
      l = bounds.right;
    }
    if (t > bounds.bottom) {
      t = bounds.bottom;
    }
    final maxW = bounds.right - l;
    final maxH = bounds.bottom - t;
    if (w > maxW) {
      w = maxW < 0.0 ? 0.0 : maxW;
    }
    if (h > maxH) {
      h = maxH < 0.0 ? 0.0 : maxH;
    }
    return ThumbnailNormRect(
      left: l,
      top: t,
      width: w < 0.0 ? 0.0 : w,
      height: h < 0.0 ? 0.0 : h,
    );
  }

  /// Returns a copy translated / resized, then re-validated.
  ThumbnailNormRect copyWith({
    double? left,
    double? top,
    double? width,
    double? height,
  }) {
    return ThumbnailNormRect(
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }

  /// Clamps this rectangle into [bounds], shrinking if needed so the
  /// result stays fully inside. Empty [bounds] yields an empty box at
  /// the bounds origin.
  ThumbnailNormRect clampTo(ThumbnailNormRect bounds) {
    final maxW = bounds.width;
    final maxH = bounds.height;
    final w = width < maxW ? width : maxW;
    final h = height < maxH ? height : maxH;
    var l = left;
    var t = top;
    if (l < bounds.left) {
      l = bounds.left;
    }
    if (t < bounds.top) {
      t = bounds.top;
    }
    if (l + w > bounds.right) {
      l = canonicalDouble(bounds.right - w, 'left');
    }
    if (t + h > bounds.bottom) {
      t = canonicalDouble(bounds.bottom - h, 'top');
    }
    if (l < bounds.left) {
      l = bounds.left;
    }
    if (t < bounds.top) {
      t = bounds.top;
    }
    return ThumbnailNormRect(left: l, top: t, width: w, height: h);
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

  /// Parses a versionless `{left, top, width, height}` object.
  factory ThumbnailNormRect.fromJson(Object? json) {
    final map = requireObject(json, 'normRect');
    return ThumbnailNormRect(
      left: requireFinite(requireField(map, 'left'), 'left'),
      top: requireFinite(requireField(map, 'top'), 'top'),
      width: requireFinite(requireField(map, 'width'), 'width'),
      height: requireFinite(requireField(map, 'height'), 'height'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailNormRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'ThumbnailNormRect(left: $left, top: $top, width: $width, height: $height)';
}

/// Axis-aligned rectangle in canvas pixel space.
///
/// Coordinates are finite doubles produced from a proportional mapping
/// of [ThumbnailNormRect] (`norm * canvasSize`). Width and height are
/// non-negative; `-0.0` is folded to `0.0`.
final class ThumbnailPixelRect {
  /// Creates a pixel rectangle after applying the documented guard-rails.
  factory ThumbnailPixelRect({
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    return ThumbnailPixelRect._(
      left: canonicalDouble(left, 'left'),
      top: canonicalDouble(top, 'top'),
      width: requireRange(width, 'width', 0.0, double.maxFinite),
      height: requireRange(height, 'height', 0.0, double.maxFinite),
    );
  }

  const ThumbnailPixelRect._({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Left edge, in pixels.
  final double left;

  /// Top edge, in pixels.
  final double top;

  /// Width, in pixels. Always ≥ 0.
  final double width;

  /// Height, in pixels. Always ≥ 0.
  final double height;

  /// Right edge (`left + width`).
  double get right => canonicalDouble(left + width, 'right');

  /// Bottom edge (`top + height`).
  double get bottom => canonicalDouble(top + height, 'bottom');

  /// Converts this pixel rectangle back to a [ThumbnailNormRect] for a
  /// canvas of [canvasWidth] × [canvasHeight].
  ThumbnailNormRect toNormRect(int canvasWidth, int canvasHeight) {
    if (canvasWidth <= 0 || canvasHeight <= 0) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'canvas size must be positive, got ${canvasWidth}x$canvasHeight',
      );
    }
    return ThumbnailNormRect(
      left: canonicalDouble(left / canvasWidth, 'left'),
      top: canonicalDouble(top / canvasHeight, 'top'),
      width: canonicalDouble(width / canvasWidth, 'width'),
      height: canonicalDouble(height / canvasHeight, 'height'),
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

  /// Parses a versionless `{left, top, width, height}` object.
  factory ThumbnailPixelRect.fromJson(Object? json) {
    final map = requireObject(json, 'pixelRect');
    return ThumbnailPixelRect(
      left: requireFinite(requireField(map, 'left'), 'left'),
      top: requireFinite(requireField(map, 'top'), 'top'),
      width: requireFinite(requireField(map, 'width'), 'width'),
      height: requireFinite(requireField(map, 'height'), 'height'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailPixelRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'ThumbnailPixelRect(left: $left, top: $top, width: $width, height: $height)';
}

double _overlap(double a0, double a1, double b0, double b1) {
  final start = a0 > b0 ? a0 : b0;
  final end = a1 < b1 ? a1 : b1;
  final span = end - start;
  if (span <= 0.0) {
    return 0.0;
  }
  return canonicalDouble(span, 'overlap');
}
