/// Shared JSON field readers for the scheduler codecs.
/// Web-safe: this library does not import the dart IO library.
library;

import 'scheduler_exceptions.dart';

Map<String, Object?> asJsonObject(Object? json, String label) {
  if (json is Map<String, Object?>) {
    return json;
  }
  if (json is Map) {
    return json.map((key, value) => MapEntry('$key', value));
  }
  throw BackgroundSchedulerException(
    BackgroundSchedulerErrorCode.invalidJson,
    '$label must be a JSON object',
  );
}

String requireString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is String) {
    return value;
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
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
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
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
  throw BackgroundSchedulerException(
    BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be an integer or null',
  );
}

double requireDouble(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is num) {
    return value.toDouble();
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a number',
  );
}

bool requireBool(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is bool) {
    return value;
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a boolean',
  );
}

DateTime requireDateTime(Map<String, Object?> map, String key) {
  final raw = requireString(map, key);
  try {
    return DateTime.parse(raw).toUtc();
  } on FormatException {
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Field "$key" must be an ISO-8601 timestamp',
    );
  }
}

List<Object?> requireList(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is List) {
    return List<Object?>.from(value);
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a list',
  );
}

Map<String, String> requireStringMap(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) {
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.missingField,
      'Field "$key" must be an object',
    );
  }
  if (value is! Map) {
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Field "$key" must be an object',
    );
  }
  final result = <String, String>{};
  value.forEach((rawKey, rawValue) {
    if (rawValue is! String) {
      throw BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'Field "$key.$rawKey" must be a string',
      );
    }
    result['$rawKey'] = rawValue;
  });
  return result;
}

String? optionalString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw BackgroundSchedulerException(
    BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a string or null',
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

Map<String, String> unmodifiableSortedStringMap(Map<String, String> source) {
  final keys = source.keys.toList()..sort();
  return Map<String, String>.unmodifiable({
    for (final key in keys) key: source[key]!,
  });
}

List<String> unmodifiableStrings(Iterable<String> source) {
  return List<String>.unmodifiable(List<String>.from(source));
}

double clampProgress(double progress) {
  if (progress.isNaN || progress.isInfinite) {
    throw const BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'progress must be a finite number',
    );
  }
  if (progress < 0.0) {
    return 0.0;
  }
  if (progress > 1.0) {
    return 1.0;
  }
  return progress;
}
