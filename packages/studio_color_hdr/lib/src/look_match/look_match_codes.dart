/// Error codes, warning codes and well-known defaults for grade
/// recipes and look-match planning. Kept local to this increment so
/// the shared package code table stays untouched.
library;

/// Deterministic failure while constructing or (de)serializing a
/// [GradeRecipe], [ColorBalanceTriple] or [GradeRecipeDelta].
const gradeRecipeInvalid = 'GRADE_RECIPE_INVALID';

/// Deterministic failure while constructing a planner config, a
/// transfer, a plan, or while planning a look match.
const lookMatchInvalid = 'LOOK_MATCH_INVALID';

/// Raw exposure difference exceeds the configured extreme threshold.
const lookMatchExtremeExposureCode = 'LOOK_MATCH_EXTREME_EXPOSURE';

/// Raw saturation difference exceeds the configured extreme threshold.
const lookMatchExtremeSaturationCode = 'LOOK_MATCH_EXTREME_SATURATION';

/// Raw contrast difference exceeds the configured extreme threshold.
const lookMatchExtremeContrastCode = 'LOOK_MATCH_EXTREME_CONTRAST';

/// Raw correlated color-temperature difference exceeds the configured
/// extreme threshold.
const lookMatchExtremeTemperatureCode = 'LOOK_MATCH_EXTREME_TEMPERATURE';

/// Raw tint difference exceeds the configured extreme threshold.
const lookMatchExtremeTintCode = 'LOOK_MATCH_EXTREME_TINT';

/// The transferred recipe adopts a different LUT identifier.
const lookMatchLutIdChangedCode = 'LOOK_MATCH_LUT_ID_CHANGED';

/// Skin-tone protection reduced the saturation or white-balance
/// transfer.
const lookMatchSkinProtectionLimitedCode = 'LOOK_MATCH_SKIN_PROTECTION_LIMITED';

/// One or more recipe dimensions were clamped to the configured
/// per-shot maximum transfer.
const lookMatchTransferClampedCode = 'LOOK_MATCH_TRANSFER_CLAMPED';

/// Inclusive exposure-compensation EV guardrail on a grade recipe.
const gradeMinExposureEv = -6.0;
const gradeMaxExposureEv = 6.0;

/// Inclusive CCT guardrail, in Kelvin.
const gradeMinTemperatureKelvin = 2000.0;
const gradeMaxTemperatureKelvin = 12000.0;

/// CIE D65 nominal CCT used as the identity / uncorrected white
/// point, in Kelvin. Matches the Increment 17.02 D65 reference.
const identityTemperatureKelvin = 6504.0;

/// Inclusive green–magenta tint guardrail (positive is green).
const gradeMinTint = -100.0;
const gradeMaxTint = 100.0;

/// Inclusive contrast multiplier guardrail (`1.0` is neutral).
const gradeMinContrast = 0.25;
const gradeMaxContrast = 4.0;

/// Inclusive saturation multiplier guardrail (`1.0` is neutral).
const gradeMinSaturation = 0.0;
const gradeMaxSaturation = 3.0;

/// Inclusive highlight / shadow offset guardrail (`0.0` is neutral).
const gradeMinHighlightShadow = -1.0;
const gradeMaxHighlightShadow = 1.0;

/// Inclusive lift (shadow offset) guardrail per channel (`0` is
/// neutral).
const gradeMinLift = -1.0;
const gradeMaxLift = 1.0;

/// Inclusive gamma (midtone) guardrail per channel (`1` is neutral).
/// Gamma must also be a positive finite number.
const gradeMinGamma = 0.1;
const gradeMaxGamma = 4.0;

/// Inclusive gain (highlight scale) guardrail per channel (`1` is
/// neutral). Gain must also be a positive finite number.
const gradeMinGain = 0.1;
const gradeMaxGain = 4.0;

/// Default per-shot transfer clamps.
const lookMatchDefaultMaxExposureEvDelta = 2.0;
const lookMatchDefaultMaxTemperatureKelvinDelta = 2000.0;
const lookMatchDefaultMaxTintDelta = 40.0;
const lookMatchDefaultMaxContrastDelta = 0.75;
const lookMatchDefaultMaxSaturationDelta = 0.75;
const lookMatchDefaultMaxHighlightShadowDelta = 0.5;
const lookMatchDefaultMaxLiftDelta = 0.35;
const lookMatchDefaultMaxGammaDelta = 0.5;
const lookMatchDefaultMaxGainDelta = 0.5;
const lookMatchDefaultMaxLutMixDelta = 1.0;

/// Skin-tone protection defaults.
const lookMatchDefaultSkinProtectionEnabled = true;
const lookMatchDefaultSkinToneHighRatioThreshold = 0.08;
const lookMatchDefaultSkinProtectionStrength = 0.65;
const lookMatchDefaultSkinProtectionTemperatureKelvinTrigger = 400.0;
const lookMatchDefaultSkinProtectionTintTrigger = 12.0;
const lookMatchDefaultSkinProtectionSaturationTrigger = 0.35;

/// Extreme-transfer warning defaults (raw, pre-clamp deltas).
const lookMatchDefaultExtremeExposureEvThreshold = 1.5;
const lookMatchDefaultExtremeSaturationThreshold = 0.5;
const lookMatchDefaultExtremeContrastThreshold = 0.75;
const lookMatchDefaultExtremeTemperatureKelvinThreshold = 1500.0;
const lookMatchDefaultExtremeTintThreshold = 30.0;

/// Follow the hero LUT identifier and lerp mix by transfer strength.
const lookMatchDefaultTransferReferenceLut = true;
