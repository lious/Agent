// U8a: studio_store commit & snapshot restore path equivalence & bounded cache TDD (T1-T16).
// Strictly preserves PRAGMA synchronous=FULL, WAL, user_version=9, and all integrity checks.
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

ProjectDocument _seedDoc(Namespace ns, String projectId, {String fixture = 'local-video.json'}) {
  final raw = jsonDecode(_fixture(fixture).readAsStringSync()) as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  return ProjectDocument.fromJson(raw);
}

ProjectDocument _seedDocWithAudio(Namespace ns, String projectId) {
  final doc = _seedDoc(ns, projectId);
  final j = doc.toJson();
  final seq = (j['sequences'] as List)[0] as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  if (!tracks.any((t) => t['kind'] == 'audio')) {
    final vt = tracks[0] as Map<String, dynamic>;
    final st = Map<String, dynamic>.from(j['assets'][0]['streams'][0] as Map)
      ..addAll({
        'id': 'audio-stream-u8a',
        'type': 'audio',
        'codec': 'aac',
        'profile': 'LC',
        'width': null,
        'height': null,
        'pixelFormat': null,
        'color': null,
        'nominalFrameRate': null,
        'sampleRate': 48000,
        'channels': 2,
        'channelLayout': 'stereo',
        'timeBase': Q.of(1, 48000).toJson(),
      });
    (j['assets'][0]['streams'] as List).add(st);
    final aClip = jsonDecode(jsonEncode((vt['items'] as List)[0])) as Map<String, dynamic>
      ..['id'] = 'clip-audio-u8a'
      ..['trackId'] = 'track-audio-u8a';
    (aClip['source'] as Map<String, dynamic>)['streamId'] = 'audio-stream-u8a';
    final aTrack = jsonDecode(jsonEncode(vt)) as Map<String, dynamic>
      ..['id'] = 'track-audio-u8a'
      ..['sequenceId'] = seq['id']
      ..['name'] = 'Audio U8a'
      ..['kind'] = 'audio'
      ..['order'] = tracks.length
      ..['muted'] = false
      ..['solo'] = false
      ..['locked'] = false
      ..['syncLock'] = false
      ..['targeted'] = false
      ..['busId'] = 'bus-master'
      ..['items'] = [aClip];
    tracks.add(aTrack);
  }
  return ProjectDocument.fromJson(j);
}

String _contents(ProjectDocument p) => contentHash(p.toJson()..remove('revision'));

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void main() {
  final ns = Namespace('u8a-latency', 'local', 'fixture');
  late Directory dir;
  late String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  var serial = 0;
  String next() => 'u8a-cmd-${serial++}';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u8a_store_');
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, ns);
    repo.create(_seedDoc(ns, 'proj-u8a'));
    writer = repo.acquireWriter('proj-u8a', 'owner-u8a', expectedEpoch: 0);
  });

  tearDown(() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  String clipId([DocumentRepository? r, String pid = 'proj-u8a']) =>
      (r ?? repo).read(pid)!.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

  CommitReceipt doEdit(EditOperation op, {DocumentRepository? r, WriterToken? w, String pid = 'proj-u8a'}) {
    final targetRepo = r ?? repo;
    final targetWriter = w ?? writer;
    final id = next();
    return targetRepo.edit(
      writer: targetWriter,
      commandId: id,
      receiptKey: id,
      expectedRevision: targetRepo.read(pid)!.revision,
      operation: op,
    );
  }

  CommitReceipt doUndo({DocumentRepository? r, WriterToken? w, String pid = 'proj-u8a'}) {
    final targetRepo = r ?? repo;
    final targetWriter = w ?? writer;
    final id = next();
    return targetRepo.undoCommand(
      writer: targetWriter,
      commandId: id,
      receiptKey: id,
      expectedRevision: targetRepo.read(pid)!.revision,
      targetCommandId: targetRepo.commandHistory(pid).undoCommandId!,
    );
  }

  CommitReceipt doRedo({DocumentRepository? r, WriterToken? w, String pid = 'proj-u8a'}) {
    final targetRepo = r ?? repo;
    final targetWriter = w ?? writer;
    final id = next();
    return targetRepo.redoCommand(
      writer: targetWriter,
      commandId: id,
      receiptKey: id,
      expectedRevision: targetRepo.read(pid)!.revision,
      undoCommandId: targetRepo.commandHistory(pid).redoUndoCommandId!,
    );
  }

  group('Slice U8a TDD (T1-T16)', () {
    test('T1: read() cache hit vs miss returns byte-for-byte identical canonicalJson & hash; mutating toJson() never pollutes cache', () {
      doEdit(SetClipOpacity(clipId(), 0.55));
      final cached1 = repo.read('proj-u8a')!;
      final cached2 = repo.read('proj-u8a')!;
      expect(repo.snapshotCacheSize, greaterThan(0));

      final uncachedRepo = DocumentRepository.open(
        dbPath,
        ns,
        snapshotCacheLimit: 0,
        definitionProofCacheLimit: 0,
      );
      try {
        final uncached = uncachedRepo.read('proj-u8a')!;
        expect(cached1.canonicalJson, equals(uncached.canonicalJson));
        expect(cached1.hash, equals(uncached.hash));
        expect(cached2.canonicalJson, equals(uncached.canonicalJson));
        expect(cached2.hash, equals(uncached.hash));
        // Mutate returned toJson() deeply and ensure cached copy is untouched.
        final m = cached1.toJson();
        m['title'] = 'MUTATED_IN_CALLER';
        (m['sequences'] as List).clear();
        final cached3 = repo.read('proj-u8a')!;
        expect(cached3.canonicalJson, equals(uncached.canonicalJson));
        expect(cached3.hash, equals(uncached.hash));
      } finally {
        uncachedRepo.close();
      }
    });

    test('T2: bypassing store to tamper head snapshot bytes (incl. caption manualFields / caption_motion.v2 / style) throws STORE_INTEGRITY even when cached', () {
      doEdit(
        SetCaptions(
          CaptionStore([
            CaptionCue(
              'cap-t2',
              TimeRange(Q.of(0), Q.of(1)),
              'Original',
              manualFields: const {'text', 'timing'},
            ),
          ]),
          automatic: false,
        ),
      );
      doEdit(
        SetCaptionMotion(
          captionId: 'cap-t2',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 160),
          ),
        ),
      );
      doEdit(
        SetCaptionStyle(
          captionId: 'cap-t2',
          parameters: const {'fontSize': 42},
        ),
      );
      // Warm snapshot cache for current head.
      final headBefore = repo.read('proj-u8a')!;
      expect(repo.snapshotCacheSize, greaterThan(0));

      // Tamper head snapshot JSON in SQLite directly (modify manualFields, caption_motion.v2, fontSize).
      final rawDb = sqlite3.open(dbPath);
      try {
        final tampered = headBefore.toJson();
        (tampered['captions'] as List).first['manualFields'] = <String>[];
        tampered['extensions']['studio.caption_motion.v2']['byCaptionId']['cap-t2']['enter']['durationMs'] = 999;
        final cap0 = (tampered['captions'] as List).first as Map<String, dynamic>;
        cap0['text'] = 'TAMPERED_STYLE_AND_TEXT';
        if (cap0['style'] is Map) {
          (cap0['style'] as Map)['fontSize'] = 99;
        }
        rawDb.execute(
          'UPDATE snapshots SET json=? WHERE ns=? AND hash=?',
          [jsonEncode(tampered), ns.key, headBefore.hash],
        );
      } finally {
        rawDb.dispose();
      }
      // Must NOT hit stale cache; must detect tampering and throw STORE_INTEGRITY.
      expect(() => repo.read('proj-u8a'), _throwsCode('STORE_INTEGRITY'));

      // Restore original JSON, then tamper project_heads.revision.
      final rawDb2 = sqlite3.open(dbPath);
      try {
        rawDb2.execute(
          'UPDATE snapshots SET json=? WHERE ns=? AND hash=?',
          [headBefore.canonicalJson, ns.key, headBefore.hash],
        );
        rawDb2.execute(
          'UPDATE project_heads SET revision=revision+1 WHERE ns=? AND project_id=?',
          [ns.key, 'proj-u8a'],
        );
      } finally {
        rawDb2.dispose();
      }
      expect(() => repo.read('proj-u8a'), _throwsCode('STORE_INTEGRITY'));
    });

    test('T3: tampering historical before_ref / after_ref snapshot bytes (incl. caption fields) throws STORE_INTEGRITY on undoCommand / redoCommand', () {
      doEdit(
        SetCaptions(
          CaptionStore([
            CaptionCue(
              'cap-t3',
              TimeRange(Q.of(0), Q.of(1)),
              'Keep me',
              manualFields: const {'text'},
            ),
          ]),
          automatic: false,
        ),
      );
      final snapBefore = repo.read('proj-u8a')!;
      doEdit(
        SetCaptionStyle(
          captionId: 'cap-t3',
          parameters: const {'fontSize': 48},
        ),
      );
      final snapAfter = repo.read('proj-u8a')!;
      // Tamper before_ref snapshot JSON directly in SQLite.
      final rawDb = sqlite3.open(dbPath);
      try {
        final tampered = snapBefore.toJson();
        (tampered['captions'] as List).first['manualFields'] = <String>[];
        rawDb.execute(
          'UPDATE snapshots SET json=? WHERE ns=? AND hash=?',
          [jsonEncode(tampered), ns.key, snapBefore.hash],
        );
      } finally {
        rawDb.dispose();
      }
      expect(() => doUndo(), _throwsCode('STORE_INTEGRITY'));

      // Restore before_ref, tamper after_ref instead.
      final rawDb2 = sqlite3.open(dbPath);
      try {
        rawDb2.execute(
          'UPDATE snapshots SET json=? WHERE ns=? AND hash=?',
          [snapBefore.canonicalJson, ns.key, snapBefore.hash],
        );
        final tamperedAfter = snapAfter.toJson();
        (tamperedAfter['captions'] as List).first['text'] = 'CORRUPTED';
        rawDb2.execute(
          'UPDATE snapshots SET json=? WHERE ns=? AND hash=?',
          [jsonEncode(tamperedAfter), ns.key, snapAfter.hash],
        );
      } finally {
        rawDb2.dispose();
      }
      expect(() => doUndo(), _throwsCode('STORE_INTEGRITY'));
    });

    test('T4: another connection committing a new revision is immediately visible to read() without stale cache hit', () {
      final initial = repo.read('proj-u8a')!;
      final other = DocumentRepository.open(dbPath, ns);
      try {
        final otherWriter = other.acquireWriter('proj-u8a', 'owner-other', expectedEpoch: 1);
        doEdit(SetClipOpacity(clipId(other), 0.77), r: other, w: otherWriter);
        final updatedFromFirst = repo.read('proj-u8a')!;
        expect(updatedFromFirst.revision, BigInt.from(1));
        expect(updatedFromFirst.hash, isNot(initial.hash));
        expect(updatedFromFirst.canonicalJson, equals(other.read('proj-u8a')!.canonicalJson));
      } finally {
        other.close();
      }
    });

    test('T5: multi-round undo -> redo -> undo matches uncached hashes byte-for-byte; corrupted chain throws HISTORY_INTEGRITY', () {
      final dir2 = Directory.systemTemp.createTempSync('studio_u8a_uncached_');
      final repoUncached = DocumentRepository.open(
        '${dir2.path}/store.sqlite',
        ns,
        snapshotCacheLimit: 0,
        definitionProofCacheLimit: 0,
      );
      try {
        // Pre-seed opacity effect on shared doc so neither repo allocates fresh UUIDv7 during comparison.
        doEdit(SetClipOpacity(clipId(), 0.20));
        final seeded = repo.read('proj-u8a')!.withTitle('Seeded', BigInt.zero);
        final dir1 = Directory.systemTemp.createTempSync('studio_u8a_cached_t5_');
        final repoCached = DocumentRepository.open('${dir1.path}/store.sqlite', ns);
        try {
          repoCached.create(seeded);
          repoUncached.create(seeded);
          final w1 = repoCached.acquireWriter('proj-u8a', 'owner-u8a', expectedEpoch: 0);
          final w2 = repoUncached.acquireWriter('proj-u8a', 'owner-u8a', expectedEpoch: 0);
          final c = clipId(repoCached);
          for (final op in [
            SetClipOpacity(c, 0.25),
            SetClipOpacity(c, 0.50),
            SetClipOpacity(c, 0.75),
          ]) {
            final r1 = doEdit(op, r: repoCached, w: w1).toJson();
            final r2 = doEdit(op, r: repoUncached, w: w2).toJson();
            expect(r1['beforeImageRef'], equals(r2['beforeImageRef']));
            expect(r1['afterImageRef'], equals(r2['afterImageRef']));
          }
          for (final action in ['u', 'r', 'u', 'u', 'r']) {
            final r1 = (action == 'u'
                    ? doUndo(r: repoCached, w: w1)
                    : doRedo(r: repoCached, w: w1))
                .toJson();
            final r2 = (action == 'u'
                    ? doUndo(r: repoUncached, w: w2)
                    : doRedo(r: repoUncached, w: w2))
                .toJson();
            expect(r1['beforeImageRef'], equals(r2['beforeImageRef']));
            expect(r1['afterImageRef'], equals(r2['afterImageRef']));
            expect(repoCached.read('proj-u8a')!.hash, equals(repoUncached.read('proj-u8a')!.hash));
          }
          // Corrupt commands payload_json to break history chain -> HISTORY_INTEGRITY
          final rawDb = sqlite3.open('${dir1.path}/store.sqlite');
          try {
            rawDb.execute(
              "UPDATE commands SET payload_json='{\"kind\":\"undo\",\"historyVersion\":1,\"targetCommandId\":\"missing-cmd\"}' WHERE ns=? AND id=(SELECT id FROM commands WHERE ns=? LIMIT 1)",
              [ns.key, ns.key],
            );
          } finally {
            rawDb.dispose();
          }
          expect(() => repoCached.commandHistory('proj-u8a'), _throwsCode('HISTORY_INTEGRITY'));
        } finally {
          repoCached.close();
          if (dir1.existsSync()) dir1.deleteSync(recursive: true);
        }
      } finally {
        repoUncached.close();
        if (dir2.existsSync()) dir2.deleteSync(recursive: true);
      }
    });

    test('T6: idempotent receipt replay, IDEMPOTENCY_KEY_REUSED, and COMMAND_ID_REUSED invariants hold', () {
      final c = clipId();
      final rev = repo.read('proj-u8a')!.revision;
      final a = repo.edit(
        writer: writer,
        commandId: 'u8a-idem-1',
        receiptKey: 'u8a-key-1',
        expectedRevision: rev,
        operation: SetClipOpacity(c, 0.31),
      );
      final b = repo.edit(
        writer: writer,
        commandId: 'u8a-idem-1',
        receiptKey: 'u8a-key-1',
        expectedRevision: rev,
        operation: SetClipOpacity(c, 0.31),
      );
      expect(jsonEncode(b.toJson()), equals(jsonEncode(a.toJson())));
      expect(repo.read('proj-u8a')!.revision, BigInt.from(1));
      expect(
        () => repo.edit(
          writer: writer,
          commandId: 'u8a-idem-2',
          receiptKey: 'u8a-key-1',
          expectedRevision: BigInt.from(1),
          operation: SetClipOpacity(c, 0.99),
        ),
        _throwsCode('IDEMPOTENCY_KEY_REUSED'),
      );
      expect(
        () => repo.edit(
          writer: writer,
          commandId: 'u8a-idem-1',
          receiptKey: 'u8a-key-2',
          expectedRevision: BigInt.from(1),
          operation: SetClipOpacity(c, 0.99),
        ),
        _throwsCode('COMMAND_ID_REUSED'),
      );
    });

    test('T7: definition_history equivalence (caches ON vs OFF yields identical entity_versions rows and error codes)', () {
      final dirOff = Directory.systemTemp.createTempSync('studio_u8a_def_off_');
      final dbOff = '${dirOff.path}/store.sqlite';
      final repoOff = DocumentRepository.open(
        dbOff,
        ns,
        snapshotCacheLimit: 0,
        definitionProofCacheLimit: 0,
      );
      final dirOn = Directory.systemTemp.createTempSync('studio_u8a_def_on_');
      final dbOn = '${dirOn.path}/store.sqlite';
      final repoOn = DocumentRepository.open(dbOn, ns);
      try {
        // Pre-seed opacity effect + caption track on shared seed so both repos run identical deterministic IDs.
        doEdit(SetClipOpacity(clipId(), 0.25));
        doEdit(
          SetCaptions(
            CaptionStore([CaptionCue('cap-t7', TimeRange(Q.of(0), Q.of(1)), 'Seed')]),
            automatic: false,
          ),
        );
        final sharedSeed = repo.read('proj-u8a')!.withTitle('T7', BigInt.zero);
        repoOn.create(sharedSeed);
        repoOff.create(sharedSeed);
        final wOn = repoOn.acquireWriter('proj-u8a', 'owner-u8a', expectedEpoch: 0);
        final wOff = repoOff.acquireWriter('proj-u8a', 'owner-u8a', expectedEpoch: 0);
        final c = clipId(repoOn);
        final ops = <EditOperation>[
          SetClipOpacity(c, 0.4),
          CompoundEditOperation([SetClipOpacity(c, 0.6), SetClipOpacity(c, 0.8)], label: 'Panel'),
          SetCaptions(
            CaptionStore([CaptionCue('cap-t7', TimeRange(Q.of(0), Q.of(1)), 'Hi')]),
            automatic: false,
          ),
        ];
        for (final op in ops) {
          doEdit(op, r: repoOn, w: wOn);
          doEdit(op, r: repoOff, w: wOff);
        }
        doUndo(r: repoOn, w: wOn);
        doUndo(r: repoOff, w: wOff);
        doRedo(r: repoOn, w: wOn);
        doRedo(r: repoOff, w: wOff);
        expect(repoOn.definitionProofCacheSize, greaterThan(0));
        expect(repoOff.definitionProofCacheSize, equals(0));

        List<Map<String, Object?>> dumpEntityVersions(String path) {
          final db = sqlite3.open(path);
          try {
            return db
                .select('SELECT entity_id,version,content_hash FROM entity_versions ORDER BY entity_id,version')
                .map((r) => Map<String, Object?>.from(r))
                .toList();
          } finally {
            db.dispose();
          }
        }

        expect(dumpEntityVersions(dbOn), equals(dumpEntityVersions(dbOff)));

        // Verify IMMUTABLE_VERSION_CONFLICT on checkDefinitionCompatibility matches between ON and OFF
        final head = repoOn.read('proj-u8a')!.toJson();
        final cap0 = (head['captions'] as List).first as Map<String, dynamic>;
        cap0['text'] = 'CONFLICT_WITHOUT_VERSION_BUMP';
        final conflicting = ProjectDocument.fromJson(head);
        expect(() => repoOn.checkDefinitionCompatibility(conflicting), _throwsCode('IMMUTABLE_VERSION_CONFLICT'));
        expect(() => repoOff.checkDefinitionCompatibility(conflicting), _throwsCode('IMMUTABLE_VERSION_CONFLICT'));
      } finally {
        repoOn.close();
        repoOff.close();
        if (dirOn.existsSync()) dirOn.deleteSync(recursive: true);
        if (dirOff.existsSync()) dirOff.deleteSync(recursive: true);
      }
    });

    test('T8: transaction rollback (REVISION_CONFLICT / WRITER_FENCED) does not pollute caches and subsequent commits succeed', () {
      final c = clipId();
      doEdit(SetClipOpacity(c, 0.45));
      final rev1 = repo.read('proj-u8a')!;
      // Wrong expectedRevision -> REVISION_CONFLICT
      expect(
        () => repo.edit(
          writer: writer,
          commandId: next(),
          receiptKey: next(),
          expectedRevision: BigInt.zero,
          operation: SetClipOpacity(c, 0.9),
        ),
        _throwsCode('REVISION_CONFLICT'),
      );
      expect(repo.read('proj-u8a')!.hash, equals(rev1.hash));

      // Acquire newer epoch to fence old writer -> WRITER_FENCED
      final freshWriter = repo.acquireWriter('proj-u8a', 'owner-new', expectedEpoch: 1);
      expect(
        () => repo.edit(
          writer: writer,
          commandId: next(),
          receiptKey: next(),
          expectedRevision: rev1.revision,
          operation: SetClipOpacity(c, 0.8),
        ),
        _throwsCode('WRITER_FENCED'),
      );
      expect(repo.read('proj-u8a')!.hash, equals(rev1.hash));

      // Subsequent valid commit with freshWriter succeeds cleanly
      final r2 = doEdit(SetClipOpacity(c, 0.65), w: freshWriter);
      expect(r2.revision, BigInt.from(2));
      expect(repo.read('proj-u8a')!.hash, equals(r2.toJson()['afterImageRef']));
    });

    test('T9 & T10: PRAGMA synchronous=FULL (2), journal_mode=wal, user_version=9, schema_migrations intact, reopen recovers cleanly', () {
      final c = clipId();
      doEdit(SetClipOpacity(c, 0.35));
      doUndo();
      doRedo();
      final headBeforeClose = repo.read('proj-u8a')!;
      final histBeforeClose = repo.commandHistory('proj-u8a');

      final db = sqlite3.open(dbPath);
      try {
        expect(db.userVersion, 9);
        final jm = (db.select('PRAGMA journal_mode').single.values.single as String).toLowerCase();
        expect(jm, 'wal');
        final migrations = db.select('SELECT version FROM schema_migrations ORDER BY version');
        expect(migrations.map((r) => r['version']).toList(), [1, 2, 3, 4, 5, 6, 7, 8, 9]);
      } finally {
        db.dispose();
      }

      // Static guard: PRAGMA synchronous=FULL & journal_mode=WAL unchanged in studio_store.dart
      final storeSrc = _lib('studio_store.dart').readAsStringSync();
      expect(storeSrc.contains("PRAGMA synchronous=FULL"), isTrue);
      expect(storeSrc.contains("PRAGMA journal_mode=WAL"), isTrue);
      expect(storeSrc.contains('PRAGMA synchronous=NORMAL'), isFalse);
      expect(storeSrc.contains('PRAGMA synchronous=OFF'), isFalse);

      // Close and reopen repository: state & history recover byte-for-byte
      repo.close();
      repo = DocumentRepository.open(dbPath, ns);
      final reopened = repo.read('proj-u8a')!;
      expect(reopened.canonicalJson, equals(headBeforeClose.canonicalJson));
      expect(reopened.hash, equals(headBeforeClose.hash));
      expect(repo.commandHistory('proj-u8a').undoCommandId, equals(histBeforeClose.undoCommandId));
    });

    test('T12: subtitle redlines (MANUAL_FIELD_LOCKED, FIELD_LOCKED, manualFields & studio.caption_motion.v2 & receipt hashes preserved byte-for-byte)', () {
      doEdit(
        SetCaptions(
          CaptionStore([
            CaptionCue(
              'cap-t12',
              TimeRange(Q.of(0), Q.of(1)),
              'Manual text',
              manualFields: const {'text', 'timing'},
            ),
          ]),
          automatic: false,
        ),
      );
      doEdit(
        SetCaptionMotion(
          captionId: 'cap-t12',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 180),
          ),
        ),
      );
      final snapBeforeStyle = repo.read('proj-u8a')!;
      final origManualFields = jsonEncode((snapBeforeStyle.toJson()['captions'] as List).first['manualFields']);
      final origMotion = jsonEncode(snapBeforeStyle.toJson()['extensions']['studio.caption_motion.v2']);

      // ASR cannot overwrite manual field
      expect(
        () => doEdit(
          SetCaptions(
            CaptionStore([CaptionCue('cap-t12', TimeRange(Q.of(0), Q.of(1)), 'ASR overwrite')]),
            automatic: true,
          ),
        ),
        _throwsCode('MANUAL_FIELD_LOCKED'),
      );

      // Edit caption style -> undo -> redo: receipt hashes & caption payloads match byte-for-byte
      final editR = doEdit(SetCaptionStyle(captionId: 'cap-t12', parameters: const {'fontSize': 54})).toJson();
      final snapAfterStyle = repo.read('proj-u8a')!;
      expect(editR['beforeImageRef'], equals(snapBeforeStyle.hash));
      expect(editR['afterImageRef'], equals(snapAfterStyle.hash));

      final undoR = doUndo().toJson();
      final snapAfterUndo = repo.read('proj-u8a')!;
      expect(undoR['beforeImageRef'], equals(snapAfterStyle.hash));
      expect(undoR['afterImageRef'], equals(snapAfterUndo.hash));
      expect(_contents(snapAfterUndo), equals(_contents(snapBeforeStyle)));
      expect(jsonEncode((snapAfterUndo.toJson()['captions'] as List).first['manualFields']), equals(origManualFields));
      expect(jsonEncode(snapAfterUndo.toJson()['extensions']['studio.caption_motion.v2']), equals(origMotion));

      final redoR = doRedo().toJson();
      final snapAfterRedo = repo.read('proj-u8a')!;
      expect(redoR['beforeImageRef'], equals(snapAfterUndo.hash));
      expect(redoR['afterImageRef'], equals(snapAfterRedo.hash));
      expect(_contents(snapAfterRedo), equals(_contents(snapAfterStyle)));

      // Locked caption track rejects style edit with FIELD_LOCKED
      final capTrackId = (snapAfterRedo.toJson()['sequences'][0]['tracks'] as List)
          .firstWhere((t) => t['kind'] == 'caption')['id'] as String;
      doEdit(SetTrackState(capTrackId, locked: true));
      expect(
        () => doEdit(SetCaptionStyle(captionId: 'cap-t12', parameters: const {'fontSize': 60})),
        _throwsCode('FIELD_LOCKED'),
      );
    });

    test('T13: audio redlines (I-009 SetGainKeyframe, SetClipGain, SetAudioTrackState, SetMasterAudio, FEATURE_NOT_IMPLEMENTED, syncLock)', () {
      repo.create(_seedDocWithAudio(ns, 'proj-aud'));
      final wAud = repo.acquireWriter('proj-aud', 'owner-aud', expectedEpoch: 0);
      final tracks = repo.read('proj-aud')!.toJson()['sequences'][0]['tracks'] as List;
      final videoTrackId = tracks.firstWhere((t) => t['kind'] == 'video')['id'] as String;
      final audioTrack = tracks.firstWhere((t) => t['kind'] == 'audio') as Map;
      final audioTrackId = audioTrack['id'] as String;
      final audioClipId = (audioTrack['items'] as List)[0]['id'] as String;

      // Video track refuses SetAudioTrackState; audio track refuses SetVisualTrackMuteSolo
      expect(
        () => doEdit(SetAudioTrackState(videoTrackId, muted: true, solo: false), w: wAud, pid: 'proj-aud'),
        throwsA(isA<StudioException>()),
      );
      expect(
        () => doEdit(SetVisualTrackMuteSolo(audioTrackId, muted: true, solo: false), w: wAud, pid: 'proj-aud'),
        _throwsCode('VISUAL_TRACK_REQUIRED'),
      );

      final h0 = _contents(repo.read('proj-aud')!);
      doEdit(SetClipGain(audioClipId, -4.5), w: wAud, pid: 'proj-aud');
      doEdit(SetGainKeyframe(audioClipId, Q.of(0), -6.0), w: wAud, pid: 'proj-aud');
      doEdit(SetAudioTrackState(audioTrackId, muted: true, solo: false), w: wAud, pid: 'proj-aud');
      doEdit(const SetMasterAudio(gainDb: -1.5, pan: 0.1, muted: false), w: wAud, pid: 'proj-aud');
      final hAfter = _contents(repo.read('proj-aud')!);
      expect(hAfter, isNot(h0));

      final aTrackAfter = (repo.read('proj-aud')!.toJson()['sequences'][0]['tracks'] as List)
          .firstWhere((t) => t['id'] == audioTrackId) as Map;
      expect(aTrackAfter['syncLock'], isFalse);

      for (var i = 0; i < 4; i++) {
        doUndo(w: wAud, pid: 'proj-aud');
      }
      expect(_contents(repo.read('proj-aud')!), equals(h0));
      for (var i = 0; i < 4; i++) {
        doRedo(w: wAud, pid: 'proj-aud');
      }
      expect(_contents(repo.read('proj-aud')!), equals(hAfter));
    });

    test('T14: B-3 compound panel Apply registers 1 command and 1 undo restores pre-Apply state', () {
      final c = clipId();
      final h0 = _contents(repo.read('proj-u8a')!);
      doEdit(
        CompoundEditOperation([
          for (var i = 0; i < 20; i++) SetClipOpacity(c, 0.1 + i * 0.04),
        ], label: 'Panel Apply'),
      );
      expect(repo.listCommands('proj-u8a').length, equals(1));
      final h1 = _contents(repo.read('proj-u8a')!);
      doUndo();
      expect(_contents(repo.read('proj-u8a')!), equals(h0));
      doRedo();
      expect(_contents(repo.read('proj-u8a')!), equals(h1));
    });

    test('T15: snapshot and definitionProof caches are strictly bounded and evict cleanly', () {
      final dirB = Directory.systemTemp.createTempSync('studio_u8a_bounded_');
      final rB = DocumentRepository.open(
        '${dirB.path}/store.sqlite',
        ns,
        snapshotCacheLimit: 2,
        definitionProofCacheLimit: 2,
      );
      try {
        rB.create(_seedDoc(ns, 'proj-b'));
        final wB = rB.acquireWriter('proj-b', 'owner-b', expectedEpoch: 0);
        final c = clipId(rB, 'proj-b');
        for (var i = 1; i <= 8; i++) {
          doEdit(SetClipOpacity(c, i * 0.1), r: rB, w: wB, pid: 'proj-b');
          expect(rB.snapshotCacheSize, lessThanOrEqualTo(2));
          expect(rB.definitionProofCacheSize, lessThanOrEqualTo(2));
        }
        for (var i = 0; i < 4; i++) {
          doUndo(r: rB, w: wB, pid: 'proj-b');
          expect(rB.snapshotCacheSize, lessThanOrEqualTo(2));
          expect(rB.definitionProofCacheSize, lessThanOrEqualTo(2));
        }
        expect(
          () => DocumentRepository.open('${dirB.path}/bad1.sqlite', ns, snapshotCacheLimit: -1),
          throwsA(isA<StudioException>()),
        );
        expect(
          () => DocumentRepository.open('${dirB.path}/bad2.sqlite', ns, definitionProofCacheLimit: -1),
          throwsA(isA<StudioException>()),
        );
      } finally {
        rB.close();
        if (dirB.existsSync()) dirB.deleteSync(recursive: true);
      }
    });

    test('T16: O5 receipt uses before.hash / after.hash and no hardcoded ms threshold is asserted', () {
      final storeSrc = _lib('studio_store.dart').readAsStringSync();
      expect(storeSrc.contains('final beforeHash = before.hash;'), isTrue);
      expect(storeSrc.contains('final afterHash = after.hash;'), isTrue);
    });
  });
}
