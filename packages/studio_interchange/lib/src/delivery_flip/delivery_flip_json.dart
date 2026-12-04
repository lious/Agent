/// Canonical JSON and argument-validation helpers for the
/// Increment 29.02 delivery mirror-flip planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryFlipMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryFlipMaxDimension = 65535;

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryFlipCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryFlipRequireFinite(double value, String name) =>
    deliveryFlipCanonicalDouble(value, name);

void deliveryFlipRequireNonNegative(double value, String name) {
  deliveryFlipRequireFinite(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryFlipRequireSafeInt(int value, String name) {
  if (value > deliveryFlipMaxSafeInt || value < -deliveryFlipMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryFlipMaxSafeInt..$deliveryFlipMaxSafeInt '
      '(2^53 - 1)',
    );
  }
}

void deliveryFlipRequireSafeNonNegativeInt(int value, String name) {
  deliveryFlipRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryFlipRequireSafePositiveInt(int value, String name) {
  deliveryFlipRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryFlipRequireDimension(int value, String name) {
  deliveryFlipRequireSafePositiveInt(value, name);
  if (value > deliveryFlipMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryFlipMaxDimension',
    );
  }
  return value;
}

String deliveryFlipRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool deliveryFlipListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryFlipMapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> deliveryFlipUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryFlipUnmodifiableMap(Map<String, Object?> source) =>
    Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final entry in source.entries) entry.key: entry.value,
    });

String deliveryFlipRequireJsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryFlipOptionalJsonString(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFlipRequireJsonString(json, key);
}

double deliveryFlipRequireJsonFinite(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryFlipCanonicalDouble(value.toDouble(), key);
}

double? deliveryFlipOptionalJsonFinite(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFlipRequireJsonFinite(json, key);
}

int deliveryFlipRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryFlipOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFlipRequireJsonInt(json, key);
}

bool deliveryFlipRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryFlipRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryFlipRequireJsonMap(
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

Map<String, Object?> deliveryFlipAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryFlipFormatCanonicalDouble(double value) {
  final normalized = deliveryFlipCanonicalDouble(value, 'number');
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

String deliveryFlipEncodeCanonicalString(String value) {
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

String deliveryFlipEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) return deliveryFlipFormatCanonicalDouble(value);
  if (value is num) {
    return deliveryFlipFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) return deliveryFlipEncodeCanonicalString(value);
  if (value is List) {
    return '[${[for (final item in value) deliveryFlipEncodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryFlipEncodeCanonicalString(key)}:'
            '${deliveryFlipEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryFlipEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryFlipEncodeCanonicalValue(json);
