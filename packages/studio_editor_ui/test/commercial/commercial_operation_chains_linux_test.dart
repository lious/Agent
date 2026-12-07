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

/// Phase 40 commercial L0/L2 operation chains (Linux workbench).
/// Captures execute requests without pretending to encode (Web still blocked).
final class CapturingRenderExecutor implements exchange.RenderJobExecutor {
  exchange.RenderExecutionRequest? lastRequest;

  @override
  String get capabilityNote => 'CapturingRenderExecutor (commercial)';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    lastRequest = request;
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
  await t.tap(f);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> expectKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  expect(f, findsOneWidget, reason: 'missing commercial surface $key');
}

void seedExportMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-media',
        sourceHash: 'b' * 64,
        uri: 'fixture-p40.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-p40.mp4',
      type: MediaBinType.video,
    ),
  );
}

/// Title keys by navigation target (pro-tab-* or pro-render-queue).
/// Sourced from phase40-commercial-coverage-matrix.json v2 + shell hosts.
const tabTitles = <String, List<String>>{
  'pro-tab-动效': [
    'p6-reframe-title',
    'p8-matting-title',
    'p9-scene-cut-title',
    'p13-mask-title',
    'p13-kf-title',
    'p15-cam-title',
    'p16-thumb-title',
    'p17-graphic-title',
    'p18-stab-title',
    'p19-hl-title',
    'p20-cut-title',
    'p21-broll-title',
    'p22-filler-title',
    'p23-switch-title',
    'p24-xfade-title',
    'p24-handle-title',
    'p25-fit-title',
    'p26-deint-title',
    'p27-fade-title',
    'p28-hold-title',
    'p29-deskew-title',
    'p30-expand-title',
    'p31-keystone-title',
    'p32-ivtc-title',
    'p33-shear-title',
    'p34-dblur-title',
    'p35-smartblur-title',
  ],
  'pro-tab-调色': [
    'p11-color-cst-title',
    'p14-grade-title',
    'p15-look-title',
    'p16-lut-title',
    'p17-batch-title',
    'p25-deflicker-title',
    'p26-denoise-title',
    'p27-wb-title',
    'p28-sharpen-title',
    'p29-deband-title',
    'p30-deblock-title',
    'p31-colorspace-title',
    'p32-chromanr-title',
    'p33-chromashift-title',
    'p34-exposure-title',
    'p35-colorhold-title',
  ],
  'pro-tab-混音': [
    'p6-loudness-title',
    'p8-voice-title',
    'p10-beat-sync-title',
    'p12-loudness-title',
    'p13-fx-title',
    'p15-duck-title',
    'p16-beat-title',
    'p17-stem-title',
    'p18-jump-title',
    'p19-sync-title',
    'p20-cleanup-title',
    'p21-conform-title',
    'p22-room-title',
    'p23-dub-title',
    'p24-join-title',
    'p25-declick-title',
    'p26-adeclip-title',
    'p27-afade-title',
    'p28-avd-title',
    'p29-rumble-title',
    'p30-hiss-title',
    'p31-hum-title',
    'p32-emphasis-title',
    'p33-extrastereo-title',
    'p34-dynaudnorm-title',
    'p35-apad-title',
  ],
  'pro-tab-动态字幕': [
    'p6-roughcut-title',
    'p8-caption-ai-title',
    'p9-caption-translate-title',
    'p11-caption-qa-title',
    'p14-title-title',
    'p15-sub-title',
    'p16-brand-title',
    'p22-caption-title',
    'p23-bumper-title',
  ],
  'pro-tab-品牌': ['p6-brand-title'],
  'pro-render-queue': [
    'p6-filtergraph-title',
    'p9-ai-pipeline-title',
    'p10-delivery-matrix-title',
    'p10-project-archive-title',
    'p11-hw-codec-title',
    'p12-roundtrip-title',
    'p13-recovery-title',
    'p18-qc-title',
    'p18-publish-title',
    'p19-budget-title',
    'p20-matrix-title',
    'p21-look-title',
    'p22-chroma-title',
    'p23-chapter-title',
    'p24-legalize-title',
    'p25-privacy-title',
    'p26-crop-title',
    'p27-wm-title',
    'p28-orient-title',
    'p29-flip-title',
    'p30-photosens-title',
    'p31-delogo-title',
    'p32-fillborders-title',
    'p33-scale-title',
    'p34-crop-title',
    'p35-tpad-title',
    'p36-bake-title',
  ],
};

const shellMediaPaneTitles = <String>[
  'p17-relink-title',
  'p19-proxy-title',
  'p20-health-title',
  'p21-review-title',
];

const alwaysOnInspectorTitles = <String>[
  'p12-multicam-title',
  'p12-compound-title',
  'p14-retime-title',
  'p14-review-title',
];

void main() {
  testWidgets('commercial L0: every phase title reachable by tab or shell host', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    final seen = <String>{};
    for (final entry in tabTitles.entries) {
      await click(t, entry.key);
      for (final key in entry.value) {
        await expectKey(t, key);
        seen.add(key);
      }
      if (entry.key == 'pro-render-queue') {
        // Close dialog before next tab.
        await t.tap(find.text('关闭'));
        await t.pumpAndSettle();
      }
    }

    for (final key in shellMediaPaneTitles) {
      await expectKey(t, key);
      seen.add(key);
    }
    for (final key in alwaysOnInspectorTitles) {
      await expectKey(t, key);
      seen.add(key);
    }

    expect(seen.length, 114, reason: 'commercial matrix expects 114 phase titles');
  });

  testWidgets(
    'commercial L2: seed→bake plan→enqueue→execute carries filters (CHAIN-finisher-bake-export)',
    (t) async {
      final capturing = CapturingRenderExecutor();
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedExportMedia(s);
      await pumpShell(
        t,
        s,
        renderExecutor: capturing,
        renderOutputDirectory: '/tmp/studio-p40-commercial-renders',
      );

      await click(t, 'pro-render-queue');
      await expectKey(t, 'p36-bake-title');
      await click(t, 'p36-bake-plan');
      final c = s.professional;
      expect(c.finisherBakeVideoFilterGraph, isNotEmpty);
      expect(c.finisherBakeAudioFilterGraph, isNotEmpty);

      await click(t, 'pro-queue-enqueue-h264');
      await click(t, 'pro-queue-run');

      final req = capturing.lastRequest;
      expect(req, isNotNull);
      expect(req!.inputs, isNotEmpty, reason: 'CHAIN bake must bind real inputs');
      expect(req.fingerprint, isNotEmpty);
      expect(req.outputPath, isNotEmpty);
      expect(req.preset, exchange.ExportPreset.h264);
      expect(req.videoFilterComplex, contains('smartblur='));
      expect(req.videoFilterComplex, endsWith('[vout]'));
      expect(req.audioFilterComplex, contains('dynaudnorm='));
      expect(req.audioFilterComplex, endsWith('[aout]'));
    },
  );

  testWidgets(
    'commercial L2: caption tab plan + mixer cleanup plan (cross-tab operations)',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);

      await click(t, 'pro-tab-动态字幕');
      await expectKey(t, 'p6-roughcut-title');
      await click(t, 'p6-silence-detect');
      expect(s.professional.silenceNote, isNotNull);

      await click(t, 'pro-tab-混音');
      await expectKey(t, 'p20-cleanup-title');
      await click(t, 'p20-cleanup-plan');
      expect(s.professional.cleanupPlan, isNotNull);
      expect(s.professional.cleanupPlan!.filterGraph, contains('highpass'));
    },
  );

  test('commercial coverage matrix JSON lists 114 features and launch gaps', () {
    final candidates = [
      File('tools/3platform/phase40-commercial-coverage-matrix.json'),
      File('../../tools/3platform/phase40-commercial-coverage-matrix.json'),
      File(
        '/workspace/agent-foundation-20261125/tools/3platform/phase40-commercial-coverage-matrix.json',
      ),
    ];
    final file = candidates.firstWhere(
      (f) => f.existsSync(),
      orElse: () => candidates.last,
    );
    expect(file.existsSync(), isTrue);
    final matrix = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(matrix['schema'], 'studio.phase40.commercialCoverageMatrix.v2');
    expect(matrix['phaseFeatureCount'], 114);
    expect((matrix['phaseFeatures'] as List).length, 114);
    expect((matrix['officialGaps'] as List), isNotEmpty);
    expect((matrix['operationChains'] as List).length, greaterThanOrEqualTo(6));
    final policy = matrix['acceptancePolicy'] as Map<String, dynamic>;
    expect(policy['markI010Complete'], isFalse);
    expect(policy['markI023Complete'], isFalse);
  });
}
