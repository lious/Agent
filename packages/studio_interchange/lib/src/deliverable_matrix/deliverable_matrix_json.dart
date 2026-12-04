/// Canonical JSON helpers for deliverable-matrix documents.
/// Web-safe: this library does not import the dart IO library.
library;

import 'deliverable_matrix_validate.dart';

/// Encode [json] with recursively lexicographic key order so
/// `toCanonicalJsonString()` is byte-identical across runtimes.
/// Integers stay unquoted decimals; doubles with an exact integer
/// value are written with a trailing `.0`.
String encodeCanonicalJson(Map<String, dynamic> json) =>
    encodeCanonicalValue(json);

String toCanonicalJsonString(Map<String, dynamic> json) =>
    encodeCanonicalJson(json);

String encodeCanonicalValue(Object? value) {
  if (value == null) {
    return 'null';
  }
  if (value is bool) {
    return value ? 'true' : 'false';
  }
  if (value is int) {
    return value.toString();
  }
  if (value is double) {
    if (!value.isFinite) {
      throw FormatException(
        'invalid deliverable matrix JSON at json.number: expected a finite number',
      );
    }
    return formatCanonicalDouble(value);
  }
  if (value is num) {
    return encodeCanonicalValue(value.toDouble());
  }
  if (value is String) {
    return encodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[for (final item in value) encodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${encodeCanonicalString(key)}:${encodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String formatCanonicalDouble(double value) {
  final normalized = canonicalizeFinite(value, 'json.number');
  if (normalized == normalized.roundToDouble()) {
    return normalized.toStringAsFixed(1);
  }
  var text = normalized.toStringAsFixed(12);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = '${text}0';
  }
  return text;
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

/// Insertion-stable, lexicographically ordered view of [source].
Map<String, Object?> orderedMap(Map<String, Object?> source) {
  final keys = source.keys.toList()..sort();
  return {for (final key in keys) key: _orderValue(source[key])};
}

Object? _orderValue(Object? value) {
  if (value is Map<String, Object?>) {
    return orderedMap(value);
  }
  if (value is Map) {
    return orderedMap({
      for (final entry in value.entries) entry.key.toString(): entry.value,
    });
  }
  if (value is List) {
    return [for (final item in value) _orderValue(item)];
  }
  if (value is double) {
    return canonicalizeFinite(value, 'json.number');
  }
  return value;
}
