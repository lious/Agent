/// Canonical JSON helpers for the motion finisher-bake planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:convert';

import 'finisher_bake_exceptions.dart';

/// Inclusive maximum for integer fields that must stay inside the
/// 53-bit safe-integer range (`(1 << 53) - 1`) for dart2js.
const int motionFinisherBakeMaxInt = (1 << 53) - 1;

/// Returns [value] unchanged when it is a non-zero finite number, `0.0`
/// when [value] is negative zero, and throws [ArgumentError] otherwise.
double canonicalDouble(double value, String name) {
  if (value.isNaN || value.isInfinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  return value == 0.0 ? 0.0 : value;
}

/// Rejects a non-finite or out-of-range [value] instead of clamping.
double requireRange(double value, String name, double min, double max) {
  final finite = canonicalDouble(value, name);
  if (finite < min || finite > max) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return finite;
}

/// Rejects an integer outside `[min, max]`.
int requireIntRange(int value, String name, int min, int max) {
  if (value < min || value > max) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name must be in [$min, $max], got $value',
    );
  }
  return value;
}

/// Parses a required finite JSON number named [name].
double requireFinite(Object? json, String name) {
  if (json is! num) {
    throw MotionFinisherBakeException(
      json == null
          ? MotionFinisherBakeErrorCode.missingField
          : MotionFinisherBakeErrorCode.invalidJson,
      'Field "$name" must be a finite number',
    );
  }
  return requireSafeFinite(json.toDouble(), name);
}

/// Rejects a non-finite number or one outside the dart2js-safe range.
double requireSafeFinite(double value, String name) {
  final finite = canonicalDouble(value, name);
  if (finite < -motionFinisherBakeMaxInt || finite > motionFinisherBakeMaxInt) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name must be in [-$motionFinisherBakeMaxInt, $motionFinisherBakeMaxInt], got $value',
    );
  }
  return finite;
}

/// Parses a required integer JSON number named [name].
int requireInt(Object? json, String name) {
  int value;
  if (json is int) {
    value = json;
  } else if (json is num && json.isFinite && json == json.roundToDouble()) {
    value = json.toInt();
  } else {
    throw MotionFinisherBakeException(
      json == null
          ? MotionFinisherBakeErrorCode.missingField
          : MotionFinisherBakeErrorCode.invalidJson,
      'Field "$name" must be an integer',
    );
  }
  if (value < -motionFinisherBakeMaxInt || value > motionFinisherBakeMaxInt) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name must be in [-$motionFinisherBakeMaxInt, $motionFinisherBakeMaxInt], got $value',
    );
  }
  return value;
}

/// Parses a required boolean JSON value named [name].
bool requireBool(Object? json, String name) {
  if (json is! bool) {
    throw MotionFinisherBakeException(
      json == null
          ? MotionFinisherBakeErrorCode.missingField
          : MotionFinisherBakeErrorCode.invalidJson,
      'Field "$name" must be a boolean',
    );
  }
  return json;
}

/// Parses a required string JSON value named [name] (empty allowed).
String requireString(Object? json, String name) {
  if (json is! String) {
    throw MotionFinisherBakeException(
      json == null
          ? MotionFinisherBakeErrorCode.missingField
          : MotionFinisherBakeErrorCode.invalidJson,
      'Field "$name" must be a string',
    );
  }
  return json;
}

/// Parses a required non-empty trimmed string JSON value named [name].
String requireNonEmptyString(Object? json, String name) {
  final value = requireString(json, name).trim();
  if (value.isEmpty) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  return value;
}

/// Returns the named field or throws [MotionFinisherBakeErrorCode.missingField].
Object? requireField(Map<String, dynamic> object, String key) {
  if (!object.containsKey(key) || object[key] == null) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.missingField,
      'Missing required field "$key"',
    );
  }
  return object[key];
}

/// Parses a required JSON object named [name].
Map<String, dynamic> requireObject(Object? json, String name) {
  if (json is Map<String, dynamic>) {
    return json;
  }
  if (json is Map) {
    return Map<String, dynamic>.from(json);
  }
  throw MotionFinisherBakeException(
    json == null
        ? MotionFinisherBakeErrorCode.missingField
        : MotionFinisherBakeErrorCode.invalidJson,
    '"$name" must be a JSON object',
  );
}

/// Parses a required JSON list named [name].
List<dynamic> requireList(Object? json, String name) {
  if (json is! List) {
    throw MotionFinisherBakeException(
      json == null
          ? MotionFinisherBakeErrorCode.missingField
          : MotionFinisherBakeErrorCode.invalidJson,
      '"$name" must be a JSON list',
    );
  }
  return json;
}

/// Pretty-prints [value] with sorted map keys for deterministic JSON.
String canonicalJson(Object? value) {
  const encoder = JsonEncoder.withIndent('  ');
  return encoder.convert(_sortJson(value));
}

dynamic _sortJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => key.toString()).toList()..sort();
    return {
      for (final key in keys) key: _sortJson(value[key]),
    };
  }
  if (value is List) {
    return [for (final item in value) _sortJson(item)];
  }
  return value;
}
