/// Creator publish-metadata suite: chapter timestamps, platform copy
/// templates and music-attribution manifests (Increment 18.04).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'chapter_timestamps.dart';
part 'platform_metadata.dart';
part 'music_attribution.dart';

/// Schema id written into chapter-timestamp build results (Increment 18.04).
const String chapterTimestampSchemaVersion = 'studio.chapterTimestamps.v1';

/// Schema id written into platform metadata specs and drafts (Increment 18.04).
const String platformMetadataSchemaVersion = 'studio.platformMetadata.v1';

/// Schema id written into music-attribution manifests (Increment 18.04).
const String musicAttributionSchemaVersion = 'studio.musicAttribution.v1';

/// Schema id written into creator publish bundles (Increment 18.04).
const String creatorPublishBundleSchemaVersion =
    'studio.creatorPublishBundle.v1';

/// YouTube / generic minimum chapter count.
const int publishMinChapterCount = 3;

/// YouTube / generic minimum chapter duration (milliseconds).
const int publishMinChapterDurationMs = 10000;

/// Threshold at which timestamps switch from `MM:SS` to `HH:MM:SS`.
const int publishHourDurationMs = 3600000;

/// Stable error / rule codes for the publish-metadata engine.
abstract final class PublishMetadataCodes {
  static const invalidId = 'PUBLISH_META_INVALID_ID';
  static const invalidStructure = 'PUBLISH_META_INVALID_STRUCTURE';
  static const invalidRange = 'PUBLISH_META_INVALID_RANGE';
  static const invalidTemplate = 'PUBLISH_META_INVALID_TEMPLATE';
  static const invalidLicense = 'PUBLISH_META_INVALID_LICENSE';
  static const resourceLimit = 'PUBLISH_META_RESOURCE_LIMIT';
  static const unknownPlatform = 'PUBLISH_META_UNKNOWN_PLATFORM';

  static const chapterMustStartAtZero = 'CHAPTER_MUST_START_AT_ZERO';
  static const chapterCountBelowMin = 'CHAPTER_COUNT_BELOW_MIN';
  static const chapterDurationBelowMin = 'CHAPTER_DURATION_BELOW_MIN';
  static const chapterNotMonotonic = 'CHAPTER_NOT_MONOTONIC';
  static const chapterExceedsDuration = 'CHAPTER_EXCEEDS_DURATION';
  static const chapterEmptyTitle = 'CHAPTER_EMPTY_TITLE';
  static const chapterNegativeStart = 'CHAPTER_NEGATIVE_START';

  static const titleEmpty = 'PLATFORM_TITLE_EMPTY';
  static const titleTooLong = 'PLATFORM_TITLE_TOO_LONG';
  static const descriptionTooLong = 'PLATFORM_DESCRIPTION_TOO_LONG';
  static const tagCountExceeded = 'PLATFORM_TAG_COUNT_EXCEEDED';
  static const tagTooLong = 'PLATFORM_TAG_TOO_LONG';
  static const tagsTotalCharsExceeded = 'PLATFORM_TAGS_TOTAL_CHARS_EXCEEDED';
  static const unresolvedPlaceholder = 'PLATFORM_UNRESOLVED_PLACEHOLDER';

  static const musicInvalidRange = 'MUSIC_INVALID_TIME_RANGE';
  static const musicExceedsDuration = 'MUSIC_EXCEEDS_DURATION';
  static const musicEmptyTitle = 'MUSIC_EMPTY_TITLE';
  static const musicEmptyArtist = 'MUSIC_EMPTY_ARTIST';
  static const musicEmptyLicenseId = 'MUSIC_EMPTY_LICENSE_ID';
}

/// Deterministic publish-metadata failure with a stable [code].
final class PublishMetadataException implements Exception {
  const PublishMetadataException(
    this.code, {
    this.path = '',
    this.message = '',
  });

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

/// Severity of a non-throwing diagnostic.
enum PublishIssueSeverity { error, warning }

/// Built-in publisher platform identifiers.
abstract final class PublishPlatformIds {
  static const youtubeLong = 'youtube_long';
  static const tiktokShort = 'tiktok_short';
  static const instagramReels = 'instagram_reels';
  static const bilibiliVideo = 'bilibili_video';
}

/// License kinds recorded on a music-attribution entry.
enum MusicLicenseType {
  ccBy,
  royaltyFree,
  commercialLicense;

  /// Human-readable license label used in credit blocks.
  String get displayName => switch (this) {
    MusicLicenseType.ccBy => 'CC-BY',
    MusicLicenseType.royaltyFree => 'Royalty-Free',
    MusicLicenseType.commercialLicense => 'Commercial License',
  };
}

/// Timestamp spelling used in a generated chapter block.
enum ChapterTimestampFormat {
  mmss,
  hhmmss;

  /// Pattern label (`MM:SS` or `HH:MM:SS`).
  String get pattern => switch (this) {
    ChapterTimestampFormat.mmss => 'MM:SS',
    ChapterTimestampFormat.hhmmss => 'HH:MM:SS',
  };
}

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$');
final _placeholderPattern = RegExp(r'\{\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*\}\}');

const _maxTextChars = 32768;
const _maxUrlChars = 4096;
const _maxChapters = 10000;
const _maxTracks = 10000;
const _maxTags = 128;
const _maxIssues = 10000;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw PublishMetadataException(
    PublishMetadataCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw PublishMetadataException(
    PublishMetadataCodes.invalidStructure,
    path: field,
    message: 'expected an integer, got $value',
  );
}

int? _asIntOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asInt(value, field: field);
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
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
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
      path: field,
      message: 'missing boolean',
    );
  }
  if (value is bool) return value;
  throw PublishMetadataException(
    PublishMetadataCodes.invalidStructure,
    path: field,
    message: 'expected a boolean, got $value',
  );
}

List<String> _asStringList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw PublishMetadataException(
          PublishMetadataCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw PublishMetadataException(
          PublishMetadataCodes.invalidStructure,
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
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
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
  throw PublishMetadataException(
    PublishMetadataCodes.invalidStructure,
    path: field,
    message: 'unknown value "$value"',
  );
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegativeInt(int value, {required String field}) {
  if (value < 0) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidRange,
      path: field,
      message: '$field must be >= 0, got $value',
    );
  }
}

void _validatePositiveInt(int value, {required String field}) {
  if (value < 1) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidRange,
      path: field,
      message: '$field must be >= 1, got $value',
    );
  }
}

void _validateText(String value, {required String field, int? maxChars}) {
  final limit = maxChars ?? _maxTextChars;
  if (value.contains('\u0000') || value.length > limit) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidStructure,
      path: field,
      message: '$field contains NUL or exceeds $limit characters',
    );
  }
}

void _validateResourceLimit(int count, int max, {required String field}) {
  if (count > max) {
    throw PublishMetadataException(
      PublishMetadataCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $max',
    );
  }
}

PublishIssueSeverity _parseSeverity(Object? value, {required String field}) {
  return _parseEnum(
    value,
    values: PublishIssueSeverity.values,
    field: field,
  );
}

MusicLicenseType _parseLicenseType(Object? value, {required String field}) {
  if (value == null) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidLicense,
      path: field,
      message: 'missing license type',
    );
  }
  final raw = (value is String ? value : value.toString()).trim();
  if (raw.isEmpty) {
    throw PublishMetadataException(
      PublishMetadataCodes.invalidLicense,
      path: field,
      message: 'missing license type',
    );
  }
  for (final item in MusicLicenseType.values) {
    if (item.name == raw || item.displayName == raw) return item;
  }
  final normalized = raw.toLowerCase().replaceAll(RegExp(r'[\s_]+'), '-');
  switch (normalized) {
    case 'ccby':
    case 'cc-by':
    case 'cc-by-4.0':
    case 'cc-by-sa':
      return MusicLicenseType.ccBy;
    case 'royaltyfree':
    case 'royalty-free':
      return MusicLicenseType.royaltyFree;
    case 'commerciallicense':
    case 'commercial-license':
    case 'commercial':
      return MusicLicenseType.commercialLicense;
  }
  throw PublishMetadataException(
    PublishMetadataCodes.invalidLicense,
    path: field,
    message: 'unknown license type "$value"',
  );
}

/// Whether chapter / credit timestamps should use `HH:MM:SS`.
///
/// True when [totalDurationMs] or any value in [timestampsMs] is at least
/// one hour ([publishHourDurationMs]).
bool usesHourTimestampFormat({
  int? totalDurationMs,
  Iterable<int> timestampsMs = const [],
}) {
  if (totalDurationMs != null && totalDurationMs >= publishHourDurationMs) {
    return true;
  }
  for (final value in timestampsMs) {
    final abs = value < 0 ? -value : value;
    if (abs >= publishHourDurationMs) return true;
  }
  return false;
}

/// Formats [milliseconds] as zero-padded `MM:SS` or `HH:MM:SS`.
///
/// Sub-second remainder is truncated toward zero. Negative values keep a
/// leading minus sign so invalid markers stay inspectable.
String formatPublishTimestamp(int milliseconds, {required bool useHours}) {
  final negative = milliseconds < 0;
  final ms = negative ? -milliseconds : milliseconds;
  final totalSeconds = ms ~/ 1000;
  final seconds = totalSeconds % 60;
  final totalMinutes = totalSeconds ~/ 60;
  final hours = totalMinutes ~/ 60;
  final minutes = useHours ? totalMinutes % 60 : totalMinutes;
  String two(int n) => n.toString().padLeft(2, '0');
  final core = useHours
      ? '${two(hours)}:${two(minutes)}:${two(seconds)}'
      : '${two(minutes)}:${two(seconds)}';
  return negative ? '-$core' : core;
}

/// Formats a closed-open time range as `MM:SS-MM:SS` or `HH:MM:SS-HH:MM:SS`.
String formatPublishTimestampRange(
  int startMs,
  int endMs, {
  required bool useHours,
}) =>
    '${formatPublishTimestamp(startMs, useHours: useHours)}-'
    '${formatPublishTimestamp(endMs, useHours: useHours)}';

/// One-pass `{{variable}}` substitution. Unknown placeholders are left intact.
String renderPublishTemplate(
  String template,
  Map<String, String> variables,
) {
  if (template.isEmpty || !_placeholderPattern.hasMatch(template)) {
    return template;
  }
  return template.replaceAllMapped(_placeholderPattern, (match) {
    final key = match.group(1)!;
    if (variables.containsKey(key)) return variables[key]!;
    final lower = key.toLowerCase();
    for (final entry in variables.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value;
    }
    return match.group(0)!;
  });
}

/// Unique unresolved `{{variable}}` names, in first-seen order.
List<String> unresolvedPublishPlaceholders(String text) {
  final seen = <String>{};
  final names = <String>[];
  for (final match in _placeholderPattern.allMatches(text)) {
    final name = match.group(1)!;
    if (seen.add(name)) names.add(name);
  }
  return List.unmodifiable(names);
}

String _truncateChars(String value, int maxChars) {
  if (maxChars < 0) return '';
  if (value.length <= maxChars) return value;
  return value.substring(0, maxChars);
}
