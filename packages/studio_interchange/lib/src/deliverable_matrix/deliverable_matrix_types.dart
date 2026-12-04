/// Enumerations, filter rules, and diagnostic records for the
/// multi-deliverable variant matrix planner.
/// Web-safe: this library does not import the dart IO library.
library;

import 'deliverable_matrix_json.dart';
import 'deliverable_matrix_validate.dart';

/// Default filename template used when a spec does not override one.
const String kDefaultDeliverableNamingTemplate =
    '{project}_{aspect}_{locale}_{mix}_{date}.{ext}';

/// Stable catalog placeholders used by built-in matrix presets.
const String kCatalogProjectName = 'sample_project';
const String kCatalogDeliveryDate = '2026-01-01';
const double kCatalogDurationSeconds = 60.0;
const int kCatalogSourceWidth = 1920;
const int kCatalogSourceHeight = 1080;
const double kCatalogSourceFps = 30.0;
const String kCatalogVersionTag = 'v1';

/// Muxing overhead applied to MP4 deliveries, as a fraction of media bytes.
const double kMp4MuxingOverheadRatio = 0.018;

/// Muxing overhead applied to MOV deliveries, as a fraction of media bytes.
const double kMovMuxingOverheadRatio = 0.015;

/// Reference pixel count (1080p) used by the render-time model.
const double kDeliverableReferencePixels = 1920.0 * 1080.0;

/// Reference frame rate used by the render-time model.
const double kDeliverableReferenceFps = 30.0;

/// Extra render cost for burned-in subtitles.
const double kBurnedInRenderOverhead = 0.20;

/// Extra render cost for a review watermark burn-in.
const double kWatermarkRenderOverhead = 0.08;

/// Extra render cost for muxing a soft / sidecar subtitle track.
const double kSoftSidecarRenderOverhead = 0.02;

/// Aspect-ratio families supported by the matrix.
enum DeliverableAspectRatio {
  widescreen16x9('16:9', '16x9', '16:9 Widescreen'),
  vertical9x16('9:16', '9x16', '9:16 Vertical'),
  square1x1('1:1', '1x1', '1:1 Square'),
  portrait4x5('4:5', '4x5', '4:5 Portrait');

  const DeliverableAspectRatio(this.id, this.fileToken, this.displayName);

  /// Wire identifier (`16:9`, `9:16`, `1:1`, `4:5`).
  final String id;

  /// Filename-safe token (`16x9`, `9x16`, `1x1`, `4x5`).
  final String fileToken;

  /// Human-readable label used in Markdown summaries.
  final String displayName;

  /// True when this family is a vertical or tight-portrait social crop.
  bool get isVerticalSocial =>
      this == DeliverableAspectRatio.vertical9x16 ||
      this == DeliverableAspectRatio.portrait4x5;

  /// Numeric target width / height used for crop detection.
  double get numericRatio {
    switch (this) {
      case DeliverableAspectRatio.widescreen16x9:
        return 16 / 9;
      case DeliverableAspectRatio.vertical9x16:
        return 9 / 16;
      case DeliverableAspectRatio.square1x1:
        return 1 / 1;
      case DeliverableAspectRatio.portrait4x5:
        return 4 / 5;
    }
  }

  static DeliverableAspectRatio fromId(
    String id, {
    String name = 'aspectRatio',
  }) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown deliverable aspect ratio');
  }

  static DeliverableAspectRatio fromJson(
    Object? json, {
    String path = 'aspectRatio',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown aspect ratio "$id"');
  }
}

/// How subtitles are (or are not) carried on a deliverable.
enum DeliverableSubtitleMode {
  burnedIn('burned_in', 'Burned-in'),
  softSidecar('soft_sidecar', 'Soft sidecar'),
  cleanFeed('clean_feed', 'Clean feed');

  const DeliverableSubtitleMode(this.id, this.displayName);

  final String id;
  final String displayName;

  bool get isCleanFeed => this == DeliverableSubtitleMode.cleanFeed;

  bool get isBurnedIn => this == DeliverableSubtitleMode.burnedIn;

  bool get carriesSubtitles => this != DeliverableSubtitleMode.cleanFeed;

  static DeliverableSubtitleMode fromId(
    String id, {
    String name = 'subtitleMode',
  }) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown deliverable subtitle mode');
  }

  static DeliverableSubtitleMode fromJson(
    Object? json, {
    String path = 'subtitleMode',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown subtitle mode "$id"');
  }
}

/// Audio stem / mix variants produced by the matrix.
enum DeliverableAudioMix {
  fullMix('full_mix', 'Full mix'),
  meOnly('me_only', 'M&E only');

  const DeliverableAudioMix(this.id, this.displayName);

  final String id;
  final String displayName;

  bool get isMeOnly => this == DeliverableAudioMix.meOnly;

  static DeliverableAudioMix fromId(String id, {String name = 'audioMix'}) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown deliverable audio mix');
  }

  static DeliverableAudioMix fromJson(
    Object? json, {
    String path = 'audioMix',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown audio mix "$id"');
  }
}

/// Watermark treatment for a deliverable.
enum DeliverableWatermarkMode {
  none('none', 'No watermark'),
  review('review', 'Review watermark');

  const DeliverableWatermarkMode(this.id, this.displayName);

  final String id;
  final String displayName;

  bool get isReview => this == DeliverableWatermarkMode.review;

  static DeliverableWatermarkMode fromId(
    String id, {
    String name = 'watermark',
  }) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown deliverable watermark mode');
  }

  static DeliverableWatermarkMode fromJson(
    Object? json, {
    String path = 'watermark',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown watermark mode "$id"');
  }
}

/// Output file extension / container hint.
enum DeliverableOutputExtension {
  mp4('mp4', 'MP4', kMp4MuxingOverheadRatio),
  mov('mov', 'MOV', kMovMuxingOverheadRatio);

  const DeliverableOutputExtension(
    this.id,
    this.displayName,
    this.muxingOverheadRatio,
  );

  final String id;
  final String displayName;

  /// Typical container muxing overhead as a fraction of media bytes.
  final double muxingOverheadRatio;

  static DeliverableOutputExtension fromId(String id, {String name = 'ext'}) {
    final normalized = requireNonEmptyString(id, name).toLowerCase();
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown deliverable output extension');
  }

  static DeliverableOutputExtension fromJson(
    Object? json, {
    String path = 'ext',
  }) {
    final id = requireJsonString(json, path).toLowerCase();
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown output extension "$id"');
  }
}

/// Named combination filters applied after the Cartesian product.
enum DeliverableFilterRule {
  excludeCleanFeedWithWatermark(
    'exclude_clean_feed_with_watermark',
    'Exclude clean-feed variants that carry a review watermark',
  ),
  excludeMeOnlyWithSubtitles(
    'exclude_me_only_with_subtitles',
    'Exclude M&E (me_only) variants that still carry subtitles',
  ),
  excludeNonCleanWithoutWatermark(
    'exclude_non_clean_without_watermark',
    'Exclude non-clean-feed variants that have no watermark',
  );

  const DeliverableFilterRule(this.id, this.displayName);

  final String id;
  final String displayName;

  /// True when this rule should drop the given combination.
  bool rejects({
    required DeliverableSubtitleMode subtitleMode,
    required DeliverableAudioMix audioMix,
    required DeliverableWatermarkMode watermark,
  }) {
    switch (this) {
      case DeliverableFilterRule.excludeCleanFeedWithWatermark:
        return subtitleMode.isCleanFeed && watermark.isReview;
      case DeliverableFilterRule.excludeMeOnlyWithSubtitles:
        return audioMix.isMeOnly && subtitleMode.carriesSubtitles;
      case DeliverableFilterRule.excludeNonCleanWithoutWatermark:
        return subtitleMode.carriesSubtitles && !watermark.isReview;
    }
  }

  static DeliverableFilterRule fromId(String id, {String name = 'filterRule'}) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown deliverable filter rule');
  }

  static DeliverableFilterRule fromJson(
    Object? json, {
    String path = 'filterRule',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown filter rule "$id"');
  }
}

/// Finding severity. `blocker` prevents batch dispatch, `warning` is
/// recorded without blocking, and `info` is informational only.
enum DeliverableMatrixIssueSeverity {
  info(0, 'INFO'),
  warning(1, 'WARNING'),
  blocker(2, 'BLOCKER');

  const DeliverableMatrixIssueSeverity(this.rank, this.label);

  /// Numeric rank used for descending severity sorts.
  final int rank;

  /// Uppercase label used in Markdown reports.
  final String label;
}

/// Diagnostic categories emitted by [DeliverableMatrixPlanner].
enum DeliverableMatrixIssueCategory {
  filenameCollision('filename_collision', 'Filename collision'),
  illegalPath('illegal_path', 'Illegal path'),
  safeZone('safe_zone', 'Safe zone'),
  metadata('metadata', 'Required metadata'),
  matrix('matrix', 'Matrix');

  const DeliverableMatrixIssueCategory(this.id, this.displayName);

  final String id;
  final String displayName;

  static DeliverableMatrixIssueCategory fromId(
    String id, {
    String name = 'category',
  }) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(
      id,
      name,
      'unknown deliverable matrix issue category',
    );
  }

  static DeliverableMatrixIssueCategory fromJson(
    Object? json, {
    String path = 'category',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown issue category "$id"');
  }
}

/// Stable finding codes emitted by [DeliverableMatrixPlanner].
abstract final class DeliverableMatrixIssueCode {
  static const filenameCollision = 'FILENAME_COLLISION';
  static const illegalPathCharacter = 'ILLEGAL_PATH_CHARACTER';
  static const reservedDeviceName = 'RESERVED_DEVICE_NAME';
  static const safeZoneUnverified = 'SAFE_ZONE_UNVERIFIED';
  static const burnedSubtitleVerticalHud = 'BURNED_SUBTITLE_VERTICAL_HUD';
  static const missingProjectName = 'MISSING_PROJECT_NAME';
  static const missingDeliveryDate = 'MISSING_DELIVERY_DATE';
  static const missingVersionTag = 'MISSING_VERSION_TAG';
  static const missingClientName = 'MISSING_CLIENT_NAME';
  static const unknownLocale = 'UNKNOWN_LOCALE';
  static const cleanFeedWithWatermark = 'CLEAN_FEED_WITH_WATERMARK';
  static const emptyMatrix = 'EMPTY_MATRIX';
  static const filteredCombinations = 'FILTERED_COMBINATIONS';
}

/// One deterministic matrix diagnostic, optionally tied to one or more
/// expanded variants.
final class DeliverableMatrixIssue {
  factory DeliverableMatrixIssue({
    required String issueId,
    required String code,
    required DeliverableMatrixIssueCategory category,
    required DeliverableMatrixIssueSeverity severity,
    required String message,
    required String remediation,
    List<String>? relatedVariantKeys,
    List<String>? relatedFileNames,
  }) {
    final keys = _canonicalizeStringList(
      relatedVariantKeys ?? const <String>[],
      'relatedVariantKeys',
    );
    final names = _canonicalizeStringList(
      relatedFileNames ?? const <String>[],
      'relatedFileNames',
    );
    return DeliverableMatrixIssue._(
      issueId: requireNonEmptyString(issueId, 'issueId'),
      code: requireNonEmptyString(code, 'code'),
      category: category,
      severity: severity,
      message: requireNonEmptyString(message, 'message'),
      remediation: requireNonEmptyString(remediation, 'remediation'),
      relatedVariantKeys: keys,
      relatedFileNames: names,
    );
  }

  const DeliverableMatrixIssue._({
    required this.issueId,
    required this.code,
    required this.category,
    required this.severity,
    required this.message,
    required this.remediation,
    required this.relatedVariantKeys,
    required this.relatedFileNames,
  });

  final String issueId;
  final String code;
  final DeliverableMatrixIssueCategory category;
  final DeliverableMatrixIssueSeverity severity;
  final String message;
  final String remediation;
  final List<String> relatedVariantKeys;
  final List<String> relatedFileNames;

  factory DeliverableMatrixIssue.fromJson(
    Object? json, {
    String path = 'issue',
  }) {
    final map = asJsonMap(json, path);
    return DeliverableMatrixIssue(
      issueId: requireJsonString(map['issueId'], '$path.issueId'),
      code: requireJsonString(map['code'], '$path.code'),
      category: DeliverableMatrixIssueCategory.fromJson(
        map['category'],
        path: '$path.category',
      ),
      severity: _severityFromJson(map['severity'], '$path.severity'),
      message: requireJsonString(map['message'], '$path.message'),
      remediation: requireJsonString(map['remediation'], '$path.remediation'),
      relatedVariantKeys: [
        for (final item in requireJsonList(
          map['relatedVariantKeys'],
          '$path.relatedVariantKeys',
        ))
          requireJsonString(item, '$path.relatedVariantKeys[]'),
      ],
      relatedFileNames: [
        for (final item in requireJsonList(
          map['relatedFileNames'],
          '$path.relatedFileNames',
        ))
          requireJsonString(item, '$path.relatedFileNames[]'),
      ],
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'category': category.id,
    'code': code,
    'issueId': issueId,
    'message': message,
    'relatedFileNames': relatedFileNames,
    'relatedVariantKeys': relatedVariantKeys,
    'remediation': remediation,
    'severity': severity.name,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is DeliverableMatrixIssue &&
      other.issueId == issueId &&
      other.code == code &&
      other.category == category &&
      other.severity == severity &&
      other.message == message &&
      other.remediation == remediation &&
      listEquals(other.relatedVariantKeys, relatedVariantKeys) &&
      listEquals(other.relatedFileNames, relatedFileNames);

  @override
  int get hashCode => Object.hash(
    issueId,
    code,
    category,
    severity,
    message,
    remediation,
    Object.hashAll(relatedVariantKeys),
    Object.hashAll(relatedFileNames),
  );
}

DeliverableMatrixIssueSeverity _severityFromJson(Object? json, String path) {
  final id = requireJsonString(json, path);
  for (final value in DeliverableMatrixIssueSeverity.values) {
    if (value.name == id) {
      return value;
    }
  }
  throwInvalidJson(path, expected: 'unknown issue severity "$id"');
}

List<String> _canonicalizeStringList(List<String> values, String name) {
  final unique = <String>{};
  for (final value in values) {
    unique.add(requireNonEmptyString(value, name));
  }
  final ordered = unique.toList()..sort();
  return List.unmodifiable(ordered);
}

/// Compare issues by descending severity, then code, then issue id.
int compareDeliverableMatrixIssues(
  DeliverableMatrixIssue a,
  DeliverableMatrixIssue b,
) {
  final severity = b.severity.rank.compareTo(a.severity.rank);
  if (severity != 0) {
    return severity;
  }
  final code = a.code.compareTo(b.code);
  if (code != 0) {
    return code;
  }
  return a.issueId.compareTo(b.issueId);
}
