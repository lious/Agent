/// Color finisher-bake planner (Increment 36.03).
///
/// Composes already-landed [ExposurePlanner] / [ColorholdPlanner]
/// locked short graphs into an export-bound `filter_complex` with
/// rewritten intermediate pads and a single `[vout]` endpoint. It
/// does not hand-write a second set of `exposure=` / `colorhold=`
/// semantics, does not invent automatic metering or key-color
/// detection, does not emit `selectivecolor` / `eq` / `hue` /
/// `vibrance` / `chromashift`, and does not launch FFmpeg.
///
/// Domain default order is exposure (no trailing `format=yuv420p`,
/// ADR 0539) then colorhold with the full
/// `format=gbrp,…,format=yuv420p` sandwich (ADR 0544). Omitting
/// `format=gbrp` is forbidden. Skipped segments (`report_only`,
/// empty graph, insufficient / failed child plan) occupy no pad;
/// when every segment is skipped the bake graph is empty and the
/// plan carries [insufficientBakeSpec].
///
/// Workbench / state prefixes are `colorFinisherBake*` /
/// `p36-color-bake-*`, never `colorHold*`, `p35-colorhold-*`,
/// `exposureComp*`, `p34-exposure-*`, `chromaShift*` or
/// `chromaNr*`. The workbench default suggestion is
/// `color_bake_colorhold_red`.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing exposure / colorhold
/// planners. ADR 0549 is deferred to the parent merge.
library;

export 'finisher_bake_codes.dart';
export 'finisher_bake_models.dart';
export 'finisher_bake_planner.dart';
export 'finisher_bake_preset.dart';
