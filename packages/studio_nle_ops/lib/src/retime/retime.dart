/// Phase 14.01 timeline speed-ramp, freeze / reverse, and optical-flow
/// retime contracts, plus the FFmpeg 7.1.5 filter-graph compiler.
/// Web-safe: this library does not import dart:io.
///
/// The planner compiles a validated [SpeedRampRetimeSpec] into
/// deterministic `-vf` / `-af` (or `-filter_complex`) strings. It does
/// not run FFmpeg and does not import dart:io.
library;

export 'atempo_chain.dart';
export 'retime_frame_interp_mode.dart';
export 'retime_segments.dart';
export 'speed_ramp_curve.dart';
export 'speed_ramp_point.dart';
export 'speed_ramp_retime_planner.dart';
