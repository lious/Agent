/// Error codes and well-known constants for Adobe `.cube` 3D LUT
/// parsing and professional video-scope analysis. Kept local to this
/// increment so the shared package code table stays untouched.
library;

/// Deterministic failure while parsing, building, sampling, or
/// (de)serializing a [CubeLut3D].
const cubeLutInvalid = 'CUBE_LUT_INVALID';

/// Deterministic failure while constructing a scope buffer, analysis
/// configuration, or (de)serializing a video-scope report.
const videoScopeAnalysisInvalid = 'VIDEO_SCOPE_ANALYSIS_INVALID';

/// Luma falls below the configured broadcast legal minimum.
const broadcastSuperBlackCode = 'BROADCAST_SUPER_BLACK';

/// Luma rises above the configured broadcast legal maximum.
const broadcastSuperWhiteCode = 'BROADCAST_SUPER_WHITE';

/// At least one RGB channel is outside the `[0, 1]` display-referred
/// gamut (below 0 or above 1).
const broadcastOutOfGamutCode = 'BROADCAST_OUT_OF_GAMUT';

/// Rec.709 I-line / skin-tone line on the `(Cb, Cr)` plane, in
/// degrees counterclockwise from the `+Cb` axis. The conventional
/// vectorscope reference is approximately 123°.
const rec709SkinToneLineAngleDeg = 123.0;

/// Default cap used when the analyzer auto-selects waveform / parade
/// column count: `min(width, defaultScopeColumnsCap)`.
const defaultScopeColumnsCap = 64;

/// Default vertical luma / parade histogram bins.
const defaultLumaBins = 32;

/// Default number of hue sectors on the vectorscope (10° each).
const defaultHueSectorCount = 36;

/// Default 2-D Cb/Cr histogram resolution along each axis.
const defaultCbCrBins = 32;

/// Studio / broadcast legal minimum, `16 / 255` (8-bit code 16).
const defaultLegalMin = 16 / 255.0;

/// Studio / broadcast legal maximum, `235 / 255` (8-bit code 235).
const defaultLegalMax = 235 / 255.0;

/// Half-width of the skin-tone proximity band, in degrees.
const defaultSkinToneHalfAngleDeg = 10.0;

/// Minimum chroma radius before a pixel is considered for the
/// skin-tone proximity ratio (near-neutral greys are excluded).
const defaultSkinToneMinChromaRadius = 0.02;

/// Inclusive Adobe `.cube` 3D LUT size limits.
const cubeLutMinSize = 2;
const cubeLutMaxSize = 65;
