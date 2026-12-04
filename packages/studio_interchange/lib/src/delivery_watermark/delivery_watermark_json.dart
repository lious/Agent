/// Canonical JSON and argument-validation helpers for the
/// Increment 27.02 persistent delivery-watermark planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryWatermarkMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryWatermarkMaxDimension = 65535;

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryWatermarkCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryWatermarkRequireFinite(double value, String name) =>
    deliveryWatermarkCanonicalDouble(value, name);

void deliveryWatermarkRequireNonNegative(double value, String name) {
  deliveryWatermarkRequireFinite(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryWatermarkRequireUnitInterval(double value, String name) {
  deliveryWatermarkRequireFinite(value, name);
  if (value < 0.0 || value > 1.0) {
    throw ArgumentError.value(value, name, 'must be in 0.0..1.0');
  }
}

void deliveryWatermarkRequireSafeInt(int value, String name) {
  if (value > deliveryWatermarkMaxSafeInt ||
      value < -deliveryWatermarkMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryWatermarkMaxSafeInt..$deliveryWatermarkMaxSafeInt '
          '(2^53 - 1)',
    );
  }
}

void deliveryWatermarkRequireSafeNonNegativeInt(int value, String name) {
  deliveryWatermarkRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryWatermarkRequireSafePositiveInt(int value, String name) {
  deliveryWatermarkRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryWatermarkRequireDimension(int value, String name) {
  deliveryWatermarkRequireSafePositiveInt(value, name);
  if (value > deliveryWatermarkMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryWatermarkMaxDimension',
    );
  }
  return value;
}

String deliveryWatermarkRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool deliveryWatermarkListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryWatermarkMapEquals(
  Map<String, Object?> a,
  Map<String, Object?> b,
) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> deliveryWatermarkUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryWatermarkUnmodifiableMap(
  Map<String, Object?> source,
) =>
    Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final entry in source.entries) entry.key: entry.value,
    });

String deliveryWatermarkRequireJsonString(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryWatermarkOptionalJsonString(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryWatermarkRequireJsonString(json, key);
}

double deliveryWatermarkRequireJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryWatermarkCanonicalDouble(value.toDouble(), key);
}

double? deliveryWatermarkOptionalJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryWatermarkRequireJsonFinite(json, key);
}

int deliveryWatermarkRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryWatermarkOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryWatermarkRequireJsonInt(json, key);
}

bool deliveryWatermarkRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

bool? deliveryWatermarkOptionalJsonBool(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryWatermarkRequireJsonBool(json, key);
}

List<Object?> deliveryWatermarkRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryWatermarkRequireJsonMap(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, key, 'must be an object');
}

Map<String, Object?> deliveryWatermarkAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryWatermarkFormatCanonicalDouble(double value) {
  final normalized = deliveryWatermarkCanonicalDouble(value, 'number');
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

String deliveryWatermarkEncodeCanonicalString(String value) {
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

String deliveryWatermarkEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) return deliveryWatermarkFormatCanonicalDouble(value);
  if (value is num) {
    return deliveryWatermarkFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) return deliveryWatermarkEncodeCanonicalString(value);
  if (value is List) {
    return '[${[
      for (final item in value) deliveryWatermarkEncodeCanonicalValue(item),
    ].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryWatermarkEncodeCanonicalString(key)}:'
            '${deliveryWatermarkEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError(
    'unsupported canonical JSON type: ${value.runtimeType}',
  );
}

String deliveryWatermarkEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryWatermarkEncodeCanonicalValue(json);

/// Escape a value for inclusion inside an FFmpeg `drawtext` filter
/// option (single-quoted). Does not invent detector boxes.
String deliveryWatermarkEscapeDrawtext(String value) {
  final buffer = StringBuffer();
  for (final code in value.codeUnits) {
    switch (code) {
      case 0x5C: // \
        buffer.write('\\\\');
      case 0x27: // '
        buffer.write("\\'");
      case 0x3A: // :
        buffer.write('\\:');
      case 0x25: // %
        buffer.write('\\%');
      case 0x2C: // ,
        buffer.write('\\,');
      case 0x3B: // ;
        buffer.write('\\;');
      case 0x5B: // [
        buffer.write('\\[');
      case 0x5D: // ]
        buffer.write('\\]');
      default:
        buffer.writeCharCode(code);
    }
  }
  return buffer.toString();
}
