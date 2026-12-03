/// Aspect-ratio presets and documented safe-area margins.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_anchor.dart';
import 'data_graphic_exceptions.dart';
import 'data_graphic_geometry.dart';
import 'data_graphic_json.dart';

/// Supported canvas aspect ratios for data-driven graphics.
///
/// Default logical canvases and documented safe-area insets
/// (fractions of the frame):
///
/// * **16:9** landscape (`1920×1080`): 5% on every side, so the safe
///   rectangle is `[minX, maxX] = [0.05, 0.95]`,
///   `[minY, maxY] = [0.05, 0.95]`.
/// * **9:16** portrait (`1080×1920`): 8% left, 8% right, 12% top
///   (status / notch reserve), 20% bottom (interaction / caption
///   reserve), so the safe rectangle is
///   `[minX, maxX] = [0.08, 0.92]`, `[minY, maxY] = [0.12, 0.80]`.
/// * **1:1** square (`1080×1080`): 8% on every side, so the safe
///   rectangle is `[minX, maxX] = [0.08, 0.92]`,
///   `[minY, maxY] = [0.08, 0.92]`.
enum DataGraphicAspectRatio {
  /// Landscape broadcast frame, 16:9.
  landscape16x9,

  /// Portrait short-form frame, 9:16.
  portrait9x16,

  /// Square frame, 1:1.
  square1x1;

  /// Stable wire id (`16:9`, `9:16`, or `1:1`).
  String get id => dataGraphicAspectRatioId(this);

  /// Default logical canvas width in pixels.
  int get defaultWidthPx => switch (this) {
    DataGraphicAspectRatio.landscape16x9 => 1920,
    DataGraphicAspectRatio.portrait9x16 => 1080,
    DataGraphicAspectRatio.square1x1 => 1080,
  };

  /// Default logical canvas height in pixels.
  int get defaultHeightPx => switch (this) {
    DataGraphicAspectRatio.landscape16x9 => 1080,
    DataGraphicAspectRatio.portrait9x16 => 1920,
    DataGraphicAspectRatio.square1x1 => 1080,
  };

  /// Documented safe-area rectangle for this aspect ratio.
  DataGraphicSafeAreaSpec get safeArea =>
      DataGraphicSafeAreaSpec.forAspectRatio(this);

  /// Parses a stable wire id (`16:9`, `9:16`, `1:1`) or enum name.
  static DataGraphicAspectRatio parse(
    String raw, {
    String name = 'aspectRatio',
  }) {
    return dataGraphicAspectRatioFromId(raw, name: name);
  }
}

/// Stable wire id for [preset].
String dataGraphicAspectRatioId(DataGraphicAspectRatio preset) =>
    switch (preset) {
      DataGraphicAspectRatio.landscape16x9 => '16:9',
      DataGraphicAspectRatio.portrait9x16 => '9:16',
      DataGraphicAspectRatio.square1x1 => '1:1',
    };

/// Parses a [DataGraphicAspectRatio] from its stable wire id.
DataGraphicAspectRatio dataGraphicAspectRatioFromId(
  String id, {
  String name = 'aspectRatio',
}) {
  switch (id) {
    case '16:9':
    case 'landscape16x9':
      return DataGraphicAspectRatio.landscape16x9;
    case '9:16':
    case 'portrait9x16':
      return DataGraphicAspectRatio.portrait9x16;
    case '1:1':
    case 'square1x1':
      return DataGraphicAspectRatio.square1x1;
    default:
      throw DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'Unknown $name: $id',
      );
  }
}

/// Normalized safe-area rectangle for a [DataGraphicAspectRatio].
///
/// Coordinates use a unit canvas with the origin at the top-left,
/// `x` increasing right and `y` increasing down, both in `[0, 1]`.
final class DataGraphicSafeAreaSpec {
  /// Builds the documented safe area for [aspectRatio].
  factory DataGraphicSafeAreaSpec.forAspectRatio(
    DataGraphicAspectRatio aspectRatio,
  ) {
    switch (aspectRatio) {
      case DataGraphicAspectRatio.landscape16x9:
        return const DataGraphicSafeAreaSpec._(
          aspectRatio: DataGraphicAspectRatio.landscape16x9,
          minX: 0.05,
          maxX: 0.95,
          minY: 0.05,
          maxY: 0.95,
        );
      case DataGraphicAspectRatio.portrait9x16:
        return const DataGraphicSafeAreaSpec._(
          aspectRatio: DataGraphicAspectRatio.portrait9x16,
          minX: 0.08,
          maxX: 0.92,
          minY: 0.12,
          maxY: 0.80,
        );
      case DataGraphicAspectRatio.square1x1:
        return const DataGraphicSafeAreaSpec._(
          aspectRatio: DataGraphicAspectRatio.square1x1,
          minX: 0.08,
          maxX: 0.92,
          minY: 0.08,
          maxY: 0.92,
        );
    }
  }

  /// Creates an explicit safe-area rectangle. Edges must be finite,
  /// `0 ≤ min < max ≤ 1` on both axes.
  factory DataGraphicSafeAreaSpec({
    required DataGraphicAspectRatio aspectRatio,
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
      throw DataGraphicException(
        DataGraphicErrorCode.invalidLayout,
        'Safe-area edges must satisfy 0 ≤ min < max ≤ 1, got '
        'x=[$minX, $maxX], y=[$minY, $maxY]',
      );
    }
    return DataGraphicSafeAreaSpec._(
      aspectRatio: aspectRatio,
      minX: left,
      maxX: right,
      minY: top,
      maxY: bottom,
    );
  }

  const DataGraphicSafeAreaSpec._({
    required this.aspectRatio,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  /// Aspect ratio this specification belongs to.
  final DataGraphicAspectRatio aspectRatio;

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
  double get rightInset => canonicalDouble(1.0 - maxX, 'rightInset');

  /// Top inset as a fraction of the frame (`minY`).
  double get topInset => minY;

  /// Bottom inset as a fraction of the frame (`1 - maxY`).
  double get bottomInset => canonicalDouble(1.0 - maxY, 'bottomInset');

  /// Safe-rectangle width (`maxX - minX`).
  ///
  /// Documented preset extents are returned as exact decimal literals
  /// (`0.90`, `0.84`, `0.68`) so `0.95 - 0.05` does not surface as
  /// `0.8999…` in IEEE-754 arithmetic.
  double get width => _documentedExtent(maxX - minX, 'width');

  /// Safe-rectangle height (`maxY - minY`).
  double get height => _documentedExtent(maxY - minY, 'height');

  /// Horizontal center of the safe rectangle.
  double get centerX => canonicalDouble((minX + maxX) / 2.0, 'centerX');

  /// Vertical center of the safe rectangle.
  double get centerY => canonicalDouble((minY + maxY) / 2.0, 'centerY');

  /// Stable wire id (`16:9`, `9:16`, or `1:1`).
  String get aspectRatioId => dataGraphicAspectRatioId(aspectRatio);

  /// Safe rectangle as a [DataGraphicNormRect].
  DataGraphicNormRect get asNormRect =>
      DataGraphicNormRect(left: minX, top: minY, width: width, height: height);

  /// Places a box of size [widthNorm] × [heightNorm] at [anchor]
  /// inside this safe area, then applies a normalized [offsetXNorm] /
  /// [offsetYNorm] translation and clamps the result so it stays
  /// fully inside the safe rectangle.
  ///
  /// When the requested box is larger than the safe area on an axis,
  /// it is shrunk to fit. [DataGraphicLayoutPlacement.clampedToSafeArea]
  /// is `true` whenever the box had to be moved or shrunk.
  DataGraphicLayoutPlacement place({
    required DataGraphicAnchor anchor,
    required double offsetXNorm,
    required double offsetYNorm,
    required double widthNorm,
    required double heightNorm,
  }) {
    final requestedWidth = requireRange(widthNorm, 'widthNorm', 0.0, 1.0);
    final requestedHeight = requireRange(heightNorm, 'heightNorm', 0.0, 1.0);
    final ox = canonicalDouble(offsetXNorm, 'offsetXNorm');
    final oy = canonicalDouble(offsetYNorm, 'offsetYNorm');

    final safeWidth = width;
    final safeHeight = height;
    var boxWidth = requestedWidth;
    var boxHeight = requestedHeight;
    var clamped = false;
    if (boxWidth > safeWidth) {
      boxWidth = safeWidth;
      clamped = true;
    }
    if (boxHeight > safeHeight) {
      boxHeight = safeHeight;
      clamped = true;
    }

    const eps = 1e-12;
    final fillsX = (boxWidth - safeWidth).abs() <= eps;
    final fillsY = (boxHeight - safeHeight).abs() <= eps;
    if (fillsX && fillsY) {
      // A box that fills the safe rectangle can only sit on the safe
      // rectangle itself. Returning [asNormRect] keeps documented
      // edges exact (`0.08`, not `0.08000000000000002`).
      return DataGraphicLayoutPlacement(
        normRect: asNormRect,
        clampedToSafeArea: clamped,
      );
    }

    final anchorX = _anchorX(anchor) + ox;
    final anchorY = _anchorY(anchor) + oy;
    var left = fillsX
        ? minX
        : canonicalDouble(anchorX - boxWidth * anchor.boxAnchorX, 'left');
    var top = fillsY
        ? minY
        : canonicalDouble(anchorY - boxHeight * anchor.boxAnchorY, 'top');

    if (!fillsX && left < minX - eps) {
      left = minX;
      clamped = true;
    }
    if (!fillsY && top < minY - eps) {
      top = minY;
      clamped = true;
    }
    if (!fillsX && left + boxWidth > maxX + eps) {
      left = canonicalDouble(maxX - boxWidth, 'left');
      clamped = true;
    }
    if (!fillsY && top + boxHeight > maxY + eps) {
      top = canonicalDouble(maxY - boxHeight, 'top');
      clamped = true;
    }

    // Pin floating-point dust so the box is representable inside the
    // safe rectangle without treating a flush-to-edge placement as
    // clamped.
    if (left < minX) {
      left = minX;
    }
    if (top < minY) {
      top = minY;
    }
    if (left + boxWidth > maxX) {
      left = canonicalDouble(maxX - boxWidth, 'left');
      if (left < minX) {
        left = minX;
      }
    }
    if (top + boxHeight > maxY) {
      top = canonicalDouble(maxY - boxHeight, 'top');
      if (top < minY) {
        top = minY;
      }
    }

    final rect = DataGraphicNormRect(
      left: left,
      top: top,
      width: boxWidth,
      height: boxHeight,
    );
    return DataGraphicLayoutPlacement(
      normRect: rect,
      clampedToSafeArea: clamped,
    );
  }

  double _anchorX(DataGraphicAnchor anchor) => switch (anchor) {
    DataGraphicAnchor.topLeft ||
    DataGraphicAnchor.centerLeft ||
    DataGraphicAnchor.bottomLeft => minX,
    DataGraphicAnchor.topCenter ||
    DataGraphicAnchor.center ||
    DataGraphicAnchor.bottomCenter => centerX,
    DataGraphicAnchor.topRight ||
    DataGraphicAnchor.centerRight ||
    DataGraphicAnchor.bottomRight => maxX,
  };

  double _anchorY(DataGraphicAnchor anchor) => switch (anchor) {
    DataGraphicAnchor.topLeft ||
    DataGraphicAnchor.topCenter ||
    DataGraphicAnchor.topRight => minY,
    DataGraphicAnchor.centerLeft ||
    DataGraphicAnchor.center ||
    DataGraphicAnchor.centerRight => centerY,
    DataGraphicAnchor.bottomLeft ||
    DataGraphicAnchor.bottomCenter ||
    DataGraphicAnchor.bottomRight => maxY,
  };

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
  factory DataGraphicSafeAreaSpec.fromJson(Object? json) {
    final map = requireObject(json, 'safeArea');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'Unsupported safe-area version: $version',
      );
    }
    return DataGraphicSafeAreaSpec(
      aspectRatio: dataGraphicAspectRatioFromId(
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
      other is DataGraphicSafeAreaSpec &&
      other.aspectRatio == aspectRatio &&
      other.minX == minX &&
      other.maxX == maxX &&
      other.minY == minY &&
      other.maxY == maxY;

  @override
  int get hashCode => Object.hash(aspectRatio, minX, maxX, minY, maxY);

  @override
  String toString() =>
      'DataGraphicSafeAreaSpec($aspectRatioId: '
      'x=[$minX, $maxX], y=[$minY, $maxY])';
}

double _documentedExtent(double raw, String name) {
  final value = canonicalDouble(raw, name);
  const documented = <double>[0.90, 0.84, 0.68];
  for (final exact in documented) {
    if ((value - exact).abs() <= 1e-12) {
      return exact;
    }
  }
  return value;
}

/// Result of placing a graphic box inside a [DataGraphicSafeAreaSpec].
final class DataGraphicLayoutPlacement {
  /// Creates a placement snapshot.
  const DataGraphicLayoutPlacement({
    required this.normRect,
    required this.clampedToSafeArea,
  });

  /// Layout box after safe-area clamping, in unit coordinates.
  final DataGraphicNormRect normRect;

  /// Whether the box had to be moved or shrunk to stay inside the
  /// safe rectangle.
  final bool clampedToSafeArea;

  @override
  bool operator ==(Object other) =>
      other is DataGraphicLayoutPlacement &&
      other.normRect == normRect &&
      other.clampedToSafeArea == clampedToSafeArea;

  @override
  int get hashCode => Object.hash(normRect, clampedToSafeArea);
}
