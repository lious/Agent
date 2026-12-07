/// Phase 36.04 audio finisher-bake contracts, plus the
/// deterministic planner that stitches already-landed
/// [DynaudnormPlanner] / [ApadPlanner] locked short graphs into an
/// export-bound `filter_complex` with rewritten intermediate pads
/// and a single `[aout]` endpoint.
/// Web-safe: no dart:io.
///
/// Domain default order is dynaudnorm (short-window locked graph,
/// original pad `dn_out`) then apad (`pad_dur` / `whole_dur`,
/// original pad `ap_out`). Callers may choose whether to include a
/// segment but must not silently swap that order — illegal order
/// and unknown ids return [AudioFinisherBakeError.invalidBakeSpecCode]
/// with an empty graph. Skipped segments (`report_only`, empty
/// graph, insufficient / failed child plan) occupy no pad; when
/// every segment is skipped the bake graph is empty and the plan
/// carries [AudioFinisherBakeError.insufficientBakeSpecCode].
///
/// The locked default chain
/// `audio_bake_dynaudnorm_mild_then_apad_1s` emits:
/// `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]`
///
/// This module never hand-writes a second `dynaudnorm=` / `apad=`
/// semantic, never emits a bare `apad` or `loudnorm`, never changes
/// sample rate or channel count, never claims V-024, never launches
/// FFmpeg, and never occupies `audioPad*` / `p35-apad-*` /
/// `dynaudNorm*` / `p34-dynaudnorm-*` or workbench `finisherBake*` /
/// `p36-bake-*` (reserved for 36.05). ADR 0550 is deferred to the
/// parent merge.
library;

export 'finisher_bake_error.dart';
export 'finisher_bake_filter.dart';
export 'finisher_bake_input.dart';
export 'finisher_bake_plan.dart';
export 'finisher_bake_planner.dart';
export 'finisher_bake_preset.dart';
export 'finisher_bake_preset_id.dart';
export 'finisher_bake_warning.dart';
