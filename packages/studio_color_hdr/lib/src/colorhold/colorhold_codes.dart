/// Error codes, warning codes and numeric defaults for the Increment
/// 35.03 selective color-hold planner. Kept local so the shared
/// package code table stays untouched. Web-safe: no `dart:io`.
/// Isolated from `exposureComp*`, `chromaShift*`, `chromaNr*` and
/// `denoise*` codes and state keys.
library;

/// Deterministic failure while constructing a request, preset
/// lookup, parameter override, or (de)serializing planner types.
const colorholdInvalid = 'COLORHOLD_INVALID';

/// [ColorholdRequest.presetId] / [ColorholdPreset.fromId] is not one
/// of the three catalog identifiers. Planner [ColorholdPlanner.plan]
/// surfaces this as [invalidColorholdSpec] plus an empty graph.
const colorholdUnknownPreset = 'COLORHOLD_UNKNOWN_PRESET';

/// Plan Increment 35.03 suggested name. Emitted when a caller
/// `similarity` is outside `(0, 1]`, `blend` is outside `[0, 1]`, a
/// value is non-finite, the color token is empty / illegal, or the
/// preset id is unknown. The graph stays empty and values are not
/// clamped.
const invalidColorholdSpec = 'invalidColorholdSpec';

/// Sibling-style alias for [invalidColorholdSpec].
const colorholdInvalidSpec = invalidColorholdSpec;

/// Missing key color and no catalog preset. A bare `colorhold` and
/// `color=black:similarity=1:blend=1` are *not* identity on this
/// machine and cannot count as "already applied with an unchanged
/// picture". The graph stays empty. This is not
/// [colorholdReportOnly].
const insufficientColorholdSpec = 'insufficientColorholdSpec';

/// Sibling-style alias for [insufficientColorholdSpec].
const colorholdInsufficientSpec = insufficientColorholdSpec;

/// The plan emits an FFmpeg `colorhold` sandwich using the resolved
/// caller or catalog color / similarity / blend contract. No
/// automatic key-color detection is invented.
const colorholdApplied = 'COLORHOLD_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. The declared color / similarity / blend and frame
/// size are echoed in the plan.
const colorholdReportOnly = 'COLORHOLD_REPORT_ONLY';

/// Isolated workbench / state-key prefix. Never `exposureComp*`,
/// `chromaShift*`, `chromaNr*` or `denoise*`.
const colorHoldStatePrefix = 'colorHold';

/// Isolated Increment 35.03 workbench prefix. Never
/// `exposureComp*`, `p34-exposure-*`, `chromaShift*`,
/// `p33-chromashift-*`, `chromaNr*` or `denoise*`.
const colorholdWorkbenchPrefix = 'p35-colorhold-';

/// Workbench default / recommended catalog identifier.
const colorholdDefaultPresetId = 'colorhold_red';

/// Exclusive FFmpeg / plan minimum for `similarity` (legal window
/// is `(0, 1]`). `similarity=0` is invalid and is never clamped.
const colorholdMinSimilarityExclusive = 0.0;

/// Inclusive FFmpeg 7.1.5 maximum for the `similarity` option.
const colorholdMaxSimilarity = 1.0;

/// Inclusive FFmpeg 7.1.5 minimum for the `blend` option.
const colorholdMinBlend = 0.0;

/// Inclusive FFmpeg 7.1.5 maximum for the `blend` option.
const colorholdMaxBlend = 1.0;

/// FFmpeg 7.1.5 default `similarity` when a caller supplies a color
/// but omits similarity. Combined with a declared color this is a
/// legal applied graph (not identity).
const colorholdDefaultSimilarity = 0.01;

/// FFmpeg 7.1.5 default `blend` when a caller supplies a color but
/// omits blend.
const colorholdDefaultBlend = 0.0;

/// Catalog / FFmpeg default key color used as the report-only echo
/// placeholder. Never emitted as a bare `colorhold`.
const colorholdDefaultColor = 'black';

/// Catalog `colorhold_red` / `colorhold_blue` similarity.
const colorholdCatalogSimilarity = 0.3;

/// Catalog `colorhold_red` / `colorhold_blue` blend.
const colorholdCatalogBlend = 0.0;

/// Catalog `colorhold_red` key color (bit-identical to `0xFF0000`
/// on the locked sandwich).
const colorholdRedColor = 'red';

/// Catalog `colorhold_blue` key color.
const colorholdBlueColor = 'blue';

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const colorholdMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const colorholdMaxDimension = 65535;

/// Maximum accepted frame count (duration × frame rate, rounded).
const colorholdMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const colorholdMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const colorholdMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const colorholdMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const colorholdMaxDurationSeconds = 86400.0;

/// Schema id written into colorhold plans (Increment 35.03).
const colorholdSchemaVersion = 'studio.colorhold.v1';

/// Locked FFmpeg 7.1.5 sandwich for
/// [ColorholdPresetId.colorholdRed]. Key order is `color`,
/// `similarity`, `blend`. Labels and both `format=` wrappers are
/// part of the locked string.
const colorholdRedGraph =
    '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]';

/// Locked FFmpeg 7.1.5 sandwich for
/// [ColorholdPresetId.colorholdBlue].
const colorholdBlueGraph =
    '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]';
