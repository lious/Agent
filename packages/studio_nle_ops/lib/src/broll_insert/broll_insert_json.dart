/// Deterministic JSON encoding and argument validation for the
/// Phase 21.02 dialogue-driven B-roll insert planner. Web-safe: no dart:io.
library;

/// Fold `-0.0` to `0.0` and reject non-finite numbers.
double canonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  // Quantize to 8 decimal places so in-memory values match the
  // canonical JSON encoder and survive a fromJson round-trip
  // without leftover binary residue such as 0.6800000000000002.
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

/// Lower-case, trim, drop empties, and de-duplicate while preserving
/// first-seen order.
List<String> normalizeTagList(Iterable<String> raw) {
  final seen = <String>{};
  final out = <String>[];
  for (final item in raw) {
    final tag = item.trim().toLowerCase();
    if (tag.isEmpty) continue;
    if (seen.add(tag)) {
      out.add(tag);
    }
  }
  return unmodifiableList(out);
}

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

/// Format an integer millisecond timestamp as a fixed 3-decimal-place
/// second string for FFmpeg `trim` / `overlay` arguments (`2500` → `2.500`).
String formatTrimSeconds(int timeMs) {
  requireNonNegativeInt(timeMs, 'timeMs');
  final seconds = timeMs ~/ 1000;
  final millis = timeMs % 1000;
  return '$seconds.${millis.toString().padLeft(3, '0')}';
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

/// Recursively sort map keys lexicographically, fold `-0.0`, and reject
/// non-finite numbers.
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
    throw ArgumentError.value(value, 'json number', 'must be a finite number');
  }
  return value;
}

/// Encode [value] with lexicographically sorted object keys.
String encodeCanonicalValue(Object? value) {
  final canonical = canonicalizeJson(value);
  return _encodeAlreadyCanonical(canonical);
}

String _encodeAlreadyCanonical(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) return formatCanonicalDouble(value);
  if (value is num) return _encodeAlreadyCanonical(value.toDouble());
  if (value is String) return encodeCanonicalString(value);
  if (value is List) {
    return '[${[for (final item in value) _encodeAlreadyCanonical(item)].join(',')}]';
  }
  if (value is Map) {
    final parts = <String>[];
    for (final entry in value.entries) {
      parts.add(
        '${encodeCanonicalString(entry.key.toString())}:${_encodeAlreadyCanonical(entry.value)}',
      );
    }
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String encodeCanonicalJson(Map<String, Object?> json) =>
    encodeCanonicalValue(json);
