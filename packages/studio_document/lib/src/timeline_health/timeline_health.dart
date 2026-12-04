/// Timeline health diagnostics and conflict auto-fix planner
/// (Increment 20.03).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`. Integer arithmetic saturates at the JS-safe integer
/// maximum `(1 << 53) - 1` and never uses `1 << 63` or int64 max literals.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'timeline_health_models.dart';
part 'timeline_health_analyzer.dart';
part 'timeline_auto_fix_planner.dart';

/// Schema id written into timeline health snapshots (Increment 20.03).
const String timelineHealthSnapshotSchemaVersion =
    'studio.timelineHealthSnapshot.v1';

/// Schema id written into timeline health configs (Increment 20.03).
const String timelineHealthConfigSchemaVersion =
    'studio.timelineHealthConfig.v1';

/// Schema id written into timeline health reports (Increment 20.03).
const String timelineHealthReportSchemaVersion =
    'studio.timelineHealthReport.v1';

/// Default micro-gap threshold in milliseconds (exclusive upper bound).
const int timelineHealthDefaultMicroGapThresholdMs = 100;

/// Default health-score penalty applied for each `error` issue.
const int timelineHealthDefaultErrorPenalty = 25;

/// Default health-score penalty applied for each `warning` issue.
const int timelineHealthDefaultWarningPenalty = 8;

/// Default health-score penalty applied for each `info` issue.
const int timelineHealthDefaultInfoPenalty = 2;

/// Scores strictly below this value (or any `error`) are graded `critical`.
const int timelineHealthNeedsAttentionMinScore = 60;

/// Maximum integer used for deduction arithmetic (JS-safe, 53-bit).
const int timelineHealthMaxSafeInt = (1 << 53) - 1;

/// Stable error / diagnostic codes for the timeline-health engine.
abstract final class TimelineHealthCodes {
  static const invalidId = 'TIMELINE_HEALTH_INVALID_ID';
  static const invalidStructure = 'TIMELINE_HEALTH_INVALID_STRUCTURE';
  static const invalidRange = 'TIMELINE_HEALTH_INVALID_RANGE';
  static const invalidType = 'TIMELINE_HEALTH_INVALID_TYPE';
  static const duplicateId = 'TIMELINE_HEALTH_DUPLICATE_ID';
  static const resourceLimit = 'TIMELINE_HEALTH_RESOURCE_LIMIT';

  static const microGap = 'microGap';
  static const clipOverlap = 'clipOverlap';
  static const nonPositiveClipDuration = 'nonPositiveClipDuration';
  static const offlineAsset = 'offlineAsset';
  static const sourceOutOfBounds = 'sourceOutOfBounds';
  static const missingAssetRef = 'missingAssetRef';
  static const captionOverlap = 'captionOverlap';
  static const emptyCaption = 'emptyCaption';
  static const captionExceedsProgramEnd = 'captionExceedsProgramEnd';
  static const orphanKeyframe = 'orphanKeyframe';
  static const emptyTrack = 'emptyTrack';
  static const mutedTrack = 'mutedTrack';
  static const orphanAsset = 'orphanAsset';

  static const snapCloseMicroGap = 'snapCloseMicroGap';
  static const pruneOrphanKeyframe = 'pruneOrphanKeyframe';
  static const clampKeyframeToClip = 'clampKeyframeToClip';
  static const trimCaptionToProgramEnd = 'trimCaptionToProgramEnd';
  static const removeEmptyCaption = 'removeEmptyCaption';
  static const removeEmptyTrack = 'removeEmptyTrack';
}

/// Track kinds accepted by a [TimelineHealthTrack].
enum TimelineHealthTrackKind { video, audio, subtitle }

/// Diagnostic severity for a [TimelineHealthIssue].
enum TimelineHealthSeverity { error, warning, info }

/// Issue category covering one of the six health checks.
enum TimelineHealthCategory {
  microGap,
  clipConflict,
  mediaReference,
  caption,
  orphanKeyframe,
  trackOrAsset,
}

/// Overall grade derived from score and error count.
enum TimelineHealthGrade { healthy, needsAttention, critical }

/// Kind of a lossless, reversible [TimelineFixAction].
enum TimelineFixActionKind {
  snapCloseMicroGap,
  pruneOrphanKeyframe,
  clampKeyframeToClip,
  trimCaptionToProgramEnd,
  removeEmptyCaption,
  removeEmptyTrack,
}

/// Strategy used to close a micro-gap.
enum TimelineMicroGapFixStrategy { extendPrevious, shiftNext }

/// Deterministic timeline-health failure with a stable [code].
final class TimelineHealthException implements Exception {
  const TimelineHealthException(this.code, {this.path = '', this.message = ''});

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

const _maxTextChars = 4096;
const _maxEntries = 10000;
const _maxRelatedIds = 64;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw TimelineHealthException(
    TimelineHealthCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw TimelineHealthException(
        TimelineHealthCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw TimelineHealthException(
    TimelineHealthCodes.invalidStructure,
    path: field,
    message: 'expected an integer, got $value',
  );
}

int? _asIntOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asInt(value, field: field);
}

bool _asBool(Object? value, {bool? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
      path: field,
      message: 'missing boolean',
    );
  }
  if (value is bool) return value;
  throw TimelineHealthException(
    TimelineHealthCodes.invalidStructure,
    path: field,
    message: 'expected a boolean, got $value',
  );
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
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
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw TimelineHealthException(
          TimelineHealthCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw TimelineHealthException(
          TimelineHealthCodes.invalidStructure,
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
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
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
  throw TimelineHealthException(
    TimelineHealthCodes.invalidType,
    path: field,
    message: 'unknown value "$value"',
  );
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw TimelineHealthException(
      TimelineHealthCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateOptionalId(String? value, {required String field}) {
  if (value == null || value.isEmpty) return;
  _validateId(value, field: field);
}

void _validateNonNegativeInt(int value, {required String field}) {
  if (value < 0) {
    throw TimelineHealthException(
      TimelineHealthCodes.invalidRange,
      path: field,
      message: '$field must be >= 0, got $value',
    );
  }
}

void _validateText(String value, {required String field, int? maxChars}) {
  final limit = maxChars ?? _maxTextChars;
  if (value.contains('\u0000') || value.length > limit) {
    throw TimelineHealthException(
      TimelineHealthCodes.invalidStructure,
      path: field,
      message: '$field contains NUL or exceeds $limit characters',
    );
  }
}

void _validateResourceLimit(int count, int max, {required String field}) {
  if (count > max) {
    throw TimelineHealthException(
      TimelineHealthCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $max',
    );
  }
}

void _validateUniqueIds(Iterable<String> ids, {required String field}) {
  final seen = <String>{};
  for (final id in ids) {
    if (!seen.add(id)) {
      throw TimelineHealthException(
        TimelineHealthCodes.duplicateId,
        path: field,
        message: 'duplicate id "$id"',
      );
    }
  }
}

/// Emit a whole number as [int] so JCS stays stable for integer values.
Object? _jsonPrimitive(Object? value) {
  if (value == null) return null;
  if (value is bool || value is String || value is int) return value;
  if (value is double) {
    if (value.isFinite && value == value.roundToDouble()) {
      return value.round();
    }
    return value;
  }
  throw TimelineHealthException(
    TimelineHealthCodes.invalidType,
    path: 'value',
    message: 'unsupported primitive $value',
  );
}

Object? _asPrimitive(Object? value, {required String field}) {
  if (value == null) return null;
  if (value is bool || value is String || value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite) {
      throw TimelineHealthException(
        TimelineHealthCodes.invalidType,
        path: field,
        message: 'value must be a finite number',
      );
    }
    if (value == value.roundToDouble()) return value.round();
    return value.toDouble();
  }
  throw TimelineHealthException(
    TimelineHealthCodes.invalidType,
    path: field,
    message: 'expected a JSON primitive, got $value',
  );
}

int _saturatingAdd(int a, int b) {
  if (a <= 0) {
    return b < 0
        ? 0
        : (b > timelineHealthMaxSafeInt ? timelineHealthMaxSafeInt : b);
  }
  if (b <= 0) {
    return a > timelineHealthMaxSafeInt ? timelineHealthMaxSafeInt : a;
  }
  final remaining = timelineHealthMaxSafeInt - a;
  if (b > remaining) return timelineHealthMaxSafeInt;
  return a + b;
}

int _saturatingMul(int a, int b) {
  if (a <= 0 || b <= 0) return 0;
  if (a > timelineHealthMaxSafeInt ~/ b) return timelineHealthMaxSafeInt;
  final product = a * b;
  return product > timelineHealthMaxSafeInt
      ? timelineHealthMaxSafeInt
      : product;
}

int _clampInt(int value, int min, int max) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

int _severityRank(TimelineHealthSeverity severity) {
  switch (severity) {
    case TimelineHealthSeverity.error:
      return 0;
    case TimelineHealthSeverity.warning:
      return 1;
    case TimelineHealthSeverity.info:
      return 2;
  }
}

int _compareIssues(TimelineHealthIssue a, TimelineHealthIssue b) {
  final severity = _severityRank(a.severity)
      .compareTo(_severityRank(b.severity));
  if (severity != 0) return severity;
  final aStart = a.startMs ?? 0;
  final bStart = b.startMs ?? 0;
  final start = aStart.compareTo(bStart);
  if (start != 0) return start;
  final category = a.category.index.compareTo(b.category.index);
  if (category != 0) return category;
  final code = a.code.compareTo(b.code);
  if (code != 0) return code;
  return a.issueId.compareTo(b.issueId);
}

/// Configurable analyzer / planner options.
final class TimelineHealthConfig {
  TimelineHealthConfig({
    this.microGapThresholdMs = timelineHealthDefaultMicroGapThresholdMs,
    this.errorPenalty = timelineHealthDefaultErrorPenalty,
    this.warningPenalty = timelineHealthDefaultWarningPenalty,
    this.infoPenalty = timelineHealthDefaultInfoPenalty,
    this.autoFixLockedTracks = false,
    this.protectUserEditedCaptions = true,
  }) {
    _validateNonNegativeInt(microGapThresholdMs, field: 'microGapThresholdMs');
    _validateNonNegativeInt(errorPenalty, field: 'errorPenalty');
    _validateNonNegativeInt(warningPenalty, field: 'warningPenalty');
    _validateNonNegativeInt(infoPenalty, field: 'infoPenalty');
  }

  factory TimelineHealthConfig.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthConfig(
      microGapThresholdMs: _asInt(
        map['microGapThresholdMs'],
        defaultValue: timelineHealthDefaultMicroGapThresholdMs,
        field: 'microGapThresholdMs',
      ),
      errorPenalty: _asInt(
        map['errorPenalty'],
        defaultValue: timelineHealthDefaultErrorPenalty,
        field: 'errorPenalty',
      ),
      warningPenalty: _asInt(
        map['warningPenalty'],
        defaultValue: timelineHealthDefaultWarningPenalty,
        field: 'warningPenalty',
      ),
      infoPenalty: _asInt(
        map['infoPenalty'],
        defaultValue: timelineHealthDefaultInfoPenalty,
        field: 'infoPenalty',
      ),
      autoFixLockedTracks: _asBool(
        map['autoFixLockedTracks'],
        defaultValue: false,
        field: 'autoFixLockedTracks',
      ),
      protectUserEditedCaptions: _asBool(
        map['protectUserEditedCaptions'],
        defaultValue: true,
        field: 'protectUserEditedCaptions',
      ),
    );
  }

  /// Exclusive upper bound (ms) for a warning-level micro-gap.
  final int microGapThresholdMs;

  /// Points deducted per `error` issue.
  final int errorPenalty;

  /// Points deducted per `warning` issue.
  final int warningPenalty;

  /// Points deducted per `info` issue.
  final int infoPenalty;

  /// When true, auto-fix actions may target locked tracks.
  final bool autoFixLockedTracks;

  /// When true, user-edited captions are not auto-trimmed or removed.
  final bool protectUserEditedCaptions;

  static final TimelineHealthConfig defaults = TimelineHealthConfig();

  Map<String, Object?> toJson() => {
    'autoFixLockedTracks': autoFixLockedTracks,
    'errorPenalty': errorPenalty,
    'infoPenalty': infoPenalty,
    'microGapThresholdMs': microGapThresholdMs,
    'protectUserEditedCaptions': protectUserEditedCaptions,
    'schemaVersion': timelineHealthConfigSchemaVersion,
    'warningPenalty': warningPenalty,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthConfig && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
