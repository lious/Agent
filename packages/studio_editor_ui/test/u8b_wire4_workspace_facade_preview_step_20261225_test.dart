import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/workbench_history_facade_workspace.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_store/studio_store.dart';

const _projectId = 'proj-u8b-w4';

AppProfile _profile() => AppProfile(
  appId: 'studio',
  region: 'local',
  features: const {'project.metadata'},
);

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

doc.ProjectDocument _loadSeedDocument({bool lockAudioTrack = false}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  raw['projectId'] = _projectId;
  raw['namespace'] = _profile().namespace('local', 'ws-u8b-w4').toJson();
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  final videoClip =
      ((tracks.first as Map<String, dynamic>)['items'] as List).first
          as Map<String, dynamic>;
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final streams = asset['streams'] as List;
  final audioStreamId = '${asset['id']}:stream-1';
  streams.add({
    'channelLayout': 'stereo',
    'channels': 2,
    'codec': 'aac',
    'color': null,
    'duration': {'d': 1, 'n': '3'},
    'height': null,
    'id': audioStreamId,
    'nominalFrameRate': null,
    'pixelFormat': null,
    'profile': null,
    'rotationDeg': 0,
    'sampleRate': 48000,
    'startPTS': '0',
    'timeBase': {'d': 48000, 'n': '1'},
    'type': 'audio',
    'variableFrameRate': false,
    'width': null,
  });
  final audioSource = Map<String, dynamic>.from(videoClip['source'] as Map)
    ..['streamId'] = audioStreamId;
  final audioClip = Map<String, dynamic>.from(videoClip)
    ..['id'] = 'clip-aud-1'
    ..['trackId'] = 't-aud-1'
    ..['name'] = 'voice.wav'
    ..['source'] = audioSource
    ..['effectIds'] = <Object>[];

  tracks.add({
    'id': 't-aud-1',
    'sequenceId': seq['id'],
    'name': 'Audio 1',
    'kind': 'audio',
    'order': tracks.length,
    'locked': lockAudioTrack,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'targeted': true,
    'busId': seq['masterBusId'],
    'items': <Object>[audioClip],
  });
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'targeted': false,
    'busId': null,
    'items': <Object>[],
  });
  return doc.ProjectDocument.fromJson(raw);
}

String _createSeededDb(
  Directory dir,
  String name, {
  bool lockAudioTrack = false,
  bool seedBaselineGain = true,
}) {
  final dbPath = '${dir.path}/$name.db';
  final seed = _loadSeedDocument(lockAudioTrack: lockAudioTrack);
  final profile = _profile();
  final repo = DocumentRepository.open(
    dbPath,
    profile.namespace('local', 'ws-u8b-w4'),
    allowUnqualifiedSqliteForDevelopment: true,
  );
  repo.create(seed);
  repo.close();

  final ws = StudioWorkspace.open(
    profile: profile,
    databasePath: dbPath,
    tenantId: 'local',
    workspaceId: 'ws-u8b-w4',
    allowUnqualifiedSqliteForDevelopment: true,
  );
  ws.openOrCreateProject(projectId: _projectId, title: seed.title);
  ws.edit(
    doc.SetCaptions(
      doc.CaptionStore([
        doc.CaptionCue(
          'c-1',
          doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
          '手改字幕',
          manualFields: const {'text'},
        ),
      ]),
    ),
    expectedRevision: ws.current.revision,
  );
  if (seedBaselineGain && !lockAudioTrack) {
    ws.edit(
      const doc.SetClipGain('clip-aud-1', -3.0),
      expectedRevision: ws.current.revision,
    );
  }
  ws.close();
  return dbPath;
}

StudioWorkspace _openExistingDb(String dbPath) {
  final ws = StudioWorkspace.open(
    profile: _profile(),
    databasePath: dbPath,
    tenantId: 'local',
    workspaceId: 'ws-u8b-w4',
    allowUnqualifiedSqliteForDevelopment: true,
  );
  ws.openOrCreateProject(projectId: _projectId, title: 'Seeded');
  return ws;
}

bool? _audioSyncLock(doc.ProjectDocument d) {
  final seq = (d.toJson()['sequences'] as List).first as Map<String, dynamic>;
  for (final t in seq['tracks'] as List) {
    if (t is Map && t['id'] == 't-aud-1') {
      return t['syncLock'] as bool?;
    }
  }
  return null;
}

void main() {
  group('Slice U8b-wire-4: WorkspaceWorkbenchHistoryFacade previewEditStep', () {
    test(
      'T1: 50 continuous previewEditStep calls make 0 workspace preview calls, report live opCount/hasChanges, and apply as 1-step undo matching sequential previewEdit',
      () async {
        final dir = Directory.systemTemp.createTempSync('u8b_wire4_t1_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final dbStep = _createSeededDb(dir, 'step');
        final dbLegacy = '${dir.path}/legacy.db';
        File(dbStep).copySync(dbLegacy);
        final wsStep = _openExistingDb(dbStep);
        final wsLegacy = _openExistingDb(dbLegacy);
        addTearDown(wsStep.close);
        addTearDown(wsLegacy.close);

        final stepFacade = WorkspaceWorkbenchHistoryFacade(wsStep);
        final legacyFacade = WorkspaceWorkbenchHistoryFacade(wsLegacy);
        final baseRev = wsStep.current.revision;

        stepFacade.beginPanelSession(label: '音频增益拖动');
        legacyFacade.beginPanelSession(label: '音频增益拖动');
        expect(stepFacade.activePanelSessionOpCount, 0);
        expect(stepFacade.activePanelSessionHasChanges, isFalse);

        for (var i = 1; i <= 50; i++) {
          final op = doc.SetClipGain('clip-aud-1', -25.0 + i * 0.5);
          stepFacade.previewEditStep(op);
          legacyFacade.previewEdit(op);
        }

        expect(stepFacade.debugWorkspacePreviewCalls, 0);
        expect(stepFacade.activePanelSessionOpCount, 50);
        expect(stepFacade.activePanelSessionHasChanges, isTrue);
        expect(wsStep.current.revision, baseRev);

        final previewDoc = stepFacade.editSessionPreview;
        expect(
          doc.documentContentHashWithoutClocks(previewDoc),
          doc.documentContentHashWithoutClocks(legacyFacade.editSessionPreview),
        );

        expect(await stepFacade.applyPanelSession(), isTrue);
        expect(await legacyFacade.applyPanelSession(), isTrue);
        expect(stepFacade.debugWorkspacePreviewCalls, 1);
        expect(wsStep.current.revision, baseRev + BigInt.one);
        expect(
          doc.documentContentHashWithoutClocks(wsStep.current),
          doc.documentContentHashWithoutClocks(wsLegacy.current),
        );

        await stepFacade.undo();
        expect(wsStep.current.revision, baseRev + BigInt.two);
        await stepFacade.redo();
        expect(
          doc.documentContentHashWithoutClocks(wsStep.current),
          doc.documentContentHashWithoutClocks(wsLegacy.current),
        );
      },
    );

    test(
      'T2: cancelPanelSession and net no-op applyPanelSession make 0 workspace preview calls, 0 DB writes, and preserve redo',
      () async {
        final dir = Directory.systemTemp.createTempSync('u8b_wire4_t2_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final ws = _openExistingDb(_createSeededDb(dir, 'noop'));
        addTearDown(ws.close);

        ws.edit(
          const doc.SetClipGain('clip-aud-1', -6.0),
          expectedRevision: ws.current.revision,
        );
        ws.undo(expectedRevision: ws.current.revision);

        final facade = WorkspaceWorkbenchHistoryFacade(ws);
        final revBefore = ws.current.revision;
        expect(facade.canRedo, isTrue);

        facade.beginPanelSession(label: '取消调参');
        for (var i = 1; i <= 10; i++) {
          facade.previewEditStep(
            doc.SetClipGain('clip-aud-1', -10.0 + i * 0.5),
          );
        }
        expect(facade.activePanelSessionOpCount, 10);
        facade.cancelPanelSession();
        expect(facade.debugWorkspacePreviewCalls, 0);
        expect(ws.current.revision, revBefore);
        expect(facade.canRedo, isTrue);

        facade.beginPanelSession(label: '净无变更');
        facade.previewEditStep(const doc.SetClipGain('clip-aud-1', -9.0));
        facade.previewEditStep(const doc.SetClipGain('clip-aud-1', -3.0));
        expect(facade.activePanelSessionHasChanges, isFalse);
        expect(await facade.applyPanelSession(), isFalse);
        expect(facade.debugWorkspacePreviewCalls, 0);
        expect(ws.current.revision, revBefore);
        expect(facade.canRedo, isTrue);
      },
    );

    test(
      'T3: mixed previewEditStep and legacy previewEdit flush watermark cleanly with zero duplicates and zero loss',
      () async {
        final dir = Directory.systemTemp.createTempSync('u8b_wire4_t3_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final dbMix = _createSeededDb(dir, 'mix');
        final dbRef = '${dir.path}/ref.db';
        File(dbMix).copySync(dbRef);
        final wsMix = _openExistingDb(dbMix);
        final wsRef = _openExistingDb(dbRef);
        addTearDown(wsMix.close);
        addTearDown(wsRef.close);

        final mix = WorkspaceWorkbenchHistoryFacade(wsMix);
        final ref = WorkspaceWorkbenchHistoryFacade(wsRef);

        mix.beginPanelSession(label: '混用');
        ref.beginPanelSession(label: '混用');

        mix.previewEditStep(const doc.SetClipGain('clip-aud-1', -4.0));
        mix.previewEditStep(const doc.RenameProject('Step Title'));
        mix.previewEdit(const doc.SetClipGain('clip-aud-1', -2.0));
        mix.previewEditStep(const doc.RenameProject('Final Title'));

        ref.previewEdit(const doc.SetClipGain('clip-aud-1', -4.0));
        ref.previewEdit(const doc.RenameProject('Step Title'));
        ref.previewEdit(const doc.SetClipGain('clip-aud-1', -2.0));
        ref.previewEdit(const doc.RenameProject('Final Title'));

        expect(mix.activePanelSessionOpCount, 4);
        expect(await mix.applyPanelSession(), isTrue);
        expect(await ref.applyPanelSession(), isTrue);
        expect(
          doc.documentContentHashWithoutClocks(wsMix.current),
          doc.documentContentHashWithoutClocks(wsRef.current),
        );
        expect(wsMix.current.title, 'Final Title');
      },
    );

    test(
      'T4: locked track FIELD_LOCKED, ASR MANUAL_FIELD_LOCKED, and CONTROLLED_IMPORT_REQUIRED reject atomically without mutating preview or syncLock',
      () {
        final dir = Directory.systemTemp.createTempSync('u8b_wire4_t4_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final wsUnlocked = _openExistingDb(
          _createSeededDb(dir, 'unlocked', lockAudioTrack: false),
        );
        final wsLocked = _openExistingDb(
          _createSeededDb(dir, 'locked', lockAudioTrack: true),
        );
        addTearDown(wsUnlocked.close);
        addTearDown(wsLocked.close);

        final fUnlocked = WorkspaceWorkbenchHistoryFacade(wsUnlocked);
        final initialSyncLock = _audioSyncLock(wsUnlocked.current);
        fUnlocked.beginPanelSession(label: '手改字幕守卫');
        fUnlocked.previewEditStep(const doc.SetClipGain('clip-aud-1', -4.0));
        final validHash = doc.documentContentHashWithoutClocks(
          fUnlocked.editSessionPreview,
        );

        expect(
          () => fUnlocked.previewEditStep(
            doc.SetCaptions(
              doc.CaptionStore([
                doc.CaptionCue(
                  'c-1',
                  doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
                  'ASR 覆盖',
                ),
              ]),
              automatic: true,
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'MANUAL_FIELD_LOCKED',
            ),
          ),
        );
        expect(fUnlocked.activePanelSessionOpCount, 1);
        expect(
          doc.documentContentHashWithoutClocks(fUnlocked.editSessionPreview),
          validHash,
        );
        expect(_audioSyncLock(fUnlocked.editSessionPreview), initialSyncLock);

        expect(
          () => fUnlocked.previewEditStep(
            const doc.DiscardPreviewProxies('asset-aud-1'),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CONTROLLED_IMPORT_REQUIRED',
            ),
          ),
        );
        expect(fUnlocked.activePanelSessionOpCount, 1);
        fUnlocked.cancelPanelSession();

        final fLocked = WorkspaceWorkbenchHistoryFacade(wsLocked);
        fLocked.beginPanelSession(label: '锁轨守卫');
        expect(
          () => fLocked.previewEditStep(const doc.SetClipGain('clip-aud-1', -5.0)),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'FIELD_LOCKED',
            ),
          ),
        );
        expect(fLocked.activePanelSessionOpCount, 0);
        expect(fLocked.activePanelSessionHasChanges, isFalse);
        fLocked.cancelPanelSession();
      },
    );

    test(
      'T5: core workbench_history_facade.dart stays Web-safe and free of studio_sdk or dart:io',
      () {
        final core = File('lib/workbench_history_facade.dart').readAsStringSync();
        expect(core.contains("import 'dart:io'"), isFalse);
        expect(core.contains('package:studio_sdk/'), isFalse);
        expect(core.contains('workbench_history_facade_workspace.dart'), isFalse);
      },
    );
  });
}
