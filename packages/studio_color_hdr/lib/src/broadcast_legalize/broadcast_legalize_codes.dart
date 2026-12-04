/// Error codes, warning codes and numeric defaults for the Increment
/// 24.03 broadcast legalize planner. Kept local so the shared package
/// code table stays untouched. Web-safe: no `dart:io`.
library;

/// Deterministic failure while constructing a request, preset lookup,
/// scope summary, or (de)serializing planner types.
const broadcastLegalizeInvalid = 'BROADCAST_LEGALIZE_INVALID';

/// [BroadcastLegalizeRequest.presetId] is not one of the four catalog
/// identifiers.
const broadcastLegalizeUnknownPreset = 'BROADCAST_LEGALIZE_UNKNOWN_PRESET';

/// Color space is not Rec.709 SDR, the only encoding this increment
/// legalizes.
const broadcastLegalizeUnsupportedColorSpace =
    'BROADCAST_LEGALIZE_UNSUPPORTED_COLOR_SPACE';

/// Optional scopes audit reports the frame already inside the target
/// legal range. The planner still emits the safety filter.
const broadcastLegalizeAlreadyLegal = 'BROADCAST_LEGALIZE_ALREADY_LEGAL';

/// Super-black ratio is above zero; the plan compresses those samples.
const broadcastLegalizeSuperBlack = 'BROADCAST_LEGALIZE_SUPER_BLACK';

/// Super-white ratio is above zero; the plan compresses those samples.
const broadcastLegalizeSuperWhite = 'BROADCAST_LEGALIZE_SUPER_WHITE';

/// Out-of-gamut / over-saturated ratio is above zero; the plan
/// presses those samples back.
const broadcastLegalizeOutOfGamut = 'BROADCAST_LEGALIZE_OUT_OF_GAMUT';

/// No scopes audit was supplied. The preset filter is still emitted.
const broadcastLegalizeNoScopeAudit = 'BROADCAST_LEGALIZE_NO_SCOPE_AUDIT';

/// A soft-shoulder curve was applied instead of a hard clip
/// (`web_full_range_audit` only, and only when needed).
const broadcastLegalizeSoftShoulder = 'BROADCAST_LEGALIZE_SOFT_SHOULDER';

/// Illegal-sample ratio is so high that a hard clip would silently
/// flatten the entire frame. The hard limiter is withheld.
const broadcastLegalizeUnsafeClipAvoided =
    'BROADCAST_LEGALIZE_UNSAFE_CLIP_AVOIDED';

/// Inclusive 8-bit studio / broadcast legal minimum (code 16).
const broadcastLegalizeStudioMinCode8 = 16;

/// Inclusive 8-bit studio / broadcast legal maximum (code 235).
const broadcastLegalizeStudioMaxCode8 = 235;

/// Inclusive 8-bit Rec.709-safe minimum (a few codes inside studio
/// swing so the cap is conservative).
const broadcastLegalizeSafeMinCode8 = 20;

/// Inclusive 8-bit Rec.709-safe maximum.
const broadcastLegalizeSafeMaxCode8 = 230;

/// Studio-legal chroma box in 8-bit (documented on the preset;
/// RGB `limiter` already keeps Rec.709 Y/C inside this box for
/// legal RGB).
const broadcastLegalizeChromaMinCode8 = 16;

/// Studio-legal chroma box in 8-bit.
const broadcastLegalizeChromaMaxCode8 = 240;

/// Neutral mid-gray 8-bit code (50 % of full-range 0..255, rounded).
const broadcastLegalizeMidGrayCode8 = 128;

/// Combined super-black + super-white + out-of-gamut ratio at or
/// above this value is treated as an unsafe full-frame clip.
const broadcastLegalizeUnsafeIllegalRatio = 0.85;

/// Comparison epsilon for already-legal / ratio decisions.
const broadcastLegalizeEpsilon = 1e-12;

/// Maximum accepted frame edge, in pixels. Fits in 16 bits and in
/// the dart2js-safe integer range.
const broadcastLegalizeMaxDimension = 65535;

/// Inclusive dart2js-safe integer ceiling used when saturating
/// arithmetic. Never `1 << 63` or the int64 maximum.
const broadcastLegalizeMaxSafeInt = (1 << 53) - 1;

/// Schema id written into legalize plans (Increment 24.03).
const broadcastLegalizeSchemaVersion = 'studio.broadcastLegalize.v1';

/// Soft-shoulder curve anchors used by `web_full_range_audit` when
/// a shoulder is actually required. Verified on FFmpeg 7.1.5
/// `curves` with `interp=pchip`: mid-gray code 128 stays 128, the
/// interval around 0.15..0.85 is identity, and only the extremes
/// are pressed inward.
const broadcastLegalizeSoftShoulderPoints = <(double, double)>[
  (0.0, 4 / 255.0),
  (0.15, 0.15),
  (0.5, 0.5),
  (0.85, 0.85),
  (1.0, 251 / 255.0),
];
