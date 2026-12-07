/// Deterministic motion finisher-bake planner.
///
/// Chains already-landed keep-size planners in this package
/// ([SmartblurPlanner], [DblurPlanner]) into one export-bound
/// `filter_complex` with rewritten intermediate pads (`mf0`, `mf1`, …)
/// and a final `[vout]`. The default chain `motion_bake_smartblur_mild`
/// is bit-identical to the Phase 35.01 mild smartblur graph. Segments
/// that are `report_only`, empty, or insufficient are skipped; when
/// every segment is skipped the bake graph is empty with
/// `insufficientBakeSpec`. Unknown / forbidden segment ids (including
/// `social_fit`) yield `invalidBakeSpec` and an empty graph.
///
/// The planner never hand-writes a second `smartblur=` / `dblur=`
/// semantic, never emits `enable=`, never launches FFmpeg, and never
/// substitutes `gblur`, `avgblur`, `boxblur`, or `hqdn3d`. Web-safe:
/// no `dart:io`.
library;

export 'finisher_bake_enums.dart';
export 'finisher_bake_exceptions.dart';
export 'finisher_bake_plan.dart';
export 'finisher_bake_planner.dart';
export 'finisher_bake_preset.dart';
export 'finisher_bake_request.dart';
