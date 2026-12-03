/// Deep-copy and structural comparison helpers for JSON-compatible values.
/// Web-safe: this library does not import the dart IO library.
library;

/// Recursively copy a JSON-compatible value into unmodifiable maps/lists.
Object? deepFreeze(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return Map<String, Object?>.unmodifiable({
      for (final key in keys) key: deepFreeze(value[key]),
    });
  }
  if (value is List) {
    return List<Object?>.unmodifiable([
      for (final item in value) deepFreeze(item),
    ]);
  }
  return value;
}

/// Recursively copy a JSON-compatible map into an unmodifiable map.
Map<String, Object?> freezeMap(Map<dynamic, dynamic> value) {
  return deepFreeze(value)! as Map<String, Object?>;
}

/// Normalize decoded JSON into typed `Map<String, Object?>` / lists.
Map<String, Object?> asJsonMap(Object? value, {String context = 'document'}) {
  if (value is! Map) {
    throw FormatException('$context must be a JSON object.');
  }
  return {
    for (final entry in value.entries) '${entry.key}': asJsonValue(entry.value),
  };
}

Object? asJsonValue(Object? value) {
  if (value is Map) {
    return asJsonMap(value);
  }
  if (value is List) {
    return [for (final item in value) asJsonValue(item)];
  }
  return value;
}

bool deepEquals(Object? a, Object? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) {
      return false;
    }
    for (final entry in a.entries) {
      final key = entry.key;
      if (!b.containsKey(key) || !deepEquals(entry.value, b[key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!deepEquals(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }
  return a == b;
}

/// Canonical ISO-8601 UTC timestamp, or null when [raw] is null/blank.
String? canonicalizeTimestamp(String? raw, {String context = 'timestamp'}) {
  if (raw == null) {
    return null;
  }
  final text = raw.trim();
  if (text.isEmpty) {
    return null;
  }
  final parsed = DateTime.tryParse(text);
  if (parsed == null) {
    throw FormatException('invalid ISO-8601 $context: $raw');
  }
  return parsed.toUtc().toIso8601String();
}

String requireNonEmpty(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError('$name must not be empty');
  }
  return trimmed;
}
