/// Error codes, warning codes and numeric defaults for the Increment
/// 26.03 denoise planner. Kept local so the shared package code
/// table stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// noise hint, or (de)serializing planner types.
const denoiseInvalid = 'DENOISE_INVALID';

/// [DenoiseRequest.presetId] is not one of the four catalog
/// identifiers.
const denoiseUnknownPreset = 'DENOISE_UNKNOWN_PRESET';

/// No optional noise-intensity hint was supplied. A repair preset
/// still emits the catalogued denoiser; this is not a claim that
/// noise was measured.
const denoiseNoNoiseHint = 'DENOISE_NO_NOISE_HINT';

/// Optional noise intensity is at or below the weak-noise threshold,
/// so the repair filter is withheld.
const denoiseNoiseWeak = 'DENOISE_NOISE_WEAK';

/// Optional noise intensity is above the weak threshold; a repair
/// preset will emit a denoiser.
const denoiseNoiseDetected = 'DENOISE_NOISE_DETECTED';

/// The plan is report-only: noise may be reported, but no filter
/// is emitted and pixels stay unchanged.
const denoiseReportOnly = 'DENOISE_REPORT_ONLY';

/// Inclusive FFmpeg 7.1.5 `nlmeans` strength (`s`) minimum.
const denoiseNlmeansMinStrength = 1.0;

/// Inclusive FFmpeg 7.1.5 `nlmeans` strength (`s`) maximum.
const denoiseNlmeansMaxStrength = 30.0;

/// FFmpeg 7.1.5 default `nlmeans` strength.
const denoiseNlmeansDefaultStrength = 1.0;

/// Medium archival `nlmeans` strength used by `archival_nlmeans`.
const denoiseArchivalNlmeansStrength = 6.0;

/// Inclusive FFmpeg 7.1.5 `nlmeans` patch / research window minimum.
const denoiseNlmeansMinWindow = 0;

/// Inclusive FFmpeg 7.1.5 `nlmeans` patch / research window maximum.
const denoiseNlmeansMaxWindow = 99;

/// FFmpeg 7.1.5 default `nlmeans` patch size (`p`).
const denoiseNlmeansDefaultPatch = 7;

/// FFmpeg 7.1.5 default `nlmeans` chroma patch size (`pc`).
const denoiseNlmeansDefaultPatchChroma = 0;

/// FFmpeg 7.1.5 default `nlmeans` research window (`r`).
const denoiseNlmeansDefaultResearch = 15;

/// FFmpeg 7.1.5 default `nlmeans` chroma research window (`rc`).
const denoiseNlmeansDefaultResearchChroma = 0;

/// Inclusive planner ceiling for `hqdn3d` strengths (FFmpeg allows
/// up to DBL_MAX; the catalog stays well below this).
const denoiseHqdn3dMaxStrength = 1000.0;

/// Light interview spatial luma strength (`interview_light`).
const denoiseInterviewLumaSpatial = 6.0;

/// Light interview spatial chroma strength.
const denoiseInterviewChromaSpatial = 4.5;

/// Light interview temporal luma strength (kept below spatial; never 0,
/// because FFmpeg 7.1.5 treats hqdn3d 0 as "use derived default").
const denoiseInterviewLumaTmp = 2.0;

/// Light interview temporal chroma strength.
const denoiseInterviewChromaTmp = 1.5;

/// Stronger run-and-gun spatial luma strength.
const denoiseRunAndGunLumaSpatial = 10.0;

/// Stronger run-and-gun spatial chroma strength.
const denoiseRunAndGunChromaSpatial = 8.0;

/// Stronger run-and-gun temporal luma strength.
const denoiseRunAndGunLumaTmp = 12.0;

/// Stronger run-and-gun temporal chroma strength.
const denoiseRunAndGunChromaTmp = 9.0;

/// Noise intensity at or below this value (normalized 0..1) is treated
/// as too weak to justify a repair filter. One 8-bit code of noise.
const denoiseWeakNoiseThreshold = 1.0 / 255.0;

/// Comparison epsilon for floating-point metric decisions.
const denoiseEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const denoiseMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const denoiseMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame count (duration × frame rate, rounded).
const denoiseMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const denoiseMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const denoiseMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const denoiseMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const denoiseMaxDurationSeconds = 86400.0;

/// Schema id written into denoise plans (Increment 26.03).
const denoiseSchemaVersion = 'studio.denoise.v1';
