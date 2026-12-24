import 'dart:convert';
import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

String _contents(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

Matcher _code(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

StudioWorkspace _openSeededWorkspace(Directory dir, {String projectId = 'u1-proj'}) {
  final dbPath = '${dir.path}/workspace.sqlite';
  final profile = AppProfile(
    appId: 'studio',
    region: 'local',
    features: const {'project.metadata'},
  );
  final ns = profile.namespace('local', 'u1-ws');
  final raw =
      jsonDecode(
            (File('fixtures/project/local-video.json').existsSync() ? File('fixtures/project/local-video.json') : File('../../fixtures/project/local-video.json')).readAsStringSync(),
          )
          as Map<String, dynamic>;
  raw['namespace'] = ns.toJson();
  raw['projectId'] = projectId;
  raw['revision'] = '0';
  final seedRepo = DocumentRepository.open(dbPath, ns);
  try {
    if (seedRepo.read(projectId) == null) {
      seedRepo.create(ProjectDocument.fromJson(raw));
    }
  } finally {
    seedRepo.close();
  }
  final w = StudioWorkspace.open(
    profile: profile,
    databasePath: dbPath,
    tenantId: 'local',
    workspaceId: 'u1-ws',
  );
  w.openOrCreateProject(projectId: projectId, title: 'Seeded');
  return w;
}

String _firstClipId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

String _firstTrackId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['id'] as String;

void main() {
  late Directory dir;
  late StudioWorkspace w;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_u1_sdk_');
    w = _openSeededWorkspace(dir);
  });

  tearDown(() {
    w.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  group('U1 StudioWorkspace EditSession transactions (studio_sdk)', () {
    test('T1/T2: 12 previewEditSession calls -> commitEditSession -> 1-step undo & 1-step redo', () {
      final before = w.current;
      final clipId = _firstClipId(before);
      expect(w.hasActiveEditSession, isFalse);
      expect(w.activeEditSessionOpCount, 0);

      final s = w.beginEditSession(
        label: 'Color & Transform Panel',
        expectedRevision: before.revision,
      );
      expect(w.hasActiveEditSession, isTrue);

      // 12 heterogeneous preview operations across 2 clips + project properties.
      w.previewEditSession(s, SplitClip(clipId, Q.of(1), 'clip-2'));
      for (var i = 1; i <= 5; i++) {
        w.previewEditSession(s, SetClipOpacity(clipId, 0.1 * i));
      }
      for (var i = 1; i <= 5; i++) {
        w.previewEditSession(s, SetClipOpacity('clip-2', 0.1 * i + 0.4));
      }
      w.previewEditSession(s, const RenameProject('Panel Applied'));

      expect(w.activeEditSessionOpCount, 12);
      expect(w.editSessionPreview.title, 'Panel Applied');
      // Committed document and history are NOT mutated while session is open.
      expect(w.current.revision, before.revision);
      expect(w.commandLog, isEmpty);

      final committed = w.commitEditSession(s);
      expect(w.hasActiveEditSession, isFalse);
      expect(w.activeEditSessionOpCount, 0);
      expect(committed.revision, before.revision + BigInt.one);
      expect(committed.title, 'Panel Applied');
      expect(w.commandLog.length, 1);
      expect(w.commandLog.single['kind'], 'compoundEdit');
      expect(w.canUndo, isTrue);
      expect(w.canRedo, isFalse);

      // Single undo restores exact pre-session state.
      final undone = w.undo(expectedRevision: committed.revision);
      expect(_contents(undone), _contents(before));
      expect(w.canUndo, isFalse);
      expect(w.canRedo, isTrue);

      // Single redo restores entire committed session.
      final redone = w.redo(expectedRevision: undone.revision);
      expect(_contents(redone), _contents(committed));
      expect(w.canUndo, isTrue);
      expect(w.canRedo, isFalse);
    });

    test('T3/T4: 10+ previewEditSession calls -> cancelEditSession restores state and preserves undo AND redo stacks', () {
      // Build 2 committed steps, then undo 1 so both undo and redo are non-empty.
      w.rename('Step 1', expectedRevision: w.current.revision);
      w.rename('Step 2', expectedRevision: w.current.revision);
      w.undo(expectedRevision: w.current.revision);
      final preSession = w.current;
      final logLenBefore = w.commandLog.length;
      expect(preSession.title, 'Step 1');
      expect(w.canUndo, isTrue);
      expect(w.canRedo, isTrue);

      final clipId = _firstClipId(preSession);
      final s = w.beginEditSession(
        label: 'Cancelled Panel',
        expectedRevision: preSession.revision,
      );
      for (var i = 1; i <= 10; i++) {
        w.previewEditSession(s, SetClipOpacity(clipId, 0.05 * i));
      }
      w.previewEditSession(s, const RenameProject('Should Be Discarded'));
      expect(w.activeEditSessionOpCount, 11);

      final afterCancel = w.cancelEditSession(s);
      expect(w.hasActiveEditSession, isFalse);
      expect(w.activeEditSessionOpCount, 0);
      expect(_contents(afterCancel), _contents(preSession));
      expect(w.current.revision, preSession.revision);
      expect(w.commandLog.length, logLenBefore);
      // Both undo and redo stacks are completely preserved!
      expect(w.canUndo, isTrue);
      expect(w.canRedo, isTrue);

      final redone = w.redo(expectedRevision: w.current.revision);
      expect(redone.title, 'Step 2');
    });

    test('T5: empty or net no-op session commitEditSession does not pollute history or clear redo stack', () {
      w.rename('Base Title', expectedRevision: w.current.revision);
      w.rename('Redo Target', expectedRevision: w.current.revision);
      w.undo(expectedRevision: w.current.revision);
      final preSession = w.current;
      final logLenBefore = w.commandLog.length;
      expect(w.canRedo, isTrue);

      // Empty session commit.
      final sEmpty = w.beginEditSession(label: 'Empty');
      w.commitEditSession(sEmpty);
      expect(w.current.revision, preSession.revision);
      expect(w.commandLog.length, logLenBefore);
      expect(w.canRedo, isTrue);

      // Modify then revert back to exact base content.
      final sRevert = w.beginEditSession(label: 'Revert Back');
      w.previewEditSession(sRevert, const RenameProject('Changed Temporarily'));
      w.previewEditSession(sRevert, RenameProject(preSession.title));
      w.commitEditSession(sRevert);
      expect(w.current.revision, preSession.revision);
      expect(w.commandLog.length, logLenBefore);
      expect(w.canRedo, isTrue);
    });

    test('T6: SetCaptions(automatic: true) MANUAL_FIELD_LOCKED enforced in previewEditSession; failed step keeps last valid preview and cancel leaves zero manualFields residue', () {
      final manualCue = CaptionCue(
        'cue-m1',
        TimeRange(Q.of(0), Q.of(1)),
        'User Hand Edit',
        manualFields: const {'text'},
      );
      w.edit(
        SetCaptions(CaptionStore([manualCue])),
        expectedRevision: w.current.revision,
      );
      final preSession = w.current;

      final s = w.beginEditSession(label: 'Caption Panel');
      w.previewEditSession(s, const RenameProject('Valid Preview Title'));
      final validPreviewHash = w.editSessionPreview.hash;

      final badAutoCue = CaptionCue(
        'cue-m1',
        TimeRange(Q.of(0), Q.of(1)),
        'ASR Try Overwrite',
      );
      expect(
        () => w.previewEditSession(
          s,
          SetCaptions(CaptionStore([badAutoCue]), automatic: true),
        ),
        _code('MANUAL_FIELD_LOCKED'),
      );
      // Last valid preview preserved; rejected step did not enter session.
      expect(w.editSessionPreview.hash, validPreviewHash);
      expect(w.activeEditSessionOpCount, 1);

      // Also test manual edit in preview followed by cancel leaves no manualFields residue.
      final addedManual = CaptionCue(
        'cue-m2',
        TimeRange(Q.of(1), Q.of(1)),
        'Temp Manual',
        manualFields: const {'text', 'timing'},
      );
      w.previewEditSession(s, SetCaptions(CaptionStore([manualCue, addedManual])));
      w.cancelEditSession(s);
      expect(_contents(w.current), _contents(preSession));
      final cues = w.current.toJson()['captions'] as List;
      expect(cues.length, 1);
      expect(cues.single['id'], 'cue-m1');
    });

    test('T6b: track admission redlines (FEATURE_NOT_IMPLEMENTED & FIELD_LOCKED) enforced inside session', () {
      final trackId = _firstTrackId(w.current);
      final s = w.beginEditSession(label: 'Track Panel');
      expect(
        () => w.previewEditSession(
          s,
          AddTrack({
            'id': 'extra-caption-track',
            'kind': 'caption',
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'items': const [],
          }),
        ),
        _code('FEATURE_NOT_IMPLEMENTED'),
      );
      expect(w.activeEditSessionOpCount, 0);
      w.previewEditSession(s, SetTrackState(trackId, locked: true));
      expect(
        () => w.previewEditSession(
          s,
          SetVisualTrackMuteSolo(trackId, muted: true, solo: false),
        ),
        _code('FIELD_LOCKED'),
      );
      expect(w.activeEditSessionOpCount, 1);
      w.cancelEditSession(s);
    });

    test('T7: active session rejects overlapping beginEditSession, edit, rename, undo, redo, and beginGesture', () {
      final clipId = _firstClipId(w.current);
      final s = w.beginEditSession(label: 'Active');
      expect(
        () => w.beginEditSession(label: 'Overlap'),
        _code('EDIT_SESSION_IN_PROGRESS'),
      );
      expect(
        () => w.edit(
          SetClipOpacity(clipId, 0.5),
          expectedRevision: w.current.revision,
        ),
        _code('EDIT_SESSION_IN_PROGRESS'),
      );
      expect(
        () => w.rename('Nope', expectedRevision: w.current.revision),
        _code('EDIT_SESSION_IN_PROGRESS'),
      );
      expect(
        () => w.undo(expectedRevision: w.current.revision),
        _code('EDIT_SESSION_IN_PROGRESS'),
      );
      expect(
        () => w.redo(expectedRevision: w.current.revision),
        _code('EDIT_SESSION_IN_PROGRESS'),
      );
      expect(
        () => w.beginGesture(
          MoveClip(clipId, Q.of(1)),
          expectedRevision: w.current.revision,
        ),
        _code('EDIT_SESSION_IN_PROGRESS'),
      );
      w.cancelEditSession(s);
    });

    test('T8: base modified externally before commitEditSession fails REVISION_CONFLICT and keeps session open', () {
      final before = w.current;
      final s = w.beginEditSession(
        label: 'Stale Base',
        expectedRevision: before.revision,
      );
      w.previewEditSession(s, const RenameProject('Local Preview'));

      // External writer advances the project revision in the same SQLite DB.
      final dbPath = '${dir.path}/workspace.sqlite';
      final ns = AppProfile(
        appId: 'studio',
        region: 'local',
        features: const {'project.metadata'},
      ).namespace('local', 'u1-ws');
      final other = DocumentRepository.open(dbPath, ns);
      try {
        final otherWriter = other.acquireWriter(
          'u1-proj',
          'external-owner',
          expectedEpoch: other.writerEpoch('u1-proj'),
        );
        other.rename(
          writer: otherWriter,
          commandId: 'ext-cmd-1',
          receiptKey: 'ext-cmd-1',
          expectedRevision: before.revision,
          title: 'External Write',
        );
      } finally {
        other.close();
      }

      // Either WRITER_FENCED or REVISION_CONFLICT is raised and session remains open.
      expect(
        () => w.commitEditSession(s),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            anyOf('WRITER_FENCED', 'REVISION_CONFLICT'),
          ),
        ),
      );
      expect(w.hasActiveEditSession, isTrue);
      w.cancelEditSession(s);
      expect(w.hasActiveEditSession, isFalse);
    });

    test('T9: nested sub-transaction (depth 1) commit merges into parent; cancel restores parent preview; depth > 1 rejected', () {
      final parent = w.beginEditSession(label: 'Parent');
      w.previewEditSession(parent, const RenameProject('Parent Edit'));
      final parentPreviewBeforeChild = w.editSessionPreview;

      final childCancel = w.beginEditSession(label: 'Child Cancel', parent: parent);
      expect(
        () => w.beginEditSession(label: 'Grandchild', parent: childCancel),
        _code('EDIT_SESSION_NESTING_LIMIT'),
      );
      w.previewEditSession(childCancel, const RenameProject('Child Discarded'));
      w.cancelEditSession(childCancel);
      expect(w.editSessionPreview.hash, parentPreviewBeforeChild.hash);

      final childCommit = w.beginEditSession(label: 'Child Commit', parent: parent);
      w.previewEditSession(childCommit, SetSequenceBackgroundRgba(w.current.toJson()['rootSequenceId'] as String, const [0.4, 0.5, 0.6, 1.0]));
      w.commitEditSession(childCommit);
      // Still uncommitted to SQLite until parent commits!
      expect(w.commandLog, isEmpty);
      expect(w.editSessionPreview.toJson()['sequences'][0]['backgroundRGBA'], const [0.4, 0.5, 0.6, 1.0]);

      w.commitEditSession(parent);
      expect(w.commandLog.length, 1);
      expect(w.current.title, 'Parent Edit');
      expect(w.current.toJson()['sequences'][0]['backgroundRGBA'], const [0.4, 0.5, 0.6, 1.0]);
    });

    test('T10/T11: crash/reopen resilience and AutosaveScheduler never persists uncommitted preview', () {
      final preSession = w.current;
      final s = w.beginEditSession(label: 'Uncommitted');
      w.previewEditSession(s, const RenameProject('Uncommitted Preview'));
      w.previewEditSession(s, SetSequenceBackgroundRgba(w.current.toJson()['rootSequenceId'] as String, const [0.9, 0.8, 0.7, 1.0]));

      // Explicitly flush autosave checkpoint while session is open:
      // must checkpoint only the committed head, never the preview.
      w.flushCheckpoint();
      expect(w.current.title, preSession.title);
      expect(w.commandLog, isEmpty);

      // Simulate abrupt close/reopen without committing session.
      w.close();
      w = _openSeededWorkspace(dir);
      expect(_contents(w.current), _contents(preSession));
      expect(w.hasActiveEditSession, isFalse);
      expect(w.commandLog, isEmpty);
    });
  });
}
