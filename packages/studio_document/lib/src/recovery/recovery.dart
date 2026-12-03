import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

part 'project_snapshot_record.dart';
part 'project_snapshot_diff.dart';
part 'crash_recovery_planner.dart';

/// Schema id written into snapshot records, diffs and recovery plans
/// (Increment 13.04).
const String projectSnapshotSchemaVersion = 'studio.projectSnapshot.v1';

/// Stable error / classification codes for the snapshot recovery engine.
abstract final class SnapshotRecoveryCodes {
  static const invalidId = 'SNAPSHOT_INVALID_ID';
  static const invalidTimestamp = 'SNAPSHOT_INVALID_TIMESTAMP';
  static const invalidRevision = 'SNAPSHOT_INVALID_REVISION';
  static const invalidRange = 'SNAPSHOT_INVALID_RANGE';
  static const duplicateId = 'SNAPSHOT_DUPLICATE_ID';
  static const hashMismatch = 'SNAPSHOT_HASH_MISMATCH';
  static const invalidStructure = 'SNAPSHOT_INVALID_STRUCTURE';
  static const journalTruncatedJson = 'JOURNAL_TRUNCATED_JSON';
  static const journalTruncatedPayload = 'JOURNAL_TRUNCATED_PAYLOAD';
  static const journalCorruptedHash = 'JOURNAL_CORRUPTED_HASH';
  static const journalCorruptedStructure = 'JOURNAL_CORRUPTED_STRUCTURE';
  static const journalCorruptedTimestamp = 'JOURNAL_CORRUPTED_TIMESTAMP';
  static const journalCorruptedSequence = 'JOURNAL_CORRUPTED_SEQUENCE';
  static const journalCorruptedSnapshot = 'JOURNAL_CORRUPTED_SNAPSHOT';
  static const noValidRecoveryPoint = 'JOURNAL_NO_VALID_RECOVERY_POINT';
}

/// Deterministic snapshot / journal failure with a stable [code].
final class SnapshotRecoveryException implements Exception {
  const SnapshotRecoveryException(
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

String _hash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

Map<String, Object?> _asStringKeyed(Map<Object?, Object?> json) => {
  for (final entry in json.entries) entry.key.toString(): entry.value,
};

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is Map) return _asStringKeyed(value);
  throw SnapshotRecoveryException(
    SnapshotRecoveryCodes.invalidStructure,
    path: field,
    message: 'expected an object, got $value',
  );
}

int _asInt(Object? value, {int? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw SnapshotRecoveryException(
      SnapshotRecoveryCodes.invalidStructure,
      path: field,
      message: 'missing integer',
    );
  }
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String && value.trim().isNotEmpty) {
    return int.parse(value.trim());
  }
  throw SnapshotRecoveryException(
    SnapshotRecoveryCodes.invalidStructure,
    path: field,
    message: 'expected an integer, got $value',
  );
}

String _asString(Object? value, {String? defaultValue, required String field}) {
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw SnapshotRecoveryException(
      SnapshotRecoveryCodes.invalidStructure,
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

bool _asBool(Object? value, {required bool defaultValue}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true') return true;
    if (normalized == 'false') return false;
  }
  throw SnapshotRecoveryException(
    SnapshotRecoveryCodes.invalidStructure,
    message: 'expected a boolean, got $value',
  );
}

Map<String, Object?> _asMetadata(Object? value, String field) {
  if (value == null) return const {};
  if (value is Map) return _freezeJsonMap(_asStringKeyed(value));
  throw SnapshotRecoveryException(
    SnapshotRecoveryCodes.invalidStructure,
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

List<Map<String, Object?>> _asMapList(Object? value, String field) {
  if (value == null) return const [];
  if (value is! List) {
    throw SnapshotRecoveryException(
      SnapshotRecoveryCodes.invalidStructure,
      path: field,
      message: 'expected a list',
    );
  }
  return [
    for (final item in value)
      if (item is Map)
        _asStringKeyed(item)
      else
        throw SnapshotRecoveryException(
          SnapshotRecoveryCodes.invalidStructure,
          path: field,
          message: 'entries must be objects, got $item',
        ),
  ];
}

void _validateId(String value, {required String field}) {
  if (!_idPattern.hasMatch(value)) {
    throw SnapshotRecoveryException(
      SnapshotRecoveryCodes.invalidId,
      path: field,
      message: 'invalid id "$value"',
    );
  }
}

void _validateNonNegative(
  int value, {
  required String field,
  required String code,
}) {
  if (value < 0) {
    throw SnapshotRecoveryException(
      code,
      path: field,
      message: '$field must be >= 0',
    );
  }
}

void _validateUniqueIds(Iterable<String> ids, {required String scope}) {
  final seen = <String>{};
  for (final id in ids) {
    if (!seen.add(id)) {
      throw SnapshotRecoveryException(
        SnapshotRecoveryCodes.duplicateId,
        path: '$scope/$id',
        message: 'duplicate id "$id"',
      );
    }
  }
}

List<T> _sortedById<T>(Iterable<T> items, String Function(T item) idOf) {
  final list = [...items];
  list.sort((a, b) => idOf(a).compareTo(idOf(b)));
  return List.unmodifiable(list);
}

Object? _cloneJson(Object? value) {
  if (value == null) return null;
  return jsonDecode(jsonEncode(value));
}

bool _jsonEquals(Object? a, Object? b) => canonicalize(a) == canonicalize(b);

List<String> _sortedStrings(Iterable<String> values) {
  final list = [...values];
  list.sort();
  return List.unmodifiable(list);
}
