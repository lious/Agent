/// Canonical JSON and argument-validation helpers for the
/// Increment 36.02 delivery finisher bake planner.
/// Web-safe: no dart:io.
library;

/// Largest integer that is safe for dart2js (`2^53 - 1`).
const int deliveryFinisherBakeMaxSafeInt = (1 << 53) - 1;

/// Maximum accepted frame edge, in pixels.
const int deliveryFinisherBakeMaxDimension = 65535;

/// Inclusive upper bound used when validating frame rate.
const double deliveryFinisherBakeMaxFps = 240.0;

/// Inclusive upper bound for source duration (seconds).
const double deliveryFinisherBakeMaxDurationSeconds = 86400.0;

/// Default delivery pixel format written at the end of each segment.
const String deliveryFinisherBakeDefaultOutputPixelFormat = 'yuv420p';

/// Schema id written into delivery-finisher-bake plans (Increment 36.02).
const String deliveryFinisherBakeSchemaVersion =
    'studio.deliveryFinisherBake.v1';

/// Fold `-0.0` to `0.0` and reject non-finite numbers. Doubles are
/// quantized to 8 decimal places so in-memory values match the
/// canonical JSON encoder.
double deliveryFinisherBakeCanonicalDouble(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
  if (value == 0.0) return 0.0;
  final quantized = double.parse(value.toStringAsFixed(8));
  return quantized == 0.0 ? 0.0 : quantized;
}

double deliveryFinisherBakeRequireFinite(double value, String name) =>
    deliveryFinisherBakeCanonicalDouble(value, name);

void deliveryFinisherBakeRequireSafeInt(int value, String name) {
  if (value > deliveryFinisherBakeMaxSafeInt ||
      value < -deliveryFinisherBakeMaxSafeInt) {
    throw ArgumentError.value(
      value,
      name,
      'must be in -$deliveryFinisherBakeMaxSafeInt..'
      '$deliveryFinisherBakeMaxSafeInt (2^53 - 1)',
    );
  }
}

void deliveryFinisherBakeRequireSafeNonNegativeInt(int value, String name) {
  deliveryFinisherBakeRequireSafeInt(value, name);
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be >= 0');
  }
}

void deliveryFinisherBakeRequireSafePositiveInt(int value, String name) {
  deliveryFinisherBakeRequireSafeInt(value, name);
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be > 0');
  }
}

int deliveryFinisherBakeRequireDimension(int value, String name) {
  deliveryFinisherBakeRequireSafePositiveInt(value, name);
  if (value > deliveryFinisherBakeMaxDimension) {
    throw ArgumentError.value(
      value,
      name,
      'must be <= $deliveryFinisherBakeMaxDimension',
    );
  }
  return value;
}

String deliveryFinisherBakeRequireNonEmptyString(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
  return value;
}

bool deliveryFinisherBakeListEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool deliveryFinisherBakeMapEquals(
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

List<T> deliveryFinisherBakeUnmodifiableList<T>(Iterable<T> source) =>
    List<T>.unmodifiable(List<T>.from(source));

Map<String, Object?> deliveryFinisherBakeUnmodifiableMap(
  Map<String, Object?> source,
) =>
    Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final entry in source.entries) entry.key: entry.value,
    });

String deliveryFinisherBakeRequireJsonString(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

String? deliveryFinisherBakeOptionalJsonString(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFinisherBakeRequireJsonString(json, key);
}

double deliveryFinisherBakeRequireJsonFinite(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return deliveryFinisherBakeCanonicalDouble(value.toDouble(), key);
}

int deliveryFinisherBakeRequireJsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int? deliveryFinisherBakeOptionalJsonInt(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return deliveryFinisherBakeRequireJsonInt(json, key);
}

bool deliveryFinisherBakeRequireJsonBool(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

List<Object?> deliveryFinisherBakeRequireJsonList(
  Map<String, Object?> json,
  String key,
) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

List<String>? deliveryFinisherBakeOptionalJsonStringList(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final raw = deliveryFinisherBakeRequireJsonList(json, key);
  return [
    for (final item in raw)
      item is String
          ? item
          : (throw ArgumentError.value(item, '$key[]', 'must be a string')),
  ];
}

Map<String, Object?> deliveryFinisherBakeRequireJsonMap(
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

Map<String, Object?> deliveryFinisherBakeAsJsonMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

String deliveryFinisherBakeFormatCanonicalDouble(double value) {
  final normalized = deliveryFinisherBakeCanonicalDouble(value, 'number');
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

String deliveryFinisherBakeEncodeCanonicalString(String value) {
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

String deliveryFinisherBakeEncodeCanonicalValue(Object? value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is double) {
    if (!value.isFinite) {
      return 'null';
    }
    return deliveryFinisherBakeFormatCanonicalDouble(value);
  }
  if (value is num) {
    return deliveryFinisherBakeFormatCanonicalDouble(value.toDouble());
  }
  if (value is String) {
    return deliveryFinisherBakeEncodeCanonicalString(value);
  }
  if (value is List) {
    return '[${[
      for (final item in value) deliveryFinisherBakeEncodeCanonicalValue(item),
    ].join(',')}]';
  }
  if (value is Map) {
    final entries = <String, Object?>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    final keys = entries.keys.toList()..sort();
    final parts = <String>[
      for (final key in keys)
        '${deliveryFinisherBakeEncodeCanonicalString(key)}:'
            '${deliveryFinisherBakeEncodeCanonicalValue(entries[key])}',
    ];
    return '{${parts.join(',')}}';
  }
  throw ArgumentError('unsupported canonical JSON type: ${value.runtimeType}');
}

String deliveryFinisherBakeEncodeCanonicalJson(Map<String, Object?> json) =>
    deliveryFinisherBakeEncodeCanonicalValue(json);

/// Strip a single-labeled short graph `[in]core[out]` down to `core`.
///
/// Child planners always emit one labeled chain ending in `[vout]`.
/// The bake planner rewrites pads itself and must not hand-write a
/// second set of crop/tpad/scale semantics.
String deliveryFinisherBakeExtractCoreFilter(String filterGraph) {
  deliveryFinisherBakeRequireNonEmptyString(filterGraph, 'filterGraph');
  final match = RegExp(
    r'^\[([^\]]+)\](.+)\[([^\]]+)\]$',
  ).firstMatch(filterGraph);
  if (match == null) {
    throw ArgumentError.value(
      filterGraph,
      'filterGraph',
      'must be a single-labeled [in]core[out] short graph',
    );
  }
  final core = match.group(2)!;
  if (core.isEmpty) {
    throw ArgumentError.value(
      filterGraph,
      'filterGraph',
      'core filter must not be empty',
    );
  }
  return core;
}

/// Stable intermediate pad name (`v1`, `v2`, …). Final pad is always
/// `vout` and is written by the stitcher, not this helper.
String deliveryFinisherBakeIntermediatePad(int index) {
  deliveryFinisherBakeRequireSafePositiveInt(index, 'index');
  return 'v$index';
}

/// Stitch already-compiled segment cores into one bake graph.
///
/// [cores] must be non-empty. Intermediate pads are `v1`…`v{n-1}`;
/// the final pad is always `[vout]`. Never invents crop/tpad tokens.
String deliveryFinisherBakeStitchCores(List<String> cores) {
  if (cores.isEmpty) {
    throw ArgumentError('cannot stitch an empty core list');
  }
  for (var i = 0; i < cores.length; i++) {
    deliveryFinisherBakeRequireNonEmptyString(cores[i], 'cores[$i]');
  }
  if (cores.length == 1) {
    return '[0:v]${cores.first}[vout]';
  }
  final parts = <String>[];
  parts.add('[0:v]${cores[0]}[${deliveryFinisherBakeIntermediatePad(1)}]');
  for (var i = 1; i < cores.length - 1; i++) {
    final inPad = deliveryFinisherBakeIntermediatePad(i);
    final outPad = deliveryFinisherBakeIntermediatePad(i + 1);
    parts.add('[$inPad]${cores[i]}[$outPad]');
  }
  final lastIn = deliveryFinisherBakeIntermediatePad(cores.length - 1);
  parts.add('[$lastIn]${cores.last}[vout]');
  return parts.join(';');
}
