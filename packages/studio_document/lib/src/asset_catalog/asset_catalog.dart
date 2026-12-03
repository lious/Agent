/// Media relink planner, asset tag catalog and bundle-manifest exporter
/// (Increment 17.04).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'media_relink.dart';
part 'asset_tags.dart';

/// Schema id written into asset-tag catalog documents (Increment 17.04).
const String assetTagCatalogSchemaVersion = 'studio.assetCatalog.v1';

/// Schema id written into media relink plans (Increment 17.04).
const String mediaRelinkPlanSchemaVersion = 'studio.relinkPlan.v1';

/// Schema id written into asset bundle manifests (Increment 17.04).
const String assetBundleManifestSchemaVersion = 'studio.assetBundleManifest.v1';

/// Default duration tolerance (milliseconds) for Tier-2 name+duration matches.
const int mediaRelinkDefaultDurationToleranceMs = 0;

/// Stable error / classification codes for the asset-catalog engine.
abstract final class AssetCatalogCodes {
  static const invalidId = 'ASSET_CATALOG_INVALID_ID';
  static const invalidPath = 'ASSET_CATALOG_INVALID_PATH';
  static const invalidHash = 'ASSET_CATALOG_INVALID_HASH';
  static const invalidType = 'ASSET_CATALOG_INVALID_TYPE';
  static const invalidState = 'ASSET_CATALOG_INVALID_STATE';
  static const invalidRating = 'ASSET_CATALOG_INVALID_RATING';
  static const invalidColor = 'ASSET_CATALOG_INVALID_COLOR';
  static const invalidStructure = 'ASSET_CATALOG_INVALID_STRUCTURE';
  static const invalidRange = 'ASSET_CATALOG_INVALID_RANGE';
  static const invalidQuery = 'ASSET_CATALOG_INVALID_QUERY';
  static const invalidTag = 'ASSET_CATALOG_INVALID_TAG';
  static const duplicateId = 'ASSET_CATALOG_DUPLICATE_ID';
  static const duplicateUri = 'ASSET_CATALOG_DUPLICATE_URI';
  static const resourceLimit = 'ASSET_CATALOG_RESOURCE_LIMIT';

  static const matched = 'ASSET_RELINK_MATCHED';
  static const ambiguousCandidates = 'ASSET_RELINK_AMBIGUOUS_CANDIDATES';
  static const sharedCandidate = 'ASSET_RELINK_SHARED_CANDIDATE';
  static const missing = 'ASSET_RELINK_MISSING';
}

/// Deterministic asset-catalog failure with a stable [code].
final class AssetCatalogException implements Exception {
  const AssetCatalogException(this.code, {this.path = '', this.message = ''});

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
final _nonAlphanumeric = RegExp(r'[^a-z0-9]+');
final _whitespace = RegExp(r'\s+');

const _maxTextChars = 1024;
const _maxPathChars = 4096;
const _maxTags = 64;
const _maxCollections = 64;
const _maxEntries = 10000;
const _maxDependencies = 10000;
const _maxCandidates = 10000;
const _maxNotesChars = 4096;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw AssetCatalogException(
    AssetCatalogCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw AssetCatalogException(
        AssetCatalogCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw AssetCatalogException(
    AssetCatalogCodes.invalidStructure,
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
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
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
  throw AssetCatalogException(
    AssetCatalogCodes.invalidStructure,
    path: field,
    message: 'expected a number, got $value',
  );
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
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

List<String> _asStringList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw AssetCatalogException(
          AssetCatalogCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw AssetCatalogException(
          AssetCatalogCodes.invalidStructure,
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
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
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
  throw AssetCatalogException(
    AssetCatalogCodes.invalidType,
    path: field,
    message: 'unknown value "$value"',
  );
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegativeInt(int value, {required String field}) {
  if (value < 0) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidRange,
      path: field,
      message: '$field must be >= 0, got $value',
    );
  }
}

void _validateText(String value, {required String field, int? maxChars}) {
  final limit = maxChars ?? _maxTextChars;
  if (value.contains('\u0000') || value.length > limit) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidStructure,
      path: field,
      message: '$field contains NUL or exceeds $limit characters',
    );
  }
}

void _validatePath(String value, {required String field}) {
  if (value.isEmpty) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidPath,
      path: field,
      message: '$field must not be empty',
    );
  }
  _validateText(value, field: field, maxChars: _maxPathChars);
}

void _validateRating(int value, {required String field}) {
  if (value < 0 || value > 5) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidRating,
      path: field,
      message: '$field must be an integer in 0..5, got $value',
    );
  }
}

void _validateResourceLimit(int count, int max, {required String field}) {
  if (count > max) {
    throw AssetCatalogException(
      AssetCatalogCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $max',
    );
  }
}

/// Normalize a content hash into lowercase `sha256:<hex>`.
///
/// Accepts a 64-digit hex digest, optionally prefixed with `sha256:`.
/// Returns `null` when [raw] is null or empty after trimming.
String? normalizeMediaContentHash(String? raw, {String field = 'contentHash'}) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final match = _sha256Pattern.firstMatch(trimmed);
  if (match == null) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidHash,
      path: field,
      message: 'expected sha256:<64-hex> or a 64-hex digest, got "$raw"',
    );
  }
  return 'sha256:${match.group(1)!.toLowerCase()}';
}

/// Basename of a logical path, file path or URI, without query or fragment.
String mediaResourceBasename(String pathOrUri) {
  var value = pathOrUri.trim();
  final query = value.indexOf('?');
  if (query >= 0) value = value.substring(0, query);
  final hash = value.indexOf('#');
  if (hash >= 0) value = value.substring(0, hash);
  while (value.endsWith('/') || value.endsWith('\\')) {
    if (value.length == 1) break;
    value = value.substring(0, value.length - 1);
  }
  final slash = value.lastIndexOf('/');
  final backslash = value.lastIndexOf('\\');
  final cut = slash > backslash ? slash : backslash;
  return cut >= 0 ? value.substring(cut + 1) : value;
}

/// Normalized file-stem used by Tier-3 fuzzy matching.
///
/// Strips the last extension, lowercases, and collapses non-alphanumeric
/// runs to a single space. `clip_01-v2.mov` and `Clip 01 v2.mp4` both
/// become `clip 01 v2`.
String normalizeMediaFileStem(String pathOrUri) {
  final base = mediaResourceBasename(pathOrUri);
  var stem = base;
  final dot = stem.lastIndexOf('.');
  if (dot > 0) stem = stem.substring(0, dot);
  return stem.toLowerCase().replaceAll(_nonAlphanumeric, ' ').trim();
}

List<String> _normalizeLabelList(
  List<String> values, {
  required String field,
  required int maxCount,
}) {
  final seen = <String>{};
  final result = <String>[];
  for (var i = 0; i < values.length; i++) {
    final label = _normalizeLabel(values[i], field: '$field[$i]');
    if (seen.add(label)) result.add(label);
  }
  if (result.length > maxCount) {
    throw AssetCatalogException(
      AssetCatalogCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $maxCount',
    );
  }
  result.sort();
  return List.unmodifiable(result);
}

String _normalizeLabel(String raw, {required String field}) {
  final label = raw.trim().replaceAll(_whitespace, ' ');
  if (label.isEmpty) {
    throw AssetCatalogException(
      AssetCatalogCodes.invalidTag,
      path: field,
      message: '$field must not be empty',
    );
  }
  _validateText(label, field: field);
  return label;
}

bool _mediaTypesCompatible(MediaType requiredType, MediaType? candidateType) {
  return candidateType == null || candidateType == requiredType;
}

bool _durationsCompatible(int? left, int? right, int toleranceMs) {
  if (left == null || right == null) return false;
  final delta = left >= right ? left - right : right - left;
  return delta <= toleranceMs;
}

/// Media kind recorded on a project dependency or relink candidate.
enum MediaType { video, audio, image, subtitle, font, other }

/// Online / offline freshness of a project media dependency.
enum MediaOnlineState { online, offline, missing, stale }

/// Origin of a relink candidate (local disk or a cloud URI).
enum MediaRelinkSource { local, cloud }

/// Classification of a single dependency inside a [RelinkPlan].
enum RelinkMatchStatus { matched, ambiguous, missing }

/// Winning match tier for a unique or ambiguous relink decision.
enum RelinkMatchTier { contentHash, fileNameAndDuration, normalizedFileName }

/// Color label attached to a catalog entry.
enum AssetColorLabel { none, red, orange, yellow, green, blue, purple, gray }
