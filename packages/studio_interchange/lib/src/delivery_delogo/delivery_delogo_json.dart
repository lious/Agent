/// Canonical JSON and argument-validation helpers for the
/// Increment 31.02 delivery delogo planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryDelogoMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryDelogoMaxDimension = 65535;

/// Documented fixture rectangle used when an apply preset supplies
/// defaults and the caller omits all four of `x` / `y` / `w` / `h`.
///
/// Matches Phase 31 plan §2 and the Increment 31.02 E2E board: a
/// 320×180 uniform field with an opaque 40×24 logo at (20, 20).
/// The fixture is legal on any frame at least 60×44; a smaller
/// caller frame still requires an explicit in-frame rectangle.
const int deliveryDelogoFixtureX = 20;
const int deliveryDelogoFixtureY = 20;
const int deliveryDelogoFixtureW = 40;
const int deliveryDelogoFixtureH = 24;

/// Padding applied on all four sides by the padded presets, in
/// pixels, before the expanded rectangle is clamped to the frame.
const int deliveryDelogoPadPx2 = 2;
const int deliveryDelogoPadPx4 = 4;

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryDelogoCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryDelogoRequireFinite(double value, String name) =>
    deliveryDelogoCanonicalDouble(value, name);

void deliveryDelogoRequireSafeInt(int value, String name) {
  if (value > deliveryDelogoMaxSafeInt || value < -deliveryDelogoMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryDelogoMaxSafeInt..'
      '$deliveryDelogoMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryDelogoRequireSafeNonNegativeInt(int value, String name) {
  deliveryDelogoRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryDelogoRequireSafePositiveInt(int value, String name) {
  deliveryDelogoRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryDelogoRequireDimension(int value, String name) {
  deliveryDelogoRequireSafePositiveInt(value, name);
  if (value > deliveryDelogoMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryDelogoMaxDimension',
    );
  }
  return value;
}

String deliveryDelogoRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool deliveryDelogoListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryDelogoMapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> deliveryDelogoUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryDelogoUnmodifiableMap(
  Map<String, Object?> source,
) => Map<String, Object?>.unmodifiable(<String, Object?>{
  for (final entry in source.entries) entry.key: entry.value,
});

String deliveryDelogoRequireJsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryDelogoOptionalJsonString(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryDelogoRequireJsonString(json, key);
}

double deliveryDelogoRequireJsonFinite(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryDelogoCanonicalDouble(value.toDouble(), key);
}

double? deliveryDelogoOptionalJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryDelogoRequireJsonFinite(json, key);
}

int deliveryDelogoRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryDelogoOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryDelogoRequireJsonInt(json, key);
}

bool deliveryDelogoRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryDelogoRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryDelogoRequireJsonMap(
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

Map<String, Object?> deliveryDelogoAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryDelogoFormatCanonicalDouble(double value) {
  final normalized = deliveryDelogoCanonicalDouble(value, 'number');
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

String deliveryDelogoEncodeCanonicalString(String value) {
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

String deliveryDelogoEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    return deliveryDelogoFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryDelogoFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryDelogoEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[for (final item in value) deliveryDelogoEncodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryDelogoEncodeCanonicalString(key)}:'
            '${deliveryDelogoEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryDelogoEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryDelogoEncodeCanonicalValue(json);

/// Locked `delogo=` option string in long-name key order `x:y:w:h`.
/// Never includes `show` or `enable`.
String deliveryDelogoFilterToken({
  required int x,
  required int y,
  required int w,
  required int h,
}) {
  return 'delogo=x=$x:y=$y:w=$w:h=$h';
}

/// Expand a legal source rectangle by [padPx] on all four sides,
/// then clamp the result to the frame `[0, frameWidth) ×
/// [0, frameHeight)`. Overflow of the *expanded* rectangle is
/// clamped, not rejected. A non-positive result (empty after
/// clamp) is still returned so the planner can emit
/// insufficientDelogoSpec; callers must check width and height.
({int x, int y, int w, int h, bool clamped}) deliveryDelogoExpandAndClamp({
  required int x,
  required int y,
  required int w,
  required int h,
  required int padPx,
  required int frameWidth,
  required int frameHeight,
}) {
  deliveryDelogoRequireSafeNonNegativeInt(padPx, 'padPx');
  if (padPx == 0) {
    return (x: x, y: y, w: w, h: h, clamped: false);
  }
  final left = x - padPx;
  final top = y - padPx;
  final right = x + w + padPx;
  final bottom = y + h + padPx;
  final clampedX = left < 0 ? 0 : left;
  final clampedY = top < 0 ? 0 : top;
  final clampedRight = right > frameWidth ? frameWidth : right;
  final clampedBottom = bottom > frameHeight ? frameHeight : bottom;
  final clampedW = clampedRight - clampedX;
  final clampedH = clampedBottom - clampedY;
  final clamped =
      clampedX != left ||
      clampedY != top ||
      clampedRight != right ||
      clampedBottom != bottom;
  return (x: clampedX, y: clampedY, w: clampedW, h: clampedH, clamped: clamped);
}

/// Why a declared rectangle is not legal on [frameWidth] ×
/// [frameHeight], or `null` when it is fully inside the frame with
/// positive size and non-negative origin. Negative values
/// (including FFmpeg's default sentinel `-1`) are rejected here so
/// they never reach a filter graph.
String? deliveryDelogoIllegalRectReason({
  required int x,
  required int y,
  required int w,
  required int h,
  required int frameWidth,
  required int frameHeight,
}) {
  if (x < 0 || y < 0 || w < 0 || h < 0) {
    if (x == -1 || y == -1 || w == -1 || h == -1) {
      return 'rectangle uses the FFmpeg delogo default sentinel -1, '
          'which fails filter initialization and must not be emitted';
    }
    return 'rectangle origin or size is negative';
  }
  if (w == 0 || h == 0) {
    return 'rectangle width and height must be greater than zero';
  }
  if (x + w > frameWidth || y + h > frameHeight) {
    return 'rectangle extends outside the source frame';
  }
  return null;
}
