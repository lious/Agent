/// Enumerations for the keep-size directional blur planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dblur_exceptions.dart';

/// Whether [DblurPlan.filterGraph] is compiled for export or preview.
enum DblurOutputIntent {
  /// Labeled export graph ending in `format=yuv420p`.
  export('export'),

  /// Labeled preview graph ending in `format=rgb24`.
  preview('preview');

  /// Creates an output intent with its stable [id].
  const DblurOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an output intent by [id], trimming surrounding whitespace.
  static DblurOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'intent must be a non-empty string',
      );
    }
    for (final value in DblurOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DblurException(
      DblurErrorCode.invalidField,
      '$name "$trimmed" is not a supported dblur output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled dblur plan.
enum DblurWarningCode {
  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// Missing radius, or `radius=0`; empty graph.
  insufficientDblurSpec('insufficient_dblur_spec'),

  /// Out-of-range angle or radius; empty graph, not clamped.
  invalidDblurSpec('invalid_dblur_spec'),

  /// Request angle / radius override differs from the preset.
  declarationOverride('declaration_override');

  /// Creates a warning code with its stable [id].
  const DblurWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static DblurWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const DblurException(
        DblurErrorCode.invalidField,
        'code must be a non-empty string',
      );
    }
    for (final value in DblurWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DblurException(
      DblurErrorCode.invalidField,
      '$name "$trimmed" is not a supported dblur warning',
    );
  }
}
