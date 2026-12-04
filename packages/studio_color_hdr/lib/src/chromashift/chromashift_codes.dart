/// Error codes, warning codes and numeric defaults for the Increment
/// 33.03 chroma-shift planner. Kept local so the shared package
/// code table stays untouched. Web-safe: no `dart:io`. Isolated
/// from `chromaNr*` and `denoise*` codes and state keys.
library;

/// Deterministic failure while constructing a request, preset
/// lookup, parameter override, or (de)serializing planner types.
const chromashiftInvalid = 'CHROMASHIFT_INVALID';

/// [ChromashiftRequest.presetId] / [ChromashiftPreset.fromId] is
/// not one of the three catalog identifiers. Planner
/// [ChromashiftPlanner.plan] surfaces this as
/// [invalidChromashiftSpec] plus an empty graph.
const chromashiftUnknownPreset = 'CHROMASHIFT_UNKNOWN_PRESET';

/// Plan Increment 33.03 suggested name. Emitted when a caller
/// shift is outside the verified FFmpeg 7.1.5 range `[-255, 255]`,
/// `edge` is not `smear` or `wrap`, or the preset id is unknown.
/// The graph stays empty and values are not clamped.
const invalidChromashiftSpec = 'invalidChromashiftSpec';

/// Sibling-style alias for [invalidChromashiftSpec].
const chromashiftInvalidSpec = invalidChromashiftSpec;

/// Missing all four shifts and no catalog preset, or a zero
/// displacement vector. A bare `chromashift` and all-zero +
/// `edge=smear` are bit-identical identity and cannot count as
/// "already shifted". The graph stays empty.
const insufficientChromashiftSpec = 'insufficientChromashiftSpec';

/// Sibling-style alias for [insufficientChromashiftSpec].
const chromashiftInsufficientSpec = insufficientChromashiftSpec;

/// The plan emits an FFmpeg `chromashift` filter using the
/// resolved caller or catalog `cbh` / `cbv` / `crh` / `crv` /
/// `edge` contract. No automatic chromatic-aberration detection
/// is invented.
const chromashiftApplied = 'CHROMASHIFT_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. The four shifts, `edge` and frame size are echoed
/// in the plan.
const chromashiftReportOnly = 'CHROMASHIFT_REPORT_ONLY';

/// Isolated workbench / state-key prefix. Never `chromaNr*` or
/// `denoise*`.
const chromaShiftStatePrefix = 'chromaShift';

/// Isolated Increment 33.03 workbench prefix. Never `chromaNr*`
/// or `denoise*`.
const chromashiftWorkbenchPrefix = 'p33-chromashift-';

/// Inclusive FFmpeg 7.1.5 minimum for `cbh` / `cbv` / `crh` /
/// `crv`.
const chromashiftMinShift = -255;

/// Inclusive FFmpeg 7.1.5 maximum for `cbh` / `cbv` / `crh` /
/// `crv`.
const chromashiftMaxShift = 255;

/// FFmpeg 7.1.5 default shift (identity when all four are 0).
const chromashiftDefaultShift = 0;

/// Catalog `chroma_shift_mild` horizontal Cb / Cr displacements.
const chromashiftMildCbh = 2;
const chromashiftMildCrh = -2;

/// Catalog `chroma_shift_strong` horizontal Cb / Cr displacements.
/// Four times the mild horizontal magnitude on this machine.
const chromashiftStrongCbh = 8;
const chromashiftStrongCrh = -8;

/// FFmpeg 7.1.5 default `edge`, and the catalog lock.
const chromashiftDefaultEdge = 'smear';

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const chromashiftMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const chromashiftMaxDimension = 65535;

/// Maximum accepted frame count (duration × frame rate, rounded).
const chromashiftMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const chromashiftMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const chromashiftMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const chromashiftMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const chromashiftMaxDurationSeconds = 86400.0;

/// Schema id written into chromashift plans (Increment 33.03).
const chromashiftSchemaVersion = 'studio.chromashift.v1';

/// Locked FFmpeg 7.1.5 graph for
/// [ChromashiftPresetId.chromaShiftMild]. Key order is `cbh`,
/// `cbv`, `crh`, `crv`, `edge`. Labels are part of the locked
/// string; `format=yuv420p` is not appended.
const chromashiftMildGraph =
    '[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]';

/// Locked FFmpeg 7.1.5 graph for
/// [ChromashiftPresetId.chromaShiftStrong].
const chromashiftStrongGraph =
    '[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]';
