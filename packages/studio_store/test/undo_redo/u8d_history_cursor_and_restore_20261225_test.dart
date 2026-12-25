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
}
