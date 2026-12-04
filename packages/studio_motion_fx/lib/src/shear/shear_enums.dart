/// Enumerations for the keep-size shear planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'shear_exceptions.dart';

/// FFmpeg `shear` interpolation written on `interp=`.
///
/// Only [bilinear] and [nearest] exist on this host. Built-in apply
/// presets lock [bilinear]. [nearest] is legal on a custom preset
/// only when it is written explicitly in the graph.
enum ShearInterpolation {
  /// Bilinear interpolation (`interp=bilinear`).
  bilinear('bilinear'),

  /// Nearest-neighbour interpolation (`interp=nearest`).
  nearest('nearest');

  /// Creates an interpolation with its stable FFmpeg [id].
  const ShearInterpolation(this.id);

  /// FFmpeg `interp=` identifier.
  final String id;

  /// Looks up an interpolation by [id], trimming surrounding whitespace.
  static ShearInterpolation fromId(String id, [String name = 'interp']) {
    final parsed = tryFromId(id);
    if (parsed != null) {
      return parsed;
    }
    final trimmed = id.trim();
    throw ShearException(
      trimmed.isEmpty
          ? ShearErrorCode.invalidField
          : ShearErrorCode.invalidShearSpec,
      trimmed.isEmpty
          ? '$name must be a non-empty string'
          : '$name "$trimmed" is not a supported shear interpolation',
    );
  }

  /// Returns the matching interpolation, or `null` when [id] is empty
  /// or not `bilinear` / `nearest`.
  static ShearInterpolation? tryFromId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    for (final value in ShearInterpolation.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    return null;
  }
}

/// Whether [ShearPlan.filterGraph] is compiled for export or preview.
enum ShearOutputIntent {
  /// Labeled export graph ending in `format=yuv420p`.
  export('export'),

  /// Labeled preview graph ending in `format=rgb24`.
  preview('preview');

  /// Creates an output intent with its stable [id].
  const ShearOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an output intent by [id], trimming surrounding whitespace.
  static ShearOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'intent must be a non-empty string',
      );
    }
    for (final value in ShearOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw ShearException(
      ShearErrorCode.invalidField,
      '$name "$trimmed" is not a supported shear output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled shear plan.
enum ShearWarningCode {
  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// Missing complete declaration, or both factors are zero; empty graph.
  insufficientShearSpec('insufficient_shear_spec'),

  /// Out-of-range factor or illegal `interp` / `fillcolor`; empty graph.
  invalidShearSpec('invalid_shear_spec'),

  /// Request factor / fill / interpolation override differs from the preset.
  declarationOverride('declaration_override');

  /// Creates a warning code with its stable [id].
  const ShearWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static ShearWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'code must be a non-empty string',
      );
    }
    for (final value in ShearWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw ShearException(
      ShearErrorCode.invalidField,
      '$name "$trimmed" is not a supported shear warning',
    );
  }
}
