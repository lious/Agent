/// Broadcast / platform legal-range legalize planner (Increment 24.03).
///
/// Plans a deterministic FFmpeg 7.1.5 filter chain that presses
/// super-white, super-black and out-of-gamut saturation back into a
/// catalogued legal range. Mid-gray (8-bit code 128, or the equivalent
/// mid code at 10 / 12 bit) is left untouched by the hard limiter and
/// by the soft-shoulder curve.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=format|limiter|scale|setparams|curves|colorlevels|eq`):
///   * `limiter` hard-clips integer code values and is the primary
///     studio / Rec.709-safe / YouTube limited tool (mid-gray stays).
///   * `scale` `in_range` / `out_range` tags the delivery range
///     without remapping mid-gray when in and out match.
///   * `setparams` stamps the output color range metadata.
///   * `curves` `interp=pchip` is used only by
///     `web_full_range_audit` when a soft shoulder is actually
///     required; a mid-gray anchor at `0.5/0.5` keeps code 128 still.
///   * `colorlevels` and `eq` were verified to exist, but rejected
///     for this planner: a linear `colorlevels` stretch moves mid-gray,
///     and `eq=saturation` rounded a neutral 128,128,128 patch.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace the existing scopes analyzer, look-match, LUT or
/// tone-map paths. Optional [BroadcastGamutAudit] / [VideoScopeReport]
/// input is consumed read-only.
library;

export 'broadcast_legalize_codes.dart';
export 'broadcast_legalize_models.dart';
export 'broadcast_legalize_planner.dart';
export 'broadcast_legalize_preset.dart';
