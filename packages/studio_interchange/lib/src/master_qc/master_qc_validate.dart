/// Shared argument and JSON validation for the Master QC engine.
/// Web-safe: this library does not import the dart IO library.
library;

/// Fold a finite number so `-0.0` becomes `0.0`.
double canonicalizeFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  return value == 0.0 ? 0.0 : value;
}

double requireFiniteArg(double value, String name) =>
    canonicalizeFinite(value, name);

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

String requireNonEmptyString(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return trimmed;
}

Never throwInvalidJson(String path, {String? expected}) {
  final suffix = expected == null ? '' : ': $expected';
  throw FormatException('invalid Master QC JSON at $path$suffix');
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

T requireJsonEnum<T extends Enum>(Object? value, String path, List<T> values) {
  if (value is! String) {
    throwInvalidJson(path, expected: 'expected an enum name');
  }
  for (final item in values) {
    if (item.name == value) {
      return item;
    }
  }
  throwInvalidJson(path, expected: 'unknown enum value "$value"');
}

List<Object?> requireJsonList(Object? value, String path) {
  if (value is! List) {
    throwInvalidJson(path, expected: 'expected a JSON array');
  }
  return List<Object?>.from(value);
}

/// Inclusive `startMs`/`endMs` range that allows a negative start so
/// out-of-range subtitle cues can still be represented as issues.
void requireTimeRange(int startMs, int endMs, String name) {
  if (endMs < startMs) {
    throw ArgumentError.value(
      endMs,
      name,
      'endMs must be >= startMs ($startMs)',
    );
  }
}

/// Format [timestampMs] as deterministic non-drop SMPTE `HH:MM:SS:FF`
/// (or `-HH:MM:SS:FF` when negative) using [fps] as the frame rate.
String formatMasterQcTimecode(int timestampMs, double fps) {
  final displayFps = fps.round().clamp(1, 240);
  final sign = timestampMs < 0 ? '-' : '';
  final absMs = timestampMs < 0 ? -timestampMs : timestampMs;
  final totalFrames = (absMs * fps / 1000.0).floor();
  final ff = totalFrames % displayFps;
  var seconds = totalFrames ~/ displayFps;
  final ss = seconds % 60;
  seconds ~/= 60;
  final mm = seconds % 60;
  final hh = seconds ~/ 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return '$sign${two(hh)}:${two(mm)}:${two(ss)}:${two(ff)}';
}

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
