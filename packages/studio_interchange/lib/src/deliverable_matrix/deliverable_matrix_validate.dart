/// Shared argument and JSON validation for the deliverable-matrix planner.
/// Web-safe: this library does not import the dart IO library.
library;

/// Fold a finite number so `-0.0` becomes `0.0`.
double canonicalizeFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  return value == 0.0 ? 0.0 : value;
}

int requireIntArg(int value, String name, {int min = 0, int? max}) {
  if (value < min || (max != null && value > max)) {
    throw ArgumentError.value(
      value,
      name,
      max == null ? 'must be >= $min' : 'must be in the range $min..=$max',
    );
  }
  return value;
}

double requirePositiveFinite(double value, String name) {
  final normalized = canonicalizeFinite(value, name);
  if (normalized <= 0.0) {
    throw ArgumentError.value(value, name, 'must be a finite number > 0');
  }
  return normalized;
}

double requireNonNegativeFinite(double value, String name) {
  final normalized = canonicalizeFinite(value, name);
  if (normalized < 0.0) {
    throw ArgumentError.value(value, name, 'must be a finite number >= 0');
  }
  return normalized;
}

double requireUnitInterval(double value, String name) {
  final normalized = canonicalizeFinite(value, name);
  if (normalized < 0.0 || normalized > 1.0) {
    throw ArgumentError.value(value, name, 'must be in the range 0.0..=1.0');
  }
  return normalized;
}

String requireNonEmptyString(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return trimmed;
}

/// Accept a non-empty file name without trimming, so leading / trailing
/// whitespace can be diagnosed by the planner.
String requireRawFileName(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

/// Trim [value] but allow the result to be empty.
String canonicalizeAllowEmptyString(String value) => value.trim();

String? canonicalizeOptionalString(String? value) {
  if (value == null) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Never throwInvalidJson(String path, {String? expected}) {
  final suffix = expected == null ? '' : ': $expected';
  throw FormatException('invalid deliverable matrix JSON at $path$suffix');
}

Map<String, Object?> asJsonMap(Object? value, String path) {
  if (value is! Map) {
    throwInvalidJson(path, expected: 'expected a JSON object');
  }
  return {for (final entry in value.entries) '${entry.key}': entry.value};
}

String requireJsonString(Object? value, String path) {
  if (value is! String) {
    throwInvalidJson(path, expected: 'expected a string');
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throwInvalidJson(path, expected: 'expected a non-empty string');
  }
  return trimmed;
}

String requireJsonStringAllowEmpty(Object? value, String path) {
  if (value is! String) {
    throwInvalidJson(path, expected: 'expected a string');
  }
  return value.trim();
}

String? requireJsonOptionalString(Object? value, String path) {
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throwInvalidJson(path, expected: 'expected a string or null');
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

bool requireJsonBool(Object? value, String path) {
  if (value is! bool) {
    throwInvalidJson(path, expected: 'expected a boolean');
  }
  return value;
}

int requireJsonInt(Object? value, String path, {int? min, int? max}) {
  int parsed;
  if (value is int) {
    parsed = value;
  } else if (value is num && value.isFinite && value == value.roundToDouble()) {
    parsed = value.toInt();
  } else {
    throwInvalidJson(path, expected: 'expected an integer');
  }
  if (min != null && parsed < min) {
    throwInvalidJson(path, expected: 'expected an integer >= $min');
  }
  if (max != null && parsed > max) {
    throwInvalidJson(path, expected: 'expected an integer <= $max');
  }
  return parsed;
}

double requireJsonFinite(Object? value, String path) {
  if (value is! num || !value.isFinite) {
    throwInvalidJson(path, expected: 'expected a finite number');
  }
  final parsed = value.toDouble();
  return parsed == 0.0 ? 0.0 : parsed;
}

double requireJsonPositiveFinite(Object? value, String path) {
  final parsed = requireJsonFinite(value, path);
  if (parsed <= 0.0) {
    throwInvalidJson(path, expected: 'expected a finite number > 0');
  }
  return parsed;
}

double requireJsonNonNegativeFinite(Object? value, String path) {
  final parsed = requireJsonFinite(value, path);
  if (parsed < 0.0) {
    throwInvalidJson(path, expected: 'expected a finite number >= 0');
  }
  return parsed;
}

double requireJsonUnitInterval(Object? value, String path) {
  final parsed = requireJsonFinite(value, path);
  if (parsed < 0.0 || parsed > 1.0) {
    throwInvalidJson(
      path,
      expected: 'expected a number in the range 0.0..=1.0',
    );
  }
  return parsed;
}

List<Object?> requireJsonList(Object? value, String path) {
  if (value is! List) {
    throwInvalidJson(path, expected: 'expected a JSON array');
  }
  return List<Object?>.from(value);
}

List<Object?>? requireJsonOptionalList(Object? value, String path) {
  if (value == null) {
    return null;
  }
  return requireJsonList(value, path);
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

bool optionalListEquals<T>(List<T>? a, List<T>? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return listEquals(a, b);
}
