/// Multi-locale subtitle tracks, translation-glossary compliance, and
/// batched SRT / WebVTT / ASS export (Increment 15.04).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Unbounded intervals use
/// nullable `int?`.
library;

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import '../../bilingual_subtitles.dart';

part 'locale_models.dart';
part 'translation_glossary.dart';
part 'locale_timing_auditor.dart';

/// Schema id written into multi-locale subtitle documents (Increment 15.04).
const String multilocaleSubtitleSchemaVersion =
    'studio.multilocaleSubtitles.v1';

/// Stable error / rule codes for the multi-locale subtitle engine.
abstract final class MultilocaleSubtitleCodes {
  static const invalidId = 'MULTILOCALE_INVALID_ID';
  static const invalidLocale = 'MULTILOCALE_INVALID_LOCALE';
  static const invalidTime = 'MULTILOCALE_INVALID_TIME';
  static const invalidStructure = 'MULTILOCALE_INVALID_STRUCTURE';
  static const invalidStatus = 'MULTILOCALE_INVALID_STATUS';
  static const invalidGlossary = 'MULTILOCALE_INVALID_GLOSSARY';
  static const invalidRules = 'MULTILOCALE_INVALID_RULES';
  static const duplicateId = 'MULTILOCALE_DUPLICATE_ID';
  static const resourceLimit = 'MULTILOCALE_RESOURCE_LIMIT';
  static const cueLocked = 'MULTILOCALE_CUE_LOCKED';
  static const notFound = 'MULTILOCALE_NOT_FOUND';

  static const timeReversed = 'MULTILOCALE_TIME_REVERSED';
  static const zeroDuration = 'MULTILOCALE_ZERO_DURATION';
  static const overlap = 'MULTILOCALE_CUE_OVERLAP';
  static const cpsExceeded = 'MULTILOCALE_CPS_EXCEEDED';
  static const lineCharsExceeded = 'MULTILOCALE_LINE_CHARS_EXCEEDED';
  static const maxLinesExceeded = 'MULTILOCALE_MAX_LINES_EXCEEDED';
  static const dwellTooShort = 'MULTILOCALE_DWELL_TOO_SHORT';
  static const dwellTooLong = 'MULTILOCALE_DWELL_TOO_LONG';

  static const missingTargetTranslation = 'GLOSSARY_MISSING_TARGET';
  static const doNotTranslateNotPreserved = 'GLOSSARY_DO_NOT_TRANSLATE';
}

/// Deterministic multi-locale subtitle failure with a stable [code].
final class MultilocaleSubtitleException implements Exception {
  const MultilocaleSubtitleException(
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

final _idPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$');

/// RFC 5646 / BCP-47 language tag, with a conservative structural check.
final _bcp47Pattern = RegExp(r'^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$');

const _maxCuesPerTrack = 10000;
const _maxGlossaryEntries = 10000;
const _maxTextChars = 8192;

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw MultilocaleSubtitleException(
    MultilocaleSubtitleCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) {
    if (value.isNaN || value.isInfinite || value != value.roundToDouble()) {
      throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.invalidStructure,
        path: field,
        message: 'expected an integer, got $value',
      );
    }
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw MultilocaleSubtitleException(
    MultilocaleSubtitleCodes.invalidStructure,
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
  throw MultilocaleSubtitleException(
    MultilocaleSubtitleCodes.invalidStructure,
    path: field,
    message: 'expected a number, got $value',
  );
}

bool _asBool(
  Object? value, {
  required bool defaultValue,
  required String field,
}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  throw MultilocaleSubtitleException(
    MultilocaleSubtitleCodes.invalidStructure,
    path: field,
    message: 'expected a boolean, got $value',
  );
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidStructure,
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

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw MultilocaleSubtitleException(
          MultilocaleSubtitleCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegative(int value, {required String field}) {
  if (value < 0) {
    throw MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidTime,
      path: field,
      message: '$field must be >= 0',
    );
  }
}

void _validateText(String value, {required String field}) {
  if (value.contains('\u0000') || value.length > _maxTextChars) {
    throw MultilocaleSubtitleException(
      MultilocaleSubtitleCodes.invalidStructure,
      path: field,
      message: '$field is empty-illegal or exceeds $_maxTextChars characters',
    );
  }
}

void _validateUniqueIds(Iterable<String> ids, {required String scope}) {
  final seen = <String>{};
  for (final id in ids) {
    if (!seen.add(id)) {
      throw MultilocaleSubtitleException(
        MultilocaleSubtitleCodes.duplicateId,
        path: '$scope/$id',
        message: 'duplicate id "$id"',
      );
    }
  }
}

/// Strip Unicode bidi isolates (U+2066..U+2069) and normalize newlines.
String _visibleText(String text) =>
    BidiIsolates.strip(text.replaceAll('\r\n', '\n').replaceAll('\r', '\n'));

/// Visible character count used for CPS: excludes isolates and newlines.
int _readingCharCount(String text) =>
    _visibleText(text).replaceAll('\n', '').runes.length;

List<String> _visualLines(String text) {
  final visible = _visibleText(text);
  if (visible.isEmpty) return const [''];
  return visible.split('\n');
}

int _lineCharCount(String line) => line.runes.length;

/// Whether [unit] is a CJK typographic cell (Han / kana / hangul / FW).
bool _isCjkRune(int unit) =>
    (unit >= 0x2E80 && unit <= 0x2EFF) ||
    (unit >= 0x2F00 && unit <= 0x2FDF) ||
    (unit >= 0x3000 && unit <= 0x303F) ||
    (unit >= 0x3040 && unit <= 0x30FF) ||
    (unit >= 0x31F0 && unit <= 0x31FF) ||
    (unit >= 0x3400 && unit <= 0x4DBF) ||
    (unit >= 0x4E00 && unit <= 0x9FFF) ||
    (unit >= 0xA960 && unit <= 0xA97F) ||
    (unit >= 0xAC00 && unit <= 0xD7AF) ||
    (unit >= 0xF900 && unit <= 0xFAFF) ||
    (unit >= 0xFF00 && unit <= 0xFFEF);

/// ASCII / Latin word character for glossary whole-word boundaries.
bool _isLatinWordRune(int unit) =>
    unit == 0x5F ||
    (unit >= 0x30 && unit <= 0x39) ||
    (unit >= 0x41 && unit <= 0x5A) ||
    (unit >= 0x61 && unit <= 0x7A) ||
    (unit >= 0xC0 && unit <= 0x24F) ||
    (unit >= 0x1E00 && unit <= 0x1EFF);

bool _containsCjk(String text) {
  for (final unit in text.runes) {
    if (_isCjkRune(unit)) return true;
  }
  return false;
}

/// Wrap [text] in Unicode bidi isolates for mixed LTR/RTL export safety.
String isolateSubtitleText(String text, {required bool isRtl}) =>
    BidiIsolates.wrapRuns(
      text,
      paragraph: isRtl ? CaptionDirection.rtl : CaptionDirection.ltr,
    );
