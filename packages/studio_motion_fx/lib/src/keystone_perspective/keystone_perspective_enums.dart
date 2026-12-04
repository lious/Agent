/// Enumerations for the keystone-perspective planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'keystone_perspective_exceptions.dart';

/// FFmpeg `perspective` interpolation. Only `linear` and `cubic`.
enum KeystonePerspectiveInterpolation {
  /// FFmpeg `interpolation=linear` (the planner default).
  linear('linear'),

  /// FFmpeg `interpolation=cubic`.
  cubic('cubic');

  /// Creates an interpolation with its stable [id].
  const KeystonePerspectiveInterpolation(this.id);

  /// Stable identifier, also the FFmpeg token.
  final String id;

  /// Looks up an interpolation by [id], trimming surrounding whitespace.
  static KeystonePerspectiveInterpolation fromId(
    String id, [
    String name = 'interpolation',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in KeystonePerspectiveInterpolation.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name "$trimmed" is not a supported keystone interpolation',
    );
  }
}

/// Whether [KeystonePerspectivePlan.filterGraph] is the preview or export graph.
enum KeystonePerspectiveOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const KeystonePerspectiveOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static KeystonePerspectiveOutputIntent fromId(
    String id, [
    String name = 'intent',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in KeystonePerspectiveOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name "$trimmed" is not a supported keystone-perspective output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled keystone plan.
enum KeystonePerspectiveWarningCode {
  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// Missing or incomplete corners; empty graph, no identity `perspective`.
  insufficientKeystoneSpec('insufficient_keystone_spec'),

  /// Complete but illegal corners; empty graph, no degenerate `perspective`.
  invalidKeystoneSpec('invalid_keystone_spec');

  /// Creates a warning code with its stable [id].
  const KeystonePerspectiveWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static KeystonePerspectiveWarningCode fromId(
    String id, [
    String name = 'code',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw KeystonePerspectiveException(
        KeystonePerspectiveErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in KeystonePerspectiveWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name "$trimmed" is not a supported keystone-perspective warning',
    );
  }
}
