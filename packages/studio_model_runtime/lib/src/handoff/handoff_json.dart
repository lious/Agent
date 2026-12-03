/// Shared JSON field readers for the handoff package.
/// Web-safe: this library does not import the dart IO library.
library;

int readInt(Map<String, Object?> json, String key, {int? defaultValue}) {
  final raw = json[key];
  if (raw == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  throw FormatException('Field "$key" must be an integer.');
}

double readDouble(
  Map<String, Object?> json,
  String key, {
  double? defaultValue,
}) {
  final raw = json[key];
  if (raw == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (raw is num) return raw.toDouble();
  throw FormatException('Field "$key" must be a number.');
}

String readString(
  Map<String, Object?> json,
  String key, {
  String? defaultValue,
}) {
  final raw = json[key];
  if (raw == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (raw is String) return raw;
  throw FormatException('Field "$key" must be a string.');
}

String? readOptionalString(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is String) return raw;
  throw FormatException('Field "$key" must be a string or null.');
}

bool readBool(Map<String, Object?> json, String key, {bool? defaultValue}) {
  final raw = json[key];
  if (raw == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (raw is bool) return raw;
  throw FormatException('Field "$key" must be a boolean.');
}

DateTime readDateTime(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is! String || raw.isEmpty) {
    throw FormatException('Field "$key" must be an ISO-8601 timestamp.');
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('Field "$key" is not a valid timestamp: $raw');
  }
  return parsed.toUtc();
}

DateTime? readOptionalDateTime(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is! String || raw.isEmpty) {
    throw FormatException(
      'Field "$key" must be an ISO-8601 timestamp or null.',
    );
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('Field "$key" is not a valid timestamp: $raw');
  }
  return parsed.toUtc();
}

Map<String, Object?> readObject(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is! Map) {
    throw FormatException('Field "$key" must be an object.');
  }
  return Map<String, Object?>.from(raw);
}

Map<String, Object?>? readOptionalObject(
  Map<String, Object?> json,
  String key,
) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is! Map) {
    throw FormatException('Field "$key" must be an object or null.');
  }
  return Map<String, Object?>.from(raw);
}

List<Object?> readList(Map<String, Object?> json, String key) {
  final raw = json[key];
  if (raw is! List) {
    throw FormatException('Field "$key" must be a list.');
  }
  return List<Object?>.from(raw);
}

/// Clamp a progress value into `[0.0, 1.0]`. NaN and negatives become 0.
double clampProgress(double raw) {
  if (raw.isNaN || raw.isNegative) return 0;
  if (raw > 1) return 1;
  return raw;
}

/// Encode [value] as UTC ISO-8601, or `null` when [value] is absent.
String? iso8601(DateTime? value) => value?.toUtc().toIso8601String();
