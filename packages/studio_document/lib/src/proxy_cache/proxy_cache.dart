/// Proxy transcode policy, transcode planner and cache lifecycle manager
/// (Increment 19.03).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`. Byte arithmetic saturates at the JS-safe integer
/// maximum `(1 << 53) - 1` and never uses `1 << 63` or int64 max literals.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'proxy_transcode_policy.dart';
part 'proxy_transcode_planner.dart';
part 'cache_lifecycle.dart';

/// Schema id written into proxy transcode policies (Increment 19.03).
const String proxyTranscodePolicySchemaVersion =
    'studio.proxyTranscodePolicy.v1';

/// Schema id written into proxy transcode plans (Increment 19.03).
const String proxyTranscodePlanSchemaVersion = 'studio.proxyTranscodePlan.v1';

/// Schema id written into cache policies (Increment 19.03).
const String cachePolicySchemaVersion = 'studio.cachePolicy.v1';

/// Schema id written into cache eviction plans (Increment 19.03).
const String cacheEvictionPlanSchemaVersion = 'studio.cacheEvictionPlan.v1';

/// UHD / 4K pixel count (3840 x 2160) used as a default trigger floor.
const int proxyCacheDefaultMinPixelCount = 3840 * 2160;

/// Default minimum source width that triggers a proxy (UHD).
const int proxyCacheDefaultMinWidth = 3840;

/// Default source bitrate floor (kbps) that triggers a proxy.
const int proxyCacheDefaultMinBitrateKbps = 40000;

/// Default high-frame-rate trigger: frame rates strictly above this value.
const double proxyCacheDefaultHighFrameRateFps = 60;

/// Default bit depth that triggers a proxy (10-bit and above).
const int proxyCacheDefaultMinBitDepth = 10;

/// Milliseconds in one whole day, used by TTL eviction.
const int proxyCacheDayDurationMs = 24 * 60 * 60 * 1000;

/// SI megabyte in bytes (1 MB = 1,000,000).
const int proxyCacheBytesPerMegabyte = 1000 * 1000;

/// SI gigabyte in bytes (1 GB = 1,000,000,000).
const int proxyCacheBytesPerGigabyte = 1000 * 1000 * 1000;

/// Maximum integer used for byte arithmetic (JS-safe, 53-bit).
const int proxyCacheMaxSafeInt = (1 << 53) - 1;

/// Stable error / classification codes for the proxy-cache engine.
abstract final class ProxyCacheCodes {
  static const invalidId = 'PROXY_CACHE_INVALID_ID';
  static const invalidHash = 'PROXY_CACHE_INVALID_HASH';
  static const invalidStructure = 'PROXY_CACHE_INVALID_STRUCTURE';
  static const invalidRange = 'PROXY_CACHE_INVALID_RANGE';
  static const invalidType = 'PROXY_CACHE_INVALID_TYPE';
  static const duplicateId = 'PROXY_CACHE_DUPLICATE_ID';
  static const resourceLimit = 'PROXY_CACHE_RESOURCE_LIMIT';
  static const unknownPolicy = 'PROXY_CACHE_UNKNOWN_POLICY';

  static const triggerResolution = 'PROXY_TRIGGER_RESOLUTION';
  static const triggerBitrate = 'PROXY_TRIGGER_BITRATE';
  static const triggerCodec = 'PROXY_TRIGGER_CODEC';
  static const triggerBitDepth = 'PROXY_TRIGGER_BIT_DEPTH';
  static const triggerFrameRate = 'PROXY_TRIGGER_FRAME_RATE';

  static const rebuildHashMismatch = 'PROXY_REBUILD_HASH_MISMATCH';
  static const rebuildInvalid = 'PROXY_REBUILD_INVALID';
  static const rebuildPolicyMismatch = 'PROXY_REBUILD_POLICY_MISMATCH';

  static const protectedPinned = 'CACHE_PROTECTED_PINNED';
  static const protectedActiveProject = 'CACHE_PROTECTED_ACTIVE_PROJECT';
  static const protectedLockedAsset = 'CACHE_PROTECTED_LOCKED_ASSET';
  static const protectedCategory = 'CACHE_PROTECTED_CATEGORY';
}

/// Deterministic proxy-cache failure with a stable [code].
final class ProxyCacheException implements Exception {
  const ProxyCacheException(this.code, {this.path = '', this.message = ''});

  final String code;
  final String path;
  final String message;

  @override
  String toString() {
    final buf = StringBuffer(code);
    if (path.isNotEmpty) buf.write(' at $path');
    if (message.isNotEmpty) buf.write(': $message');
    return buf.toString();
  }
}

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$');
final _sha256Pattern = RegExp(
  r'^(?:sha256:)?([0-9a-fA-F]{64})$',
  caseSensitive: false,
);
final _nonCodecChars = RegExp(r'[^a-z0-9]+');

const _maxTextChars = 1024;
const _maxPathChars = 4096;
const _maxEntries = 10000;
const _maxCodecs = 64;
const _maxReasons = 64;
const _maxNotesChars = 4096;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw ProxyCacheException(
    ProxyCacheCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw ProxyCacheException(
    ProxyCacheCodes.invalidStructure,
    path: field,
    message: 'expected an integer, got $value',
  );
}

int? _asIntOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asInt(value, field: field);
}

double _asDouble(Object? value, {double? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'missing number',
    );
  }
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  if (value is String && value.trim().isNotEmpty) {
    return double.parse(value.trim());
  }
  throw ProxyCacheException(
    ProxyCacheCodes.invalidStructure,
    path: field,
    message: 'expected a number, got $value',
  );
}

double? _asDoubleOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asDouble(value, field: field);
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'missing string',
    );
  }
  if (value is String) return value;
  return value.toString();
}

String? _asStringOrNull(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

String? _emptyToNull(String? value) {
  if (value == null) return null;
  return value.isEmpty ? null : value;
}

bool _asBool(Object? value, {bool? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'missing boolean',
    );
  }
  if (value is bool) return value;
  throw ProxyCacheException(
    ProxyCacheCodes.invalidStructure,
    path: field,
    message: 'expected a boolean, got $value',
  );
}

List<String> _asStringList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw ProxyCacheException(
          ProxyCacheCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw ProxyCacheException(
          ProxyCacheCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

T _parseEnum<T extends Enum>(
  Object? value, {
  required List<T> values,
  required String field,
  T? defaultValue,
}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: 'missing enum value',
    );
  }
  final raw = (value is String ? value : value.toString()).trim();
  for (final item in values) {
    if (item.name == raw) return item;
  }
  final lower = raw.toLowerCase();
  for (final item in values) {
    if (item.name.toLowerCase() == lower) return item;
  }
  throw ProxyCacheException(
    ProxyCacheCodes.invalidType,
    path: field,
    message: 'unknown value "$value"',
  );
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegativeInt(int value, {required String field}) {
  if (value < 0) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidRange,
      path: field,
      message: '$field must be >= 0, got $value',
    );
  }
}

void _validatePositiveInt(int value, {required String field}) {
  if (value <= 0) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidRange,
      path: field,
      message: '$field must be > 0, got $value',
    );
  }
}

void _validatePositiveDouble(double value, {required String field}) {
  if (value.isNaN || value.isInfinite || value <= 0) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidRange,
      path: field,
      message: '$field must be a finite number > 0, got $value',
    );
  }
}

void _validateText(String value, {required String field, int? maxChars}) {
  final limit = maxChars ?? _maxTextChars;
  if (value.contains('\u0000') || value.length > limit) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: '$field contains NUL or exceeds $limit characters',
    );
  }
}

void _validatePath(String value, {required String field}) {
  if (value.isEmpty) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidStructure,
      path: field,
      message: '$field must not be empty',
    );
  }
  _validateText(value, field: field, maxChars: _maxPathChars);
}

void _validateResourceLimit(int count, int max, {required String field}) {
  if (count > max) {
    throw ProxyCacheException(
      ProxyCacheCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $max',
    );
  }
}

/// Normalize a content hash into lowercase `sha256:<hex>`.
String normalizeProxyContentHash(
  String raw, {
  String field = 'sourceContentHash',
}) {
  final trimmed = raw.trim();
  final match = _sha256Pattern.firstMatch(trimmed);
  if (match == null) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidHash,
      path: field,
      message: 'expected sha256:<64-hex> or a 64-hex digest, got "$raw"',
    );
  }
  return 'sha256:${match.group(1)!.toLowerCase()}';
}

/// Emit a whole number as [int] so JCS stays stable for integer frame rates.
Object _jsonNumber(double value) {
  if (value.isFinite && value == value.roundToDouble()) {
    return value.round();
  }
  return value;
}

int _saturatingAdd(int a, int b) {
  if (a <= 0) {
    return b < 0 ? 0 : (b > proxyCacheMaxSafeInt ? proxyCacheMaxSafeInt : b);
  }
  if (b <= 0) {
    return a > proxyCacheMaxSafeInt ? proxyCacheMaxSafeInt : a;
  }
  final remaining = proxyCacheMaxSafeInt - a;
  if (b > remaining) return proxyCacheMaxSafeInt;
  return a + b;
}

int _saturatingMul(int a, int b) {
  if (a <= 0 || b <= 0) return 0;
  if (a > proxyCacheMaxSafeInt ~/ b) return proxyCacheMaxSafeInt;
  final product = a * b;
  return product > proxyCacheMaxSafeInt ? proxyCacheMaxSafeInt : product;
}

int _requireSafeMul(int a, int b, {required String field}) {
  if (a < 0 || b < 0) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidRange,
      path: field,
      message: '$field overflow operands must be >= 0',
    );
  }
  if (a == 0 || b == 0) return 0;
  if (a > proxyCacheMaxSafeInt ~/ b) {
    throw ProxyCacheException(
      ProxyCacheCodes.invalidRange,
      path: field,
      message: '$field exceeds the safe integer range',
    );
  }
  return a * b;
}

int _safePixelCount(int width, int height) => _saturatingMul(width, height);

List<String> _sortedUnique(Iterable<String> values, {required String field}) {
  final seen = <String>{};
  final result = <String>[];
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) continue;
    _validateText(trimmed, field: field);
    if (seen.add(trimmed)) result.add(trimmed);
  }
  result.sort();
  return List.unmodifiable(result);
}

/// Lowercase alphanumeric codec token (`H.265` -> `h265`).
String normalizeProxyCodecToken(String raw) =>
    raw.trim().toLowerCase().replaceAll(_nonCodecChars, '');

/// Canonical codec family for trigger matching (`hevc`, `av1`, `raw`, ...).
String? classifyProxyCodecFamily(String raw) {
  final token = normalizeProxyCodecToken(raw);
  if (token.isEmpty) return null;
  if (token == 'hevc' ||
      token == 'h265' ||
      token == 'hev1' ||
      token == 'hvc1' ||
      token == 'mpegh' ||
      token.contains('hevc') ||
      token.contains('h265')) {
    return 'hevc';
  }
  if (token == 'av1' || token == 'av01' || token.contains('av1')) {
    return 'av1';
  }
  if (token == 'raw' ||
      token == 'braw' ||
      token == 'r3d' ||
      token == 'ari' ||
      token == 'arri' ||
      token == 'dng' ||
      token == 'cinemadng' ||
      token.endsWith('raw') ||
      token.contains('cinemadng')) {
    return 'raw';
  }
  if (token == 'prores' ||
      token.startsWith('apc') ||
      token.contains('prores')) {
    return 'prores';
  }
  if (token == 'avc' ||
      token == 'h264' ||
      token == 'avc1' ||
      token == 'x264' ||
      token.contains('h264')) {
    return 'h264';
  }
  return token;
}

bool _codecMatchesTrigger(String codec, List<String> triggers) {
  if (triggers.isEmpty) return false;
  final family = classifyProxyCodecFamily(codec);
  final token = normalizeProxyCodecToken(codec);
  for (final trigger in triggers) {
    final wanted =
        classifyProxyCodecFamily(trigger) ?? normalizeProxyCodecToken(trigger);
    if (wanted.isEmpty) continue;
    if (family != null && family == wanted) return true;
    if (token.isNotEmpty && token == normalizeProxyCodecToken(trigger)) {
      return true;
    }
  }
  return false;
}

List<String> _normalizedTriggerCodecs(Iterable<String> values) {
  final seen = <String>{};
  final result = <String>[];
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) continue;
    _validateText(trimmed, field: 'triggerCodecs');
    final key =
        (classifyProxyCodecFamily(trimmed) ?? normalizeProxyCodecToken(trimmed))
            .trim();
    if (key.isEmpty) continue;
    if (seen.add(key)) result.add(key);
  }
  result.sort();
  _validateResourceLimit(result.length, _maxCodecs, field: 'triggerCodecs');
  return List.unmodifiable(result);
}
