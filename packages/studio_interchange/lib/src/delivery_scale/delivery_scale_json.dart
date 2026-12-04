/// Canonical JSON and argument-validation helpers for the
/// Increment 33.02 delivery even-scale planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryScaleMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryScaleMaxDimension = 65535;

/// Inclusive upper bound used when validating frame rate.
const double deliveryScaleMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryScaleDefaultOutputPixelFormat = 'yuv420p';

/// Locked `setsar` argument that forces sample aspect ratio 1:1.
///
/// Appending `setsar=1` does not change the raw pixel SHA; callers
/// must also verify SAR metadata.
const String deliveryScaleSetsarFilter = 'setsar=1';

/// Locked apply-preset libswscale flag. Always written as
/// `flags=lanczos` — never implied by a bare `scale=W:H`.
const String deliveryScaleDefaultFlags = 'lanczos';

/// Schema id written into delivery-scale plans (Increment 33.02).
const String deliveryScaleSchemaVersion = 'studio.deliveryScale.v1';

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryScaleCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryScaleRequireFinite(double value, String name) =>
    deliveryScaleCanonicalDouble(value, name);

void deliveryScaleRequireSafeInt(int value, String name) {
  if (value > deliveryScaleMaxSafeInt || value < -deliveryScaleMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryScaleMaxSafeInt..'
      '$deliveryScaleMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryScaleRequireSafeNonNegativeInt(int value, String name) {
  deliveryScaleRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryScaleRequireSafePositiveInt(int value, String name) {
  deliveryScaleRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryScaleRequireDimension(int value, String name) {
  deliveryScaleRequireSafePositiveInt(value, name);
  if (value > deliveryScaleMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryScaleMaxDimension',
    );
  }
  return value;
}

String deliveryScaleRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

/// Canonicalize a caller-declared target edge.
///
/// Integers (and integral doubles such as `640.0`) are stored as
/// [int] after the dart2js-safe range check. Non-integral finite
/// values are stored as canonical doubles so the planner can return
/// [invalidScaleSpec] instead of throwing. Values outside
/// `±(2^53 - 1)` are rejected at this layer.
num deliveryScaleCanonicalNumber(num value, String name) {
  if (value is int) {
    deliveryScaleRequireSafeInt(value, name);
    return value;
  }
  final quantized = deliveryScaleCanonicalDouble(value.toDouble(), name);
  if (quantized == quantized.roundToDouble() &&
      quantized.abs() <= deliveryScaleMaxSafeInt) {
    return quantized.toInt();
  }
  return quantized;
}

bool deliveryScaleListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryScaleMapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> deliveryScaleUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryScaleUnmodifiableMap(
  Map<String, Object?> source,
) => Map<String, Object?>.unmodifiable(<String, Object?>{
  for (final entry in source.entries) entry.key: entry.value,
});

String deliveryScaleRequireJsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryScaleOptionalJsonString(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryScaleRequireJsonString(json, key);
}

double deliveryScaleRequireJsonFinite(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryScaleCanonicalDouble(value.toDouble(), key);
}

double? deliveryScaleOptionalJsonFinite(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryScaleRequireJsonFinite(json, key);
}

int deliveryScaleRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryScaleOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryScaleRequireJsonInt(json, key);
}

/// Optional target width/height: accepts integers and non-integral
/// finite numbers so the planner can issue `invalidScaleSpec`
/// instead of throwing on a non-integer target.
num? deliveryScaleOptionalJsonNumber(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryScaleCanonicalNumber(value, key);
}

bool deliveryScaleRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryScaleRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryScaleRequireJsonMap(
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

Map<String, Object?> deliveryScaleAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryScaleFormatCanonicalDouble(double value) {
  final normalized = deliveryScaleCanonicalDouble(value, 'number');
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

String deliveryScaleEncodeCanonicalString(String value) {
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

String deliveryScaleEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    return deliveryScaleFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryScaleFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryScaleEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[for (final item in value) deliveryScaleEncodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryScaleEncodeCanonicalString(key)}:'
            '${deliveryScaleEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryScaleEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryScaleEncodeCanonicalValue(json);

/// Locked `scale=W:H:flags=…` token. [flags] is required and always
/// written; this helper never emits a bare `scale` or `scale=W:H`
/// without `flags=`.
String deliveryScaleFilterToken({
  required int width,
  required int height,
  required String flags,
}) {
  deliveryScaleRequireNonEmptyString(flags, 'flags');
  return 'scale=$width:$height:flags=$flags';
}

/// Locked apply graph used by catalogued stretch presets.
String deliveryScaleLockedGraph({
  required int width,
  required int height,
  String flags = deliveryScaleDefaultFlags,
  String outputPixelFormat = deliveryScaleDefaultOutputPixelFormat,
}) {
  final token = deliveryScaleFilterToken(
    width: width,
    height: height,
    flags: flags,
  );
  deliveryScaleRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
  return '[0:v]$token,$deliveryScaleSetsarFilter,format=$outputPixelFormat[vout]';
}

/// True when [value] is a positive even integer in `1..65535`.
bool deliveryScaleIsLegalEvenDimension(num value) {
  if (value is int) {
    return value > 0 && value <= deliveryScaleMaxDimension && value.isEven;
  }
  if (value != value.roundToDouble()) return false;
  final asInt = value.toInt();
  return asInt > 0 && asInt <= deliveryScaleMaxDimension && asInt.isEven;
}

/// Why a declared target is not a complete legal even delivery
/// size.
///
/// Returns `'insufficient'` when either edge is missing. Returns
/// `'invalid'` when either edge is non-integral, non-positive,
/// odd, or larger than [deliveryScaleMaxDimension]. Returns `null`
/// when both edges are legal even positives in range. The planner
/// never clamps.
String? deliveryScaleIllegalTargetKind({num? width, num? height}) {
  if (width == null || height == null) {
    return 'insufficient';
  }
  if (!deliveryScaleIsLegalEvenDimension(width) ||
      !deliveryScaleIsLegalEvenDimension(height)) {
    return 'invalid';
  }
  return null;
}

/// Human-readable reason matching [deliveryScaleIllegalTargetKind].
String? deliveryScaleIllegalTargetReason({num? width, num? height}) {
  if (width == null || height == null) {
    return 'a complete even target width and height were not provided';
  }
  if (_isNonIntegral(width) || _isNonIntegral(height)) {
    return 'target width and height must be integers; this planner '
        'does not round a non-integer target';
  }
  final widthInt = width.toInt();
  final heightInt = height.toInt();
  if (widthInt <= 0 || heightInt <= 0) {
    return 'target width and height must be positive';
  }
  if (widthInt > deliveryScaleMaxDimension ||
      heightInt > deliveryScaleMaxDimension) {
    return 'target width and height must be <= '
        '$deliveryScaleMaxDimension';
  }
  if (widthInt.isOdd || heightInt.isOdd) {
    return 'target width and height must both be even; this planner '
        'does not clamp an odd target and does not rely on FFmpeg '
        'to reject odd yuv420p';
  }
  return null;
}

bool _isNonIntegral(num value) {
  if (value is int) return false;
  return value != value.roundToDouble();
}
