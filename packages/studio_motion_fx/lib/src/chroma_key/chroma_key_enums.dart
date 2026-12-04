/// Enumerations for the chroma-key / despill planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'chroma_key_exceptions.dart';

/// Built-in or custom screen-color family used to pick a despill type.
enum ChromaKeyScreenKind {
  /// Standard or custom green-screen key.
  green('green'),

  /// Standard or custom blue-screen key.
  blue('blue'),

  /// Caller-supplied RGB that is not a built-in green or blue.
  custom('custom');

  /// Creates a kind with a stable wire [id].
  const ChromaKeyScreenKind(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses a kind from its wire [id].
  static ChromaKeyScreenKind fromId(String id) {
    for (final value in ChromaKeyScreenKind.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw ChromaKeyException(
      ChromaKeyErrorCode.invalidField,
      'Unknown chroma-key screen kind: $id',
    );
  }
}

/// Replacement background mode.
enum ChromaKeyBackgroundKind {
  /// A generated solid color source.
  solid('solid'),

  /// A second FFmpeg input (scaled to the output frame).
  secondInput('second_input');

  /// Creates a kind with a stable wire [id].
  const ChromaKeyBackgroundKind(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses a kind from its wire [id].
  static ChromaKeyBackgroundKind fromId(String id) {
    for (final value in ChromaKeyBackgroundKind.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw ChromaKeyException(
      ChromaKeyErrorCode.invalidField,
      'Unknown chroma-key background kind: $id',
    );
  }
}

/// Whether the compiled graph is a short RGB preview or a full export.
enum ChromaKeyOutputIntent {
  /// RGB still / short preview (`colorkey`, `rgb24`).
  preview('preview'),

  /// Delivery graph (`chromakey`, `yuv420p`).
  export('export');

  /// Creates an intent with a stable wire [id].
  const ChromaKeyOutputIntent(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses an intent from its wire [id].
  static ChromaKeyOutputIntent fromId(String id) {
    for (final value in ChromaKeyOutputIntent.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw ChromaKeyException(
      ChromaKeyErrorCode.invalidField,
      'Unknown chroma-key output intent: $id',
    );
  }
}

/// Spill-suppression color family forwarded to FFmpeg `despill=type=`.
enum ChromaKeyDespillType {
  /// Suppress leftover green spill.
  green('green'),

  /// Suppress leftover blue spill.
  blue('blue');

  /// Creates a type with a stable wire [id].
  const ChromaKeyDespillType(this.id);

  /// Stable JSON / wire identifier (also the FFmpeg `despill` type).
  final String id;

  /// Parses a type from its wire [id].
  static ChromaKeyDespillType fromId(String id) {
    for (final value in ChromaKeyDespillType.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw ChromaKeyException(
      ChromaKeyErrorCode.invalidField,
      'Unknown chroma-key despill type: $id',
    );
  }
}
