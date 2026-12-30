import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

const String _serialDraftId = 'studio-render-launch-serial';

final class _EncodeExecutor implements exchange.RenderJobExecutor {
  @override
  String get capabilityNote => 'test executor';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    throw StateError('product export must not call renderExecutor.execute');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

void _writeTonePcm({required String path, required int sampleCount}) {
  final pcm = Float32List(sampleCount * 2);
  for (var i = 0; i < sampleCount; i++) {
    final t = i / 48000.0;
    final s = 0.5 * math.sin(2 * math.pi * 440.0 * t);
    pcm[i * 2] = s;
    pcm[i * 2 + 1] = s;
  }
  File(path).writeAsBytesSync(
    pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes),
  );
}

/// Fake evaluator mirroring audio_pipeline.dart: creates `<directory>/mix.f32`
/// and throws PCM_OUTPUT_MUST_BE_NEW when it already exists. mix.f32 is left
/// behind after success.
final class _MixF32Evaluator implements ProductShellProgramAudioEvaluator {
  final int sampleCount = 4800;
  final List<String> receivedDirectories = [];
  final Map<int, Completer<void>> gatesByCallIndex = {};
  final Set<int> failCalls = <int>{};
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
    if (failCalls.contains(idx)) {
      throw const StudioException('TEST_PREPARE_FAILED');
    }
    Directory(directory).createSync(recursive: true);
    final mix = File('$directory/mix.f32');
    if (mix.existsSync()) {
      throw const StudioException('PCM_OUTPUT_MUST_BE_NEW');
    }
    _writeTonePcm(path: mix.path, sampleCount: sampleCount);
    return ProductShellProgramAudioEvaluation(
      path: mix.path,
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

/// Wraps a port and can gate or fail reads/writes of the reserved serial key.
final class _SerialSpyPort implements RenderQueueStoragePort {
  _SerialSpyPort(this.inner);

  final RenderQueueStoragePort inner;
  Completer<void>? serialReadGate;
  bool failSerialWrite = false;
  final List<String> serialReads = [];

  bool _isSerial(String draftId, String? projectRoot) =>
      draftId == _serialDraftId && (projectRoot == null || projectRoot.isEmpty);

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) =>
      inner.storageModeFor(projectRoot: projectRoot);

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    if (_isSerial(draftId, projectRoot)) {
      serialReads.add(draftId);
      final gate = serialReadGate;
      if (gate != null && !gate.isCompleted) {
        await gate.future;
      }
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
  }) async {
    if (failSerialWrite && _isSerial(draftId, projectRoot)) {
      throw StateError('serial write failed');
    }
    return inner.writeQueueJson(
      draftId: draftId,
      projectRoot: projectRoot,
      jsonText: jsonText,
    );
  }

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) =>
      inner.migrateUnsavedToProject(draftId: draftId, projectRoot: projectRoot);
}

final class _Launch {
  _Launch(this.session, this.ctrl);
  final DesktopWorkbenchSession session;
  final ProfessionalWorkbenchController ctrl;
}

_Launch _newLaunch({
  required String tmp,
  required String draftId,
  RenderQueueStoragePort? storage,
  required _MixF32Evaluator evaluator,
}) {
  final session = DesktopWorkbenchSession()
    ..boundDraftId = draftId
    ..projectRoot = '$tmp/proj-$draftId';
  addTearDown(session.dispose);
  final ctrl = session.professional
    ..renderQueueStorage = storage
    ..renderExecutor = _EncodeExecutor()
    ..renderOutputDirectory = '$tmp/renders'
    ..programAudioEvaluator = evaluator
    ..programAudioScratchDirectory = '$tmp/audio-scratch';
  return _Launch(session, ctrl);
}

Future<String> _exportAudioOnly(
  ProfessionalWorkbenchController ctrl, {
  String? id,
}) async {
  final jobId = id ?? ctrl.enqueue(exchange.ExportPreset.audioOnly);
  await ctrl.runQueuedJob(jobId);
  final job = ctrl.queue.job(jobId);
  expect(
    job?.status,
    exchange.RenderJobStatus.completed,
    reason: 'job $jobId status=${job?.status} error=${job?.errorMessage}',
  );
  final path = ctrl.jobResults[jobId]!.outputPath;
  expect(File(path).existsSync(), isTrue, reason: path);
  return path;
}

Directory _mkTmp(String prefix) {
  final tmp = Directory.systemTemp.createTempSync(prefix);
  addTearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  Directory('${tmp.path}/renders').createSync();
  Directory('${tmp.path}/audio-scratch').createSync();
  return tmp;
}

void main() {
  group('Group B D7 R2: render queue restart output-name & mix.f32 collision', () {
    test('T1: restart with shared storage and output dir never overwrites earlier launch output', () async {
      final tmp = _mkTmp('d7_restart_t1_');
      final storage = InMemoryRenderQueueStoragePort();

      final l1 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: _MixF32Evaluator(),
      );
      final p1 = await _exportAudioOnly(l1.ctrl);
      final name1 = l1.ctrl.queue.job('rq-1')!.outputName;
      expect(p1, '${tmp.path}/renders/g0-rq-1-$name1');
      final bytes1 = File(p1).readAsBytesSync();
      expect(bytes1, isNotEmpty);
      expect(
        jsonDecode(storage.unsavedByDraftId[_serialDraftId]!)['serial'],
        1,
      );

      // Launch 2: simulated process restart (fresh session/controller).
      final l2 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: _MixF32Evaluator(),
      );
      expect(l2.ctrl.visibleQueueJobs, isEmpty);
      final p2 = await _exportAudioOnly(l2.ctrl);
      expect(p2, '${tmp.path}/renders/g0-s2-rq-1-$name1');
      expect(File(p1).readAsBytesSync(), bytes1);
      expect(File(p2).existsSync(), isTrue);
      expect(
        jsonDecode(storage.unsavedByDraftId[_serialDraftId]!)['serial'],
        2,
      );

      // Launch 3.
      final l3 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: _MixF32Evaluator(),
      );
      final p3 = await _exportAudioOnly(l3.ctrl);
      expect(p3, '${tmp.path}/renders/g0-s3-rq-1-$name1');
      expect(File(p1).readAsBytesSync(), bytes1);
      expect(
        jsonDecode(storage.unsavedByDraftId[_serialDraftId]!)['serial'],
        3,
      );
    });

    test('T2: cross-draft after restart, and Web storage key studio.renderQueue.studio-render-launch-serial', () async {
      final tmp = _mkTmp('d7_restart_t2_');
      final storage = InMemoryRenderQueueStoragePort();
      final l1 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: _MixF32Evaluator(),
      );
      final p1 = await _exportAudioOnly(l1.ctrl);
      final bytes1 = File(p1).readAsBytesSync();

      final l2 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-b',
        storage: storage,
        evaluator: _MixF32Evaluator(),
      );
      final p2 = await _exportAudioOnly(l2.ctrl);
      expect(p2, contains('/g0-s2-rq-1-'));
      expect(p2, isNot(p1));
      expect(File(p1).readAsBytesSync(), bytes1);

      final webTmp = _mkTmp('d7_restart_t2_web_');
      final web = InMemoryRenderQueueStoragePort(isWeb: true);
      final w1 = _newLaunch(
        tmp: webTmp.path,
        draftId: 'draft-web-a',
        storage: web,
        evaluator: _MixF32Evaluator(),
      );
      final wp1 = await _exportAudioOnly(w1.ctrl);
      expect(wp1, contains('/g0-rq-1-'));
      expect(
        web.webLocalStorage.keys,
        contains('studio.renderQueue.$_serialDraftId'),
      );
      final wBytes1 = File(wp1).readAsBytesSync();

      final w2 = _newLaunch(
        tmp: webTmp.path,
        draftId: 'draft-web-b',
        storage: web,
        evaluator: _MixF32Evaluator(),
      );
      final wp2 = await _exportAudioOnly(w2.ctrl);
      expect(wp2, contains('/g0-s2-rq-1-'));
      expect(File(wp1).readAsBytesSync(), wBytes1);
      expect(
        jsonDecode(web.webLocalStorage['studio.renderQueue.$_serialDraftId']!),
        {'schema': 1, 'kind': 'renderLaunchSerial', 'serial': 2},
      );

      final w3 = _newLaunch(
        tmp: webTmp.path,
        draftId: 'draft-web-a',
        storage: web,
        evaluator: _MixF32Evaluator(),
      );
      final wp3 = await _exportAudioOnly(w3.ctrl);
      expect(wp3, contains('/g0-s3-rq-1-'));
    });

    test('T3: mix.f32 residue never blocks consecutive, retry, pause/resume, restart or storage-less preparations', () async {
      final tmp = _mkTmp('d7_restart_t3_');
      final scratch = '${tmp.path}/audio-scratch';
      final storage = InMemoryRenderQueueStoragePort();
      final e1 = _MixF32Evaluator();
      final l1 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: e1,
      );
      final c = l1.ctrl;

      // Two consecutive jobs in the same generation.
      await _exportAudioOnly(c);
      final id2 = c.enqueue(exchange.ExportPreset.audioOnly);
      await _exportAudioOnly(c, id: id2);

      // Failure then retry.
      e1.failCalls.add(e1.receivedDirectories.length);
      final id3 = c.enqueue(exchange.ExportPreset.audioOnly);
      await c.runQueuedJob(id3);
      expect(c.queue.job(id3)!.status, exchange.RenderJobStatus.failed);
      c.retryRenderJob(id3);
      await _exportAudioOnly(c, id: id3);

      // Pause a queued job, resume it, then execute.
      final id4 = c.enqueue(exchange.ExportPreset.audioOnly);
      c.pauseRenderJob(id4);
      expect(c.queue.job(id4)!.status, exchange.RenderJobStatus.paused);
      c.resumeRenderJob(id4);
      expect(c.queue.job(id4)!.status, exchange.RenderJobStatus.queued);
      await _exportAudioOnly(c, id: id4);

      // Pause while running (gated inside prepareProgramAudio), resume,
      // let the first execution settle, then execute again if needed.
      final gate = Completer<void>();
      e1.gatesByCallIndex[e1.receivedDirectories.length] = gate;
      final id5 = c.enqueue(exchange.ExportPreset.audioOnly);
      final run5 = c.runQueuedJob(id5);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(c.queue.job(id5)!.status, exchange.RenderJobStatus.running);
      c.pauseRenderJob(id5);
      expect(c.queue.job(id5)!.status, exchange.RenderJobStatus.paused);
      c.resumeRenderJob(id5);
      expect(c.queue.job(id5)!.status, exchange.RenderJobStatus.queued);
      gate.complete();
      Object? run5Error;
      try {
        await run5;
      } catch (e) {
        run5Error = e;
      }
      // The paused-then-resumed first execution is abandoned once the job is
      // no longer running; it settles without error and leaves it queued.
      expect(run5Error, isNull);
      expect(c.queue.job(id5)!.status, exchange.RenderJobStatus.queued);
      if (c.queue.job(id5)!.status != exchange.RenderJobStatus.completed) {
        if (c.queue.job(id5)!.status == exchange.RenderJobStatus.failed) {
          c.retryRenderJob(id5);
        }
        await _exportAudioOnly(c, id: id5);
      }

      final dirs1 = e1.receivedDirectories;
      expect(dirs1.first, '$scratch/g0');
      for (final d in dirs1.skip(1)) {
        expect(d, startsWith('$scratch/g0-p'));
      }
      expect(dirs1.toSet().length, dirs1.length, reason: '$dirs1');
      expect(dirs1.length, greaterThanOrEqualTo(6));

      // Restart: first preparation is g0-s2-p1, not the g0 residue.
      final e2 = _MixF32Evaluator();
      final l2 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: e2,
      );
      final rp = await _exportAudioOnly(l2.ctrl);
      expect(rp, contains('/g0-s2-rq-1-'));
      expect(e2.receivedDirectories, ['$scratch/g0-s2-p1']);
      final id6 = l2.ctrl.enqueue(exchange.ExportPreset.audioOnly);
      await _exportAudioOnly(l2.ctrl, id: id6);
      expect(e2.receivedDirectories[1], '$scratch/g0-s2-p2');

      // renderQueueStorage == null: serial fixed at 1, second prep g0-p2.
      final nullTmp = _mkTmp('d7_restart_t3_null_');
      final en = _MixF32Evaluator();
      final ln = _newLaunch(
        tmp: nullTmp.path,
        draftId: 'draft-n',
        storage: null,
        evaluator: en,
      );
      final np = await _exportAudioOnly(ln.ctrl);
      expect(
        np,
        '${nullTmp.path}/renders/g0-rq-1-${ln.ctrl.queue.job('rq-1')!.outputName}',
      );
      final nid = ln.ctrl.enqueue(exchange.ExportPreset.audioOnly);
      await _exportAudioOnly(ln.ctrl, id: nid);
      expect(en.receivedDirectories, [
        '${nullTmp.path}/audio-scratch/g0',
        '${nullTmp.path}/audio-scratch/g0-p2',
      ]);
    });

    test(r'T4: first launch keeps g$gen-rq-1-<outputName> and g$gen across generations; restored completed job keeps persisted outputPath', () async {
      final tmp = _mkTmp('d7_restart_t4_');
      final scratch = '${tmp.path}/audio-scratch';
      final storage = InMemoryRenderQueueStoragePort();
      final e = _MixF32Evaluator();
      final l = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: storage,
        evaluator: e,
      );
      final c = l.ctrl;
      final genA = c.renderQueueGeneration;
      final pA = await _exportAudioOnly(c);
      final nameA = c.queue.job('rq-1')!.outputName;
      expect(pA, '${tmp.path}/renders/g$genA-rq-1-$nameA');

      l.session.bindDraft(draftId: 'draft-b');
      l.session.projectRoot = '${tmp.path}/proj-draft-b';
      final genB = c.renderQueueGeneration;
      expect(genB, greaterThan(genA));
      final pB = await _exportAudioOnly(c);
      final nameB = c.queue.job('rq-1')!.outputName;
      expect(pB, '${tmp.path}/renders/g$genB-rq-1-$nameB');
      expect(e.receivedDirectories, ['$scratch/g$genA', '$scratch/g$genB']);

      await c.persistRenderQueue();
      final persisted = c.jobResults['rq-1']!.outputPath;
      expect(persisted, pB);
      final l2 = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-b',
        storage: storage,
        evaluator: _MixF32Evaluator(),
      );
      final restored = await l2.ctrl.restoreRenderQueue();
      expect(restored, greaterThanOrEqualTo(1));
      expect(
        l2.ctrl.queue.job('rq-1')!.status,
        exchange.RenderJobStatus.completed,
      );
      expect(l2.ctrl.jobResults['rq-1']!.outputPath, persisted);
    });

    test('T5: corrupt / non-positive serial or write failure falls back to a microsecond serial > 1; project switch during serial read aborts stale execution', () async {
      Future<void> expectTimestampSerial(
        String label,
        void Function(InMemoryRenderQueueStoragePort storage) seed, {
        bool failWrite = false,
      }) async {
        final tmp = _mkTmp('d7_restart_t5_');
        final inner = InMemoryRenderQueueStoragePort();
        seed(inner);
        final spy = _SerialSpyPort(inner)..failSerialWrite = failWrite;
        final e = _MixF32Evaluator();
        final l = _newLaunch(
          tmp: tmp.path,
          draftId: 'draft-a',
          storage: spy,
          evaluator: e,
        );
        final before = DateTime.now().microsecondsSinceEpoch;
        final p = await _exportAudioOnly(l.ctrl);
        final after = DateTime.now().microsecondsSinceEpoch;
        final m = RegExp(r'/g0-s(\d+)-rq-1-').firstMatch(p);
        expect(m, isNotNull, reason: '$label: $p');
        final serial = int.parse(m!.group(1)!);
        expect(serial, greaterThan(1), reason: label);
        expect(serial, greaterThanOrEqualTo(before), reason: label);
        expect(serial, lessThanOrEqualTo(after), reason: label);
        expect(
          e.receivedDirectories.single,
          '${tmp.path}/audio-scratch/g0-s$serial-p1',
          reason: label,
        );
      }

      await expectTimestampSerial('corrupt', (s) {
        s.unsavedByDraftId[_serialDraftId] = '{not json';
      });
      await expectTimestampSerial('serial<=0', (s) {
        s.unsavedByDraftId[_serialDraftId] = jsonEncode({
          'schema': 1,
          'kind': 'renderLaunchSerial',
          'serial': 0,
        });
      });
      await expectTimestampSerial('non-int', (s) {
        s.unsavedByDraftId[_serialDraftId] = jsonEncode({
          'schema': 1,
          'kind': 'renderLaunchSerial',
          'serial': 2.5,
        });
      });
      await expectTimestampSerial('write failure', (s) {
        s.unsavedByDraftId[_serialDraftId] = jsonEncode({
          'schema': 1,
          'kind': 'renderLaunchSerial',
          'serial': 1,
        });
      }, failWrite: true);

      // Project switch while the serial read is pending.
      final tmp = _mkTmp('d7_restart_t5_stale_');
      final spy = _SerialSpyPort(InMemoryRenderQueueStoragePort());
      final gate = Completer<void>();
      spy.serialReadGate = gate;
      final e = _MixF32Evaluator();
      final l = _newLaunch(
        tmp: tmp.path,
        draftId: 'draft-a',
        storage: spy,
        evaluator: e,
      );
      final c = l.ctrl;
      c.enqueue(exchange.ExportPreset.audioOnly);
      final run = c.runQueuedJob('rq-1');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(spy.serialReads, isNotEmpty);

      l.session.bindDraft(draftId: 'draft-b');
      l.session.projectRoot = '${tmp.path}/proj-draft-b';
      expect(c.visibleQueueJobs, isEmpty);
      gate.complete();
      await run;

      expect(c.jobResults, isEmpty);
      expect(e.receivedDirectories, isEmpty);
      expect(Directory('${tmp.path}/renders').listSync(), isEmpty);
    });
  });
}
