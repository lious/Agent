/// Opt-in SkillShelf interface. Not a production library, FTS index, or
/// ProjectDocument writer. No dart:io here so Web import may compile.
library;

import 'dart:typed_data';

import 'strict_json.dart';

final class SkillShelfRecord {
  SkillShelfRecord({
    required this.installId,
    required this.envelopeSha256,
    required this.payloadHash,
    required this.contentHash,
    required this.permissionDiffHash,
    required this.namespace,
    required this.policyEpoch,
    required this.trustState,
    required this.skillId,
    required this.version,
  }) {
    requireThat(trustState == 'verified', 'INSTALL_REFUSED', 'trustState');
    requireThat(
      namespace.keys.toSet().containsAll({'appId', 'tenantId', 'workspaceId'}),
      'SCOPE',
      'namespace',
    );
  }

  final String installId,
      envelopeSha256,
      payloadHash,
      contentHash,
      permissionDiffHash,
      trustState,
      skillId,
      version;
  final int policyEpoch;
  final Map<String, Object?> namespace;
  bool get executionAuthority => false;
  int get documentWrites => 0;
  bool get privilegeEnlarged => false;
}

/// Portable shelf contract. A memory implementation is sufficient for
/// interface tests; directory durability lives in shelf_io.dart.
abstract class SkillShelf {
  void put(SkillShelfRecord record, Uint8List envelopeBytes);
  SkillShelfRecord? findByInstallId(String installId);
  SkillShelfRecord? findByContentHash(String contentHash);
  SkillShelfRecord? findByEnvelopeSha256(String envelopeSha256);
  Uint8List? envelopeBytes(String installId);
  List<SkillShelfRecord> list();
}

final class MemorySkillShelf implements SkillShelf {
  final _records = <String, SkillShelfRecord>{};
  final _bytes = <String, Uint8List>{};

  @override
  void put(SkillShelfRecord record, Uint8List envelopeBytes) {
    requireThat(
      digest(envelopeBytes) == record.envelopeSha256,
      'HASH',
      'envelope',
    );
    final existing = findByEnvelopeSha256(record.envelopeSha256);
    if (existing != null) {
      requireThat(
        existing.contentHash == record.contentHash &&
            existing.payloadHash == record.payloadHash,
        'HASH',
        'contentHash',
      );
      return;
    }
    final conflict = findByContentHash(record.contentHash);
    requireThat(conflict == null, 'HASH', 'contentHash');
    _records[record.installId] = record;
    _bytes[record.installId] = Uint8List.fromList(envelopeBytes);
  }

  @override
  SkillShelfRecord? findByInstallId(String installId) => _records[installId];

  @override
  SkillShelfRecord? findByContentHash(String contentHash) {
    for (final record in _records.values) {
      if (record.contentHash == contentHash) return record;
    }
    return null;
  }

  @override
  SkillShelfRecord? findByEnvelopeSha256(String envelopeSha256) {
    for (final record in _records.values) {
      if (record.envelopeSha256 == envelopeSha256) return record;
    }
    return null;
  }

  @override
  Uint8List? envelopeBytes(String installId) {
    final bytes = _bytes[installId];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  List<SkillShelfRecord> list() => List.unmodifiable(_records.values);
}
