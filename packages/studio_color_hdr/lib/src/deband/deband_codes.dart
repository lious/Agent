/// Error codes, warning codes and numeric defaults for the Increment
/// 29.03 deband planner. Kept local so the shared package code table
/// stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// threshold / range override, or (de)serializing planner types.
const debandInvalid = 'DEBAND_INVALID';

/// [DebandRequest.presetId] is not one of the four catalog
/// identifiers.
const debandUnknownPreset = 'DEBAND_UNKNOWN_PRESET';

/// A caller-supplied plane threshold was outside `[3e-05, 0.5]` and
/// was clamped into that inclusive FFmpeg 7.1.5 range.
const debandThresholdClamped = 'DEBAND_THRESHOLD_CLAMPED';

/// A caller-supplied `range` was outside the documented
/// dart2js-safe window `[-65535, 65535]` and was clamped into that
/// inclusive range (a verified-accepted subset of the native
/// `INT_MIN`–`INT_MAX` option span).
const debandRangeClamped = 'DEBAND_RANGE_CLAMPED';

/// The plan emits an FFmpeg `deband` filter using the resolved
/// threshold / range / blur / coupling contract. No banding
/// detection score is invented.
const debandApplied = 'DEBAND_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. This planner never invents a banding detection
/// intensity.
const debandReportOnly = 'DEBAND_REPORT_ONLY';

/// Inclusive FFmpeg 7.1.5 minimum for `1thr`–`4thr` (`3e-05`).
const debandMinThreshold = 0.00003;

/// Inclusive FFmpeg 7.1.5 maximum for `1thr`–`4thr`.
const debandMaxThreshold = 0.5;

/// FFmpeg 7.1.5 default plane threshold, and the catalog
/// `subtle_deband` contract.
const debandDefaultThreshold = 0.02;

/// Catalog `medium_deband` plane threshold. Slightly above the
/// default, still inside `[3e-05, 0.5]`.
const debandMediumThreshold = 0.04;

/// Catalog `strong_deband` plane threshold. Still well below `0.5`.
const debandStrongThreshold = 0.08;

/// Inclusive planner minimum for `range`. Matches
/// [debandMaxDimension] in magnitude so a sample offset cannot
/// exceed a legal frame edge. Negative values keep FFmpeg's exact
/// absolute-distance meaning.
const debandMinRange = -65535;

/// Inclusive planner maximum for `range`.
const debandMaxRange = 65535;

/// FFmpeg 7.1.5 default `range`, and the catalog `subtle_deband`
/// contract.
const debandDefaultRange = 16;

/// Catalog `medium_deband` range. Slightly above the default, still
/// inside `[-65535, 65535]`.
const debandMediumRange = 24;

/// Catalog `strong_deband` range.
const debandStrongRange = 32;

/// FFmpeg 7.1.5 default `blur` (enabled). Catalog apply presets
/// keep this default (`blur=1` in the locked graph).
const debandDefaultBlur = true;

/// FFmpeg 7.1.5 default `coupling` (disabled).
const debandDefaultCoupling = false;

/// Comparison epsilon for floating-point clamp decisions.
const debandEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const debandMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const debandMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame count (duration × frame rate, rounded).
const debandMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const debandMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const debandMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const debandMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const debandMaxDurationSeconds = 86400.0;

/// Schema id written into deband plans (Increment 29.03).
const debandSchemaVersion = 'studio.deband.v1';
