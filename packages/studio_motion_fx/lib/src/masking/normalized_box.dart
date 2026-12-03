import '../json_values.dart';
import '../platform_safe_zone.dart';

/// Axis-aligned box in the unit frame. Unlike [NormalizedRect], this type
/// may be empty (`width` or `height` <= 0) so stack evaluation can represent
/// a zero-coverage region without throwing.
final class NormalizedBox {
  const NormalizedBox._(this.x, this.y, this.width, this.height);

  /// Degenerate box with no coverage.
  static const empty = NormalizedBox._(0, 0, 0, 0);

  /// The full unit frame `[0, 1] × [0, 1]`.
  static const fullFrame = NormalizedBox._(0, 0, 1, 1);

  /// Construct a box already known to lie in the unit frame.
  ///
  /// Empty boxes (`width` or `height` <= 0) collapse to [empty]. Finite
  /// positive boxes must stay inside `[0, 1]`.
  factory NormalizedBox(double x, double y, double width, double height) {
    finite(x, 'x');
    finite(y, 'y');
    finite(width, 'width');
    finite(height, 'height');
    if (width <= 0 || height <= 0) return empty;
    if (x < 0 || y < 0 || x + width > 1 + 1e-12 || y + height > 1 + 1e-12) {
      throw ArgumentError('Box escapes the unit frame');
    }
    return NormalizedBox._(x, y, width, height);
  }

  /// Build a box from corners and clamp it into the unit frame.
  ///
  /// Returns [empty] when the clamped region has no positive area.
  factory NormalizedBox.fromLTRB(
    double left,
    double top,
    double right,
    double bottom, {
    bool clampToFrame = true,
  }) {
    finite(left, 'left');
    finite(top, 'top');
    finite(right, 'right');
    finite(bottom, 'bottom');
    var l = left, t = top, r = right, b = bottom;
    if (r < l) {
      final swap = l;
      l = r;
      r = swap;
    }
    if (b < t) {
      final swap = t;
      t = b;
      b = swap;
    }
    if (clampToFrame) {
      l = l.clamp(0.0, 1.0).toDouble();
      t = t.clamp(0.0, 1.0).toDouble();
      r = r.clamp(0.0, 1.0).toDouble();
      b = b.clamp(0.0, 1.0).toDouble();
    }
    final w = r - l, h = b - t;
    if (w <= 1e-15 || h <= 1e-15) return empty;
    if (!clampToFrame && (l < 0 || t < 0 || r > 1 + 1e-12 || b > 1 + 1e-12)) {
      throw ArgumentError('Box escapes the unit frame');
    }
    return NormalizedBox._(l, t, w, h);
  }

  final double x, y, width, height;

  double get left => x;
  double get top => y;
  double get right => x + width;
  double get bottom => y + height;
  double get centerX => x + width / 2;
  double get centerY => y + height / 2;
  bool get isEmpty => width <= 0 || height <= 0;

  /// Non-empty boxes convert to the existing unit-frame rect contract.
  NormalizedRect? get asNormalizedRect =>
      isEmpty ? null : NormalizedRect(x, y, width, height);

  bool containsPoint(double px, double py) {
    finite(px, 'x');
    finite(py, 'y');
    if (isEmpty) return false;
    return px >= x && py >= y && px <= right && py <= bottom;
  }

  NormalizedBox union(NormalizedBox other) {
    if (isEmpty) return other;
    if (other.isEmpty) return this;
    return NormalizedBox.fromLTRB(
      x < other.x ? x : other.x,
      y < other.y ? y : other.y,
      right > other.right ? right : other.right,
      bottom > other.bottom ? bottom : other.bottom,
    );
  }

  NormalizedBox intersect(NormalizedBox other) {
    if (isEmpty || other.isEmpty) return empty;
    return NormalizedBox.fromLTRB(
      x > other.x ? x : other.x,
      y > other.y ? y : other.y,
      right < other.right ? right : other.right,
      bottom < other.bottom ? bottom : other.bottom,
    );
  }

  /// Expand (positive) or shrink (negative) the box, then clamp to the frame.
  NormalizedBox inflate(double amount) {
    finite(amount, 'amount');
    if (isEmpty) return this;
    return NormalizedBox.fromLTRB(
      x - amount,
      y - amount,
      right + amount,
      bottom + amount,
    );
  }

  List<double> toJson() => [x, y, width, height];

  factory NormalizedBox.fromJson(Object? json) {
    final values = json as List;
    if (values.length != 4) throw const FormatException('Invalid box');
    return NormalizedBox(
      number(values[0]),
      number(values[1]),
      number(values[2]),
      number(values[3]),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NormalizedBox &&
      x == other.x &&
      y == other.y &&
      width == other.width &&
      height == other.height;

  @override
  int get hashCode => Object.hash(x, y, width, height);

  @override
  String toString() => isEmpty
      ? 'NormalizedBox.empty'
      : 'NormalizedBox($x, $y, $width, $height)';
}
