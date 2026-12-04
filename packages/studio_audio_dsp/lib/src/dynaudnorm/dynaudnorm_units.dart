/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 34.04
/// standalone dynamic-loudness-normalization planner.
/// Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=dynaudnorm` on
/// FFmpeg 7.1.5 plus isolated probes of `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1. These facts are probe-locked on that binary,
/// not guessed from older docs:
///   * `framelen` is `<int>` frame length in msec, 10–8000,
///     default **500**. Always written with the long name.
///   * `gausssize` is `<int>` filter size, 3–301, default
///     **31**. Must be odd. Always written with the long name.
///   * `peak` is `<double>` 0–1, default **0.95**.
///   * `maxgain` is `<double>` max amplification, 1–100,
///     default **10**.
///   * `targetrms` is `<double>` 0–1, default **0**.
///   * `coupling` is `<boolean>` default **true** (written
///     as `coupling=1`, never `coupling=true`).
///   * `correctdc` is `<boolean>` default **false**
///     (`correctdc=0`).
///   * `altboundary` is `<boolean>` default **false**
///     (`altboundary=0`).
///   * `compress` is `<double>` 0–30, default **0**.
///   * `threshold` is `<double>` 0–1, default **0**.
///   * Also present on this binary but never emitted:
///     `channels` / `h`, `overlap` / `o`, `curve` / `v`.
///   * Timeline `enable` is supported. This planner never
///     emits it.
///   * A bare `dynaudnorm` equals the defaults
///     (`framelen=500:gausssize=31` …). On the official 3 s
///     board it is bit-identical identity (source SHA
///     unchanged, peak stays −30.060426 dB) because the
///     default Gaussian window is about 31×500 ms ≈ 15.5 s,
///     longer than the programme. The same default graph
///     DOES change PCM on a 20 s board (peak → −13.154848
///     dB). `report_only` must be an empty graph and must
///     never emit `dynaudnorm` of any form. A default-window
///     graph must never be used as proof of normalization
///     on the 3 s board.
///   * Compiled strings always use the long names in this
///     fixed key order, and always write every listed key:
///     `framelen`, `gausssize`, `peak`, `maxgain`,
///     `targetrms`, `coupling`, `correctdc`, `altboundary`,
///     `compress`, `threshold`. Integers are written without
///     a trailing `.0`. Locked apply graphs:
///     `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`
///     `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`
///   * The output pad is always `dn_out`. It is never
///     `es_out`, `aem_out`, `mhn_out`, `rhp_out`, or
///     `hlp_out`. `dynaudnorm` does not change duration,
///     sample rate, or (legal mono / stereo) channel count;
///     expected output duration equals program duration.
///   * This planner accepts mono (1 ch) and stereo (2 ch).
///     Other layouts such as 5.1 may be rejected. It never
///     rewrites the session layout or sample rate.
///   * Specification policy (locked here, in the planner,
///     and in tests):
///       - Legal `framelen` is 10–8000 inclusive. Legal
///         `gausssize` is an odd integer in 3–301 inclusive.
///         Legal `peak` is 0–1, `maxgain` is 1–100,
///         `targetrms` is 0–1, `compress` is 0–30,
///         `threshold` is 0–1.
///       - When the caller does not override a field, the
///         catalogued apply preset supplies it.
///       - Missing window (`framelen` / `gausssize`) or peak
///         (or `maxgain`) and no preset yields an empty
///         graph plus error `insufficientDynaudnormSpec`.
///         These are never treated as already normalized.
///       - Out of range, an even `gausssize`, or a
///         non-finite number yields an empty graph plus
///         error `invalidDynaudnormSpec`. The planner never
///         clamps into the window.
///       - A caller who explicitly supplies a complete
///         custom spec that happens to be the binary
///         defaults may have that custom graph compiled.
///         Tests and the 3 s E2E must not treat that graph
///         as proof of apply. Apply presets always use the
///         locked short window `framelen=100:gausssize=3`.
///       - `report_only`: empty graph, PCM unchanged,
///         warning `report_only_no_filter`. Echo the
///         declared window / peak / gain, or the catalogued
///         inspection values when the caller does not
///         declare them. Never emit `dynaudnorm` on this
///         path, even a bare default.
///       - Non-finite / invalid sample rate, channel count,
///         duration, or input index: empty graph plus the
///         matching structured error (`invalid_sample_rate`,
///         `invalid_channel_count`, `invalid_duration`,
///         `invalid_input_index`). A channel count in the
///         accepted numeric range that is not mono or
///         stereo uses `unsupportedChannelLayout`.
///   * This planner never emits `loudnorm`, `alimiter`,
///     `asoftclip`, `speechnorm`, `silenceremove`,
///     `extrastereo`, `aemphasis`, `enable=`, a bare
///     `dynaudnorm`, short aliases, `channels`, `overlap`,
///     `curve`, or any pad other than `dn_out`. It never
///     reuses the occupied preset ids `stereo_widen_*`,
///     `deemph_*`, `outdoor_wind_rumble`, `rumble_cut_*`,
///     `hiss_cut_*`, or `hum_notch_*`, and never calls
///     ExtrastereoPlanner / AemphasisPlanner /
///     DialogueCleanupPlanner / stems / voice_enhance /
///     fx_chain planner APIs. It never launches FFmpeg.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const dynaudnormEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const dynaudnormDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const dynaudnormSampleRateMin = 1;

/// Accepted sample-rate ceiling, in Hz.
const dynaudnormSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const dynaudnormDefaultChannelCount = 2;

/// Accepted channel-count floor for numeric geometry checks.
const dynaudnormChannelCountMin = 1;

/// Accepted channel-count ceiling for numeric geometry checks.
const dynaudnormChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const dynaudnormTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const dynaudnormTimeMax = 3600.0;

/// Maximum FFmpeg input index accepted on a bed.
const dynaudnormInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const dynaudnormSampleCountMax = (1 << 53) - 1;

/// Inclusive legal `framelen` floor, in milliseconds.
const dynaudnormFramelenMin = 10;

/// Inclusive legal `framelen` ceiling, in milliseconds.
const dynaudnormFramelenMax = 8000;

/// FFmpeg 7.1.5 binary default `framelen`. Not used by apply
/// presets (those lock the short window). Echoed only when a
/// caller has not declared a value on the report-only path
/// and the catalogued inspection window is used instead.
const dynaudnormBinaryDefaultFramelen = 500;

/// Locked short-window `framelen` used by apply presets, in ms.
const dynaudnormPresetFramelen = 100;

/// Inclusive legal `gausssize` floor (must also be odd).
const dynaudnormGausssizeMin = 3;

/// Inclusive legal `gausssize` ceiling (must also be odd).
const dynaudnormGausssizeMax = 301;

/// FFmpeg 7.1.5 binary default `gausssize`. Not used by apply
/// presets.
const dynaudnormBinaryDefaultGausssize = 31;

/// Locked short-window `gausssize` used by apply presets.
const dynaudnormPresetGausssize = 3;

/// Inclusive legal `peak` floor.
const dynaudnormPeakMin = 0.0;

/// Inclusive legal `peak` ceiling.
const dynaudnormPeakMax = 1.0;

/// Documented / catalogued `peak` (also the binary default).
const dynaudnormDefaultPeak = 0.95;

/// Inclusive legal `maxgain` floor.
const dynaudnormMaxgainMin = 1.0;

/// Inclusive legal `maxgain` ceiling.
const dynaudnormMaxgainMax = 100.0;

/// Mild apply-preset / binary-default `maxgain`.
const dynaudnormMildMaxgain = 10.0;

/// Strong apply-preset `maxgain`.
const dynaudnormStrongMaxgain = 100.0;

/// Inclusive legal `targetrms` floor.
const dynaudnormTargetrmsMin = 0.0;

/// Inclusive legal `targetrms` ceiling.
const dynaudnormTargetrmsMax = 1.0;

/// Catalogued / binary-default `targetrms`.
const dynaudnormDefaultTargetrms = 0.0;

/// Catalogued coupling flag written as `coupling=1`.
const dynaudnormDefaultCoupling = 1;

/// Catalogued correctdc flag written as `correctdc=0`.
const dynaudnormDefaultCorrectDc = 0;

/// Catalogued altboundary flag written as `altboundary=0`.
const dynaudnormDefaultAltboundary = 0;

/// Inclusive legal `compress` floor.
const dynaudnormCompressMin = 0.0;

/// Inclusive legal `compress` ceiling.
const dynaudnormCompressMax = 30.0;

/// Catalogued / binary-default `compress`.
const dynaudnormDefaultCompress = 0.0;

/// Inclusive legal `threshold` floor.
const dynaudnormThresholdMin = 0.0;

/// Inclusive legal `threshold` ceiling.
const dynaudnormThresholdMax = 1.0;

/// Catalogued / binary-default `threshold`.
const dynaudnormDefaultThreshold = 0.0;

/// Occupied stereo-widen preset ids.
const dynaudnormForbiddenExtrastereoPresetIds = <String>{
  'stereo_widen_mild',
  'stereo_widen_strong',
};

/// Occupied de-emphasis preset ids.
const dynaudnormForbiddenAemphasisPresetIds = <String>{
  'deemph_cd',
  'deemph_riaa',
  'deemph_75fm',
  'deemph_50fm',
};

/// Occupied dialogue-cleanup preset id.
const dynaudnormForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Occupied standalone rumble highpass preset ids.
const dynaudnormForbiddenRumblePresetIds = <String>{
  'rumble_cut_40',
  'rumble_cut_80',
  'rumble_cut_120',
};

/// Occupied standalone hiss lowpass preset ids.
const dynaudnormForbiddenHissPresetIds = <String>{
  'hiss_cut_8k',
  'hiss_cut_10k',
  'hiss_cut_12k',
};

/// Occupied standalone mains-hum notch preset ids.
const dynaudnormForbiddenHumPresetIds = <String>{
  'hum_notch_50',
  'hum_notch_60',
  'hum_notch_50_harmonics',
  'hum_notch_60_harmonics',
};

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeDynaudnormDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeDynaudnormDouble(value);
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

/// Format a possibly missing number for an error or warning
/// message. Null becomes `null`.
String formatDisplayOptionalNumber(double? value) {
  if (value == null) return 'null';
  return formatDisplayNumber(value);
}

/// Format a possibly missing integer for an error or warning
/// message. Null becomes `null`.
String formatDisplayOptionalInt(int? value) {
  if (value == null) return 'null';
  return value.toString();
}

/// Format a filter-graph number so exact integers have no trailing
/// `.0` (locked graphs write `maxgain=10`, `targetrms=0`,
/// `peak=0.95`).
String formatDynaudnormFilterNumber(double value) {
  requireFinite(value, 'filter.number');
  final normalized = value.abs() < 1e-12 ? 0.0 : value;
  if (normalized == normalized.roundToDouble()) {
    return normalized.round().toString();
  }
  var text = normalized.toStringAsFixed(8);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = '${text}0';
  }
  return text;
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
  return sampleRateHz >= dynaudnormSampleRateMin &&
      sampleRateHz <= dynaudnormSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= dynaudnormChannelCountMin &&
      channelCount <= dynaudnormChannelCountMax;
}

/// True when the session is mono or stereo. Other layouts,
/// including 5.1 (6 ch), are rejected.
bool isSupportedChannelLayout(int channelCount) {
  return channelCount == 1 || channelCount == 2;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= dynaudnormTimeEpsilon &&
      durationSec <= dynaudnormTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= dynaudnormInputIndexMax;
}

bool isLegalFramelen(int framelen) {
  return framelen >= dynaudnormFramelenMin &&
      framelen <= dynaudnormFramelenMax;
}

/// True when [gausssize] is an odd integer in 3–301 inclusive.
bool isLegalGausssize(int gausssize) {
  return gausssize >= dynaudnormGausssizeMin &&
      gausssize <= dynaudnormGausssizeMax &&
      gausssize.isOdd;
}

bool isLegalPeak(double peak) {
  return peak.isFinite &&
      peak >= dynaudnormPeakMin &&
      peak <= dynaudnormPeakMax;
}

bool isLegalMaxgain(double maxgain) {
  return maxgain.isFinite &&
      maxgain >= dynaudnormMaxgainMin &&
      maxgain <= dynaudnormMaxgainMax;
}

bool isLegalTargetrms(double targetrms) {
  return targetrms.isFinite &&
      targetrms >= dynaudnormTargetrmsMin &&
      targetrms <= dynaudnormTargetrmsMax;
}

bool isLegalCompress(double compress) {
  return compress.isFinite &&
      compress >= dynaudnormCompressMin &&
      compress <= dynaudnormCompressMax;
}

bool isLegalThreshold(double threshold) {
  return threshold.isFinite &&
      threshold >= dynaudnormThresholdMin &&
      threshold <= dynaudnormThresholdMax;
}

bool isLegalBooleanFlag(int value) => value == 0 || value == 1;

/// True when [graph] contains a `dynaudnorm` stage that is
/// missing an explicit `framelen=` first option (a bare
/// `dynaudnorm` or any stage that relies on the implicit
/// `framelen=500:gausssize=31` defaults).
bool emitsBareDynaudnorm(String graph) {
  if (graph.isEmpty) return false;
  var start = 0;
  while (true) {
    final index = graph.indexOf('dynaudnorm', start);
    if (index < 0) return false;
    if (!graph.startsWith('dynaudnorm=framelen=', index)) return true;
    start = index + 'dynaudnorm=framelen='.length;
  }
}

/// True when a compiled graph uses the binary default window
/// `framelen=500:gausssize=31`. Allowed only for an explicit
/// custom spec; never a 3 s-board apply proof, and never a
/// `report_only` graph.
bool usesBinaryDefaultWindow(String graph) {
  return graph.contains('framelen=500') && graph.contains('gausssize=31');
}

bool isForbiddenPresetId(String id) {
  return dynaudnormForbiddenExtrastereoPresetIds.contains(id) ||
      dynaudnormForbiddenAemphasisPresetIds.contains(id) ||
      id == dynaudnormForbiddenDialogueCleanupPresetId ||
      dynaudnormForbiddenRumblePresetIds.contains(id) ||
      dynaudnormForbiddenHissPresetIds.contains(id) ||
      dynaudnormForbiddenHumPresetIds.contains(id) ||
      id.startsWith('stereo_widen_') ||
      id.startsWith('deemph_') ||
      id.startsWith('rumble_cut_') ||
      id.startsWith('hiss_cut_') ||
      id.startsWith('hum_notch_');
}
