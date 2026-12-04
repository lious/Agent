/// Error codes, warning codes and numeric defaults for the Increment
/// 32.03 chroma-denoise planner. Kept local so the shared package
/// code table stays untouched. Web-safe: no `dart:io`. Isolated
/// from `denoise*` codes and state keys.
library;

/// Deterministic failure while constructing a request, preset
/// lookup, parameter override, or (de)serializing planner types.
const chromanrInvalid = 'CHROMANR_INVALID';

/// [ChromanrRequest.presetId] / [ChromanrPreset.fromId] is not one
/// of the four catalog identifiers. Planner [ChromanrPlanner.plan]
/// surfaces this as [invalidChromanrSpec] plus an empty graph.
const chromanrUnknownPreset = 'CHROMANR_UNKNOWN_PRESET';

/// Plan Increment 32.03 suggested name. Emitted when the caller
/// threshold is outside the verified FFmpeg 7.1.5 range, a
/// supporting parameter is illegal, or the preset id is unknown.
/// The graph stays empty.
const invalidChromanrSpec = 'invalidChromanrSpec';

/// Sibling-style alias for [invalidChromanrSpec].
const chromanrInvalidSpec = invalidChromanrSpec;

/// The plan emits an FFmpeg `chromanr` filter using the resolved
/// caller or catalog threshold / size / step / distance contract.
/// No chroma-noise detection score is invented and no denoise
/// diagnostic sidecar is read.
const chromanrApplied = 'CHROMANR_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. Threshold and size are echoed in the plan.
const chromanrReportOnly = 'CHROMANR_REPORT_ONLY';

/// Isolated workbench / state-key prefix. Never `denoise*`.
const chromaNrStatePrefix = 'chromaNr';

/// Isolated Increment 32.03 workbench prefix. Never `denoise*`.
const chromanrWorkbenchPrefix = 'p32-chromanr-';

/// Inclusive FFmpeg 7.1.5 minimum for `thres` / `threy` / `threu` /
/// `threv`.
const chromanrMinThreshold = 1.0;

/// Inclusive FFmpeg 7.1.5 maximum for `thres` / `threy` / `threu` /
/// `threv`.
const chromanrMaxThreshold = 200.0;

/// FFmpeg 7.1.5 default `thres`, and the catalog `chromanr_medium`
/// contract.
const chromanrDefaultThreshold = 30.0;

/// Catalog `chromanr_mild` `thres`. Weaker than the default.
const chromanrMildThreshold = 20.0;

/// Catalog `chromanr_strong` `thres`. Stronger than the default,
/// still inside `[1, 200]`.
const chromanrStrongThreshold = 50.0;

/// Inclusive FFmpeg 7.1.5 minimum for `sizew` / `sizeh`.
const chromanrMinPatchSize = 1;

/// Inclusive FFmpeg 7.1.5 maximum for `sizew` / `sizeh`.
const chromanrMaxPatchSize = 100;

/// FFmpeg 7.1.5 default `sizew` / `sizeh`.
const chromanrDefaultPatchSize = 5;

/// Inclusive FFmpeg 7.1.5 minimum for `stepw` / `steph`.
const chromanrMinStep = 1;

/// Inclusive FFmpeg 7.1.5 maximum for `stepw` / `steph`.
const chromanrMaxStep = 50;

/// FFmpeg 7.1.5 default `stepw` / `steph`.
const chromanrDefaultStep = 1;

/// FFmpeg 7.1.5 default `threy` / `threu` / `threv`.
const chromanrDefaultPlaneThreshold = 200.0;

/// FFmpeg 7.1.5 default `distance`.
const chromanrDefaultDistance = 'manhattan';

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const chromanrMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const chromanrMaxDimension = 65535;

/// Maximum accepted frame count (duration × frame rate, rounded).
const chromanrMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const chromanrMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const chromanrMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const chromanrMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const chromanrMaxDurationSeconds = 86400.0;

/// Schema id written into chromanr plans (Increment 32.03).
const chromanrSchemaVersion = 'studio.chromanr.v1';

/// Locked FFmpeg 7.1.5 graph for [ChromanrPresetId.chromanrMedium].
/// Key order is `thres`, `sizew`, `sizeh`, `stepw`, `steph`,
/// `threy`, `threu`, `threv`, `distance`.
const chromanrMediumGraph =
    'chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan';

/// Locked FFmpeg 7.1.5 graph for [ChromanrPresetId.chromanrMild].
const chromanrMildGraph =
    'chromanr=thres=20:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan';

/// Locked FFmpeg 7.1.5 graph for [ChromanrPresetId.chromanrStrong].
const chromanrStrongGraph =
    'chromanr=thres=50:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan';
