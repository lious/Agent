import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/local_ai_background_task_i18n.dart';
import 'package:studio_editor_ui/local_ai_background_task_panel.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

String _hex(int seed) => seed.toRadixString(16).padLeft(64, '0');

MediaBinEntry _media(String id, MediaBinType type, {String hash = _hashA}) => MediaBinEntry(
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

void _setClipVisualEffects(DesktopWorkbenchSession session, String clipId, List<Map<String, Object?>> effects) {
  final prev = Map<String, dynamic>.from(session.professionalPanelPreview);
  final nle = Map<String, dynamic>.from((prev['nleDocument'] as Map?) ?? <String, dynamic>{});
  final clips = List<Map<String, dynamic>>.from(((nle['clips'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)));
  final existingIdx = clips.indexWhere((c) => c['id'] == clipId);
  final prevClipIds = existingIdx >= 0 ? ((clips[existingIdx]['effectIds'] as List?) ?? const []).map((e) => e.toString()).toSet() : <String>{};
  final effectIds = effects.map((e) => e['id'] as String).toList();
  final clipMap = existingIdx >= 0 ? Map<String, dynamic>.from(clips[existingIdx]) : <String, dynamic>{'id': clipId};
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

final class _FakeExecutor implements LocalAiBackgroundExecutor {
  _FakeExecutor();
  final List<LocalAiBackgroundRequest> requests = [];
  final List<Completer<void>> gates = [];
  bool gated = false;
  bool failNext = false;
  int serial = 0;

  @override
  bool get isAvailable => true;
  @override
  String get capabilityNote => 'fake';

  @override
  Future<LocalAiBackgroundResult> run(LocalAiBackgroundRequest request) async {
    requests.add(request);
    if (gated) {
      final gate = Completer<void>();
      gates.add(gate);
      await Future.any([gate.future, request.cancelled]);
    }
    if (failNext) {
      failNext = false;
      return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_FAILED');
    }
    serial++;
    LocalAiArtifact art(String role, String type) => LocalAiArtifact(
      role: role,
      path: '/out/${request.kind.name}-$role-$serial',
      sha256Hex: _hex(serial * 10 + role.length),
      durationUs: 3000000,
      mediaType: type,
    );
    switch (request.kind) {
      case LocalAiBackgroundKind.stemSplit:
        return LocalAiBackgroundResult.ok([art('vocals', 'audio'), art('drums', 'audio'), art('bass', 'audio'), art('other', 'audio')]);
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

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<LocalAiTaskRecord> _waitDone(LocalAiBackgroundTaskController c, String jobId) async {
  for (var i = 0; i < 200; i++) {
    final t = c.task(jobId);
    if (t != null && t.state != LocalAiTaskState.queued && t.state != LocalAiTaskState.running) return t;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return c.task(jobId)!;
}

BackgroundTaskKind _expectedKind(LocalAiBackgroundKind k) => switch (k) {
  LocalAiBackgroundKind.stemSplit => BackgroundTaskKind.aiStemSplit,
  LocalAiBackgroundKind.inpaint => BackgroundTaskKind.aiInpaint,
  LocalAiBackgroundKind.superResolution => BackgroundTaskKind.aiSuperResolution,
  LocalAiBackgroundKind.tts => BackgroundTaskKind.aiTts,
  LocalAiBackgroundKind.musicGeneration => BackgroundTaskKind.localMusicGeneration,
};

void main() {
  test('T1 five kinds enqueue on shared scheduler without blocking', () async {
    final s = DesktopWorkbenchSession();
    final exec = _FakeExecutor()..gated = true;
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    for (final kind in LocalAiBackgroundKind.values) {
      final params = <String, String>{
        if (kind == LocalAiBackgroundKind.inpaint) 'maskPath': '/masks/m.png',
        if (kind == LocalAiBackgroundKind.tts) 'text': '你好',
      };
      var returned = false;
      final future = c.submit(kind: kind, inputPath: '/media/in', params: params).then((id) {
        returned = true;
        return id;
      });
      await _settle();
      expect(returned, isTrue, reason: 'submit must return before executor finishes for $kind');
      final jobId = await future;
      expect(jobId, isNotNull);
      final job = s.backgroundScheduler.job(jobId!);
      expect(job, isNotNull);
      expect(job!.kind, _expectedKind(kind));
      expect(job.userInitiated, isTrue);
    }
    // The shared scheduler may run jobs serially, so later jobs only reach the
    // gate after earlier ones finish. Keep releasing until every task settles.
    for (var i = 0; i < 200; i++) {
      exec.releaseAll();
      await _settle();
      if (c.tasks.every((t) => t.state == LocalAiTaskState.completed)) break;
    }
    for (final t in c.tasks) {
      final done = await _waitDone(c, t.jobId);
      expect(done.state, LocalAiTaskState.completed);
    }
    expect(c.tasks.length, 5);
  });

  test('T2 parameters are forwarded and validated', () async {
    final s = DesktopWorkbenchSession();
    final exec = _FakeExecutor();
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    final a = await c.submit(kind: LocalAiBackgroundKind.inpaint, inputPath: '/media/p.png', params: {'maskPath': '/masks/m.png'});
    final b = await c.submit(kind: LocalAiBackgroundKind.tts, params: {'text': '朗读这段话'});
    final m = await c.submit(kind: LocalAiBackgroundKind.musicGeneration, params: {'engine': 'yue2', 'lyrics': '自定义歌词', 'style': 'lofi'});
    for (final id in [a, b, m]) {
      expect(id, isNotNull);
      await _waitDone(c, id!);
    }
    expect(exec.requests.firstWhere((r) => r.kind == LocalAiBackgroundKind.inpaint).params['maskPath'], '/masks/m.png');
    expect(exec.requests.firstWhere((r) => r.kind == LocalAiBackgroundKind.tts).params['text'], '朗读这段话');
    final music = exec.requests.firstWhere((r) => r.kind == LocalAiBackgroundKind.musicGeneration).params;
    expect(music['engine'], 'yue2');
    expect(music['lyrics'], '自定义歌词');
    final before = exec.requests.length;
    expect(await c.submit(kind: LocalAiBackgroundKind.inpaint, inputPath: '/media/p.png'), isNull);
    expect(c.lastErrorCode, 'LOCAL_AI_MASK_REQUIRED');
    expect(await c.submit(kind: LocalAiBackgroundKind.tts, params: {'text': '  '}), isNull);
    expect(c.lastErrorCode, 'LOCAL_AI_TEXT_REQUIRED');
    expect(exec.requests.length, before);
  });

  test('T3 cancel and retry', () async {
    final s = DesktopWorkbenchSession();
    final exec = _FakeExecutor()..gated = true;
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    final id = await c.submit(kind: LocalAiBackgroundKind.tts, params: {'text': 'hello'});
    expect(id, isNotNull);
    await _settle();
    c.cancel(id!);
    exec.releaseAll();
    await _settle();
    expect(c.task(id)!.state, LocalAiTaskState.canceled);
    expect(c.task(id)!.artifacts, isEmpty);

    exec.gated = false;
    exec.failNext = true;
    final failed = await c.submit(kind: LocalAiBackgroundKind.musicGeneration);
    expect(failed, isNotNull);
    final f = await _waitDone(c, failed!);
    expect(f.state, LocalAiTaskState.failed);
    final retried = await c.retry(failed);
    expect(retried, isNotNull);
    expect(retried, isNot(failed));
    expect(c.task(retried!)!.previousJobId, failed);
    expect((await _waitDone(c, retried)).state, LocalAiTaskState.completed);
  });

  test('T4 stem split keeps every stem', () async {
    final s = DesktopWorkbenchSession();
    s.putMedia(_media('song', MediaBinType.audio));
    final clip = _insert(s, 'song', trackId: 'A1');
    final exec = _FakeExecutor();
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    final id = await c.submit(kind: LocalAiBackgroundKind.stemSplit, clipId: clip);
    expect(id, isNotNull);
    final done = await _waitDone(c, id!);
    expect(done.artifacts.map((a) => a.role).toList(), ['vocals', 'drums', 'bass', 'other']);
    expect(c.applyToMediaBin(id), isNull);
    for (final a in done.artifacts) {
      expect(s.media.any((m) => m.source.uri == a.path), isTrue, reason: a.role);
    }
  });

  test('T5 upstream effect change cascades to downstream local AI tasks', () async {
    final s = DesktopWorkbenchSession();
    s.putMedia(_media('pic', MediaBinType.image));
    final clip = _insert(s, 'pic');
    final cascade = s.professional.effectDependencyCascade;
    cascade.autoRerunEnabled = false;
    final exec = _FakeExecutor();
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    _setClipVisualEffects(s, clip, [
      {'id': 'fx-blur', 'type': 'blur', 'enabled': true, 'parameters': {'radius': 4}},
    ]);
    // Visual effects exist but no effect-chain artifact: must not fall back to raw media.
    final blocked = await c.submit(kind: LocalAiBackgroundKind.inpaint, clipId: clip, params: {'maskPath': '/m.png'});
    if (blocked != null) {
      final b = await _waitDone(c, blocked);
      expect(b.state, LocalAiTaskState.upstreamUnavailable);
    } else {
      expect(c.lastErrorCode, 'LOCAL_AI_UPSTREAM_UNAVAILABLE');
    }
    expect(exec.requests.where((r) => r.inputPath == '/media/pic'), isEmpty);

    _setClipVisualEffects(s, clip, const []);
    final inp = await c.submit(kind: LocalAiBackgroundKind.inpaint, clipId: clip, params: {'maskPath': '/m.png'});
    final sr = await c.submit(kind: LocalAiBackgroundKind.superResolution, clipId: clip);
    final tts = await c.submit(kind: LocalAiBackgroundKind.tts, clipId: clip, params: {'text': 'hi'});
    expect(inp, isNotNull);
    expect(sr, isNotNull);
    expect(tts, isNotNull);
    expect((await _waitDone(c, inp!)).state, LocalAiTaskState.completed);
    expect((await _waitDone(c, sr!)).state, LocalAiTaskState.completed);
    expect((await _waitDone(c, tts!)).state, LocalAiTaskState.completed);
    final srReq = exec.requests.lastWhere((r) => r.kind == LocalAiBackgroundKind.superResolution);
    expect(srReq.inputPath, c.task(inp)!.artifacts.single.path, reason: 'super resolution follows inpaint');
    final srJob = s.backgroundScheduler.job(sr)!;
    expect(srJob.dependsOn, contains(inp));

    _setClipVisualEffects(s, clip, [
      {'id': 'fx-blur', 'type': 'blur', 'enabled': true, 'parameters': {'radius': 9}},
    ]);
    await _settle();
    expect(c.task(inp)!.state, LocalAiTaskState.stale);
    expect(c.task(sr)!.state, LocalAiTaskState.stale);
    expect(c.task(tts)!.state, LocalAiTaskState.completed, reason: 'tts does not depend on visual effects');

    s.undo();
    await _settle();
    expect(c.task(inp)!.state, LocalAiTaskState.completed, reason: 'undo restores matching fingerprint');
    s.redo();
    await _settle();
    expect(c.task(inp)!.state, LocalAiTaskState.stale);
  });

  test('T6 applying results is one undo step', () async {
    final s = DesktopWorkbenchSession();
    s.putMedia(_media('song', MediaBinType.audio));
    final clip = _insert(s, 'song', trackId: 'A1');
    final exec = _FakeExecutor();
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    final id = (await c.submit(kind: LocalAiBackgroundKind.stemSplit, clipId: clip))!;
    await _waitDone(c, id);
    final mediaBefore = s.media.length;
    final clipsBefore = s.clips.length;
    final undoBefore = s.undoDepth;
    expect(c.applyToTimeline(id, trackId: 'A1'), isNull);
    expect(s.media.length, mediaBefore + 4);
    expect(s.clips.length, clipsBefore + 4);
    expect(s.undoDepth, undoBefore + 1);
    s.undo();
    expect(s.media.length, mediaBefore);
    expect(s.clips.length, clipsBefore);
    s.redo();
    expect(s.media.length, mediaBefore + 4);
    expect(s.clips.length, clipsBefore + 4);

    final undoAfterRedo = s.undoDepth;
    expect(c.applyToMediaBin(id), isNull);
    expect(s.media.length, mediaBefore + 4);
    expect(s.undoDepth, undoAfterRedo, reason: 'duplicate add leaves no empty undo entry');

    s.setTrack('A1', locked: true);
    final depthLocked = s.undoDepth;
    expect(c.applyToTimeline(id, trackId: 'A1'), 'LOCAL_AI_TRACK_LOCKED');
    expect(s.undoDepth, depthLocked);
    s.setTrack('A1', locked: false);

    s.beginPanelSession(label: 'panel');
    expect(c.applyToMediaBin(id), 'LOCAL_AI_PANEL_SESSION_ACTIVE');
    s.cancelPanelSession();
  });

  test('T7 unavailable executor and stale results cannot be applied', () async {
    final s = DesktopWorkbenchSession();
    final c0 = LocalAiBackgroundTaskController(session: s);
    expect(await c0.submit(kind: LocalAiBackgroundKind.tts, params: {'text': 'x'}), isNull);
    expect(c0.lastErrorCode, 'LOCAL_RUNTIME_UNAVAILABLE');
    c0.dispose();

    s.putMedia(_media('pic', MediaBinType.image));
    final clip = _insert(s, 'pic');
    s.professional.effectDependencyCascade.autoRerunEnabled = false;
    final exec = _FakeExecutor();
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    final c = LocalAiBackgroundTaskController(session: s);
    addTearDown(() {
      c.dispose();
      s.dispose();
    });
    final id = (await c.submit(kind: LocalAiBackgroundKind.superResolution, clipId: clip))!;
    await _waitDone(c, id);
    s.replaceMedia('pic', _media('pic', MediaBinType.image, hash: _hashB));
    await _settle();
    expect(c.task(id)!.state, LocalAiTaskState.stale);
    expect(c.applyToMediaBin(id), 'LOCAL_AI_TASK_NOT_READY');
  });

  testWidgets('T8 panel mounts, localizes, supports RTL and dynamic skin', (tester) async {
    final s = DesktopWorkbenchSession();
    final exec = _FakeExecutor();
    LocalAiBackgroundExecutorRegistry.register(s, exec);
    addTearDown(s.dispose);
    expect(LocalAiBackgroundStrings.isComplete, isTrue);

    Future<void> pump(StudioUiLocale locale, EditingBaySkinMode skin, double width) async {
      final store = WorkbenchLocaleStore(initial: locale);
      await tester.binding.setSurfaceSize(Size(width, 1600));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [EditingBayPalette.resolve(skinMode: skin, accentPreset: EditingBayAccentPreset.iceBlue)]),
          home: WorkbenchLocaleHost(
            store: store,
            builder: (context) => Scaffold(
              body: SingleChildScrollView(
                child: Column(children: [LocalAiBackgroundTaskPanel(controller: s.professional)]),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pump(StudioUiLocale.zhHans, EditingBaySkinMode.darkPro, 1280);
    expect(find.byKey(LocalAiBackgroundTaskPanel.panelKey), findsOneWidget);
    expect(find.text('后台处理'), findsOneWidget);
    expect(find.text('还没有本地 AI 任务'), findsOneWidget);
    await tester.tap(find.byKey(const Key('a4-local-ai-kind-tts')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('a4-local-ai-tts-text')), '你好世界');
    await tester.tap(find.byKey(const Key('a4-local-ai-submit')));
    await tester.pumpAndSettle();
    expect(exec.requests.single.params['text'], '你好世界');
    expect(find.text('已完成，待添加'), findsOneWidget);
    expect(find.text('添加到素材库'), findsOneWidget);

    for (final locale in StudioUiLocale.values) {
      for (final skin in EditingBaySkinMode.values) {
        for (final width in [1280.0, 800.0, 390.0]) {
          await pump(locale, skin, width);
          expect(tester.takeException(), isNull, reason: '$locale $skin $width');
          final strings = LocalAiBackgroundStrings(locale);
          expect(find.text(strings.text(LocalAiTextKey.title)), findsOneWidget);
          if (locale == StudioUiLocale.ar) {
            expect(Directionality.of(tester.element(find.byKey(LocalAiBackgroundTaskPanel.panelKey))), TextDirection.rtl);
          }
        }
      }
    }
    final mounted = find.byType(ProfessionalEditingToolbar, skipOffstage: false);
    expect(mounted, isNotNull);
  });
}
