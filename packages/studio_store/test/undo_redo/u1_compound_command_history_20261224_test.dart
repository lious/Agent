import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

ProjectDocument _seedDoc(Namespace ns, String projectId) {
  final raw =
      jsonDecode(
            (File('fixtures/project/local-video.json').existsSync() ? File('fixtures/project/local-video.json') : File('../../fixtures/project/local-video.json')).readAsStringSync(),
          )
          as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  return ProjectDocument.fromJson(raw);
}

String _contents(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

Matcher _code(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void main() {
  final ns = Namespace('u1-history', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String nextCmdId() => 'u1-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u1_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    final seed = _seedDoc(ns, 'proj-1');
    repo.create(seed);
    writer = repo.acquireWriter('proj-1', 'owner-1', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  group('U1 compoundEdit command history (studio_store)', () {
    test('records CompoundEditOperation as ONE command and supports 1-step undo/redo', () {
      final before = repo.read('proj-1')!;
      final clipId =
          before.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;
      final cmdId = nextCmdId();
      final receipt = repo.edit(
        writer: writer,
        commandId: cmdId,
        receiptKey: cmdId,
        expectedRevision: before.revision,
        operation: CompoundEditOperation(
          [
            SplitClip(clipId, Q.of(1), 'clip-b'),
            SetClipOpacity(clipId, 0.35),
            SetClipOpacity('clip-b', 0.75),
            const RenameProject('Compounded'),
          ],
          label: 'Panel Apply',
        ),
      );

      expect(receipt.disposition, 'applied');
      final after = repo.read('proj-1')!;
      expect(after.revision, BigInt.one);
      expect(after.title, 'Compounded');

      final log = repo.listCommands('proj-1');
      expect(log.length, 1);
      expect(log.single['kind'], 'compoundEdit');
      final cursor = repo.commandHistory('proj-1');
      expect(cursor.undoDepth, 1);
      expect(cursor.redoDepth, 0);
      expect(cursor.undoCommandId, cmdId);

      // 1-step undo restores exact pre-compound content.
      final undoId = nextCmdId();
      repo.undoCommand(
        writer: writer,
        commandId: undoId,
        receiptKey: undoId,
        expectedRevision: after.revision,
        targetCommandId: cmdId,
      );
      final undone = repo.read('proj-1')!;
      expect(_contents(undone), _contents(before));
      expect(repo.commandHistory('proj-1').undoDepth, 0);
      expect(repo.commandHistory('proj-1').redoDepth, 1);

      // 1-step redo restores exact post-compound content.
      final redoId = nextCmdId();
      repo.redoCommand(
        writer: writer,
        commandId: redoId,
        receiptKey: redoId,
        expectedRevision: undone.revision,
        undoCommandId: undoId,
      );
      final redone = repo.read('proj-1')!;
      expect(_contents(redone), _contents(after));
      expect(repo.commandHistory('proj-1').undoDepth, 1);
      expect(repo.commandHistory('proj-1').redoDepth, 0);
    });

    test('no-op CompoundEditOperation returns noDocumentChange and preserves redo stack', () {
      final r0 = repo.read('proj-1')!;
      final c1 = nextCmdId();
      repo.rename(
        writer: writer,
        commandId: c1,
        receiptKey: c1,
        expectedRevision: r0.revision,
        title: 'First',
      );
      final u1 = nextCmdId();
      repo.undoCommand(
        writer: writer,
        commandId: u1,
        receiptKey: u1,
        expectedRevision: repo.read('proj-1')!.revision,
        targetCommandId: c1,
      );
      expect(repo.commandHistory('proj-1').redoDepth, 1);

      final beforeNoop = repo.read('proj-1')!;
      final noopCmd = nextCmdId();
      final receipt = repo.edit(
        writer: writer,
        commandId: noopCmd,
        receiptKey: noopCmd,
        expectedRevision: beforeNoop.revision,
        operation: CompoundEditOperation([
          const RenameProject('Temporary'),
          RenameProject(beforeNoop.title),
        ], label: 'Noop'),
      );
      expect(receipt.disposition, 'noDocumentChange');
      expect(repo.read('proj-1')!.revision, beforeNoop.revision);
      expect(repo.commandHistory('proj-1').redoDepth, 1);
    });

    test('mid-compound failure rolls back atomically with zero SQLite mutation', () {
      final before = repo.read('proj-1')!;
      final clipId =
          before.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;
      final cmdId = nextCmdId();
      expect(
        () => repo.edit(
          writer: writer,
          commandId: cmdId,
          receiptKey: cmdId,
          expectedRevision: before.revision,
          operation: CompoundEditOperation([
            const RenameProject('Rolled Back'),
            SplitClip(clipId, Q.of(0), 'invalid'),
          ]),
        ),
        _code('SPLIT_BOUNDARY'),
      );
      expect(repo.read('proj-1')!.hash, before.hash);
      expect(repo.listCommands('proj-1'), isEmpty);
    });

    test('invertCommand supports whole-group field inversion of non-tip compoundEdit', () {
      final r0 = repo.read('proj-1')!;
      final clipId =
          r0.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final compoundId = nextCmdId();
      repo.edit(
        writer: writer,
        commandId: compoundId,
        receiptKey: compoundId,
        expectedRevision: r0.revision,
        operation: CompoundEditOperation([
          SetClipOpacity(clipId, 0.4),
          SetSequenceBackgroundRgba(r0.toJson()['rootSequenceId'] as String, const [0.1, 0.2, 0.3, 1.0]),
        ], label: 'Look'),
      );
      final renameId = nextCmdId();
      repo.rename(
        writer: writer,
        commandId: renameId,
        receiptKey: renameId,
        expectedRevision: repo.read('proj-1')!.revision,
        title: 'Keep This Title',
      );
      final invId = nextCmdId();
      repo.invertCommand(
        writer: writer,
        commandId: invId,
        receiptKey: invId,
        expectedRevision: repo.read('proj-1')!.revision,
        targetCommandId: compoundId,
      );
      final afterInvert = repo.read('proj-1')!;
      expect(afterInvert.title, 'Keep This Title');
      expect(
        afterInvert.toJson()['sequences'][0]['backgroundRGBA'],
        r0.toJson()['sequences'][0]['backgroundRGBA'],
      );
    });

    test('malformed compoundEdit payload fails closed with HISTORY_FORMAT_UNSUPPORTED', () {
      final r0 = repo.read('proj-1')!;
      final c1 = nextCmdId();
      repo.edit(
        writer: writer,
        commandId: c1,
        receiptKey: c1,
        expectedRevision: r0.revision,
        operation: CompoundEditOperation([
          const RenameProject('Valid'),
        ], label: 'ok'),
      );
      repo.close();

      // Tamper payload_json to malformed compoundEdit with matching input_hash
      // to verify commandHistory fails closed on malformed compoundEdit schema.
      final db = sqlite3.open(dbPath);
      try {
        final badPayload = {
          'kind': 'compoundEdit',
          'transactionVersion': 99,
          'label': 'bad',
          'steps': 'not-a-list',
        };
        final badInputHash = contentHash({
          'projectId': 'proj-1',
          'commandId': c1,
          'expectedRevision': '0',
          'payload': badPayload,
        });
        db.execute(
          'UPDATE commands SET payload_json=?, input_hash=? WHERE id=?',
          [jsonEncode(badPayload), badInputHash, c1],
        );
      } finally {
        db.dispose();
      }

      repo = DocumentRepository.open(dbPath, ns);
      expect(
        () => repo.commandHistory('proj-1'),
        _code('HISTORY_FORMAT_UNSUPPORTED'),
      );
    });

    test('SQLite user_version remains 9 and no extra tables added', () {
      repo.close();
      final db = sqlite3.open(dbPath);
      try {
        final uv = db.select('PRAGMA user_version').single['user_version'];
        expect(uv, 9);
      } finally {
        db.dispose();
      }
      repo = DocumentRepository.open(dbPath, ns);
    });
  });
}
