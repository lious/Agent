/// Error codes, warning codes and numeric defaults for the Increment
/// 31.03 SDR colorspace-matrix planner. Kept local so the shared
/// package code table stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// matrix / range token, or (de)serializing planner types.
const colorspaceMatrixInvalid = 'COLORSPACE_MATRIX_INVALID';

/// [ColorspaceMatrixRequest.presetId] is not one of the four catalog
/// identifiers.
const colorspaceMatrixUnknownPreset = 'COLORSPACE_MATRIX_UNKNOWN_PRESET';

/// Plan Increment 31.03 suggested name. Emitted when the caller
/// declaration is incomplete (missing input/output matrix or range).
/// The graph stays empty so a bare `colorspace` filter is never sent
/// to FFmpeg (`Please specify output colorspace`).
const insufficientColorspaceSpec = 'insufficientColorspaceSpec';

/// Sibling-style alias for [insufficientColorspaceSpec].
const colorspaceMatrixInsufficientSpec = insufficientColorspaceSpec;

/// The plan emits an FFmpeg `colorspace` filter using the resolved
/// caller or catalog matrix / range contract. No container tag is
/// read and no "auto-detect 601" path is invented.
const colorspaceMatrixApplied = 'COLORSPACE_MATRIX_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. Declared matrix and range are echoed in the plan.
const colorspaceMatrixReportOnly = 'COLORSPACE_MATRIX_REPORT_ONLY';

/// Locked output pixel format written into every apply graph.
const colorspaceMatrixOutputFormat = 'yuv420p';

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const colorspaceMatrixMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const colorspaceMatrixMaxDimension = 65535;

/// Maximum accepted frame count (duration × frame rate, rounded).
const colorspaceMatrixMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const colorspaceMatrixMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const colorspaceMatrixMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const colorspaceMatrixMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const colorspaceMatrixMaxDurationSeconds = 86400.0;

/// Schema id written into colorspace-matrix plans (Increment 31.03).
const colorspaceMatrixSchemaVersion = 'studio.colorspace_matrix.v1';

/// Locked FFmpeg 7.1.5 graph for [ColorspaceMatrixPresetId.matrix601525To709].
/// Key order is `all`, `iall`, `range`, `irange`, `format`.
const colorspaceMatrix601525To709Graph =
    'colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p';

/// Locked FFmpeg 7.1.5 graph for [ColorspaceMatrixPresetId.matrix601625To709].
/// `iall` is nailing `bt601-6-625` (accepted by FFmpeg 7.1.5 `all`/
/// `iall`). `bt470bg` is a documented FFmpeg-accepted equivalent
/// that this catalog does **not** emit.
const colorspaceMatrix601625To709Graph =
    'colorspace=all=bt709:iall=bt601-6-625:range=tv:irange=tv:format=yuv420p';

/// Locked FFmpeg 7.1.5 graph for [ColorspaceMatrixPresetId.matrix709To601525].
const colorspaceMatrix709To601525Graph =
    'colorspace=all=smpte170m:iall=bt709:range=tv:irange=tv:format=yuv420p';
