/// Enumerations for the keep-edge soft blur planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'smartblur_exceptions.dart';

/// Whether [SmartblurPlan.filterGraph] is compiled for export or preview.
enum SmartblurOutputIntent {
  /// Labeled export graph ending in `format=yuv420p`.
  export('export'),

  /// Labeled preview graph ending in `format=rgb24`.
  preview('preview');

  /// Creates an output intent with its stable [id].
  const SmartblurOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an output intent by [id], trimming surrounding whitespace.
  static SmartblurOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'intent must be a non-empty string',
      );
    }
    for (final value in SmartblurOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw SmartblurException(
      SmartblurErrorCode.invalidField,
      '$name "$trimmed" is not a supported smartblur output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled smartblur plan.
enum SmartblurWarningCode {
  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// Missing strength, or `ls=0`; empty graph.
  insufficientSmartblurSpec('insufficient_smartblur_spec'),

  /// Out-of-range radius, strength or threshold; empty graph, not clamped.
  invalidSmartblurSpec('invalid_smartblur_spec'),

  /// Request declaration override differs from the preset.
  declarationOverride('declaration_override');

  /// Creates a warning code with its stable [id].
  const SmartblurWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static SmartblurWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'code must be a non-empty string',
      );
    }
    for (final value in SmartblurWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw SmartblurException(
      SmartblurErrorCode.invalidField,
      '$name "$trimmed" is not a supported smartblur warning',
    );
  }
}
