/// Shared validation and locked-graph notes for the Phase 36.04
/// audio finisher-bake planner. Web-safe: no dart:io.
///
/// This baker only stitches already-landed [DynaudnormPlanner] /
/// [ApadPlanner] locked short graphs. Verified on FFmpeg
/// 7.1.5-0+deb13u1:
///   * Domain default order is dynaudnorm (pad was `dn_out`) then
///     apad (pad was `ap_out`); intermediate pads use `a1`, `a2`,
///     … and the bake endpoint is always `aout`.
///   * Locked default chain
///     `audio_bake_dynaudnorm_mild_then_apad_1s`:
///     `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]`
///   * Official 3.000 s / 48 kHz / 2 ch board WAV SHA after that
///     chain is
///     `76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed`
///     (4.000000 s / 192000 samples). Source SHA is
///     `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`.
///   * A bare `apad` pads forever until an outer `-t` and is
///     never emitted. `loudnorm` raises 48 kHz → 192 kHz on this
///     box and is never emitted. Sample rate and channel count
///     are never rewritten. Mono and stereo are accepted.
///   * `report_only`, empty child graphs, and insufficient /
///     failed child plans occupy no pad. When every segment is
///     skipped the bake graph is empty with
///     `insufficientBakeSpec`. Illegal order / unknown ids yield
///     `invalidBakeSpec` plus an empty graph (never clamped /
///     auto-reordered).
///   * The planner never launches FFmpeg. Workbench state keys
///     (`finisherBake*` / `p36-bake-*`) are reserved for 36.05;
///     this package never occupies `audioPad*` /
///     `p35-apad-*` / `dynaudNorm*` / `p34-dynaudnorm-*`.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const audioFinisherBakeEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one.
const audioFinisherBakeDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const audioFinisherBakeSampleRateMin = 1;

/// Accepted sample-rate ceiling, in Hz.
const audioFinisherBakeSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const audioFinisherBakeDefaultChannelCount = 2;

/// Accepted channel-count floor for numeric geometry checks.
const audioFinisherBakeChannelCountMin = 1;

/// Accepted channel-count ceiling for numeric geometry checks.
const audioFinisherBakeChannelCountMax = 32;

/// Accepted program-duration floor, in seconds.
const audioFinisherBakeTimeEpsilon = 1e-6;

/// Accepted program-duration / output ceiling, in seconds.
const audioFinisherBakeTimeMax = 3600.0;

/// Maximum FFmpeg input index accepted on a bed.
const audioFinisherBakeInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count.
const audioFinisherBakeSampleCountMax = (1 << 53) - 1;

/// Inclusive dart2js-safe integer ceiling. Never the signed 64-bit maximum shift form.
const audioFinisherBakeMaxSafeInt = (1 << 53) - 1;

/// Intermediate audio pad prefix (`a1`, `a2`, …). Locked default
/// chain uses `a1` between dynaudnorm and apad.
const audioFinisherBakePadPrefix = 'a';

/// Input stream kind written on applied bake graphs (`0:a`).
const audioFinisherBakeInputStreamKind = 'a';

/// Output pad written on applied bake graphs.
const audioFinisherBakeOutputPad = 'aout';

/// Dynaudnorm child planner output pad that must be rewritten.
const audioFinisherBakeDynaudnormChildPad = 'dn_out';

/// Apad child planner output pad that must be rewritten.
const audioFinisherBakeApadChildPad = 'ap_out';

/// Workbench default / recommended catalog bake-chain identifier.
const audioFinisherBakeDefaultPresetId =
    'audio_bake_dynaudnorm_mild_then_apad_1s';

/// Isolated package / test state-key prefix. Never `audioPad*` /
/// `dynaudNorm*` / workbench `finisherBake*` (reserved for 36.05).
const audioFinisherBakeStatePrefix = 'audioFinisherBake';

/// Isolated Increment 36.04 package test prefix. Workbench
/// `p36-bake-*` is reserved for 36.05.
const audioFinisherBakePackagePrefix = 'p36-audio-bake-';

/// Schema id written into audio finisher-bake plans.
const audioFinisherBakeSchemaVersion = 'studio.audio_finisher_bake.v1';

/// Locked default-chain export graph for
/// `audio_bake_dynaudnorm_mild_then_apad_1s`.
const audioBakeDynaudnormMildThenApad1sGraph =
    '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];'
    '[a1]apad=pad_dur=1[aout]';

/// Child segment ids resolved through [DynaudnormPlanner].
const audioFinisherBakeDynaudnormSegmentIds = <String>{
  'dynaudnorm_mild',
  'dynaudnorm_strong',
};

/// Child segment ids resolved through [ApadPlanner].
const audioFinisherBakeApadSegmentIds = <String>{
  'apad_1s',
  'apad_whole_4s',
};

/// Shared skip token (empty contribution).
const audioFinisherBakeSkipSegmentId = 'report_only';

/// Minimum required applied segment ids (Increment 36.04 brief).
const audioFinisherBakeRequiredSegmentIds = <String>{
  'dynaudnorm_mild',
  'dynaudnorm_strong',
  'apad_1s',
  'apad_whole_4s',
};

/// Occupied child / sibling preset id prefixes that bake-chain
/// identifiers must never reuse.
const audioFinisherBakeForbiddenPrefixIds = <String>[
  'dynaudnorm_',
  'apad_',
  'rumble_cut_',
  'hiss_cut_',
  'hum_notch_',
  'deemph_',
  'stereo_widen_',
];

/// Snap a finite double to the canonical JSON number grammar.
double canonicalizeAudioFinisherBakeDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeAudioFinisherBakeDouble(value);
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

List<String>? optionalJsonStringListArg(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final raw = requireJsonListArg(json, key);
  final values = <String>[];
  for (var i = 0; i < raw.length; i++) {
    final item = raw[i];
    if (item is String) {
      values.add(item);
      continue;
    }
    throw ArgumentError.value(
      item,
      '$key[$i]',
      'must be a string',
    );
  }
  return values;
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
  return sampleRateHz >= audioFinisherBakeSampleRateMin &&
      sampleRateHz <= audioFinisherBakeSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= audioFinisherBakeChannelCountMin &&
      channelCount <= audioFinisherBakeChannelCountMax;
}

/// True when the session is mono or stereo.
bool isSupportedChannelLayout(int channelCount) {
  return channelCount == 1 || channelCount == 2;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= audioFinisherBakeTimeEpsilon &&
      durationSec <= audioFinisherBakeTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= audioFinisherBakeInputIndexMax;
}

/// True when [id] reuses an occupied child / sibling prefix.
bool isForbiddenBakePresetId(String id) {
  for (final prefix in audioFinisherBakeForbiddenPrefixIds) {
    if (id.startsWith(prefix)) return true;
  }
  return id == 'outdoor_wind_rumble';
}

/// True when [graph] contains a bare `apad` stage (missing an
/// exclusive explicit `pad_dur=` or `whole_dur=`).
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

/// True when a finished bake graph still exposes child pads that
/// must have been rewritten away.
bool retainsChildOutputPads(String graph) {
  return graph.contains('[$audioFinisherBakeDynaudnormChildPad]') ||
      graph.contains('[$audioFinisherBakeApadChildPad]');
}

/// Stable intermediate pad label for segment index [i] when more
/// segments follow (`a1`, `a2`, …).
String audioFinisherBakeIntermediatePad(int i) =>
    '$audioFinisherBakePadPrefix${i + 1}';

bool listEquals(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
