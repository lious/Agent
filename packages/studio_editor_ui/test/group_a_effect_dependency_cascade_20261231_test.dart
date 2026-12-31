import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/effect_dependency_cascade.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' show ExportPreset;
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

MediaBinEntry _videoMedia(String id, {String hash = _hashA}) => MediaBinEntry(
  name: '$id.mp4',
  type: MediaBinType.video,
  source: MediaCacheSource(
    assetId: id,
    uri: '/media/$id.mp4',
    sourceHash: hash,
    durationUs: 10000000,
    sampleRate: 48000,
    channels: 2,
  ),
);

String _insertClip(DesktopWorkbenchSession s, String assetId) {
  s.playheadUs = 0;
  s.insertClip(label: assetId, assetId: assetId, durationUs: 3000000);
  final id = s.clips.firstWhere((c) => c.assetId == assetId).id;
  s.selectClip(id);
  return id;
}

final class _FakeEffectChainProcessor implements EffectChainProcessor {
  _FakeEffectChainProcessor();
  final List<EffectChainProcessRequest> requests = [];

  @override
  bool get isAvailable => true;

  @override
  String get capabilityNote => 'fake desktop ffmpeg processor';

  @override
  Future<EffectChainProcessResult> process(EffectChainProcessRequest request) async {
    requests.add(request);
    final fp = request.inputFingerprint.length >= 8
        ? request.inputFingerprint.substring(0, 8)
        : request.inputFingerprint;
    return EffectChainProcessResult.ok(
      outputPath: '/cache/effect_chain_${request.clipId}_$fp.mp4',
    );
  }
}

final class _FakeMatting implements motion.LocalPortraitMatter {
  _FakeMatting(this.handler);
  final Future<motion.PortraitMatteResult> Function(motion.PortraitMatteRequest) handler;
  final List<String> mediaRefs = [];

  @override
  String get runnerId => 'fake.matting';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get availabilityNote => 'fake matting';

  @override
  Future<motion.PortraitMatteResult> matte(motion.PortraitMatteRequest request) {
    mediaRefs.add(request.mediaRef);
    return handler(request);
  }
}

final class _FakeVision implements motion.LocalVisionTracker {
  _FakeVision(this.handler);
  final Future<motion.VisionTrackResult> Function(motion.VisionTrackRequest) handler;
  final List<String> mediaRefs = [];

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
    mediaRefs.add(request.mediaRef);
    return handler(request);
  }
}

final class _FakeVoiceEnhancer implements audio.LocalVoiceEnhancer {
  _FakeVoiceEnhancer(this.handler);
  final Future<audio.VoiceEnhanceResult> Function(audio.VoiceEnhanceRequest) handler;
  final List<String> inputPaths = [];

  @override
  String get engineId => 'fake.voice';
  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get capabilityNote => 'fake voice';

  @override
  Future<audio.VoiceEnhanceResult> enhance(audio.VoiceEnhanceRequest request) {
    inputPaths.add(request.inputPath);
    return handler(request);
  }
}

final class _FakeAsr implements LocalAsrTranscriber {
  _FakeAsr(this.handler);
  final Future<AsrTranscriptionResult> Function(AsrTranscriptionRequest) handler;
  final List<String> mediaPaths = [];

  @override
  bool get supportsLocalInference => true;
  @override
  String get capabilityNote => 'fake asr';

  @override
  Future<AsrTranscriptionResult> transcribe(AsrTranscriptionRequest request) {
    mediaPaths.add(request.mediaPath);
    return handler(request);
  }
}

motion.PortraitMatteResult _matteOk(
  motion.BackgroundReplacementSpec bg,
  String outputRef,
) => motion.PortraitMatteResult(
  available: true,
  status: motion.PortraitMatteStatus.available,
  runnerId: 'fake.matting',
  modelId: 'modnet',
  performsModelInference: true,
  frameCount: 10,
  meanForegroundRatio: 0.45,
  featherRadius: 2.0,
  backgroundReplacement: bg,
  outputRef: outputRef,
);

motion.VisionTrackResult _visionOk() => motion.VisionTrackResult(
  available: true,
  status: motion.VisionTrackStatus.available,
  runnerId: 'fake.vision',
  modelId: 'yolov8',
  performsModelInference: true,
  frames: [
    motion.VisionTrackFrame(
      timeMs: 0,
      box: motion.VisionDetectionBox(0.25, 0.2, 0.3, 0.5),
      confidence: 0.92,
      label: 'person',
      source: 'fake',
    ),
  ],
);

audio.VoiceEnhanceResult _voiceOk(
  audio.VoiceEnhancePreset preset,
  String outputPath,
) => audio.VoiceEnhanceResult(
  ok: true,
  engineId: 'fake.voice',
  performsModelInference: true,
  noiseFloorReductionDb: 8.5,
  sampleRate: 48000,
  durationSec: 3.0,
  channels: 1,
  preset: preset,
  outputPath: outputPath,
);

AsrTranscriptionResult _asrOk(String text) => AsrTranscriptionResult(
  status: LocalAsrStatus.ok,
  model: 'tiny',
  language: 'zh',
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

void _setClipVisualEffects(
  DesktopWorkbenchSession session,
  String clipId,
  List<Map<String, Object?>> effects, {
  String message = 'Update visual effects',
}) {
  final prev = Map<String, dynamic>.from(session.professionalPanelPreview);
  final nle = Map<String, dynamic>.from(
    (prev['nleDocument'] as Map?) ?? <String, dynamic>{},
  );
  final clips = List<Map<String, dynamic>>.from(
    ((nle['clips'] as List?) ?? const []).map(
      (e) => Map<String, dynamic>.from(e as Map),
    ),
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
      .where(
        (e) =>
            e is Map &&
            !effectIds.contains(e['id']) &&
            !prevClipIds.contains(e['id']),
      )
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  nle['clips'] = clips;
  nle['effects'] = [...otherEffects, ...effects];
  prev['nleDocument'] = nle;
  session.commitProfessional(prev, message: message);
}

void main() {
  group('Group A #4 T2 & T3: Cascade rerun in topo order + branch/clip isolation', () {
    test('modifying upstream visual effect reruns cutout then tracking using upstream artifacts, leaving audio & clip B untouched', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2-t3');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      session.putMedia(_videoMedia('asset-b', hash: _hashB));
      final clipA = _insertClip(session, 'asset-a');
      final clipB = _insertClip(session, 'asset-b');
      session.selectClip(clipA);

      final ctrl = session.professional;
      final processor = _FakeEffectChainProcessor();
      ctrl.setEffectChainProcessor(processor);

      final executionOrder = <String>[];
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        executionOrder.add('cutout:$matteRun');
        return _matteOk(req.background, '/cache/matte_$matteRun.mp4');
      });
      final vision = _FakeVision((req) async {
        executionOrder.add('tracking');
        return _visionOk();
      });
      final voice = _FakeVoiceEnhancer((req) async {
        executionOrder.add('denoise');
        return _voiceOk(req.preset, '/cache/denoise_${req.preset.id}.wav');
      });
      final asr = _FakeAsr((req) async {
        executionOrder.add('asr');
        return _asrOk('你好 世界');
      });

      ctrl.portraitMatter = matting;
      ctrl.visionTracker = vision;
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;
      ctrl.effectDependencyCascade.autoRerunEnabled = false;

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-1',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.2},
        },
      ]);

      await ctrl.runLocalPortraitMatte();
      await ctrl.runLocalVisionTrack();
      await ctrl.runLocalVoiceEnhance();
      await ctrl.runLocalWhisperAsr();

      expect(vision.mediaRefs.last, equals('/cache/matte_1.mp4'));
      expect(asr.mediaPaths.last, equals('/cache/denoise_podcast.wav'));
      executionOrder.clear();

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-1',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.9},
        },
      ]);

      final cascade = ctrl.effectDependencyCascade;
      final nodesA = cascade.nodesForClip(clipA);
      expect(
        nodesA.firstWhere((n) => n.stage == EffectDependencyStage.aiCutout).status,
        EffectCascadeNodeStatus.stale,
      );
      expect(
        nodesA.firstWhere((n) => n.stage == EffectDependencyStage.aiMaskTracking).status,
        EffectCascadeNodeStatus.stale,
      );
      expect(
        nodesA.firstWhere((n) => n.stage == EffectDependencyStage.aiDenoise).status,
        EffectCascadeNodeStatus.upToDate,
      );
      expect(
        nodesA.firstWhere((n) => n.stage == EffectDependencyStage.localAsr).status,
        EffectCascadeNodeStatus.upToDate,
      );
      expect(cascade.hasStaleNodesForClip(clipB), isFalse);

      await cascade.rerunDownstreamForClip(clipA);
      expect(executionOrder, equals(['cutout:2', 'tracking']));
      expect(matting.mediaRefs.last, contains('effect_chain_'));
      expect(vision.mediaRefs.last, equals('/cache/matte_2.mp4'));

      executionOrder.clear();
      ctrl.setVoiceEnhancePreset('strong_denoise');
      await ctrl.runLocalVoiceEnhance();
      expect(
        cascade
            .nodesForClip(clipA)
            .firstWhere((n) => n.stage == EffectDependencyStage.localAsr)
            .status,
        EffectCascadeNodeStatus.stale,
      );
      await cascade.rerunDownstreamForClip(clipA);
      expect(executionOrder, equals(['denoise', 'asr']));
      expect(asr.mediaPaths.last, equals('/cache/denoise_strong_denoise.wav'));
    });
  });

  group('Group A #4 T4: Stale in-flight result protection', () {
    test('discards stale in-flight cutout result when upstream effect changes mid-run', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-t4', hash: _hashA));
      final clipA = _insertClip(session, 'asset-t4');

      final ctrl = session.professional;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      ctrl.effectDependencyCascade.autoRerunEnabled = false;

      final firstGate = Completer<void>();
      var runCount = 0;
      ctrl.portraitMatter = _FakeMatting((req) async {
        runCount++;
        final id = runCount;
        if (id == 1) {
          await firstGate.future;
        }
        return _matteOk(req.background, '/cache/matte_v$id.mp4');
      });

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-t4',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.1},
        },
      ]);

      final firstRun = ctrl.runLocalPortraitMatte();
      await Future<void>.delayed(Duration.zero);

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-t4',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.75},
        },
      ]);

      firstGate.complete();
      await firstRun;

      expect(
        ctrl.effectDependencyCascade.artifactFor(
          clipA,
          EffectDependencyStage.aiCutout,
        ),
        isNot(equals('/cache/matte_v1.mp4')),
      );

      await ctrl.effectDependencyCascade.rerunDownstreamForClip(clipA);
      expect(
        ctrl.effectDependencyCascade.artifactFor(
          clipA,
          EffectDependencyStage.aiCutout,
        ),
        equals('/cache/matte_v2.mp4'),
      );
    });
  });

  group('Group A #4 T5: Undo/Redo cache reuse without extra undo record', () {
    test('undo restores cached artifact & clears stale without rerunning; redo invalidates again', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-t5', hash: _hashA));
      final clipA = _insertClip(session, 'asset-t5');

      final ctrl = session.professional;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      ctrl.effectDependencyCascade.autoRerunEnabled = false;

      var matteCalls = 0;
      ctrl.portraitMatter = _FakeMatting((req) async {
        matteCalls++;
        return _matteOk(req.background, '/cache/matte_t5_$matteCalls.mp4');
      });

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-t5',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.2},
        },
      ], message: 'Color v1');

      await ctrl.runLocalPortraitMatte();
      expect(matteCalls, 1);

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-t5',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.9},
        },
      ], message: 'Color v2');

      expect(
        ctrl.effectDependencyCascade
            .nodesForClip(clipA)
            .firstWhere((n) => n.stage == EffectDependencyStage.aiCutout)
            .status,
        EffectCascadeNodeStatus.stale,
      );

      final depthBeforeUndo = session.undoDepth;
      session.undo();
      expect(session.undoDepth, lessThan(depthBeforeUndo));
      expect(matteCalls, 1);
      expect(
        ctrl.effectDependencyCascade
            .nodesForClip(clipA)
            .firstWhere((n) => n.stage == EffectDependencyStage.aiCutout)
            .status,
        EffectCascadeNodeStatus.upToDate,
      );

      session.redo();
      expect(
        ctrl.effectDependencyCascade
            .nodesForClip(clipA)
            .firstWhere((n) => n.stage == EffectDependencyStage.aiCutout)
            .status,
        EffectCascadeNodeStatus.stale,
      );
    });
  });

  group('Group A #4 T6: Guardrails (export sink, ASR manual protect, JOB_NOT_RERUNNABLE, platform honesty)', () {
    test('export only marked stale, JOB_NOT_RERUNNABLE unchanged, ASR keeps manual edits, uninjected processor honest unavailable', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t6');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-t6', hash: _hashA));
      final clipA = _insertClip(session, 'asset-t6');

      final ctrl = session.professional;
      ctrl.effectDependencyCascade.autoRerunEnabled = false;

      final matting = _FakeMatting((req) async {
        return _matteOk(req.background, '/cache/matte_t6.mp4');
      });
      final voice = _FakeVoiceEnhancer((req) async {
        return _voiceOk(req.preset, '/cache/denoise_t6_${req.preset.id}.wav');
      });
      final asr = _FakeAsr((req) async => _asrOk('自动 识别 文本'));
      ctrl.portraitMatter = matting;
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      // 1. Run voice enhance + ASR, then simulate manual caption edits
      await ctrl.runLocalVoiceEnhance();
      await ctrl.runLocalWhisperAsr();
      final asrJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .lastWhere((j) => j.kind == BackgroundTaskKind.localAsr);

      // Mark manualPrimaryEdited & manualEdited word on clipA
      final prev = Map<String, dynamic>.from(session.professionalPanelPreview);
      final clipsMap = Map<String, dynamic>.from(prev['clips'] as Map? ?? {});
      final clipCfg = Map<String, dynamic>.from(clipsMap[clipA] as Map? ?? {});
      clipCfg['manualPrimaryEdited'] = true;
      clipCfg['primaryText'] = '人工手改主字幕';
      clipCfg['asrWords'] = [
        {
          'text': '手改词',
          'startMs': 0,
          'endMs': 400,
          'confidence': 1.0,
          'manualEdited': true,
        },
      ];
      clipsMap[clipA] = clipCfg;
      prev['clips'] = clipsMap;
      session.commitProfessional(prev, message: 'Manual caption edit');

      // 2. Change denoise preset -> rerun denoise -> cascade rerun ASR -> manual edits preserved
      ctrl.setVoiceEnhancePreset('strong_denoise');
      await ctrl.runLocalVoiceEnhance();
      await ctrl.effectDependencyCascade.rerunDownstreamForClip(clipA);
      final afterClipCfg = Map<String, dynamic>.from(
        (session.professionalPanelPreview['clips'] as Map)[clipA] as Map,
      );
      expect(afterClipCfg['primaryText'], equals('人工手改主字幕'));
      final words = afterClipCfg['asrWords'] as List;
      expect(words.any((w) => w is Map && w['text'] == '手改词' && w['manualEdited'] == true), isTrue);

      // 3. Closure-owned AI job still rejects generic rerunStaleJob with JOB_NOT_RERUNNABLE
      session.backgroundScheduler.markStale(asrJob.jobId, reason: 'TEST_STALE');
      expect(
        () => ctrl.backgroundCoordinator.rerunStaleJob(asrJob.jobId),
        throwsA(
          isA<BackgroundSchedulerException>().having(
            (e) => e.code,
            'code',
            'JOB_NOT_RERUNNABLE',
          ),
        ),
      );

      // 4. Export sink only marked stale, never auto-rerun
      final exportJobId = ctrl.queue.enqueue(
        id: 'exp-t6',
        timelineId: 'tl-t6',
        outputName: 't6.mp4',
        preset: ExportPreset.h264,
      );
      ctrl.queue.startNext();
      ctrl.queue.complete(exportJobId);

      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-t6',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.5},
        },
      ]);
      expect(session.staleExportJobIds, contains(exportJobId));
      expect(ctrl.queue.jobs.length, 1);

      // 5. Uninjected processor (Web / unavailable): honest unavailable, no fallback to source media
      ctrl.effectDependencyCascade.ensureStageRegistered(
        clipA,
        EffectDependencyStage.aiCutout,
      );
      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-t6',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.8},
        },
      ]);

      await ctrl.effectDependencyCascade.rerunDownstreamForClip(clipA);
      expect(matting.mediaRefs, isEmpty);
      final cutoutNode = ctrl.effectDependencyCascade
          .nodesForClip(clipA)
          .firstWhere((n) => n.stage == EffectDependencyStage.aiCutout);
      expect(cutoutNode.status, EffectCascadeNodeStatus.processorUnavailable);
      expect(cutoutNode.staleReason, contains('当前平台不可用真实效果链处理'));
    });

    testWidgets('phase6 effect dependency chain section & pipeline panel show topo order and >=48dp touch targets', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-ui');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-ui', hash: _hashA));
      final clipA = _insertClip(session, 'asset-ui');

      final ctrl = session.professional;
      ctrl.effectDependencyCascade.autoRerunEnabled = false;
      ctrl.portraitMatter = _FakeMatting(
        (req) async => _matteOk(req.background, '/cache/matte_ui.mp4'),
      );
      await ctrl.runLocalPortraitMatte();
      _setClipVisualEffects(session, clipA, const [
        {
          'id': 'fx-color-ui',
          'type': 'colorBasic',
          'enabled': true,
          'parameters': {'exposure': 0.4},
        },
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  ...phase8EffectDependencyChainWidgets(ctrl),
                  BackgroundTaskPipelinePanel(controller: ctrl),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(EffectDependencyChainKeys.sectionKey), findsOneWidget);
      expect(find.byKey(EffectDependencyChainKeys.rerunDownstreamButtonKey), findsOneWidget);
      expect(find.byKey(EffectDependencyChainKeys.autoRerunToggleKey), findsOneWidget);
      expect(find.textContaining('拓扑序 #'), findsWidgets);

      final rerunSize = tester.getSize(
        find.byKey(EffectDependencyChainKeys.rerunDownstreamButtonKey),
      );
      expect(rerunSize.height, greaterThanOrEqualTo(48.0));
      expect(rerunSize.width, greaterThanOrEqualTo(48.0));
    });
  });
}
