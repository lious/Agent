/// Error codes, warning codes and numeric defaults for the Increment
/// 30.03 deblock planner. Kept local so the shared package code table
/// stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// filter / threshold / block / planes override, or (de)serializing
/// planner types.
const deblockInvalid = 'DEBLOCK_INVALID';

/// [DeblockRequest.presetId] is not one of the four catalog
/// identifiers.
const deblockUnknownPreset = 'DEBLOCK_UNKNOWN_PRESET';

/// A caller-supplied `block` was outside `[4, 512]` and was clamped
/// into that inclusive FFmpeg 7.1.5 range.
const deblockBlockClamped = 'DEBLOCK_BLOCK_CLAMPED';

/// A caller-supplied `alpha` / `beta` / `gamma` / `delta` was
/// outside `[0, 1]` and was clamped into that inclusive FFmpeg
/// 7.1.5 range.
const deblockThresholdClamped = 'DEBLOCK_THRESHOLD_CLAMPED';

/// A caller-supplied `planes` was outside `[0, 15]` and was clamped
/// into that inclusive FFmpeg 7.1.5 range.
const deblockPlanesClamped = 'DEBLOCK_PLANES_CLAMPED';

/// The plan emits an FFmpeg `deblock` filter using the resolved
/// type / block / threshold contract. No blocking detection score
/// is invented.
const deblockApplied = 'DEBLOCK_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. This planner never invents a block-artifact
/// detection intensity.
const deblockReportOnly = 'DEBLOCK_REPORT_ONLY';

/// Inclusive FFmpeg 7.1.5 minimum for `block`.
const deblockMinBlock = 4;

/// Inclusive FFmpeg 7.1.5 maximum for `block`.
const deblockMaxBlock = 512;

/// FFmpeg 7.1.5 default `block`, and the catalog apply-preset
/// contract.
const deblockDefaultBlock = 8;

/// Inclusive FFmpeg 7.1.5 minimum for `alpha` / `beta` / `gamma` /
/// `delta`.
const deblockMinThreshold = 0.0;

/// Inclusive FFmpeg 7.1.5 maximum for `alpha` / `beta` / `gamma` /
/// `delta`.
const deblockMaxThreshold = 1.0;

/// FFmpeg 7.1.5 default `alpha`, and the catalog
/// `subtle_deblock` / `medium_deblock` contract.
const deblockDefaultAlpha = 0.098;

/// FFmpeg 7.1.5 default `beta`.
const deblockDefaultBeta = 0.05;

/// FFmpeg 7.1.5 default `gamma`.
const deblockDefaultGamma = 0.05;

/// FFmpeg 7.1.5 default `delta`.
const deblockDefaultDelta = 0.05;

/// Catalog `strong_deblock` `alpha`. Slightly above the default,
/// still inside `[0, 1]`.
const deblockStrongAlpha = 0.15;

/// Catalog `strong_deblock` `beta` / `gamma` / `delta`. Slightly
/// above the default, still inside `[0, 1]`.
const deblockStrongBeta = 0.08;

/// Catalog `strong_deblock` `gamma` (same slight raise as beta).
const deblockStrongGamma = 0.08;

/// Catalog `strong_deblock` `delta` (same slight raise as beta).
const deblockStrongDelta = 0.08;

/// Inclusive FFmpeg 7.1.5 minimum for `planes`.
const deblockMinPlanes = 0;

/// Inclusive FFmpeg 7.1.5 maximum for `planes`.
const deblockMaxPlanes = 15;

/// FFmpeg 7.1.5 default `planes`. Omitted from the locked graph
/// when the resolved value equals this default.
const deblockDefaultPlanes = 15;

/// Comparison epsilon for floating-point clamp decisions.
const deblockEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const deblockMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const deblockMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame count (duration × frame rate, rounded).
const deblockMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const deblockMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const deblockMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const deblockMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const deblockMaxDurationSeconds = 86400.0;

/// Schema id written into deblock plans (Increment 30.03).
const deblockSchemaVersion = 'studio.deblock.v1';
