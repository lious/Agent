import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Phase 40 commercial **UI depth-4** (ADR 0578 / t415u).
/// Stronger reopen asserts + tightened bake/operation chains.
/// Does **not** promote the last 8 single-button plan-tap titles.
/// Separate-process reopen remains Linux-only and ≠ cold OS/app relaunch.
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;
  final List<exchange.RenderExecutionRequest> requests = [];

  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-depth4)';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    lastRequest = request;
    requests.add(request);
    request.onProgress?.call(1);
    return exchange.RenderExecutionResult(
      outputPath: request.outputPath,
      cacheHit: false,
      durationUs: 2 * 1000000,
      encoderNote: 'captured-no-encode',
      bytes: 0,
    );
  }

  @override
  Future<void> cancel(String jobId) async {}
}

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: renderExecutor ?? const UnavailableRenderExecutor(),
      renderOutputDirectory: renderOutputDirectory,
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> typeInto(WidgetTester t, String key, String value) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

void seedMedia(DesktopWorkbenchSession s, {String id = 'p40-ui-depth4'}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: '6' * 64,
        uri: 'fixture-ui-depth4.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-depth4.mp4',
      type: MediaBinType.video,
    ),
  );
}

Future<void> bakeEnqueueRun(WidgetTester t, CapturingRenderExecutor cap) async {
  await click(t, 'pro-render-queue');
  await click(t, 'p36-bake-plan');
  await click(t, 'pro-queue-enqueue-h264');
  expect(find.byKey(const Key('pro-queue-run')), findsOneWidget);
  await click(t, 'pro-queue-run');
  expect(cap.lastRequest, isNotNull);
  await t.tap(find.text('关闭'), warnIfMissed: false);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'depth4: insert+marks+title+split → bake with tight request asserts → dispose restore → UI reopen re-export',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      seedMedia(s);
      final clipsBefore = s.clips.length;
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth4-reopen',
      );

      await click(t, 'media-insert');
      expect(s.clips.length, greaterThan(clipsBefore));

      await click(t, 'workbench-frame-forward');
      await click(t, 'workbench-mark-in');
      expect(s.inPointUs, isNotNull);
      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.3, box.center.dy));
      await t.pumpAndSettle();
      await click(t, 'workbench-mark-out');
      expect(s.outPointUs, isNotNull);
      expect(s.outPointUs! > s.inPointUs!, isTrue);

      await click(t, 'workbench-clip-clip-v1');
      final beforeSplit = s.clips.length;
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(beforeSplit));
      await click(t, 'workbench-undo');
      expect(s.clips.length, beforeSplit);
      await click(t, 'workbench-redo');
      expect(s.clips.length, greaterThan(beforeSplit));

      if (find.byKey(const Key('workbench-title-field')).evaluate().isNotEmpty) {
        await typeInto(t, 'workbench-title-field', 'p40-depth4-reopen');
        expect(find.textContaining('p40-depth4-reopen'), findsWidgets);
      }

      await bakeEnqueueRun(t, capturing);
      final req = capturing.lastRequest!;
      expect(req.inputs, isNotEmpty, reason: 'bake must carry real inputs');
      expect(req.fingerprint, isNotEmpty);
      expect(req.outputPath, contains('/tmp/studio-p40-ui-depth4-reopen'));
      expect(req.videoFilterComplex, isNotEmpty);
      expect(req.videoFilterComplex, endsWith('[vout]'));
      expect(req.audioFilterComplex, isNotEmpty);
      expect(req.audioFilterComplex, endsWith('[aout]'));
      final firstOut = req.outputPath;
      final firstFingerprint = req.fingerprint;
      final project = Map<String, dynamic>.from(s.toProjectJson());
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      final savedIn = s.inPointUs;
      final savedOut = s.outPointUs;
      // ADR 0581: in/out marks round-trip with project JSON (still ≠ cold OS).
      expect(savedIn, isNotNull);
      expect(savedOut, isNotNull);
      expect(project['inPointUs'], savedIn);
      expect(project['outPointUs'], savedOut);
      s.dispose();

      // Same OS process / testWidgets binding restore — not cold OS relaunch.
      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(project), isTrue);
      expect(
        (reopened.clips.map((c) => c.id).toList()..sort()),
        clipIds,
      );
      expect(reopened.inPointUs, savedIn);
      expect(reopened.outPointUs, savedOut);

      final reCap = CapturingRenderExecutor();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await pumpShell(
        t,
        reopened,
        renderExecutor: reCap,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth4-reexport',
      );
      expect(reopened.clips.length, clipIds.length);
      expect(reopened.inPointUs, savedIn);
      expect(reopened.outPointUs, savedOut);
      await bakeEnqueueRun(t, reCap);
      expect(reCap.lastRequest, isNotNull);
      expect(reCap.lastRequest!.outputPath, isNot(equals(firstOut)));
      expect(reCap.lastRequest!.inputs, isNotEmpty);
      expect(reCap.lastRequest!.fingerprint, isNotEmpty);
      // Fingerprint may match content; output path must differ by directory.
      expect(
        reCap.lastRequest!.outputPath,
        contains('/tmp/studio-p40-ui-depth4-reexport'),
      );
      expect(firstFingerprint, isNotEmpty);
    },
  );

  testWidgets(
    'depth4: cross-tab silence→cleanup→color match→bake with filter asserts',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-depth4-chain');
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth4-chain',
      );

      await click(t, 'media-insert');
      await click(t, 'pro-tab-动态字幕');
      await click(t, 'p6-silence-detect');
      expect(s.professional.silenceNote, isNotNull);

      await click(t, 'pro-tab-混音');
      await click(t, 'p20-cleanup-plan');
      expect(s.professional.cleanupPlan, isNotNull);
      expect(s.professional.cleanupPlan!.filterGraph, contains('highpass'));

      await click(t, 'pro-tab-调色');
      await click(t, 'p11-color-cst-displayP3');
      await click(t, 'p11-color-match-strength-50');
      await click(t, 'p11-color-match-run');
      expect(s.professional.colorMatchNote, isNotNull);

      await bakeEnqueueRun(t, capturing);
      final req = capturing.lastRequest!;
      expect(req.inputs.length, greaterThanOrEqualTo(1));
      expect(req.videoFilterComplex, contains('smartblur='));
      expect(req.audioFilterComplex, contains('dynaudnorm='));
      expect(req.preset, exchange.ExportPreset.h264);
    },
  );

  testWidgets(
    'depth4: leftover plan-tap titles still single-button (no inflate); visible results only',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      await pumpShell(t, s);

      // Health / review sit in media rail — plan then Text results only.
      await click(t, 'p20-health-plan');
      expect(s.professional.healthReport, isNotNull);
      expect(find.byKey(const Key('p20-health-score')), findsOneWidget);
      expect(find.byKey(const Key('p20-health-fixes')), findsOneWidget);
      // No secondary interactive fix button in product UI.
      expect(find.byKey(const Key('p20-health-apply')), findsNothing);

      await click(t, 'p21-review-plan');
      expect(s.professional.clientReviewPacket, isNotNull);
      expect(find.byKey(const Key('p21-review-stats')), findsOneWidget);
      expect(find.byKey(const Key('p21-review-resolve')), findsNothing);

      await click(t, 'pro-render-queue');
      await click(t, 'p6-filtergraph-compile');
      expect(find.byKey(const Key('p6-filtergraph-executor')), findsWidgets);
      // Executor is Text, not a dropdown/button.
      final execFinder = find.byKey(const Key('p6-filtergraph-executor'));
      expect(t.widget(execFinder), isA<Text>());
      if (find.byKey(const Key('p9-ai-pipeline-compile')).evaluate().isNotEmpty) {
        await click(t, 'p9-ai-pipeline-compile');
      }
      if (find.byKey(const Key('p10-delivery-matrix-run')).evaluate().isNotEmpty) {
        await click(t, 'p10-delivery-matrix-run');
      }
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  test(
    'depth4: separate-process reopen after multi-edit JSON (not cold OS)',
    () async {
      final s = DesktopWorkbenchSession();
      seedMedia(s, id: 'p40-depth4-sep');
      s.selectClip('clip-v1');
      s.scrubTo(500000);
      s.splitAtPlayhead();
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      final mediaIds = s.media.map((e) => e.source.assetId).toList()..sort();
      final dir = await Directory.systemTemp.createTemp('p40-ui-depth4-sep-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final projectPath = '${dir.path}/project.json';
      File(projectPath).writeAsStringSync(jsonEncode(s.toProjectJson()));
      s.dispose();

      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final flutterBin =
          flutterRoot != null ? '$flutterRoot/bin/flutter' : 'flutter';
      final proc = await Process.run(
        flutterBin,
        [
          'test',
          'test/commercial/project_reopen_probe_harness_test.dart',
          '--plain-name',
          'reopen probe once from P40_REOPEN_JSON',
          '--reporter',
          'compact',
        ],
        workingDirectory: Directory.current.path,
        environment: {
          ...Platform.environment,
          'P40_REOPEN_JSON': projectPath,
          'P40_REOPEN_EXPECT': jsonEncode({
            'clipIds': clipIds,
            'mediaIds': mediaIds,
          }),
        },
      );
      expect(
        proc.exitCode,
        0,
        reason: 'stderr=${proc.stderr}\nstdout=${proc.stdout}',
      );
    },
    skip: !Platform.isLinux
        ? 'separate-process flutter harness is Linux-only (*_linux_test)'
        : false,
  );
}
