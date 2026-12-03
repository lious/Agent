/// Multi-user offline review comments and timecode review checklists
/// (Increment 14.04, Frame.io-style).
///
/// Web-safe: this library does not import `dart:io`.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'review_models.dart';
part 'review_checklist_manager.dart';

/// Schema id written into review-checklist documents (Increment 14.04).
const String reviewCommentsSchemaVersion = 'studio.reviewComments.v1';

/// Stable error codes for the review-comment engine.
abstract final class ReviewCommentsCodes {
  static const invalidId = 'REVIEW_INVALID_ID';
  static const invalidTime = 'REVIEW_INVALID_TIME';
  static const invalidRange = 'REVIEW_INVALID_RANGE';
  static const invalidCoordinate = 'REVIEW_INVALID_COORDINATE';
  static const invalidStatus = 'REVIEW_INVALID_STATUS';
  static const illegalTransition = 'REVIEW_ILLEGAL_TRANSITION';
  static const duplicateId = 'REVIEW_DUPLICATE_ID';
  static const invalidStructure = 'REVIEW_INVALID_STRUCTURE';
  static const invalidFps = 'REVIEW_INVALID_FPS';
  static const notFound = 'REVIEW_NOT_FOUND';
}

/// Deterministic review-comment failure with a stable [code].
final class ReviewCommentsException implements Exception {
  const ReviewCommentsException(this.code, {this.path = '', this.message = ''});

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

/// Format [timeMs] as SMPTE non-drop-frame `HH:MM:SS:FF` at integer [fps].
///
/// Frame index is `floor(timeMs * fps / 1000)`. Hours are at least two digits
/// and grow without wrapping if the value exceeds 99 hours.
String formatReviewTimecode(int timeMs, int fps) {
  _validateFps(fps);
  if (timeMs < 0) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidTime,
      path: 'timeMs',
      message: 'timeMs must be >= 0',
    );
  }
  return formatReviewTimecodeFromFrames((timeMs * fps) ~/ 1000, fps);
}

/// Format a 0-based frame index as SMPTE non-drop-frame `HH:MM:SS:FF`.
String formatReviewTimecodeFromFrames(int frames, int fps) {
  _validateFps(fps);
  if (frames < 0) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidTime,
      path: 'frames',
      message: 'frames must be >= 0',
    );
  }
  final ff = frames % fps;
  var seconds = frames ~/ fps;
  final ss = seconds % 60;
  seconds ~/= 60;
  final mm = seconds % 60;
  final hh = seconds ~/ 60;
  return '${_two(hh)}:${_two(mm)}:${_two(ss)}:${_two(ff)}';
}

/// Convert [timeMs] to a 0-based frame index at integer [fps].
int reviewTimeMsToFrames(int timeMs, int fps) {
  _validateFps(fps);
  if (timeMs < 0) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidTime,
      path: 'timeMs',
      message: 'timeMs must be >= 0',
    );
  }
  return (timeMs * fps) ~/ 1000;
}

String _two(int value) => value.toString().padLeft(2, '0');

String _three(int value) => value.toString().padLeft(3, '0');

void _validateFps(int fps, {String field = 'fps'}) {
  if (fps < 1 || fps > 240) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidFps,
      path: field,
      message: 'fps must be an integer in 1..240, got $fps',
    );
  }
}

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw ReviewCommentsException(
    ReviewCommentsCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw ReviewCommentsException(
        ReviewCommentsCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw ReviewCommentsException(
    ReviewCommentsCodes.invalidStructure,
    path: field,
    message: 'expected an integer, got $value',
  );
}

int? _asIntOrNull(Object? value, {required String field}) {
  if (value == null) return null;
  return _asInt(value, field: field);
}

double _asDouble(Object? value, {required String field}) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  if (value is String && value.trim().isNotEmpty) {
    return double.parse(value.trim());
  }
  throw ReviewCommentsException(
    ReviewCommentsCodes.invalidStructure,
    path: field,
    message: 'expected a number, got $value',
  );
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidStructure,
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

Map<String, Object?> _asMetadata(Object? value, String field) {
  if (value == null) return const {};
  if (value is Map) return _freezeJsonMap(_asStringKeyed(value));
  throw ReviewCommentsException(
    ReviewCommentsCodes.invalidStructure,
    path: field,
    message: 'expected a metadata object, got $value',
  );
}

Map<String, Object?> _freezeJsonMap(Map<String, Object?> value) {
  if (value.isEmpty) return const {};
  return Map.unmodifiable(
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>,
  );
}

List<String> _asStringList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidStructure,
      path: field,
      message: 'expected a list of strings',
    );
  }
  return List.unmodifiable([
    for (final item in value)
      if (item is String)
        item
      else
        throw ReviewCommentsException(
          ReviewCommentsCodes.invalidStructure,
          path: field,
          message: 'entries must be strings, got $item',
        ),
  ]);
}

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw ReviewCommentsException(
          ReviewCommentsCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegative(int value, {required String field}) {
  if (value < 0) {
    throw ReviewCommentsException(
      ReviewCommentsCodes.invalidTime,
      path: field,
      message: '$field must be >= 0',
    );
  }
}

void _validateUniqueIds(Iterable<String> ids, {required String scope}) {
  final seen = <String>{};
  for (final id in ids) {
    if (!seen.add(id)) {
      throw ReviewCommentsException(
        ReviewCommentsCodes.duplicateId,
        path: '$scope/$id',
        message: 'duplicate id "$id"',
      );
    }
  }
}

/// RFC 4180 CSV field encoding: quote when the value contains a comma,
/// double quote, CR or LF, and double any embedded quotes.
String encodeCsvField(Object? value) {
  final text = value == null ? '' : value.toString();
  if (text.contains(',') ||
      text.contains('"') ||
      text.contains('\n') ||
      text.contains('\r')) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

String _flattenEdlText(String value) =>
    value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
