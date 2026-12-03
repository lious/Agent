/// Safe-area anchors for data-driven motion graphics.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_exceptions.dart';

/// Nine-point safe-area anchor used to place a graphic inside the
/// aspect-ratio safe rectangle.
///
/// Stable wire keys are the enum names (`topLeft`, `bottomCenter`, …).
enum DataGraphicAnchor {
  /// Top-left corner of the safe rectangle.
  topLeft,

  /// Top-center of the safe rectangle.
  topCenter,

  /// Top-right corner of the safe rectangle.
  topRight,

  /// Center-left of the safe rectangle.
  centerLeft,

  /// Center of the safe rectangle.
  center,

  /// Center-right of the safe rectangle.
  centerRight,

  /// Bottom-left corner of the safe rectangle.
  bottomLeft,

  /// Bottom-center of the safe rectangle.
  bottomCenter,

  /// Bottom-right corner of the safe rectangle.
  bottomRight;

  /// Stable wire key, identical to [name].
  String get wireKey => name;

  /// Horizontal box-anchor in `[0, 1]`: `0` pins the left edge, `0.5`
  /// the center, `1` the right edge.
  double get boxAnchorX => switch (this) {
    DataGraphicAnchor.topLeft ||
    DataGraphicAnchor.centerLeft ||
    DataGraphicAnchor.bottomLeft => 0.0,
    DataGraphicAnchor.topCenter ||
    DataGraphicAnchor.center ||
    DataGraphicAnchor.bottomCenter => 0.5,
    DataGraphicAnchor.topRight ||
    DataGraphicAnchor.centerRight ||
    DataGraphicAnchor.bottomRight => 1.0,
  };

  /// Vertical box-anchor in `[0, 1]`: `0` pins the top edge, `0.5`
  /// the center, `1` the bottom edge.
  double get boxAnchorY => switch (this) {
    DataGraphicAnchor.topLeft ||
    DataGraphicAnchor.topCenter ||
    DataGraphicAnchor.topRight => 0.0,
    DataGraphicAnchor.centerLeft ||
    DataGraphicAnchor.center ||
    DataGraphicAnchor.centerRight => 0.5,
    DataGraphicAnchor.bottomLeft ||
    DataGraphicAnchor.bottomCenter ||
    DataGraphicAnchor.bottomRight => 1.0,
  };

  /// Parses a stable wire key. Unknown or empty values are rejected.
  static DataGraphicAnchor parse(String raw, {String name = 'anchor'}) {
    switch (raw) {
      case 'topLeft':
        return DataGraphicAnchor.topLeft;
      case 'topCenter':
        return DataGraphicAnchor.topCenter;
      case 'topRight':
        return DataGraphicAnchor.topRight;
      case 'centerLeft':
        return DataGraphicAnchor.centerLeft;
      case 'center':
        return DataGraphicAnchor.center;
      case 'centerRight':
        return DataGraphicAnchor.centerRight;
      case 'bottomLeft':
        return DataGraphicAnchor.bottomLeft;
      case 'bottomCenter':
        return DataGraphicAnchor.bottomCenter;
      case 'bottomRight':
        return DataGraphicAnchor.bottomRight;
      default:
        throw DataGraphicException(
          DataGraphicErrorCode.invalidField,
          '$name must be a known safe-area anchor; got "$raw"',
        );
    }
  }
}
