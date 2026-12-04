/// Phase 19.01 multicam timecode and audio-envelope alignment
/// engine with deterministic FFmpeg 7.1.5 `adelay` / `amix` planning.
/// Web-safe: this library does not import dart:io.
///
/// Offset sign convention: a secondary camera that started recording
/// 650 ms later than the reference has `relativeOffsetMs = +650`. The
/// unified timeline is shifted so the earliest camera starts at
/// `0.0` ms; `timelineStartMs` is the FFmpeg `adelay` in milliseconds.
/// This library does not run FFmpeg.
library;

export 'camera_align_filter.dart';
export 'camera_sync_alignment.dart';
export 'common_overlap_window.dart';
export 'multicam_camera_track.dart';
export 'multicam_sync_config.dart';
export 'multicam_sync_drift_warning.dart';
export 'multicam_sync_engine.dart';
export 'multicam_sync_method.dart';
export 'multicam_sync_plan.dart';
export 'multicam_sync_strategy.dart';
export 'normalized_cross_correlation.dart';
export 'smpte_timecode.dart';
