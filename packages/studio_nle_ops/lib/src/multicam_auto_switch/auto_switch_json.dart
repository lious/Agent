/// Deterministic JSON encoding and argument validation for the
/// Phase 23.02 speaker-energy multicam auto-switch planner.
/// Web-safe: no dart:io.
library;

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double canonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

/// Require a finite number and return the canonicalized value.
double requireFinite(double value, String name) => canonicalDouble(value, name);

void requireInRange(double value, String name, double min, double max) {
  requireFinite(value, name);
  if (value < min || value > max) {
    throw ArgumentError.value(value, name, 'must be in $min..$max');
  }
}

void requireNonNegative(double value, String name) {
  requireFinite(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void requirePositive(double value, String name) {
  requireFinite(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

void requireNonNegativeInt(int value, String name) {
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void requirePositiveInt(int value, String name) {
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int maxSafeInt = (1 << 53) - 1;

void requireSafeInt(int value, String name) {
  if (value > maxSafeInt) {
    throw ArgumentError.value(value, name, 'must be <= 2^53 - 1');
  }
}

String requireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<T> unmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

String requireJsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? optionalJsonString(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonString(json, key);
}

double requireJsonFinite(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return canonicalDouble(value.toDouble(), key);
}

int requireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? optionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonInt(json, key);
}

bool requireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> requireJsonList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

List<String> requireJsonStringList(Map<String, Object?> json, String key) {
  final raw = requireJsonList(json, key);
  return [
    for (var i = 0; i < raw.length; i++)
      switch (raw[i]) {
        final String value => value,
        _ => throw ArgumentError.value(raw[i], '$key[$i]', 'must be a string'),
      },
  ];
}

List<int> requireJsonIntList(Map<String, Object?> json, String key) {
  final raw = requireJsonList(json, key);
  return [
    for (var i = 0; i < raw.length; i++)
      switch (raw[i]) {
        final int value => value,
        final num value when value.isFinite && value == value.roundToDouble() =>
          value.toInt(),
        _ => throw ArgumentError.value(raw[i], '$key[$i]', 'must be an integer'),
      },
  ];
}

Map<String, Object?> requireJsonMap(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, key, 'must be an object');
}

Map<String, Object?> asJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

/// Format a finite double for canonical JSON. Integers are written with a
/// trailing `.0`; scientific notation is never used; `-0.0` is folded to
/// `0.0`.
String formatCanonicalDouble(double value) {
  final normalized = canonicalDouble(value, 'number');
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

/// Convert a millisecond timestamp to a fixed 3-decimal-place second
/// string (`2.000`) for FFmpeg `trim` / `atrim`.
String formatSecondsFromMs(int timeMs) {
  requireNonNegativeInt(timeMs, 'timeMs');
  return (timeMs / 1000.0).toStringAsFixed(3);
}

String encodeCanonicalString(String value) {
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

/// Encode [value] with map insertion order as the canonical key order.
String encodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) return formatCanonicalDouble(value);
  if (value is num) return encodeCanonicalValue(value.toDouble());
  if (value is String) return encodeCanonicalString(value);
  if (value is List<Object?>) {
    return '[${[for (final item in value) encodeCanonicalValue(item)].join(',')}]';
  }
  if (value is List) {
    return encodeCanonicalValue(List<Object?>.from(value));
  }
  if (value is Map<String, Object?>) {
    final parts = <String>[];
    for (final entry in value.entries) {
      parts.add(
        '${encodeCanonicalString(entry.key)}:${encodeCanonicalValue(entry.value)}',
      );
    }
    return '{${parts.join(',')}}';
  }
  if (value is Map) {
    return encodeCanonicalValue({
      for (final entry in value.entries) entry.key.toString(): entry.value,
    });
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String encodeCanonicalJson(Map<String, Object?> json) =>
    encodeCanonicalValue(json);
