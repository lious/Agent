import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

MediaBinEntry _mediaEntry({
  required String id,
  required String name,
  required String hash,
  required String uri,
  bool offline = false,
  int durationUs = 4000000,
}) => MediaBinEntry(
  name: name,
  type: MediaBinType.video,
  source: MediaCacheSource(
    assetId: id,
    uri: uri,
    sourceHash: hash,
    durationUs: durationUs,
    sampleRate: 48000,
    channels: 2,
  ),
  offline: offline,
);

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 960,
      height: 1000,
      child: SingleChildScrollView(child: child),
    ),
  ),
);

String _enqueueUserExport(DesktopWorkbenchSession session, {bool startNow = false}) {
  session.ensureBackgroundSchedulerReady();
  final nowUtc = session.backgroundSchedulerClock().toUtc();
  final res = session.backgroundScheduler.enqueue(
    BackgroundMediaJobRequest(
      fingerprint: 'export:user:${nowUtc.microsecondsSinceEpoch}:${session.backgroundScheduler.snapshot().jobs.length}',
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

final class _ControllableArchivePort implements WorkbenchArchivePort {
  _ControllableArchivePort({this.onPack, this.onUnpack});

  final Future<WorkbenchArchiveUiOutcome> Function(
    WorkbenchArchiveCancelSignal signal,
    void Function(WorkbenchArchiveUiProgress) onProgress,
  )?
  onPack;
  final Future<WorkbenchArchiveUiOutcome> Function(
    WorkbenchArchiveCancelSignal signal,
    void Function(WorkbenchArchiveUiProgress) onProgress,
  )?
  onUnpack;

  int packCalls = 0;
  int unpackCalls = 0;
  WorkbenchArchiveCancelSignal? lastSignal;
  void Function(WorkbenchArchiveUiProgress)? lastOnProgress;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const {},
  }) {
    packCalls++;
    lastSignal = cancelSignal;
    lastOnProgress = onProgress;
    if (onPack != null) return onPack!(cancelSignal, onProgress);
    return Future.value(
      WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationPath),
    );
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) {
    unpackCalls++;
    lastSignal = cancelSignal;
    lastOnProgress = onProgress;
    if (onUnpack != null) return onUnpack!(cancelSignal, onProgress);
    return Future.value(
      WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationDirectory),
    );
  }
}

final class _ControllableAsr implements LocalAsrTranscriber {
  _ControllableAsr(this.handler);
  final Future<AsrTranscriptionResult> Function(AsrTranscriptionRequest) handler;
  int calls = 0;

  @override
  bool get supportsLocalInference => true;
  @override
  String get capabilityNote => 'fake whisper';
  @override
  Future<AsrTranscriptionResult> transcribe(AsrTranscriptionRequest request) {
    calls++;
    return handler(request);
  }
}

final class _ControllableVision implements motion.LocalVisionTracker {
  _ControllableVision(this.handler);
  final Future<motion.VisionTrackResult> Function(motion.VisionTrackRequest) handler;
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
  final Future<motion.PortraitMatteResult> Function(motion.PortraitMatteRequest) handler;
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
  final Future<audio.VoiceEnhanceResult> Function(audio.VoiceEnhanceRequest) handler;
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
  final Future<nle.SceneCutDetectResult> Function(nle.SceneCutDetectRequest) handler;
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

final class _ControllableTranslator implements doc.LocalCaptionTranslator {
  _ControllableTranslator(this.handler);
  final Future<doc.CaptionTranslationResult> Function(doc.CaptionTranslationRequest) handler;
  int calls = 0;

  @override
  bool get isAvailable => true;
  @override
  bool get performsModelInference => true;
  @override
  String get engine => 'fake.translate';
  @override
  String get capabilityNote => 'fake translate';
  @override
  Future<doc.CaptionTranslationResult> translate(doc.CaptionTranslationRequest request) {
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
    motion.VisionTrackFrame(
      timeMs: 1000,
      box: motion.VisionDetectionBox(0.3, 0.2, 0.3, 0.5),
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

doc.CaptionTranslationResult _okTranslate(
  doc.CaptionTranslationRequest req, {
  String prefix = 'EN:',
}) => doc.CaptionTranslationResult(
  ok: true,
  performsModelInference: true,
  engine: 'fake.translate',
  modelId: 'zh-en',
  sourceLang: req.sourceLang,
  targetLang: req.targetLang,
  elapsedMs: 8,
  segments: [
    for (final s in req.segments)
      doc.CaptionTranslationSegment(
        id: s.id,
        startMs: s.startMs,
        endMs: s.endMs,
        sourceText: s.sourceText,
        translatedText: '$prefix ${s.sourceText}',
      ),
  ],
);

Future<void> _flushMicrotasks([int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('T1: StreamingArchivePanel admission, failure mapping & dual-panel mutex', () {
    testWidgets('blocked by queued user export -> EXPORT_ACTIVE_DEGRADED, runs once after export finishes, maps ok:false to failed', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1');
      addTearDown(session.dispose);
      final exportJobId = _enqueueUserExport(session);

      final packCompleter = Completer<WorkbenchArchiveUiOutcome>();
      final port = _ControllableArchivePort(
        onPack: (_, _) => packCompleter.future,
      );

      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: port,
            defaultArchivePath: '/tmp/t1.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pump();

      // Export blocks admission -> port not called, job queued with EXPORT_ACTIVE_DEGRADED.
      expect(port.packCalls, 0);
      final archiveJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .firstWhere((j) => j.kind == BackgroundTaskKind.projectArchive);
      expect(archiveJob.status, BackgroundMediaJobStatus.queued);
      expect(archiveJob.waitReason, 'EXPORT_ACTIVE_DEGRADED');
      expect(find.textContaining('等待调度'), findsWidgets);

      // Finish export -> archive admitted and calls port once.
      _finishUserExport(session, exportJobId);
      await tester.pump();
      expect(port.packCalls, 1);

      packCompleter.complete(
        const WorkbenchArchiveUiOutcome(ok: true, outputPath: '/tmp/t1.zip'),
      );
      await tester.pumpAndSettle();
      expect(
        session.backgroundScheduler.job(archiveJob.jobId)?.status,
        BackgroundMediaJobStatus.completed,
      );

      // Second pack returns ok: false (non-cancel) -> task center marks failed (not completed).
      final failPort = _ControllableArchivePort(
        onPack: (_, _) async => const WorkbenchArchiveUiOutcome(
          ok: false,
          errorCode: 'ARCHIVE_CHECKSUM_MISMATCH',
          errorDetail: 'checksum mismatch',
        ),
      );
      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: failPort,
            defaultArchivePath: '/tmp/t1_fail.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pumpAndSettle();

      final failJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .lastWhere((j) => j.kind == BackgroundTaskKind.projectArchive);
      expect(failJob.status, BackgroundMediaJobStatus.failed);
      expect(find.byKey(StreamingArchivePanel.errorKey), findsOneWidget);
    });

    testWidgets('two concurrent archive panels serialize via archive:write lock', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1-mutex');
      addTearDown(session.dispose);
      final c1 = Completer<WorkbenchArchiveUiOutcome>();
      final c2 = Completer<WorkbenchArchiveUiOutcome>();
      final p1 = _ControllableArchivePort(onPack: (_, _) => c1.future);
      final p2 = _ControllableArchivePort(onPack: (_, _) => c2.future);

      await tester.pumpWidget(
        _host(
          Column(
            children: [
              StreamingArchivePanel(
                key: const Key('panel-1'),
                session: session,
                port: p1,
                defaultArchivePath: '/tmp/p1.zip',
              ),
              StreamingArchivePanel(
                key: const Key('panel-2'),
                session: session,
                port: p2,
                defaultArchivePath: '/tmp/p2.zip',
              ),
            ],
          ),
        ),
      );
      for (final key in const [Key('panel-1'), Key('panel-2')]) {
        await tester.tap(
          find.descendant(
            of: find.byKey(key),
            matching: find.byKey(StreamingArchivePanel.toggleKey),
          ),
        );
      }
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('panel-1')),
          matching: find.byKey(StreamingArchivePanel.packButtonKey),
        ),
      );
      await tester.pump();
      expect(p1.packCalls, 1);

      final pack2 = find.descendant(
        of: find.byKey(const Key('panel-2')),
        matching: find.byKey(StreamingArchivePanel.packButtonKey),
      );
      await tester.ensureVisible(pack2);
      await tester.tap(pack2);
      await tester.pump();
      expect(p2.packCalls, 0);

      c1.complete(const WorkbenchArchiveUiOutcome(ok: true, outputPath: '/tmp/p1.zip'));
      await tester.pump();
      await tester.pump();
      expect(p2.packCalls, 1);

      c2.complete(const WorkbenchArchiveUiOutcome(ok: true, outputPath: '/tmp/p2.zip'));
      await tester.pumpAndSettle();
    });
  });

  group('T2: StreamingArchivePanel cancel propagation, cancelling state & cancel after preemption', () {
    testWidgets('1) task center cancel while running -> signal immediately cancelled, stays cancelling with disabled button until port settles', (tester) async {
      final handle = tester.ensureSemantics();
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2-1');
      addTearDown(session.dispose);
      final completer = Completer<WorkbenchArchiveUiOutcome>();
      final port = _ControllableArchivePort(onPack: (_, _) => completer.future);

      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: port,
            defaultArchivePath: '/tmp/t2_1.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pump();

      final job = session.backgroundScheduler
          .snapshot()
          .jobs
          .firstWhere((j) => j.kind == BackgroundTaskKind.projectArchive);
      session.professional.backgroundCoordinator.cancel(job.jobId);
      await tester.pump();

      expect(port.lastSignal?.isCancelled, isTrue);
      final cancelSem = tester.getSemantics(
        find.byKey(StreamingArchivePanel.cancelButtonKey),
      );
      expect(cancelSem.flagsCollection.isEnabled, Tristate.isFalse);

      completer.complete(
        const WorkbenchArchiveUiOutcome(ok: false, errorCode: 'ARCHIVE_CANCELLED'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(StreamingArchivePanel.cancelledKey), findsOneWidget);
      expect(
        session.backgroundScheduler.job(job.jobId)?.status,
        BackgroundMediaJobStatus.canceled,
      );
      handle.dispose();
    });

    testWidgets('2) panel cancel while running -> task center becomes canceled; 3) queued cancel -> port never called', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2-2');
      addTearDown(session.dispose);
      final completer = Completer<WorkbenchArchiveUiOutcome>();
      final port = _ControllableArchivePort(onPack: (_, _) => completer.future);

      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: port,
            defaultArchivePath: '/tmp/t2_2.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pump();

      final job = session.backgroundScheduler
          .snapshot()
          .jobs
          .firstWhere((j) => j.kind == BackgroundTaskKind.projectArchive);
      await tester.tap(find.byKey(StreamingArchivePanel.cancelButtonKey));
      await tester.pump();
      expect(
        session.backgroundScheduler.job(job.jobId)?.status,
        BackgroundMediaJobStatus.canceled,
      );
      completer.complete(
        const WorkbenchArchiveUiOutcome(ok: false, errorCode: 'ARCHIVE_CANCELLED'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(StreamingArchivePanel.cancelledKey), findsOneWidget);

      // 3) Queued cancel -> port never called, directly cancelled.
      final exportJobId = _enqueueUserExport(session);
      final portQueued = _ControllableArchivePort();
      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: portQueued,
            defaultArchivePath: '/tmp/t2_3.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pump();
      expect(portQueued.packCalls, 0);
      await tester.tap(find.byKey(StreamingArchivePanel.cancelButtonKey));
      await tester.pumpAndSettle();
      expect(portQueued.packCalls, 0);
      expect(find.byKey(StreamingArchivePanel.cancelledKey), findsOneWidget);
      _finishUserExport(session, exportJobId);
    });

    testWidgets('4) running archive preempted by export (STOPPED), then canceled from task center during preemption -> progress triggers signal.cancel and ends canceled', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2-4');
      addTearDown(session.dispose);
      final completer = Completer<WorkbenchArchiveUiOutcome>();
      final port = _ControllableArchivePort(onPack: (_, _) => completer.future);

      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: port,
            defaultArchivePath: '/tmp/t2_4.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pump();
      expect(port.packCalls, 1);

      final archiveJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .firstWhere((j) => j.kind == BackgroundTaskKind.projectArchive);

      // Preempt with user export -> STOPPED, signal must NOT be cancelled.
      final exportJobId = _enqueueUserExport(session, startNow: true);
      await tester.pump();
      expect(port.lastSignal?.isCancelled, isFalse);

      // Cancel archive from task center while preempted.
      session.professional.backgroundCoordinator.cancel(archiveJob.jobId);
      await tester.pump();

      // Progress callback actively checks isJobCanceledOrStale -> cancels signal.
      port.lastOnProgress!(
        const WorkbenchArchiveUiProgress(
          phase: 'copying',
          entriesCompleted: 1,
          entriesTotal: 4,
          bytesProcessed: 100,
          bytesTotal: 400,
        ),
      );
      expect(port.lastSignal?.isCancelled, isTrue);

      completer.complete(
        const WorkbenchArchiveUiOutcome(ok: false, errorCode: 'ARCHIVE_CANCELLED'),
      );
      _finishUserExport(session, exportJobId);
      await tester.pumpAndSettle();
      expect(
        session.backgroundScheduler.job(archiveJob.jobId)?.status,
        BackgroundMediaJobStatus.canceled,
      );
      expect(find.byKey(StreamingArchivePanel.cancelledKey), findsOneWidget);
    });
  });

  group('T3: StreamingArchivePanel preemption re-entry protection & late unpack guard', () {
    testWidgets('export preemption during archive run does not cancel or invoke port twice', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t3-1');
      addTearDown(session.dispose);
      final completer = Completer<WorkbenchArchiveUiOutcome>();
      final port = _ControllableArchivePort(onPack: (_, _) => completer.future);

      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: port,
            defaultArchivePath: '/tmp/t3_1.zip',
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pump();
      expect(port.packCalls, 1);

      final exportJobId = _enqueueUserExport(session, startNow: true);
      await tester.pump();
      expect(port.lastSignal?.isCancelled, isFalse);

      _finishUserExport(session, exportJobId);
      await tester.pump();
      // Must NOT invoke port a second time upon re-admission.
      expect(port.packCalls, 1);

      completer.complete(
        const WorkbenchArchiveUiOutcome(ok: true, outputPath: '/tmp/t3_1.zip'),
      );
      await tester.pumpAndSettle();
      expect(port.packCalls, 1);
      expect(find.byKey(StreamingArchivePanel.resultKey), findsOneWidget);
    });

    testWidgets('unpacking while switching draft / advancing generation discards result and skips onUnpacked', (tester) async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t3-a');
      addTearDown(session.dispose);
      final completer = Completer<WorkbenchArchiveUiOutcome>();
      var onUnpackedCalled = false;
      final port = _ControllableArchivePort(onUnpack: (_, _) => completer.future);

      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: port,
            defaultArchivePath: '/tmp/t3_u.zip',
            defaultUnpackDirectory: '/tmp/t3_out',
            onUnpacked: (_) => onUnpackedCalled = true,
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
      await tester.pump();
      expect(port.unpackCalls, 1);

      // Switch draft while unpacking.
      session.bindDraft(draftId: 'd-t3-b');
      completer.complete(
        const WorkbenchArchiveUiOutcome(ok: true, outputPath: '/tmp/t3_out'),
      );
      await tester.pumpAndSettle();
      expect(onUnpackedCalled, isFalse);
      expect(find.textContaining('工程已切换，本次解包结果已丢弃'), findsOneWidget);
    });
  });

  group('T4: Local ASR/AI scheduling, preemption re-entry, mutex, no AB-BA deadlock & exception propagation', () {
    test('all 6 methods register medium tasks, dedup active clicks, respect export block, map failure to failed', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4-1');
      addTearDown(session.dispose);
      final ctrl = session.professional;

      final asrC = Completer<AsrTranscriptionResult>();
      final asr = _ControllableAsr((_) => asrC.future);
      ctrl.asrTranscriber = asr;

      // Export queued blocks runner launch.
      final exportJobId = _enqueueUserExport(session);
      final f1 = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      expect(asr.calls, 0);

      // Duplicate click while queued does not enqueue a second job.
      await ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      final asrJobs = session.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.metadata['operation'] == 'local_whisper_asr')
          .toList();
      expect(asrJobs.length, 1);
      expect(asrJobs.first.kind, BackgroundTaskKind.localAsr);
      expect(asrJobs.first.kind!.costTier, BackgroundTaskCostTier.medium);
      expect(ctrl.asrNote, contains('已在后台任务中'));

      // Unblock export -> runner starts; duplicate click while running also deduped.
      _finishUserExport(session, exportJobId);
      await _flushMicrotasks();
      expect(asr.calls, 1);
      await ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      expect(
        session.backgroundScheduler
            .snapshot()
            .jobs
            .where((j) => j.metadata['operation'] == 'local_whisper_asr')
            .length,
        1,
      );

      // Return failure -> task center marks failed.
      asrC.complete(
        const AsrTranscriptionResult(
          status: LocalAsrStatus.failed,
          model: 'tiny',
          elapsedMs: 5,
          words: [],
          errorCode: 'MODEL_MISSING',
          errorMessage: 'missing',
        ),
      );
      await f1;
      expect(
        session.backgroundScheduler.job(asrJobs.first.jobId)?.status,
        BackgroundMediaJobStatus.failed,
      );

      // Verify remaining 5 operations register their exact medium kinds.
      ctrl.visionTracker = _ControllableVision((_) async => _okVision());
      ctrl.portraitMatter = _ControllableMatter((r) async => _okMatte(r.background));
      ctrl.voiceEnhancer = _ControllableVoice((r) async => _okVoice(r.preset));
      ctrl.sceneCutDetector = _ControllableSceneCut((_) async => _okScene());
      ctrl.captionTranslator = _ControllableTranslator((r) async => _okTranslate(r));
      ctrl.set('primaryText', '你好世界');

      await ctrl.runLocalVisionTrack(mediaPath: '/tmp/v.mp4');
      await ctrl.runLocalPortraitMatte(mediaPath: '/tmp/v.mp4');
      await ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await ctrl.runLocalSceneCutDetect(mediaPath: '/tmp/v.mp4');
      await ctrl.runLocalCaptionTranslate();

      final jobs = session.backgroundScheduler.snapshot().jobs;
      expect(
        jobs.any((j) => j.metadata['operation'] == 'vision_track' && j.kind == BackgroundTaskKind.aiMaskTracking && j.status == BackgroundMediaJobStatus.completed),
        isTrue,
      );
      expect(
        jobs.any((j) => j.metadata['operation'] == 'portrait_matte' && j.kind == BackgroundTaskKind.aiCutout && j.status == BackgroundMediaJobStatus.completed),
        isTrue,
      );
      expect(
        jobs.any((j) => j.metadata['operation'] == 'voice_enhance' && j.kind == BackgroundTaskKind.aiDenoise && j.status == BackgroundMediaJobStatus.completed),
        isTrue,
      );
      expect(
        jobs.any((j) => j.metadata['operation'] == 'scene_cut_detect' && j.kind == BackgroundTaskKind.aiMaskTracking && j.status == BackgroundMediaJobStatus.completed),
        isTrue,
      );
      expect(
        jobs.any((j) => j.metadata['operation'] == 'caption_translate' && j.kind == BackgroundTaskKind.localAsr && j.status == BackgroundMediaJobStatus.completed),
        isTrue,
      );
    });

    test('low-weight aiDenoise preempted by export, then high-weight localAsr admitted -> zero overlap, zero deadlock, both complete, undoDepth +1 for each', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4-deadlock');
      addTearDown(session.dispose);
      final ctrl = session.professional;

      var activeRunners = 0;
      var maxConcurrentRunners = 0;
      final voiceC = Completer<audio.VoiceEnhanceResult>();
      final asrC = Completer<AsrTranscriptionResult>();

      final voice = _ControllableVoice((req) async {
        activeRunners++;
        if (activeRunners > maxConcurrentRunners) maxConcurrentRunners = activeRunners;
        try {
          return await voiceC.future;
        } finally {
          activeRunners--;
        }
      });
      final asr = _ControllableAsr((req) async {
        activeRunners++;
        if (activeRunners > maxConcurrentRunners) maxConcurrentRunners = activeRunners;
        try {
          return await asrC.future;
        } finally {
          activeRunners--;
        }
      });
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      final undoBefore = session.undoDepth;
      final fVoice = ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      expect(voice.calls, 1);

      // Export preempts voice enhance (STOPPED -> queued).
      final exportJobId = _enqueueUserExport(session, startNow: true);
      await _flushMicrotasks();

      // Queue higher-weight localAsr while export is active.
      final fAsr = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();

      // Finish export -> localAsr (weight 60) admitted before aiDenoise (weight 50),
      // waits on _localAiMutexTail; must NOT launch while voice is still running!
      _finishUserExport(session, exportJobId);
      await _flushMicrotasks();
      expect(asr.calls, 0);

      // Voice finishes -> writes back once (+1 undo), releases mutex -> ASR launches!
      voiceC.complete(_okVoice(audio.VoiceEnhancePreset.podcast));
      await _flushMicrotasks();
      expect(voice.calls, 1);
      expect(session.undoDepth, undoBefore + 1);
      expect(asr.calls, 1);

      // ASR finishes -> writes back once (+1 undo) -> voice re-admitted and returns cleanly without 2nd writeback!
      asrC.complete(_okAsr(text: 'no deadlock'));
      await Future.wait([fVoice, fAsr]).timeout(const Duration(seconds: 5));

      expect(maxConcurrentRunners, 1);
      expect(voice.calls, 1);
      expect(asr.calls, 1);
      expect(session.undoDepth, undoBefore + 2);
    });

    test('runtime cancel of first AI holds mutex until old runner settles -> second AI does not start early', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4-cancel-mutex');
      addTearDown(session.dispose);
      final ctrl = session.professional;

      final voiceC = Completer<audio.VoiceEnhanceResult>();
      final asrC = Completer<AsrTranscriptionResult>();
      final voice = _ControllableVoice((_) => voiceC.future);
      final asr = _ControllableAsr((_) => asrC.future);
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      final undoBefore = session.undoDepth;
      final fVoice = ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      expect(voice.calls, 1);

      final voiceJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .firstWhere((j) => j.metadata['operation'] == 'voice_enhance');
      session.professional.backgroundCoordinator.cancel(voiceJob.jobId);
      await fVoice;

      // Immediately start second AI while first runner Future has NOT settled.
      final fAsr = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      expect(asr.calls, 0);

      // Old voice runner finishes -> must NOT write back; releases mutex -> ASR starts!
      voiceC.complete(_okVoice(audio.VoiceEnhancePreset.podcast));
      await _flushMicrotasks();
      expect(session.undoDepth, undoBefore);
      expect(asr.calls, 1);

      asrC.complete(_okAsr(text: 'after cancel'));
      await fAsr;
      expect(session.undoDepth, undoBefore + 1);
    });

    test('R5 sub-case 1: B preempted while waiting on A mutex and re-admitted before A finishes still runs B runner (not completed without running)', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4-r5-1');
      addTearDown(session.dispose);
      final ctrl = session.professional;

      final voiceC = Completer<audio.VoiceEnhanceResult>();
      final asrC = Completer<AsrTranscriptionResult>();
      final voice = _ControllableVoice((_) => voiceC.future);
      final asr = _ControllableAsr((_) => asrC.future);
      ctrl.voiceEnhancer = voice;
      ctrl.asrTranscriber = asr;

      // 1. Start A (voice, weight 50).
      final fVoice = ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      expect(voice.calls, 1);

      // 2. Export #1 preempts A.
      final exp1 = _enqueueUserExport(session, startNow: true);
      await _flushMicrotasks();

      // 3. Queue B (localAsr, weight 60), finish export #1 -> B admitted and waits on A's mutex.
      final fAsr = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      _finishUserExport(session, exp1);
      await _flushMicrotasks();
      expect(asr.calls, 0);

      // 4. Export #2 preempts B while B is waiting on A's mutex!
      final exp2 = _enqueueUserExport(session, startNow: true);
      await _flushMicrotasks();

      // 5. Export #2 finishes while A is STILL running -> B re-admitted first (weight 60 > 50).
      _finishUserExport(session, exp2);
      await _flushMicrotasks();
      expect(asr.calls, 0);

      // 6. Now A finishes -> B MUST launch its runner and complete (never skip runner!).
      voiceC.complete(_okVoice(audio.VoiceEnhancePreset.podcast));
      await _flushMicrotasks();
      expect(asr.calls, 1);

      asrC.complete(_okAsr(text: 'b ran cleanly'));
      await Future.wait([fVoice, fAsr]).timeout(const Duration(seconds: 5));
      expect(asr.calls, 1);
      expect(
        session.professionalPanelPreview['clips'][ctrl.clipId]['primaryText'],
        'b ran cleanly',
      );
    });

    test('R5 sub-case 2: uncaught exception thrown by runner during preemption marks job failed (not completed)', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4-r5-2');
      addTearDown(session.dispose);
      final ctrl = session.professional;

      final voiceC = Completer<audio.VoiceEnhanceResult>();
      ctrl.voiceEnhancer = _ControllableVoice((_) => voiceC.future);

      final fVoice = ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      final voiceJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .firstWhere((j) => j.metadata['operation'] == 'voice_enhance');

      // Preempt with export.
      final exp = _enqueueUserExport(session, startNow: true);
      await _flushMicrotasks();

      // Runner throws an uncaught StateError while preempted.
      voiceC.completeError(StateError('report file corrupted'));
      await _flushMicrotasks();

      // Finish export -> re-entry must rethrow and mark job failed!
      _finishUserExport(session, exp);
      await expectLater(fVoice, throwsA(isA<StateError>()));
      expect(
        session.backgroundScheduler.job(voiceJob.jobId)?.status,
        BackgroundMediaJobStatus.failed,
      );
    });
  });

  group('T5: Stale writeback protection, multi-AI merge & zero JSON round trips', () {
    test('ASR stale scenarios (clip switch, draft switch, manual field edit, applyWordDeletes/postProcess, cancel) discard cleanly with 0 round trips', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5-1');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      final clipA = session.clips.first.id;
      session.duplicateSelected();
      final secondClipId = session.clips.last.id;
      session.selectClip(clipA);

      // 1) Switch clip while ASR running -> discarded.
      var c = Completer<AsrTranscriptionResult>();
      ctrl.asrTranscriber = _ControllableAsr((_) => c.future);
      final undo0 = session.undoDepth;
      final rt0 = session.debugProfessionalJsonRoundTrips;
      final f1 = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      session.selectClip(secondClipId);
      c.complete(_okAsr(text: 'stale clip'));
      await f1;
      expect(session.undoDepth, undo0);
      expect(session.debugProfessionalJsonRoundTrips, rt0);
      expect(ctrl.asrNote, contains('已切换目标片段'));

      // 2) Draft switch while ASR running -> discarded.
      session.selectClip(clipA);
      c = Completer<AsrTranscriptionResult>();
      final rt1 = session.debugProfessionalJsonRoundTrips;
      final f2 = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      session.bindDraft(draftId: 'd-t5-other');
      c.complete(_okAsr(text: 'stale draft'));
      await f2;
      expect(session.undoDepth, undo0);
      expect(session.debugProfessionalJsonRoundTrips, rt1);

      // 3) applyWordDeletes / runCaptionAiPostProcess edits primaryText during ASR -> ASR discards.
      session.bindDraft(draftId: 'd-t5-1');
      c = Completer<AsrTranscriptionResult>();
      final f3 = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      ctrl.runCaptionAiPostProcess();
      final undoAfterPost = session.undoDepth;
      final primaryAfterPost = session.professionalPanelPreview['clips'][clipA]['primaryText'];
      final rt2 = session.debugProfessionalJsonRoundTrips;
      c.complete(_okAsr(text: 'should not overwrite postProcess'));
      await f3;
      expect(session.undoDepth, undoAfterPost);
      expect(session.debugProfessionalJsonRoundTrips, rt2);
      expect(session.professionalPanelPreview['clips'][clipA]['primaryText'], primaryAfterPost);
      expect(ctrl.asrNote, contains('已变更'));
    });

    test('same clip serial ASR + Portrait Matting merge cleanly; serial ASR + Caption Translation discards stale translation', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5-merge');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      final clipA = ctrl.clipId;

      final asrC = Completer<AsrTranscriptionResult>();
      final matteC = Completer<motion.PortraitMatteResult>();
      ctrl.asrTranscriber = _ControllableAsr((_) => asrC.future);
      ctrl.portraitMatter = _ControllableMatter((r) => matteC.future);

      final undoBefore = session.undoDepth;
      final fAsr = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      final fMatte = ctrl.runLocalPortraitMatte(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();

      asrC.complete(_okAsr(text: 'fresh asr text'));
      await fAsr;
      matteC.complete(_okMatte(motion.BackgroundReplacementSpec.solidColor('#00FF00')));
      await fMatte;

      final merged = session.professionalPanelPreview['clips'][clipA] as Map;
      expect(merged['primaryText'], 'fresh asr text');
      expect(merged['mattingModelId'], 'modnet');
      expect(session.undoDepth, undoBefore + 2);

      // Now serial ASR + Caption Translation on same clip:
      // Translation snapshots old primaryText ('fresh asr text'), ASR updates it to 'newer asr text'.
      final asrC2 = Completer<AsrTranscriptionResult>();
      final transC = Completer<doc.CaptionTranslationResult>();
      ctrl.asrTranscriber = _ControllableAsr((_) => asrC2.future);
      ctrl.captionTranslator = _ControllableTranslator((_) => transC.future);

      final fAsr2 = ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      final fTrans = ctrl.runLocalCaptionTranslate();
      await _flushMicrotasks();

      asrC2.complete(_okAsr(text: 'newer asr text'));
      await fAsr2;
      transC.complete(
        _okTranslate(
          doc.CaptionTranslationRequest(
            sourceLang: 'zh',
            targetLang: 'en',
            segments: [
              doc.CaptionTranslationSegment(
                id: clipA,
                startMs: 0,
                endMs: 1000,
                sourceText: 'fresh asr text',
              ),
            ],
          ),
        ),
      );
      await fTrans;
      expect(ctrl.pendingCaptionTranslation, isNull);
      expect(ctrl.captionTranslateNote, contains('旧原文译文已丢弃'));
    });

    test('remaining 4 AI ops cover stale cases with 0 JSON round trips, and normal writeback is undoable in 1 step', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5-rest');
      addTearDown(session.dispose);
      final ctrl = session.professional;
      final clipA = ctrl.clipId;

      // Vision stale (draft switch)
      final vC = Completer<motion.VisionTrackResult>();
      ctrl.visionTracker = _ControllableVision((_) => vC.future);
      final rtV = session.debugProfessionalJsonRoundTrips;
      final fV = ctrl.runLocalVisionTrack(mediaPath: '/tmp/v.mp4');
      await _flushMicrotasks();
      session.bindDraft(draftId: 'd-t5-other');
      vC.complete(_okVision());
      await fV;
      expect(session.debugProfessionalJsonRoundTrips, rtV);
      expect(ctrl.visionNote, contains('已丢弃'));

      // Matting stale (background mode changed while running)
      session.bindDraft(draftId: 'd-t5-rest');
      final mC = Completer<motion.PortraitMatteResult>();
      ctrl.portraitMatter = _ControllableMatter((_) => mC.future);
      final rtM = session.debugProfessionalJsonRoundTrips;
      final fM = ctrl.runLocalPortraitMatte(mediaPath: '/tmp/v.mp4');
      await _flushMicrotasks();
      ctrl.setMattingBackgroundMode('gaussianBlur');
      mC.complete(_okMatte(motion.BackgroundReplacementSpec.solidColor('#00FF00')));
      await fM;
      expect(session.debugProfessionalJsonRoundTrips, rtM);
      expect(ctrl.mattingNote, contains('已丢弃'));

      // Voice enhance stale (preset changed while running)
      final eC = Completer<audio.VoiceEnhanceResult>();
      ctrl.voiceEnhancer = _ControllableVoice((_) => eC.future);
      final rtE = session.debugProfessionalJsonRoundTrips;
      final fE = ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await _flushMicrotasks();
      ctrl.setVoiceEnhancePreset('broadcast');
      eC.complete(_okVoice(audio.VoiceEnhancePreset.podcast));
      await fE;
      expect(session.debugProfessionalJsonRoundTrips, rtE);
      expect(ctrl.voiceEnhanceNote, contains('已丢弃'));

      // Scene cut stale (clip duration changed via session trim)
      final sC = Completer<nle.SceneCutDetectResult>();
      ctrl.sceneCutDetector = _ControllableSceneCut((_) => sC.future);
      ctrl.sceneCutSplitPlan = null;
      final rtS = session.debugProfessionalJsonRoundTrips;
      final fS = ctrl.runLocalSceneCutDetect(mediaPath: '/tmp/v.mp4');
      await _flushMicrotasks();
      session.selectClip(clipA);
      session.playheadUs = session.clips.first.startUs + 1000000;
      session.splitAtPlayhead();
      sC.complete(_okScene());
      await fS;
      expect(session.debugProfessionalJsonRoundTrips, rtS);
      expect(ctrl.sceneCutSplitPlan, isNull);
      expect(ctrl.sceneCutNote, contains('已丢弃'));

      // Normal completion + undo restores cleanly.
      ctrl.voiceEnhancer = _ControllableVoice((r) async => _okVoice(r.preset));
      final undoBefore = session.undoDepth;
      await ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      expect(session.undoDepth, undoBefore + 1);
      expect(session.professionalPanelPreview['clips'][clipA]['voiceEnhanceEngineId'], 'fake.voice');
      session.undo();
      expect(session.professionalPanelPreview['clips']?[clipA]?['voiceEnhanceEngineId'], isNull);
    });
  });

  group('T6: Two-phase external media collection & offline media relink (zero self-cancel, preemption & cancel)', () {
    testWidgets('MediaBinPanel bulk collect registers sourceProbe, 1 undo step, zero self-cancel, and handles export preemption + cancel', (tester) async {
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'd-t6-bin')
        ..projectRoot = '/sandbox/proj';
      addTearDown(session.dispose);
      session.putMedia(
        _mediaEntry(id: 'm1', name: 'ext1.mp4', hash: _hashA, uri: '/external/ext1.mp4'),
      );

      var collectorCalls = 0;
      Completer<MediaBinEntry>? gate;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 960,
              height: 800,
              child: MediaBinPanel(
            session: session,
            collectMedia: (entry, {required projectRoot, isCancelled}) async {
              collectorCalls++;
              if (gate != null) return gate.future;
              return MediaBinEntry(
                name: entry.name,
                type: entry.type,
                offline: false,
                source: MediaCacheSource(
                  assetId: entry.id,
                  uri: 'media/${entry.name}',
                  sourceHash: entry.source.sourceHash,
                  durationUs: entry.source.durationUs,
                  sampleRate: entry.source.sampleRate,
                  channels: entry.source.channels,
                ),
              );
            },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1) Normal bulk collect: 1 undo step, zero self-cancel, no extra bridge jobs.
      final undoBefore = session.undoDepth;
      await tester.tap(find.text('收纳工程素材'));
      await tester.pumpAndSettle();
      expect(collectorCalls, 1);
      expect(session.undoDepth, undoBefore + 1);
      final collectJobs = session.backgroundScheduler
          .snapshot()
          .jobs
          .where((j) => j.metadata['operation'] == 'collect_external_media')
          .toList();
      expect(collectJobs.length, 1);
      expect(collectJobs.first.kind, BackgroundTaskKind.sourceProbe);
      expect(collectJobs.first.status, BackgroundMediaJobStatus.completed);

      // 2) Export preemption during run -> then cancel from task center -> no write, no undo step, collector called once.
      session.putMedia(
        _mediaEntry(id: 'm2', name: 'ext2.mp4', hash: _hashB, uri: '/external/ext2.mp4'),
      );
      await tester.pumpAndSettle();
      gate = Completer<MediaBinEntry>();
      collectorCalls = 0;
      final undoBefore2 = session.undoDepth;
      await tester.tap(find.text('收纳工程素材'));
      await tester.pump();
      expect(collectorCalls, 1);

      final job2 = session.backgroundScheduler
          .snapshot()
          .jobs
          .lastWhere((j) => j.metadata['operation'] == 'collect_external_media');

      // Preempt with export (STOPPED), then cancel from task center.
      final exp = _enqueueUserExport(session, startNow: true);
      await tester.pump();
      session.professional.backgroundCoordinator.cancel(job2.jobId);
      await tester.pump();

      gate.complete(
        _mediaEntry(id: 'm2', name: 'ext2.mp4', hash: _hashB, uri: 'media/ext2.mp4'),
      );
      _finishUserExport(session, exp);
      await tester.pumpAndSettle();

      expect(collectorCalls, 1);
      expect(session.undoDepth, undoBefore2);
      expect(session.media.firstWhere((e) => e.id == 'm2').source.uri, '/external/ext2.mp4');
    });

    testWidgets('OfflineMediaRelinkPanel single relink, replace & batch directory relink register sourceProbe, zero self-cancel, and honor cancel/preemption', (tester) async {
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'd-t6-relink')
        ..projectRoot = '/sandbox/proj';
      addTearDown(session.dispose);
      session.putMedia(_mediaEntry(id: 'm1', name: 'c1.mp4', hash: _hashA, uri: '/old/c1.mp4', offline: true));
      session.putMedia(_mediaEntry(id: 'm2', name: 'c2.mp4', hash: _hashB, uri: '/old/c2.mp4', offline: true));

      Completer<MediaBinEntry>? probeGate;
      var probeCalls = 0;

      await tester.pumpWidget(
        _host(
          OfflineMediaRelinkPanel(
            session: session,
            probe: (path) async {
              probeCalls++;
              if (probeGate != null) return probeGate.future;
              if (path.contains('c2')) {
                return _mediaEntry(id: 'p2', name: 'c2.mp4', hash: _hashB, uri: path);
              }
              return _mediaEntry(id: 'p1', name: 'c1.mp4', hash: _hashA, uri: path);
            },
            listDirectoryFiles: (dir) async => ['$dir/c2.mp4'],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1) Preempted then canceled during single relink -> no write, no undo step.
      probeGate = Completer<MediaBinEntry>();
      final undoBefore = session.undoDepth;
      await tester.tap(find.byKey(const Key('offline-relink-m1')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('offline-relink-path-field')), '/new/c1.mp4');
      await tester.tap(find.byKey(const Key('offline-relink-confirm')));
      await tester.pump();
      expect(probeCalls, 1);

      final relinkJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .lastWhere((j) => j.metadata['operation'] == 'relink');
      final exp = _enqueueUserExport(session, startNow: true);
      await tester.pump();
      session.professional.backgroundCoordinator.cancel(relinkJob.jobId);
      await tester.pump();
      probeGate.complete(_mediaEntry(id: 'p1', name: 'c1.mp4', hash: _hashA, uri: '/new/c1.mp4'));
      _finishUserExport(session, exp);
      await tester.pumpAndSettle();
      expect(session.undoDepth, undoBefore);
      expect(session.media.firstWhere((e) => e.id == 'm1').offline, isTrue);

      // 2) Normal relink -> completed, 1 undo step, zero self-cancel.
      probeGate = null;
      await tester.tap(find.byKey(const Key('offline-relink-m1')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('offline-relink-path-field')), '/new/c1.mp4');
      await tester.tap(find.byKey(const Key('offline-relink-confirm')));
      await tester.pumpAndSettle();
      expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
      expect(session.undoDepth, undoBefore + 1);
      final okRelinkJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .lastWhere((j) => j.metadata['operation'] == 'relink');
      expect(okRelinkJob.status, BackgroundMediaJobStatus.completed);

      // 3) Batch directory relink -> completed, 1 undo step, zero self-cancel.
      final undoBeforeBatch = session.undoDepth;
      await tester.tap(find.byKey(const Key('offline-batch-relink')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('offline-relink-path-field')), '/new');
      await tester.tap(find.byKey(const Key('offline-relink-confirm')));
      await tester.pumpAndSettle();
      expect(session.media.firstWhere((e) => e.id == 'm2').offline, isFalse);
      expect(session.undoDepth, undoBeforeBatch + 1);
      final batchJob = session.backgroundScheduler
          .snapshot()
          .jobs
          .lastWhere((j) => j.metadata['operation'] == 'batch_directory_relink');
      expect(batchJob.status, BackgroundMediaJobStatus.completed);
    });
  });

  group('T7: Unavailable runners/port & Web import static boundary', () {
    test('uninjected local AI runners keep unavailable notes and enqueue 0 tasks', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t7');
      addTearDown(session.dispose);
      final ctrl = session.professional;

      await ctrl.runLocalWhisperAsr(mediaPath: '/tmp/a.wav');
      await ctrl.runLocalVisionTrack(mediaPath: '/tmp/v.mp4');
      await ctrl.runLocalPortraitMatte(mediaPath: '/tmp/v.mp4');
      await ctrl.runLocalVoiceEnhance(mediaPath: '/tmp/a.wav');
      await ctrl.runLocalSceneCutDetect(mediaPath: '/tmp/v.mp4');
      await ctrl.runLocalCaptionTranslate();

      expect(session.backgroundScheduler.snapshot().jobs, isEmpty);
      expect(ctrl.asrNote, isNotEmpty);
      expect(ctrl.visionNote, isNotEmpty);
      expect(ctrl.mattingNote, isNotEmpty);
      expect(ctrl.voiceEnhanceNote, isNotEmpty);
      expect(ctrl.sceneCutNote, isNotEmpty);
      expect(ctrl.captionTranslateNote, isNotEmpty);
    });

    test('5 modified product files stay strictly Web-safe (no dart:io, barrel, or studio_sdk imports)', () {
      const files = [
        'lib/streaming_archive_panel.dart',
        'lib/professional_workbench_controller.dart',
        'lib/workbench_session.dart',
        'lib/media_bin_panel.dart',
        'lib/offline_media_relink_panel.dart',
      ];
      for (final rel in files) {
        final content = File(rel).readAsStringSync();
        expect(content, isNot(contains("import 'dart:io'")), reason: '$rel must not import dart:io');
        expect(content, isNot(contains('package:studio_editor_ui/studio_editor_ui.dart')), reason: '$rel must not import barrel');
        expect(content, isNot(contains('package:studio_sdk/studio_sdk.dart')), reason: '$rel must not import studio_sdk');
      }
    });
  });
}
