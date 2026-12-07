/// Error codes, warning codes and numeric defaults for the Increment
/// 36.03 color finisher-bake planner. Kept local so the shared
/// package code table stays untouched. Web-safe: no `dart:io`.
/// Isolated from `colorHold*`, `p35-colorhold-*`, `exposureComp*`,
/// `p34-exposure-*`, `chromaShift*`, `chromaNr*` and `denoise*`.
library;

/// Deterministic failure while constructing a request, preset
/// lookup, or (de)serializing planner types.
const colorFinisherBakeInvalid = 'COLOR_FINISHER_BAKE_INVALID';

/// [ColorFinisherBakeRequest.presetId] /
/// [ColorFinisherBakePreset.fromId] is not one of the catalog
/// bake-chain identifiers. Planner surfaces this as
/// [invalidBakeSpec] plus an empty graph.
const colorFinisherBakeUnknownPreset = 'COLOR_FINISHER_BAKE_UNKNOWN_PRESET';

/// Unknown / forbidden segment id, illegal domain order
/// (colorhold before exposure), or other illegal bake combination.
/// The graph stays empty and values are not clamped.
const invalidBakeSpec = 'invalidBakeSpec';

/// Sibling-style alias for [invalidBakeSpec].
const colorFinisherBakeInvalidSpec = invalidBakeSpec;

/// Every candidate segment was skipped (`report_only`, empty
/// graph, or insufficient / failed child plan), or the caller
/// supplied no segments. The bake graph stays empty. This is not
/// [colorFinisherBakeReportOnly].
const insufficientBakeSpec = 'insufficientBakeSpec';

/// Sibling-style alias for [insufficientBakeSpec].
const colorFinisherBakeInsufficientSpec = insufficientBakeSpec;

/// The plan emits a stitched FFmpeg filter graph composed from
/// already-landed exposure / colorhold locked short graphs.
const colorFinisherBakeApplied = 'COLOR_FINISHER_BAKE_APPLIED';

/// The bake catalog preset is report-only: no filter is emitted
/// and pixels stay unchanged.
const colorFinisherBakeReportOnly = 'COLOR_FINISHER_BAKE_REPORT_ONLY';

/// A candidate segment was skipped because its child plan was
/// `report_only`, empty, or insufficient.
const colorFinisherBakeSegmentSkipped = 'COLOR_FINISHER_BAKE_SEGMENT_SKIPPED';

/// Isolated workbench / state-key prefix. Never `colorHold*`,
/// `exposureComp*`, `chromaShift*`, `chromaNr*` or `denoise*`.
const colorFinisherBakeStatePrefix = 'colorFinisherBake';

/// Isolated Increment 36.03 workbench prefix. Never
/// `p35-colorhold-*`, `p34-exposure-*`, `colorHold*` or
/// `exposureComp*`.
const colorFinisherBakeWorkbenchPrefix = 'p36-color-bake-';

/// Workbench default / recommended catalog bake-chain identifier.
const colorFinisherBakeDefaultPresetId = 'color_bake_colorhold_red';

/// Intermediate video pad prefix for multi-segment bake chains
/// (`cf0`, `cf1`, …).
const colorFinisherBakePadPrefix = 'cf';

/// Input pad written on applied bake graphs.
const colorFinisherBakeInputPad = '0:v';

/// Output pad written on applied bake graphs.
const colorFinisherBakeOutputPad = 'vout';

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const colorFinisherBakeMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const colorFinisherBakeMaxDimension = 65535;

/// Maximum accepted frame count (duration × frame rate, rounded).
const colorFinisherBakeMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const colorFinisherBakeMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const colorFinisherBakeMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const colorFinisherBakeMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const colorFinisherBakeMaxDurationSeconds = 86400.0;

/// Schema id written into color finisher-bake plans
/// (Increment 36.03).
const colorFinisherBakeSchemaVersion = 'studio.color_finisher_bake.v1';

/// Locked single-segment export graph for
/// `color_bake_colorhold_red` / segment `colorhold_red`.
const colorBakeColorholdRedGraph =
    '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]';

/// Locked single-segment export graph for
/// `color_bake_colorhold_blue` / segment `colorhold_blue`.
const colorBakeColorholdBlueGraph =
    '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]';

/// Locked single-segment export graph for
/// `color_bake_exposure_plus_half` / segment `exposure_plus_half`.
const colorBakeExposurePlusHalfGraph =
    '[0:v]exposure=exposure=0.5:black=0[vout]';

/// Locked single-segment export graph for
/// `color_bake_exposure_plus_1` / segment `exposure_plus_1`.
const colorBakeExposurePlusOneGraph =
    '[0:v]exposure=exposure=1:black=0[vout]';

/// Locked dual-segment export graph for exposure_plus_half then
/// colorhold_red (intermediate pad `cf0`).
const colorBakeExposureHalfThenColorholdRedGraph =
    '[0:v]exposure=exposure=0.5:black=0[cf0];'
    '[cf0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]';
