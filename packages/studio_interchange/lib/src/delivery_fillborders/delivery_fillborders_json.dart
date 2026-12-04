/// Canonical JSON and argument-validation helpers for the
/// Increment 32.02 delivery fillborders planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryFillbordersMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryFillbordersMaxDimension = 65535;

/// Documented fixture border width used when an apply preset
/// supplies defaults and the caller omits all four of `left` /
/// `right` / `top` / `bottom`.
///
/// Matches Phase 32 plan §2 and the Increment 32.02 E2E board: a
/// 320×180 uniform gray field (RGB 64,64,64) with an opaque 8 px
/// red border on all four sides. The fixture is legal on any
/// frame strictly larger than 16 px on both axes
/// (`8 + 8 < width` and `8 + 8 < height`); a smaller caller
/// frame still requires an explicit in-frame border.
const int deliveryFillbordersFixtureWidth = 8;

/// Locked fixed-mode color written explicitly even though FFmpeg
/// 7.1.5 defaults `color` to black.
const String deliveryFillbordersFixedColor = 'black';

/// Default delivery pixel format written at the end of the graph.
const String deliveryFillbordersDefaultOutputPixelFormat = 'yuv420p';

/// Inclusive upper bound used when validating frame rate.
const double deliveryFillbordersMaxFps = 240.0;

/// Schema id written into delivery-fillborders plans
/// (Increment 32.02).
const String deliveryFillbordersSchemaVersion = 'studio.deliveryFillborders.v1';

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryFillbordersCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryFillbordersRequireFinite(double value, String name) =>
    deliveryFillbordersCanonicalDouble(value, name);

void deliveryFillbordersRequireSafeInt(int value, String name) {
  if (value > deliveryFillbordersMaxSafeInt ||
      value < -deliveryFillbordersMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryFillbordersMaxSafeInt..'
      '$deliveryFillbordersMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryFillbordersRequireSafeNonNegativeInt(int value, String name) {
  deliveryFillbordersRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryFillbordersRequireSafePositiveInt(int value, String name) {
  deliveryFillbordersRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryFillbordersRequireDimension(int value, String name) {
  deliveryFillbordersRequireSafePositiveInt(value, name);
  if (value > deliveryFillbordersMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryFillbordersMaxDimension',
    );
  }
  return value;
}

String deliveryFillbordersRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool deliveryFillbordersListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryFillbordersMapEquals(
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

List<T> deliveryFillbordersUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryFillbordersUnmodifiableMap(
  Map<String, Object?> source,
) => Map<String, Object?>.unmodifiable(<String, Object?>{
  for (final entry in source.entries) entry.key: entry.value,
});

String deliveryFillbordersRequireJsonString(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryFillbordersOptionalJsonString(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFillbordersRequireJsonString(json, key);
}

double deliveryFillbordersRequireJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryFillbordersCanonicalDouble(value.toDouble(), key);
}

double? deliveryFillbordersOptionalJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFillbordersRequireJsonFinite(json, key);
}

int deliveryFillbordersRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryFillbordersOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFillbordersRequireJsonInt(json, key);
}

bool deliveryFillbordersRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryFillbordersRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryFillbordersRequireJsonMap(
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

Map<String, Object?> deliveryFillbordersAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryFillbordersFormatCanonicalDouble(double value) {
  final normalized = deliveryFillbordersCanonicalDouble(value, 'number');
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

String deliveryFillbordersEncodeCanonicalString(String value) {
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

String deliveryFillbordersEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    return deliveryFillbordersFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryFillbordersFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryFillbordersEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[for (final item in value) deliveryFillbordersEncodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryFillbordersEncodeCanonicalString(key)}:'
            '${deliveryFillbordersEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryFillbordersEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryFillbordersEncodeCanonicalValue(json);

/// Locked `fillborders=` option string in long-name key order
/// `left:right:top:bottom:mode`, then `color` when [color] is
/// provided. Never includes `enable`.
String deliveryFillbordersFilterToken({
  required int left,
  required int right,
  required int top,
  required int bottom,
  required String mode,
  String? color,
}) {
  deliveryFillbordersRequireNonEmptyString(mode, 'mode');
  final buffer = StringBuffer(
    'fillborders=left=$left:right=$right:top=$top:bottom=$bottom:mode=$mode',
  );
  if (color != null) {
    deliveryFillbordersRequireNonEmptyString(color, 'color');
    buffer.write(':color=$color');
  }
  return buffer.toString();
}

/// Why declared border widths are not a complete legal fill on
/// [frameWidth] × [frameHeight].
///
/// Returns `'insufficient'` when the four sides are all zero
/// (emitting a bare / all-zero `fillborders` is a bit-identical
/// no-op on FFmpeg 7.1.5). Returns `'invalid'` when any side is
/// negative, or when `left + right >= width` or
/// `top + bottom >= height` (the former fails filter init when
/// strictly greater; equality inits but leaves no remaining
/// interior — both are rejected). Returns `null` when at least
/// one side is positive, every side is non-negative, and a
/// non-empty interior remains.
///
/// Non-finite values cannot be represented as [int] and are
/// rejected earlier by JSON / constructor validation.
String? deliveryFillbordersIllegalSidesKind({
  required int left,
  required int right,
  required int top,
  required int bottom,
  required int frameWidth,
  required int frameHeight,
}) {
  if (left < 0 || right < 0 || top < 0 || bottom < 0) {
    return 'invalid';
  }
  if (left == 0 && right == 0 && top == 0 && bottom == 0) {
    return 'insufficient';
  }
  if (_fillsEntireAxis(left, right, frameWidth) ||
      _fillsEntireAxis(top, bottom, frameHeight)) {
    return 'invalid';
  }
  return null;
}

/// Human-readable reason matching [deliveryFillbordersIllegalSidesKind].
String? deliveryFillbordersIllegalSidesReason({
  required int left,
  required int right,
  required int top,
  required int bottom,
  required int frameWidth,
  required int frameHeight,
}) {
  if (left < 0 || right < 0 || top < 0 || bottom < 0) {
    return 'one or more border widths are negative';
  }
  if (left == 0 && right == 0 && top == 0 && bottom == 0) {
    return 'all four border widths are zero; a bare fillborders '
        'filter is a no-op and must not count as a successful fill';
  }
  if (_fillsEntireAxis(left, right, frameWidth)) {
    return 'left + right must be less than the source width so a '
        'non-empty interior remains';
  }
  if (_fillsEntireAxis(top, bottom, frameHeight)) {
    return 'top + bottom must be less than the source height so a '
        'non-empty interior remains';
  }
  return null;
}

/// True when [a] + [b] is greater than or equal to [extent].
/// Comparison is overflow-safe for dart2js-safe integers.
bool _fillsEntireAxis(int a, int b, int extent) {
  if (a >= extent || b >= extent) return true;
  return a + b >= extent;
}
