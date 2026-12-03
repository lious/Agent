/// Deterministic JSON encoding with stable key order.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

/// Encode [value] as pretty JSON (2-space indent) with object keys sorted
/// unless [value] (or a nested map) is a [Map] that already has a defined
/// insertion order and [sortKeys] is false for that map.
///
/// When [sortKeys] is true (the default), every map is emitted with
/// lexicographically sorted keys so the same structure always yields
/// identical bytes.
String canonicalJson(Object? value, {bool sortKeys = true}) {
  return const JsonEncoder.withIndent('  ').convert(
    sortKeys ? _normalize(value) : value,
  );
}

Object? _normalize(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return {
      for (final key in keys) key: _normalize(value[key]),
    };
  }
  if (value is List) {
    return [for (final item in value) _normalize(item)];
  }
  return value;
}
