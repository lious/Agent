/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 33.04
/// standalone stereo-widen planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=extrastereo` on
/// FFmpeg 7.1.5 plus isolated probes of `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1. These facts are probe-locked on that binary,
/// not guessed from older docs:
///   * `m` is `<float>` difference coefficient, from -10 to 10,
///     default **2.5**.
///   * `c` is `<boolean>` enable clipping, default **true**
///     (written as `c=1` in compiled graphs, never `c=true`).
///   * Timeline `enable` is supported. This planner never emits
///     it.
///   * A bare `extrastereo` is **not** identity and is **not**
///     `report_only`. On this binary it equals explicit
///     `extrastereo=m=2.5:c=1` and changes PCM (peak
///     −30.060426 → −23.342636 dB). `report_only` must be an
///     empty graph and must never emit `extrastereo` of any
///     form.
///   * `m=1` (with `c=1` or `c=0`) is bit-identical identity
///     on this box and must never be treated as “already
///     widened”. Mid RMS stays 514.322381; side RMS scales by
///     `m`.
///   * Compiled strings always use the long names `m` and `c`,
///     and always emit them in that fixed key order: `m`, then
///     `c`. Both keys are always written. Locked apply graphs:
///     `[0:a]extrastereo=m=1.5:c=1[es_out]`
///     `[0:a]extrastereo=m=2.5:c=1[es_out]`
///     The strong graph must still write `m=2.5:c=1` even
///     though 2.5 is the binary default.
///   * The output pad is always `es_out`. It is never
///     `aem_out`, `rhp_out`, `hlp_out`, or `mhn_out`.
///     `extrastereo` does not change duration, sample rate, or
///     (legal stereo) channel count; expected output duration
///     equals program duration.
///   * This phase only accepts a 2-channel stereo layout.
///     Feeding mono into `extrastereo=m=1.5:c=1` on this box
///     silently becomes 2 ch. Mono, 2.1 (3 ch), 5.1 (6 ch),
///     or any other layout is rejected with an empty graph.
///   * Difference-coefficient policy (locked here, in the
///     planner, and in tests):
///       - Legal apply window: `1 < m ≤ 10`. `m=10` is
///         allowed. Negative `m` would invert the difference
///         signal and is not used by presets.
///       - When the caller does not override `m`, the
///         catalogued apply preset supplies it.
///       - Missing `m` and no preset, or `m=1`, yields an
///         empty graph plus error `insufficientExtrastereoSpec`.
///         These are never treated as already widened.
///       - A negative value, 0, a non-finite number, a value
///         in `(−∞, 1)` other than the identity case already
///         covered, or `m>10` yields an empty graph plus
///         error `invalidExtrastereoSpec`. The planner never
///         clamps into the window.
///       - Custom `m` in `(1, 10]` compiles to
///         `[0:a]extrastereo=m=<canonical>:c=1[es_out]`.
///       - Apply presets always write `c=1`. Do not use a
///         `c=1` vs `c=0` SHA difference as a pass condition
///         (on this box they are bit-identical on both the
///         −12 dB board and a +3 dB hot board; not yet
///         clipping).
///       - `report_only`: empty graph, PCM unchanged, warning
///         `report_only_no_filter`. Echo the declared `m` /
///         `c` / layout, or the documented defaults `m=2.5`
///         and `c=1` when the caller does not declare them.
///         Never emit `extrastereo` on this path, even a bare
///         default.
///       - Non-finite / invalid sample rate, channel count,
///         duration, or input index: empty graph plus the
///         matching structured error (`invalid_sample_rate`,
///         `invalid_channel_count`, `invalid_duration`,
///         `invalid_input_index`). A channel count in the
///         accepted numeric range that is not stereo uses
///         `unsupportedChannelLayout` instead.
///   * This planner never emits `stereowiden`, `crossfeed`,
///     `bs2b`, `stereotools`, `dialoguenhance`, `aemphasis`,
///     `highpass`, `lowpass`, `bandreject`, `enable=`, a bare
///     `extrastereo`, or any pad other than `es_out`. It never
///     reuses the occupied preset ids `deemph_*`,
///     `outdoor_wind_rumble`, `rumble_cut_*`, `hiss_cut_*`, or
///     `hum_notch_*`, and never calls AemphasisPlanner /
///     DialogueCleanupPlanner / stems / voice_enhance /
///     fx_chain / RumbleHighpassPlanner / HissLowpassPlanner /
///     MainsHumNotchPlanner APIs. It never launches FFmpeg.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const extrastereoEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const extrastereoDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const extrastereoSampleRateMin = 1;

/// Accepted sample-rate ceiling, in Hz.
const extrastereoSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
/// This planner only applies to stereo (2 ch).
const extrastereoDefaultChannelCount = 2;

/// Accepted channel-count floor for numeric geometry checks.
const extrastereoChannelCountMin = 1;

/// Accepted channel-count ceiling for numeric geometry checks.
const extrastereoChannelCountMax = 32;

/// Required channel count for a legal apply / report path.
const extrastereoRequiredChannelCount = 2;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const extrastereoTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const extrastereoTimeMax = 3600.0;

/// Maximum FFmpeg input index accepted on a bed.
const extrastereoInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const extrastereoSampleCountMax = (1 << 53) - 1;

/// Documented default difference coefficient echoed by
/// `report_only` and used by the `stereo_widen_strong` preset.
/// This is also the FFmpeg 7.1.5 binary default; locked graphs
/// still write it explicitly.
const extrastereoDefaultM = 2.5;

/// Mild apply-preset difference coefficient (`stereo_widen_mild`).
const extrastereoMildM = 1.5;

/// Strong apply-preset difference coefficient (`stereo_widen_strong`).
const extrastereoStrongM = 2.5;

/// Identity difference coefficient on this 7.1.5 binary. Never
/// treated as an apply success.
const extrastereoIdentityM = 1.0;

/// Inclusive apply-window ceiling for `m`. The legal window is
/// `1 < m ≤ 10`.
const extrastereoMMax = 10.0;

/// Exclusive apply-window floor for `m`. `m=1` is insufficient,
/// not invalid; values at or below 1 except exactly 1 are invalid.
const extrastereoMExclusiveMin = 1.0;

/// Documented default clipping flag echoed by `report_only` and
/// written by every apply preset (`c=1`, never `c=true`).
const extrastereoDefaultC = 1;

/// Occupied de-emphasis preset ids.
const extrastereoForbiddenAemphasisPresetIds = <String>{
  'deemph_cd',
  'deemph_riaa',
  'deemph_75fm',
  'deemph_50fm',
};

/// Occupied dialogue-cleanup preset id.
const extrastereoForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Occupied standalone rumble highpass preset ids.
const extrastereoForbiddenRumblePresetIds = <String>{
  'rumble_cut_40',
  'rumble_cut_80',
  'rumble_cut_120',
};

/// Occupied standalone hiss lowpass preset ids.
const extrastereoForbiddenHissPresetIds = <String>{
  'hiss_cut_8k',
  'hiss_cut_10k',
  'hiss_cut_12k',
};

/// Occupied standalone mains-hum notch preset ids.
const extrastereoForbiddenHumPresetIds = <String>{
  'hum_notch_50',
  'hum_notch_60',
  'hum_notch_50_harmonics',
  'hum_notch_60_harmonics',
};

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeExtrastereoDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeExtrastereoDouble(value);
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

/// Format a possibly missing difference coefficient for an error
/// or warning message. Null becomes `null`.
String formatDisplayM(double? value) {
  if (value == null) return 'null';
  return formatDisplayNumber(value);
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

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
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
  return sampleRateHz >= extrastereoSampleRateMin &&
      sampleRateHz <= extrastereoSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= extrastereoChannelCountMin &&
      channelCount <= extrastereoChannelCountMax;
}

/// True when the session is stereo (2 ch). Other layouts,
/// including mono, 2.1 (3 ch) and 5.1 (6 ch), are rejected.
bool isStereoChannelCount(int channelCount) {
  return channelCount == extrastereoRequiredChannelCount;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= extrastereoTimeEpsilon &&
      durationSec <= extrastereoTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= extrastereoInputIndexMax;
}

/// True when [m] is the bit-identical identity coefficient.
bool isIdentityM(double m) => m.isFinite && m == extrastereoIdentityM;

/// True when [m] is inside the legal apply window `1 < m ≤ 10`.
bool isLegalApplyM(double m) {
  return m.isFinite && m > extrastereoMExclusiveMin && m <= extrastereoMMax;
}

/// True when [m] is out of window (and is not the identity
/// insufficient case). Negative values, 0, values in `(0, 1)`,
/// values above 10, and non-finite numbers are invalid and must
/// not be clamped.
bool isInvalidM(double m) {
  if (isIdentityM(m)) return false;
  return !isLegalApplyM(m);
}

/// True when [graph] contains an `extrastereo` stage that is
/// missing an explicit `m=` first option (a bare `extrastereo`
/// or any stage that relies on the implicit `m=2.5:c=1`
/// defaults).
bool emitsBareExtrastereo(String graph) {
  if (graph.isEmpty) return false;
  var start = 0;
  while (true) {
    final index = graph.indexOf('extrastereo', start);
    if (index < 0) return false;
    if (!graph.startsWith('extrastereo=m=', index)) return true;
    start = index + 'extrastereo=m='.length;
  }
}

bool isForbiddenPresetId(String id) {
  return extrastereoForbiddenAemphasisPresetIds.contains(id) ||
      id == extrastereoForbiddenDialogueCleanupPresetId ||
      extrastereoForbiddenRumblePresetIds.contains(id) ||
      extrastereoForbiddenHissPresetIds.contains(id) ||
      extrastereoForbiddenHumPresetIds.contains(id) ||
      id.startsWith('deemph_') ||
      id.startsWith('rumble_cut_') ||
      id.startsWith('hiss_cut_') ||
      id.startsWith('hum_notch_');
}
