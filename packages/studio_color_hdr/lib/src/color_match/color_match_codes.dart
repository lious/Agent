/// Error codes for professional color-space transform specs and
/// reference-shot color matching. Kept local to this increment so the
/// shared package code table stays untouched.
const colorSpaceTransformInvalid = 'COLOR_SPACE_TRANSFORM_INVALID';
const shotColorStatsInvalid = 'SHOT_COLOR_STATS_INVALID';
const shotColorMatchInvalid = 'SHOT_COLOR_MATCH_INVALID';

/// Gamut / dynamic-range warning codes attached to a transform spec.
const gamutCompressionRequiredCode = 'GAMUT_COMPRESSION_REQUIRED';
const hdrToneMappingRequiredCode = 'HDR_TONE_MAPPING_REQUIRED';
const gamutAndHdrMappingRequiredCode = 'GAMUT_AND_HDR_MAPPING_REQUIRED';
const logToRec709TransferCode = 'LOG_TO_REC709_TRANSFER';
const destinationWiderGamutCode = 'DESTINATION_WIDER_GAMUT';
