import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'atomic_file.dart';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart' show Uuid;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

part 'namespace_budget.dart';

/// Created only by the trusted host after an explicit local file selection.
/// Never obtained from an LLM, archive, URL or model tool argument.
final class LocalFileGrant {
  LocalFileGrant.fromUserSelection(this.file);
  LocalFileGrant._managed(this.file);
  final File file;
}

final class ImportedBlob {
  ImportedBlob(this.hash, this.bytes, this.file);
  final String hash;
  final int bytes;
  final File file;
  Map<String, dynamic> toJson({String mime = 'application/octet-stream'}) => {
    'hash': hash,
    'bytes': bytes.toString(),
    'mime': mime,
    'packagePath': 'originals/${hash.substring(7)}',
    'role': 'original',
  };
}

/// Namespace-scoped immutable originals. A completed, hashed staging file is
/// published before its metadata can be placed into a project transaction.
final class BlobStore {
  BlobStore(
    Directory root,
    Namespace namespace, {
    this.maxImportBytes = 1024 * 1024 * 1024,
  }) : directory = Directory(
         p.join(
           root.absolute.path,
           contentHash(namespace.toJson()).substring(7),
           'blobs',
         ),
       ) {
    directory.createSync(recursive: true);
    _checkDirectory();
  }
  String _databaseIdentity(String databasePath) =>
      contentHash({'database': File(databasePath).resolveSymbolicLinksSync()});

  /// Repair requires a namespace known exclusive since its EMPTY creation.
  /// Legacy nonempty namespaces remain usable but cannot silently gain ownership.
  /// Every SDK database user leaves a permanent marker; multiple users block heal.
  void noteDatabaseUsage(String databasePath) {
    _checkDirectory();
    final identity = _databaseIdentity(databasePath);
    final owner = File(p.join(directory.path, '.repair-storage-owner-v1.json'));
    if (FileSystemEntity.typeSync(owner.path, followLinks: false) ==
            FileSystemEntityType.notFound &&
        directory.listSync(followLinks: false).isEmpty) {
      try {
        owner.createSync(exclusive: true);
        owner.writeAsBytesSync(
          utf8.encode(jsonEncode({'version': 1, 'database': identity})),
          flush: true,
        );
        AtomicFilePublisher().syncDirectory(directory);
      } on FileSystemException {
        // Another opener or interrupted creation is NOT proof of ownership.
      }
    }
    final usage = File(
      p.join(directory.path, '.database-user-v1-${identity.substring(7)}.json'),
    );
    if (FileSystemEntity.typeSync(usage.path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      try {
        usage.createSync(exclusive: true);
        usage.writeAsBytesSync(
          utf8.encode(jsonEncode({'version': 1, 'database': identity})),
          flush: true,
        );
        AtomicFilePublisher().syncDirectory(directory);
      } on FileSystemException {
        // Do not alter another opener's marker; repair validates it fail-closed.
      }
    }
  }

  void requireExclusiveRepairDatabase(String databasePath) {
    _checkDirectory();
    final identity = _databaseIdentity(databasePath),
        owner = File(p.join(directory.path, '.repair-storage-owner-v1.json'));
    Map<String, dynamic> read(File file) {
      if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          file.lengthSync() > 4096) {
        throw const StudioException('PROXY_REPAIR_STORAGE_OWNER_UNVERIFIED');
      }
      final value = readStrictJson(file.readAsBytesSync(), maxBytes: 4096);
      if (value is! Map<String, dynamic> ||
          contentHash(value) !=
              contentHash({'version': 1, 'database': identity})) {
        throw const StudioException('PROXY_REPAIR_STORAGE_OWNER_UNVERIFIED');
      }
      return value;
    }

    read(owner);
    final users = directory
        .listSync(followLinks: false)
        .where((e) => p.basename(e.path).startsWith('.database-user-v1-'))
        .toList();
    if (users.length != 1 ||
        p.basename(users.single.path) !=
            '.database-user-v1-${identity.substring(7)}.json') {
      throw const StudioException('PROXY_REPAIR_STORAGE_SHARED');
    }
    read(File(users.single.path));
  }

  static final Map<String, Future<void>> _maintenance = {};

  /// All SDK publishers hold this through SQLite pin commit; GC uses the SAME
  /// stable lock. Do not unlink the lock file or nest this lease.
  Future<T> withMaintenanceLease<T>(Future<T> Function() action) async {
    final key = p.join(
      directory.parent.resolveSymbolicLinksSync(),
      '.cas-maintenance.lock',
    );
    final prior = _maintenance[key] ?? Future<void>.value(),
        done = Completer<void>();
    _maintenance[key] = done.future;
    await prior;
    RandomAccessFile? lock;
    var locked = false;
    try {
      _checkDirectory();
      lock = await File(key).open(mode: FileMode.append);
      await lock.lock(FileLock.blockingExclusive);
      locked = true;
      return await runZoned(action, zoneValues: {_casLeaseZoneKey: key});
    } finally {
      try {
        if (lock != null) {
          try {
            if (locked) await lock.unlock();
          } finally {
            await lock.close();
          }
        }
      } finally {
        done.complete();
        if (identical(_maintenance[key], done.future)) _maintenance.remove(key);
      }
    }
  }

  /// Caller holds maintenance lease AND a SQLite writer/pin-snapshot transaction.
  /// Only canonical unreferenced managed files are deleted; history pins remain.
  Map<String, int> collectUnreferenced(Set<String> retained) {
    _checkDirectory();
    var files = 0, bytes = 0;
    for (final entity in directory.listSync(followLinks: false)) {
      final name = p.basename(entity.path);
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(name) ||
          retained.contains('sha256:$name')) {
        continue;
      }
      if (files >= 1000) break;
      if (FileSystemEntity.typeSync(entity.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const StudioException('CAS_GC_UNSAFE_ENTRY');
      }
      final file = File(entity.path);
      bytes += file.lengthSync();
      file.deleteSync();
      files++;
    }
    for (final e in directory.listSync(followLinks: false)) {
      if (!RegExp(r'^\.preview-proof-v1-[a-f0-9]{64}\.json$')
          .hasMatch(p.basename(e.path))) {
        continue;
      }
      if (FileSystemEntity.typeSync(e.path, followLinks: false) !=
              FileSystemEntityType.file ||
          File(e.path).lengthSync() > 4096) {
        throw const StudioException('PROXY_PROOF_UNSAFE');
      }
      final record = readStrictJson(
        File(e.path).readAsBytesSync(),
        maxBytes: 4096,
      );
      if (record is! Map<String, dynamic> ||
          _proofFile(record).path != e.path) {
        throw const StudioException('PROXY_PROOF_INVALID');
      }
      if (![
        record['sourceHash'],
        record['rgbaHash'],
        record['mapHash'],
      ].every(retained.contains)) {
        bytes += File(e.path).lengthSync();
        File(e.path).deleteSync();
        files++;
      }
      if (files >= 1000) break;
    }
    if (files > 0) AtomicFilePublisher().syncDirectory(directory);
    return {'files': files, 'bytes': bytes};
  }

  // Local trusted-producer cache, never imported from a project/peer. This is
  // NOT a signature against the OS owner; archive hashes alone prove no derivation.
  File _proofFile(Map<String, dynamic> record) => File(
    p.join(
      directory.path,
      '.preview-proof-v1-${contentHash(record).substring(7)}.json',
    ),
  );
  bool hasPreviewProof(Map<String, dynamic> record) {
    final f = _proofFile(record),
        type = FileSystemEntity.typeSync(
          _proofFile(record).path,
          followLinks: false,
        );
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file || f.lengthSync() > 4096) {
      throw const StudioException('PROXY_PROOF_UNSAFE');
    }
    final value = readStrictJson(f.readAsBytesSync(), maxBytes: 4096);
    if (contentHash(value) != contentHash(record)) {
      throw const StudioException('PROXY_PROOF_INVALID');
    }
    return true;
  }

  void markPreviewProof(Map<String, dynamic> record) {
    if (hasPreviewProof(record)) return;
    final stage = File(p.join(directory.path, '.restore-${const Uuid().v7()}'));
    try {
      stage.writeAsBytesSync(utf8.encode(jsonEncode(record)), flush: true);
      AtomicFilePublisher().publish(stage, _proofFile(record));
    } finally {
      if (stage.existsSync()) stage.deleteSync();
    }
  }

  /// Caller MUST hold the namespace maintenance lease. Only this version's
  /// canonical file names are owned; never recurse or follow links.
  Future<ImportedBlob> importDerivedStage(File stage, String expectedHash) {
    if (p.normalize(stage.absolute.parent.path) !=
            p.normalize(directory.absolute.path) ||
        !RegExp(r'^\.proxy-v1-[0-9a-f-]{36}\.rgba$')
            .hasMatch(p.basename(stage.path))) {
      throw const StudioException('PROXY_STAGE_INVALID');
    }
    return importFile(
      LocalFileGrant._managed(stage),
      expectedHash: expectedHash,
    );
  }

  File newProxyStage() {
    requireNativeDiskReservation();
    return File(p.join(directory.path, '.proxy-v1-${const Uuid().v7()}.rgba'));
  }

  Map<String, int> collectProxyOrphans() {
    _checkDirectory();
    var files = 0, bytes = 0;
    for (final e in directory.listSync(followLinks: false)) {
      if (!RegExp(
        r'^\.(proxy-v1-[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\.rgba|(import|restore)-[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12})$',
      ).hasMatch(p.basename(e.path))) {
        continue;
      }
      if (FileSystemEntity.typeSync(e.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const StudioException('PROXY_ORPHAN_UNSAFE_ENTRY');
      }
      final f = File(e.path);
      bytes += f.lengthSync();
      f.deleteSync();
      files++;
      if (files == 1000) break;
    }
    if (files > 0) AtomicFilePublisher().syncDirectory(directory);
    return {'files': files, 'bytes': bytes};
  }

  final Directory directory;
  final int maxImportBytes;
  void _checkDirectory() {
    if (p.normalize(directory.resolveSymbolicLinksSync()) !=
        p.normalize(directory.absolute.path)) {
      throw const StudioException('SYMLINK_REFUSED');
    }
  }

  File _path(String hash) {
    if (!RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(hash)) {
      throw const StudioException('INVALID_HASH');
    }
    _checkDirectory();
    return File(p.join(directory.path, hash.substring(7)));
  }

  Future<ImportedBlob> importFile(
    LocalFileGrant grant, {
    String? expectedHash,
  }) async {
    if (FileSystemEntity.typeSync(grant.file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const StudioException('LOCAL_FILE_REQUIRED');
    }
    final sourceLimit = grant.file.lengthSync();
    return withNamespaceDiskReservation(
      sourceLimit,
      () => _importFile(
        grant,
        expectedHash: expectedHash,
        sourceLimit: sourceLimit,
      ),
    );
  }

  Future<ImportedBlob> _importFile(
    LocalFileGrant grant, {
    String? expectedHash,
    required int sourceLimit,
  }) async {
    _checkDirectory();
    if (FileSystemEntity.typeSync(grant.file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const StudioException('LOCAL_FILE_REQUIRED');
    }
    final before = grant.file.statSync();
    if (before.size > sourceLimit) {
      throw const StudioException('SOURCE_CHANGED_DURING_IMPORT');
    }
    if (before.size > maxImportBytes) {
      throw const StudioException('IMPORT_LIMIT');
    }
    final stage = File(p.join(directory.path, '.import-${const Uuid().v7()}'));
    try {
      final sink = stage.openWrite(mode: FileMode.writeOnly);
      var size = 0;
      try {
        await for (final chunk in grant.file.openRead()) {
          size += chunk.length;
          if (size > sourceLimit) {
            throw const StudioException('SOURCE_CHANGED_DURING_IMPORT');
          }
          if (size > maxImportBytes) {
            throw const StudioException('IMPORT_LIMIT');
          }
          sink.add(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      final after = grant.file.statSync();
      if (before.size != after.size ||
          before.modified != after.modified ||
          size != after.size) {
        throw const StudioException('SOURCE_CHANGED_DURING_IMPORT');
      }
      final hash = 'sha256:${await sha256.bind(stage.openRead()).first}';
      if (expectedHash != null && hash != expectedHash) {
        throw const StudioException('RELINK_HASH_MISMATCH');
      }
      final target = _path(hash);
      if (target.existsSync()) {
        await resolve(hash);
      } else {
        AtomicFilePublisher().publish(stage, target);
      }
      return ImportedBlob(hash, size, target);
    } finally {
      if (stage.existsSync()) stage.deleteSync();
    }
  }

  Future<File> resolve(String hash, {int? maxBytes}) async {
    final file = _path(hash);
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const StudioException('MISSING_MEDIA');
    }
    if (maxBytes != null && file.lengthSync() > maxBytes) {
      throw const StudioException('BLOB_SIZE_LIMIT');
    }
    if ('sha256:${await sha256.bind(file.openRead()).first}' != hash) {
      throw const StudioException('BLOB_HASH_MISMATCH');
    }
    return file;
  }

  /// Sync publish of already-hashed bytes into the content-addressed blob file.
  /// Same target as [putVerifiedBytes]. Does not take the async disk lease.
  void putVerifiedBytesSync(String hash, List<int> bytes) {
    if (bytes.length > maxImportBytes || rawBytesHash(bytes) != hash) {
      throw const StudioException('BLOB_HASH_MISMATCH');
    }
    final target = _path(hash);
    if (target.existsSync()) {
      final existing = target.readAsBytesSync();
      if (rawBytesHash(existing) != hash) {
        throw const StudioException('BLOB_HASH_MISMATCH');
      }
      return;
    }
    final stage = File(p.join(directory.path, '.restore-${const Uuid().v7()}'));
    try {
      stage.writeAsBytesSync(bytes, flush: true);
      AtomicFilePublisher().publish(stage, target);
    } finally {
      if (stage.existsSync()) stage.deleteSync();
    }
  }

  Future<void> putVerifiedBytes(String hash, List<int> bytes) =>
      withNamespaceDiskReservation(
        bytes.length,
        () => _putVerifiedBytes(hash, bytes),
      );

  Future<void> _putVerifiedBytes(String hash, List<int> bytes) async {
    if (bytes.length > maxImportBytes || rawBytesHash(bytes) != hash) {
      throw const StudioException('BLOB_HASH_MISMATCH');
    }
    final target = _path(hash);
    if (target.existsSync()) {
      await resolve(hash);
      return;
    }
    final stage = File(p.join(directory.path, '.restore-${const Uuid().v7()}'));
    try {
      stage.writeAsBytesSync(bytes, flush: true);
      AtomicFilePublisher().publish(stage, target);
    } finally {
      if (stage.existsSync()) stage.deleteSync();
    }
  }

  /// SDK supplies native-qualified stages; caller holds stable maintenance
  /// lease + repository exclusive ownership/writer transaction through this call.
  /// Only corrupt/missing canonical entries change. No valid bytes are replaced.
  /// Durable attempt journal remains prepared after interruption and is never GC'd.
  Map<String, dynamic> repairPreviewStagesSync(
    Map<String, File> stages,
    Map<String, dynamic> context, {
    required String databasePath,
    void Function(String)? onPhase,
  }) {
    requireExclusiveRepairDatabase(databasePath);
    if (stages.length != 2) {
      throw const StudioException('PROXY_REPAIR_STAGE_INVALID');
    }
    final records = <Map<String, dynamic>>[];
    for (final entry in stages.entries) {
      final stage = entry.value, target = _path(entry.key);
      if (stage.absolute.parent.path != directory.absolute.path ||
          !RegExp(r'^\.(proxy-v1-[0-9a-f-]{36}\.rgba|restore-[0-9a-f-]{36})$')
              .hasMatch(p.basename(stage.path)) ||
          FileSystemEntity.typeSync(stage.path, followLinks: false) !=
              FileSystemEntityType.file ||
          stage.lengthSync() > 64 * 1024 * 1024 ||
          rawBytesHash(stage.readAsBytesSync()) != entry.key) {
        throw const StudioException('PROXY_REPAIR_STAGE_INVALID');
      }
      final type = FileSystemEntity.typeSync(target.path, followLinks: false);
      if (type != FileSystemEntityType.file &&
          type != FileSystemEntityType.notFound) {
        throw const StudioException('PROXY_REPAIR_UNSAFE_TARGET');
      }
      if (type == FileSystemEntityType.file &&
          target.lengthSync() > 64 * 1024 * 1024) {
        throw const StudioException('PROXY_REPAIR_TARGET_LIMIT');
      }
      final observed = type == FileSystemEntityType.file
          ? rawBytesHash(target.readAsBytesSync())
          : null;
      records.add({
        'hash': entry.key,
        'observedHash': observed,
        'replace': observed != entry.key,
      });
    }
    if (directory
            .listSync(followLinks: false)
            .where((f) => p.basename(f.path).startsWith('.repair-v1-'))
            .take(257)
            .length >=
        256) {
      throw const StudioException('PROXY_REPAIR_AUDIT_LIMIT');
    }
    final audit = File(
      p.join(directory.path, '.repair-v1-${const Uuid().v7()}.json'),
    );
    final value = <String, dynamic>{
      'protocol': 'studio.preview-repair',
      'version': 1,
      'state': 'prepared',
      'context': context,
      'objects': records,
      'at': DateTime.now().toUtc().toIso8601String(),
    };
    AtomicFilePublisher().write(audit, utf8.encode(jsonEncode(value)));
    onPhase?.call('prepared');
    var replaced = 0;
    for (final record in records) {
      if (record['replace'] == true) {
        AtomicFilePublisher().publish(
          stages[record['hash']]!,
          _path(record['hash']),
        );
        replaced++;
        onPhase?.call('published:$replaced');
      }
    }
    for (final hash in stages.keys) {
      if (rawBytesHash(_path(hash).readAsBytesSync()) != hash) {
        throw const StudioException('PROXY_REPAIR_POSTCHECK_FAILED');
      }
    }
    value['state'] = 'verified';
    AtomicFilePublisher().write(audit, utf8.encode(jsonEncode(value)));
    onPhase?.call('verified');
    return {'replaced': replaced, 'audit': audit.uri.pathSegments.last};
  }

  Future<ImportedBlob> relink(String expectedHash, LocalFileGrant grant) =>
      importFile(grant, expectedHash: expectedHash);
}

Future<String> hashLocalFile(File file) async =>
    'sha256:${await sha256.bind(file.openRead()).first}';

/// Write declared snapshot-role blob bytes into the content-addressed blob file.
/// The document metadata only records hash, length and packagePath.
void persistDeclaredSnapshotBlobs(
  BlobStore blobs,
  ProjectDocument document,
  List<int> snapshotBytes,
) {
  final hash = rawBytesHash(snapshotBytes);
  final declared = (document.toJson()['blobs'] as List).any(
    (b) => b is Map && b['hash'] == hash && b['role'] == 'snapshot',
  );
  if (!declared) {
    throw const StudioException('REF_NOT_FOUND', 'snapshot');
  }
  blobs.putVerifiedBytesSync(hash, snapshotBytes);
}

/// Load snapshot-role blob files for [openNested] snapshotBytes.
Map<String, List<int>> loadDeclaredSnapshotBytes(
  BlobStore blobs,
  ProjectDocument document,
) {
  final out = <String, List<int>>{};
  for (final b in document.toJson()['blobs'] as List) {
    if (b is! Map || b['role'] != 'snapshot') continue;
    final hash = b['hash'] as String;
    final file = blobs._path(hash);
    if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      continue;
    }
    final data = file.readAsBytesSync();
    if (rawBytesHash(data) != hash) {
      throw const StudioException('BLOB_HASH_MISMATCH');
    }
    out[hash] = data;
  }
  return out;
}
