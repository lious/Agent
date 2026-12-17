/// Increment 4.83 loudness / limiter DSP codes, plus the I-060 / V-024
/// export-admission codes added for CPU-fixture qualification work.
/// These do not claim a V-024 or I-060 official pass.
library;

const dspNonFiniteInput = 'DSP_NON_FINITE_INPUT';
const dspUnsupportedLayout = 'DSP_UNSUPPORTED_LAYOUT';
const manualGainProtected = 'MANUAL_GAIN_PROTECTED';
const advancedDspNotDefaultExport = 'ADVANCED_DSP_NOT_DEFAULT_EXPORT';

/// Export strategy asked for the advanced limiter while V-024 /
/// advanced-dsp is not qualified. The option must stay unavailable.
const advancedDspNotQualified = 'ADVANCED_DSP_NOT_QUALIFIED';

/// User did not opt into the optional limiter for this export.
const limiterNotOptedIn = 'LIMITER_NOT_OPTED_IN';

/// Advanced limiter refused; keep basic gain and surface a clip warning.
const limiterClipWarning = 'LIMITER_CLIP_WARNING';
