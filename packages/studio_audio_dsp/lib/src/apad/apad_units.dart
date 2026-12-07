/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 35.04
/// standalone program-silence-pad planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=apad` on FFmpeg
/// 7.1.5 plus isolated probes of `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1. These facts are probe-locked on that binary,
/// not guessed from older docs:
///   * `packet_size` is `<int>`, default 4096 — never emitted.
///   * `pad_len` is `<int64>` samples, default -1 — never emitted
///     by locked apply graphs (prefer time-based `pad_dur`).
///   * `whole_len` is `<int64>` samples, default -1 — never
///     emitted by locked apply graphs.
///   * `pad_dur` is `<duration>` seconds of silence to append,
///     default -0.000001.
///   * `whole_dur` is `<duration>` minimum target duration,
///     default -0.000001.
///   * Timeline `enable` is supported. This planner never emits
///     it.
///   * A bare `apad` is **not** a legal apply. On this binary it
///     pads forever until an outer `-t`. Even a `-t 5` cut that
///     stops at 5.000 s is not treated as success.
///   * Explicit `pad_dur=1` and `whole_dur=4` on the official
///     3.000 s / 48 kHz / 2 ch board both yield 4.000000 s /
///     192000 samples, WAV SHA
///     `90e5e68e92e18cb1a144386ca727d91fee0e73ef73c942acdfce7df37fa1e1dd`,
///     with the first 144000 samples bit-identical to the source
///     and the last 48000 samples all zero.
///   * `pad_dur=0` is bit-identical identity on this box and must
///     never be treated as “already padded”.
///   * `apad=pad_len=48000` is bit-identical on this board but
///     the planner still emits time-based `pad_dur`, not
///     `pad_len`.
///   * Compiled strings always use exactly one of `pad_dur=` or
///     `whole_dur=` (never both, never `pad_len` / `whole_len` /
///     `packet_size`). Locked apply graphs:
///     `[0:a]apad=pad_dur=1[ap_out]`
///     `[0:a]apad=whole_dur=4[ap_out]`
///     Exact integers are written without a trailing `.0`.
///   * The output pad is always `ap_out`. It is never `dn_out`,
///     `es_out`, `aem_out`, `mhn_out`, `rhp_out`, or `hlp_out`.
///   * `apad` does not change sample rate or (legal mono /
///     stereo) channel count. Expected output duration is
///     `source + pad_dur` or `whole_dur`.
///   * This phase accepts mono (1 ch) and stereo (2 ch). Other
///     layouts return an empty graph with
///     `unsupportedChannelLayout`.
///   * Pad-spec policy (locked here, in the planner, and in
///     tests):
///       - Missing pad declaration and no preset → empty graph
///         plus `insufficientApadSpec`.
///       - `pad_dur=0` → empty graph plus `insufficientApadSpec`
///         (identity, not success).
///       - Negative / non-finite / `whole_dur` ≤ source duration
///         → empty graph plus `invalidApadSpec`, never clamped.
///       - Declaring both `pad_dur` and `whole_dur` →
///         `invalidApadSpec`.
///       - `report_only`: empty graph, PCM unchanged, warning
///         `report_only_no_filter`. Echo declared pad_dur /
///         whole_dur and source duration. Never emit the string
///         `apad`.
///       - Never emit `loudnorm` / `dynaudnorm` / `alimiter` /
///         `atrim`, and never reuse ducking's fixed
///         `apad=pad_dur=1.0` as this tool.
///   * The planner never launches FFmpeg. Workbench state keys
///     (out of scope here) use `audioPad*` / `p35-apad-*`,
///     isolated from `dynaudNorm*` / `p34-dynaudnorm-*` /
///     `extraStereo*` / prior cleanup modules.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const apadEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const apadDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const apadSampleRateMin = 1;

/// Accepted sample-rate ceiling, in Hz.
const apadSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const apadDefaultChannelCount = 2;

/// Accepted channel-count floor for numeric geometry checks.
const apadChannelCountMin = 1;

/// Accepted channel-count ceiling for numeric geometry checks.
const apadChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const apadTimeEpsilon = 1e-6;

/// Accepted program-duration / whole-duration / output ceiling, in
/// seconds.
const apadTimeMax = 3600.0;

/// Maximum FFmpeg input index accepted on a bed.
const apadInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const apadSampleCountMax = (1 << 53) - 1;

/// Catalogued `apad_1s` pad duration in seconds.
const apadPresetPadDur1s = 1.0;

/// Catalogued `apad_whole_4s` whole duration in seconds.
const apadPresetWholeDur4s = 4.0;

/// Identity pad duration on this 7.1.5 binary. Never treated as an
/// apply success.
const apadIdentityPadDur = 0.0;

/// Occupied dynaudnorm preset ids.
const apadForbiddenDynaudnormPresetIds = <String>{
  'dynaudnorm_mild',
  'dynaudnorm_strong',
};

/// Occupied stereo-widen preset ids.
const apadForbiddenExtrastereoPresetIds = <String>{
  'stereo_widen_mild',
  'stereo_widen_strong',
};

/// Occupied de-emphasis preset ids.
const apadForbiddenAemphasisPresetIds = <String>{
  'deemph_cd',
  'deemph_riaa',
  'deemph_75fm',
  'deemph_50fm',
};

/// Occupied dialogue-cleanup preset id.
const apadForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Occupied standalone rumble highpass preset ids.
const apadForbiddenRumblePresetIds = <String>{
  'rumble_cut_40',
  'rumble_cut_80',
  'rumble_cut_120',
};

/// Occupied standalone hiss lowpass preset ids.
const apadForbiddenHissPresetIds = <String>{
  'hiss_cut_8k',
  'hiss_cut_10k',
  'hiss_cut_12k',
};

/// Occupied standalone mains-hum notch preset ids.
const apadForbiddenHumPresetIds = <String>{
  'hum_notch_50',
  'hum_notch_60',
  'hum_notch_50_harmonics',
  'hum_notch_60_harmonics',
};

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeApadDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeApadDouble(value);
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

/// Format a possibly missing duration for an error or warning
/// message. Null becomes `null`.
String formatDisplayOptionalNumber(double? value) {
  if (value == null) return 'null';
  return formatDisplayNumber(value);
}

/// Format a filter-graph duration so exact integers have no trailing
/// `.0` (locked graphs write `pad_dur=1`, `whole_dur=4`).
String formatApadFilterDuration(double value) {
  requireFinite(value, 'filter.duration');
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
  return sampleRateHz >= apadSampleRateMin &&
      sampleRateHz <= apadSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= apadChannelCountMin &&
      channelCount <= apadChannelCountMax;
}

/// True when the session is mono or stereo.
bool isSupportedChannelLayout(int channelCount) {
  return channelCount == 1 || channelCount == 2;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= apadTimeEpsilon &&
      durationSec <= apadTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= apadInputIndexMax;
}

/// True when [padDur] is the bit-identical identity pad.
bool isIdentityPadDur(double padDur) {
  return padDur.isFinite && padDur == apadIdentityPadDur;
}

/// True when [padDur] is a legal apply append duration (`> 0` and
/// within the accepted ceiling).
bool isLegalPadDur(double padDur) {
  return padDur.isFinite &&
      padDur > apadIdentityPadDur &&
      padDur <= apadTimeMax;
}

/// True when [padDur] is out of window (and is not the identity
/// insufficient case).
bool isInvalidPadDur(double padDur) {
  if (isIdentityPadDur(padDur)) return false;
  return !isLegalPadDur(padDur);
}

/// True when [wholeDur] is a legal target total duration strictly
/// greater than [sourceDurationSec] and within the accepted
/// ceiling.
bool isLegalWholeDur(double wholeDur, double sourceDurationSec) {
  if (!wholeDur.isFinite || !sourceDurationSec.isFinite) return false;
  if (wholeDur <= sourceDurationSec) return false;
  return wholeDur <= apadTimeMax;
}

/// True when [wholeDur] is invalid relative to [sourceDurationSec]
/// (including `≤ source`, negative, non-finite, or above the
/// ceiling). Never clamped.
bool isInvalidWholeDur(double wholeDur, double sourceDurationSec) {
  return !isLegalWholeDur(wholeDur, sourceDurationSec);
}

/// Expected output duration for a successful `pad_dur` apply.
double expectedDurationForPadDur(double sourceDurationSec, double padDur) {
  return canonicalizeApadDouble(sourceDurationSec + padDur);
}

/// True when [graph] contains an `apad` stage that is missing an
/// exclusive explicit `pad_dur=` or `whole_dur=` first option (a
/// bare `apad`, or any stage that relies on `pad_len` /
/// `whole_len` / `packet_size` / mixed keys).
bool emitsBareApad(String graph) {
  if (graph.isEmpty) return false;
  var start = 0;
  while (true) {
    final index = graph.indexOf('apad', start);
    if (index < 0) return false;
    if (!graph.startsWith('apad=pad_dur=', index) &&
        !graph.startsWith('apad=whole_dur=', index)) {
      return true;
    }
    start = index + 4;
  }
}

/// True when [graph] mixes `pad_dur` and `whole_dur`, or emits
/// sample-count / packet keys that locked graphs forbid.
bool emitsForbiddenApadKeys(String graph) {
  if (graph.isEmpty) return false;
  final hasPadDur = graph.contains('pad_dur=');
  final hasWholeDur = graph.contains('whole_dur=');
  if (hasPadDur && hasWholeDur) return true;
  return graph.contains('pad_len=') ||
      graph.contains('whole_len=') ||
      graph.contains('packet_size=');
}

bool isForbiddenPresetId(String id) {
  return apadForbiddenDynaudnormPresetIds.contains(id) ||
      apadForbiddenExtrastereoPresetIds.contains(id) ||
      apadForbiddenAemphasisPresetIds.contains(id) ||
      id == apadForbiddenDialogueCleanupPresetId ||
      apadForbiddenRumblePresetIds.contains(id) ||
      apadForbiddenHissPresetIds.contains(id) ||
      apadForbiddenHumPresetIds.contains(id) ||
      id.startsWith('dynaudnorm_') ||
      id.startsWith('stereo_widen_') ||
      id.startsWith('deemph_') ||
      id.startsWith('rumble_cut_') ||
      id.startsWith('hiss_cut_') ||
      id.startsWith('hum_notch_');
}
