/// Phase 13.01 professional audio dynamics FX chain contracts and
/// FFmpeg 7.1.5 filter-graph compiler. Web-safe: no dart:io.
///
/// This library compiles a validated, ordered effect chain (parametric
/// EQ, noise gate, compressor, de-esser, optional safety limiter) into
/// a deterministic FFmpeg `-af` string. It does not run FFmpeg, does
/// not import dart:io, and does not enable a limiter on a default
/// export path — callers opt in by including an [AudioFxLimiterSpec].
library;

export 'audio_fx_chain_planner.dart';
export 'audio_fx_chain_spec.dart';
export 'audio_fx_limiter_spec.dart';
export 'audio_fx_preset.dart';
export 'audio_fx_stage.dart';
export 'deesser_spec.dart';
export 'dynamics_compressor_spec.dart';
export 'noise_gate_spec.dart';
export 'parametric_eq_band.dart';
