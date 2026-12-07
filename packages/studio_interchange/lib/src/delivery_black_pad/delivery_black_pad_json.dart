/// Canonical JSON and argument-validation helpers for the
/// Increment 35.02 delivery black-frame pad planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryBlackPadMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryBlackPadMaxDimension = 65535;

/// Inclusive upper bound used when validating frame rate.
const double deliveryBlackPadMaxFps = 240.0;

/// Inclusive upper bound for source duration and pad duration
/// (seconds). Matches the freeze-hold 24h ceiling used elsewhere
/// in Studio for time-based pad specs.
const double deliveryBlackPadMaxDurationSeconds = 86400.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryBlackPadDefaultOutputPixelFormat = 'yuv420p';

/// Default pad color written into every apply graph.
const String deliveryBlackPadDefaultColor = 'black';

/// Only legal `stop_mode` this planner emits.
const String deliveryBlackPadStopModeAdd = 'add';

/// Rejected `stop_mode` that would clone the last frame (freeze
/// hold territory). Emitting it is always `invalidBlackPadSpec`.
const String deliveryBlackPadStopModeClone = 'clone';

/// Schema id written into delivery-black-pad plans (Increment 35.02).
const String deliveryBlackPadSchemaVersion = 'studio.deliveryBlackPad.v1';

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryBlackPadCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryBlackPadRequireFinite(double value, String name) =>
    deliveryBlackPadCanonicalDouble(value, name);

void deliveryBlackPadRequireSafeInt(int value, String name) {
  if (value > deliveryBlackPadMaxSafeInt ||
      value < -deliveryBlackPadMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryBlackPadMaxSafeInt..'
      '$deliveryBlackPadMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryBlackPadRequireSafeNonNegativeInt(int value, String name) {
  deliveryBlackPadRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryBlackPadRequireSafePositiveInt(int value, String name) {
  deliveryBlackPadRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryBlackPadRequireDimension(int value, String name) {
  deliveryBlackPadRequireSafePositiveInt(value, name);
  if (value > deliveryBlackPadMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryBlackPadMaxDimension',
    );
  }
  return value;
}

String deliveryBlackPadRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

/// Soft-canonicalize a caller-declared pad duration.
///
/// Finite values are quantized. Non-finite values are returned as
/// `double.nan` so the planner can issue invalidBlackPadSpec
/// instead of throwing at construction.
double? deliveryBlackPadCanonicalStopDuration(num? value, String name) {
  if (value == null) return null;
  final asDouble = value.toDouble();
  if (!asDouble.isFinite) return double.nan;
  return deliveryBlackPadCanonicalDouble(asDouble, name);
}

bool deliveryBlackPadListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryBlackPadMapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> deliveryBlackPadUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryBlackPadUnmodifiableMap(
  Map<String, Object?> source,
) =>
    Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final entry in source.entries) entry.key: entry.value,
    });

String deliveryBlackPadRequireJsonString(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryBlackPadOptionalJsonString(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryBlackPadRequireJsonString(json, key);
}

double deliveryBlackPadRequireJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryBlackPadCanonicalDouble(value.toDouble(), key);
}

int deliveryBlackPadRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryBlackPadOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryBlackPadRequireJsonInt(json, key);
}

/// Optional stop duration: accepts finite numbers and leaves
/// non-finite values as `nan` for the planner.
double? deliveryBlackPadOptionalJsonStopDuration(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a number');
  }
  return deliveryBlackPadCanonicalStopDuration(value, key);
}

bool deliveryBlackPadRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryBlackPadRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryBlackPadRequireJsonMap(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, key, 'must be an object');
}

Map<String, Object?> deliveryBlackPadAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryBlackPadFormatCanonicalDouble(double value) {
  final normalized = deliveryBlackPadCanonicalDouble(value, 'number');
  if (normalized == normalized.roundToDouble()) {
    return normalized.toStringAsFixed(1);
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

String deliveryBlackPadEncodeCanonicalString(String value) {
  final buffer = StringBuffer('"');
  for (final unit in value.codeUnits) {
    switch (unit) {
      case 0x22:
        buffer.write(r'\"');
      case 0x5c:
        buffer.write(r'\\');
      case 0x08:
        buffer.write(r'\b');
      case 0x0c:
        buffer.write(r'\f');
      case 0x0a:
        buffer.write(r'\n');
      case 0x0d:
        buffer.write(r'\r');
      case 0x09:
        buffer.write(r'\t');
      default:
        if (unit < 0x20) {
          buffer.write('\\u${unit.toRadixString(16).padLeft(4, '0')}');
        } else {
          buffer.writeCharCode(unit);
        }
    }
  }
  buffer.write('"');
  return buffer.toString();
}

String deliveryBlackPadEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    if (!value.isFinite) {
      return 'null';
    }
    return deliveryBlackPadFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryBlackPadFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryBlackPadEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[
      for (final item in value) deliveryBlackPadEncodeCanonicalValue(item),
    ].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryBlackPadEncodeCanonicalString(key)}:'
            '${deliveryBlackPadEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryBlackPadEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryBlackPadEncodeCanonicalValue(json);

/// Stable FFmpeg duration token for `stop_duration=`.
///
/// Integers are written without a decimal so locked graphs match
/// `stop_duration=1` / `stop_duration=2`. Non-integers trim trailing
/// zeros after six fractional digits (same style as freeze-hold).
String deliveryBlackPadFormatSeconds(double value) {
  final finite = deliveryBlackPadCanonicalDouble(value, 'seconds');
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  var text = finite.toStringAsFixed(6);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Locked `tpad=stop_mode=add:stop_duration=…:color=…` token.
///
/// Key order is always `stop_mode`, `stop_duration`, `color`. Never
/// emits a bare `tpad`, `stop_mode=clone`, `start_mode`,
/// `start_duration`, or `enable=`.
String deliveryBlackPadFilterToken({
  required double stopDuration,
  required String color,
}) {
  deliveryBlackPadRequireNonEmptyString(color, 'color');
  if (!(stopDuration > 0.0) || !stopDuration.isFinite) {
    throw ArgumentError.value(
      stopDuration,
      'stopDuration',
      'must be a finite duration > 0',
    );
  }
  return 'tpad=stop_mode=$deliveryBlackPadStopModeAdd:'
      'stop_duration=${deliveryBlackPadFormatSeconds(stopDuration)}:'
      'color=$color';
}

/// Locked apply graph used by catalogued black-pad presets.
String deliveryBlackPadLockedGraph({
  required double stopDuration,
  required String color,
  String outputPixelFormat = deliveryBlackPadDefaultOutputPixelFormat,
}) {
  final token = deliveryBlackPadFilterToken(
    stopDuration: stopDuration,
    color: color,
  );
  deliveryBlackPadRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
  return '[0:v]$token,format=$outputPixelFormat[vout]';
}

/// True when [value] is a finite pad duration strictly greater than
/// zero and within [deliveryBlackPadMaxDurationSeconds].
bool deliveryBlackPadIsLegalStopDuration(double? value) {
  if (value == null) return false;
  if (!value.isFinite) return false;
  return value > 0.0 && value <= deliveryBlackPadMaxDurationSeconds;
}
