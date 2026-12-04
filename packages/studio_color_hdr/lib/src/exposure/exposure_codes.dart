/// Error codes, warning codes and numeric defaults for the Increment
/// 34.03 exposure-compensation planner. Kept local so the shared
/// package code table stays untouched. Web-safe: no `dart:io`.
/// Isolated from `chromaShift*`, `chromaNr*` and `denoise*` codes
/// and state keys.
library;

/// Deterministic failure while constructing a request, preset
/// lookup, parameter override, or (de)serializing planner types.
const exposureInvalid = 'EXPOSURE_INVALID';

/// [ExposureRequest.presetId] / [ExposurePreset.fromId] is not one
/// of the four catalog identifiers. Planner [ExposurePlanner.plan]
/// surfaces this as [invalidExposureSpec] plus an empty graph.
const exposureUnknownPreset = 'EXPOSURE_UNKNOWN_PRESET';

/// Plan Increment 34.03 suggested name. Emitted when a caller
/// `exposure` is outside `[-3, 3]`, `black` is outside `[-1, 1]`,
/// a value is non-finite, or the preset id is unknown. The graph
/// stays empty and values are not clamped.
const invalidExposureSpec = 'invalidExposureSpec';

/// Sibling-style alias for [invalidExposureSpec].
const exposureInvalidSpec = invalidExposureSpec;

/// Missing declaration and no catalog preset, or `exposure=0` and
/// `black=0`. A bare `exposure` and `exposure=0:black=0` are *not*
/// identity on this machine and cannot count as "already
/// compensated with an unchanged picture". The graph stays empty.
/// This is not [exposureReportOnly].
const insufficientExposureSpec = 'insufficientExposureSpec';

/// Sibling-style alias for [insufficientExposureSpec].
const exposureInsufficientSpec = insufficientExposureSpec;

/// The plan emits an FFmpeg `exposure` filter using the resolved
/// caller or catalog `exposure` / `black` contract. No automatic
/// exposure metering is invented.
const exposureApplied = 'EXPOSURE_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. The declared exposure / black and frame size are
/// echoed in the plan.
const exposureReportOnly = 'EXPOSURE_REPORT_ONLY';

/// Isolated workbench / state-key prefix. Never `chromaShift*`,
/// `chromaNr*` or `denoise*`.
const exposureCompStatePrefix = 'exposureComp';

/// Isolated Increment 34.03 workbench prefix. Never
/// `chromaShift*`, `p33-chromashift-*`, `chromaNr*` or `denoise*`.
const exposureWorkbenchPrefix = 'p34-exposure-';

/// Workbench default / recommended catalog identifier.
const exposureDefaultPresetId = 'exposure_plus_half';

/// Inclusive FFmpeg 7.1.5 minimum for the `exposure` option.
const exposureMinExposure = -3.0;

/// Inclusive FFmpeg 7.1.5 maximum for the `exposure` option.
const exposureMaxExposure = 3.0;

/// Inclusive FFmpeg 7.1.5 minimum for the `black` option.
const exposureMinBlack = -1.0;

/// Inclusive FFmpeg 7.1.5 maximum for the `black` option.
const exposureMaxBlack = 1.0;

/// FFmpeg 7.1.5 default `black`, and the implicit default when the
/// caller omits it. Combined with `exposure=0` this is *not*
/// identity and is never emitted as an applied graph.
const exposureDefaultBlack = 0.0;

/// Implicit `exposure` when only a non-zero `black` is declared.
const exposureDefaultExposure = 0.0;

/// Catalog `exposure_plus_half` EV compensation.
const exposurePlusHalfValue = 0.5;

/// Catalog `exposure_plus_1` EV compensation.
const exposurePlusOneValue = 1.0;

/// Catalog `exposure_minus_1` EV compensation.
const exposureMinusOneValue = -1.0;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const exposureMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const exposureMaxDimension = 65535;

/// Maximum accepted frame count (duration × frame rate, rounded).
const exposureMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const exposureMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const exposureMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const exposureMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const exposureMaxDurationSeconds = 86400.0;

/// Schema id written into exposure plans (Increment 34.03).
const exposureSchemaVersion = 'studio.exposure.v1';

/// Locked FFmpeg 7.1.5 graph for
/// [ExposurePresetId.exposurePlusHalf]. Key order is `exposure`,
/// `black`. Labels are part of the locked string;
/// `format=yuv420p` is not appended.
const exposurePlusHalfGraph =
    '[0:v]exposure=exposure=0.5:black=0[vout]';

/// Locked FFmpeg 7.1.5 graph for
/// [ExposurePresetId.exposurePlusOne].
const exposurePlusOneGraph =
    '[0:v]exposure=exposure=1:black=0[vout]';

/// Locked FFmpeg 7.1.5 graph for
/// [ExposurePresetId.exposureMinusOne].
const exposureMinusOneGraph =
    '[0:v]exposure=exposure=-1:black=0[vout]';
