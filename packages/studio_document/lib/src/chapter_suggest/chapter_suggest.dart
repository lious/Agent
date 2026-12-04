/// Auto chapter-suggestion planner (Increment 23.03).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Integer arithmetic
/// saturates at the JS-safe integer maximum `(1 << 53) - 1` and never
/// uses `1 << 63` or int64 max literals.
///
/// This module only *suggests* chapter marks. It does not replace the
/// Increment 18.04 chapter export / platform-copy suite in
/// `src/publish_metadata/`, and it must not modify that directory.
/// Suggested marks are [TimelineChapterMarker] values that can be
/// handed directly to [ChapterTimestampBuilder].
///
/// Minimum chapter duration and count are the existing publish
/// constants [publishMinChapterDurationMs] (10 seconds / 10000 ms) and
/// [publishMinChapterCount] (3), referenced from that module rather
/// than forked.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import '../publish_metadata/publish_metadata.dart';

part 'chapter_suggest_models.dart';
part 'chapter_suggest_planner.dart';

/// Schema id written into chapter-suggestion plans (Increment 23.03).
const String chapterSuggestSchemaVersion = 'studio.chapterSuggest.v1';

/// Maximum integer used for range / arithmetic saturation (JS-safe, 53-bit).
const int chapterSuggestMaxSafeInt = (1 << 53) - 1;

/// YouTube / generic minimum chapter count.
///
/// Same value as [publishMinChapterCount] (Increment 18.04).
const int chapterSuggestMinChapterCount = publishMinChapterCount;

/// YouTube / generic minimum chapter duration in milliseconds.
///
/// Same value as [publishMinChapterDurationMs] (Increment 18.04,
/// 10 seconds / 10000 ms).
const int chapterSuggestMinDurationMs = publishMinChapterDurationMs;

/// Built-in chapter-suggestion preset identifiers.
abstract final class ChapterSuggestPresetIds {
  static const youtubeGeneric = 'youtube_generic';
  static const podcastEpisode = 'podcast_episode';
  static const tutorialSections = 'tutorial_sections';
  static const highlightDerived = 'highlight_derived';

  /// All built-in preset identifiers, in stable declaration order.
  static const List<String> all = [
    youtubeGeneric,
    podcastEpisode,
    tutorialSections,
    highlightDerived,
  ];
}

/// Stable error / diagnostic codes for the chapter-suggestion planner.
abstract final class ChapterSuggestCodes {
  static const insufficientStructureCues = 'insufficientStructureCues';
  static const tooFewChapters = 'tooFewChapters';
  static const cannotStartAtZero = 'cannotStartAtZero';
  static const invalidProgramDuration = 'invalidProgramDuration';
  static const invalidTimeRange = 'invalidTimeRange';
  static const unorderedTimecodes = 'unorderedTimecodes';
  static const unknownPreset = 'unknownPreset';
  static const invalidStructure = 'invalidStructure';
  static const resourceLimit = 'resourceLimit';
  static const relaxedMinDuration = 'relaxedMinDuration';
  static const cuePastProgramEnd = 'cuePastProgramEnd';
  static const titleTruncated = 'titleTruncated';
}

/// Deterministic chapter-suggestion failure with a stable [code].
final class ChapterSuggestException implements Exception {
  const ChapterSuggestException(this.code, {this.path = '', this.message = ''});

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

/// Severity of a non-throwing [ChapterSuggestDiagnostic].
enum ChapterSuggestSeverity { error, warning, info }

/// Built-in preset specification: soft spacing plus which cues to prefer.
final class ChapterSuggestPreset {
  const ChapterSuggestPreset({
    required this.id,
    required this.label,
    required this.preferredMinDurationMs,
    required this.minPauseDurationMs,
    required this.captionGroupGapMs,
    required this.includePauses,
    required this.includeCaptions,
    required this.includeHighlights,
  });

  final String id;
  final String label;

  /// Soft minimum chapter duration; always >= [chapterSuggestMinDurationMs].
  final int preferredMinDurationMs;

  /// Pauses shorter than this are ignored as cut candidates.
  final int minPauseDurationMs;

  /// Caption gap that starts a new tutorial / topic group.
  final int captionGroupGapMs;

  final bool includePauses;
  final bool includeCaptions;
  final bool includeHighlights;

  /// Built-in presets, in [ChapterSuggestPresetIds.all] order.
  static const List<ChapterSuggestPreset> builtIns = [
    ChapterSuggestPreset(
      id: ChapterSuggestPresetIds.youtubeGeneric,
      label: 'YouTube generic chapters',
      preferredMinDurationMs: 20000,
      minPauseDurationMs: 1500,
      captionGroupGapMs: 8000,
      includePauses: true,
      includeCaptions: true,
      includeHighlights: true,
    ),
    ChapterSuggestPreset(
      id: ChapterSuggestPresetIds.podcastEpisode,
      label: 'Podcast episode chapters',
      preferredMinDurationMs: 30000,
      minPauseDurationMs: 2000,
      captionGroupGapMs: 15000,
      includePauses: true,
      includeCaptions: true,
      includeHighlights: true,
    ),
    ChapterSuggestPreset(
      id: ChapterSuggestPresetIds.tutorialSections,
      label: 'Tutorial section chapters',
      preferredMinDurationMs: 20000,
      minPauseDurationMs: 3000,
      captionGroupGapMs: 5000,
      includePauses: true,
      includeCaptions: true,
      includeHighlights: true,
    ),
    ChapterSuggestPreset(
      id: ChapterSuggestPresetIds.highlightDerived,
      label: 'Highlight-derived chapters',
      preferredMinDurationMs: 15000,
      minPauseDurationMs: 1500,
      captionGroupGapMs: 8000,
      includePauses: false,
      includeCaptions: false,
      includeHighlights: true,
    ),
  ];

  /// Look up a built-in preset by [id], or `null` if unknown.
  static ChapterSuggestPreset? tryById(String id) {
    for (final preset in builtIns) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'captionGroupGapMs': captionGroupGapMs,
    'id': id,
    'includeCaptions': includeCaptions,
    'includeHighlights': includeHighlights,
    'includePauses': includePauses,
    'label': label,
    'minPauseDurationMs': minPauseDurationMs,
    'preferredMinDurationMs': preferredMinDurationMs,
  };
}

const _maxTextChars = 32768;
const _maxTitleChars = 80;
const _maxCues = 10000;
const _maxDiagnostics = 10000;

/// Window after a chapter start in which a caption may supply its title.
const _titleWindowMs = 1500;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ChapterSuggestException(
      ChapterSuggestCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw ChapterSuggestException(
        ChapterSuggestCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw ChapterSuggestException(
    ChapterSuggestCodes.invalidStructure,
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
    throw ChapterSuggestException(
      ChapterSuggestCodes.invalidStructure,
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
    throw ChapterSuggestException(
      ChapterSuggestCodes.invalidStructure,
      path: field,
      message: 'missing boolean',
    );
  }
  if (value is bool) return value;
  throw ChapterSuggestException(
    ChapterSuggestCodes.invalidStructure,
    path: field,
    message: 'expected a boolean, got $value',
  );
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ChapterSuggestException(
      ChapterSuggestCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw ChapterSuggestException(
          ChapterSuggestCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

void _validateText(String value, {required String field, int? maxChars}) {
  final limit = maxChars ?? _maxTextChars;
  if (value.contains('\u0000') || value.length > limit) {
    throw ChapterSuggestException(
      ChapterSuggestCodes.invalidStructure,
      path: field,
      message: '$field contains NUL or exceeds $limit characters',
    );
  }
}

void _validateResourceLimit(int count, int max, {required String field}) {
  if (count > max) {
    throw ChapterSuggestException(
      ChapterSuggestCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $max',
    );
  }
}

int _saturate(int value) {
  if (value > chapterSuggestMaxSafeInt) return chapterSuggestMaxSafeInt;
  if (value < 0) return 0;
  return value;
}

ChapterSuggestSeverity _parseSeverity(Object? value, {required String field}) {
  final raw = _asString(value, field: field).trim().toLowerCase();
  return switch (raw) {
    'error' => ChapterSuggestSeverity.error,
    'warning' => ChapterSuggestSeverity.warning,
    'info' => ChapterSuggestSeverity.info,
    _ => throw ChapterSuggestException(
      ChapterSuggestCodes.invalidStructure,
      path: field,
      message: 'unknown severity "$value"',
    ),
  };
}
