/// Shared JSON field readers for the playback codecs.
/// Web-safe: this library does not import the dart IO library.
library;

import 'playback_exceptions.dart';

Map<String, Object?> asJsonObject(Object? json, String label) {
  if (json is Map<String, Object?>) {
    return json;
  }
  if (json is Map) {
    return json.map((key, value) => MapEntry('$key', value));
  }
  throw PlaybackBudgetException(
    PlaybackBudgetErrorCode.invalidJson,
    '$label must be a JSON object',
  );
}

String requireString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is String) {
    return value;
  }
  throw PlaybackBudgetException(
    value == null
        ? PlaybackBudgetErrorCode.missingField
        : PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be a string',
  );
}

int requireInt(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is int) {
    return value;
  }
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw PlaybackBudgetException(
    value == null
        ? PlaybackBudgetErrorCode.missingField
        : PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be an integer',
  );
}

int? optionalInt(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw PlaybackBudgetException(
    PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be an integer or null',
  );
}

double requireDouble(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is num) {
    return value.toDouble();
  }
  throw PlaybackBudgetException(
    value == null
        ? PlaybackBudgetErrorCode.missingField
        : PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be a number',
  );
}

double? optionalDouble(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  throw PlaybackBudgetException(
    PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be a number or null',
  );
}

bool requireBool(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is bool) {
    return value;
  }
  throw PlaybackBudgetException(
    value == null
        ? PlaybackBudgetErrorCode.missingField
        : PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be a boolean',
  );
}

bool? optionalBool(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw PlaybackBudgetException(
    PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be a boolean or null',
  );
}

Object? requirePresent(Map<String, Object?> map, String key) {
  if (!map.containsKey(key) || map[key] == null) {
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.missingField,
      'Field "$key" is required',
    );
  }
  return map[key];
}

List<Object?> requireList(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is List) {
    return List<Object?>.from(value);
  }
  throw PlaybackBudgetException(
    value == null
        ? PlaybackBudgetErrorCode.missingField
        : PlaybackBudgetErrorCode.invalidField,
    'Field "$key" must be a list',
  );
}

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

List<T> unmodifiableList<T>(Iterable<T> source) {
  return List<T>.unmodifiable(List<T>.from(source));
}

void requireFinite(double value, String label) {
  if (value.isNaN || value.isInfinite) {
    throw PlaybackBudgetException(
      PlaybackBudgetErrorCode.invalidField,
      '$label must be a finite number',
    );
  }
}
