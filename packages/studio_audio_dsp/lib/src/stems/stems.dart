/// Phase 17.01 multi-stem mix templates, Music & Effects export, and
/// master-bus headroom auditor with an FFmpeg 7.1.5 filter-graph
/// compiler. Web-safe: this library does not import dart:io.
///
/// This library plans a validated multi-stem mix (dialogue / music /
/// sfx / ambience), compiles deterministic Full Master, M&E, and
/// per-stem graphs (`volume` + optional `highpass` / `lowpass` /
/// constant-power `pan`, `amix=normalize=0`, `alimiter` with
/// `level=false:latency=true`), and audits mix-bus headroom. It does
/// not run FFmpeg and does not enable a limiter on any default export
/// path — callers opt in by compiling a [StemMasteringPlan].
library;

export 'audio_stem_role.dart';
export 'compiled_stem_mix_graph.dart';
export 'stem_channel_rule.dart';
export 'stem_mastering_audit_report.dart';
export 'stem_mastering_planner.dart';
export 'stem_mix_template.dart';
export 'stem_track_input.dart';
