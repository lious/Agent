/// Error codes, warning codes and numeric defaults for the Increment
/// 28.03 unsharp sharpen planner. Kept local so the shared package
/// code table stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// matrix / amount override, or (de)serializing planner types.
const sharpenInvalid = 'SHARPEN_INVALID';

/// [SharpenRequest.presetId] is not one of the four catalog
/// identifiers.
const sharpenUnknownPreset = 'SHARPEN_UNKNOWN_PRESET';

/// A caller-supplied matrix size was outside `[3, 23]` or even, and
/// was clamped to an odd size in that inclusive range (evens snap
/// down by one, matching the FFmpeg 7.1.5 odd-size requirement).
const sharpenMatrixClamped = 'SHARPEN_MATRIX_CLAMPED';

/// After odd-range clamping, a luma or chroma matrix pair still
/// violated the native FFmpeg 7.1.5 init cap
/// `(floor(x/2)+floor(y/2))*2 <= 25` and was shrunk to a legal pair.
const sharpenMatrixSpanClamped = 'SHARPEN_MATRIX_SPAN_CLAMPED';

/// A caller-supplied `la` or `ca` was outside `[-2, 5]` and was
/// clamped into that inclusive range.
const sharpenAmountClamped = 'SHARPEN_AMOUNT_CLAMPED';

/// The plan emits an FFmpeg `unsharp` filter using the resolved
/// matrix / amount contract. No sharpen-detection score is invented.
const sharpenApplied = 'SHARPEN_APPLIED';

/// The plan is report-only: no filter is emitted and pixels stay
/// unchanged. This planner never invents a sharpen detection
/// intensity.
const sharpenReportOnly = 'SHARPEN_REPORT_ONLY';

/// Inclusive FFmpeg 7.1.5 unsharp matrix minimum (`lx`/`ly`/`cx`/`cy`).
const sharpenMinMatrixSize = 3;

/// Inclusive FFmpeg 7.1.5 unsharp matrix maximum (`lx`/`ly`/`cx`/`cy`).
const sharpenMaxMatrixSize = 23;

/// FFmpeg 7.1.5 default unsharp matrix size.
const sharpenDefaultMatrixSize = 5;

/// Maximum legal value of `floor(x/2)+floor(y/2)` on FFmpeg 7.1.5.
/// Native init rejects the pair when `(lx/2+ly/2)*2` exceeds 25.
const sharpenMaxMatrixHalfSpan = 12;

/// Inclusive FFmpeg 7.1.5 `la` / `ca` minimum.
const sharpenMinAmount = -2.0;

/// Inclusive FFmpeg 7.1.5 `la` / `ca` maximum.
const sharpenMaxAmount = 5.0;

/// Catalog `subtle_luma` luma amount (`la=0.5`).
const sharpenSubtleLumaAmount = 0.5;

/// Catalog `standard_luma` luma amount (`la=1.0`), also the FFmpeg
/// default.
const sharpenStandardLumaAmount = 1.0;

/// Catalog `strong_luma` luma amount (`la=1.5`), still inside the
/// legal `[-2, 5]` range.
const sharpenStrongLumaAmount = 1.5;

/// Catalog default chroma amount (`ca=0`) for the three apply
/// presets.
const sharpenDefaultChromaAmount = 0.0;

/// Comparison epsilon for floating-point clamp decisions.
const sharpenEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const sharpenMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling. Never `1 << 63` or the
/// int64 maximum.
const sharpenMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame count (duration × frame rate, rounded).
const sharpenMaxFrameCount = 1000000;

/// Minimum accepted frame rate (frames per second).
const sharpenMinFrameRate = 0.001;

/// Maximum accepted frame rate (frames per second).
const sharpenMaxFrameRate = 240.0;

/// Minimum accepted duration, in seconds.
const sharpenMinDurationSeconds = 1.0 / 240.0;

/// Maximum accepted duration, in seconds (24 hours).
const sharpenMaxDurationSeconds = 86400.0;

/// Schema id written into sharpen plans (Increment 28.03).
const sharpenSchemaVersion = 'studio.sharpen.v1';
