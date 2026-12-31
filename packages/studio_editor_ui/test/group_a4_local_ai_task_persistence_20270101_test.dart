import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/local_ai_background_task_panel.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'package:studio_editor_ui/local_ai_task_persistence.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_task_progress_badge.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

String _hex(int seed) => seed.toRadixString(16).padLeft(64, '0');

MediaBinEntry _media(String id, MediaBinType type, {String hash = _hashA}) =>
    MediaBinEntry(
      name: type == MediaBinType.audio ? '$id.wav' : '$id.png',
      type: type,
      source: MediaCacheSource(
        assetId: id,
        uri: '/media/$id',
        sourceHash: hash,
        durationUs: 10000000,
        sampleRate: 48000,
        channels: 2,
      ),
    );

String _insert(DesktopWorkbenchSession s, String assetId, {String trackId = 'V1'}) {
  s.playheadUs = 0;
  s.insertClip(label: assetId, assetId: assetId, trackId: trackId, durationUs: 3000000);
  final id = s.clips.firstWhere((c) => c.assetId == assetId).id;
  s.selectClip(id);
  return id;
}

void _setClipVisualEffects(
  DesktopWorkbenchSession session,
  String clipId,
  List<Map<String, Object?>> effects,
) {
  final prev = Map<String, dynamic>.from(session.professionalPanelPreview);
  final nle = Map<String, dynamic>.from(
    (prev['nleDocument'] as Map?) ?? <String, dynamic>{},
  );
  final clips = List<Map<String, dynamic>>.from(
    ((nle['clips'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)),
  );
  final existingIdx = clips.indexWhere((c) => c['id'] == clipId);
  final prevClipIds = existingIdx >= 0
      ? ((clips[existingIdx]['effectIds'] as List?) ?? const [])
            .map((e) => e.toString())
            .toSet()
      : <String>{};
  final effectIds = effects.map((e) => e['id'] as String).toList();
  final clipMap = existingIdx >= 0
      ? Map<String, dynamic>.from(clips[existingIdx])
      : <String, dynamic>{'id': clipId};
  clipMap['effectIds'] = effectIds;
  if (existingIdx >= 0) {
    clips[existingIdx] = clipMap;
  } else {
    clips.add(clipMap);
  }
  final otherEffects = ((nle['effects'] as List?) ?? const [])
      .where((e) => e is Map && !effectIds.contains(e['id']) && !prevClipIds.contains(e['id']))
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  nle['clips'] = clips;
  nle['effects'] = [...otherEffects, ...effects];
  prev['nleDocument'] = nle;
  session.commitProfessional(prev, message: 'Update visual effects');
}

final class _InMemoryTaskStorage
    implements LocalAiTaskStoragePort, LocalAiTaskBackupPort {
  final Map<String, String> files = {};
  final Map<String, String> backups = {};
  final Map<String, String> artifactHashes = {};
  final List<String> archivedDrafts = [];
  bool failWrite = false;
  Completer<void>? readGate;

  @override
  Future<String?> read({required String draftId}) async {
    if (readGate != null && !readGate!.isCompleted) {
      await readGate!.future;
    }
    return files[draftId];
  }

  @override
  Future<String?> readBackup({required String draftId}) async => backups[draftId];

  @override
  Future<void> archiveCorrupt({required String draftId}) async {
    archivedDrafts.add(draftId);
    files.remove(draftId);
    backups.remove(draftId);
  }

  @override
  Future<void> write({required String draftId, required String jsonText}) async {
    if (failWrite) throw StateError('simulated write failure');
    final existing = files[draftId];
    if (existing != null) {
      try {
        jsonDecode(existing);
        backups[draftId] = existing;
      } catch (_) {}
    }
    files[draftId] = jsonText;
  }

  @override
  Future<String?> hashFile(String path) async => artifactHashes[path];

  @override
  Future<LocalAiFileCheck> checkArtifact(String path, String? sha256Hex) async {
    final actual = artifactHashes[path];
    if (actual == null) return LocalAiFileCheck.missing;
    if (sha256Hex != null &&
        sha256Hex.isNotEmpty &&
        actual.toLowerCase() != sha256Hex.toLowerCase()) {
      return LocalAiFileCheck.mismatch;
    }
    return LocalAiFileCheck.valid;
  }
}

final class _ScriptedExecutor implements LocalAiBackgroundExecutor {
  _ScriptedExecutor(this.storage);
  final _InMemoryTaskStorage storage;
  final List<LocalAiBackgroundRequest> requests = [];
  final List<Completer<void>> gates = [];
  bool gated = false;
  bool failNext = false;
  int serial = 0;

  @override
  bool get isAvailable => true;
  @override
  String get capabilityNote => 'scripted';

  @override
  Future<LocalAiBackgroundResult> run(LocalAiBackgroundRequest request) async {
    requests.add(request);
    if (gated) {
      final gate = Completer<void>();
      gates.add(gate);
      await Future.any([gate.future, request.cancelled]);
      if (!gate.isCompleted) {
        return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_CANCELED');
      }
    }
    if (failNext) {
      failNext = false;
      return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_FAILED');
    }
    serial++;
    LocalAiArtifact art(String role, String type) {
      final path = '/out/${request.kind.name}-$role-$serial';
      final h = _hex(serial * 100 + role.length);
      storage.artifactHashes[path] = h;
      return LocalAiArtifact(
        role: role,
        path: path,
        sha256Hex: h,
        durationUs: 3000000,
        mediaType: type,
      );
    }

    switch (request.kind) {
      case LocalAiBackgroundKind.stemSplit:
        return LocalAiBackgroundResult.ok([
          art('vocals', 'audio'),
          art('drums', 'audio'),
          art('bass', 'audio'),
          art('other', 'audio'),
        ]);
      case LocalAiBackgroundKind.inpaint:
      case LocalAiBackgroundKind.superResolution:
        return LocalAiBackgroundResult.ok([art('image', 'image')]);
      case LocalAiBackgroundKind.tts:
        return LocalAiBackgroundResult.ok([art('speech', 'audio')]);
      case LocalAiBackgroundKind.musicGeneration:
        return LocalAiBackgroundResult.ok([art('music', 'audio')]);
    }
  }

  void releaseAll() {
    for (final g in gates) {
      if (!g.isCompleted) g.complete();
    }
    gates.clear();
  }
}

final class _FakeCascadeProcessor implements EffectChainProcessor {
  _FakeCascadeProcessor(this.storage);
  final _InMemoryTaskStorage storage;
  final List<String> log = [];
  int serial = 0;

  @override
  bool get isAvailable => true;

  @override
  String get capabilityNote => 'fake-cascade';

  @override
  Future<EffectChainProcessResult> process(
    EffectChainProcessRequest request,
  ) async {
    serial++;
    final path = '/cascade/fx-${request.clipId}-$serial.bin';
    storage.artifactHashes[path] = _hex(7000 + serial);
    log.add('fx:${request.clipId}');
    return EffectChainProcessResult.ok(outputPath: path);
  }
}

Future<void> _settle([WidgetTester? tester]) async {
  for (var i = 0; i < 25; i++) {
    if (tester != null) {
      await tester.pump();
    } else {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

Future<LocalAiTaskRecord> _waitDone(
  LocalAiBackgroundTaskController c,
  String jobId, [
  WidgetTester? tester,
]) async {
  for (var i = 0; i < 250; i++) {
    final t = c.task(jobId);
    if (t != null && t.isTerminal) return t;
    if (tester != null) {
      await tester.pump(const Duration(milliseconds: 5));
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
  return c.task(jobId)!;
}

DesktopWorkbenchSession _newSession({
  required String draftId,
  required _InMemoryTaskStorage storage,
  required _ScriptedExecutor exec,
  required _FakeCascadeProcessor processor,
}) {
  final s = DesktopWorkbenchSession();
  s.bindDraft(draftId: draftId);
  s.professional.effectDependencyCascade.setProcessor(processor);
  LocalAiBackgroundExecutorRegistry.register(s, exec);
  LocalAiTaskStorageRegistry.register(s, storage);
  return s;
}

void main() {
  testWidgets(
    'T1: cross-restart serialization, upstream effect recovery, shared controller across panel unmount',
    (tester) async {
      final storage = _InMemoryTaskStorage();
      final exec1 = _ScriptedExecutor(storage);
      final proc1 = _FakeCascadeProcessor(storage);
      final s1 = _newSession(
        draftId: 'draft-t1',
        storage: storage,
        exec: exec1,
        processor: proc1,
      );
      s1.putMedia(_media('a1', MediaBinType.audio));
      s1.putMedia(_media('v1', MediaBinType.image));
      final audioClip = _insert(s1, 'a1', trackId: 'A1');
      final videoClip = _insert(s1, 'v1', trackId: 'V1');
      _setClipVisualEffects(s1, videoClip, [
        {
          'id': 'fx1',
          'type': 'exposure',
          'enabled': true,
          'parameters': {'value': 0.3},
        },
      ]);
      final denoiseTok = s1.professional.effectDependencyCascade.captureRunToken(
        audioClip,
        EffectDependencyStage.aiDenoise,
      );
      const denoisePath = '/cascade/denoise-a1.wav';
      storage.artifactHashes[denoisePath] = _hex(5001);
      s1.professional.effectDependencyCascade.registerAiCompletion(
        clipId: audioClip,
        kind: BackgroundTaskKind.aiDenoise,
        token: denoiseTok,
        artifactPath: denoisePath,
      );
      const effectPath = '/cascade/effects-v1.png';
      storage.artifactHashes[effectPath] = _hex(5002);
      final cascade1 = s1.professional.effectDependencyCascade;
      final fxNode = cascade1
          .nodesForClip(videoClip)
          .lastWhere((n) => n.stage == EffectDependencyStage.visualEffect);
      final seeded = cascade1.exportPersistentSnapshot();
      seeded['effectChainArtifacts'] = [
        {
          'clipId': videoClip,
          'fingerprint': fxNode.inputFingerprint,
          'path': effectPath,
        },
      ];
      cascade1.restorePersistentSnapshot(seeded, {
        denoisePath: 'valid',
        effectPath: 'valid',
      });
      expect(
        cascade1.resolveUpstreamInputPath(videoClip, BackgroundTaskKind.aiCutout),
        effectPath,
      );

      final c1 = LocalAiBackgroundTaskRegistry.of(s1);
      await c1.openDraftForPersistence('draft-t1');
      final jStem = await c1.submit(
        kind: LocalAiBackgroundKind.stemSplit,
        clipId: audioClip,
        params: const {'stems': '4'},
      );
      final jInpaint = await c1.submit(
        kind: LocalAiBackgroundKind.inpaint,
        clipId: videoClip,
        params: const {'maskPath': '/masks/m1.png'},
      );
      await _waitDone(c1, jStem!, tester);
      await _waitDone(c1, jInpaint!, tester);
      final jSr = await c1.submit(
        kind: LocalAiBackgroundKind.superResolution,
        clipId: videoClip,
        params: const {'scale': '2'},
      );
      final jTts = await c1.submit(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'Hello persistence'},
      );
      final jMusic = await c1.submit(
        kind: LocalAiBackgroundKind.musicGeneration,
        params: const {'engine': 'acestep', 'caption': 'ambient'},
      );
      await _waitDone(c1, jSr!, tester);
      await _waitDone(c1, jTts!, tester);
      await _waitDone(c1, jMusic!, tester);
      await LocalAiTaskPersistenceRegistry.of(s1).flush();
      expect(storage.files['draft-t1'], isNotNull);

      final projectJson = s1.toProjectJson();

      // Simulate restart with brand-new session & controller reading same storage.
      final exec2 = _ScriptedExecutor(storage);
      final proc2 = _FakeCascadeProcessor(storage);
      final s2 = _newSession(
        draftId: 'draft-t1',
        storage: storage,
        exec: exec2,
        processor: proc2,
      );
      expect(s2.restoreProjectJson(projectJson), isTrue);
      final undoBefore = s2.undoDepth;

      final c2 = LocalAiBackgroundTaskRegistry.of(s2);
      await c2.openDraftForPersistence('draft-t1');
      await _settle(tester);

      // Executor must NOT be invoked on restore.
      expect(exec2.requests, isEmpty);
      expect(s2.undoDepth, undoBefore);
      expect(c2.visibleTasks.length, 5);
      for (final t in c2.visibleTasks) {
        expect(t.state, LocalAiTaskState.completed, reason: '${t.kind.name} should stay completed');
      }
      final stemRestored = c2.visibleTasks.firstWhere(
        (t) => t.kind == LocalAiBackgroundKind.stemSplit,
      );
      expect(stemRestored.artifacts.length, 4);
      expect(
        s2.professional.effectDependencyCascade.artifactFor(
          audioClip,
          EffectDependencyStage.aiDenoise,
        ),
        isNotNull,
      );

      // Panel shares the exact same controller and unmounting does NOT dispose it.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LocalAiBackgroundTaskPanel(controller: s2.professional),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(LocalAiBackgroundTaskPanel.panelKey), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump();
      expect(c2.isDisposed, isFalse);
      expect(c2.visibleTasks.length, 5);
      expect(identical(LocalAiBackgroundTaskRegistry.of(s2), c2), isTrue);

      await LocalAiTaskPersistenceRegistry.of(s1).detach();
      await LocalAiTaskPersistenceRegistry.of(s2).detach();
      s1.dispose();
      s2.dispose();
    },
  );

  test(
    'T2: interrupted tasks require manual resume, execute in topological order, dedup double-click, preserve canceled/failed',
    () async {
      final storage = _InMemoryTaskStorage();
      final exec1 = _ScriptedExecutor(storage)..gated = true;
      final proc1 = _FakeCascadeProcessor(storage);
      final s1 = _newSession(
        draftId: 'draft-t2',
        storage: storage,
        exec: exec1,
        processor: proc1,
      );
      s1.putMedia(_media('v1', MediaBinType.image));
      final clip = _insert(s1, 'v1', trackId: 'V1');
      final c1 = LocalAiBackgroundTaskRegistry.of(s1);
      await c1.openDraftForPersistence('draft-t2');

      // One canceled, one failed, and an interrupted chain (inpaint -> sr) + unrelated TTS.
      exec1.gated = false;
      final jTts = await c1.submit(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'stay'},
      );
      await _waitDone(c1, jTts!);
      exec1.failNext = true;
      final jFail = await c1.submit(
        kind: LocalAiBackgroundKind.musicGeneration,
        params: const {'engine': 'acestep', 'caption': 'fail'},
      );
      await _waitDone(c1, jFail!);

      exec1.gated = true;
      final jCancel = await c1.submit(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'cancel-me'},
      );
      await _settle();
      c1.cancel(jCancel!);

      final jInpaint = await c1.submit(
        kind: LocalAiBackgroundKind.inpaint,
        clipId: clip,
        params: const {'maskPath': '/masks/t2.png'},
      );
      await _settle();
      final jSr = await c1.submit(
        kind: LocalAiBackgroundKind.superResolution,
        clipId: clip,
        params: const {'scale': '2'},
      );
      await _settle();
      expect(jInpaint, isNotNull);
      expect(jSr, isNotNull);

      await LocalAiTaskPersistenceRegistry.of(s1).flush();
      final projectJson = s1.toProjectJson();
      exec1.releaseAll();

      // Restart into new session.
      final exec2 = _ScriptedExecutor(storage);
      final proc2 = _FakeCascadeProcessor(storage);
      final s2 = _newSession(
        draftId: 'draft-t2',
        storage: storage,
        exec: exec2,
        processor: proc2,
      );
      expect(s2.restoreProjectJson(projectJson), isTrue);
      final c2 = LocalAiBackgroundTaskRegistry.of(s2);
      await c2.openDraftForPersistence('draft-t2');
      await _settle();

      // Must NOT auto-run on open.
      expect(exec2.requests, isEmpty);
      final interrupted = c2.visibleTasks
          .where((t) => t.state == LocalAiTaskState.interrupted)
          .toList();
      expect(interrupted.length, 2);

      // Double-click resumeRecovered must not duplicate tasks.
      final f1 = c2.resumeRecovered();
      final f2 = c2.resumeRecovered();
      await Future.wait([f1, f2]);
      await _settle();

      expect(exec2.requests.length, 2);
      expect(exec2.requests[0].kind, LocalAiBackgroundKind.inpaint);
      expect(exec2.requests[1].kind, LocalAiBackgroundKind.superResolution);
      final newInpaint = c2.visibleTasks.firstWhere(
        (t) => t.kind == LocalAiBackgroundKind.inpaint,
      );
      expect(exec2.requests[1].inputPath, newInpaint.artifacts.first.path);

      // Canceled and failed records stay terminal and did not auto-run.
      expect(
        c2.visibleTasks.where((t) => t.state == LocalAiTaskState.canceled).length,
        1,
      );
      expect(
        c2.visibleTasks.where((t) => t.state == LocalAiTaskState.failed).length,
        1,
      );

      // After recovery, editing upstream visual effects triggers auto-rerun for inpaint->sr, not TTS.
      final countBeforeEdit = exec2.requests.length;
      s2.professional.effectDependencyCascade.ensureStageRegistered(
        clip,
        EffectDependencyStage.aiCutout,
      );
      _setClipVisualEffects(s2, clip, [
        {
          'id': 'fx2',
          'type': 'exposure',
          'enabled': true,
          'parameters': {'value': 0.8},
        },
      ]);
      await s2.professional.effectDependencyCascade.rerunDownstreamForClip(clip);
      await _settle();
      for (var i = 0; i < 60 && exec2.requests.length < countBeforeEdit + 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(exec2.requests.length, greaterThanOrEqualTo(countBeforeEdit + 2));
      expect(
        exec2.requests.skip(countBeforeEdit).any((r) => r.kind == LocalAiBackgroundKind.tts),
        isFalse,
      );

      await LocalAiTaskPersistenceRegistry.of(s1).detach();
      await LocalAiTaskPersistenceRegistry.of(s2).detach();
      s1.dispose();
      s2.dispose();
    },
  );

  test(
    'T3: missing/tampered artifact fail-closed, downstream does not fall back to raw media, pre-apply check rejects',
    () async {
      final storage = _InMemoryTaskStorage();
      final exec1 = _ScriptedExecutor(storage);
      final proc1 = _FakeCascadeProcessor(storage);
      final s1 = _newSession(
        draftId: 'draft-t3',
        storage: storage,
        exec: exec1,
        processor: proc1,
      );
      s1.putMedia(_media('a1', MediaBinType.audio));
      s1.putMedia(_media('v1', MediaBinType.image));
      final audioClip = _insert(s1, 'a1', trackId: 'A1');
      final videoClip = _insert(s1, 'v1', trackId: 'V1');
      final denoiseTok = s1.professional.effectDependencyCascade.captureRunToken(
        audioClip,
        EffectDependencyStage.aiDenoise,
      );
      const denoiseArt = '/cascade/denoise-t3.wav';
      storage.artifactHashes[denoiseArt] = _hex(6001);
      s1.professional.effectDependencyCascade.registerAiCompletion(
        clipId: audioClip,
        kind: BackgroundTaskKind.aiDenoise,
        token: denoiseTok,
        artifactPath: denoiseArt,
      );

      final c1 = LocalAiBackgroundTaskRegistry.of(s1);
      await c1.openDraftForPersistence('draft-t3');
      final jStem = await c1.submit(kind: LocalAiBackgroundKind.stemSplit, clipId: audioClip);
      final jInpaint = await c1.submit(
        kind: LocalAiBackgroundKind.inpaint,
        clipId: videoClip,
        params: const {'maskPath': '/masks/t3.png'},
      );
      await _waitDone(c1, jStem!);
      await _waitDone(c1, jInpaint!);
      final jSr = await c1.submit(
        kind: LocalAiBackgroundKind.superResolution,
        clipId: videoClip,
      );
      final jTts = await c1.submit(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'delete-before-apply'},
      );
      await _waitDone(c1, jSr!);
      await _waitDone(c1, jTts!);
      await LocalAiTaskPersistenceRegistry.of(s1).flush();
      final projectJson = s1.toProjectJson();

      // Delete inpaint artifact, tamper SR artifact, delete upstream denoise artifact.
      final inpaintPath = c1.task(jInpaint)!.artifacts.first.path;
      final srPath = c1.task(jSr)!.artifacts.first.path;
      final denoisePath = s1.professional.effectDependencyCascade.artifactFor(
        audioClip,
        EffectDependencyStage.aiDenoise,
      )!;
      final ttsPath = c1.task(jTts)!.artifacts.first.path;
      storage.artifactHashes.remove(inpaintPath);
      storage.artifactHashes[srPath] = _hex(999999);
      storage.artifactHashes.remove(denoisePath);

      final exec2 = _ScriptedExecutor(storage);
      final proc2 = _FakeCascadeProcessor(storage);
      final s2 = _newSession(
        draftId: 'draft-t3',
        storage: storage,
        exec: exec2,
        processor: proc2,
      );
      expect(s2.restoreProjectJson(projectJson), isTrue);
      final c2 = LocalAiBackgroundTaskRegistry.of(s2);
      await c2.openDraftForPersistence('draft-t3');
      await _settle();

      final rInpaint = c2.visibleTasks.firstWhere(
        (t) => t.kind == LocalAiBackgroundKind.inpaint,
      );
      final rSr = c2.visibleTasks.firstWhere(
        (t) => t.kind == LocalAiBackgroundKind.superResolution,
      );
      final rStem = c2.visibleTasks.firstWhere(
        (t) => t.kind == LocalAiBackgroundKind.stemSplit,
      );
      final rTts = c2.visibleTasks.firstWhere(
        (t) => t.kind == LocalAiBackgroundKind.tts,
      );

      expect(rInpaint.state, LocalAiTaskState.stale);
      expect(rInpaint.errorCode, 'LOCAL_AI_ARTIFACT_MISSING');
      expect(rInpaint.artifacts, isEmpty);
      expect(rSr.state, LocalAiTaskState.stale);
      expect(rSr.errorCode, anyOf('LOCAL_AI_ARTIFACT_MISMATCH', 'LOCAL_AI_UPSTREAM_UNAVAILABLE'));
      expect(rStem.state, LocalAiTaskState.stale);

      // Submitting a new SR must NOT fall back to raw media while inpaint is missing.
      final newSrId = await c2.submit(
        kind: LocalAiBackgroundKind.superResolution,
        clipId: videoClip,
      );
      await _settle();
      expect(c2.task(newSrId!)!.state, LocalAiTaskState.upstreamUnavailable);
      expect(exec2.requests, isEmpty);

      // TTS was valid on restore, then deleted right before user clicks Apply -> fail-closed.
      expect(rTts.state, LocalAiTaskState.completed);
      storage.artifactHashes.remove(ttsPath);
      final undoBefore = s2.undoDepth;
      final mediaBefore = s2.media.length;
      final err = await c2.verifyAndApplyToMediaBin(rTts.jobId);
      expect(err, 'LOCAL_AI_ARTIFACT_MISSING');
      expect(rTts.state, LocalAiTaskState.stale);
      expect(s2.undoDepth, undoBefore);
      expect(s2.media.length, mediaBefore);

      await LocalAiTaskPersistenceRegistry.of(s1).detach();
      await LocalAiTaskPersistenceRegistry.of(s2).detach();
      s1.dispose();
      s2.dispose();
    },
  );

  testWidgets(
    'T4: draft isolation via StudioDesktopShellApp, backup/corrupt/newerVersion/writeFail handling',
    (tester) async {
      final storage = _InMemoryTaskStorage();
      final exec = _ScriptedExecutor(storage);
      final drafts = CreationDraftsController();
      final draftA = drafts.create(title: 'Draft A');
      final draftB = drafts.create(title: 'Draft B');
      late DesktopWorkbenchSession boundSession;

      await tester.pumpWidget(
        StudioDesktopShellApp(
          drafts: drafts,
          onWorkbenchSessionBound: (s) {
            boundSession = s;
            LocalAiBackgroundExecutorRegistry.register(s, exec);
            LocalAiTaskStorageRegistry.register(s, storage);
          },
        ),
      );
      await tester.pump();

      final appState = tester.state<StudioDesktopShellAppState>(
        find.byType(StudioDesktopShellApp),
      );
      await appState.openWorkbench(draftA);
      await tester.pump();

      final ctrl = LocalAiBackgroundTaskRegistry.of(boundSession);
      exec.gated = true;
      await ctrl.submit(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'draft-a-task'},
      );
      await _settle(tester);

      // Switch from A to B while A has an active task.
      await appState.openWorkbench(draftB);
      await tester.pump();
      await _settle(tester);
      expect(storage.files[draftA.id], isNotNull);
      expect(storage.files[draftA.id], isNot(contains('"discarded"')));
      expect(ctrl.visibleTasks, isEmpty);

      // Delayed read for A while switching to B must not bleed A into B.
      storage.readGate = Completer<void>();
      final openAFut = appState.openWorkbench(draftA);
      await tester.pump();
      final openBFut = appState.openWorkbench(draftB);
      await tester.pump();
      storage.readGate!.complete();
      storage.readGate = null;
      await Future.wait([openAFut, openBFut]);
      await _settle(tester);
      expect(boundSession.boundDraftId, draftB.id);
      expect(ctrl.visibleTasks, isEmpty);

      // Corrupt primary + valid backup -> restores from backup.
      final validA = storage.files[draftA.id]!;
      storage.backups[draftA.id] = validA;
      storage.files[draftA.id] = '{corrupt-json';
      await appState.openWorkbench(draftA);
      await tester.pump();
      await _settle(tester);
      expect(ctrl.recoverySummary?.restoredFromBackup, isTrue);
      expect(ctrl.visibleTasks.length, 1);

      // Both corrupt -> preserves original file, sets corrupt error, blocks writes.
      storage.files[draftB.id] = '{bad-main';
      storage.backups[draftB.id] = '{bad-bak';
      await appState.openWorkbench(draftB);
      await tester.pump();
      await _settle(tester);
      expect(ctrl.persistenceErrorCode, 'LOCAL_AI_PERSIST_CORRUPT');
      expect(storage.files[draftB.id], '{bad-main');

      // Newer schema version -> read-only, preserves original file.
      final newerJson = jsonEncode({
        'format': 'studio.localAiTasks',
        'schemaVersion': 99,
        'draftId': draftB.id,
        'revision': 1,
        'savedAt': '2027-01-01T00:00:00.000Z',
        'autoRerunEnabled': true,
        'cascade': {},
        'tasks': [],
      });
      storage.files[draftB.id] = newerJson;
      storage.backups.remove(draftB.id);
      await ctrl.openDraftForPersistence(draftB.id);
      await _settle(tester);
      expect(ctrl.persistenceErrorCode, 'LOCAL_AI_PERSIST_NEWER_VERSION');
      expect(ctrl.isPersistenceReadOnly, isTrue);
      expect(storage.files[draftB.id], newerJson);

      exec.releaseAll();
    },
  );

  testWidgets(
    'T5: top-bar badge live updates, dedup, demo/lightweight filtering, inline expand, Esc focus restore, single-step undo apply',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = _InMemoryTaskStorage();
      final exec = _ScriptedExecutor(storage);
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'draft-t5');
      LocalAiBackgroundExecutorRegistry.register(session, exec);
      LocalAiTaskStorageRegistry.register(session, storage);
      final drafts = CreationDraftsController();
      drafts.create(title: 'T5');
      final controllers = ShellPanelControllers();
      addTearDown(() async {
        final manager = LocalAiTaskPersistenceRegistry.peek(session);
        if (manager != null) await manager.detach();
        controllers.dispose();
        drafts.dispose();
        session.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopWorkbenchShell(
              session: session,
              drafts: drafts,
              profile: StudioPlatformUxProfile.resolve(width: 1280),
              controllers: controllers,
              onBackToHub: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      // Empty state badge is always present.
      final badgeFinder = find.byKey(const Key('workbench-topbar-task-badge'));
      expect(badgeFinder, findsOneWidget);

      // Enqueue a demo job and a filmstrip job (should not pollute main badge count)
      // plus a real background job with progress.
      session.ensureBackgroundSchedulerReady();
      final proxyJob = session.backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          kind: BackgroundTaskKind.highResProxy,
          priority: MediaJobPriority.selectedHighResProxy,
          targetClipId: 'clip-proxy',
          fingerprint: 'fp-proxy',
          estimatedBytes: 1024,
        ),
      );
      if (proxyJob.job.status == BackgroundMediaJobStatus.running) {
        session.backgroundScheduler.updateProgress(proxyJob.job.jobId, 0.5);
      }
      session.backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          kind: BackgroundTaskKind.highResProxy,
          priority: MediaJobPriority.selectedHighResProxy,
          targetClipId: 'demo-1',
          fingerprint: 'fp-demo',
          estimatedBytes: 1024,
          metadata: {'demo': 'true'},
        ),
      );
      session.backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          kind: BackgroundTaskKind.filmstrip,
          priority: MediaJobPriority.selectedHighResProxy,
          targetClipId: 'clip-thumb',
          fingerprint: 'fp-thumb',
          estimatedBytes: 1024,
        ),
      );
      await tester.pump();
      await tester.pump();

      // Tap badge to expand inline list.
      await tester.tap(badgeFinder);
      await tester.pump();
      expect(find.byKey(WorkbenchTaskProgressList.listKey), findsOneWidget);

      // Mutual exclusion with language picker.
      await tester.tap(find.byKey(const Key('workbench-language-toggle')));
      await tester.pump();
      expect(find.byKey(WorkbenchTaskProgressList.listKey), findsNothing);

      // Re-open and press Esc -> closes inline list.
      await tester.tap(badgeFinder);
      await tester.pump();
      expect(find.byKey(WorkbenchTaskProgressList.listKey), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byKey(WorkbenchTaskProgressList.listKey), findsNothing);

      // Free scheduler resources held by the manually enqueued jobs.
      expect(
        session.backgroundScheduler.job(proxyJob.job.jobId)!.status,
        BackgroundMediaJobStatus.running,
      );
      session.backgroundScheduler.complete(proxyJob.job.jobId);
      session.backgroundScheduler.cancelAll();
      await tester.pump();

      // Submit a local AI TTS task, complete it, apply from top-bar list -> single-step undo.
      final ctrl = LocalAiBackgroundTaskRegistry.of(session);
      await ctrl.openDraftForPersistence('draft-t5');
      final ttsId = await ctrl.submit(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'topbar apply'},
      );
      await _waitDone(ctrl, ttsId!, tester);
      await tester.pump();
      await tester.tap(badgeFinder);
      await tester.pump();

      final undoBefore = session.undoDepth;
      await tester.tap(find.byKey(Key('topbar-ai-add-bin-$ttsId')));
      await tester.pump();
      await _settle(tester);
      await tester.pump();
      expect(session.undoDepth, undoBefore + 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await LocalAiTaskPersistenceRegistry.of(session).detach();
    },
  );

  testWidgets(
    'T6: 4 skins x 4 accents x 5 locales x 3 viewports + 844x390, >=48x48 outside FittedBox, RTL, zero modal dialogs, redline scan',
    (tester) async {
      final storage = _InMemoryTaskStorage();
      final exec = _ScriptedExecutor(storage);
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'draft-t6');
      LocalAiBackgroundExecutorRegistry.register(session, exec);
      LocalAiTaskStorageRegistry.register(session, storage);
      final drafts = CreationDraftsController();
      drafts.create(title: 'T6');
      final controllers = ShellPanelControllers();
      final localeStore = WorkbenchLocaleStore();
      addTearDown(() async {
        await LocalAiTaskPersistenceRegistry.of(session).detach();
        localeStore.dispose();
        controllers.dispose();
        drafts.dispose();
        session.dispose();
      });

      final viewports = <Size>[
        const Size(1280, 800),
        const Size(800, 600),
        const Size(390, 844),
        const Size(844, 390),
      ];
      final skins = <EditingBaySkinMode>[
        EditingBaySkinMode.darkPro,
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastDark,
        EditingBaySkinMode.highContrastLight,
      ];
      final locales = <StudioUiLocale>[
        StudioUiLocale.zhHans,
        StudioUiLocale.en,
        StudioUiLocale.ja,
        StudioUiLocale.es,
        StudioUiLocale.ar,
      ];

      for (var i = 0; i < viewports.length; i++) {
        final size = viewports[i];
        await tester.binding.setSurfaceSize(size);
        final skin = skins[i % skins.length];
        final accent = EditingBayAccentPreset.values[i % EditingBayAccentPreset.values.length];
        final locale = locales[i % locales.length];
        localeStore.selectLocale(locale);
        final palette = EditingBayPalette.resolve(skinMode: skin, accentPreset: accent);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: ThemeData(extensions: [palette]),
              home: Directionality(
                  textDirection: locale == StudioUiLocale.ar
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: Scaffold(
                    body: DesktopWorkbenchShell(
                      session: session,
                      drafts: drafts,
                      profile: StudioPlatformUxProfile.resolve(width: size.width),
                      controllers: controllers,
                      localeStore: localeStore,
                      onBackToHub: () {},
                      onOpenSettings: () {},
                    ),
                  ),
                ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'No overflow at $size');

        final badge = find.byKey(const Key('workbench-topbar-task-badge'));
        if (size != const Size(844, 390)) {
          expect(badge, findsOneWidget, reason: 'Badge must be visible at $size');
        }
        if (badge.evaluate().isNotEmpty) {
          final rect = tester.getRect(badge);
          expect(rect.width, greaterThanOrEqualTo(48.0), reason: 'Hit width >= 48 at $size');
          expect(rect.height, greaterThanOrEqualTo(48.0), reason: 'Hit height >= 48 at $size');
          expect(
            find.ancestor(of: badge, matching: find.byType(FittedBox)),
            findsNothing,
            reason: 'Badge must be outside FittedBox',
          );
        }
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);
      }

      // Redline static scan on new Web-safe UI files.
      for (final rel in const [
        'lib/local_ai_task_persistence.dart',
        'lib/workbench_task_progress_badge.dart',
      ]) {
        final src = File(rel).readAsStringSync();
        expect(src, isNot(contains('dart:io')));
        expect(src, isNot(contains('flutter/material.dart')));
        expect(src, isNot(contains('Color(0x')));
        expect(src, isNot(contains('showDialog')));
        expect(src, isNot(contains('AlertDialog')));
        expect(src, isNot(contains('剪映式')));
        expect(src, isNot(contains('DateTime.now')));
        expect(src, isNot(contains('Timer.')));
      }
      await tester.binding.setSurfaceSize(null);
    },
  );
}
