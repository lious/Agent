/// Client review comment markers and resolution workflow
/// (Increment 21.03).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`. Integer arithmetic saturates at the JS-safe integer
/// maximum `(1 << 53) - 1` and never uses `1 << 63` or int64 max literals.
///
/// This module is independent of the Increment 14.04 offline review-comment
/// engine (`src/review/`). Public names are chosen so both libraries can be
/// exported together without collisions.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'review_comment_models.dart';
part 'review_comment_store.dart';
part 'review_packet_exporter.dart';

/// Schema id written into client review sessions (Increment 21.03).
const String clientReviewSessionSchemaVersion = 'studio.clientReviewSession.v1';

/// Schema id written into client review comments (Increment 21.03).
const String clientReviewCommentSchemaVersion = 'studio.clientReviewComment.v1';

/// Schema id written into client review packets (Increment 21.03).
const String clientReviewPacketSchemaVersion = 'studio.clientReviewPacket.v1';

/// Default clustering window (milliseconds) for unresolved comment conflicts.
const int clientReviewDefaultClusterWindowMs = 1000;

/// Threshold at which exported timecodes switch from `MM:SS.mmm` to
/// `HH:MM:SS.mmm`.
const int clientReviewHourDurationMs = 3600000;

/// Maximum integer used for range / arithmetic saturation (JS-safe, 53-bit).
const int clientReviewMaxSafeInt = (1 << 53) - 1;

/// Stable error codes for the client-review workflow engine.
abstract final class ClientReviewCodes {
  static const invalidId = 'CLIENT_REVIEW_INVALID_ID';
  static const invalidStructure = 'CLIENT_REVIEW_INVALID_STRUCTURE';
  static const invalidRange = 'CLIENT_REVIEW_INVALID_RANGE';
  static const invalidType = 'CLIENT_REVIEW_INVALID_TYPE';
  static const invalidStatus = 'CLIENT_REVIEW_INVALID_STATUS';
  static const invalidSeverity = 'CLIENT_REVIEW_INVALID_SEVERITY';
  static const illegalTransition = 'CLIENT_REVIEW_ILLEGAL_TRANSITION';
  static const duplicateId = 'CLIENT_REVIEW_DUPLICATE_ID';
  static const notFound = 'CLIENT_REVIEW_NOT_FOUND';
  static const resourceLimit = 'CLIENT_REVIEW_RESOURCE_LIMIT';
  static const sessionMismatch = 'CLIENT_REVIEW_SESSION_MISMATCH';
}

/// Deterministic client-review failure with a stable [code].
final class ClientReviewException implements Exception {
  const ClientReviewException(this.code, {this.path = '', this.message = ''});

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

/// Severity of a [ReviewComment].
///
/// JSON wire names: `blocker`, `should_fix`, `nit`, `praise`.
enum ReviewSeverity {
  blocker,
  shouldFix,
  nit,
  praise;

  /// Wire name written into JSON and Markdown exports.
  String toJson() => switch (this) {
    ReviewSeverity.blocker => 'blocker',
    ReviewSeverity.shouldFix => 'should_fix',
    ReviewSeverity.nit => 'nit',
    ReviewSeverity.praise => 'praise',
  };

  /// Upper-snake label used in Markdown headings.
  String get displayLabel => switch (this) {
    ReviewSeverity.blocker => 'BLOCKER',
    ReviewSeverity.shouldFix => 'SHOULD_FIX',
    ReviewSeverity.nit => 'NIT',
    ReviewSeverity.praise => 'PRAISE',
  };

  /// Parse a wire name (snake_case, camelCase, or common aliases).
  static ReviewSeverity fromJson(Object? value, {String field = 'severity'}) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'blocker' => ReviewSeverity.blocker,
      'shouldfix' || 'should_fix' => ReviewSeverity.shouldFix,
      'nit' => ReviewSeverity.nit,
      'praise' => ReviewSeverity.praise,
      _ => throw ClientReviewException(
        ClientReviewCodes.invalidSeverity,
        path: field,
        message: 'unknown severity "$raw"',
      ),
    };
  }
}

/// Lifecycle of a [ReviewComment].
///
/// JSON wire names: `open`, `in_progress`, `resolved`, `wontfix`.
enum ReviewStatus {
  open,
  inProgress,
  resolved,
  wontFix;

  /// `open` and `inProgress` are still outstanding.
  bool get isUnresolved =>
      this == ReviewStatus.open || this == ReviewStatus.inProgress;

  /// `resolved` and `wontFix` are closed.
  bool get isClosed => !isUnresolved;

  /// Wire name written into JSON and Markdown exports.
  String toJson() => switch (this) {
    ReviewStatus.open => 'open',
    ReviewStatus.inProgress => 'in_progress',
    ReviewStatus.resolved => 'resolved',
    ReviewStatus.wontFix => 'wontfix',
  };

  /// Upper-snake label used in Markdown headings.
  String get displayLabel => switch (this) {
    ReviewStatus.open => 'OPEN',
    ReviewStatus.inProgress => 'IN_PROGRESS',
    ReviewStatus.resolved => 'RESOLVED',
    ReviewStatus.wontFix => 'WONTFIX',
  };

  /// Parse a wire name (snake_case, camelCase, or common aliases).
  static ReviewStatus fromJson(Object? value, {String field = 'status'}) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'open' => ReviewStatus.open,
      'inprogress' || 'in_progress' => ReviewStatus.inProgress,
      'resolved' => ReviewStatus.resolved,
      'wontfix' || 'wont_fix' || "won't_fix" => ReviewStatus.wontFix,
      _ => throw ClientReviewException(
        ClientReviewCodes.invalidStatus,
        path: field,
        message: 'unknown status "$raw"',
      ),
    };
  }
}

/// High-level state of a [ReviewSession].
enum ReviewSessionStatus {
  open,
  closed;

  String toJson() => name;

  static ReviewSessionStatus fromJson(
    Object? value, {
    String field = 'status',
  }) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'open' => ReviewSessionStatus.open,
      'closed' => ReviewSessionStatus.closed,
      _ => throw ClientReviewException(
        ClientReviewCodes.invalidStatus,
        path: field,
        message: 'unknown session status "$raw"',
      ),
    };
  }
}

/// Resolution action recorded on a [ReviewResolutionEvent].
///
/// JSON wire names: `resolve`, `reopen`, `wontfix`, `start_progress`.
enum ReviewResolutionAction {
  resolve,
  reopen,
  wontFix,
  startProgress;

  String toJson() => switch (this) {
    ReviewResolutionAction.resolve => 'resolve',
    ReviewResolutionAction.reopen => 'reopen',
    ReviewResolutionAction.wontFix => 'wontfix',
    ReviewResolutionAction.startProgress => 'start_progress',
  };

  /// Target status applied by this action.
  ReviewStatus get targetStatus => switch (this) {
    ReviewResolutionAction.resolve => ReviewStatus.resolved,
    ReviewResolutionAction.reopen => ReviewStatus.open,
    ReviewResolutionAction.wontFix => ReviewStatus.wontFix,
    ReviewResolutionAction.startProgress => ReviewStatus.inProgress,
  };

  static ReviewResolutionAction fromJson(
    Object? value, {
    String field = 'action',
  }) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'resolve' => ReviewResolutionAction.resolve,
      'reopen' => ReviewResolutionAction.reopen,
      'wontfix' || 'wont_fix' || "won't_fix" => ReviewResolutionAction.wontFix,
      'startprogress' ||
      'start_progress' => ReviewResolutionAction.startProgress,
      _ => throw ClientReviewException(
        ClientReviewCodes.invalidType,
        path: field,
        message: 'unknown resolution action "$raw"',
      ),
    };
  }

  /// Whether a transition from [from] via this action is legal.
  ///
  /// Allowed edges:
  /// - `open` → `inProgress` (`startProgress`), `resolved`, `wontFix`
  /// - `inProgress` → `resolved`, `wontFix`
  /// - `resolved` / `wontFix` → `open` (`reopen`)
  ///
  /// Same-status no-ops (for example resolving an already resolved comment)
  /// are rejected.
  bool isLegalFrom(ReviewStatus from) {
    final to = targetStatus;
    if (from == to) return false;
    switch (this) {
      case ReviewResolutionAction.startProgress:
        return from == ReviewStatus.open;
      case ReviewResolutionAction.resolve:
      case ReviewResolutionAction.wontFix:
        return from.isUnresolved;
      case ReviewResolutionAction.reopen:
        return from.isClosed;
    }
  }
}

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$');

const _maxTextChars = 32768;
const _maxComments = 10000;
const _maxReplies = 1000;
const _maxAttachments = 64;
const _maxEvents = 10000;
const _maxClusters = 10000;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw ClientReviewException(
    ClientReviewCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ClientReviewException(
      ClientReviewCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw ClientReviewException(
        ClientReviewCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw ClientReviewException(
    ClientReviewCodes.invalidStructure,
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
    throw ClientReviewException(
      ClientReviewCodes.invalidStructure,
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

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ClientReviewException(
      ClientReviewCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw ClientReviewException(
          ClientReviewCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

List<String> _asStringList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ClientReviewException(
      ClientReviewCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw ClientReviewException(
          ClientReviewCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw ClientReviewException(
      ClientReviewCodes.invalidId,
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
    throw ClientReviewException(
      ClientReviewCodes.invalidRange,
      path: field,
      message: '$field must be >= 0, got $value',
    );
  }
}

void _validateText(String value, {required String field, int? maxChars}) {
  final limit = maxChars ?? _maxTextChars;
  if (value.contains('\u0000') || value.length > limit) {
    throw ClientReviewException(
      ClientReviewCodes.invalidStructure,
      path: field,
      message: '$field contains NUL or exceeds $limit characters',
    );
  }
}

void _validateNonEmptyText(
  String value, {
  required String field,
  int? maxChars,
}) {
  _validateText(value, field: field, maxChars: maxChars);
  if (value.trim().isEmpty) {
    throw ClientReviewException(
      ClientReviewCodes.invalidStructure,
      path: field,
      message: '$field must not be empty',
    );
  }
}

void _validateResourceLimit(int count, int max, {required String field}) {
  if (count > max) {
    throw ClientReviewException(
      ClientReviewCodes.resourceLimit,
      path: field,
      message: '$field exceeds the limit of $max',
    );
  }
}

void _validateUniqueIds(Iterable<String> ids, {required String field}) {
  final seen = <String>{};
  for (final id in ids) {
    if (!seen.add(id)) {
      throw ClientReviewException(
        ClientReviewCodes.duplicateId,
        path: field,
        message: 'duplicate id "$id"',
      );
    }
  }
}

int _saturatingAdd(int a, int b) {
  if (a <= 0) {
    return b < 0
        ? 0
        : (b > clientReviewMaxSafeInt ? clientReviewMaxSafeInt : b);
  }
  if (b <= 0) {
    return a > clientReviewMaxSafeInt ? clientReviewMaxSafeInt : a;
  }
  final remaining = clientReviewMaxSafeInt - a;
  if (b > remaining) return clientReviewMaxSafeInt;
  return a + b;
}

int _absDiff(int a, int b) => a >= b ? a - b : b - a;

String _two(int value) => value.toString().padLeft(2, '0');

String _three(int value) => value.toString().padLeft(3, '0');

/// Format [timeMs] as a unified client-review timecode.
///
/// When [useHours] is true the spelling is `HH:MM:SS.mmm`; otherwise
/// `MM:SS.mmm`. Hours are at least two digits and grow without wrapping.
String formatClientReviewTimecode(int timeMs, {required bool useHours}) {
  _validateNonNegativeInt(timeMs, field: 'timeMs');
  final millis = timeMs % 1000;
  var seconds = timeMs ~/ 1000;
  final ss = seconds % 60;
  seconds ~/= 60;
  final mm = useHours ? seconds % 60 : seconds;
  final hh = useHours ? seconds ~/ 60 : 0;
  final suffix = '${_two(mm)}:${_two(ss)}.${_three(millis)}';
  if (useHours) return '${_two(hh)}:$suffix';
  return suffix;
}

/// Whether exported packet / Markdown timecodes should use the hour form.
bool clientReviewUsesHourTimecode({
  int? programDurationMs,
  Iterable<ReviewComment> comments = const [],
}) {
  if (programDurationMs != null &&
      programDurationMs >= clientReviewHourDurationMs) {
    return true;
  }
  for (final comment in comments) {
    if (comment.startMs >= clientReviewHourDurationMs ||
        comment.resolvedEndMs >= clientReviewHourDurationMs) {
      return true;
    }
  }
  return false;
}

int _compareComments(ReviewComment a, ReviewComment b) {
  final start = a.startMs.compareTo(b.startMs);
  if (start != 0) return start;
  final end = a.resolvedEndMs.compareTo(b.resolvedEndMs);
  if (end != 0) return end;
  return a.commentId.compareTo(b.commentId);
}

int _compareReplies(ReviewReply a, ReviewReply b) {
  final created = a.createdAtEpochMs.compareTo(b.createdAtEpochMs);
  if (created != 0) return created;
  return a.replyId.compareTo(b.replyId);
}

int _compareEvents(ReviewResolutionEvent a, ReviewResolutionEvent b) {
  final acted = a.actedAtEpochMs.compareTo(b.actedAtEpochMs);
  if (acted != 0) return acted;
  final comment = a.commentId.compareTo(b.commentId);
  if (comment != 0) return comment;
  return a.eventId.compareTo(b.eventId);
}

int _compareClusters(ReviewConflictCluster a, ReviewConflictCluster b) {
  final start = a.startMs.compareTo(b.startMs);
  if (start != 0) return start;
  final end = a.endMs.compareTo(b.endMs);
  if (end != 0) return end;
  return a.clusterId.compareTo(b.clusterId);
}

List<ReviewComment> _sortedComments(Iterable<ReviewComment> comments) {
  final list = List<ReviewComment>.of(comments);
  list.sort(_compareComments);
  return List.unmodifiable(list);
}

List<ReviewReply> _sortedReplies(Iterable<ReviewReply> replies) {
  final list = List<ReviewReply>.of(replies);
  list.sort(_compareReplies);
  return List.unmodifiable(list);
}

List<ReviewResolutionEvent> _sortedEvents(
  Iterable<ReviewResolutionEvent> events,
) {
  final list = List<ReviewResolutionEvent>.of(events);
  list.sort(_compareEvents);
  return List.unmodifiable(list);
}

bool _keywordMatches(ReviewComment comment, String? keyword) {
  if (keyword == null) return true;
  final needle = keyword.trim().toLowerCase();
  if (needle.isEmpty) return true;
  if (comment.body.toLowerCase().contains(needle)) return true;
  for (final reply in comment.replies) {
    if (reply.body.toLowerCase().contains(needle)) return true;
  }
  return false;
}

bool _intersectsRange(ReviewComment comment, int? fromMs, int? toMs) {
  if (fromMs == null && toMs == null) return true;
  final qStart = fromMs ?? 0;
  final qEnd = toMs ?? clientReviewMaxSafeInt;
  return comment.startMs <= qEnd && qStart <= comment.resolvedEndMs;
}

/// Whether two unresolved comments form a conflict under [clusterWindowMs].
///
/// Point comments (including `endMs == startMs`) cluster when their starts
/// are at most [clusterWindowMs] apart. Range comments cluster when their
/// intervals inclusively intersect. A point and a range cluster when the
/// point falls inside the range or within [clusterWindowMs] of it.
bool commentsConflict(
  ReviewComment a,
  ReviewComment b, {
  int clusterWindowMs = clientReviewDefaultClusterWindowMs,
}) {
  _validateNonNegativeInt(clusterWindowMs, field: 'clusterWindowMs');
  final aPoint = a.isPoint;
  final bPoint = b.isPoint;
  if (aPoint && bPoint) {
    return _absDiff(a.startMs, b.startMs) <= clusterWindowMs;
  }
  if (a.startMs <= b.resolvedEndMs && b.startMs <= a.resolvedEndMs) {
    return true;
  }
  if (aPoint != bPoint) {
    final point = aPoint ? a.startMs : b.startMs;
    final rangeStart = aPoint ? b.startMs : a.startMs;
    final rangeEnd = aPoint ? b.resolvedEndMs : a.resolvedEndMs;
    if (point < rangeStart) return (rangeStart - point) <= clusterWindowMs;
    if (point > rangeEnd) return (point - rangeEnd) <= clusterWindowMs;
    return true;
  }
  return false;
}
