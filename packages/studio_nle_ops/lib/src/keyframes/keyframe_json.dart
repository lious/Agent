/// Canonical JSON helpers for the keyframe curve engine.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import 'keyframe_exceptions.dart';

/// Returns [value] unchanged when it is a non-zero finite number, `0.0`
/// when [value] is negative zero, and throws otherwise.
double canonicalDouble(double value, String name) {
  if (value.isNaN || value.isInfinite) {
    throw KeyframeCurveException(
      KeyframeErrorCode.invalidField,
      '$name must be a finite number',
    );
  }
  return value == 0.0 ? 0.0 : value;
}

/// Parses a required finite JSON number named [name].
double requireFinite(Object? json, String name) {
  if (json is! num) {
    throw KeyframeCurveException(
      json == null
          ? KeyframeErrorCode.missingField
          : KeyframeErrorCode.invalidJson,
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
  throw KeyframeCurveException(
    json == null
        ? KeyframeErrorCode.missingField
        : KeyframeErrorCode.invalidJson,
    'Field "$name" must be an integer',
  );
}

/// Parses a required JSON string named [name].
String requireString(Object? json, String name) {
  if (json is String) {
    return json;
  }
  throw KeyframeCurveException(
    json == null
        ? KeyframeErrorCode.missingField
        : KeyframeErrorCode.invalidJson,
    'Field "$name" must be a string',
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
  throw KeyframeCurveException(
    json == null
        ? KeyframeErrorCode.missingField
        : KeyframeErrorCode.invalidJson,
    'Field "$name" must be a JSON object',
  );
}

/// Parses a required JSON list named [name].
List<Object?> requireList(Object? json, String name) {
  if (json is List) {
    return List<Object?>.from(json);
  }
  throw KeyframeCurveException(
    json == null
        ? KeyframeErrorCode.missingField
        : KeyframeErrorCode.invalidJson,
    'Field "$name" must be a JSON list',
  );
}

/// Reads a required field [key] from [json].
Object? requireField(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    throw KeyframeCurveException(
      KeyframeErrorCode.missingField,
      'Field "$key" is required',
    );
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
    throw const KeyframeCurveException(
      KeyframeErrorCode.invalidField,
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
