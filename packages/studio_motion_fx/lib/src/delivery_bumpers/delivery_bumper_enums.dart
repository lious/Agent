/// Enumerations for the delivery-bumper planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'delivery_bumper_exceptions.dart';

/// Layer role of a timed packaging segment.
enum DeliveryBumperLayerRole {
  /// Opening bumper / program slate at the head of the show.
  openBumper('open_bumper'),

  /// Speaker name / title supers (lower third).
  lowerThird('lower_third'),

  /// Closing end card at the tail of the show.
  endCard('end_card');

  /// Creates a role with a stable wire [id].
  const DeliveryBumperLayerRole(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses a role from its wire [id].
  static DeliveryBumperLayerRole fromId(String id) {
    for (final value in DeliveryBumperLayerRole.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      'Unknown delivery-bumper layer role: $id',
    );
  }
}

/// Whether the compiled graph is a short RGB preview or a full export.
enum DeliveryBumperOutputIntent {
  /// RGB preview (`rgb24`), optional safe-zone guide.
  preview('preview'),

  /// Delivery graph (`yuv420p`), no safe-zone guide.
  export('export');

  /// Creates an intent with a stable wire [id].
  const DeliveryBumperOutputIntent(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses an intent from its wire [id].
  static DeliveryBumperOutputIntent fromId(String id) {
    for (final value in DeliveryBumperOutputIntent.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      'Unknown delivery-bumper output intent: $id',
    );
  }
}

/// Derived frame orientation from the requested width and height.
enum DeliveryBumperOrientation {
  /// Width is strictly greater than height.
  landscape('landscape'),

  /// Height is strictly greater than width.
  portrait('portrait'),

  /// Width equals height.
  square('square');

  /// Creates an orientation with a stable wire [id].
  const DeliveryBumperOrientation(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses an orientation from its wire [id].
  static DeliveryBumperOrientation fromId(String id) {
    for (final value in DeliveryBumperOrientation.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      'Unknown delivery-bumper orientation: $id',
    );
  }

  /// Derives the orientation of a [width] × [height] frame.
  static DeliveryBumperOrientation fromSize(int width, int height) {
    if (width > height) {
      return DeliveryBumperOrientation.landscape;
    }
    if (height > width) {
      return DeliveryBumperOrientation.portrait;
    }
    return DeliveryBumperOrientation.square;
  }
}
