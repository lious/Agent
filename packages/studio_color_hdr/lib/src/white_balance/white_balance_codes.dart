/// Error codes, warning codes and numeric defaults for the Increment
/// 27.03 kelvin white-balance apply planner. Kept local so the shared
/// package code table stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// Kelvin / mix / pl override, or (de)serializing planner types.
const whiteBalanceInvalid = 'WHITE_BALANCE_INVALID';

/// [WhiteBalanceRequest.presetId] is not one of the four catalog
/// identifiers.
const whiteBalanceUnknownPreset = 'WHITE_BALANCE_UNKNOWN_PRESET';

/// A caller-supplied Kelvin was outside the FFmpeg 7.1.5 legal range
/// and was clamped into `[1000, 40000]`.
const whiteBalanceKelvinClamped = 'WHITE_BALANCE_KELVIN_CLAMPED';

/// A caller-supplied `mix` or `pl` was outside `[0, 1]` and was
/// clamped into that inclusive range.
const whiteBalanceMixPlClamped = 'WHITE_BALANCE_MIX_PL_CLAMPED';

/// The plan emits an FFmpeg `colortemperature` filter using the
/// resolved Kelvin / mix / pl contract.
const whiteBalanceApplied = 'WHITE_BALANCE_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. This planner never invents an AWB detection timestamp.
const whiteBalanceReportOnly = 'WHITE_BALANCE_REPORT_ONLY';

/// Inclusive FFmpeg 7.1.5 `colortemperature` Kelvin minimum.
const whiteBalanceMinKelvin = 1000.0;

/// Inclusive FFmpeg 7.1.5 `colortemperature` Kelvin maximum.
const whiteBalanceMaxKelvin = 40000.0;

/// FFmpeg 7.1.5 default `colortemperature` Kelvin.
const whiteBalanceDefaultKelvin = 6500.0;

/// Daylight catalog Kelvin (`daylight_5600`).
const whiteBalanceDaylightKelvin = 5600.0;

/// Tungsten catalog Kelvin (`tungsten_3200`).
const whiteBalanceTungstenKelvin = 3200.0;

/// Cloudy / daylight-reference catalog Kelvin (`cloudy_6500`).
const whiteBalanceCloudyKelvin = 6500.0;

/// Inclusive FFmpeg 7.1.5 `mix` / `pl` minimum.
const whiteBalanceMinMixPl = 0.0;

/// Inclusive FFmpeg 7.1.5 `mix` / `pl` maximum.
const whiteBalanceMaxMixPl = 1.0;

/// Catalog default `mix` for the three apply presets.
const whiteBalanceDefaultMix = 1.0;

/// Catalog default `pl` (preserve lightness) for the three apply
/// presets.
const whiteBalanceDefaultPl = 0.0;

/// Comparison epsilon for floating-point clamp decisions.
const whiteBalanceEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const whiteBalanceMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const whiteBalanceMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame count (duration × frame rate, rounded).
const whiteBalanceMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const whiteBalanceMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const whiteBalanceMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const whiteBalanceMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const whiteBalanceMaxDurationSeconds = 86400.0;

/// Schema id written into white-balance plans (Increment 27.03).
const whiteBalanceSchemaVersion = 'studio.white_balance.v1';
