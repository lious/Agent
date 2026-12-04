/// Error codes, warning codes and numeric defaults for the Increment
/// 25.03 deflicker planner. Kept local so the shared package code
/// table stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// luma series, or (de)serializing planner types.
const deflickerInvalid = 'DEFLICKER_INVALID';

/// [DeflickerRequest.presetId] is not one of the four catalog
/// identifiers.
const deflickerUnknownPreset = 'DEFLICKER_UNKNOWN_PRESET';

/// No per-frame luma series was supplied. A repair preset still
/// emits the catalogued `deflicker` filter; this is not a claim
/// that flicker was measured.
const deflickerNoLumaSeries = 'DEFLICKER_NO_LUMA_SERIES';

/// Optional luma series is shorter or longer than the frame count
/// implied by duration × frame rate. Metrics use the supplied
/// samples as-is.
const deflickerLumaCountMismatch = 'DEFLICKER_LUMA_COUNT_MISMATCH';

/// Measured frame-to-frame luma change is below the weak-flicker
/// threshold, so the repair filter is withheld.
const deflickerFlickerWeak = 'DEFLICKER_FLICKER_WEAK';

/// Measured frame-to-frame luma change is at or above the threshold;
/// a repair preset will emit `deflicker`.
const deflickerFlickerDetected = 'DEFLICKER_FLICKER_DETECTED';

/// The plan is report-only: flicker may be measured, but no filter
/// is emitted and pixels stay unchanged.
const deflickerReportOnly = 'DEFLICKER_REPORT_ONLY';

/// Inclusive FFmpeg 7.1.5 `deflicker` window minimum (`size` / `s`).
const deflickerMinWindowSize = 2;

/// Inclusive FFmpeg 7.1.5 `deflicker` window maximum (`size` / `s`).
const deflickerMaxWindowSize = 129;

/// FFmpeg 7.1.5 default `deflicker` window size.
const deflickerDefaultWindowSize = 5;

/// Short interview / practical-light window (arithmetic or median).
const deflickerInterviewWindowSize = 5;

/// Longer timelapse smoothing window.
const deflickerTimelapseWindowSize = 25;

/// Conservative archival window (closer to the legal minimum).
const deflickerArchivalWindowSize = 3;

/// Mean absolute frame-to-frame luma delta at or below this value
/// (normalized 0..1) is treated as too weak to justify a repair
/// filter. One 8-bit code of average change.
const deflickerWeakFlickerThreshold = 1.0 / 255.0;

/// Comparison epsilon for floating-point metric decisions.
const deflickerEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const deflickerMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const deflickerMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame count (duration × frame rate, rounded).
const deflickerMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second). Allows slow
/// compiled timelapses while staying strictly positive.
const deflickerMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const deflickerMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds. Combined with the frame
/// rate this must still yield at least two frames.
const deflickerMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const deflickerMaxDurationSeconds = 86400.0;

/// Schema id written into deflicker plans (Increment 25.03).
const deflickerSchemaVersion = 'studio.deflicker.v1';
