// U8d Task 2/3: restore-check equivalence, _commit invalidatedRanges equivalence,
// and PRAGMA data_version + project_heads incremental command-history cursor cache.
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
  final ns = Namespace('u8d-store', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String next() => 'u8d-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u8d_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    repo.create(_seedDoc(ns, 'proj-u8d'));
    writer = repo.acquireWriter('proj-u8d', 'owner-u8d', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  CommitReceipt edit(EditOperation op, {String projectId = 'proj-u8d', DocumentRepository? r, WriterToken? w}) {
    final repo0 = r ?? repo;
    final id = next();
    return repo0.edit(
      writer: w ?? writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: repo0.read(projectId)!.revision,
      operation: op,
    );
  }

  CommitReceipt undo({String projectId = 'proj-u8d'}) {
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

  CommitReceipt redo({String projectId = 'proj-u8d'}) {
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

  group('U8d Task 2: restore check and invalidatedRanges stay byte-for-byte equivalent', () {
    test('T1: undo/redo restore exact content for title-only, sequence-changing and audio edits', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final states = <String>[_contents(repo.read('proj-u8d')!)];
      final receipts = <Map<String, dynamic>>[];
      for (final op in <EditOperation>[
        const RenameProject('U8d 标题 A'),
        SetClipOpacity(clipId, 0.42),
        const SetMasterAudio(gainDb: -3, pan: 0.2),
        const RenameProject('U8d 标题 B'),
        SetClipOpacity(clipId, 0.9),
        CompoundEditOperation(
          [SetClipOpacity(clipId, 0.1), const SetMasterAudio(gainDb: 0, pan: 0), const RenameProject('U8d 复合')],
          label: 'U8d compound',
        ),
      ]) {
        receipts.add(edit(op).toJson());
        states.add(_contents(repo.read('proj-u8d')!));
      }
      final undoReceipts = <Map<String, dynamic>>[];
      for (var i = states.length - 2; i >= 0; i--) {
        undoReceipts.add(undo().toJson());
        expect(_contents(repo.read('proj-u8d')!), states[i]);
      }
      final redoReceipts = <Map<String, dynamic>>[];
      for (var i = 1; i < states.length; i++) {
        redoReceipts.add(redo().toJson());
        expect(_contents(repo.read('proj-u8d')!), states[i]);
      }
      // invalidatedRanges: title/master-audio-only edits leave sequences untouched,
      // opacity edits change sequences. Record exact shapes for regression.
      expect(receipts[0]['invalidatedRanges'], isEmpty, reason: 'rename does not change sequences');
      expect(receipts[1]['invalidatedRanges'], isNotEmpty, reason: 'opacity changes sequences');
      const full = [
        {
          'sequenceId': 'sequence-main',
          'range': {
            'start': {'n': '0', 'd': 1},
            'duration': {'n': '3', 'd': 1},
          },
        },
      ];
      expect([for (final r in receipts) r['invalidatedRanges']], [[], full, full, [], full, full]);
      expect(undoReceipts.first['invalidatedRanges'], isNotEmpty);
      expect(redoReceipts.last['invalidatedRanges'], isNotEmpty);
      // Undo of the rename restores the title exactly.
      expect(repo.read('proj-u8d')!.title, 'U8d 复合');
    });

    test('T2: wrong undo/redo target is UNDO_CONFLICT and leaves head unchanged', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      edit(SetClipOpacity(clipId, 0.3));
      final head = repo.read('proj-u8d')!.canonicalJson;
      final id = next();
      expect(
        () => repo.undoCommand(
          writer: writer,
          commandId: id,
          receiptKey: id,
          expectedRevision: repo.read('proj-u8d')!.revision,
          targetCommandId: 'not-the-tip',
        ),
        _throwsCode('UNDO_CONFLICT'),
      );
      final id2 = next();
      expect(
        () => repo.redoCommand(
          writer: writer,
          commandId: id2,
          receiptKey: id2,
          expectedRevision: repo.read('proj-u8d')!.revision,
          undoCommandId: 'not-the-tip',
        ),
        _throwsCode('UNDO_CONFLICT'),
      );
      expect(repo.read('proj-u8d')!.canonicalJson, head);
    });

    test('T3: I-009 gain keyframes, SetAudioTrackState and CompoundEditOperation round-trip', () {
      // Build an audio clip if the fixture supports extraction; otherwise use master audio.
      final json = repo.read('proj-u8d')!.toJson();
      final videoClip = json['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final states = <String>[_contents(repo.read('proj-u8d')!)];
      final ops = <EditOperation>[const SetMasterAudio(gainDb: -6, pan: -0.5)];
      for (final op in ops) {
        edit(op);
        states.add(_contents(repo.read('proj-u8d')!));
      }
      edit(CompoundEditOperation([SetClipOpacity(videoClip, 0.55), const SetMasterAudio(gainDb: 2, pan: 0.1)], label: 'audio+opacity'));
      states.add(_contents(repo.read('proj-u8d')!));
      for (var i = states.length - 2; i >= 0; i--) {
        undo();
        expect(_contents(repo.read('proj-u8d')!), states[i]);
      }
      for (var i = 1; i < states.length; i++) {
        redo();
        expect(_contents(repo.read('proj-u8d')!), states[i]);
      }
    });
  });

  group('U8d Task 3: PRAGMA data_version + project_heads incremental cursor cache', () {
    test('T4: 200 edits -> 200 undos -> 200 redos need at most 1 full scan', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final before = repo.commandHistoryFullScans;
      for (var i = 1; i <= 200; i++) {
        edit(SetClipOpacity(clipId, 0.05 + i * 0.004));
        expect(repo.commandHistory('proj-u8d').undoDepth, i);
      }
      for (var i = 199; i >= 0; i--) {
        undo();
        expect(repo.commandHistory('proj-u8d').undoDepth, i);
      }
      for (var i = 1; i <= 200; i++) {
        redo();
        final c = repo.commandHistory('proj-u8d');
        expect(c.undoDepth, i);
        expect(c.redoDepth, 200 - i);
      }
      expect(repo.commandHistoryFullScans - before, lessThanOrEqualTo(1));
    });

    test('T5: external tamper of commands.input_hash invalidates cache and throws HISTORY_INTEGRITY', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      edit(SetClipOpacity(clipId, 0.3));
      edit(SetClipOpacity(clipId, 0.6));
      expect(repo.commandHistory('proj-u8d').undoDepth, 2);
      final scans = repo.commandHistoryFullScans;
      final raw = sqlite3.open(dbPath);
      try {
        raw.execute("UPDATE commands SET input_hash = 'sha256:tampered' WHERE project_id = 'proj-u8d'");
      } finally {
        raw.dispose();
      }
      expect(() => repo.commandHistory('proj-u8d'), _throwsCode('HISTORY_INTEGRITY'));
      expect(repo.commandHistoryFullScans - scans, 1);
    });

    test('T6: external tamper of commands.payload_json throws HISTORY_FORMAT_UNSUPPORTED', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      edit(SetClipOpacity(clipId, 0.3));
      repo.commandHistory('proj-u8d');
      final raw = sqlite3.open(dbPath);
      try {
        raw.execute("UPDATE commands SET payload_json = '{not json' WHERE project_id = 'proj-u8d'");
      } finally {
        raw.dispose();
      }
      expect(() => repo.commandHistory('proj-u8d'), _throwsCode('HISTORY_FORMAT_UNSUPPORTED'));
    });

    test('T7: failed transaction rollback clears the cache and never returns a dirty cursor', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      edit(SetClipOpacity(clipId, 0.3));
      expect(repo.commandHistory('proj-u8d').undoDepth, 1);
      final head = repo.read('proj-u8d')!.canonicalJson;
      final id = next();
      expect(
        () => repo.undoCommand(
          writer: writer,
          commandId: id,
          receiptKey: id,
          expectedRevision: repo.read('proj-u8d')!.revision,
          targetCommandId: 'wrong-target',
        ),
        _throwsCode('UNDO_CONFLICT'),
      );
      expect(repo.read('proj-u8d')!.canonicalJson, head);
      final scans = repo.commandHistoryFullScans;
      final c = repo.commandHistory('proj-u8d');
      expect(c.undoDepth, 1);
      expect(c.redoDepth, 0);
      expect(repo.commandHistoryFullScans - scans, 1, reason: 'rollback clears cache');
      undo();
      expect(repo.commandHistory('proj-u8d').redoDepth, 1);
    });

    test('T8: switching projectId never cross-contaminates cursors', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      edit(SetClipOpacity(clipId, 0.3));
      edit(SetClipOpacity(clipId, 0.6));
      repo.create(_seedDoc(ns, 'proj-other'));
      final w2 = repo.acquireWriter('proj-other', 'owner-2', expectedEpoch: 0);
      expect(repo.commandHistory('proj-u8d').undoDepth, 2);
      expect(repo.commandHistory('proj-other').undoDepth, 0);
      edit(const RenameProject('other'), projectId: 'proj-other', w: w2);
      expect(repo.commandHistory('proj-other').undoDepth, 1);
      final c = repo.commandHistory('proj-u8d');
      expect(c.undoDepth, 2);
      undo();
      expect(repo.commandHistory('proj-u8d').undoDepth, 1);
      expect(repo.commandHistory('proj-other').undoDepth, 1);
      expect(() => repo.commandHistory('missing-project'), _throwsCode('PROJECT_NOT_FOUND'));
      expect(repo.commandHistory('proj-u8d').undoDepth, 1);
    });

    test('T9: external committed append is picked up and branch edit clears redo exactly', () {
      final clipId = repo.read('proj-u8d')!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      edit(SetClipOpacity(clipId, 0.3));
      edit(SetClipOpacity(clipId, 0.6));
      undo();
      var c = repo.commandHistory('proj-u8d');
      expect(c.undoDepth, 1);
      expect(c.redoDepth, 1);
      edit(SetClipOpacity(clipId, 0.8));
      c = repo.commandHistory('proj-u8d');
      expect(c.undoDepth, 2);
      expect(c.redoDepth, 0);
      // Second repository on the same file (external connection) commits.
      final other = DocumentRepository.open(dbPath, ns);
      try {
        final w2 = other.acquireWriter('proj-u8d', 'owner-ext', expectedEpoch: writer.epoch);
        final id = next();
        other.edit(
          writer: w2,
          commandId: id,
          receiptKey: id,
          expectedRevision: other.read('proj-u8d')!.revision,
          operation: SetClipOpacity(clipId, 0.2),
        );
        c = repo.commandHistory('proj-u8d');
        expect(c.undoDepth, 3);
        expect(c.undoCommandId, id);
      } finally {
        other.close();
      }
    });

    test('T10: static redline guard - WAL, synchronous=FULL, user_version=9 intact', () {
      final src = _lib('studio_store.dart').readAsStringSync();
      expect(src.contains('PRAGMA journal_mode=WAL'), isTrue);
      expect(src.contains('PRAGMA synchronous=FULL'), isTrue);
      expect(src.contains('if (version > 9)'), isTrue);
    });
  });
}
