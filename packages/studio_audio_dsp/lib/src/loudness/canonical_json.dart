/// Deterministic, insertion-order JSON encoding used by Phase 12.01
/// loudness contracts. Web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import '../codes.dart';

/// Encode [json] with the map's insertion order as the canonical key
/// order. Doubles with an exact integer value are written with a
/// trailing `.0` so `1` and `1.0` never diverge.
String encodeCanonicalJson(Map<String, Object?> json) =>
    encodeCanonicalValue(json);

String encodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    if (!value.isFinite) {
      throw const StudioException(dspNonFiniteInput, 'json.number');
    }
    return formatCanonicalDouble(value);
  }
  if (value is num) {
    return encodeCanonicalValue(value.toDouble());
  }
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

String formatCanonicalDouble(double value) {
  final normalized = value.abs() < 1e-12 ? 0.0 : value;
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

String requireJsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw StudioException(dspUnsupportedLayout, 'json.$key');
  }
  return value;
}

double requireJsonFinite(Map<String, Object?> json, String key) {
  final value = json[key];
  final number = value is num ? value.toDouble() : null;
  if (number == null || !number.isFinite) {
    throw StudioException(dspNonFiniteInput, 'json.$key');
  }
  return number;
}

bool requireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw StudioException(dspUnsupportedLayout, 'json.$key');
  }
  return value;
}

int requireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw StudioException(dspUnsupportedLayout, 'json.$key');
}

Map<String, Object?> requireJsonMap(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw StudioException(dspUnsupportedLayout, 'json.$key');
}

List<Object?> requireJsonList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw StudioException(dspUnsupportedLayout, 'json.$key');
}
