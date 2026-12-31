import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/effect_dependency_cascade.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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


motion.PortraitMatteResult _matteFail(motion.BackgroundReplacementSpec bg) =>
    motion.PortraitMatteResult(
      available: false,
      status: motion.PortraitMatteStatus.unavailable,
      runnerId: 'fake.matting',
      modelId: 'modnet',
      performsModelInference: false,
      frameCount: 0,
      meanForegroundRatio: 0,
      featherRadius: 0,
      backgroundReplacement: bg,
      outputRef: '',
      reasonCode: 'FAKE_MATTE_FAILED',
      message: 'fake failure',
    );

List<Map<String, Object?>> _color(String id, double exposure) => [
  {
    'id': id,
    'type': 'colorBasic',
    'enabled': true,
    'parameters': {'exposure': exposure},
  },
];

/// Set inside testWidgets so event-loop turns advance the fake clock via
/// bounded pump instead of a real delayed future (which never fires there).
WidgetTester? _activeWidgetTester;

Future<void> _yieldTurn() async {
  final tester = _activeWidgetTester;
  if (tester != null) {
    await tester.pump(Duration.zero);
  } else {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _settleUntil(bool Function() condition, {String? reason}) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return;
    await _yieldTurn();
  }
  if (!condition()) {
    fail(reason ?? 'condition not met after 200 event-loop turns');
  }
}

Future<void> _settleTurns([int turns = 30]) async {
  for (var i = 0; i < turns; i++) {
    await _yieldTurn();
  }
}

EffectCascadeNodeStatus _statusOf(
  EffectDependencyCascadeController cascade,
  String clipId,
  EffectDependencyStage stage,
) => cascade.nodesForClip(clipId).firstWhere((n) => n.stage == stage).status;

bool _clipAiSettled(EffectDependencyCascadeController cascade, String clipId) {
  final nodes = cascade
      .nodesForClip(clipId)
      .where(
        (n) =>
            n.stage == EffectDependencyStage.aiCutout ||
            n.stage == EffectDependencyStage.aiMaskTracking ||
            n.stage == EffectDependencyStage.aiDenoise ||
            n.stage == EffectDependencyStage.localAsr,
      );
  return nodes.every(
    (n) =>
        n.status != EffectCascadeNodeStatus.queued &&
        n.status != EffectCascadeNodeStatus.running,
  );
}

String? _selectedId(DesktopWorkbenchSession s) {
  for (final c in s.clips) {
    if (c.selected) return c.id;
  }
  return null;
}

void main() {
  group('Group A #4 default auto cascade rerun', () {
    test('T1 default on: visual change auto reruns A cutout then tracking only', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t1');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      session.putMedia(_videoMedia('asset-b', hash: _hashB));
      final clipA = _insertClip(session, 'asset-a');
      final clipB = _insertClip(session, 'asset-b');
      session.selectClip(clipA);

      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      expect(cascade.autoRerunEnabled, isTrue);
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());

      final order = <String>[];
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        order.add('cutout:$matteRun');
        return _matteOk(req.background, '/cache/matte_$matteRun.mp4');
      });
      final vision = _FakeVision((req) async {
        order.add('tracking');
        return _visionOk();
      });
      final voice = _FakeVoiceEnhancer((req) async {
        order.add('denoise');
        return _voiceOk(req.preset, '/cache/denoise_${req.preset.id}.wav');
      });
      final asr = _FakeAsr((req) async {
        order.add('asr');
        return _asrOk('你好 世界');
      });
      ctrl.portraitMatter = matting;
      ctrl.visionTracker = vision;
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      _setClipVisualEffects(session, clipA, _color('fx-a', 0.2));
      await ctrl.runLocalPortraitMatte();
      await ctrl.runLocalVisionTrack();
      await ctrl.runLocalVoiceEnhance();
      await ctrl.runLocalWhisperAsr();
      session.selectClip(clipB);
      await ctrl.runLocalPortraitMatte();
      session.selectClip(clipA);
      await _settleTurns();

      final matteBefore = matting.mediaRefs.length;
      final visionBefore = vision.mediaRefs.length;
      final voiceBefore = voice.inputPaths.length;
      final asrBefore = asr.mediaPaths.length;
      order.clear();

      _setClipVisualEffects(session, clipA, _color('fx-a', 0.9));
      await _settleUntil(
        () =>
            matting.mediaRefs.length > matteBefore &&
            vision.mediaRefs.length > visionBefore &&
            _clipAiSettled(cascade, clipA),
        reason: 'default auto rerun did not update A cutout and tracking',
      );

      expect(order, equals(['cutout:${matteBefore + 1}', 'tracking']));
      expect(matting.mediaRefs.length, matteBefore + 1);
      expect(vision.mediaRefs.length, visionBefore + 1);
      final newMatte = cascade.artifactFor(clipA, EffectDependencyStage.aiCutout);
      expect(newMatte, equals('/cache/matte_${matteBefore + 1}.mp4'));
      expect(vision.mediaRefs.last, equals(newMatte));
      expect(voice.inputPaths.length, voiceBefore);
      expect(asr.mediaPaths.length, asrBefore);
      expect(
        _statusOf(cascade, clipA, EffectDependencyStage.aiCutout),
        EffectCascadeNodeStatus.upToDate,
      );
      expect(
        _statusOf(cascade, clipA, EffectDependencyStage.aiMaskTracking),
        EffectCascadeNodeStatus.upToDate,
      );
      expect(cascade.hasStaleNodesForClip(clipB), isFalse);
    });

    test('T2 AI own parameter change reruns itself before downstream', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t2');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());

      final order = <String>[];
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        order.add('cutout');
        return _matteOk(req.background, '/cache/matte_$matteRun.mp4');
      });
      final vision = _FakeVision((req) async {
        order.add('tracking');
        return _visionOk();
      });
      var voiceRun = 0;
      final voice = _FakeVoiceEnhancer((req) async {
        voiceRun++;
        order.add('denoise');
        return _voiceOk(req.preset, '/cache/denoise_${req.preset.id}_$voiceRun.wav');
      });
      final asr = _FakeAsr((req) async {
        order.add('asr');
        return _asrOk('你好 世界');
      });
      ctrl.portraitMatter = matting;
      ctrl.visionTracker = vision;
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      await ctrl.runLocalPortraitMatte();
      await ctrl.runLocalVisionTrack();
      await ctrl.runLocalVoiceEnhance();
      await ctrl.runLocalWhisperAsr();
      await _settleTurns();
      order.clear();

      ctrl.setVoiceEnhancePreset('strong_denoise');
      await _settleUntil(
        () => order.contains('denoise') && order.contains('asr') && _clipAiSettled(cascade, clipA),
        reason: 'denoise preset change did not auto rerun denoise then ASR',
      );
      expect(order, equals(['denoise', 'asr']));
      expect(asr.mediaPaths.last, equals('/cache/denoise_strong_denoise_$voiceRun.wav'));
      order.clear();

      ctrl.setMattingBackgroundMode('gaussianBlur');
      await _settleUntil(
        () => order.contains('cutout') && order.contains('tracking') && _clipAiSettled(cascade, clipA),
        reason: 'matting background change did not auto rerun cutout then tracking',
      );
      expect(order, equals(['cutout', 'tracking']));
      expect(vision.mediaRefs.last, equals('/cache/matte_$matteRun.mp4'));
    });

    test('T3 panel drag only previews; apply merges into one rerun and one undo', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t3');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        return _matteOk(req.background, '/cache/matte_$matteRun.mp4');
      });
      var visionRun = 0;
      final vision = _FakeVision((req) async {
        visionRun++;
        return _visionOk();
      });
      ctrl.portraitMatter = matting;
      ctrl.visionTracker = vision;
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.1));
      await ctrl.runLocalPortraitMatte();
      await ctrl.runLocalVisionTrack();
      await _settleTurns();
      final matteBase = matteRun;
      final visionBase = visionRun;

      final undoBefore = session.undoDepth;
      session.beginPanelSession(label: '调色');
      for (var i = 1; i <= 20; i++) {
        _setClipVisualEffects(session, clipA, _color('fx-a', 0.1 + i * 0.03));
        await Future<void>.delayed(Duration.zero);
      }
      await _settleTurns();
      expect(matteRun, matteBase, reason: 'drag preview must not start background reruns');
      expect(visionRun, visionBase);

      session.applyPanelSession();
      expect(session.undoDepth, undoBefore + 1);
      await _settleUntil(
        () => matteRun > matteBase && visionRun > visionBase && _clipAiSettled(cascade, clipA),
        reason: 'apply did not auto rerun',
      );
      await _settleTurns();
      expect(matteRun, matteBase + 1);
      expect(visionRun, visionBase + 1);
    });

    test('T4 cancel panel, return to original value, unrelated edits create no AI calls', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t4');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        return _matteOk(req.background, '/cache/matte_$matteRun.mp4');
      });
      ctrl.portraitMatter = matting;
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.2));
      await ctrl.runLocalPortraitMatte();
      await _settleTurns();
      final base = matteRun;

      session.beginPanelSession(label: '调色');
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.8));
      session.cancelPanelSession();
      await _settleTurns(60);
      expect(matteRun, base);

      _setClipVisualEffects(session, clipA, _color('fx-a', 0.6));
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.2));
      await _settleTurns(60);
      expect(matteRun, base, reason: 'A→B→A within one turn must reuse the valid result');

      final prev = Map<String, dynamic>.from(session.professionalPanelPreview);
      prev['captionStyle'] = {'fontSize': 42};
      session.commitProfessional(prev, message: 'Caption style');
      await _settleTurns(60);
      expect(matteRun, base);
    });

    test('T5 edits during a running auto rerun supersede it and only rerun final state', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t5');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate = Completer<void>();
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        final id = matteRun;
        if (id == 2) await gate.future;
        return _matteOk(req.background, '/cache/matte_t5_$id.mp4');
      });
      final visionInputs = <String>[];
      final vision = _FakeVision((req) async {
        visionInputs.add(req.mediaRef);
        return _visionOk();
      });
      ctrl.portraitMatter = matting;
      ctrl.visionTracker = vision;
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.1));
      await ctrl.runLocalPortraitMatte();
      await ctrl.runLocalVisionTrack();
      await _settleTurns();
      expect(matteRun, 1);

      _setClipVisualEffects(session, clipA, _color('fx-a', 0.3));
      await _settleUntil(() => matteRun == 2, reason: 'first auto cutout did not start');
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.5));
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.7));
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.9));
      gate.complete();
      await _settleUntil(
        () => matteRun >= 3 && visionInputs.length >= 2 && _clipAiSettled(cascade, clipA),
        reason: 'final state D was not rerun',
      );
      await _settleTurns(60);
      expect(matteRun, 3);
      expect(cascade.artifactFor(clipA, EffectDependencyStage.aiCutout), '/cache/matte_t5_3.mp4');
      expect(visionInputs.last, '/cache/matte_t5_3.mp4');
      expect(visionInputs, isNot(contains('/cache/matte_t5_2.mp4')));
      expect(
        _statusOf(cascade, clipA, EffectDependencyStage.aiMaskTracking),
        EffectCascadeNodeStatus.upToDate,
      );
    });

    test('T6 A→B→A discards the first B result by version', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t6');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate = Completer<void>();
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        final id = matteRun;
        if (id == 2) await gate.future;
        return _matteOk(req.background, '/cache/matte_t6_$id.mp4');
      });
      ctrl.portraitMatter = matting;
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.1));
      await ctrl.runLocalPortraitMatte();
      await _settleTurns();

      _setClipVisualEffects(session, clipA, _color('fx-a', 0.5)); // B
      await _settleUntil(() => matteRun == 2, reason: 'auto cutout for B did not start');
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.8)); // C
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.5)); // back to B
      gate.complete();
      await _settleUntil(
        () => _clipAiSettled(cascade, clipA) &&
            _statusOf(cascade, clipA, EffectDependencyStage.aiCutout) ==
                EffectCascadeNodeStatus.upToDate,
        reason: 'B was not settled after returning to B',
      );
      await _settleTurns(60);
      final artifact = cascade.artifactFor(clipA, EffectDependencyStage.aiCutout);
      expect(artifact, isNot('/cache/matte_t6_2.mp4'));
      expect(artifact, isNot('/cache/matte_t6_1.mp4'));
      expect(artifact, startsWith('/cache/matte_t6_'));
    });

    test('T7 undo/redo restores cache without new calls; cache miss reruns', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t7');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      var matteRun = 0;
      final matting = _FakeMatting((req) async {
        matteRun++;
        return _matteOk(req.background, '/cache/matte_t7_$matteRun.mp4');
      });
      ctrl.portraitMatter = matting;
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.1), message: 'v1');
      await ctrl.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.9), message: 'v2');
      await _settleUntil(() => matteRun >= 2 && _clipAiSettled(cascade, clipA));
      await _settleTurns();
      final afterV2 = matteRun;
      final v2Artifact = cascade.artifactFor(clipA, EffectDependencyStage.aiCutout);

      // AI writebacks are committed through the existing undo path, so undo
      // until the v1 effect state itself is restored (bounded).
      var undoSteps = 0;
      while (cascade.artifactFor(clipA, EffectDependencyStage.aiCutout) !=
              '/cache/matte_t7_1.mp4' &&
          session.undoDepth > 0 &&
          undoSteps < 6) {
        session.undo();
        undoSteps++;
        await _settleTurns(10);
      }
      final depthAfterUndo = session.undoDepth;
      await _settleTurns(60);
      expect(matteRun, afterV2, reason: 'undo cache hit must not rerun');
      expect(cascade.artifactFor(clipA, EffectDependencyStage.aiCutout), '/cache/matte_t7_1.mp4');
      expect(session.undoDepth, depthAfterUndo);

      var redoSteps = 0;
      while (cascade.artifactFor(clipA, EffectDependencyStage.aiCutout) != v2Artifact &&
          redoSteps < 6) {
        session.redo();
        redoSteps++;
        await _settleTurns(10);
      }
      final depthAfterRedo = session.undoDepth;
      await _settleTurns(60);
      expect(matteRun, afterV2, reason: 'redo cache hit must not rerun');
      expect(cascade.artifactFor(clipA, EffectDependencyStage.aiCutout), v2Artifact);
      expect(session.undoDepth, depthAfterRedo);

      // Cache miss: change to v3, undo while the rerun is still blocked.
      final gate = Completer<void>();
      ctrl.portraitMatter = _FakeMatting((req) async {
        matteRun++;
        await gate.future;
        return _matteOk(req.background, '/cache/matte_t7_$matteRun.mp4');
      });
      _setClipVisualEffects(session, clipA, _color('fx-a', 0.4), message: 'v3');
      await _settleUntil(() => matteRun == afterV2 + 1, reason: 'v3 auto rerun did not start');
      session.undo();
      await _settleTurns(20);
      gate.complete();
      await _settleTurns(60);
      final beforeRedo = matteRun;
      ctrl.portraitMatter = _FakeMatting((req) async {
        matteRun++;
        return _matteOk(req.background, '/cache/matte_t7_$matteRun.mp4');
      });
      session.redo();
      await _settleUntil(
        () => matteRun > beforeRedo &&
            _statusOf(cascade, clipA, EffectDependencyStage.aiCutout) ==
                EffectCascadeNodeStatus.upToDate,
        reason: 'redo with cache miss did not auto rerun',
      );
    });

    testWidgets('T8 failure isolates branch, cancel stops, lock pauses until unlock', (tester) async {
      _activeWidgetTester = tester;
      addTearDown(() => _activeWidgetTester = null);
      // Failure.
      final s1 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t8a');
      addTearDown(s1.dispose);
      s1.putMedia(_videoMedia('asset-a', hash: _hashA));
      final c1 = _insertClip(s1, 'asset-a');
      final ctrl1 = s1.professional;
      final cascade1 = ctrl1.effectDependencyCascade;
      ctrl1.setEffectChainProcessor(_FakeEffectChainProcessor());
      var failMode = false;
      var matteCalls = 0;
      final matting1 = _FakeMatting((req) async {
        matteCalls++;
        if (failMode) return _matteFail(req.background);
        return _matteOk(req.background, '/cache/matte_t8_$matteCalls.mp4');
      });
      var visionCalls = 0;
      final vision1 = _FakeVision((req) async {
        visionCalls++;
        return _visionOk();
      });
      var voiceCalls = 0;
      final voice1 = _FakeVoiceEnhancer((req) async {
        voiceCalls++;
        return _voiceOk(req.preset, '/cache/denoise_t8_$voiceCalls.wav');
      });
      var asrCalls = 0;
      final asr1 = _FakeAsr((req) async {
        asrCalls++;
        return _asrOk('你好');
      });
      ctrl1.portraitMatter = matting1;
      ctrl1.visionTracker = vision1;
      ctrl1.voiceEnhancer = voice1;
      ctrl1.asrTranscriber = asr1;
      await ctrl1.runLocalPortraitMatte();
      await ctrl1.runLocalVisionTrack();
      await ctrl1.runLocalVoiceEnhance();
      await ctrl1.runLocalWhisperAsr();
      await _settleTurns();
      failMode = true;
      final visionBefore = visionCalls;
      final voiceBefore = voiceCalls;
      final asrBefore = asrCalls;
      s1.selectClip(c1);
      s1.slipSelected(sourceDeltaUs: 200000);
      await _settleUntil(
        () => matteCalls >= 2 && voiceCalls > voiceBefore && asrCalls > asrBefore,
        reason: 'source change did not auto rerun both chains',
      );
      await _settleTurns(80);
      expect(visionCalls, visionBefore, reason: 'tracking must not consume stale cutout');
      final matteAfterFail = matteCalls;
      await _settleTurns(80);
      expect(matteCalls, matteAfterFail, reason: 'failure must not loop retry');
      expect(
        _statusOf(cascade1, c1, EffectDependencyStage.aiCutout),
        EffectCascadeNodeStatus.failed,
      );

      // Cancel.
      final s2 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t8b');
      addTearDown(s2.dispose);
      s2.putMedia(_videoMedia('asset-a', hash: _hashA));
      final c2 = _insertClip(s2, 'asset-a');
      final ctrl2 = s2.professional;
      ctrl2.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate = Completer<void>();
      var calls2 = 0;
      ctrl2.portraitMatter = _FakeMatting((req) async {
        calls2++;
        if (calls2 == 2) await gate.future;
        return _matteOk(req.background, '/cache/matte_t8b_$calls2.mp4');
      });
      _setClipVisualEffects(s2, c2, _color('fx', 0.1));
      await ctrl2.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(s2, c2, _color('fx', 0.6));
      await _settleUntil(() => calls2 == 2, reason: 'auto cutout did not start');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: phase8EffectDependencyChainWidgets(ctrl2)),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('取消本次更新'), findsOneWidget);
      await tester.tap(find.text('取消本次更新'));
      await tester.pump();
      gate.complete();
      await _settleTurns(80);
      expect(calls2, 2);
      expect(
        ctrl2.effectDependencyCascade.artifactFor(c2, EffectDependencyStage.aiCutout),
        isNot('/cache/matte_t8b_2.mp4'),
      );

      // Lock.
      final s3 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t8c');
      addTearDown(s3.dispose);
      s3.putMedia(_videoMedia('asset-a', hash: _hashA));
      final c3 = _insertClip(s3, 'asset-a');
      final ctrl3 = s3.professional;
      ctrl3.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate3 = Completer<void>();
      var calls3 = 0;
      ctrl3.portraitMatter = _FakeMatting((req) async {
        calls3++;
        if (calls3 == 2) await gate3.future;
        return _matteOk(req.background, '/cache/matte_t8c_$calls3.mp4');
      });
      _setClipVisualEffects(s3, c3, _color('fx', 0.1));
      await ctrl3.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(s3, c3, _color('fx', 0.7));
      await _settleUntil(() => calls3 == 2, reason: 'auto cutout did not start');
      final trackId = s3.clips.firstWhere((c) => c.id == c3).trackId;
      s3.setTrack(trackId, locked: true);
      gate3.complete();
      await _settleTurns(80);
      expect(
        ctrl3.effectDependencyCascade.artifactFor(c3, EffectDependencyStage.aiCutout),
        isNot('/cache/matte_t8c_2.mp4'),
        reason: 'locked track must not be written',
      );
      expect(calls3, 2);
      s3.setTrack(trackId, locked: false);
      await _settleUntil(() => calls3 >= 3, reason: 'unlock did not rerun once');
      await _settleTurns(80);
      expect(calls3, 3);
      expect(
        ctrl3.effectDependencyCascade.artifactFor(c3, EffectDependencyStage.aiCutout),
        '/cache/matte_t8c_3.mp4',
      );
    });

    test('T9 background rerun writes target clip without stealing selection or media', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t9');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-b', hash: _hashB));
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipB = _insertClip(session, 'asset-b');
      final clipA = _insertClip(session, 'asset-a');
      session.selectClip(clipA);
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate = Completer<void>();
      var calls = 0;
      final matting = _FakeMatting((req) async {
        calls++;
        if (calls == 2) await gate.future;
        return _matteOk(req.background, '/cache/matte_t9_$calls.mp4');
      });
      ctrl.portraitMatter = matting;
      _setClipVisualEffects(session, clipA, _color('fx', 0.1));
      await ctrl.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(session, clipA, _color('fx', 0.8));
      await _settleUntil(() => calls == 2, reason: 'auto cutout did not start');
      session.selectClip(clipB);
      gate.complete();
      await _settleUntil(() => _clipAiSettled(cascade, clipA));
      await _settleTurns(60);
      expect(_selectedId(session), clipB);
      expect(cascade.artifactFor(clipA, EffectDependencyStage.aiCutout), '/cache/matte_t9_2.mp4');
      final cfgA = Map<String, dynamic>.from(
        (session.professionalPanelPreview['clips'] as Map)[clipA] as Map,
      );
      expect(cfgA['mattingMediaPath'], isNotNull);

      // Source slip on A must use A's own media, not the first media-bin entry B.
      session.selectClip(clipA);
      final before = calls;
      session.slipSelected(sourceDeltaUs: 150000);
      await _settleUntil(() => calls > before, reason: 'source slip did not auto rerun A');
      await _settleTurns(40);
      expect(matting.mediaRefs.last, isNot('/media/asset-b.mp4'));
      expect(
        matting.mediaRefs.last == '/media/asset-a.mp4' ||
            matting.mediaRefs.last.contains(clipA),
        isTrue,
        reason: 'A input was ${matting.mediaRefs.last}',
      );
    });

    test('T10 project switch and dispose discard old in-flight results', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t10');
      addTearDown(() {
        if (!session.isDisposed) session.dispose();
      });
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate = Completer<void>();
      var calls = 0;
      ctrl.portraitMatter = _FakeMatting((req) async {
        calls++;
        if (calls == 2) await gate.future;
        return _matteOk(req.background, '/cache/matte_t10_$calls.mp4');
      });
      _setClipVisualEffects(session, clipA, _color('fx', 0.1));
      await ctrl.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(session, clipA, _color('fx', 0.9));
      await _settleUntil(() => calls == 2, reason: 'auto cutout did not start');
      session.bindDraft(draftId: 'd-a4-t10-other');
      gate.complete();
      await _settleTurns(80);
      expect(
        ctrl.effectDependencyCascade.artifactFor(clipA, EffectDependencyStage.aiCutout),
        isNot('/cache/matte_t10_2.mp4'),
      );

      final s2 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t10b');
      s2.putMedia(_videoMedia('asset-a', hash: _hashA));
      final c2 = _insertClip(s2, 'asset-a');
      final ctrl2 = s2.professional;
      ctrl2.setEffectChainProcessor(_FakeEffectChainProcessor());
      final gate2 = Completer<void>();
      var calls2 = 0;
      ctrl2.portraitMatter = _FakeMatting((req) async {
        calls2++;
        if (calls2 == 2) await gate2.future;
        return _matteOk(req.background, '/cache/matte_t10b_$calls2.mp4');
      });
      _setClipVisualEffects(s2, c2, _color('fx', 0.1));
      await ctrl2.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(s2, c2, _color('fx', 0.9));
      await _settleUntil(() => calls2 == 2, reason: 'auto cutout did not start');
      s2.dispose();
      gate2.complete();
      await _settleTurns(80);
    });

    test('T11 toggle catches backlog; export, manual captions and missing processor stay honest', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t11');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-a', hash: _hashA));
      final clipA = _insertClip(session, 'asset-a');
      final ctrl = session.professional;
      final cascade = ctrl.effectDependencyCascade;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      var matteCalls = 0;
      final matting = _FakeMatting((req) async {
        matteCalls++;
        return _matteOk(req.background, '/cache/matte_t11_$matteCalls.mp4');
      });
      final voice = _FakeVoiceEnhancer((req) async {
        return _voiceOk(req.preset, '/cache/denoise_t11_${req.preset.id}.wav');
      });
      final asr = _FakeAsr((req) async => _asrOk('自动 识别 文本'));
      ctrl.portraitMatter = matting;
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      cascade.autoRerunEnabled = false;
      _setClipVisualEffects(session, clipA, _color('fx', 0.1));
      await ctrl.runLocalPortraitMatte();
      await _settleTurns();
      _setClipVisualEffects(session, clipA, _color('fx', 0.5));
      await _settleTurns(60);
      expect(matteCalls, 1);
      cascade.autoRerunEnabled = true;
      await _settleUntil(() => matteCalls == 2, reason: 'enabling auto rerun did not catch backlog');
      await _settleTurns(40);
      expect(matteCalls, 2);

      await ctrl.runLocalVoiceEnhance();
      await ctrl.runLocalWhisperAsr();
      final prev = Map<String, dynamic>.from(session.professionalPanelPreview);
      final clipsMap = Map<String, dynamic>.from(prev['clips'] as Map? ?? {});
      final clipCfg = Map<String, dynamic>.from(clipsMap[clipA] as Map? ?? {});
      clipCfg['manualPrimaryEdited'] = true;
      clipCfg['primaryText'] = '人工手改主字幕';
      clipCfg['asrWords'] = [
        {'text': '手改词', 'startMs': 0, 'endMs': 400, 'confidence': 1.0, 'manualEdited': true},
      ];
      clipsMap[clipA] = clipCfg;
      prev['clips'] = clipsMap;
      session.commitProfessional(prev, message: 'Manual caption edit');
      ctrl.setVoiceEnhancePreset('strong_denoise');
      await _settleUntil(
        () => asr.mediaPaths.length >= 2 && _clipAiSettled(cascade, clipA),
        reason: 'denoise change did not cascade to ASR',
      );
      final afterCfg = Map<String, dynamic>.from(
        (session.professionalPanelPreview['clips'] as Map)[clipA] as Map,
      );
      expect(afterCfg['primaryText'], '人工手改主字幕');
      expect(
        (afterCfg['asrWords'] as List).any(
          (w) => w is Map && w['text'] == '手改词' && w['manualEdited'] == true,
        ),
        isTrue,
      );

      final exportJobId = ctrl.queue.enqueue(
        id: 'exp-a4',
        timelineId: 'tl-a4',
        outputName: 'a4.mp4',
        preset: ExportPreset.h264,
      );
      ctrl.queue.startNext();
      ctrl.queue.complete(exportJobId);
      _setClipVisualEffects(session, clipA, _color('fx', 0.95));
      await _settleUntil(() => matteCalls >= 3 && _clipAiSettled(cascade, clipA));
      await _settleTurns(40);
      expect(session.staleExportJobIds, contains(exportJobId));
      expect(ctrl.queue.jobs.length, 1);

      ctrl.setEffectChainProcessor(null);
      final beforeMissing = matteCalls;
      _setClipVisualEffects(session, clipA, _color('fx', 0.33));
      await _settleUntil(
        () =>
            _statusOf(cascade, clipA, EffectDependencyStage.aiCutout) ==
            EffectCascadeNodeStatus.processorUnavailable,
        reason: 'missing processor not reported',
      );
      await _settleTurns(40);
      expect(matteCalls, beforeMissing);
      final node = cascade
          .nodesForClip(clipA)
          .firstWhere((n) => n.stage == EffectDependencyStage.aiCutout);
      expect(node.staleReason, contains('当前平台不可用真实效果链处理'));
    });

    testWidgets('T12 three viewports, dynamic skins, live status, cancel button', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a4-t12');
      addTearDown(session.dispose);
      session.putMedia(_videoMedia('asset-ui', hash: _hashA));
      final clipA = _insertClip(session, 'asset-ui');
      final ctrl = session.professional;
      ctrl.setEffectChainProcessor(_FakeEffectChainProcessor());
      ctrl.portraitMatter = _FakeMatting(
        (req) async => _matteOk(req.background, '/cache/matte_ui.mp4'),
      );
      await ctrl.runLocalPortraitMatte();
      _setClipVisualEffects(session, clipA, _color('fx', 0.4));
      ctrl.effectDependencyCascade.autoRerunEnabled = false;

      for (final size in const [Size(1440, 900), Size(1024, 768), Size(390, 844)]) {
        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastDark,
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          final theme = EditingBayTokens.themeDataFor(skinMode: skin);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(children: phase8EffectDependencyChainWidgets(ctrl)),
                ),
              ),
            ),
          );
          // MaterialApp lerps ThemeData changes; advance past the theme animation.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
          expect(find.byKey(EffectDependencyChainKeys.sectionKey), findsOneWidget);
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
          final container = tester.widget<Container>(
            find.byKey(EffectDependencyChainKeys.sectionKey),
          );
          final decoration = container.decoration! as BoxDecoration;
          final palette = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          expect(decoration.color, Color(palette.surface));
          for (final label in ['按依赖顺序重跑下游', '自动重跑：关', '取消本次更新', '重试更新此片段']) {
            final finder = find.widgetWithText(OutlinedButton, label);
            expect(finder, findsOneWidget, reason: '$label missing at $size');
            final box = tester.getSize(finder);
            expect(box.height, greaterThanOrEqualTo(48.0));
            expect(box.width, greaterThanOrEqualTo(48.0));
          }
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();

      ctrl.effectDependencyCascade.autoRerunEnabled = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: phase8EffectDependencyChainWidgets(ctrl)),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('自动重跑：开'), findsOneWidget);
      await tester.tap(find.text('自动重跑：开'));
      await tester.pump();
      expect(find.text('自动重跑：关'), findsOneWidget);
      await tester.tap(find.text('自动重跑：关'));
      await tester.pump();
      expect(find.text('自动重跑：开'), findsOneWidget);
      expect(find.text('取消本次更新'), findsOneWidget);
    });
  });
}
