// U8e Task 3: Store-layer roundtrip for 50-step CompoundEditOperation Panel Apply,
// atomic failure (zero SQLite writes), and WAL / synchronous=FULL / user_version=9 redline guard.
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
  final raw =
      jsonDecode(_fixture('local-video.json').readAsStringSync())
          as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  return ProjectDocument.fromJson(raw);
}

String _firstVideoClipId(ProjectDocument doc) {
  final tracks = doc.toJson()['sequences'][0]['tracks'] as List;
  for (final t in tracks) {
    if (t['kind'] == 'video') {
      for (final c in t['items'] as List) {
        if (c['source'] != null) return c['id'] as String;
      }
    }
  }
  throw StateError('no video clip in fixture');
}

String _contents(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void main() {
  final ns = Namespace('u8e-store', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String next() => 'u8e-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u8e_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    repo.create(_seedDoc(ns, 'proj-u8e'));
    writer = repo.acquireWriter('proj-u8e', 'owner-u8e', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  CommitReceipt edit(EditOperation op, {String projectId = 'proj-u8e'}) {
    final id = next();
    return repo.edit(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: repo.read(projectId)!.revision,
      operation: op,
    );
  }

  CommitReceipt undo({String projectId = 'proj-u8e'}) {
    final target = repo.commandHistory(projectId).undoCommandId!;
    final id = next();
    return repo.undoCommand(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: repo.read(projectId)!.revision,
      targetCommandId: target,
    );
  }

  CommitReceipt redo({String projectId = 'proj-u8e'}) {
    final target = repo.commandHistory(projectId).redoUndoCommandId!;
    final id = next();
    return repo.redoCommand(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: repo.read(projectId)!.revision,
      undoCommandId: target,
    );
  }

  group('U8e Task 3: store roundtrip & redline guard', () {
    test('S1: 50-step panel CompoundEditOperation writes 1 command, 1 undo and 1 redo preserve contentHash', () {
      final before = repo.read('proj-u8e')!;
      final beforeHash = _contents(before);
      final clipId = _firstVideoClipId(before);
      final ops = <EditOperation>[
        for (var i = 0; i < 50; i++)
          SetClipOpacity(clipId, 0.25 + (i % 10) * 0.05 + i * 0.001),
      ];

      edit(CompoundEditOperation(ops, label: 'Panel Apply'));
      final afterApply = repo.read('proj-u8e')!;
      final afterApplyHash = _contents(afterApply);
      expect(afterApplyHash, isNot(beforeHash));
      expect(afterApply.revision, BigInt.one);

      final histAfterApply = repo.commandHistory('proj-u8e');
      expect(histAfterApply.undoCommandId, isNotNull);
      expect(histAfterApply.redoUndoCommandId, isNull);

      undo();
      final afterUndo = repo.read('proj-u8e')!;
      expect(_contents(afterUndo), beforeHash);
      expect(repo.commandHistory('proj-u8e').undoCommandId, isNull);
      expect(repo.commandHistory('proj-u8e').redoUndoCommandId, isNotNull);

      redo();
      final afterRedo = repo.read('proj-u8e')!;
      expect(_contents(afterRedo), afterApplyHash);
      expect(repo.commandHistory('proj-u8e').undoCommandId, isNotNull);
      expect(repo.commandHistory('proj-u8e').redoUndoCommandId, isNull);
    });

    test('S2: failed compound Apply writes zero commands and leaves store untouched', () {
      final before = repo.read('proj-u8e')!;
      final beforeHash = _contents(before);
      final clipId = _firstVideoClipId(before);

      expect(
        () => edit(
          CompoundEditOperation([
            SetClipOpacity(clipId, 0.5),
            SetClipOpacity(clipId, 1.5),
          ], label: 'Bad Opacity'),
        ),
        _throwsCode('OPACITY_RANGE'),
      );
      expect(repo.read('proj-u8e')!.revision, BigInt.zero);
      expect(_contents(repo.read('proj-u8e')!), beforeHash);
      expect(repo.commandHistory('proj-u8e').undoCommandId, isNull);
      expect(repo.commandHistory('proj-u8e').redoUndoCommandId, isNull);

      expect(
        () => edit(
          CompoundEditOperation([
            SetClipOpacity(clipId, 0.5),
            const SetClipOpacity('missing-clip', 0.4),
          ], label: 'Missing Clip'),
        ),
        _throwsCode('CLIP_NOT_FOUND'),
      );
      expect(repo.read('proj-u8e')!.revision, BigInt.zero);
      expect(_contents(repo.read('proj-u8e')!), beforeHash);
      expect(repo.commandHistory('proj-u8e').undoCommandId, isNull);
      expect(repo.commandHistory('proj-u8e').redoUndoCommandId, isNull);
    });

    test('S3: persistence redline guard (WAL, synchronous=FULL, user_version=9 untouched)', () {
      final src = _lib('studio_store.dart').readAsStringSync();
      expect(src.contains('PRAGMA journal_mode=WAL'), isTrue);
      expect(src.contains('PRAGMA synchronous=FULL'), isTrue);
      final db = sqlite3.open(dbPath);
      try {
        expect(db.select('PRAGMA user_version').single['user_version'], 9);
        expect(
          (db.select('PRAGMA journal_mode').single['journal_mode'] as String)
              .toLowerCase(),
          'wal',
        );
      } finally {
        db.dispose();
      }
    });
  });
}
