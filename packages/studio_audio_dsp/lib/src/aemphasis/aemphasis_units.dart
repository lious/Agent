/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 32.04
/// standalone de-emphasis planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=aemphasis` on
/// FFmpeg 7.1.5 plus isolated probes of `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1. These facts are probe-locked on that binary,
/// not guessed from older docs:
///   * `level_in` is `<double>` from 0 to 64, default **1**.
///   * `level_out` is `<double>` from 0 to 64, default **1**.
///   * `mode` is `<int>` from 0 to 1, default **reproduction**
///     (0). The other value is `production` (1).
///   * `type` is `<int>` from 0 to 8, default **cd** (4). Named
///     values: `col`, `emi`, `bsi`, `riaa`, `cd`, `50fm`,
///     `75fm`, `50kf`, `75kf`.
///   * Timeline `enable` is supported. This planner never emits
///     it, and never emits `level_in` / `level_out` (adding
///     `level_in=1:level_out=1` is bit-identical on this box,
///     but locked apply graphs omit the levels).
///   * A bare `aemphasis` is **not** identity and is **not**
///     `report_only`. On this binary it equals explicit
///     `aemphasis=mode=reproduction:type=cd` and changes PCM.
///     `report_only` must be an empty graph and must never emit
///     `aemphasis` of any form.
///   * Compiled strings always use the long names `mode` and
///     `type`, and always emit them in that fixed key order:
///     `mode`, then `type`. Locked apply graphs:
///     `[0:a]aemphasis=mode=reproduction:type=cd[aem_out]`
///     `[0:a]aemphasis=mode=reproduction:type=riaa[aem_out]`
///     `[0:a]aemphasis=mode=reproduction:type=75fm[aem_out]`
///     `[0:a]aemphasis=mode=reproduction:type=50fm[aem_out]`
///   * The output pad is always `aem_out`. It is never
///     `rhp_out`, `hlp_out`, or `mhn_out`. `aemphasis` does not
///     change duration; expected output duration equals program
///     duration.
///   * Type / mode policy (locked here, in the planner, and in
///     tests):
///       - Accepted apply types for this phase are exactly
///         `cd`, `riaa`, `75fm`, and `50fm`.
///       - This phase's apply presets always use
///         `mode=reproduction` (de-emphasis).
///       - When the caller does not override type or mode, the
///         catalogued preset supplies both.
///       - When the caller overrides type or mode, both must be
///         supplied together (after ASCII/Unicode trim). A
///         missing or whitespace-only mode, or a mode that is
///         not `reproduction` or `production`, yields an empty
///         graph plus error `insufficientEmphasisSpec`.
///       - An empty type (including a whitespace-only type
///         override) or any type other than the four accepted
///         apply types — including FFmpeg's `col`, `emi`,
///         `bsi`, `50kf`, `75kf`, and typos — yields an empty
///         graph plus error `invalidEmphasisType`. The planner
///         never guesses a curve from a dialogue-cleanup or
///         loudness profile.
///       - An explicit `mode=production` request yields an
///         empty graph plus error `production_mode_unsupported`.
///         Production is the inverse of reproduction, but a
///         production-then-reproduction s16 roundtrip is **not**
///         bit-identical on this box; E2E must never use that
///         roundtrip SHA as a pass condition. This phase does
///         not provide production pre-emphasis as an apply
///         preset.
///       - `report_only`: empty graph, PCM unchanged, warning
///         `report_only_no_filter`. Echo the declared type/mode,
///         or the documented defaults `type=cd` and
///         `mode=reproduction` when the caller does not declare
///         them. Never emit `aemphasis` on this path, even a
///         bare default.
///       - Non-finite / invalid sample rate, channel count,
///         duration, or input index: empty graph plus the
///         matching structured error (`invalid_sample_rate`,
///         `invalid_channel_count`, `invalid_duration`,
///         `invalid_input_index`).
///   * This planner never emits `highpass`, `lowpass`,
///     `treble`, `bass`, `equalizer`, `firequalizer`,
///     `bandreject`, `asubcut`, `loudnorm`, `dialoguenhance`,
///     `adeclick`, `adeclip`, `adelay`, a room-tone bed,
///     `enable=`, `level_in`, `level_out`, a bare `aemphasis`,
///     or any pad other than `aem_out`. It never forges
///     emphasis-detection timestamps, never reuses the occupied
///     preset ids `outdoor_wind_rumble`, `rumble_cut_*`,
///     `hiss_cut_*`, or `hum_notch_*`, and never calls
///     DialogueCleanupPlanner / stems / voice_enhance /
///     fx_chain / RumbleHighpassPlanner / HissLowpassPlanner /
///     MainsHumNotchPlanner APIs.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const aemphasisEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const aemphasisDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const aemphasisSampleRateMin = 1;

/// Accepted sample-rate ceiling, in Hz.
const aemphasisSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const aemphasisDefaultChannelCount = 2;

/// Accepted channel-count floor.
const aemphasisChannelCountMin = 1;

/// Accepted channel-count ceiling.
const aemphasisChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const aemphasisTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const aemphasisTimeMax = 3600.0;

/// Maximum FFmpeg input index accepted on a bed.
const aemphasisInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const aemphasisSampleCountMax = (1 << 53) - 1;

/// Documented default curve type echoed by `report_only` and used
/// by the `deemph_cd` preset.
const aemphasisDefaultType = 'cd';

/// Documented default mode echoed by `report_only` and used by
/// every apply preset in this phase (de-emphasis).
const aemphasisDefaultMode = 'reproduction';

/// FFmpeg production / pre-emphasis mode. Not an apply preset in
/// this phase.
const aemphasisProductionMode = 'production';

/// Accepted apply types for this phase, in catalog order.
const aemphasisAcceptedApplyTypes = <String>['cd', 'riaa', '75fm', '50fm'];

/// Full FFmpeg 7.1.5 `type` vocabulary. Values outside
/// [aemphasisAcceptedApplyTypes] are never applied.
const aemphasisKnownFfmpegTypes = <String>[
  'col',
  'emi',
  'bsi',
  'riaa',
  'cd',
  '50fm',
  '75fm',
  '50kf',
  '75kf',
];

/// Occupied dialogue-cleanup preset id.
const aemphasisForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Occupied standalone rumble highpass preset ids.
const aemphasisForbiddenRumblePresetIds = <String>{
  'rumble_cut_40',
  'rumble_cut_80',
  'rumble_cut_120',
};

/// Occupied standalone hiss lowpass preset ids.
const aemphasisForbiddenHissPresetIds = <String>{
  'hiss_cut_8k',
  'hiss_cut_10k',
  'hiss_cut_12k',
};

/// Occupied standalone mains-hum notch preset ids.
const aemphasisForbiddenHumPresetIds = <String>{
  'hum_notch_50',
  'hum_notch_60',
  'hum_notch_50_harmonics',
  'hum_notch_60_harmonics',
};

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeAemphasisDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeAemphasisDouble(value);
}

/// Format a finite or non-finite number for an error / warning
/// message without throwing on NaN or Infinity.
String formatDisplayNumber(double value) {
  if (value.isNaN) return 'NaN';
  if (value.isInfinite) {
    return value.isNegative ? '-Infinity' : 'Infinity';
  }
  return formatCanonicalDouble(value);
}

/// Format a possibly missing / blank token for an error or warning
/// message. Null becomes `null`; blank becomes `""`.
String formatDisplayToken(String? value) {
  if (value == null) return 'null';
  if (value.isEmpty) return '""';
  return value;
}

int requireJsonIntArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? optionalJsonIntArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonIntArg(json, key);
}

String? optionalJsonStringArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonStringArg(json, key);
}

List<T> mapJsonObjectList<T>(
  Map<String, Object?> json,
  String key,
  T Function(Map<String, Object?> json) decode,
) {
  final raw = requireJsonListArg(json, key);
  final values = <T>[];
  for (final item in raw) {
    if (item is Map<String, Object?>) {
      values.add(decode(item));
      continue;
    }
    if (item is Map) {
      values.add(
        decode({
          for (final entry in item.entries) entry.key.toString(): entry.value,
        }),
      );
      continue;
    }
    throw ArgumentError.value(item, key, 'each entry must be an object');
  }
  return values;
}

bool isValidSampleRate(int sampleRateHz) {
  return sampleRateHz >= aemphasisSampleRateMin &&
      sampleRateHz <= aemphasisSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= aemphasisChannelCountMin &&
      channelCount <= aemphasisChannelCountMax;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= aemphasisTimeEpsilon &&
      durationSec <= aemphasisTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= aemphasisInputIndexMax;
}

/// True when [type] is one of the four accepted apply types.
bool isAcceptedApplyType(String type) {
  return aemphasisAcceptedApplyTypes.contains(type);
}

/// True when [mode] is the apply-path de-emphasis mode.
bool isReproductionMode(String mode) => mode == aemphasisDefaultMode;

/// True when [mode] is the unsupported production / pre-emphasis
/// mode.
bool isProductionMode(String mode) => mode == aemphasisProductionMode;

/// True when [value] is null or becomes empty after trim.
bool isMissingToken(String? value) {
  return value == null || value.trim().isEmpty;
}

/// Trim a caller-supplied type or mode token. Null stays null.
String? trimToken(String? value) {
  if (value == null) return null;
  return value.trim();
}

/// True when [graph] contains an `aemphasis` stage that is missing
/// an explicit `mode=` first option (a bare `aemphasis` or any
/// stage that relies on the implicit CD reproduction defaults).
bool emitsBareAemphasis(String graph) {
  if (graph.isEmpty) return false;
  var start = 0;
  while (true) {
    final index = graph.indexOf('aemphasis', start);
    if (index < 0) return false;
    if (!graph.startsWith('aemphasis=mode=', index)) return true;
    start = index + 'aemphasis=mode='.length;
  }
}

bool isForbiddenPresetId(String id) {
  return id == aemphasisForbiddenDialogueCleanupPresetId ||
      aemphasisForbiddenRumblePresetIds.contains(id) ||
      aemphasisForbiddenHissPresetIds.contains(id) ||
      aemphasisForbiddenHumPresetIds.contains(id) ||
      id.startsWith('rumble_cut_') ||
      id.startsWith('hiss_cut_') ||
      id.startsWith('hum_notch_');
}
