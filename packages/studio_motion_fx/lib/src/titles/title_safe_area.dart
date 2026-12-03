/// Aspect-ratio presets and normalized safe-area margins for titles.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'title_exceptions.dart';
import 'title_json.dart';

/// Supported title canvas aspect ratios.
enum TitleAspectRatioPreset {
  /// Landscape broadcast frame, 16:9.
  landscape16x9,

  /// Portrait short-form frame, 9:16.
  portrait9x16,

  /// Square frame, 1:1.
  square1x1,
}

/// Normalized safe-area rectangle for a [TitleAspectRatioPreset].
///
/// Coordinates use a unit canvas with the origin at the top-left,
/// `x` increasing right and `y` increasing down, both in `[0, 1]`.
/// Documented insets (fractions of the frame):
///
/// * **16:9** landscape broadcast: 10% left, 10% right, 10% top,
///   10% bottom, so the safe rectangle is
///   `[minX, maxX] = [0.10, 0.90]`, `[minY, maxY] = [0.10, 0.90]`.
/// * **9:16** portrait short-form: 8% left, 8% right, 12% top
///   (status / notch reserve), 20% bottom (interaction / caption
///   reserve), so the safe rectangle is
///   `[minX, maxX] = [0.08, 0.92]`, `[minY, maxY] = [0.12, 0.80]`.
/// * **1:1** square: 10% on every side, so the safe rectangle is
///   `[minX, maxX] = [0.10, 0.90]`, `[minY, maxY] = [0.10, 0.90]`.
final class TitleSafeAreaSpec {
  /// Builds the documented safe area for [aspectRatio].
  factory TitleSafeAreaSpec.forAspectRatio(TitleAspectRatioPreset aspectRatio) {
    switch (aspectRatio) {
      case TitleAspectRatioPreset.landscape16x9:
        return const TitleSafeAreaSpec._(
          aspectRatio: TitleAspectRatioPreset.landscape16x9,
          minX: 0.10,
          maxX: 0.90,
          minY: 0.10,
          maxY: 0.90,
        );
      case TitleAspectRatioPreset.portrait9x16:
        return const TitleSafeAreaSpec._(
          aspectRatio: TitleAspectRatioPreset.portrait9x16,
          minX: 0.08,
          maxX: 0.92,
          minY: 0.12,
          maxY: 0.80,
        );
      case TitleAspectRatioPreset.square1x1:
        return const TitleSafeAreaSpec._(
          aspectRatio: TitleAspectRatioPreset.square1x1,
          minX: 0.10,
          maxX: 0.90,
          minY: 0.10,
          maxY: 0.90,
        );
    }
  }

  /// Creates an explicit safe-area rectangle. Edges must be finite,
  /// `0 ≤ min < max ≤ 1` on both axes.
  factory TitleSafeAreaSpec({
    required TitleAspectRatioPreset aspectRatio,
    required double minX,
    required double maxX,
    required double minY,
    required double maxY,
  }) {
    final left = canonicalDouble(minX, 'minX');
    final right = canonicalDouble(maxX, 'maxX');
    final top = canonicalDouble(minY, 'minY');
    final bottom = canonicalDouble(maxY, 'maxY');
    if (left < 0.0 ||
        left >= right ||
        right > 1.0 ||
        top < 0.0 ||
        top >= bottom ||
        bottom > 1.0) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Safe-area edges must satisfy 0 ≤ min < max ≤ 1, got '
        'x=[$minX, $maxX], y=[$minY, $maxY]',
      );
    }
    return TitleSafeAreaSpec._(
      aspectRatio: aspectRatio,
      minX: left,
      maxX: right,
      minY: top,
      maxY: bottom,
    );
  }

  const TitleSafeAreaSpec._({
    required this.aspectRatio,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  /// Aspect ratio this specification belongs to.
  final TitleAspectRatioPreset aspectRatio;

  /// Inclusive left edge of the safe rectangle, in unit-canvas X.
  final double minX;

  /// Inclusive right edge of the safe rectangle, in unit-canvas X.
  final double maxX;

  /// Inclusive top edge of the safe rectangle, in unit-canvas Y.
  final double minY;

  /// Inclusive bottom edge of the safe rectangle, in unit-canvas Y.
  final double maxY;

  /// Left inset as a fraction of the frame (`minX`).
  double get leftInset => minX;

  /// Right inset as a fraction of the frame (`1 - maxX`).
  double get rightInset => 1.0 - maxX;

  /// Top inset as a fraction of the frame (`minY`).
  double get topInset => minY;

  /// Bottom inset as a fraction of the frame (`1 - maxY`).
  double get bottomInset => 1.0 - maxY;

  /// Safe-rectangle width (`maxX - minX`).
  double get width => maxX - minX;

  /// Safe-rectangle height (`maxY - minY`).
  double get height => maxY - minY;

  /// Stable wire id (`16:9`, `9:16`, or `1:1`).
  String get aspectRatioId => titleAspectRatioId(aspectRatio);

  /// Deterministically clamps a box so it stays inside this safe area.
  ///
  /// [x] and [y] are the box anchor in unit-canvas coordinates.
  /// [boxAnchorX] / [boxAnchorY] describe where that anchor sits
  /// inside the box (`0.5, 0.5` means the point is the box center).
  /// A zero-size box is treated as a point.
  ///
  /// If the box is larger than the safe rectangle on an axis, it is
  /// centered on that axis of the safe rectangle.
  TitleSafeAreaClampResult clampBox({
    required double x,
    required double y,
    double boxWidth = 0.0,
    double boxHeight = 0.0,
    double boxAnchorX = 0.5,
    double boxAnchorY = 0.5,
  }) {
    final px = canonicalDouble(x, 'x');
    final py = canonicalDouble(y, 'y');
    final bw = _requireNonNegative(boxWidth, 'boxWidth');
    final bh = _requireNonNegative(boxHeight, 'boxHeight');
    final ax = _clamp01(canonicalDouble(boxAnchorX, 'boxAnchorX'));
    final ay = _clamp01(canonicalDouble(boxAnchorY, 'boxAnchorY'));

    final clampedX = _clampAxis(
      position: px,
      extent: bw,
      anchor: ax,
      min: minX,
      max: maxX,
    );
    final clampedY = _clampAxis(
      position: py,
      extent: bh,
      anchor: ay,
      min: minY,
      max: maxY,
    );
    final wasClamped = clampedX != px || clampedY != py;
    return TitleSafeAreaClampResult(
      unclampedX: px,
      unclampedY: py,
      clampedX: clampedX,
      clampedY: clampedY,
      wasClampedToSafeArea: wasClamped,
    );
  }

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'aspectRatio': aspectRatioId,
    'maxX': maxX,
    'maxY': maxY,
    'minX': minX,
    'minY': minY,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a safe-area object.
  factory TitleSafeAreaSpec.fromJson(Object? json) {
    final map = requireObject(json, 'safeArea');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Unsupported safe-area version: $version',
      );
    }
    return TitleSafeAreaSpec(
      aspectRatio: titleAspectRatioFromId(
        requireString(requireField(map, 'aspectRatio'), 'aspectRatio'),
      ),
      minX: requireFinite(requireField(map, 'minX'), 'minX'),
      maxX: requireFinite(requireField(map, 'maxX'), 'maxX'),
      minY: requireFinite(requireField(map, 'minY'), 'minY'),
      maxY: requireFinite(requireField(map, 'maxY'), 'maxY'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TitleSafeAreaSpec &&
      other.aspectRatio == aspectRatio &&
      other.minX == minX &&
      other.maxX == maxX &&
      other.minY == minY &&
      other.maxY == maxY;

  @override
  int get hashCode => Object.hash(aspectRatio, minX, maxX, minY, maxY);

  @override
  String toString() =>
      'TitleSafeAreaSpec($aspectRatioId: '
      'x=[$minX, $maxX], y=[$minY, $maxY])';

  static double _clampAxis({
    required double position,
    required double extent,
    required double anchor,
    required double min,
    required double max,
  }) {
    final span = max - min;
    if (extent >= span) {
      return min + span * anchor;
    }
    final leading = position - extent * anchor;
    var clampedLeading = leading;
    if (clampedLeading < min) {
      clampedLeading = min;
    }
    if (clampedLeading + extent > max) {
      clampedLeading = max - extent;
    }
    return clampedLeading + extent * anchor;
  }
}

/// Result of clamping a point or box to a [TitleSafeAreaSpec].
final class TitleSafeAreaClampResult {
  /// Creates a clamp result snapshot.
  const TitleSafeAreaClampResult({
    required this.unclampedX,
    required this.unclampedY,
    required this.clampedX,
    required this.clampedY,
    required this.wasClampedToSafeArea,
  });

  /// X before clamping.
  final double unclampedX;

  /// Y before clamping.
  final double unclampedY;

  /// X after clamping (always inside the safe rectangle, accounting
  /// for the box extent).
  final double clampedX;

  /// Y after clamping.
  final double clampedY;

  /// Whether either axis moved as a result of clamping.
  final bool wasClampedToSafeArea;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'clampedX': clampedX,
    'clampedY': clampedY,
    'unclampedX': unclampedX,
    'unclampedY': unclampedY,
    'wasClampedToSafeArea': wasClampedToSafeArea,
  };

  @override
  bool operator ==(Object other) =>
      other is TitleSafeAreaClampResult &&
      other.unclampedX == unclampedX &&
      other.unclampedY == unclampedY &&
      other.clampedX == clampedX &&
      other.clampedY == clampedY &&
      other.wasClampedToSafeArea == wasClampedToSafeArea;

  @override
  int get hashCode => Object.hash(
    unclampedX,
    unclampedY,
    clampedX,
    clampedY,
    wasClampedToSafeArea,
  );
}

/// Stable wire id for [preset].
String titleAspectRatioId(TitleAspectRatioPreset preset) => switch (preset) {
  TitleAspectRatioPreset.landscape16x9 => '16:9',
  TitleAspectRatioPreset.portrait9x16 => '9:16',
  TitleAspectRatioPreset.square1x1 => '1:1',
};

/// Parses a [TitleAspectRatioPreset] from its stable wire id.
TitleAspectRatioPreset titleAspectRatioFromId(String id) {
  switch (id) {
    case '16:9':
    case 'landscape16x9':
      return TitleAspectRatioPreset.landscape16x9;
    case '9:16':
    case 'portrait9x16':
      return TitleAspectRatioPreset.portrait9x16;
    case '1:1':
    case 'square1x1':
      return TitleAspectRatioPreset.square1x1;
    default:
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Unknown title aspect ratio: $id',
      );
  }
}

double _clamp01(double value) {
  if (value < 0.0) {
    return 0.0;
  }
  if (value > 1.0) {
    return 1.0;
  }
  return value;
}

double _requireNonNegative(double value, String name) {
  final finite = canonicalDouble(value, name);
  if (finite < 0.0) {
    throw KineticTitleException(
      KineticTitleErrorCode.invalidField,
      '$name must be >= 0',
    );
  }
  return finite;
}
