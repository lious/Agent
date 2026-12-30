import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'support/fake_program_yuv420.dart';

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

/// Fake evaluator that can suspend (gate) or fail selected calls.
final class _GatedEvaluator implements ProductShellProgramAudioEvaluator {
  final int sampleCount = 4800;
  final List<String> receivedDirectories = [];
  final Map<int, Completer<void>> gatesByCallIndex = {};
  final Set<int> failCalls = <int>{};
  int callCount = 0;

  int gateNextCall() {
    final idx = callCount;
    gatesByCallIndex[idx] = Completer<void>();
    return idx;
  }

  void release(int idx) {
    final gate = gatesByCallIndex[idx];
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    final idx = callCount++;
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

final class _Env {
  _Env(this.tmp, this.session, this.ctrl, this.evaluator);
  final Directory tmp;
  final DesktopWorkbenchSession session;
  final ProfessionalWorkbenchController ctrl;
  final _GatedEvaluator evaluator;
}

_Env _newEnv(String prefix, {bool s1 = false}) {
  final tmp = Directory.systemTemp.createTempSync(prefix);
  addTearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  Directory('${tmp.path}/renders').createSync();
  Directory('${tmp.path}/audio-scratch').createSync();
  final session = DesktopWorkbenchSession()
    ..boundDraftId = 'draft-a'
    ..projectRoot = '${tmp.path}/proj-a';
  addTearDown(session.dispose);
  final evaluator = _GatedEvaluator();
  final ctrl = session.professional
    ..renderExecutor = _EncodeExecutor()
    ..renderOutputDirectory = '${tmp.path}/renders'
    ..programAudioEvaluator = evaluator
    ..programAudioScratchDirectory = '${tmp.path}/audio-scratch';
  if (s1) {
    session.insertClip(
      label: 'stub',
      assetId: 'asset-1',
      trackId: 'V1',
      durationUs: 100000,
    );
    ctrl.programCompositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) {
        final rgba = Uint8List(16 * 8 * 4);
        for (var i = 0; i < 16 * 8; i++) {
          final o = i * 4;
          rgba[o] = 180;
          rgba[o + 1] = 40;
          rgba[o + 2] = 40;
          rgba[o + 3] = 255;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'ui-native-${input.deliveryFrameIndex}',
          ),
          width: 16,
          height: 8,
          rgba: rgba,
        );
      },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
  }
  return _Env(tmp, session, ctrl, evaluator);
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 40));

Future<Object?> _capture(Future<void> f) async {
  try {
    await f;
    return null;
  } catch (e) {
    return e;
  }
}

exchange.RenderJobStatus? _status(ProfessionalWorkbenchController c, String id) =>
    c.queue.job(id)?.status;

/// Starts [id] with its next prepareProgramAudio call suspended.
Future<(Future<Object?>, int)> _startSuspended(_Env env, String id) async {
  final idx = env.evaluator.gateNextCall();
  final run = _capture(env.ctrl.runQueuedJob(id));
  await _settle();
  expect(_status(env.ctrl, id), exchange.RenderJobStatus.running);
  expect(env.evaluator.callCount, idx + 1);
  return (run, idx);
}

void main() {
  group('Group B D7: running render pause/cancel state safety', () {
    test('T1: pausing a running audio-only job keeps it paused, no error, no result', () async {
      for (final direct in [false, true]) {
        final env = _newEnv('d7_pc_t1_');
        final c = env.ctrl;
        final id = c.enqueue(exchange.ExportPreset.audioOnly);
        final (run, idx) = await _startSuspended(env, id);
        if (direct) {
          // Simulates professional_workbench_panels.dart direct c.queue.pause.
          c.queue.pause(id);
        } else {
          c.pauseRenderJob(id);
        }
        expect(_status(c, id), exchange.RenderJobStatus.paused);
        env.evaluator.release(idx);
        final err = await run;
        expect(err, isNull, reason: 'direct=$direct error=$err');
        expect(_status(c, id), exchange.RenderJobStatus.paused);
        expect(c.jobResults.containsKey(id), isFalse);
      }
    });

    test('T2: cancelling a running audio-only job keeps it cancelled, no error, no result', () async {
      final env = _newEnv('d7_pc_t2_');
      final c = env.ctrl;
      final id = c.enqueue(exchange.ExportPreset.audioOnly);
      final (run, idx) = await _startSuspended(env, id);
      await c.cancelRender(id);
      expect(_status(c, id), exchange.RenderJobStatus.cancelled);
      env.evaluator.release(idx);
      final err = await run;
      expect(err, isNull, reason: 'error=$err');
      expect(_status(c, id), exchange.RenderJobStatus.cancelled);
      expect(c.jobResults.containsKey(id), isFalse);

      // prepareProgramAudio fails while the job is paused / cancelled.
      for (final cancel in [false, true]) {
        final e2 = _newEnv('d7_pc_t2_fail_');
        final c2 = e2.ctrl;
        final id2 = c2.enqueue(exchange.ExportPreset.audioOnly);
        final (run2, idx2) = await _startSuspended(e2, id2);
        e2.evaluator.failCalls.add(idx2);
        if (cancel) {
          await c2.cancelRender(id2);
        } else {
          c2.pauseRenderJob(id2);
        }
        final expected = cancel
            ? exchange.RenderJobStatus.cancelled
            : exchange.RenderJobStatus.paused;
        expect(_status(c2, id2), expected);
        e2.evaluator.release(idx2);
        final err2 = await run2;
        expect(err2, isNull, reason: 'cancel=$cancel error=$err2');
        expect(_status(c2, id2), expected);
        expect(c2.jobResults.containsKey(id2), isFalse);
      }
    });

    test('T3: pause then resume while suspended leaves the job queued; later start completes', () async {
      final env = _newEnv('d7_pc_t3_');
      final c = env.ctrl;
      final id = c.enqueue(exchange.ExportPreset.audioOnly);
      final (run, idx) = await _startSuspended(env, id);
      c.pauseRenderJob(id);
      expect(_status(c, id), exchange.RenderJobStatus.paused);
      c.resumeRenderJob(id);
      expect(_status(c, id), exchange.RenderJobStatus.queued);
      env.evaluator.release(idx);
      final err = await run;
      expect(err, isNull, reason: 'error=$err');
      expect(_status(c, id), exchange.RenderJobStatus.queued);
      expect(c.jobResults.containsKey(id), isFalse);

      await c.runQueuedJob(id);
      expect(
        _status(c, id),
        exchange.RenderJobStatus.completed,
        reason: 'error=${c.queue.job(id)?.errorMessage}',
      );
      expect(c.jobResults.containsKey(id), isTrue);
      final dirs = env.evaluator.receivedDirectories;
      expect(dirs.toSet().length, dirs.length, reason: '$dirs');
    });

    test('T4.1: restart while the old execution is still in flight is intercepted (id and null)', () async {
      final env = _newEnv('d7_pc_t41_');
      final c = env.ctrl;
      final id = c.enqueue(exchange.ExportPreset.audioOnly);
      final (run, idx) = await _startSuspended(env, id);
      c.pauseRenderJob(id);
      c.resumeRenderJob(id);
      expect(_status(c, id), exchange.RenderJobStatus.queued);
      final calls = env.evaluator.callCount;

      await c.runQueuedJob(id);
      expect(_status(c, id), exchange.RenderJobStatus.queued);
      expect(env.evaluator.callCount, calls);
      expect(env.session.editMessage, '上一次执行尚未结束，请稍后再开始');

      expect(c.queue.peekNext()?.id, id);
      await c.runQueuedJob(null);
      expect(_status(c, id), exchange.RenderJobStatus.queued);
      expect(env.evaluator.callCount, calls);
      expect(env.session.editMessage, '上一次执行尚未结束，请稍后再开始');

      env.evaluator.release(idx);
      final err = await run;
      expect(err, isNull, reason: 'error=$err');
      expect(_status(c, id), exchange.RenderJobStatus.queued);

      await c.runQueuedJob(id);
      expect(
        _status(c, id),
        exchange.RenderJobStatus.completed,
        reason: 'error=${c.queue.job(id)?.errorMessage}',
      );
      final dirs = env.evaluator.receivedDirectories;
      expect(dirs.toSet().length, dirs.length, reason: '$dirs');
    });

    test('T4.2: head A in flight after resume; runQueuedJob(B) is intercepted', () async {
      final env = _newEnv('d7_pc_t42_');
      final c = env.ctrl;
      final a = c.enqueue(exchange.ExportPreset.audioOnly);
      final b = c.enqueue(exchange.ExportPreset.audioOnly);
      final (run, idx) = await _startSuspended(env, a);
      c.pauseRenderJob(a);
      c.resumeRenderJob(a);
      expect(_status(c, a), exchange.RenderJobStatus.queued);
      expect(c.queue.peekNext()?.id, a);
      final calls = env.evaluator.callCount;

      await c.runQueuedJob(b);
      expect(_status(c, a), exchange.RenderJobStatus.queued);
      expect(_status(c, b), exchange.RenderJobStatus.queued);
      expect(env.evaluator.callCount, calls);
      expect(env.session.editMessage, '上一次执行尚未结束，请稍后再开始');

      env.evaluator.release(idx);
      expect(await run, isNull);
      expect(_status(c, a), exchange.RenderJobStatus.queued);
      expect(_status(c, b), exchange.RenderJobStatus.queued);
    });

    test('T4.3: pausing A lets B start and complete; A stays paused and its old execution is silent', () async {
      final env = _newEnv('d7_pc_t43_');
      final c = env.ctrl;
      final a = c.enqueue(exchange.ExportPreset.audioOnly);
      final b = c.enqueue(exchange.ExportPreset.audioOnly);
      final (runA, idx) = await _startSuspended(env, a);
      c.pauseRenderJob(a);
      expect(_status(c, a), exchange.RenderJobStatus.paused);
      expect(c.queue.peekNext()?.id, b);

      await c.runQueuedJob(b);
      expect(
        _status(c, b),
        exchange.RenderJobStatus.completed,
        reason: 'error=${c.queue.job(b)?.errorMessage}',
      );
      expect(_status(c, a), exchange.RenderJobStatus.paused);

      env.evaluator.release(idx);
      final err = await runA;
      expect(err, isNull, reason: 'error=$err');
      expect(_status(c, a), exchange.RenderJobStatus.paused);
      expect(_status(c, b), exchange.RenderJobStatus.completed);
      expect(c.jobResults.containsKey(a), isFalse);
      expect(c.jobResults.containsKey(b), isTrue);
    });

    test('T4.4: project switch lets the new project run same-name rq-1 while the old one is in flight', () async {
      final env = _newEnv('d7_pc_t44_');
      final c = env.ctrl;
      final oldId = c.enqueue(exchange.ExportPreset.audioOnly);
      expect(oldId, 'rq-1');
      final (runOld, idx) = await _startSuspended(env, oldId);
      final genOld = c.renderQueueGeneration;

      c.resetRenderQueueForProjectSwitch();
      expect(c.renderQueueGeneration, greaterThan(genOld));
      final newId = c.enqueue(exchange.ExportPreset.audioOnly);
      expect(newId, 'rq-1');
      await c.runQueuedJob(newId);
      expect(
        _status(c, 'rq-1'),
        exchange.RenderJobStatus.completed,
        reason: 'error=${c.queue.job('rq-1')?.errorMessage}',
      );
      final newPath = c.jobResults['rq-1']!.outputPath;
      final newBytes = File(newPath).readAsBytesSync();

      env.evaluator.release(idx);
      final err = await runOld;
      expect(err, isNull, reason: 'error=$err');
      expect(_status(c, 'rq-1'), exchange.RenderJobStatus.completed);
      expect(c.jobResults['rq-1']!.outputPath, newPath);
      expect(File(newPath).readAsBytesSync(), newBytes);

      // Nothing left registered may block a later same-generation start.
      final next = c.enqueue(exchange.ExportPreset.audioOnly);
      await c.runQueuedJob(next);
      expect(_status(c, next), exchange.RenderJobStatus.completed);
    });

    test('T5: S1 h264 job with native CPU compositor suspended in flight: pause / cancel preserved, no error', () async {
      for (final cancel in [false, true]) {
        final env = _newEnv('d7_pc_t5_', s1: true);
        final c = env.ctrl;
        final id = c.enqueue(exchange.ExportPreset.h264);
        final (run, idx) = await _startSuspended(env, id);
        if (cancel) {
          await c.cancelRender(id);
        } else {
          c.pauseRenderJob(id);
        }
        final expected = cancel
            ? exchange.RenderJobStatus.cancelled
            : exchange.RenderJobStatus.paused;
        expect(_status(c, id), expected);
        env.evaluator.release(idx);
        final err = await run;
        expect(err, isNull, reason: 'cancel=$cancel error=$err');
        expect(_status(c, id), expected);
        expect(c.jobResults.containsKey(id), isFalse);
      }

      // Control: an uninterrupted S1 h264 job completes.
      final ok = _newEnv('d7_pc_t5_ok_', s1: true);
      final okId = ok.ctrl.enqueue(exchange.ExportPreset.h264);
      await ok.ctrl.runQueuedJob(okId);
      expect(
        _status(ok.ctrl, okId),
        exchange.RenderJobStatus.completed,
        reason: 'error=${ok.ctrl.queue.job(okId)?.errorMessage}',
      );
    });

    test('T5: cache-hit branch probe (renderPayloadExists)', () async {
      // The SmartRenderCache hit branch is only reachable when the job is not
      // audio-only and no native S1 compositor is bound, but such jobs fail
      // honestly before the cache lookup. Probe that renderPayloadExists is
      // never awaited, so the branch cannot be suspended from a test.
      final env = _newEnv('d7_pc_t5_cache_');
      final c = env.ctrl;
      var payloadChecks = 0;
      final stale = File('${env.tmp.path}/renders/stale.mp4')
        ..writeAsBytesSync([1, 2, 3, 4]);
      c.renderPayloadExists = (path) async {
        payloadChecks++;
        return true;
      };
      final id = c.enqueue(exchange.ExportPreset.h264);
      final started = c.queue.job(id)!;
      final fingerprint = started.pinnedParameters['fingerprint'] ??
          c.fingerprintFor(started.preset);
      c.cache.put(
        fingerprint: fingerprint,
        range: c.renderRange,
        payloadRef: stale.path,
      );
      await c.runQueuedJob(id);
      expect(_status(c, id), exchange.RenderJobStatus.failed);
      expect(payloadChecks, 0);
      expect(c.jobResults.containsKey(id), isFalse);
    });
  });
}
