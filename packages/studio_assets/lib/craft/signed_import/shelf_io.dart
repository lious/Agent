/// DEV directory SkillShelf. Not a production library or FTS path.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'shelf.dart';
import 'strict_json.dart';

final _safeId = RegExp(r'^[A-Za-z0-9_-]+$');

final class DirectorySkillShelf implements SkillShelf {
  DirectorySkillShelf(this.root) {
    Directory(root).createSync(recursive: true);
  }

  final String root;

  File _meta(String id) => File('$root/$id.json');
  File _env(String id) => File('$root/$id.envelope');

  void _assertId(String id) {
    requireThat(_safeId.hasMatch(id), 'PATH', 'installId');
  }

  SkillShelfRecord _read(String id) {
    _assertId(id);
    final meta = jsonDecode(_meta(id).readAsStringSync()) as Map;
    requireThat(
      meta.keys.toSet().containsAll({
        'installId',
        'envelopeSha256',
        'payloadHash',
        'contentHash',
        'permissionDiffHash',
        'namespace',
        'policyEpoch',
        'trustState',
        'skillId',
        'version',
      }),
      'SCHEMA',
      'shelf',
    );
    final bytes = _env(id).readAsBytesSync();
    requireThat(digest(bytes) == meta['envelopeSha256'], 'HASH', 'envelope');
    return SkillShelfRecord(
      installId: meta['installId'] as String,
      envelopeSha256: meta['envelopeSha256'] as String,
      payloadHash: meta['payloadHash'] as String,
      contentHash: meta['contentHash'] as String,
      permissionDiffHash: meta['permissionDiffHash'] as String,
      namespace: Map<String, Object?>.from(meta['namespace'] as Map),
      policyEpoch: meta['policyEpoch'] as int,
      trustState: meta['trustState'] as String,
      skillId: meta['skillId'] as String,
      version: meta['version'] as String,
    );
  }

  @override
  void put(SkillShelfRecord record, Uint8List envelopeBytes) {
    _assertId(record.installId);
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
    _env(record.installId).writeAsBytesSync(envelopeBytes, flush: true);
    _meta(record.installId).writeAsStringSync(
      jsonEncode({
        'installId': record.installId,
        'envelopeSha256': record.envelopeSha256,
        'payloadHash': record.payloadHash,
        'contentHash': record.contentHash,
        'permissionDiffHash': record.permissionDiffHash,
        'namespace': record.namespace,
        'policyEpoch': record.policyEpoch,
        'trustState': record.trustState,
        'skillId': record.skillId,
        'version': record.version,
      }),
      flush: true,
    );
  }

  @override
  SkillShelfRecord? findByInstallId(String installId) {
    if (!_safeId.hasMatch(installId) || !_meta(installId).existsSync()) {
      return null;
    }
    return _read(installId);
  }

  @override
  SkillShelfRecord? findByContentHash(String contentHash) {
    for (final record in list()) {
      if (record.contentHash == contentHash) return record;
    }
    return null;
  }

  @override
  SkillShelfRecord? findByEnvelopeSha256(String envelopeSha256) {
    for (final record in list()) {
      if (record.envelopeSha256 == envelopeSha256) return record;
    }
    return null;
  }

  @override
  Uint8List? envelopeBytes(String installId) {
    if (!_safeId.hasMatch(installId) || !_env(installId).existsSync()) {
      return null;
    }
    final bytes = _env(installId).readAsBytesSync();
    final record = _read(installId);
    requireThat(digest(bytes) == record.envelopeSha256, 'HASH', 'envelope');
    return Uint8List.fromList(bytes);
  }

  @override
  List<SkillShelfRecord> list() {
    final records = <SkillShelfRecord>[];
    final dir = Directory(root);
    if (!dir.existsSync()) return const [];
    for (final entity in dir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      final id = entity.uri.pathSegments.last.replaceAll('.json', '');
      if (!_safeId.hasMatch(id)) continue;
      try {
        records.add(_read(id));
      } on StudioException {
        // Corrupt records are dropped from list; explicit reads still fail closed.
      }
    }
    return List.unmodifiable(records);
  }
}
