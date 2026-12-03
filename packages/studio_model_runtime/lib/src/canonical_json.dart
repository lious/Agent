/// Deterministic JSON encoding with stable key order.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

/// Encode [value] as pretty JSON (2-space indent) with every object
/// key emitted in lexicographic order so the same structure always
/// yields identical bytes.
String canonicalJson(Object? value) {
  return const JsonEncoder.withIndent('  ').convert(_normalize(value));
}

/// Recursively sort map keys and leave lists in their given order.
Object? canonicalValue(Object? value) => _normalize(value);

Object? _normalize(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return {for (final key in keys) key: _normalize(value[key])};
  }
  if (value is List) {
    return [for (final item in value) _normalize(item)];
  }
  return value;
}
