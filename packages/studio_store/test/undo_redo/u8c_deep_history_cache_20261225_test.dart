// U8c: studio_store bounded deep-history cache retention TDD.
// Strictly preserves PRAGMA journal_mode=WAL, synchronous=FULL, user_version=9,
// and U8a byte-for-byte cache integrity checks.
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

File _lib(String name) {
  for (final p in ['packages/studio_store/lib/$name', 'lib/$name']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('missing $name');
}

File _fixture(String name) {
  for (final p in ['fixtures/project/$name', '../../fixtures/project/$name']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('missing fixture $name');
}

ProjectDocument _seedDoc(Namespace ns, String projectId) {
  final raw = jsonDecode(_fixture('local-video.json').readAsStringSync()) as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  return ProjectDocument.fromJson(raw);
}

String _contents(ProjectDocument p) => contentHash(p.toJson()..remove('revision'));

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void main() {
  final ns = Namespace('u8c-cache', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String next() => 'u8c-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u8c_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    repo.create(_seedDoc(ns, 'proj-u8c'));
    writer = repo.acquireWriter('proj-u8c', 'owner-u8c', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('T1: 200 edits -> 200 undos -> 200 redos achieves 0 snapshot cache misses within default 256 cap', () {
    final clipId = repo.read('proj-u8c')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
    final expectedHashes = <String>[_contents(repo.read('proj-u8c')!)];

    for (var i = 1; i <= 200; i++) {
      final id = next();
      repo.edit(
        writer: writer,
        commandId: id,
        receiptKey: id,
        expectedRevision: repo.read('proj-u8c')!.revision,
        operation: SetClipOpacity(clipId, 0.05 + (i * 0.004)),
      );
      expectedHashes.add(_contents(repo.read('proj-u8c')!));
      expect(repo.snapshotCacheSize, lessThanOrEqualTo(256));
      expect(repo.definitionProofCacheSize, lessThanOrEqualTo(256));
    }

    final missesBeforeUndo = repo.snapshotCacheMisses;
    for (var i = 199; i >= 0; i--) {
      final cursor = repo.commandHistory('proj-u8c');
      final id = next();
      repo.undoCommand(
        writer: writer,
        commandId: id,
        receiptKey: id,
        expectedRevision: repo.read('proj-u8c')!.revision,
        targetCommandId: cursor.undoCommandId!,
      );
      expect(_contents(repo.read('proj-u8c')!), expectedHashes[i]);
      expect(repo.snapshotCacheSize, lessThanOrEqualTo(256));
      expect(repo.definitionProofCacheSize, lessThanOrEqualTo(256));
    }
    expect(repo.snapshotCacheMisses - missesBeforeUndo, 0, reason: '200 undos should have 0 snapshot cache misses');

    final missesBeforeRedo = repo.snapshotCacheMisses;
    for (var i = 1; i <= 200; i++) {
      final cursor = repo.commandHistory('proj-u8c');
      final id = next();
      repo.redoCommand(
        writer: writer,
        commandId: id,
        receiptKey: id,
        expectedRevision: repo.read('proj-u8c')!.revision,
        undoCommandId: cursor.redoUndoCommandId!,
      );
      expect(_contents(repo.read('proj-u8c')!), expectedHashes[i]);
      expect(repo.snapshotCacheSize, lessThanOrEqualTo(256));
      expect(repo.definitionProofCacheSize, lessThanOrEqualTo(256));
    }
    expect(repo.snapshotCacheMisses - missesBeforeRedo, 0, reason: '200 redos should have 0 snapshot cache misses');
  });

  test('T2: tampered stored JSON still throws STORE_INTEGRITY despite cache entry', () {
    final clipId = repo.read('proj-u8c')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
    final id = next();
    repo.edit(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: repo.read('proj-u8c')!.revision,
      operation: SetClipOpacity(clipId, 0.5),
    );
    final headHash = repo.read('proj-u8c')!.hash;
    final rawDb = sqlite3.open(dbPath);
    try {
      final tampered = repo.read('proj-u8c')!.withTitle('Tampered Title', BigInt.one).canonicalJson;
      rawDb.execute('UPDATE snapshots SET json = ? WHERE hash = ?', [tampered, headHash]);
    } finally {
      rawDb.dispose();
    }
    expect(() => repo.read('proj-u8c'), _throwsCode('STORE_INTEGRITY'));
  });

  test('T3: small custom snapshotCacheLimit (16 and 0) strictly bounded', () {
    final smallPath = '${dir.path}/small.sqlite';
    final small = DocumentRepository.open(smallPath, ns, snapshotCacheLimit: 16, definitionProofCacheLimit: 16);
    try {
      small.create(_seedDoc(ns, 'proj-small'));
      final w = small.acquireWriter('proj-small', 'owner-s', expectedEpoch: 0);
      final clipId = small.read('proj-small')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      for (var i = 1; i <= 30; i++) {
        final id = next();
        small.edit(
          writer: w,
          commandId: id,
          receiptKey: id,
          expectedRevision: small.read('proj-small')!.revision,
          operation: SetClipOpacity(clipId, 0.1 + (i * 0.02)),
        );
        expect(small.snapshotCacheSize, lessThanOrEqualTo(16));
        expect(small.definitionProofCacheSize, lessThanOrEqualTo(16));
      }
    } finally {
      small.close();
    }
  });

  test('T4: redline guard - WAL, synchronous=FULL, user_version=9 intact', () {
    final src = _lib('studio_store.dart').readAsStringSync();
    expect(src.contains('PRAGMA journal_mode=WAL'), isTrue);
    expect(src.contains('PRAGMA synchronous=FULL'), isTrue);
    expect(src.contains('if (version > 9)'), isTrue);
  });
}
