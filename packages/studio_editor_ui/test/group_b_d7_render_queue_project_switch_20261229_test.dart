import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

String _queueJson({
  required String draftId,
  required List<Map<String, dynamic>> jobs,
}) => jsonEncode({
  'schema': 1,
  'draftId': draftId,
  'jobs': jobs,
});

Map<String, dynamic> _jobEntry({
  required String id,
  required String timelineId,
  required String outputName,
  String presetId = 'h264',
  String status = 'queued',
  String? outputPath,
}) => {
  'id': id,
  'timelineId': timelineId,
  'outputName': outputName,
  'presetId': presetId,
  'priority': 'normal',
  'status': status,
  'progress': status == 'completed' ? 1.0 : 0.0,
  'attemptCount': status == 'completed' ? 1 : 0,
  'maxAttempts': 3,
  'pinnedParameters': const <String, String>{},
  if (outputPath != null)
    'result': {
      'outputPath': outputPath,
      'cacheHit': false,
      'durationUs': 1000000,
      'encoderNote': 'test',
    },
};

CreationDraft _draft(String id, {String? title}) => CreationDraft(
  id: id,
  title: title ?? '工程 $id',
  kind: CreationDraftKind.video,
  updatedAt: DateTime.utc(2026, 12, 29),
);

Future<StudioDesktopShellAppState> _pumpDesktopShell(
  WidgetTester tester, {
  required CreationDraftsController drafts,
  required DesktopWorkbenchSession session,
  required RenderQueueStoragePort renderQueueStorage,
  String Function(String draftId)? projectRootForDraft,
  bool pairingIsWeb = false,
  WorkbenchArchivePort? archivePort,
  String? defaultUnpackDirectory,
  StudioDesktopRoute initialRoute = StudioDesktopRoute.hub,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final key = GlobalKey<StudioDesktopShellAppState>();
  await tester.pumpWidget(
    StudioDesktopShellApp(
      key: key,
      kindOverride: pairingIsWeb
          ? StudioPlatformUxKind.webDesktop
          : StudioPlatformUxKind.linuxDesktop,
      pairingIsWeb: pairingIsWeb,
      drafts: drafts,
      session: session,
      initialWidth: 1600,
      initialRoute: initialRoute,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const exchange.UnavailableRenderExecutor(),
      renderQueueStorage: renderQueueStorage,
      projectRootForDraft: projectRootForDraft,
      archivePort: archivePort,
      defaultUnpackDirectory: defaultUnpackDirectory,
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
  return key.currentState!;
}

/// Spy wrapper over any [RenderQueueStoragePort] to record calls and optionally
/// delay reads or migrations with Completers.
final class _SpyRenderQueueStoragePort implements RenderQueueStoragePort {
  _SpyRenderQueueStoragePort(this.inner);

  final RenderQueueStoragePort inner;
  final List<({String draftId, String? projectRoot, bool savedProjectOnly})>
  readCalls = [];
  final List<({String draftId, String projectRoot})> migrateCalls = [];
  final Map<String, Completer<void>> readGatesByDraftId = {};
  final Map<String, Completer<void>> migrateGatesByRoot = {};

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) =>
      inner.storageModeFor(projectRoot: projectRoot);

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    readCalls.add((
      draftId: draftId,
      projectRoot: projectRoot,
      savedProjectOnly: savedProjectOnly,
    ));
    final gate = readGatesByDraftId[draftId];
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    return inner.readQueueJson(
      draftId: draftId,
      projectRoot: projectRoot,
      savedProjectOnly: savedProjectOnly,
    );
  }

  @override
  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  }) => inner.writeQueueJson(
    draftId: draftId,
    projectRoot: projectRoot,
    jsonText: jsonText,
  );

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) async {
    migrateCalls.add((draftId: draftId, projectRoot: projectRoot));
    final gate = migrateGatesByRoot[projectRoot];
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    return inner.migrateUnsavedToProject(
      draftId: draftId,
      projectRoot: projectRoot,
    );
  }
}

/// File-backed port mirroring apps/studio_demo/lib/main.dart's
/// _FileRenderQueueStoragePort for T9 desktop file verification.
final class _TestFileRenderQueueStoragePort implements RenderQueueStoragePort {
  _TestFileRenderQueueStoragePort({required this.unsavedQueuesDir});

  final String unsavedQueuesDir;

  String _safeDraftId(String draftId) =>
      draftId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  File savedFile(String projectRoot) => File('$projectRoot/render_queue.json');

  File unsavedFile(String draftId) =>
      File('$unsavedQueuesDir/${_safeDraftId(draftId)}.json');

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) =>
      (projectRoot != null && projectRoot.isNotEmpty)
      ? RenderQueueStorageMode.savedProjectFile
      : RenderQueueStorageMode.unsavedLocalTemp;

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    if (projectRoot != null && projectRoot.isNotEmpty) {
      final saved = savedFile(projectRoot);
      if (saved.existsSync()) {
        return saved.readAsStringSync();
      }
      if (savedProjectOnly) return null;
    }
    if (savedProjectOnly) return null;
    final temp = unsavedFile(draftId);
    if (temp.existsSync()) {
      return temp.readAsStringSync();
    }
    return null;
  }

  @override
  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  }) async {
    final target = (projectRoot != null && projectRoot.isNotEmpty)
        ? savedFile(projectRoot)
        : unsavedFile(draftId);
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(jsonText);
  }

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) async {
    if (projectRoot.isEmpty) return false;
    final temp = unsavedFile(draftId);
    if (!temp.existsSync()) return false;
    final content = temp.readAsStringSync();
    final saved = savedFile(projectRoot);
    saved.parent.createSync(recursive: true);
    saved.writeAsStringSync(content);
    temp.deleteSync();
    return true;
  }
}

final class _CompleterCancelExecutor implements exchange.RenderJobExecutor {
  _CompleterCancelExecutor({this.supportsEncode = false});

  final bool supportsEncode;
  final Map<String, Completer<void>> cancelGates = {};
  final List<String> cancelledIds = [];

  @override
  String get capabilityNote => 'test executor';

  @override
  bool get supportsLocalEncode => supportsEncode;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    throw StateError('product export must not call renderExecutor.execute');
  }

  @override
  Future<void> cancel(String jobId) async {
    cancelledIds.add(jobId);
    final gate = cancelGates[jobId];
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
  }
}

final class _ControllableProgramAudioEvaluator
    implements ProductShellProgramAudioEvaluator {
  _ControllableProgramAudioEvaluator({
    required this.pcmPathBuilder,
    required this.sampleCount,
  });

  final String Function(int callIndex, String directory) pcmPathBuilder;
  final int sampleCount;
  final List<String> receivedDirectories = [];
  final Map<int, Completer<void>> gatesByCallIndex = {};
  int _callCount = 0;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    final idx = _callCount++;
    receivedDirectories.add(directory);
    final gate = gatesByCallIndex[idx];
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }
    Directory(directory).createSync(recursive: true);
    final pcmPath = pcmPathBuilder(idx, directory);
    return ProductShellProgramAudioEvaluation(
      path: pcmPath,
      sampleCount: sampleCount,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.5,
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {}

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

void _writeTonePcm({
  required String path,
  required int sampleCount,
  required double frequencyHz,
}) {
  final pcm = Float32List(sampleCount * 2);
  for (var i = 0; i < sampleCount; i++) {
    final t = i / 48000.0;
    final s = 0.5 * math.sin(2 * math.pi * frequencyHz * t);
    pcm[i * 2] = s;
    pcm[i * 2 + 1] = s;
  }
  File(path).writeAsBytesSync(
    pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes),
  );
}

final class _ProgrammableArchivePort implements WorkbenchArchivePort {
  _ProgrammableArchivePort(this.onUnpack);

  WorkbenchArchiveUiOutcome Function(String destinationDirectory) onUnpack;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) async => WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationPath);

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async => onUnpack(destinationDirectory);
}

Widget _wrapPanel(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(1280, 900)),
  child: MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 1280, child: child),
      ),
    ),
  ),
);

void main() {
  group('Group B D7 R3: Clear render queue on project switch', () {
    testWidgets(
      'T2: switching from saved project A to empty saved project B clears memory and never writes A jobs into B',
      (tester) async {
        final storage = InMemoryRenderQueueStoragePort();
        const rootA = '/projects/draft-a';
        const rootB = '/projects/draft-b';

        storage.savedByProjectPath[storage.savedPathFor(rootA)] = _queueJson(
          draftId: 'draft-a',
          jobs: [
            _jobEntry(
              id: 'rq-1',
              timelineId: 'draft-a',
              outputName: 'a-done.mp4',
              status: 'completed',
              outputPath: '/renders/g0-rq-1-a-done.mp4',
            ),
            _jobEntry(
              id: 'rq-2',
              timelineId: 'draft-a',
              outputName: 'a-pending.mp4',
              status: 'queued',
            ),
          ],
        );

        final draftA = _draft('draft-a');
        final draftB = _draft('draft-b');
        final drafts = CreationDraftsController(seed: [draftA, draftB]);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final shell = await _pumpDesktopShell(
          tester,
          drafts: drafts,
          session: session,
          renderQueueStorage: storage,
          projectRootForDraft: (id) => '/projects/$id',
        );

        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();

        expect(
          session.professional.visibleQueueJobs.map((j) => j.id).toList(),
          ['rq-1', 'rq-2'],
        );
        expect(session.professional.jobResults['rq-1']?.outputPath,
            '/renders/g0-rq-1-a-done.mp4');

        final savedABeforeSwitch =
            storage.savedByProjectPath[storage.savedPathFor(rootA)];

        await shell.openWorkbench(draftB);
        await tester.pumpAndSettle();

        expect(session.boundDraftId, 'draft-b');
        expect(session.projectRoot, rootB);
        expect(session.professional.visibleQueueJobs, isEmpty);
        expect(session.professional.jobResults, isEmpty);
        expect(
          storage.savedByProjectPath[storage.savedPathFor(rootB)],
          isNull,
        );
        expect(
          storage.savedByProjectPath[storage.savedPathFor(rootA)],
          savedABeforeSwitch,
        );
      },
    );

    testWidgets(
      'T3: switching A -> B -> A isolates same-id rq-1, restores unfinished as interrupted, keeps completed outputPath',
      (tester) async {
        final storage = InMemoryRenderQueueStoragePort();
        const rootA = '/projects/draft-a';
        const rootB = '/projects/draft-b';

        storage.savedByProjectPath[storage.savedPathFor(rootA)] = _queueJson(
          draftId: 'draft-a',
          jobs: [
            _jobEntry(
              id: 'rq-1',
              timelineId: 'draft-a',
              outputName: 'a-finished.mp4',
              status: 'completed',
              outputPath: '/renders/a-finished.mp4',
            ),
            _jobEntry(
              id: 'rq-2',
              timelineId: 'draft-a',
              outputName: 'a-unfinished.mp4',
              status: 'running',
            ),
          ],
        );
        storage.savedByProjectPath[storage.savedPathFor(rootB)] = _queueJson(
          draftId: 'draft-b',
          jobs: [
            _jobEntry(
              id: 'rq-1',
              timelineId: 'draft-b',
              outputName: 'b-unfinished.mp4',
              status: 'queued',
            ),
          ],
        );

        final draftA = _draft('draft-a');
        final draftB = _draft('draft-b');
        final drafts = CreationDraftsController(seed: [draftA, draftB]);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final shell = await _pumpDesktopShell(
          tester,
          drafts: drafts,
          session: session,
          renderQueueStorage: storage,
          projectRootForDraft: (id) => '/projects/$id',
        );

        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();
        expect(
          session.professional.visibleQueueJobs.map((j) => j.outputName),
          ['a-finished.mp4', 'a-unfinished.mp4'],
        );

        await shell.openWorkbench(draftB);
        await tester.pumpAndSettle();
        expect(session.professional.visibleQueueJobs.length, 1);
        expect(
          session.professional.visibleQueueJobs.single.outputName,
          'b-unfinished.mp4',
        );
        expect(session.professional.isJobInterrupted('rq-1'), isTrue);
        final savedB = storage.savedByProjectPath[storage.savedPathFor(rootB)]!;
        expect(savedB, contains('b-unfinished.mp4'));
        expect(savedB, isNot(contains('a-finished.mp4')));
        expect(savedB, isNot(contains('a-unfinished.mp4')));

        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();
        final jobsA = session.professional.visibleQueueJobs;
        expect(jobsA.map((j) => j.id).toList(), ['rq-1', 'rq-2']);
        expect(jobsA[0].status, exchange.RenderJobStatus.completed);
        expect(
          session.professional.jobResults['rq-1']?.outputPath,
          '/renders/a-finished.mp4',
        );
        expect(session.professional.isJobInterrupted('rq-2'), isTrue);
        expect(jobsA[1].status, exchange.RenderJobStatus.failed);
      },
    );

    testWidgets(
      'T4: rapid A -> B -> C switch discards stale slow B restoreRenderQueue response',
      (tester) async {
        final mem = InMemoryRenderQueueStoragePort();
        final spy = _SpyRenderQueueStoragePort(mem);
        final gateB = Completer<void>();
        spy.readGatesByDraftId['draft-b'] = gateB;

        mem.savedByProjectPath[mem.savedPathFor('/projects/draft-a')] =
            _queueJson(
              draftId: 'draft-a',
              jobs: [
                _jobEntry(
                  id: 'rq-1',
                  timelineId: 'draft-a',
                  outputName: 'a.mp4',
                  status: 'completed',
                  outputPath: '/renders/a.mp4',
                ),
              ],
            );
        mem.savedByProjectPath[mem.savedPathFor('/projects/draft-b')] =
            _queueJson(
              draftId: 'draft-b',
              jobs: [
                _jobEntry(
                  id: 'rq-9',
                  timelineId: 'draft-b',
                  outputName: 'b-stale.mp4',
                  status: 'completed',
                  outputPath: '/renders/b.mp4',
                ),
              ],
            );
        mem.savedByProjectPath[mem.savedPathFor('/projects/draft-c')] =
            _queueJson(
              draftId: 'draft-c',
              jobs: [
                _jobEntry(
                  id: 'rq-1',
                  timelineId: 'draft-c',
                  outputName: 'c-fresh.mp4',
                  status: 'completed',
                  outputPath: '/renders/c.mp4',
                ),
              ],
            );

        final draftA = _draft('draft-a');
        final draftB = _draft('draft-b');
        final draftC = _draft('draft-c');
        final drafts = CreationDraftsController(
          seed: [draftA, draftB, draftC],
        );
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final shell = await _pumpDesktopShell(
          tester,
          drafts: drafts,
          session: session,
          renderQueueStorage: spy,
          projectRootForDraft: (id) => '/projects/$id',
        );

        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();

        // Switch to B (its readQueueJson is gated on gateB), then immediately to C
        await shell.openWorkbench(draftB);
        await tester.pump();
        await shell.openWorkbench(draftC);
        await tester.pumpAndSettle();

        expect(
          session.professional.visibleQueueJobs.map((j) => j.outputName),
          ['c-fresh.mp4'],
        );

        // Now release slow B read
        gateB.complete();
        await tester.pumpAndSettle();

        expect(
          session.professional.visibleQueueJobs.map((j) => j.outputName),
          ['c-fresh.mp4'],
        );
        final savedC =
            mem.savedByProjectPath[mem.savedPathFor('/projects/draft-c')]!;
        expect(savedC, contains('c-fresh.mp4'));
        expect(savedC, isNot(contains('b-stale.mp4')));
      },
    );

    test(
      'T5: switching project while export is running clears userExportActive, prevents state corruption, and isolates output files and audio scratch dirs by generation',
      () async {
        final tmp = Directory.systemTemp.createTempSync('d7_r3_t5_');
        addTearDown(() => tmp.deleteSync(recursive: true));
        final outDir = Directory('${tmp.path}/renders')..createSync();
        final scratchDir = Directory('${tmp.path}/audio-scratch')..createSync();

        final storage = InMemoryRenderQueueStoragePort();
        final executor = _CompleterCancelExecutor(supportsEncode: true);

        final evaluator = _ControllableProgramAudioEvaluator(
          sampleCount: 4800, // 0.1s at 48kHz
          pcmPathBuilder: (idx, dir) {
            final p = '$dir/mix-$idx.f32';
            _writeTonePcm(
              path: p,
              sampleCount: 4800,
              frequencyHz: idx == 0 ? 440.0 : 880.0,
            );
            return p;
          },
        );

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.bindDraft(draftId: 'draft-a');
        session.projectRoot = '${tmp.path}/proj-a';

        final ctrl = session.professional
          ..renderQueueStorage = storage
          ..renderExecutor = executor
          ..renderOutputDirectory = outDir.path
          ..programAudioEvaluator = evaluator
          ..programAudioScratchDirectory = scratchDir.path
          ;

        // Part 1: Suspend A inside prepareProgramAudio, switch to B, verify
        // userExportActive resets and B is not corrupted when A resumes.
        final gateA = Completer<void>();
        evaluator.gatesByCallIndex[0] = gateA;

        final genA = ctrl.renderQueueGeneration;
        ctrl.enqueue(exchange.ExportPreset.audioOnly);
        expect(session.backgroundScheduler.isUserExportActive, isTrue);

        final runA = ctrl.runQueuedJob(null);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          ctrl.queue.job('rq-1')?.status,
          exchange.RenderJobStatus.running,
        );

        // Switch to project B while A is suspended
        session.bindDraft(draftId: 'draft-b');
        session.projectRoot = '${tmp.path}/proj-b';
        final genB = ctrl.renderQueueGeneration;
        expect(genB, greaterThan(genA));
        expect(session.backgroundScheduler.isUserExportActive, isFalse);
        expect(ctrl.visibleQueueJobs, isEmpty);

        // Enqueue same-id rq-1 in B and run it to completion
        final jobBId = ctrl.enqueue(exchange.ExportPreset.audioOnly);
        expect(jobBId, 'rq-1');
        await ctrl.runQueuedJob(null);

        expect(
          ctrl.queue.job('rq-1')?.status,
          exchange.RenderJobStatus.completed,
        );
        final pathB = ctrl.jobResults['rq-1']!.outputPath;
        final jobBName = ctrl.queue.job('rq-1')!.outputName;
        expect(pathB, '${outDir.path}/g$genB-rq-1-$jobBName');
        expect(File(pathB).existsSync(), isTrue);
        final bytesB = File(pathB).readAsBytesSync();
        expect(bytesB, isNotEmpty);

        // Release A's suspended prepareProgramAudio callback
        gateA.complete();
        await runA;

        // B's job and file must remain intact
        expect(
          ctrl.queue.job('rq-1')?.status,
          exchange.RenderJobStatus.completed,
        );
        expect(ctrl.jobResults['rq-1']!.outputPath, pathB);
        expect(File(pathB).readAsBytesSync(), bytesB);
        expect(
          evaluator.receivedDirectories,
          ['${scratchDir.path}/g$genA', '${scratchDir.path}/g$genB'],
        );

        // Part 2: Start an export in C so ffmpeg itself is encoding (cannot be
        // stopped by renderExecutor.cancel), switch to D while ffmpeg runs,
        // finish D's same-name rq-1, wait for C's late encode to finish writing,
        // and verify D's output file was NOT overwritten by C.
        session.bindDraft(draftId: 'draft-c');
        session.projectRoot = '${tmp.path}/proj-c';
        final genC = ctrl.renderQueueGeneration;
        ctrl.enqueue(exchange.ExportPreset.audioOnly);
        final runC = ctrl.runQueuedJob(null);
        // Yield once so prepareProgramAudio completes and ffmpeg starts
        await Future<void>.delayed(const Duration(milliseconds: 5));

        session.bindDraft(draftId: 'draft-d');
        session.projectRoot = '${tmp.path}/proj-d';
        final genD = ctrl.renderQueueGeneration;
        expect(genD, greaterThan(genC));

        ctrl.enqueue(exchange.ExportPreset.audioOnly);
        await ctrl.runQueuedJob(null);
        final pathD = ctrl.jobResults['rq-1']!.outputPath;
        final jobDName = ctrl.queue.job('rq-1')!.outputName;
        expect(pathD, '${outDir.path}/g$genD-rq-1-$jobDName');
        final bytesD = File(pathD).readAsBytesSync();

        await runC;

        // D's file bytes must be completely untouched; C wrote to its own g$genC path
        expect(File(pathD).readAsBytesSync(), bytesD);
        expect(
          ctrl.jobResults['rq-1']!.outputPath,
          '${outDir.path}/g$genD-rq-1-$jobDName',
        );
        expect(
          ctrl.queue.job('rq-1')?.status,
          exchange.RenderJobStatus.completed,
        );
        final expectedPathC = '${outDir.path}/g$genC-rq-1-$jobDName';
        expect(expectedPathC, isNot(pathD));
      },
    );

    testWidgets(
      'T6: Web mode isolates studio.renderQueue.<draftId> and reopening same draft via Hub keeps memory queue intact',
      (tester) async {
        final webStorage = InMemoryRenderQueueStoragePort(isWeb: true);
        final draftA = _draft('draft-web-a');
        final draftB = _draft('draft-web-b');
        final drafts = CreationDraftsController(seed: [draftA, draftB]);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final shell = await _pumpDesktopShell(
          tester,
          drafts: drafts,
          session: session,
          renderQueueStorage: webStorage,
          pairingIsWeb: true,
        );

        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();

        session.professional.enqueue(exchange.ExportPreset.h264);
        await tester.pumpAndSettle();
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-a'],
          contains('"draftId":"draft-web-a"'),
        );
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-a'],
          contains('"id":"rq-1"'),
        );

        // Return to Hub and reopen the SAME draft-web-a: must NOT clear or interrupt
        shell.openHub();
        await tester.pumpAndSettle();
        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();

        expect(session.professional.visibleQueueJobs.length, 1);
        expect(
          session.professional.visibleQueueJobs.single.status,
          exchange.RenderJobStatus.queued,
        );
        expect(session.professional.isJobInterrupted('rq-1'), isFalse);

        // Switch to draft-web-b: memory clears and writes only to draft-web-b key
        await shell.openWorkbench(draftB);
        await tester.pumpAndSettle();
        expect(session.professional.visibleQueueJobs, isEmpty);

        session.professional.enqueue(exchange.ExportPreset.h264);
        await tester.pumpAndSettle();

        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-b'],
          contains('"draftId":"draft-web-b"'),
        );
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-b'],
          contains('"id":"rq-1"'),
        );
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-b'],
          isNot(contains('draft-web-a')),
        );
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-a'],
          contains('"draftId":"draft-web-a"'),
        );
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-a'],
          contains('"id":"rq-1"'),
        );
        expect(
          webStorage.webLocalStorage['studio.renderQueue.draft-web-a'],
          isNot(contains('draft-web-b')),
        );
      },
    );

    test(
      'T7: resetRenderQueueForProjectSwitch and restoreRenderQueue do not pollute Undo/Redo or project snapshot, and same-project Undo/Redo preserves queue',
      () async {
        final storage = InMemoryRenderQueueStoragePort();
        final session = DesktopWorkbenchSession()
          ..boundDraftId = 'draft-undo'
          ..projectRoot = '/projects/draft-undo';
        addTearDown(session.dispose);
        session.professional.renderQueueStorage = storage;

        final jsonBefore = jsonEncode(session.toCommittedProjectJson());
        session.professional.enqueue(exchange.ExportPreset.h264);
        expect(session.canUndo, isFalse);
        expect(jsonEncode(session.toCommittedProjectJson()), jsonBefore);

        // Perform a real timeline edit, then Undo/Redo: queue must remain intact
        session.applyPrefab(
          assetId: 'prefab-test',
          label: 'Test Prefab',
          type: 'playCover',
        );
        expect(session.canUndo, isTrue);
        session.undo();
        expect(session.professional.visibleQueueJobs.length, 1);
        session.redo();
        expect(session.professional.visibleQueueJobs.length, 1);

        // Reset + restore must not push undo or change committed project JSON
        final jsonAfterEdit = jsonEncode(session.toCommittedProjectJson());
        session.professional.resetRenderQueueForProjectSwitch();
        await session.professional.restoreRenderQueue(
          draftId: 'draft-undo',
          projectRoot: '/projects/draft-undo',
        );
        expect(jsonEncode(session.toCommittedProjectJson()), jsonAfterEdit);
        expect(session.professional.visibleQueueJobs.length, 1);
      },
    );

    test(
      'T8: switching project while migrateUnsavedToProject is awaiting does not write B jobs into rootA',
      () async {
        final mem = InMemoryRenderQueueStoragePort();
        final spy = _SpyRenderQueueStoragePort(mem);
        const rootA = '/projects/draft-a';
        const rootB = '/projects/draft-b';

        mem.unsavedByDraftId['draft-a'] = _queueJson(
          draftId: 'draft-a',
          jobs: [
            _jobEntry(
              id: 'rq-1',
              timelineId: 'draft-a',
              outputName: 'a-unsaved.mp4',
              status: 'queued',
            ),
          ],
        );
        mem.savedByProjectPath[mem.savedPathFor(rootB)] = _queueJson(
          draftId: 'draft-b',
          jobs: [
            _jobEntry(
              id: 'rq-1',
              timelineId: 'draft-b',
              outputName: 'b-saved.mp4',
              status: 'completed',
              outputPath: '/renders/b-saved.mp4',
            ),
          ],
        );

        final gateMigrateA = Completer<void>();
        spy.migrateGatesByRoot[rootA] = gateMigrateA;

        final session = DesktopWorkbenchSession()
          ..boundDraftId = 'draft-a'
          ..projectRoot = rootA;
        addTearDown(session.dispose);
        session.professional.renderQueueStorage = spy;

        // Start migration for A (suspends on gateMigrateA)
        final migrateFutureA =
            session.professional.migrateRenderQueueToSavedProject(rootA);
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // Switch to B and restore B's queue while A's migration is awaiting
        session.bindDraft(draftId: 'draft-b');
        session.projectRoot = rootB;
        final restoredB = await session.professional.restoreRenderQueue(
          draftId: 'draft-b',
          projectRoot: rootB,
        );
        expect(restoredB, 1);
        expect(
          session.professional.visibleQueueJobs.single.outputName,
          'b-saved.mp4',
        );

        // Release A's migration
        gateMigrateA.complete();
        final migratedResult = await migrateFutureA;
        expect(migratedResult, isFalse);

        // rootA must NOT contain B's job; B's memory & storage still only have B
        final savedA = mem.savedByProjectPath[mem.savedPathFor(rootA)]!;
        expect(savedA, contains('a-unsaved.mp4'));
        expect(savedA, isNot(contains('b-saved.mp4')));

        expect(
          session.professional.visibleQueueJobs.map((j) => j.outputName),
          ['b-saved.mp4'],
        );
        final savedB = mem.savedByProjectPath[mem.savedPathFor(rootB)]!;
        expect(savedB, contains('b-saved.mp4'));
        expect(savedB, isNot(contains('a-unsaved.mp4')));
      },
    );

    testWidgets(
      'T9: unpacked archive root switch uses savedProjectOnly, blocks unsaved migration, and restores prior block flag on failed unpack (InMemory + File ports)',
      (tester) async {
        final tmp = Directory.systemTemp.createTempSync('d7_r3_t9_');
        addTearDown(() => tmp.deleteSync(recursive: true));

        final validProjectJson = DesktopWorkbenchSession()
            .toCommittedProjectJson();
        final invalidProjectJson = <String, dynamic>{
          'schemaVersion': 'corrupt-invalid',
          'clips': 'not-a-list',
        };

        // --- Sub-case A: InMemoryRenderQueueStoragePort (non-Web) ---
        {
          tester.view.physicalSize = const Size(1280, 1400);
          tester.view.devicePixelRatio = 1;
          await tester.binding.setSurfaceSize(const Size(1280, 1400));
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final mem = InMemoryRenderQueueStoragePort(isWeb: false);
          final spy = _SpyRenderQueueStoragePort(mem);
          const unpackWithQueue = '/archives/unpacked-with-queue';
          const unpackEmpty = '/archives/unpacked-empty';
          const unpackFail = '/archives/unpacked-fail';

          // Pre-existing unsaved temp queue for draft-a
          mem.unsavedByDraftId['draft-a'] = _queueJson(
            draftId: 'draft-a',
            jobs: [
              _jobEntry(
                id: 'rq-1',
                timelineId: 'draft-a',
                outputName: 'pre-unpack-temp.mp4',
                status: 'queued',
              ),
            ],
          );
          // Unpack dir 1 already has its own render_queue.json
          mem.savedByProjectPath[mem.savedPathFor(unpackWithQueue)] = _queueJson(
            draftId: 'other-device',
            jobs: [
              _jobEntry(
                id: 'rq-7',
                timelineId: 'other-device',
                outputName: 'unpacked-own.mp4',
                status: 'completed',
                outputPath: '/renders/unpacked-own.mp4',
              ),
            ],
          );

          final session = DesktopWorkbenchSession()
            ..boundDraftId = 'draft-a'
            ..projectRoot = '/projects/draft-a';
          addTearDown(session.dispose);
          session.professional.renderQueueStorage = spy;
          session.professional.enqueue(exchange.ExportPreset.h264);

          var currentOutcome = WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackFail,
            projectJson: invalidProjectJson,
          );
          final archivePort = _ProgrammableArchivePort((_) => currentOutcome);

          await tester.pumpWidget(
            _wrapPanel(
              CrossDeviceProjectHandoffPanel(
                session: session,
                archivePort: archivePort,
                initialStep: CrossDeviceHandoffStep.archive,
                defaultArchivePath: '/tmp/a.studioarchive',
                defaultUnpackDirectory: unpackFail,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Expand StreamingArchivePanel if collapsed
          if (find.byKey(StreamingArchivePanel.unpackButtonKey).evaluate().isEmpty) {
            await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
            await tester.pumpAndSettle();
          }

          // 1) Failed unpack when block flag was false -> restores false, keeps queue
          expect(session.professional.isUnsavedQueueMigrationBlocked, isFalse);
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();
          expect(session.projectRoot, '/projects/draft-a');
          expect(session.professional.isUnsavedQueueMigrationBlocked, isFalse);
          expect(
            session.professional.visibleQueueJobs.single.id,
            'rq-1',
          );

          // 2) Successful unpack into dir WITH render_queue.json
          currentOutcome = WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackWithQueue,
            projectJson: validProjectJson,
          );
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();

          expect(session.projectRoot, unpackWithQueue);
          expect(session.professional.isUnsavedQueueMigrationBlocked, isTrue);
          expect(
            spy.readCalls.any(
              (c) =>
                  c.projectRoot == unpackWithQueue &&
                  c.savedProjectOnly == true,
            ),
            isTrue,
          );
          expect(
            session.professional.visibleQueueJobs.map((j) => j.outputName),
            ['unpacked-own.mp4'],
          );

          // Subsequent save migration must NOT overwrite unpacked dir with unsaved temp queue
          final migrated1 = await session.professional
              .migrateRenderQueueToSavedProject(unpackWithQueue);
          expect(migrated1, isFalse);
          expect(
            mem.savedByProjectPath[mem.savedPathFor(unpackWithQueue)],
            contains('unpacked-own.mp4'),
          );
          expect(
            mem.savedByProjectPath[mem.savedPathFor(unpackWithQueue)],
            isNot(contains('pre-unpack-temp.mp4')),
          );
          expect(mem.unsavedByDraftId['draft-a'], isNotNull);

          // 3) Second unpack FAILS after first succeeded -> block flag MUST stay true!
          currentOutcome = WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackFail,
            projectJson: invalidProjectJson,
          );
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();

          expect(session.projectRoot, unpackWithQueue);
          expect(session.professional.isUnsavedQueueMigrationBlocked, isTrue);
          final migratedAfterFail = await session.professional
              .migrateRenderQueueToSavedProject(unpackWithQueue);
          expect(migratedAfterFail, isFalse);
          expect(
            mem.savedByProjectPath[mem.savedPathFor(unpackWithQueue)],
            isNot(contains('pre-unpack-temp.mp4')),
          );

          // 4) Successful unpack into dir WITHOUT render_queue.json -> no fallback to unsaved temp
          currentOutcome = WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackEmpty,
            projectJson: validProjectJson,
          );
          await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          );
          await tester.pumpAndSettle();

          expect(session.projectRoot, unpackEmpty);
          expect(session.professional.visibleQueueJobs, isEmpty);
          final migratedEmpty = await session.professional
              .migrateRenderQueueToSavedProject(unpackEmpty);
          expect(migratedEmpty, isFalse);
          expect(
            mem.savedByProjectPath[mem.savedPathFor(unpackEmpty)],
            isNull,
          );
        }

        // --- Sub-case B: Desktop file-backed port + real Shell flushSave ---
        {
          final unsavedDir = '${tmp.path}/unsaved-queues';
          final filePort = _TestFileRenderQueueStoragePort(
            unsavedQueuesDir: unsavedDir,
          );
          final spy = _SpyRenderQueueStoragePort(filePort);

          final rootA = '${tmp.path}/proj-file-a';
          final unpackEmptyDir = '${tmp.path}/unpacked-file-empty';
          Directory(rootA).createSync(recursive: true);
          Directory(unpackEmptyDir).createSync(recursive: true);

          await filePort.writeQueueJson(
            draftId: 'draft-file-a',
            projectRoot: null,
            jsonText: _queueJson(
              draftId: 'draft-file-a',
              jobs: [
                _jobEntry(
                  id: 'rq-1',
                  timelineId: 'draft-file-a',
                  outputName: 'file-temp-only.mp4',
                  status: 'queued',
                ),
              ],
            ),
          );

          final draftA = _draft('draft-file-a');
          final drafts = CreationDraftsController(seed: [draftA]);
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          final shell = await _pumpDesktopShell(
            tester,
            drafts: drafts,
            session: session,
            renderQueueStorage: spy,
            projectRootForDraft: (id) => '${tmp.path}/proj-$id',
          );
          await shell.openWorkbench(draftA);
          await tester.pumpAndSettle();

          // Re-seed unsaved temp file to simulate pre-unpack unsaved queue
          await filePort.writeQueueJson(
            draftId: 'draft-file-a',
            projectRoot: null,
            jsonText: _queueJson(
              draftId: 'draft-file-a',
              jobs: [
                _jobEntry(
                  id: 'rq-1',
                  timelineId: 'draft-file-a',
                  outputName: 'file-temp-only.mp4',
                  status: 'queued',
                ),
              ],
            ),
          );

          // Simulate unpack changing projectRoot with savedProjectOnly & migration block
          session.professional.setUnsavedQueueMigrationBlocked(true);
          session.projectRoot = unpackEmptyDir;
          session.professional.resetRenderQueueForProjectSwitch();
          final restored = await session.professional.restoreRenderQueue(
            draftId: session.boundDraftId,
            projectRoot: unpackEmptyDir,
            savedProjectOnly: true,
          );
          expect(restored, 0);
          expect(session.professional.visibleQueueJobs, isEmpty);

          // Trigger real shell flushSave (_buildCommittedSaveSnapshot -> migrateRenderQueueToSavedProject)
          session.applyPrefab(
            assetId: 'prefab-save',
            label: 'Trigger Save',
            type: 'playCover',
          );
          await shell.flushSave();
          await tester.pumpAndSettle();

          expect(filePort.savedFile(unpackEmptyDir).existsSync(), isFalse);
          expect(filePort.unsavedFile('draft-file-a').existsSync(), isTrue);
        }
      },
    );

    test(
      'T10: cancelRender and clearRenderJob awaiting renderExecutor.cancel do not cancel/hide B same-id rq-1 after project switch',
      () async {
        final storage = InMemoryRenderQueueStoragePort();
        final executor = _CompleterCancelExecutor();

        final session = DesktopWorkbenchSession()
          ..boundDraftId = 'draft-a'
          ..projectRoot = '/projects/draft-a';
        addTearDown(session.dispose);
        final ctrl = session.professional
          ..renderQueueStorage = storage
          ..renderExecutor = executor;

        // --- Test cancelRender ---
        ctrl.enqueue(exchange.ExportPreset.h264);
        final cancelGate1 = Completer<void>();
        executor.cancelGates['rq-1'] = cancelGate1;
        final cancelFuture = ctrl.cancelRender('rq-1');
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // Switch to B and enqueue same-id rq-1
        session.bindDraft(draftId: 'draft-b');
        session.projectRoot = '/projects/draft-b';
        ctrl.enqueue(exchange.ExportPreset.h264);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final savedBBefore =
            storage.savedByProjectPath[storage.savedPathFor('/projects/draft-b')];

        // Release A's cancel
        cancelGate1.complete();
        await cancelFuture;

        expect(ctrl.queue.job('rq-1')?.status, exchange.RenderJobStatus.queued);
        expect(ctrl.visibleQueueJobs.single.id, 'rq-1');
        expect(
          storage.savedByProjectPath[storage.savedPathFor('/projects/draft-b')],
          savedBBefore,
        );

        // --- Test clearRenderJob ---
        final cancelGate2 = Completer<void>();
        executor.cancelGates['rq-1'] = cancelGate2;
        final clearFuture = ctrl.clearRenderJob('rq-1');
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // Switch to C and enqueue same-id rq-1
        session.bindDraft(draftId: 'draft-c');
        session.projectRoot = '/projects/draft-c';
        ctrl.enqueue(exchange.ExportPreset.h264);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final savedCBefore =
            storage.savedByProjectPath[storage.savedPathFor('/projects/draft-c')];

        // Release B's clearRenderJob
        cancelGate2.complete();
        await clearFuture;

        expect(ctrl.visibleQueueJobs.length, 1);
        expect(ctrl.visibleQueueJobs.single.id, 'rq-1');
        expect(ctrl.visibleQueueJobs.single.id, 'rq-1');
        expect(ctrl.queue.job('rq-1')?.status, exchange.RenderJobStatus.queued);
        expect(
          storage.savedByProjectPath[storage.savedPathFor('/projects/draft-c')],
          savedCBefore,
        );
      },
    );

    testWidgets(
      'T11: reopening the same draft after unpack changed projectRoot resets queue, clears migration block, and restores draft own queue without polluting draft root; reopening with unchanged root keeps queue',
      (tester) async {
        final storage = InMemoryRenderQueueStoragePort();
        const rootA = '/projects/draft-a';
        const unpackedRoot = '/archives/unpacked';

        storage.savedByProjectPath[storage.savedPathFor(rootA)] = _queueJson(
          draftId: 'draft-a',
          jobs: [
            _jobEntry(
              id: 'rq-1',
              timelineId: 'draft-a',
              outputName: 'draft-a-own.mp4',
              status: 'completed',
              outputPath: '/renders/draft-a-own.mp4',
            ),
          ],
        );
        storage.savedByProjectPath[storage.savedPathFor(unpackedRoot)] =
            _queueJson(
              draftId: 'draft-a',
              jobs: [
                _jobEntry(
                  id: 'rq-1',
                  timelineId: 'unpacked-tl',
                  outputName: 'unpacked-job.mp4',
                  status: 'queued',
                ),
              ],
            );

        final draftA = _draft('draft-a');
        final drafts = CreationDraftsController(seed: [draftA]);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        final shell = await _pumpDesktopShell(
          tester,
          drafts: drafts,
          session: session,
          renderQueueStorage: storage,
          projectRootForDraft: (id) => '/projects/$id',
        );

        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();
        expect(
          session.professional.visibleQueueJobs.single.outputName,
          'draft-a-own.mp4',
        );

        // Simulate unpack switching projectRoot to unpackedRoot (boundDraftId stays draft-a)
        session.professional.setUnsavedQueueMigrationBlocked(true);
        session.projectRoot = unpackedRoot;
        session.professional.resetRenderQueueForProjectSwitch();
        await session.professional.restoreRenderQueue(
          draftId: 'draft-a',
          projectRoot: unpackedRoot,
          savedProjectOnly: true,
        );
        await tester.pumpAndSettle();

        expect(session.boundDraftId, 'draft-a');
        expect(session.projectRoot, unpackedRoot);
        expect(session.professional.isUnsavedQueueMigrationBlocked, isTrue);
        expect(
          session.professional.visibleQueueJobs.single.outputName,
          'unpacked-job.mp4',
        );

        // Return to Hub and reopen the SAME draft-a -> root changes back to rootA
        shell.openHub();
        await tester.pumpAndSettle();
        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();

        expect(session.projectRoot, rootA);
        expect(session.professional.isUnsavedQueueMigrationBlocked, isFalse);
        expect(
          session.professional.visibleQueueJobs.map((j) => j.outputName),
          ['draft-a-own.mp4'],
        );
        final savedA = storage.savedByProjectPath[storage.savedPathFor(rootA)]!;
        expect(savedA, contains('draft-a-own.mp4'));
        expect(savedA, isNot(contains('unpacked-job.mp4')));

        // Control: enqueue a live queued job on draft-a, go to Hub and reopen
        // SAME draft-a with UNCHANGED root -> must NOT clear or interrupt
        session.professional.enqueue(exchange.ExportPreset.h264);
        await tester.pumpAndSettle();
        final genBefore = session.professional.renderQueueGeneration;

        shell.openHub();
        await tester.pumpAndSettle();
        await shell.openWorkbench(draftA);
        await tester.pumpAndSettle();

        expect(session.professional.renderQueueGeneration, genBefore);
        expect(
          session.professional.visibleQueueJobs.map((j) => j.id).toList(),
          ['rq-1', 'rq-2'],
        );
        expect(
          session.professional.visibleQueueJobs.last.status,
          exchange.RenderJobStatus.queued,
        );
      },
    );
  });
}
