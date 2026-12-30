import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _hashC = 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

MediaBinEntry _media(
  String id, {
  String hash = _hashA,
  String? uri,
  bool offline = false,
  List<ProxyArtifact> proxies = const [],
  ProxyMode? proxyOverride,
  int durationUs = 20000000,
}) => MediaBinEntry(
  name: '$id.mp4',
  type: MediaBinType.video,
  offline: offline,
  proxies: proxies,
  proxyOverride: proxyOverride,
  source: MediaCacheSource(
    assetId: id,
    uri: uri ?? '/media/$id.mp4',
    sourceHash: hash,
    durationUs: durationUs,
    sampleRate: 48000,
    channels: 2,
  ),
);

ProxyArtifact _proxy(String id) => ProxyArtifact(
  uri: 'proxy/${id}_half.mp4',
  sourceHash: _hashA,
  hash: _hashB,
  mode: ProxyMode.half,
  width: 640,
  height: 360,
);

String _enqueueUserExport(DesktopWorkbenchSession session) {
  session.ensureBackgroundSchedulerReady();
  final nowUtc = session.backgroundSchedulerClock().toUtc();
  final res = session.backgroundScheduler.enqueue(
    BackgroundMediaJobRequest(
      fingerprint:
          'export:user:${nowUtc.microsecondsSinceEpoch}:${session.backgroundScheduler.snapshot().jobs.length}',
      priority: MediaJobPriority.playheadDirtyPrerender,
      kind: BackgroundTaskKind.exportRender,
      userInitiated: true,
      estimatedBytes: 1024 * 1024,
      createdAt: nowUtc,
      metadata: const {'titleZh': '用户导出'},
    ),
  );
  session.backgroundScheduler.setUserExportActive(true);
  session.professional.backgroundCoordinator.reconcileWithScheduler();
  return res.job.jobId;
}

void _finishUserExport(DesktopWorkbenchSession session, String exportJobId) {
  final job = session.backgroundScheduler.job(exportJobId);
  if (job != null && job.status.isActive) {
    if (job.status == BackgroundMediaJobStatus.running) {
      session.backgroundScheduler.complete(exportJobId);
    } else {
      session.backgroundScheduler.cancel(exportJobId);
    }
  }
  session.backgroundScheduler.setUserExportActive(false);
  session.professional.backgroundCoordinator.reconcileWithScheduler();
}

final class _ControllableAsr implements LocalAsrTranscriber {
  _ControllableAsr(this.handler);
  final Future<AsrTranscriptionResult> Function(AsrTranscriptionRequest) handler;
  int calls = 0;
  final paths = <String>[];

  @override
  bool get supportsLocalInference => true;
  @override
  String get capabilityNote => 'fake whisper';
  @override
  Future<AsrTranscriptionResult> transcribe(AsrTranscriptionRequest request) {
    calls++;
    paths.add(request.mediaPath);
    return handler(request);
  }
}

final class _ControllableVision implements motion.LocalVisionTracker {
  _ControllableVision(this.handler);
  final Future<motion.VisionTrackResult> Function(motion.VisionTrackRequest)
  handler;
  int calls = 0;

  @override
  String get runnerId => 'fake.vision';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get availabilityNote => 'fake vision';
  @override
  Future<motion.VisionTrackResult> track(motion.VisionTrackRequest request) {
    calls++;
    return handler(request);
  }
}

final class _ControllableMatter implements motion.LocalPortraitMatter {
  _ControllableMatter(this.handler);
  final Future<motion.PortraitMatteResult> Function(motion.PortraitMatteRequest)
  handler;
  int calls = 0;

  @override
  String get runnerId => 'fake.matter';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get availabilityNote => 'fake matter';
  @override
  Future<motion.PortraitMatteResult> matte(motion.PortraitMatteRequest request) {
    calls++;
    return handler(request);
  }
}

final class _ControllableVoice implements audio.LocalVoiceEnhancer {
  _ControllableVoice(this.handler);
  final Future<audio.VoiceEnhanceResult> Function(audio.VoiceEnhanceRequest)
  handler;
  int calls = 0;

  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get engineId => 'fake.voice';
  @override
  String get capabilityNote => 'fake voice';
  @override
  Future<audio.VoiceEnhanceResult> enhance(audio.VoiceEnhanceRequest request) {
    calls++;
    return handler(request);
  }
}

final class _ControllableSceneCut implements nle.LocalSceneCutDetector {
  _ControllableSceneCut(this.handler);
  final Future<nle.SceneCutDetectResult> Function(nle.SceneCutDetectRequest)
  handler;
  int calls = 0;

  @override
  String get engineId => 'fake.scene';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => false;
  @override
  String get availabilityNote => 'fake scene';
  @override
  Future<nle.SceneCutDetectResult> detect(nle.SceneCutDetectRequest request) {
    calls++;
    return handler(request);
  }
}

AsrTranscriptionResult _okAsr({String text = 'hello world'}) =>
    AsrTranscriptionResult(
      status: LocalAsrStatus.ok,
      model: 'tiny',
      language: 'en',
      elapsedMs: 12,
      words: [
        for (var i = 0; i < text.split(' ').length; i++)
          AsrWordToken(
            text: text.split(' ')[i],
            startMs: i * 400,
            endMs: (i + 1) * 400,
            confidence: 0.95,
          ),
      ],
    );

motion.VisionTrackResult _okVision() => motion.VisionTrackResult(
  available: true,
  status: motion.VisionTrackStatus.available,
  runnerId: 'fake.vision',
  modelId: 'yolov8',
  performsModelInference: true,
  frames: [
    motion.VisionTrackFrame(
      timeMs: 0,
      box: motion.VisionDetectionBox(0.25, 0.2, 0.3, 0.5),
      confidence: 0.9,
      label: 'person',
      source: 'fake',
    ),
  ],
);

motion.PortraitMatteResult _okMatte(motion.BackgroundReplacementSpec bg) =>
    motion.PortraitMatteResult(
      available: true,
      status: motion.PortraitMatteStatus.available,
      runnerId: 'fake.matter',
      modelId: 'modnet',
      performsModelInference: true,
      frameCount: 10,
      meanForegroundRatio: 0.42,
      featherRadius: 2.0,
      backgroundReplacement: bg,
    );

audio.VoiceEnhanceResult _okVoice(audio.VoiceEnhancePreset preset) =>
    audio.VoiceEnhanceResult(
      ok: true,
      engineId: 'fake.voice',
      performsModelInference: true,
      noiseFloorReductionDb: 8.5,
      sampleRate: 48000,
      durationSec: 4.0,
      channels: 1,
      preset: preset,
      outputPath: '/tmp/studio-voice-enhance-workbench.wav',
    );

nle.SceneCutDetectResult _okScene() => nle.SceneCutDetectResult(
  available: true,
  status: nle.SceneCutDetectStatus.available,
  engineId: 'fake.scene',
  fps: 30,
  durationMs: 4000,
  sceneCount: 2,
  cutTimestampsMs: const [2000],
  cuts: [nle.SceneCutPoint(timestampMs: 2000, confidence: 0.92, reason: 'cut')],
);

Future<void> _flushMicrotasks([int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Map<String, dynamic> _clipCfg(DesktopWorkbenchSession s, String clipId) {
  final clips = s.professionalPanelPreview['clips'];
  if (clips is Map && clips[clipId] is Map) {
    return Map<String, dynamic>.from(clips[clipId] as Map);
  }
  return <String, dynamic>{};
}

/// Inserts a clip bound to [assetId] on V1 and selects it; returns its id.
String _insertBoundClip(DesktopWorkbenchSession s, String assetId) {
  s.playheadUs = 0;
  s.insertClip(label: assetId, assetId: assetId, durationUs: 2000000);
  final id = s.clips.firstWhere((c) => c.assetId == assetId).id;
  s.selectClip(id);
  return id;
}

void main() {
  group('T1: ASR source media / clip range guard', () {
    test('replaceMedia / relinkMedia / rate change / delete clip discard ASR', () async {
      for (final scenario in ['replace', 'relink', 'rate', 'delete']) {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-$scenario');
        addTearDown(session.dispose);
        final ctrl = session.professional;
        session.putMedia(_media('mA'));
        final clipA = _insertBoundClip(session, 'mA');

        final c = Completer<AsrTranscriptionResult>();
        final asr = _ControllableAsr((_) => c.future);
        ctrl.asrTranscriber = asr;
        final f = ctrl.runLocalWhisperAsr();
        await _flushMicrotasks();
        expect(asr.calls, 1, reason: scenario);
        expect(asr.paths.single, '/media/mA.mp4', reason: scenario);

        switch (scenario) {
          case 'replace':
            session.replaceMedia('mA', _media('cand', hash: _hashB, uri: '/new/a.mp4'));
          case 'relink':
            session.relinkMedia('mA', _media('cand', hash: _hashA, uri: '/relinked/a.mp4'));
          case 'rate':
            session.rateStretchSelected(2.0);
            expect(session.clips.firstWhere((x) => x.id == clipA).rate, 2.0);
          case 'delete':
            session.deleteSelected();
            expect(session.clips.any((x) => x.id == clipA), isFalse);
        }
        final undoAfter = session.undoDepth;
        c.complete(_okAsr(text: 'stale $scenario'));
        await f.timeout(const Duration(seconds: 5));
        expect(session.undoDepth, undoAfter, reason: scenario);
        expect(_clipCfg(session, clipA)['asrWords'], isNull, reason: scenario);
        expect(ctrl.asrNote, contains('已丢弃'), reason: scenario);
      }
    });

    test('multi-media bin: clip bound to B but ASR reads A; replaceMedia(A) discards', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-multi-b');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      session.putMedia(_media('mA'));
      session.putMedia(_media('mB', hash: _hashB, uri: '/media/mB.mp4'));
      final clipB = _insertBoundClip(session, 'mB');
      expect(session.media.map((e) => e.id).toList(), ['mA', 'mB']);

      final c = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => c.future);
      ctrl.asrTranscriber = asr;
      final f = ctrl.runLocalWhisperAsr();
      await _flushMicrotasks();
      expect(asr.paths.single, '/media/mA.mp4');

      session.replaceMedia('mA', _media('cand', hash: _hashC, uri: '/new/a.mp4'));
      final undoAfter = session.undoDepth;
      c.complete(_okAsr(text: 'stale A'));
      await f.timeout(const Duration(seconds: 5));
      expect(session.undoDepth, undoAfter);
      expect(_clipCfg(session, clipB)['asrWords'], isNull);
      expect(ctrl.asrNote, contains('源媒体或片段区间已变更'));
    });

    test('clip bound to A with asrMediaPath pointing to B; replaceMedia(B) discards', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-multi-a');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      session.putMedia(_media('mA'));
      session.putMedia(_media('mB', hash: _hashB, uri: '/media/mB.mp4'));
      final clipA = _insertBoundClip(session, 'mA');
      ctrl.set('asrMediaPath', '/media/mB.mp4');

      final c = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => c.future);
      ctrl.asrTranscriber = asr;
      final f = ctrl.runLocalWhisperAsr();
      await _flushMicrotasks();
      expect(asr.paths.single, '/media/mB.mp4');

      session.replaceMedia('mB', _media('cand', hash: _hashC, uri: '/new/b.mp4'));
      final undoAfter = session.undoDepth;
      c.complete(_okAsr(text: 'stale B'));
      await f.timeout(const Duration(seconds: 5));
      expect(session.undoDepth, undoAfter);
      expect(_clipCfg(session, clipA)['asrWords'], isNull);
      expect(ctrl.asrNote, contains('源媒体或片段区间已变更'));
    });

    test('unbound clip: proxyOverride / proxies on A reorders media bin, ASR still writes back', () async {
      for (final scenario in ['override', 'proxies']) {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-unbound-$scenario');
        addTearDown(session.dispose);
        final ctrl = session.professional;
        session.putMedia(_media('mA'));
        session.putMedia(_media('mB', hash: _hashB, uri: '/media/mB.mp4'));
        final clipId = ctrl.clipId;
        expect(session.clips.firstWhere((c) => c.id == clipId).assetId, isNull);

        final c = Completer<AsrTranscriptionResult>();
        final asr = _ControllableAsr((_) => c.future);
        ctrl.asrTranscriber = asr;
        final f = ctrl.runLocalWhisperAsr();
        await _flushMicrotasks();
        expect(asr.paths.single, '/media/mA.mp4', reason: scenario);

        final a = session.media.firstWhere((e) => e.id == 'mA');
        if (scenario == 'override') {
          session.putMedia(a.copyWith(proxyOverride: ProxyMode.half));
        } else {
          session.putMedia(a.copyWith(proxies: [_proxy('mA')]));
        }
        expect(session.media.last.id, 'mA', reason: 'putMedia moves entry to tail');

        c.complete(_okAsr(text: 'kept $scenario'));
        await f.timeout(const Duration(seconds: 5));
        expect(_clipCfg(session, clipId)['asrWords'], isNotNull, reason: scenario);
        expect(_clipCfg(session, clipId)['primaryText'], 'kept $scenario');
      }
    });

    test('empty media bin with explicit mediaPath: importing unrelated media keeps ASR writeback', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-empty');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      expect(session.media, isEmpty);
      final clipId = ctrl.clipId;

      final c = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => c.future);
      ctrl.asrTranscriber = asr;
      final f = ctrl.runLocalWhisperAsr(mediaPath: '/explicit/input.wav');
      await _flushMicrotasks();
      expect(asr.paths.single, '/explicit/input.wav');

      session.putMedia(_media('mX', hash: _hashC, uri: '/media/unrelated.mp4'));
      c.complete(_okAsr(text: 'kept explicit'));
      await f.timeout(const Duration(seconds: 5));
      expect(_clipCfg(session, clipId)['primaryText'], 'kept explicit');
    });

    test('inserting unrelated clip before target (shifting startUs) keeps ASR writeback', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-insert');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      session.putMedia(_media('mA'));
      final clipA = _insertBoundClip(session, 'mA');
      final startBefore = session.clips.firstWhere((c) => c.id == clipA).startUs;

      final c = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => c.future);
      ctrl.asrTranscriber = asr;
      final f = ctrl.runLocalWhisperAsr();
      await _flushMicrotasks();
      expect(asr.calls, 1);

      session.playheadUs = 0;
      session.insertClip(label: 'unrelated', durationUs: 1000000);
      session.selectClip(clipA);
      final target = session.clips.firstWhere((c) => c.id == clipA);
      expect(target.startUs, isNot(startBefore));
      expect(ctrl.clipId, clipA);

      c.complete(_okAsr(text: 'kept insert'));
      await f.timeout(const Duration(seconds: 5));
      expect(_clipCfg(session, clipA)['primaryText'], 'kept insert');
    });
  });

  group('T2: queue wait window', () {
    test('replaceMedia while ASR waits behind export: runner not called, discarded, future completes', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2-export');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      session.putMedia(_media('mA'));
      final clipA = _insertBoundClip(session, 'mA');

      final c = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => c.future);
      ctrl.asrTranscriber = asr;

      final exportJobId = _enqueueUserExport(session);
      final f = ctrl.runLocalWhisperAsr();
      await _flushMicrotasks();
      expect(asr.calls, 0);

      session.replaceMedia('mA', _media('cand', hash: _hashB, uri: '/new/a.mp4'));
      final undoAfter = session.undoDepth;
      _finishUserExport(session, exportJobId);
      await _flushMicrotasks();
      if (!c.isCompleted) c.complete(_okAsr(text: 'late'));
      await f.timeout(const Duration(seconds: 5));
      expect(asr.calls, 0);
      expect(session.undoDepth, undoAfter);
      expect(_clipCfg(session, clipA)['asrWords'], isNull);
      expect(ctrl.asrNote, contains('源媒体或片段区间已变更'));
    });

    test('replaceMedia while ASR waits on prior AI mutex: runner not called and completes', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2-mutex');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      session.putMedia(_media('mA'));
      final clipA = _insertBoundClip(session, 'mA');

      final voiceC = Completer<audio.VoiceEnhanceResult>();
      final voice = _ControllableVoice((_) => voiceC.future);
      ctrl.voiceEnhancer = voice;
      final asrC = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => asrC.future);
      ctrl.asrTranscriber = asr;

      final fVoice = ctrl.runLocalVoiceEnhance(mediaPath: '/explicit/voice.wav');
      await _flushMicrotasks();
      expect(voice.calls, 1);

      final fAsr = ctrl.runLocalWhisperAsr();
      await _flushMicrotasks();
      expect(asr.calls, 0);

      session.replaceMedia('mA', _media('cand', hash: _hashB, uri: '/new/a.mp4'));
      voiceC.complete(_okVoice(audio.VoiceEnhancePreset.podcast));
      await fVoice.timeout(const Duration(seconds: 5));
      await _flushMicrotasks();
      if (!asrC.isCompleted) asrC.complete(_okAsr(text: 'late'));
      await fAsr.timeout(const Duration(seconds: 5));
      expect(asr.calls, 0);
      expect(_clipCfg(session, clipA)['asrWords'], isNull);
      expect(ctrl.asrNote, contains('源媒体或片段区间已变更'));
    });
  });

  group('T3: voice enhance', () {
    test('replaceMedia or trim discards; binding proxies writes back', () async {
      for (final scenario in ['replace', 'trim', 'proxies']) {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t3-$scenario');
        addTearDown(session.dispose);
        final ctrl = session.professional;
        session.putMedia(_media('mA'));
        session.putMedia(_media('mB', hash: _hashB, uri: '/media/mB.mp4'));
        final clipA = _insertBoundClip(session, 'mA');

        final c = Completer<audio.VoiceEnhanceResult>();
        final voice = _ControllableVoice((_) => c.future);
        ctrl.voiceEnhancer = voice;
        final f = ctrl.runLocalVoiceEnhance();
        await _flushMicrotasks();
        expect(voice.calls, 1, reason: scenario);

        switch (scenario) {
          case 'replace':
            session.replaceMedia('mA', _media('cand', hash: _hashC, uri: '/new/a.mp4'));
          case 'trim':
            session.trimSelected(rightDeltaUs: -500000);
            expect(
              session.clips.firstWhere((x) => x.id == clipA).durationUs,
              isNot(2000000),
            );
          case 'proxies':
            session.putMedia(
              session.media.firstWhere((e) => e.id == 'mA').copyWith(proxies: [_proxy('mA')]),
            );
        }
        final undoAfter = session.undoDepth;
        c.complete(_okVoice(audio.VoiceEnhancePreset.podcast));
        await f.timeout(const Duration(seconds: 5));
        if (scenario == 'proxies') {
          expect(_clipCfg(session, clipA)['voiceEnhanceEngineId'], 'fake.voice');
        } else {
          expect(session.undoDepth, undoAfter, reason: scenario);
          expect(_clipCfg(session, clipA)['voiceEnhanceEngineId'], isNull, reason: scenario);
          expect(ctrl.voiceEnhanceNote, contains('源媒体或片段区间已变更'), reason: scenario);
        }
      }
    });
  });

  group('T4: vision track & portrait matte', () {
    test('replaceMedia or changing visionMediaPath (preset config) discards', () async {
      for (final op in ['vision', 'matte']) {
        for (final scenario in ['replace', 'visionPath']) {
          final tag = '$op-$scenario';
          final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4-$tag');
          addTearDown(session.dispose);
          final ctrl = session.professional;
          session.putMedia(_media('mA'));
          session.putMedia(_media('mB', hash: _hashB, uri: '/media/mB.mp4'));
          final clipA = _insertBoundClip(session, 'mA');
          if (scenario == 'visionPath') {
            ctrl.set('visionMediaPath', '/media/mA.mp4');
          }

          final vC = Completer<motion.VisionTrackResult>();
          final mC = Completer<motion.PortraitMatteResult>();
          final vision = _ControllableVision((_) => vC.future);
          final matte = _ControllableMatter((_) => mC.future);
          ctrl.visionTracker = vision;
          ctrl.portraitMatter = matte;

          final f = op == 'vision' ? ctrl.runLocalVisionTrack() : ctrl.runLocalPortraitMatte();
          await _flushMicrotasks();
          expect(op == 'vision' ? vision.calls : matte.calls, 1, reason: tag);

          if (scenario == 'replace') {
            session.replaceMedia('mA', _media('cand', hash: _hashC, uri: '/new/a.mp4'));
          } else {
            ctrl.set('visionMediaPath', '/media/mB.mp4');
          }
          final undoAfter = session.undoDepth;
          if (op == 'vision') {
            vC.complete(_okVision());
          } else {
            mC.complete(_okMatte(motion.BackgroundReplacementSpec.solidColor('#00FF00')));
          }
          await f.timeout(const Duration(seconds: 5));
          expect(session.undoDepth, undoAfter, reason: tag);
          final cfg = _clipCfg(session, clipA);
          expect(op == 'vision' ? cfg['visionModelId'] : cfg['mattingModelId'], isNull, reason: tag);
          expect(
            op == 'vision' ? ctrl.visionNote : ctrl.mattingNote,
            contains('源媒体或片段区间已变更'),
            reason: tag,
          );
        }
      }
    });
  });

  group('T5: scene cut detect', () {
    test('replaceMedia (same clip range) or changing vision/asrMediaPath discards', () async {
      for (final scenario in ['replace', 'visionPath', 'asrPath']) {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5-$scenario');
        addTearDown(session.dispose);
        final ctrl = session.professional;
        session.putMedia(_media('mA'));
        session.putMedia(_media('mB', hash: _hashB, uri: '/media/mB.mp4'));
        final clipA = _insertBoundClip(session, 'mA');
        ctrl.set('asrMediaPath', '/media/mA.mp4');
        final before = session.clips.firstWhere((c) => c.id == clipA);

        final c = Completer<nle.SceneCutDetectResult>();
        final scene = _ControllableSceneCut((_) => c.future);
        ctrl.sceneCutDetector = scene;
        ctrl.sceneCutSplitPlan = null;
        final f = ctrl.runLocalSceneCutDetect();
        await _flushMicrotasks();
        expect(scene.calls, 1, reason: scenario);

        switch (scenario) {
          case 'replace':
            session.replaceMedia('mA', _media('cand', hash: _hashC, uri: '/new/a.mp4'));
            final after = session.clips.firstWhere((x) => x.id == clipA);
            expect(after.assetId, before.assetId);
            expect(after.sourceInUs, before.sourceInUs);
            expect(after.durationUs, before.durationUs);
          case 'visionPath':
            ctrl.set('visionMediaPath', '/media/mB.mp4');
          case 'asrPath':
            ctrl.set('asrMediaPath', '/media/mB.mp4');
        }
        c.complete(_okScene());
        await f.timeout(const Duration(seconds: 5));
        expect(ctrl.sceneCutSplitPlan, isNull, reason: scenario);
        expect(ctrl.sceneCutNote, contains('源媒体或片段区间已变更'), reason: scenario);
      }
    });
  });

  group('T6: default empty cfg serial queue is not falsely discarded', () {
    test('ASR then queued vision / matte / voice all execute and write back', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t6-serial');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      session.putMedia(_media('mA'));
      final clipA = _insertBoundClip(session, 'mA');

      final asrC = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => asrC.future);
      ctrl.asrTranscriber = asr;
      final vision = _ControllableVision((_) async => _okVision());
      final matte = _ControllableMatter((r) async => _okMatte(r.background));
      final voice = _ControllableVoice((r) async => _okVoice(r.preset));
      ctrl.visionTracker = vision;
      ctrl.portraitMatter = matte;
      ctrl.voiceEnhancer = voice;

      final fAsr = ctrl.runLocalWhisperAsr();
      await _flushMicrotasks();
      expect(asr.calls, 1);
      final fVision = ctrl.runLocalVisionTrack();
      final fMatte = ctrl.runLocalPortraitMatte();
      final fVoice = ctrl.runLocalVoiceEnhance();
      await _flushMicrotasks();
      expect(vision.calls + matte.calls + voice.calls, 0);

      asrC.complete(_okAsr(text: 'serial asr'));
      await Future.wait([fAsr, fVision, fMatte, fVoice]).timeout(const Duration(seconds: 5));

      expect(vision.calls, 1);
      expect(matte.calls, 1);
      expect(voice.calls, 1);
      final cfg = _clipCfg(session, clipA);
      expect(cfg['asrMediaPath'], '/media/mA.mp4');
      expect(cfg['primaryText'], 'serial asr');
      expect(cfg['visionModelId'], 'yolov8');
      expect(cfg['mattingModelId'], 'modnet');
      expect(cfg['voiceEnhanceEngineId'], 'fake.voice');
    });

    test('scene cut queued behind ASR: preset asrMediaPath and explicit mediaPath subcases', () async {
      for (final scenario in ['preset', 'explicit']) {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t6-scene-$scenario');
        addTearDown(session.dispose);
        final ctrl = session.professional;
        session.putMedia(_media('mA'));
        final clipA = _insertBoundClip(session, 'mA');
        if (scenario == 'preset') {
          ctrl.set('asrMediaPath', '/media/mA.mp4');
        }

        final asrC = Completer<AsrTranscriptionResult>();
        final asr = _ControllableAsr((_) => asrC.future);
        ctrl.asrTranscriber = asr;
        final scene = _ControllableSceneCut((_) async => _okScene());
        ctrl.sceneCutDetector = scene;
        ctrl.sceneCutSplitPlan = null;

        final fAsr = ctrl.runLocalWhisperAsr();
        await _flushMicrotasks();
        expect(asr.calls, 1, reason: scenario);
        final fScene = scenario == 'explicit'
            ? ctrl.runLocalSceneCutDetect(mediaPath: '/media/mA.mp4')
            : ctrl.runLocalSceneCutDetect();
        await _flushMicrotasks();
        expect(scene.calls, 0, reason: scenario);

        asrC.complete(_okAsr(text: 'serial scene'));
        await Future.wait([fAsr, fScene]).timeout(const Duration(seconds: 5));
        expect(scene.calls, 1, reason: scenario);
        expect(ctrl.sceneCutSplitPlan, isNotNull, reason: scenario);
        expect(_clipCfg(session, clipA)['primaryText'], 'serial scene', reason: scenario);
      }
    });
  });
}
