/// Canonical JSON and argument-validation helpers for the
/// Increment 30.02 delivery photosensitivity planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
/// Also used as the finite `threshold` ceiling so this module never
/// writes an FLT_MAX int64 literal.
const int deliveryPhotosensitivityMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryPhotosensitivityMaxDimension = 65535;

/// Inclusive `frames` range verified against FFmpeg 7.1.5.
const int deliveryPhotosensitivityMinFrames = 2;
const int deliveryPhotosensitivityMaxFrames = 240;
const int deliveryPhotosensitivityDefaultFrames = 30;

/// Inclusive `threshold` range. Lower is stricter. The FFmpeg
/// filter allows up to FLT_MAX; this planner clamps to the dart2js
/// safe finite value [deliveryPhotosensitivityMaxSafeInt].
const double deliveryPhotosensitivityMinThreshold = 0.1;
const int deliveryPhotosensitivityMaxThreshold =
    deliveryPhotosensitivityMaxSafeInt;
const double deliveryPhotosensitivityDefaultThreshold = 1.0;

/// Inclusive `skip` range verified against FFmpeg 7.1.5.
const int deliveryPhotosensitivityMinSkip = 1;
const int deliveryPhotosensitivityMaxSkip = 1024;
const int deliveryPhotosensitivityDefaultSkip = 1;

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryPhotosensitivityCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryPhotosensitivityRequireFinite(double value, String name) =>
    deliveryPhotosensitivityCanonicalDouble(value, name);

void deliveryPhotosensitivityRequireNonNegative(double value, String name) {
  deliveryPhotosensitivityRequireFinite(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryPhotosensitivityRequireSafeInt(int value, String name) {
  if (value > deliveryPhotosensitivityMaxSafeInt ||
      value < -deliveryPhotosensitivityMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryPhotosensitivityMaxSafeInt..'
      '$deliveryPhotosensitivityMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryPhotosensitivityRequireSafeNonNegativeInt(int value, String name) {
  deliveryPhotosensitivityRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryPhotosensitivityRequireSafePositiveInt(int value, String name) {
  deliveryPhotosensitivityRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryPhotosensitivityRequireDimension(int value, String name) {
  deliveryPhotosensitivityRequireSafePositiveInt(value, name);
  if (value > deliveryPhotosensitivityMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryPhotosensitivityMaxDimension',
    );
  }
  return value;
}

String deliveryPhotosensitivityRequireNonEmptyString(
  String value,
  String name,
) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool deliveryPhotosensitivityListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryPhotosensitivityMapEquals(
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

List<T> deliveryPhotosensitivityUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryPhotosensitivityUnmodifiableMap(
  Map<String, Object?> source,
) => Map<String, Object?>.unmodifiable(<String, Object?>{
  for (final entry in source.entries) entry.key: entry.value,
});

String deliveryPhotosensitivityRequireJsonString(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryPhotosensitivityOptionalJsonString(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryPhotosensitivityRequireJsonString(json, key);
}

double deliveryPhotosensitivityRequireJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryPhotosensitivityCanonicalDouble(value.toDouble(), key);
}

double? deliveryPhotosensitivityOptionalJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryPhotosensitivityRequireJsonFinite(json, key);
}

int deliveryPhotosensitivityRequireJsonInt(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryPhotosensitivityOptionalJsonInt(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryPhotosensitivityRequireJsonInt(json, key);
}

bool deliveryPhotosensitivityRequireJsonBool(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryPhotosensitivityRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryPhotosensitivityRequireJsonMap(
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

Map<String, Object?> deliveryPhotosensitivityAsJsonMap(
  Object? value,
  String name,
) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryPhotosensitivityFormatCanonicalDouble(double value) {
  final normalized = deliveryPhotosensitivityCanonicalDouble(value, 'number');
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

String deliveryPhotosensitivityEncodeCanonicalString(String value) {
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

String deliveryPhotosensitivityEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    return deliveryPhotosensitivityFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryPhotosensitivityFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryPhotosensitivityEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[for (final item in value) deliveryPhotosensitivityEncodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryPhotosensitivityEncodeCanonicalString(key)}:'
            '${deliveryPhotosensitivityEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryPhotosensitivityEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryPhotosensitivityEncodeCanonicalValue(json);

int deliveryPhotosensitivityClampInt(int value, int min, int max) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

/// Clamp a `threshold` into the plan-verified range. Values above
/// [deliveryPhotosensitivityMaxThreshold] are folded to that
/// dart2js-safe finite ceiling (never an FLT_MAX literal).
double deliveryPhotosensitivityClampThreshold(double value) {
  final canonical = deliveryPhotosensitivityCanonicalDouble(value, 'threshold');
  if (canonical < deliveryPhotosensitivityMinThreshold) {
    return deliveryPhotosensitivityMinThreshold;
  }
  final max = deliveryPhotosensitivityMaxThreshold.toDouble();
  if (canonical > max) return max;
  return canonical;
}

/// Locked `photosensitivity=` option string in long-name key order
/// `frames`, `threshold`, `skip`.
String deliveryPhotosensitivityFilterToken({
  required int frames,
  required double threshold,
  required int skip,
}) {
  final thresholdText = deliveryPhotosensitivityFormatCanonicalDouble(
    threshold,
  );
  return 'photosensitivity=frames=$frames:threshold=$thresholdText:skip=$skip';
}
