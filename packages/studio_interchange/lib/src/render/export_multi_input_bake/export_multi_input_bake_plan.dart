/// Preflight plan result. Web-safe.
library;

import 'export_multi_input_bake_models.dart';

/// Result of [ExportMultiInputBakePreflight.plan].
final class ExportMultiInputBakePlan {
  const ExportMultiInputBakePlan({
    required this.ok,
    required this.isNoOp,
    required this.issues,
    this.coverageNotes = const <String>[],
    this.canonical,
  });

  /// True when bake may proceed (or no bake / single input → no-op).
  final bool ok;

  /// True when preflight does not constrain encode (empty bake, <2 inputs).
  final bool isNoOp;

  final List<ExportMultiInputBakeIssue> issues;

  final List<String> coverageNotes;

  /// Canonical facts shared by all inputs when [ok] and not [isNoOp].
  final ExportMultiInputStreamFacts? canonical;

  bool get isInhomogeneous => issues.any(
        (i) => i.code == ExportMultiInputBakeIssueCode.inhomogeneous,
      );

  bool get isProbeFailed => issues.any(
        (i) => i.code == ExportMultiInputBakeIssueCode.probeFailed,
      );
}
