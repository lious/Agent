/// Canonical JSON and argument-validation helpers for the
/// Increment 34.02 delivery even-crop planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryCropMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryCropMaxDimension = 65535;

/// Inclusive upper bound used when validating frame rate.
const double deliveryCropMaxFps = 240.0;

/// Default delivery pixel format written at the end of the graph.
const String deliveryCropDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-crop plans (Increment 34.02).
const String deliveryCropSchemaVersion = 'studio.deliveryCrop.v1';

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryCropCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryCropRequireFinite(double value, String name) =>
    deliveryCropCanonicalDouble(value, name);

void deliveryCropRequireSafeInt(int value, String name) {
  if (value > deliveryCropMaxSafeInt || value < -deliveryCropMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryCropMaxSafeInt..'
      '$deliveryCropMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryCropRequireSafeNonNegativeInt(int value, String name) {
  deliveryCropRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryCropRequireSafePositiveInt(int value, String name) {
  deliveryCropRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryCropRequireDimension(int value, String name) {
  deliveryCropRequireSafePositiveInt(value, name);
  if (value > deliveryCropMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryCropMaxDimension',
    );
  }
  return value;
}

String deliveryCropRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

/// Canonicalize a caller-declared crop edge or origin.
///
/// Integers (and integral doubles such as `160.0`) are stored as
/// [int] after the dart2js-safe range check. Non-integral finite
/// values are stored as canonical doubles so the planner can return
/// [invalidCropSpec] instead of throwing. Values outside
/// `±(2^53 - 1)` are rejected at this layer.
num deliveryCropCanonicalNumber(num value, String name) {
  if (value is int) {
    deliveryCropRequireSafeInt(value, name);
    return value;
  }
  final quantized = deliveryCropCanonicalDouble(value.toDouble(), name);
  if (quantized == quantized.roundToDouble() &&
      quantized.abs() <= deliveryCropMaxSafeInt) {
    return quantized.toInt();
  }
  return quantized;
}

bool deliveryCropListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryCropMapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

List<T> deliveryCropUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryCropUnmodifiableMap(Map<String, Object?> source) =>
    Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final entry in source.entries) entry.key: entry.value,
    });

String deliveryCropRequireJsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryCropOptionalJsonString(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryCropRequireJsonString(json, key);
}

double deliveryCropRequireJsonFinite(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryCropCanonicalDouble(value.toDouble(), key);
}

int deliveryCropRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryCropOptionalJsonInt(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryCropRequireJsonInt(json, key);
}

/// Optional crop width/height/origin: accepts integers and
/// non-integral finite numbers so the planner can issue
/// `invalidCropSpec` instead of throwing on a non-integer value.
num? deliveryCropOptionalJsonNumber(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryCropCanonicalNumber(value, key);
}

bool deliveryCropRequireJsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryCropRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

Map<String, Object?> deliveryCropRequireJsonMap(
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

Map<String, Object?> deliveryCropAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryCropFormatCanonicalDouble(double value) {
  final normalized = deliveryCropCanonicalDouble(value, 'number');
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

String deliveryCropEncodeCanonicalString(String value) {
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

String deliveryCropEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    return deliveryCropFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryCropFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryCropEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[for (final item in value) deliveryCropEncodeCanonicalValue(item)].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryCropEncodeCanonicalString(key)}:'
            '${deliveryCropEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryCropEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryCropEncodeCanonicalValue(json);

/// Locked `crop=W:H:X:Y` token. Origin is required and always
/// written as integer literals; this helper never emits a bare
/// `crop`, a `crop=W:H` token without `X:Y`, or an expression
/// such as `(in_w-out_w)/2`.
String deliveryCropFilterToken({
  required int width,
  required int height,
  required int x,
  required int y,
}) {
  return 'crop=$width:$height:$x:$y';
}

/// Locked apply graph used by catalogued crop presets.
String deliveryCropLockedGraph({
  required int width,
  required int height,
  required int x,
  required int y,
  String outputPixelFormat = deliveryCropDefaultOutputPixelFormat,
}) {
  final token = deliveryCropFilterToken(
    width: width,
    height: height,
    x: x,
    y: y,
  );
  deliveryCropRequireNonEmptyString(outputPixelFormat, 'outputPixelFormat');
  return '[0:v]$token,format=$outputPixelFormat[vout]';
}

/// Integer-literal centered origin along one axis.
///
/// On a 320×180 source a 160×90 crop is centered at `x=80,y=45`.
/// The planner writes these integers; it never emits
/// `(in_w-out_w)/2`.
int deliveryCropCenteredOrigin({required int source, required int crop}) {
  deliveryCropRequireSafePositiveInt(source, 'source');
  deliveryCropRequireSafePositiveInt(crop, 'crop');
  return (source - crop) ~/ 2;
}

/// True when [value] is a positive even integer in `1..65535`.
bool deliveryCropIsLegalEvenDimension(num value) {
  if (value is int) {
    return value > 0 && value <= deliveryCropMaxDimension && value.isEven;
  }
  if (value != value.roundToDouble()) return false;
  final asInt = value.toInt();
  return asInt > 0 && asInt <= deliveryCropMaxDimension && asInt.isEven;
}

/// True when [value] is a non-negative integer in `0..65535`.
/// Origin `0` is legal; odd origins are legal (the locked 320×180
/// center uses `y=45`).
bool deliveryCropIsLegalOrigin(num value) {
  if (value is int) {
    return value >= 0 && value <= deliveryCropMaxDimension;
  }
  if (value != value.roundToDouble()) return false;
  final asInt = value.toInt();
  return asInt >= 0 && asInt <= deliveryCropMaxDimension;
}

bool deliveryCropIsNonIntegral(num value) {
  if (value is int) return false;
  return value != value.roundToDouble();
}

/// Why a declared crop window is not a complete legal even size.
///
/// Returns `'insufficient'` when either edge is missing. Returns
/// `'invalid'` when either edge is non-integral, non-positive,
/// odd, larger than [deliveryCropMaxDimension], or larger than
/// the source frame. Returns `null` when both edges are legal
/// even positives in range and not larger than the source. The
/// planner never clamps.
String? deliveryCropIllegalTargetKind({
  num? width,
  num? height,
  required int sourceWidth,
  required int sourceHeight,
}) {
  if (width == null || height == null) {
    return 'insufficient';
  }
  if (!deliveryCropIsLegalEvenDimension(width) ||
      !deliveryCropIsLegalEvenDimension(height)) {
    return 'invalid';
  }
  final widthInt = width.toInt();
  final heightInt = height.toInt();
  if (widthInt > sourceWidth || heightInt > sourceHeight) {
    return 'invalid';
  }
  return null;
}

/// Human-readable reason matching [deliveryCropIllegalTargetKind].
String? deliveryCropIllegalTargetReason({
  num? width,
  num? height,
  required int sourceWidth,
  required int sourceHeight,
}) {
  if (width == null || height == null) {
    return 'a complete even crop width and height were not provided';
  }
  if (deliveryCropIsNonIntegral(width) || deliveryCropIsNonIntegral(height)) {
    return 'crop width and height must be integers; this planner '
        'does not round a non-integer crop';
  }
  final widthInt = width.toInt();
  final heightInt = height.toInt();
  if (widthInt <= 0 || heightInt <= 0) {
    return 'crop width and height must be positive';
  }
  if (widthInt > deliveryCropMaxDimension ||
      heightInt > deliveryCropMaxDimension) {
    return 'crop width and height must be <= '
        '$deliveryCropMaxDimension';
  }
  if (widthInt.isOdd || heightInt.isOdd) {
    return 'crop width and height must both be even; this planner '
        'does not clamp an odd crop and does not rely on FFmpeg '
        'to silently shrink odd crop=161:91 into 160x90';
  }
  if (widthInt > sourceWidth || heightInt > sourceHeight) {
    return 'crop width and height must not exceed the source frame; '
        'this planner does not clamp an oversized window';
  }
  return null;
}

/// Why a declared origin is not a complete legal origin.
///
/// Returns `'insufficient'` when only one of `x` / `y` is
/// provided. Returns `'invalid'` when either coordinate is
/// non-integral, negative, larger than [deliveryCropMaxDimension],
/// or the window `(x,y,w,h)` is out of bounds. Returns `null`
/// when both coordinates are legal non-negative integers and the
/// window fits. Origin `0` is legal; odd origins are legal. The
/// planner never clamps.
String? deliveryCropIllegalOriginKind({
  num? x,
  num? y,
  required int width,
  required int height,
  required int sourceWidth,
  required int sourceHeight,
}) {
  if ((x == null) != (y == null)) {
    return 'insufficient';
  }
  if (x == null || y == null) {
    return 'insufficient';
  }
  if (!deliveryCropIsLegalOrigin(x) || !deliveryCropIsLegalOrigin(y)) {
    return 'invalid';
  }
  final xInt = x.toInt();
  final yInt = y.toInt();
  if (xInt + width > sourceWidth || yInt + height > sourceHeight) {
    return 'invalid';
  }
  return null;
}

/// Human-readable reason matching [deliveryCropIllegalOriginKind].
String? deliveryCropIllegalOriginReason({
  num? x,
  num? y,
  required int width,
  required int height,
  required int sourceWidth,
  required int sourceHeight,
}) {
  if ((x == null) != (y == null)) {
    return 'a complete crop origin x and y were not provided';
  }
  if (x == null || y == null) {
    return 'a complete crop origin x and y were not provided';
  }
  if (deliveryCropIsNonIntegral(x) || deliveryCropIsNonIntegral(y)) {
    return 'crop origin x and y must be integers; this planner '
        'does not round a non-integer origin';
  }
  final xInt = x.toInt();
  final yInt = y.toInt();
  if (xInt < 0 || yInt < 0) {
    return 'crop origin x and y must be >= 0; origin 0 is legal '
        'and this planner does not clamp a negative origin';
  }
  if (xInt > deliveryCropMaxDimension || yInt > deliveryCropMaxDimension) {
    return 'crop origin x and y must be <= $deliveryCropMaxDimension';
  }
  if (xInt + width > sourceWidth || yInt + height > sourceHeight) {
    return 'the crop window must stay inside the source frame '
        '(x+w <= srcW and y+h <= srcH); this planner does not '
        'clamp an out-of-bounds origin';
  }
  return null;
}
