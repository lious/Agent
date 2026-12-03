/// Error codes, warning codes and well-known defaults for batch-shot
/// exposure / white-balance statistics and synchronization planning.
/// Kept local to this increment so the shared package code table
/// stays untouched.
library;

/// Deterministic failure while constructing, sampling or
/// (de)serializing a [ShotExposureWhiteBalanceStats].
const shotExposureWhiteBalanceStatsInvalid =
    'SHOT_EXPOSURE_WHITE_BALANCE_STATS_INVALID';

/// Deterministic failure while constructing a planner config, a
/// correction, a report, or while planning a batch sync.
const batchColorSyncInvalid = 'BATCH_COLOR_SYNC_INVALID';

/// Raw exposure difference exceeds the configured extreme threshold.
const extremeExposureDeltaCode = 'EXTREME_EXPOSURE_DELTA';

/// Raw correlated color-temperature difference exceeds the configured
/// extreme threshold.
const extremeTemperatureDeltaCode = 'EXTREME_TEMPERATURE_DELTA';

/// Raw tint difference exceeds the configured extreme threshold.
const extremeTintDeltaCode = 'EXTREME_TINT_DELTA';

/// Skin-tone protection reduced the white-balance correction.
const skinProtectionLimitedCode = 'SKIN_PROTECTION_LIMITED';

/// The shot's luma range is below the low-dynamic-range threshold.
const lowDynamicRangeCode = 'LOW_DYNAMIC_RANGE';

/// Applying the planned correction risks super-black or super-white
/// clipping.
const clippingRiskCode = 'CLIPPING_RISK';

/// One or more correction dimensions were clamped to the configured
/// per-shot maximum.
const correctionClampedCode = 'CORRECTION_CLAMPED';

/// Inclusive CCT guardrail, in Kelvin.
const minTemperatureKelvin = 2000.0;
const maxTemperatureKelvin = 12000.0;

/// Inclusive green–magenta tint guardrail (positive is green).
const minTint = -100.0;
const maxTint = 100.0;

/// Inclusive exposure EV guardrail (relative to 18% gray).
const minExposureEv = -20.0;
const maxExposureEv = 20.0;

/// Rec.709 / scene-linear 18% mid-gray used as the EV zero point.
const referenceGrayLuma = 0.18;

/// CIE D65 nominal CCT used as the equal-energy Rec.709 white
/// reference, in Kelvin.
const d65TemperatureKelvin = 6504.0;

/// Floor applied to luma before taking `log2` so a black frame stays
/// inside the EV guardrail (`log2(1e-6 / 0.18) ≈ -17.46`).
const exposureLumaFloor = 1e-6;

/// Default per-shot exposure clamp, in EV.
const defaultMaxExposureEvDelta = 2.0;

/// Default per-shot CCT clamp, in Kelvin.
const defaultMaxTemperatureKelvinDelta = 2000.0;

/// Default per-shot tint clamp.
const defaultMaxTintDelta = 40.0;

/// Default contrast-gain clamp.
const defaultMinContrastGain = 0.5;
const defaultMaxContrastGain = 2.0;

/// Skin-tone protection defaults.
const defaultSkinProtectionEnabled = true;
const defaultSkinToneHighRatioThreshold = 0.08;
const defaultSkinProtectionStrength = 0.65;
const defaultSkinProtectionTemperatureKelvinTrigger = 400.0;
const defaultSkinProtectionTintTrigger = 12.0;

/// Extreme-shot / warning defaults.
const defaultExtremeExposureEvThreshold = 1.5;
const defaultExtremeTemperatureKelvinThreshold = 1500.0;
const defaultExtremeTintThreshold = 30.0;
const defaultLowDynamicRangeThreshold = 0.08;
const defaultClippingShadowThreshold = 0.02;
const defaultClippingHighlightThreshold = 0.98;

/// Composite color-delta denominators (Kelvin, tint units, EV,
/// contrast-ratio units) used by the planner's ΔE-like metric.
const colorDeltaTemperatureScale = 400.0;
const colorDeltaTintScale = 15.0;
const colorDeltaExposureScale = 0.5;
const colorDeltaContrastScale = 0.25;

/// Minimum luma range treated as non-zero when forming a contrast
/// gain so two flat shots still yield a gain of 1.
const contrastRangeEpsilon = 1e-6;
