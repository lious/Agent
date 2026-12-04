/// Canonical JSON helpers for the delivery-bumper planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:convert';

import 'delivery_bumper_exceptions.dart';

/// Inclusive maximum for millisecond durations and appearance windows.
///
/// Dart2js cannot represent every 64-bit integer; this cap stays inside
/// the 53-bit safe-integer range (`(1 << 53) - 1`).
const int deliveryBumperMaxInt = (1 << 53) - 1;

/// Returns [value] unchanged when it is a non-zero finite number, `0.0`
/// when [value] is negative zero, and throws otherwise.
double canonicalDouble(double value, String name) {
  if (value.isNaN || value.isInfinite) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      '$name must be a finite number',
    );
  }
  return value == 0.0 ? 0.0 : value;
}

/// Rejects a non-finite or out-of-range [value] instead of clamping.
double requireRange(double value, String name, double min, double max) {
  final finite = canonicalDouble(value, name);
  if (finite < min || finite > max) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return finite;
}

/// Rejects a non-positive integer.
int requirePositiveInt(int value, String name) {
  if (value <= 0) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      '$name must be > 0, got $value',
    );
  }
  return value;
}

/// Rejects a negative integer.
int requireNonNegativeInt(int value, String name) {
  if (value < 0) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      '$name must be >= 0, got $value',
    );
  }
  return value;
}

/// Rejects an integer outside `[min, max]`.
int requireIntRange(int value, String name, int min, int max) {
  if (value < min || value > max) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return value;
}

/// Parses a required finite JSON number named [name].
double requireFinite(Object? json, String name) {
  if (json is! num) {
    throw DeliveryBumperException(
      json == null
          ? DeliveryBumperErrorCode.missingField
          : DeliveryBumperErrorCode.invalidJson,
      'Field "$name" must be a finite number',
    );
  }
  return canonicalDouble(json.toDouble(), name);
}

/// Parses a required integer JSON number named [name].
///
/// Whole-valued doubles (for example `1.0`) are accepted and converted
/// with [num.toInt].
int requireInt(Object? json, String name) {
  if (json is int) {
    return json;
  }
  if (json is num && json.isFinite && json == json.roundToDouble()) {
    return json.toInt();
  }
  throw DeliveryBumperException(
    json == null
        ? DeliveryBumperErrorCode.missingField
        : DeliveryBumperErrorCode.invalidJson,
    'Field "$name" must be an integer',
  );
}

/// Parses a required JSON string named [name].
String requireString(Object? json, String name) {
  if (json is String) {
    return json;
  }
  throw DeliveryBumperException(
    json == null
        ? DeliveryBumperErrorCode.missingField
        : DeliveryBumperErrorCode.invalidJson,
    'Field "$name" must be a string',
  );
}

/// Parses a required non-empty trimmed JSON string named [name].
String requireNonEmptyString(Object? json, String name) {
  final value = requireString(json, name).trim();
  if (value.isEmpty) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return value;
}

/// Parses a required JSON boolean named [name].
bool requireBool(Object? json, String name) {
  if (json is bool) {
    return json;
  }
  throw DeliveryBumperException(
    json == null
        ? DeliveryBumperErrorCode.missingField
        : DeliveryBumperErrorCode.invalidJson,
    'Field "$name" must be a boolean',
  );
}

/// Parses a required JSON object named [name].
Map<String, dynamic> requireObject(Object? json, String name) {
  if (json is Map<String, dynamic>) {
    return json;
  }
  if (json is Map) {
    return json.map((key, value) => MapEntry('$key', value));
  }
  throw DeliveryBumperException(
    json == null
        ? DeliveryBumperErrorCode.missingField
        : DeliveryBumperErrorCode.invalidJson,
    'Field "$name" must be a JSON object',
  );
}

/// Parses a required JSON list named [name].
List<Object?> requireList(Object? json, String name) {
  if (json is List) {
    return List<Object?>.from(json);
  }
  throw DeliveryBumperException(
    json == null
        ? DeliveryBumperErrorCode.missingField
        : DeliveryBumperErrorCode.invalidJson,
    'Field "$name" must be a JSON list',
  );
}

/// Reads a required field [key] from [json].
Object? requireField(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.missingField,
      'Field "$key" is required',
    );
  }
  return json[key];
}

/// Reads an optional field [key] from [json]. `null` or a missing key
/// both yield `null`.
Object? optionalField(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    return null;
  }
  return json[key];
}

/// Deep-equality for two lists.
bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

/// Returns an unmodifiable copy of [source].
List<T> unmodifiableList<T>(Iterable<T> source) {
  return List<T>.unmodifiable(List<T>.from(source));
}

/// Formats a finite number for FFmpeg filter arguments (four decimals,
/// `-0.0` already folded by [canonicalDouble]).
String formatFilterDouble(double value) {
  return canonicalDouble(value, 'filter number').toStringAsFixed(4);
}

/// Formats a millisecond instant as a three-decimal FFmpeg time in
/// seconds (`1234` → `1.234`).
String formatFilterSeconds(int ms) {
  requireNonNegativeInt(ms, 'milliseconds');
  return (ms / 1000.0).toStringAsFixed(3);
}

/// Formats a millisecond instant as an ASS / Markdown timecode
/// `H:MM:SS.cc` (centiseconds, truncated).
String formatAssTimecode(int ms) {
  requireNonNegativeInt(ms, 'milliseconds');
  final hours = ms ~/ 3600000;
  final minutes = (ms % 3600000) ~/ 60000;
  final seconds = (ms % 60000) ~/ 1000;
  final centiseconds = (ms % 1000) ~/ 10;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  final cs = centiseconds.toString().padLeft(2, '0');
  return '$hours:$mm:$ss.$cs';
}

/// Recursively normalizes [value] for canonical encoding.
///
/// Object keys are sorted lexicographically, `-0.0` is folded to `0.0`,
/// and non-finite numbers are rejected.
Object? canonicalizeJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return {for (final key in keys) key: canonicalizeJson(value[key])};
  }
  if (value is List) {
    return [for (final item in value) canonicalizeJson(item)];
  }
  if (value is double) {
    return canonicalDouble(value, 'json number');
  }
  if (value is num && (value.isNaN || value.isInfinite)) {
    throw const DeliveryBumperException(
      DeliveryBumperErrorCode.invalidField,
      'json number must be a finite number',
    );
  }
  return value;
}

/// Pretty-printed JSON (2-space indent) with lexicographically sorted
/// keys, canonical zeros, and a trailing-newline-free payload.
String canonicalJson(Object? value) {
  return const JsonEncoder.withIndent('  ').convert(canonicalizeJson(value));
}
