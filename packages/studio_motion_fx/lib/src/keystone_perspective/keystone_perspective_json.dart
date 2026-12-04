/// Canonical JSON helpers for the keystone-perspective planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:convert';

import 'keystone_perspective_exceptions.dart';

/// Inclusive maximum for integer fields that must stay inside the
/// 53-bit safe-integer range (`(1 << 53) - 1`) for dart2js.
const int keystonePerspectiveMaxInt = (1 << 53) - 1;

/// Returns [value] unchanged when it is a non-zero finite number, `0.0`
/// when [value] is negative zero, and throws otherwise.
double canonicalDouble(double value, String name) {
  if (value.isNaN || value.isInfinite) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be a finite number',
    );
  }
  return value == 0.0 ? 0.0 : value;
}

/// Rejects a non-finite or out-of-range [value] instead of clamping.
double requireRange(double value, String name, double min, double max) {
  final finite = canonicalDouble(value, name);
  if (finite < min || finite > max) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return finite;
}

/// Rejects a non-positive finite number.
double requirePositive(double value, String name) {
  final finite = canonicalDouble(value, name);
  if (finite <= 0.0) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be > 0, got $value',
    );
  }
  return finite;
}

/// Rejects a non-positive integer.
int requirePositiveInt(int value, String name) {
  if (value <= 0) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be > 0, got $value',
    );
  }
  return value;
}

/// Rejects a negative integer.
int requireNonNegativeInt(int value, String name) {
  if (value < 0) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be >= 0, got $value',
    );
  }
  return value;
}

/// Rejects an integer outside `[min, max]`.
int requireIntRange(int value, String name, int min, int max) {
  if (value < min || value > max) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return value;
}

/// Parses a required finite JSON number named [name].
///
/// The value must also sit inside the dart2js-safe closed interval
/// `[-keystonePerspectiveMaxInt, keystonePerspectiveMaxInt]`.
double requireFinite(Object? json, String name) {
  if (json is! num) {
    throw KeystonePerspectiveException(
      json == null
          ? KeystonePerspectiveErrorCode.missingField
          : KeystonePerspectiveErrorCode.invalidJson,
      'Field "$name" must be a finite number',
    );
  }
  return requireSafeFinite(json.toDouble(), name);
}

/// Rejects a non-finite number or one outside the dart2js-safe range.
double requireSafeFinite(double value, String name) {
  final finite = canonicalDouble(value, name);
  if (finite < -keystonePerspectiveMaxInt ||
      finite > keystonePerspectiveMaxInt) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be in [-$keystonePerspectiveMaxInt, '
      '$keystonePerspectiveMaxInt], got $value',
    );
  }
  return finite;
}

/// Parses a required integer JSON number named [name].
///
/// Whole-valued doubles (for example `1.0`) are accepted and converted
/// with [num.toInt]. Values outside the 53-bit safe-integer range are
/// rejected.
int requireInt(Object? json, String name) {
  int value;
  if (json is int) {
    value = json;
  } else if (json is num && json.isFinite && json == json.roundToDouble()) {
    value = json.toInt();
  } else {
    throw KeystonePerspectiveException(
      json == null
          ? KeystonePerspectiveErrorCode.missingField
          : KeystonePerspectiveErrorCode.invalidJson,
      'Field "$name" must be an integer',
    );
  }
  if (value < -keystonePerspectiveMaxInt || value > keystonePerspectiveMaxInt) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be in [-$keystonePerspectiveMaxInt, '
      '$keystonePerspectiveMaxInt], got $value',
    );
  }
  return value;
}

/// Parses a required JSON string named [name].
String requireString(Object? json, String name) {
  if (json is String) {
    return json;
  }
  throw KeystonePerspectiveException(
    json == null
        ? KeystonePerspectiveErrorCode.missingField
        : KeystonePerspectiveErrorCode.invalidJson,
    'Field "$name" must be a string',
  );
}

/// Parses a required non-empty trimmed JSON string named [name].
String requireNonEmptyString(Object? json, String name) {
  final value = requireString(json, name).trim();
  if (value.isEmpty) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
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
  throw KeystonePerspectiveException(
    json == null
        ? KeystonePerspectiveErrorCode.missingField
        : KeystonePerspectiveErrorCode.invalidJson,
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
  throw KeystonePerspectiveException(
    json == null
        ? KeystonePerspectiveErrorCode.missingField
        : KeystonePerspectiveErrorCode.invalidJson,
    'Field "$name" must be a JSON object',
  );
}

/// Parses a required JSON list named [name].
List<Object?> requireList(Object? json, String name) {
  if (json is List) {
    return List<Object?>.from(json);
  }
  throw KeystonePerspectiveException(
    json == null
        ? KeystonePerspectiveErrorCode.missingField
        : KeystonePerspectiveErrorCode.invalidJson,
    'Field "$name" must be a JSON list',
  );
}

/// Reads a required field [key] from [json].
Object? requireField(Map<String, dynamic> json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.missingField,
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
    throw const KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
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
