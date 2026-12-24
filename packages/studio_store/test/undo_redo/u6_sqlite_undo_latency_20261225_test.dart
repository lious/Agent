// U6: SQLite storage-layer undo/redo latency optimization guards.
// Behavior guards (user_version=9, content hashes, 1-step compound undo, idempotent
// replay, immutable-version conflict) plus static guards that the per-entity loops
// and receipt construction no longer re-decode the full document repeatedly.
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

ProjectDocument _seedDoc(Namespace ns, String projectId) {
  final raw = jsonDecode(
    (File('fixtures/project/local-video.json').existsSync()
            ? File('fixtures/project/local-video.json')
            : File('../../fixtures/project/local-video.json'))
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  return ProjectDocument.fromJson(raw);
}

String _contents(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

/// Body of the top-level-in-class member starting at [signature].
String _memberBody(String src, String signature) {
  final start = src.indexOf(signature);
  if (start < 0) throw StateError('missing $signature');
  final end = src.indexOf('\n  }\n', start);
  return src.substring(start, end < 0 ? src.length : end);
}

int _count(String s, String needle) => needle.allMatches(s).length;

void main() {
  final ns = Namespace('u6-latency', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String next() => 'u6-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u6_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    repo.create(_seedDoc(ns, 'proj-u6'));
    writer = repo.acquireWriter('proj-u6', 'owner-u6', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  String clipId() =>
      repo
              .read('proj-u6')!
              .toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
          as String;

  CommitReceipt edit(EditOperation op) {
    final id = next();
    return repo.edit(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: repo.read('proj-u6')!.revision,
      operation: op,
    );
  }

  group('U6 behavior guards', () {
    test('SQLite user_version stays 9', () {
      final db = sqlite3.open(dbPath);
      try {
        expect(db.userVersion, 9);
      } finally {
        db.dispose();
      }
    });

    test('edit -> undo -> redo preserves content hashes and snapshot refs', () {
      final c = clipId();
      final h0 = _contents(repo.read('proj-u6')!);
      final r = edit(SetClipOpacity(c, 0.42));
      final h1 = _contents(repo.read('proj-u6')!);
      expect(h1, isNot(h0));
      final rj = r.toJson();
      expect(repo.read('proj-u6')!.hash, rj['afterImageRef']);

      final u = next();
      final ur = repo.undoCommand(
        writer: writer,
        commandId: u,
        receiptKey: u,
        expectedRevision: repo.read('proj-u6')!.revision,
        targetCommandId: repo.commandHistory('proj-u6').undoCommandId!,
      );
      expect(_contents(repo.read('proj-u6')!), h0);
      expect(ur.toJson()['beforeImageRef'], rj['afterImageRef']);
      expect(ur.toJson()['afterImageRef'], repo.read('proj-u6')!.hash);

      final d = next();
      repo.redoCommand(
        writer: writer,
        commandId: d,
        receiptKey: d,
        expectedRevision: repo.read('proj-u6')!.revision,
        undoCommandId: repo.commandHistory('proj-u6').redoUndoCommandId!,
      );
      expect(_contents(repo.read('proj-u6')!), h1);
      // Redo commits a new monotonic revision, so the head snapshot hash
      // differs from the original edit's afterImageRef. Content equality is
      // asserted above; here check the redo advanced the revision to 3.
      expect(repo.read('proj-u6')!.revision, BigInt.from(3));
      expect(repo.listCommands('proj-u6').last['kind'], 'redo');
    });

    test('compound panel Apply is one command and one undo step', () {
      final c = clipId();
      final h0 = _contents(repo.read('proj-u6')!);
      edit(
        CompoundEditOperation([
          for (var i = 0; i < 10; i++) SetClipOpacity(c, 0.1 + i / 20),
        ], label: 'Panel Apply'),
      );
      expect(repo.listCommands('proj-u6').length, 1);
      final h1 = _contents(repo.read('proj-u6')!);
      final u = next();
      repo.undoCommand(
        writer: writer,
        commandId: u,
        receiptKey: u,
        expectedRevision: repo.read('proj-u6')!.revision,
        targetCommandId: repo.commandHistory('proj-u6').undoCommandId!,
      );
      expect(_contents(repo.read('proj-u6')!), h0);
      expect(h1, isNot(h0));
    });

    test('idempotent receipt replay returns the identical stored receipt', () {
      final c = clipId();
      final rev = repo.read('proj-u6')!.revision;
      final a = repo.edit(
        writer: writer,
        commandId: 'u6-idem',
        receiptKey: 'u6-idem',
        expectedRevision: rev,
        operation: SetClipOpacity(c, 0.33),
      );
      final b = repo.edit(
        writer: writer,
        commandId: 'u6-idem',
        receiptKey: 'u6-idem',
        expectedRevision: rev,
        operation: SetClipOpacity(c, 0.33),
      );
      expect(jsonEncode(b.toJson()), jsonEncode(a.toJson()));
      expect(repo.listCommands('proj-u6').length, 1);
    });

    test('receipt invalidatedRanges and image refs keep their exact shape', () {
      final c = clipId();
      final before = repo.read('proj-u6')!;
      final r = edit(SetClipOpacity(c, 0.2)).toJson();
      expect(r['beforeImageRef'], before.hash);
      expect(r['afterImageRef'], repo.read('proj-u6')!.hash);
      expect(r['previousRevision'], '0');
      expect(r['revision'], '1');
      expect(r['invalidatedRanges'], isA<List<dynamic>>());
    });
  });

  group('U6 static guards: no repeated full-document decode in hot loops', () {
    test('definition history per-entity lookup hoists candidate.projectId', () {
      final src = _lib('definition_history.dart').readAsStringSync();
      final body = _memberBody(src, 'Set<String> _verifyDefinitionHistory(');
      final loopStart = body.indexOf('for (final entry in proof.entries)');
      final loopEnd = body.indexOf('final matches =');
      expect(loopStart, greaterThan(0));
      expect(loopEnd, greaterThan(loopStart));
      expect(
        body.substring(loopStart, loopEnd).contains('candidate.projectId'),
        isFalse,
        reason: 'candidate.projectId decodes the whole canonical JSON per call',
      );
    });

    test('definition registration loop hoists project.projectId', () {
      final src = _lib('studio_store.dart').readAsStringSync();
      final body = _memberBody(src, 'void _registerDefinitions(');
      final loopStart = body.indexOf('for (final entity in legacy)');
      expect(loopStart, greaterThan(0));
      expect(body.substring(loopStart).contains('project.projectId'), isFalse);
    });

    test('commit receipt construction decodes before/after JSON once', () {
      final src = _lib('studio_store.dart').readAsStringSync();
      final body = _memberBody(src, 'CommitReceipt _commit(');
      expect(_count(body, 'before.toJson()'), lessThanOrEqualTo(1));
      expect(_count(body, 'after.toJson()'), lessThanOrEqualTo(1));
    });
  });
}
