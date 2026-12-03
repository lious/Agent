/// Canonical JSON helpers for the video stabilization planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:convert';

import 'stabilization_exceptions.dart';

/// Returns [value] unchanged when it is a non-zero finite number, `0.0`
/// when [value] is negative zero, and throws otherwise.
double canonicalDouble(double value, String name) {
  if (value.isNaN || value.isInfinite) {
    throw StabilizationException(
      StabilizationErrorCode.invalidField,
      '$name must be a finite number',
    );
  }
  return value == 0.0 ? 0.0 : value;
}

/// Clamps a finite [value] into `[[min], [max]]` after folding `-0.0`.
double clampRange(double value, String name, double min, double max) {
  final finite = canonicalDouble(value, name);
  if (finite < min) {
    return min;
  }
  if (finite > max) {
    return max;
  }
  return finite;
}

/// Rejects a non-finite or out-of-range [value] instead of clamping.
double requireRange(double value, String name, double min, double max) {
  final finite = canonicalDouble(value, name);
  if (finite < min || finite > max) {
    throw StabilizationException(
      StabilizationErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return finite;
}

/// Rejects a non-positive finite number.
double requirePositive(double value, String name) {
  final finite = canonicalDouble(value, name);
  if (finite <= 0.0) {
    throw StabilizationException(
      StabilizationErrorCode.invalidField,
      '$name must be > 0, got $value',
    );
  }
  return finite;
}

/// Rejects a negative integer.
int requireNonNegativeInt(int value, String name) {
  if (value < 0) {
    throw StabilizationException(
      StabilizationErrorCode.invalidField,
      '$name must be >= 0, got $value',
    );
  }
  return value;
}

/// Rejects a non-positive integer.
int requirePositiveInt(int value, String name) {
  if (value <= 0) {
    throw StabilizationException(
      StabilizationErrorCode.invalidField,
      '$name must be > 0, got $value',
    );
  }
  return value;
}

/// Parses a required finite JSON number named [name].
double requireFinite(Object? json, String name) {
  if (json is! num) {
    throw StabilizationException(
      json == null
          ? StabilizationErrorCode.missingField
          : StabilizationErrorCode.invalidJson,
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
  throw StabilizationException(
    json == null
        ? StabilizationErrorCode.missingField
        : StabilizationErrorCode.invalidJson,
    'Field "$name" must be an integer',
  );
}

/// Parses a required JSON string named [name].
String requireString(Object? json, String name) {
  if (json is String) {
    return json;
  }
  throw StabilizationException(
    json == null
        ? StabilizationErrorCode.missingField
        : StabilizationErrorCode.invalidJson,
    'Field "$name" must be a string',
  );
}

/// Parses a required JSON boolean named [name].
bool requireBool(Object? json, String name) {
  if (json is bool) {
    return json;
  }
  throw StabilizationException(
    json == null
        ? StabilizationErrorCode.missingField
        : StabilizationErrorCode.invalidJson,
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
  throw StabilizationException(
    json == null
        ? StabilizationErrorCode.missingField
        : StabilizationErrorCode.invalidJson,
    'Field "$name" must be a JSON object',
  );
}

/// Parses a required JSON list named [name].
List<Object?> requireList(Object? json, String name) {
  if (json is List) {
    return List<Object?>.from(json);
  }
  throw StabilizationException(
    json == null
        ? StabilizationErrorCode.missingField
        : StabilizationErrorCode.invalidJson,
    'Field "$name" must be a JSON list',
  );
}

/// Reads a required field [key] from [json].
Object? requireField(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    throw StabilizationException(
      StabilizationErrorCode.missingField,
      'Field "$key" is required',
    );
  }
  return json[key];
}

/// Reads an optional field [key], returning `null` when it is absent
/// or explicitly `null`.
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
    throw const StabilizationException(
      StabilizationErrorCode.invalidField,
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
