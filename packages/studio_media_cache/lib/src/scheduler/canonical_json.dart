/// Deterministic JSON encoding with stable key order.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

/// Encode [value] as pretty JSON (2-space indent) with every object
/// key emitted in lexicographic order so the same structure always
/// yields identical bytes.
String canonicalJson(Object? value) {
  return const JsonEncoder.withIndent('  ').convert(canonicalValue(value));
}

/// Recursively sort map keys and leave lists in their given order.
Object? canonicalValue(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return {for (final key in keys) key: canonicalValue(value[key])};
  }
  if (value is List) {
    return [for (final item in value) canonicalValue(item)];
  }
  return value;
}

/// Decode a JSON [source] string into a JSON value.
///
/// Throws [FormatException] when the text is not valid JSON.
Object? decodeJsonValue(String source) {
  try {
    return jsonDecode(source);
  } on FormatException {
    rethrow;
  } catch (error) {
    throw FormatException('Invalid JSON: $error');
  }
}
