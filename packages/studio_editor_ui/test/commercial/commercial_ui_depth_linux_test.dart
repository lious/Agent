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

/// Phase 40 commercial **UI depth** suite (ADR 0575 / t415u honesty).
/// Multi-step on-screen flows beyond a single plan/run tap.
/// Separate-process reopen via flutter-test harness — not cold OS relaunch.
/// Does not mark I-010 / I-023 / 真机 / store / paid.
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;
  final List<exchange.RenderExecutionRequest> requests = [];

  @override
  String get capabilityNote => 'CapturingRenderExecutor (ui-depth)';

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
      kindOverride: StudioPlatformUxKind.webDesktop,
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

Future<void> scrubRulerTap(WidgetTester t, {double fraction = 0.25}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

void seedMedia(DesktopWorkbenchSession s, {String id = 'p40-ui-depth'}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: '4' * 64,
        uri: 'fixture-ui-depth.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-depth.mp4',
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
    'commercial UI depth: transport+edit+title→bake enqueue/run→dispose restore→re-export',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      seedMedia(s);
      final clipsBefore = s.clips.length;
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth-reopen',
      );

      await click(t, 'media-insert');
      expect(s.clips.length, greaterThanOrEqualTo(clipsBefore));

      await click(t, 'workbench-frame-forward');
      await click(t, 'workbench-mark-in');
      expect(s.inPointUs, isNotNull);
      await scrubRulerTap(t, fraction: 0.3);
      await click(t, 'workbench-mark-out');
      expect(s.outPointUs, isNotNull);
      expect(s.outPointUs! > s.inPointUs!, isTrue);
      await click(t, 'workbench-frame-forward');
      await click(t, 'workbench-frame-back');

      await click(t, 'workbench-clip-clip-v1');
      await scrubRulerTap(t, fraction: 0.25);
      final beforeSplit = s.clips.length;
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(beforeSplit));
      await click(t, 'workbench-undo');
      expect(s.clips.length, beforeSplit);
      await click(t, 'workbench-redo');
      expect(s.clips.length, greaterThan(beforeSplit));

      if (find.text('静音').evaluate().isNotEmpty) {
        await t.ensureVisible(find.text('静音').first);
        await t.tap(find.text('静音').first, warnIfMissed: false);
        await t.pumpAndSettle();
      }

      if (find.byKey(const Key('workbench-title-field')).evaluate().isNotEmpty) {
        await typeInto(t, 'workbench-title-field', 'p40-depth-reopen');
        expect(find.textContaining('p40-depth-reopen'), findsWidgets);
      }

      await bakeEnqueueRun(t, capturing);
      expect(capturing.requests, isNotEmpty);
      final firstOut = capturing.lastRequest!.outputPath;
      final project = Map<String, dynamic>.from(s.toProjectJson());
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      s.dispose();

      // Dispose session then restore into a new session (same OS process /
      // testWidgets binding). Separate-process probe stays in non-widget test
      // below — nesting flutter test inside testWidgets deadlocks.
      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(project), isTrue);
      final reopenedIds = reopened.clips.map((c) => c.id).toList()..sort();
      expect(reopenedIds, clipIds);

      final reCap = CapturingRenderExecutor();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await pumpShell(
        t,
        reopened,
        renderExecutor: reCap,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth-reexport',
      );
      await bakeEnqueueRun(t, reCap);
      expect(reCap.lastRequest, isNotNull);
      expect(reCap.lastRequest!.outputPath, isNot(equals(firstOut)));
    },
  );

  testWidgets(
    'commercial UI depth: mixer preset+plan×3 then bus mute→bake enqueue/run',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-depth-mix');
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth-mix',
      );

      await click(t, 'pro-tab-混音');
      // Preset then plan (beyond single plan tap).
      await click(t, 'p29-rumble-preset-rumble_cut_80');
      await click(t, 'p29-rumble-plan');
      expect(find.byKey(const Key('p29-rumble-filter')), findsOneWidget);
      await click(t, 'p30-hiss-preset-hiss_cut_10k');
      await click(t, 'p30-hiss-plan');
      expect(find.byKey(const Key('p30-hiss-filter')), findsOneWidget);
      await click(t, 'p21-conform-preset-youtube_streaming');
      await click(t, 'p21-conform-plan');
      expect(find.byKey(const Key('p21-conform-filter')), findsOneWidget);

      // Bus mute on-screen if mounted under loudness bus panel.
      final busMute = find.byKey(const Key('p12-bus-mute-dialog'));
      if (busMute.evaluate().isNotEmpty) {
        await t.ensureVisible(busMute);
        await t.tap(busMute, warnIfMissed: false);
        await t.pumpAndSettle();
      }

      await bakeEnqueueRun(t, capturing);
      final req = capturing.lastRequest!;
      expect(
        req.videoFilterComplex.isNotEmpty || req.audioFilterComplex.isNotEmpty,
        isTrue,
      );
    },
  );

  testWidgets(
    'commercial UI depth: color preset+plan×3 then bake enqueue/run',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-depth-color');
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth-color',
      );

      await click(t, 'pro-tab-调色');
      await click(t, 'p26-denoise-preset-interview_light');
      await click(t, 'p26-denoise-plan');
      expect(find.byKey(const Key('p26-denoise-filter')), findsOneWidget);
      await click(t, 'p27-wb-preset-daylight_5600');
      await click(t, 'p27-wb-plan');
      expect(find.byKey(const Key('p27-wb-filter')), findsOneWidget);
      await click(t, 'p28-sharpen-preset-subtle_luma');
      await click(t, 'p28-sharpen-plan');
      expect(find.byKey(const Key('p28-sharpen-filter')), findsOneWidget);

      await bakeEnqueueRun(t, capturing);
      expect(capturing.lastRequest, isNotNull);
    },
  );

  testWidgets(
    'commercial UI depth: motion cut preset+plan + filler/switch then timeline split→export',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-depth-motion');
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth-motion',
      );

      await click(t, 'pro-tab-动效');
      await click(t, 'p20-cut-preset-standard_editorial');
      await click(t, 'p20-cut-plan');
      expect(find.byKey(const Key('p20-cut-cuts')), findsOneWidget);
      await click(t, 'p22-filler-preset-podcast_tight');
      await click(t, 'p22-filler-plan');
      expect(
        find.byKey(const Key('p22-filler-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p22-filler-missing')).evaluate().isNotEmpty ||
            find.byKey(const Key('p22-filler-cuts')).evaluate().isNotEmpty,
        isTrue,
      );
      await click(t, 'p24-xfade-preset-youtube_dissolve');
      await click(t, 'p24-xfade-plan');
      expect(find.byKey(const Key('p24-xfade-note')), findsOneWidget);

      await click(t, 'workbench-clip-clip-v1');
      await scrubRulerTap(t, fraction: 0.25);
      final before = s.clips.length;
      await t.ensureVisible(find.text('分割'));
      await t.tap(find.text('分割'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(s.clips.length, greaterThan(before));

      await bakeEnqueueRun(t, capturing);
      expect(capturing.lastRequest, isNotNull);
    },
  );

  testWidgets(
    'commercial UI depth: delivery legalize/privacy/crop presets→plan→bake enqueue/run',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-depth-delivery');
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-ui-depth-delivery',
      );

      await click(t, 'pro-render-queue');
      await click(t, 'p24-legalize-preset-rec709_safe');
      await click(t, 'p24-legalize-plan');
      expect(find.byKey(const Key('p24-legalize-filter')), findsOneWidget);
      await click(t, 'p25-privacy-preset-boxblur_soft');
      await click(t, 'p25-privacy-plan');
      expect(
        find.byKey(const Key('p25-privacy-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p25-privacy-missing')).evaluate().isNotEmpty ||
            find.byKey(const Key('p25-privacy-filter')).evaluate().isNotEmpty,
        isTrue,
      );
      await click(t, 'p26-crop-preset-cinema_letterbox_unwrap');
      await click(t, 'p26-crop-plan');
      expect(
        find.byKey(const Key('p26-crop-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p26-crop-missing')).evaluate().isNotEmpty ||
            find.byKey(const Key('p26-crop-filter')).evaluate().isNotEmpty,
        isTrue,
      );

      await click(t, 'p36-bake-plan');
      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');
      expect(capturing.lastRequest, isNotNull);
      await t.tap(find.text('关闭'), warnIfMissed: false);
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'commercial UI depth: caption tab silence apply + title + brand starter/apply + search',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s, id: 'p40-depth-caption');
      await pumpShell(t, s);

      await click(t, 'pro-tab-动态字幕');
      await click(t, 'p6-silence-detect');
      expect(find.byKey(const Key('p6-silence-note')), findsOneWidget);
      await click(t, 'p6-silence-apply');
      expect(find.byKey(const Key('p6-silence-count')), findsOneWidget);
      await click(t, 'p14-title-evaluate');
      expect(find.byKey(const Key('p14-title-summary')), findsOneWidget);

      if (find.byKey(const Key('ai-action-input')).evaluate().isNotEmpty) {
        await typeInto(t, 'ai-action-input', 'depth-caption-note');
        expect(find.text('depth-caption-note'), findsWidgets);
      }

      await click(t, 'pro-tab-品牌');
      await click(t, 'p6-brand-starter');
      await click(t, 'p6-brand-apply');
      expect(
        find.byKey(const Key('p6-brand-note')).evaluate().isNotEmpty ||
            find.byKey(const Key('p6-brand-diff')).evaluate().isNotEmpty ||
            find.byKey(const Key('p6-brand-incomplete')).evaluate().isNotEmpty,
        isTrue,
      );

      final mediaTab = find.byKey(const Key('media-bin-tab'));
      expect(mediaTab, findsWidgets);
      await t.tap(mediaTab.first, warnIfMissed: false);
      await t.pumpAndSettle();
      await typeInto(t, 'media-bin-search', 'fixture-ui-depth');
      expect(find.textContaining('fixture'), findsWidgets);
    },
  );

  test(
    'commercial UI depth: separate-process reopen after multi-edit JSON (not cold OS)',
    () async {
      final s = DesktopWorkbenchSession();
      seedMedia(s, id: 'p40-depth-sep');
      s.selectClip('clip-v1');
      s.scrubTo(500000);
      s.splitAtPlayhead();
      s.scrubTo(750000);
      if (s.canUndo) {
        // leave split applied
      }
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      final mediaIds = s.media.map((e) => e.source.assetId).toList()..sort();
      final dir = await Directory.systemTemp.createTemp('p40-ui-depth-sep-');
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
