import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

audio.AudioBuffer _tone(double amp, {int frames = 48000, int sampleRate = 48000}) {
  final samples = List<double>.generate(
    frames,
    (i) => amp * math.sin(2 * math.pi * 440 * i / sampleRate),
  );
  return audio.AudioBuffer(
    sampleRate: sampleRate,
    planes: [samples, List<double>.from(samples)],
  );
}

audio.AudioBuffer _silence({int frames = 48000, int sampleRate = 48000}) {
  final zeros = List<double>.filled(frames, 0.0);
  return audio.AudioBuffer(
    sampleRate: sampleRate,
    planes: [zeros, List<double>.from(zeros)],
  );
}

void _enableLoader(ProfessionalWorkbenchController c) {
  c.pcmLoader = (source) async => c.pcm[source.assetId];
}

DesktopWorkbenchSession _makeSession(String draftId, {bool withTone = true}) {
  final session = DesktopWorkbenchSession();
  session.boundDraftId = draftId;
  final c = session.professional;
  _enableLoader(c);
  if (withTone) {
    c.pcm['clip-a1'] = _tone(0.2, frames: 48000 * 2);
  }
  return session;
}

List<BackgroundMediaJob> _lufsJobs(DesktopWorkbenchSession s) => s
    .backgroundScheduler
    .snapshot()
    .jobs
    .where((j) => j.metadata['operation'] == 'mixer_two_pass_lufs')
    .toList();

String _startActiveExport(ProfessionalWorkbenchController c) {
  final exportId = c.enqueue(exchange.ExportPreset.h264);
  expect(c.queue.startNext()!.id, exportId);
  return exportId;
}

void _completeExport(ProfessionalWorkbenchController c, String exportId) {
  c.queue.updateProgress(exportId, 1.0);
  c.jobResults[exportId] = const exchange.RenderExecutionResult(
    outputPath: '/tmp/lufs-test-export.mp4',
    cacheHit: false,
    durationUs: 2000000,
    encoderNote: 'libx264',
  );
  c.queue.complete(exportId);
}

Future<void> _mountMixer(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  Size size = const Size(1280, 800),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: session,
          builder: (context, _) => ProfessionalInspector(
            controller: session.professional,
            tab: '混音',
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _tapKey(WidgetTester tester, String keyName) async {
  final finder = find.byKey(Key(keyName));
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _drainMicrotasks(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump();
  }
}

void main() {
  testWidgets(
    'T1: default off keeps note without enqueue; enabled enqueues with exact parameters and waits for scheduler',
    (tester) async {
      final s = _makeSession('draft-lufs-t1');
      addTearDown(s.dispose);
      final c = s.professional;
      await _mountMixer(tester, s);

      // Default off: clicking d5-two-pass-run keeps note and does not enqueue.
      await _tapKey(tester, 'd5-two-pass-run');
      expect(c.mixerTwoPassNote, '混音页两遍 LUFS 默认关闭，未处理离线混音 PCM');
      expect(_lufsJobs(s), isEmpty);

      // Enable two-pass LUFS and block scheduler with an active user export.
      c.setMixerTwoPassEnabled(true);
      await tester.pump();
      s.ensureBackgroundSchedulerReady();
      final exportId = _startActiveExport(c);
      final startGen = s.projectGeneration;

      await _tapKey(tester, 'd5-two-pass-run');
      await _drainMicrotasks(tester);

      final jobs = _lufsJobs(s);
      expect(jobs.length, 1);
      final job = jobs.single;
      expect(job.kind, BackgroundTaskKind.highResProxy);
      expect(job.metadata['titleZh'], '混音页两遍 LUFS 分析');
      expect(job.requiredResources, {TaskResourceSlot.cpuDecodeEncode});
      expect(job.writeLocks, {'mixer:two-pass-lufs'});
      expect(job.estimatedBytes, 0);
      expect(job.projectId, 'draft-lufs-t1');
      expect(job.generation, startGen);
      expect(job.status, BackgroundMediaJobStatus.queued);
      expect(job.waitReason, 'EXPORT_ACTIVE_DEGRADED');
      expect(c.debugMixerLufsStage1Count, 0);

      // Release export -> scheduler admits job -> computation runs and completes.
      _completeExport(c, exportId);
      await _drainMicrotasks(tester, 10);

      expect(_lufsJobs(s).single.status, BackgroundMediaJobStatus.completed);
      expect(c.debugMixerLufsStage1Count, 1);
      expect(c.debugMixerLufsStage2Count, 1);
      expect(c.mixerTwoPassBuffer, isNotNull);
      expect(c.mixerTwoPassScheduledBusy, isFalse);
    },
  );

  test(
    'T2: async scheduled result matches sync runMixerTwoPassLufs exactly without changing project JSON or undoDepth; covers silence, empty PCM, no loader, sample rate mismatch',
    () async {
      final sSync = _makeSession('draft-lufs-t2-sync');
      final sAsync = _makeSession('draft-lufs-t2-async');
      addTearDown(() {
        sSync.dispose();
        sAsync.dispose();
      });

      sSync.professional.setMixerTwoPassEnabled(true);
      sAsync.professional.setMixerTwoPassEnabled(true);
      final beforeJson = jsonEncode(sAsync.toProjectJson());
      final beforeUndo = sAsync.undoDepth;

      sSync.professional.runMixerTwoPassLufs();
      await sAsync.professional.runMixerTwoPassLufsScheduled();

      expect(jsonEncode(sAsync.toProjectJson()), beforeJson);
      expect(sAsync.undoDepth, beforeUndo);
      expect(sAsync.professional.timelineMixNote, sSync.professional.timelineMixNote);
      expect(sAsync.professional.mixerTwoPassNote, sSync.professional.mixerTwoPassNote);
      expect(
        sAsync.professional.timelineMixAudibleTracks,
        sSync.professional.timelineMixAudibleTracks,
      );
      expect(
        sAsync.professional.timelineMixBuffer!.planes[0],
        sSync.professional.timelineMixBuffer!.planes[0],
      );
      expect(
        sAsync.professional.mixerTwoPassBuffer!.planes[0],
        sSync.professional.mixerTwoPassBuffer!.planes[0],
      );
      expect(
        sAsync.professional.mixerTwoPassBuffer!.planes[1],
        sSync.professional.mixerTwoPassBuffer!.planes[1],
      );

      // Silence branch
      sSync.professional.pcm['clip-a1'] = _silence(frames: 48000);
      sAsync.professional.pcm['clip-a1'] = _silence(frames: 48000);
      sSync.professional.runMixerTwoPassLufs();
      await sAsync.professional.runMixerTwoPassLufsScheduled();
      expect(sAsync.professional.mixerTwoPassBuffer, isNull);
      expect(sAsync.professional.mixerTwoPassNote, '离线混音积分响度不可测，未施加标准化');
      expect(sAsync.professional.mixerTwoPassNote, sSync.professional.mixerTwoPassNote);

      // Empty PCM branch
      sSync.professional.pcm.clear();
      sAsync.professional.pcm.clear();
      sSync.professional.runMixerTwoPassLufs();
      await sAsync.professional.runMixerTwoPassLufsScheduled();
      expect(sAsync.professional.mixerTwoPassBuffer, isNull);
      expect(sAsync.professional.mixerTwoPassNote, '无 PCM 解码委托；峰值缓存不能还原真实 PCM');
      expect(sAsync.professional.mixerTwoPassNote, sSync.professional.mixerTwoPassNote);

      // Missing pcmLoader branch
      sSync.professional.pcmLoader = null;
      sAsync.professional.pcmLoader = null;
      sSync.professional.runMixerTwoPassLufs();
      await sAsync.professional.runMixerTwoPassLufsScheduled();
      expect(sAsync.professional.mixerTwoPassBuffer, isNull);
      expect(
        sAsync.professional.mixerTwoPassNote,
        '当前平台未注入 PCM 解码加载器，无法执行离线混音',
      );
      expect(sAsync.professional.mixerTwoPassNote, sSync.professional.mixerTwoPassNote);

      // Sample rate mismatch branch
      _enableLoader(sSync.professional);
      _enableLoader(sAsync.professional);
      final json = sSync.toProjectJson();
      final clips = List<Map<String, dynamic>>.from(
        (json['clips'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
      final a1Clip = clips.firstWhere((c) => c['id'] == 'clip-a1');
      clips.add({
        ...a1Clip,
        'id': 'clip-a2',
        'startUs': (a1Clip['startUs'] as int) + (a1Clip['durationUs'] as int) + 100000,
        'durationUs': 1000000,
      });
      json['clips'] = clips;
      expect(sSync.restoreProjectJson(json), isTrue);
      expect(sAsync.restoreProjectJson(json), isTrue);
      sSync.professional.setMixerTwoPassEnabled(true);
      sAsync.professional.setMixerTwoPassEnabled(true);
      sSync.professional.pcm['clip-a1'] = _tone(0.2, sampleRate: 48000);
      sSync.professional.pcm['clip-a2'] = _tone(0.2, sampleRate: 44100);
      sAsync.professional.pcm['clip-a1'] = _tone(0.2, sampleRate: 48000);
      sAsync.professional.pcm['clip-a2'] = _tone(0.2, sampleRate: 44100);
      sSync.professional.runMixerTwoPassLufs();
      await sAsync.professional.runMixerTwoPassLufsScheduled();
      expect(sAsync.professional.mixerTwoPassBuffer, isNull);
      expect(sAsync.professional.mixerTwoPassNote, 'PCM 采样率不同，需显式重采样后再混音');
      expect(sAsync.professional.mixerTwoPassNote, sSync.professional.mixerTwoPassNote);
    },
  );

  testWidgets(
    'T3: rapid consecutive clicks create only one job; both analysis buttons disabled while busy and cancel button meets minTouch',
    (tester) async {
      final s = _makeSession('draft-lufs-t3');
      addTearDown(s.dispose);
      final c = s.professional;
      c.setMixerTwoPassEnabled(true);
      final gate = Completer<void>();
      c.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'mixing_timeline_audio') {
          await gate.future;
        }
      };
      await _mountMixer(tester, s);

      await _tapKey(tester, 'd5-two-pass-run');
      unawaited(c.runMixerTwoPassLufsScheduled());
      await _drainMicrotasks(tester);

      expect(_lufsJobs(s).length, 1);
      expect(c.mixerTwoPassScheduledBusy, isTrue);

      final runBtn = tester.widget<OutlinedButton>(find.byKey(const Key('d5-two-pass-run')));
      final mixBtn = tester.widget<OutlinedButton>(find.byKey(const Key('d5-timeline-mix')));
      expect(runBtn.onPressed, isNull);
      expect(mixBtn.onPressed, isNull);

      final cancelFinder = find.byKey(const Key('d5-two-pass-cancel'));
      expect(cancelFinder, findsOneWidget);
      final cancelSize = tester.getSize(cancelFinder);
      expect(cancelSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(cancelSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      gate.complete();
      await _drainMicrotasks(tester, 10);
      expect(c.mixerTwoPassScheduledBusy, isFalse);
      expect(find.byKey(const Key('d5-two-pass-cancel')), findsNothing);
    },
  );

  testWidgets(
    'T4: cancel while queued runs zero stages; cancel after stage 1 skips stage 2 and preserves previous result',
    (tester) async {
      final s = _makeSession('draft-lufs-t4');
      addTearDown(s.dispose);
      final c = s.professional;
      c.setMixerTwoPassEnabled(true);
      // Seed an earlier published result so we can verify cancel preserves it.
      c.runMixerTwoPassLufs();
      final prevBuffer = c.mixerTwoPassBuffer;
      expect(prevBuffer, isNotNull);

      await _mountMixer(tester, s);
      s.ensureBackgroundSchedulerReady();

      // (a) Cancel while queued behind active export.
      final exportId = _startActiveExport(c);
      await _tapKey(tester, 'd5-two-pass-run');
      await _drainMicrotasks(tester);
      expect(_lufsJobs(s).last.status, BackgroundMediaJobStatus.queued);

      await _tapKey(tester, 'd5-two-pass-cancel');
      await _drainMicrotasks(tester);
      expect(c.debugMixerLufsStage1Count, 0);
      expect(c.debugMixerLufsStage2Count, 0);
      expect(identical(c.mixerTwoPassBuffer, prevBuffer), isTrue);
      expect(c.mixerTwoPassNote, '两遍 LUFS 分析已取消');
      expect(c.mixerTwoPassScheduledBusy, isFalse);
      _completeExport(c, exportId);
      await _drainMicrotasks(tester);

      // (b) Cancel after stage 1 before stage 2.
      final stage2Pause = Completer<void>();
      final enteredStage2Yield = Completer<void>();
      c.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'analyzing_two_pass_lufs') {
          enteredStage2Yield.complete();
          await stage2Pause.future;
        }
      };
      await _tapKey(tester, 'd5-two-pass-run');
      await enteredStage2Yield.future;
      await tester.pump();

      expect(c.debugMixerLufsStage1Count, 1);
      expect(c.debugMixerLufsStage2Count, 0);

      await _tapKey(tester, 'd5-two-pass-cancel');
      stage2Pause.complete();
      await _drainMicrotasks(tester, 10);

      expect(c.debugMixerLufsStage1Count, 1);
      expect(c.debugMixerLufsStage2Count, 0);
      expect(identical(c.mixerTwoPassBuffer, prevBuffer), isTrue);
      expect(c.mixerTwoPassNote, '两遍 LUFS 分析已取消');
      expect(c.mixerTwoPassScheduledBusy, isFalse);
    },
  );

  test(
    'T5: mutations while queued or between stages prevent publishing stale result; disabling keeps closed note',
    () async {
      Future<void> verifyMutation({
        required bool betweenStages,
        required void Function(DesktopWorkbenchSession s, ProfessionalWorkbenchController c) mutate,
        String? expectedNote,
        bool expectPrevBufferKept = true,
      }) async {
        final s = _makeSession('draft-lufs-t5');
        addTearDown(s.dispose);
        final c = s.professional;
        c.setMixerTwoPassEnabled(true);
        c.runMixerTwoPassLufs();
        final prevBuffer = c.mixerTwoPassBuffer;
        expect(prevBuffer, isNotNull);

        s.ensureBackgroundSchedulerReady();
        String? exportId;
        Completer<void>? stage2Pause;
        Completer<void>? enteredStage2;

        if (!betweenStages) {
          exportId = _startActiveExport(c);
        } else {
          stage2Pause = Completer<void>();
          enteredStage2 = Completer<void>();
          c.debugMixerLufsYieldHook = (stage) async {
            if (stage == 'analyzing_two_pass_lufs' && !enteredStage2!.isCompleted) {
              enteredStage2.complete();
              await stage2Pause!.future;
            }
          };
        }

        final future = c.runMixerTwoPassLufsScheduled();
        if (betweenStages) {
          await enteredStage2!.future;
        } else {
          await Future<void>.microtask(() {});
        }

        mutate(s, c);

        if (exportId != null) {
          _completeExport(c, exportId);
        }
        stage2Pause?.complete();
        await future;

        expect(c.mixerTwoPassScheduledBusy, isFalse);
        if (expectPrevBufferKept) {
          expect(identical(c.mixerTwoPassBuffer, prevBuffer), isTrue);
        } else {
          expect(c.mixerTwoPassBuffer, isNull);
        }
        if (expectedNote != null) {
          expect(c.mixerTwoPassNote, expectedNote);
        }
      }

      for (final between in [false, true]) {
        // 1. Target LUFS change
        await verifyMutation(
          betweenStages: between,
          mutate: (_, c) => c.setMixerTwoPassTarget(-23.0),
        );
        // 2. Disable feature -> keeps closed note
        await verifyMutation(
          betweenStages: between,
          mutate: (_, c) => c.setMixerTwoPassEnabled(false),
          expectedNote: '混音页两遍 LUFS 已关闭，保留手工增益',
          expectPrevBufferKept: false,
        );
        // 3. Track gain change
        await verifyMutation(
          betweenStages: between,
          mutate: (_, c) => c.setMixer('A1', 'gain', -6.0),
          expectedNote: '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析',
        );
        // 4. Mute track
        await verifyMutation(
          betweenStages: between,
          mutate: (_, c) => c.setTrackMuteSolo('A1', muted: true),
          expectedNote: '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析',
        );
        // 5. Undo
        await verifyMutation(
          betweenStages: between,
          mutate: (s, _) => s.undo(),
          expectedNote: '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析',
        );
        // 6. Replace PCM
        await verifyMutation(
          betweenStages: between,
          mutate: (_, c) => c.pcm['clip-a1'] = _tone(0.4, frames: 48000 * 2),
          expectedNote: '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析',
        );
        // 7. In-place PCM mutation
        await verifyMutation(
          betweenStages: between,
          mutate: (_, c) => c.pcm['clip-a1']!.planes[0][10] += 0.123,
          expectedNote: '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析',
        );
      }
    },
  );

  test(
    'T6: draft switch and session dispose prevent stale write; playhead move does not block publishing',
    () async {
      // (a) Draft switch
      final s1 = _makeSession('draft-a');
      addTearDown(s1.dispose);
      final c1 = s1.professional;
      c1.setMixerTwoPassEnabled(true);
      final pause1 = Completer<void>();
      final entered1 = Completer<void>();
      c1.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'analyzing_two_pass_lufs' && !entered1.isCompleted) {
          entered1.complete();
          await pause1.future;
        }
      };
      final f1 = c1.runMixerTwoPassLufsScheduled();
      await entered1.future;
      c1.mixerTwoPassBuffer = null;
      c1.mixerTwoPassNote = '新草稿初始提示';
      s1.boundDraftId = 'draft-b';
      pause1.complete();
      await f1;
      expect(c1.mixerTwoPassBuffer, isNull);
      expect(c1.mixerTwoPassNote, '新草稿初始提示');
      expect(c1.mixerTwoPassScheduledBusy, isFalse);

      // (b) Session dispose
      final s2 = _makeSession('draft-dispose');
      final c2 = s2.professional;
      c2.setMixerTwoPassEnabled(true);
      final pause2 = Completer<void>();
      final entered2 = Completer<void>();
      c2.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'analyzing_two_pass_lufs' && !entered2.isCompleted) {
          entered2.complete();
          await pause2.future;
        }
      };
      final f2 = c2.runMixerTwoPassLufsScheduled();
      await entered2.future;
      s2.dispose();
      pause2.complete();
      await f2;
      expect(c2.mixerTwoPassBuffer, isNull);
      expect(c2.mixerTwoPassScheduledBusy, isFalse);

      // (c) Playhead move & clip selection do NOT invalidate result
      final s3 = _makeSession('draft-playhead');
      addTearDown(s3.dispose);
      final c3 = s3.professional;
      c3.setMixerTwoPassEnabled(true);
      final pause3 = Completer<void>();
      final entered3 = Completer<void>();
      c3.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'analyzing_two_pass_lufs' && !entered3.isCompleted) {
          entered3.complete();
          await pause3.future;
        }
      };
      final f3 = c3.runMixerTwoPassLufsScheduled();
      await entered3.future;
      s3.scrubTo(500000);
      s3.selectClip('clip-a1');
      pause3.complete();
      await f3;
      expect(c3.mixerTwoPassBuffer, isNotNull);
      expect(_lufsJobs(s3).single.status, BackgroundMediaJobStatus.completed);
    },
  );

  test(
    'T7: export preemption does not rerun stage 1 and overlap window between old preempt exit and resumed execute completes cleanly',
    () async {
      final s = _makeSession('draft-lufs-t7');
      addTearDown(s.dispose);
      final c = s.professional;
      c.setMixerTwoPassEnabled(true);
      s.ensureBackgroundSchedulerReady();

      final stage2Pause = Completer<void>();
      final enteredStage2 = Completer<void>();
      final enteredPreemptExit = Completer<void>();
      final releasePreemptExit = Completer<void>();
      var pausedOnce = false;

      c.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'analyzing_two_pass_lufs' && !pausedOnce) {
          pausedOnce = true;
          enteredStage2.complete();
          await stage2Pause.future;
        }
      };
      c.debugMixerLufsOnPreemptExitHook = () async {
        if (!enteredPreemptExit.isCompleted) {
          enteredPreemptExit.complete();
          await releasePreemptExit.future;
        }
      };

      final future = c.runMixerTwoPassLufsScheduled();
      await enteredStage2.future;
      expect(c.debugMixerLufsStage1Count, 1);
      expect(c.debugMixerLufsStage2Count, 0);

      // Active export preempts the running job (token_1 canceled with STOPPED).
      final exportId = _startActiveExport(c);
      // Wake old loop so it sees preemption and pauses inside preempt-exit BEFORE clearing inFlightLoopFuture.
      stage2Pause.complete();
      await enteredPreemptExit.future;

      // Finish export while old loop is STILL exiting -> scheduler resumes job and starts execute_2
      // which awaits the exact same inFlightLoopFuture!
      _completeExport(c, exportId);
      await Future<void>.microtask(() {});

      // Release old loop's normal return; execute_2 must continue stage 2 and complete cleanly (not fail).
      releasePreemptExit.complete();
      await future;

      expect(_lufsJobs(s).single.status, BackgroundMediaJobStatus.completed);
      expect(c.debugMixerLufsStage1Count, 1);
      expect(c.debugMixerLufsStage2Count, 1);
      expect(c.mixerTwoPassBuffer, isNotNull);
      expect(c.mixerTwoPassScheduledBusy, isFalse);
    },
  );

  testWidgets(
    'T8: computation failure shows error note and releases busy; post-completion edit marks job stale and shows stale hint until cleared',
    (tester) async {
      // (a) Computation exception path
      final sErr = _makeSession('draft-lufs-t8-err');
      addTearDown(sErr.dispose);
      final cErr = sErr.professional;
      cErr.setMixerTwoPassEnabled(true);
      cErr.debugMixerLufsYieldHook = (stage) async {
        if (stage == 'mixing_timeline_audio') {
          throw StateError('simulated-lufs-failure');
        }
      };
      await cErr.runMixerTwoPassLufsScheduled();
      expect(cErr.mixerTwoPassBuffer, isNull);
      expect(cErr.mixerTwoPassNote, contains('混音页两遍 LUFS 失败：'));
      expect(cErr.mixerTwoPassNote, contains('simulated-lufs-failure'));
      expect(cErr.mixerTwoPassScheduledBusy, isFalse);
      expect(_lufsJobs(sErr).single.status, BackgroundMediaJobStatus.failed);

      // (b) Post-completion stale marking + UI hint + clearing
      final s = _makeSession('draft-lufs-t8-stale');
      addTearDown(s.dispose);
      final c = s.professional;
      c.setMixerTwoPassEnabled(true);
      await _mountMixer(tester, s);

      await _tapKey(tester, 'd5-two-pass-run');
      await _drainMicrotasks(tester, 10);
      expect(_lufsJobs(s).single.status, BackgroundMediaJobStatus.completed);
      expect(c.mixerTwoPassResultStale, isFalse);
      expect(find.byKey(const Key('d5-two-pass-stale')), findsNothing);

      // Mutate mixer after completion -> job marked stale and UI shows stale hint.
      c.setMixer('A1', 'gain', -3.0);
      await tester.pump();
      expect(_lufsJobs(s).single.stale, isTrue);
      expect(c.mixerTwoPassResultStale, isTrue);
      expect(find.byKey(const Key('d5-two-pass-stale')), findsOneWidget);

      // Disabling feature clears stale hint.
      c.setMixerTwoPassEnabled(false);
      await tester.pump();
      expect(c.mixerTwoPassResultStale, isFalse);
      expect(find.byKey(const Key('d5-two-pass-stale')), findsNothing);

      // Re-enable, run again, mark stale, then switch draft -> clears stale hint.
      c.setMixerTwoPassEnabled(true);
      await tester.pump();
      await _tapKey(tester, 'd5-two-pass-run');
      await _drainMicrotasks(tester, 10);
      c.setMixer('A1', 'gain', -1.0);
      await tester.pump();
      expect(c.mixerTwoPassResultStale, isTrue);

      s.boundDraftId = 'draft-lufs-t8-other';
      s.refreshUi();
      await tester.pump();
      expect(c.mixerTwoPassResultStale, isFalse);
      expect(find.byKey(const Key('d5-two-pass-stale')), findsNothing);
    },
  );

  testWidgets(
    'T9: mixer panel renders without overflow at 390x844 and 1280x800 with all existing Keys and Semantics(liveRegion) outside Text',
    (tester) async {
      for (final size in const [Size(390, 844), Size(1280, 800)]) {
        final s = _makeSession('draft-lufs-t9-${size.width.toInt()}');
        addTearDown(s.dispose);
        final c = s.professional;
        c.setMixerTwoPassEnabled(true);
        await _mountMixer(tester, s, size: size);

        // Complete a run then mark stale so note + stale widgets are both rendered.
        await _tapKey(tester, 'd5-two-pass-run');
        await _drainMicrotasks(tester, 10);
        c.setMixer('A1', 'gain', -2.0);
        await tester.pump();

        expect(tester.takeException(), isNull);
        for (final keyName in const [
          'd5-timeline-mix',
          'd5-two-pass-enable',
          'd5-two-pass-target--14',
          'd5-two-pass-target--16',
          'd5-two-pass-target--23',
          'd5-two-pass-run',
          'd5-two-pass-scope',
          'd5-two-pass-note',
          'd5-two-pass-stale',
        ]) {
          expect(find.byKey(Key(keyName)), findsOneWidget, reason: 'Missing $keyName at $size');
        }

        // Verify Key('d5-two-pass-note') and Key('d5-two-pass-stale') are directly on Text
        // and wrapped by Semantics(liveRegion: true).
        expect(tester.widget(find.byKey(const Key('d5-two-pass-note'))), isA<Text>());
        expect(tester.widget(find.byKey(const Key('d5-two-pass-stale'))), isA<Text>());
        final noteSemantics = tester.widget<Semantics>(
          find.ancestor(
            of: find.byKey(const Key('d5-two-pass-note')),
            matching: find.byType(Semantics),
          ).first,
        );
        expect(noteSemantics.properties.liveRegion, isTrue);
        final staleSemantics = tester.widget<Semantics>(
          find.ancestor(
            of: find.byKey(const Key('d5-two-pass-stale')),
            matching: find.byType(Semantics),
          ).first,
        );
        expect(staleSemantics.properties.liveRegion, isTrue);
      }
    },
  );
}
