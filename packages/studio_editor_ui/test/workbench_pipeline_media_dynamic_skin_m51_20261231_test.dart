import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

Widget _themedHost({
  required EditingBayThemeController controller,
  required Widget child,
  Size viewport = const Size(1280, 800),
}) {
  return WorkbenchThemeHost(
    controller: controller,
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) => MaterialApp(
        theme: controller.themeData,
        home: MediaQuery(
          data: MediaQueryData(size: viewport),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

Set<Color> _collectSurfaceColors(WidgetTester tester, Finder root) {
  final colors = <Color>{};
  for (final element in find
      .descendant(of: root, matching: find.byType(Material))
      .evaluate()) {
    final m = element.widget as Material;
    if (m.color != null && m.color != Colors.transparent) {
      colors.add(m.color!);
    }
  }
  for (final element in find
      .descendant(of: root, matching: find.byType(Container))
      .evaluate()) {
    final c = element.widget as Container;
    if (c.color != null && c.color != Colors.transparent) {
      colors.add(c.color!);
    }
    final dec = c.decoration;
    if (dec is BoxDecoration &&
        dec.color != null &&
        dec.color != Colors.transparent) {
      colors.add(dec.color!);
    }
  }
  for (final element in find
      .descendant(of: root, matching: find.byType(DecoratedBox))
      .evaluate()) {
    final d = element.widget as DecoratedBox;
    final dec = d.decoration;
    if (dec is BoxDecoration &&
        dec.color != null &&
        dec.color != Colors.transparent) {
      colors.add(dec.color!);
    }
  }
  return colors;
}

Set<Color> _collectTextColors(WidgetTester tester, Finder root) {
  final colors = <Color>{};
  for (final element in find
      .descendant(of: root, matching: find.byType(Text))
      .evaluate()) {
    final t = element.widget as Text;
    final c = t.style?.color;
    if (c != null) colors.add(c);
  }
  return colors;
}

DesktopWorkbenchSession _buildOfflineSession() {
  final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-m51');
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'm51-asset-1',
        sourceHash:
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        uri: '/sandbox/missing/clip_a.mp4',
        durationUs: 2000000,
        sampleRate: 48000,
        channels: 2,
      ),
      name: 'clip_a.mp4',
      type: MediaBinType.video,
      offline: true,
    ),
  );
  return session;
}

void main() {
  final t0 = DateTime.utc(2026, 12, 31, 14, 0, 0);

  setUp(() {
    WorkbenchThemeStore.resetForTest();
  });

  tearDown(() {
    WorkbenchThemeStore.resetForTest();
  });

  group('Slice M51: Workbench Pipeline & Media Panels M47 Dynamic Skin', () {
    testWidgets(
      'T1: BackgroundTaskPipelinePanel & OfflineMediaRelinkPanel track 4 skins + accent presets live',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        final session = _buildOfflineSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        session.backgroundSchedulerClock = () => t0;
        session.refreshBackgroundSchedulerStatus();
        controller.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'm51-job-1',
            fingerprint: 'm51-fp-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.highResProxy,
            targetClipId: 'clip-1',
            estimatedBytes: 2048,
            createdAt: t0,
          ),
        );

        await tester.pumpWidget(
          _themedHost(
            controller: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 360,
                  child: BackgroundTaskPipelinePanel(controller: controller),
                ),
                OfflineMediaRelinkPanel(session: session),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final mode in EditingBaySkinMode.values) {
          themeController.setSkinMode(mode);
          themeController.setAccentPreset(EditingBayAccentPreset.emerald);
          await tester.pumpAndSettle();
          final palette = themeController.palette;

          final bgSurfaces = _collectSurfaceColors(
            tester,
            find.byType(BackgroundTaskPipelinePanel),
          );
          final bgTexts = _collectTextColors(
            tester,
            find.byType(BackgroundTaskPipelinePanel),
          );
          expect(
            bgSurfaces.contains(palette.surfaceColor) ||
                bgSurfaces.contains(palette.surfaceRaisedColor),
            isTrue,
            reason:
                'BackgroundTaskPipelinePanel must reflect ${mode.name} surfaceColor',
          );
          expect(
            bgTexts.contains(palette.textPrimaryColor),
            isTrue,
            reason:
                'BackgroundTaskPipelinePanel must reflect ${mode.name} textPrimaryColor',
          );

          final relinkSurfaces = _collectSurfaceColors(
            tester,
            find.byType(OfflineMediaRelinkPanel),
          );
          final relinkTexts = _collectTextColors(
            tester,
            find.byType(OfflineMediaRelinkPanel),
          );
          expect(
            relinkSurfaces.contains(palette.surfaceColor) ||
                relinkSurfaces.contains(palette.surfaceRaisedColor),
            isTrue,
            reason:
                'OfflineMediaRelinkPanel must reflect ${mode.name} surfaceColor',
          );
          expect(
            relinkTexts.contains(palette.textPrimaryColor),
            isTrue,
            reason:
                'OfflineMediaRelinkPanel must reflect ${mode.name} textPrimaryColor',
          );
        }

        themeController.setSkinMode(EditingBaySkinMode.lightStudio);
        themeController.setAccentPreset(EditingBayAccentPreset.amber);
        await tester.pumpAndSettle();
        expect(
          themeController.palette.accent,
          EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.lightStudio,
            accentPreset: EditingBayAccentPreset.amber,
          ).accent,
        );
      },
    );

    testWidgets(
      'T2: HwCodecDiagnosticsPanel & Proxy/Prerender/Idle bars track 4 skins + accent presets live',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        final hwController = EditorHwCodecController(
          probe: const SimulatedHwCodecProbeDelegate(gplTainted: true),
        );
        addTearDown(hwController.dispose);

        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-m51b');
        addTearDown(session.dispose);
        session.backgroundSchedulerClock = () => t0;
        session.refreshBackgroundSchedulerStatus();

        await tester.pumpWidget(
          _themedHost(
            controller: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HwCodecDiagnosticsPanel(controller: hwController),
                PreferProxyPreviewSwitch(session: session),
                SmartPreRenderStatusBar(session: session),
                BackgroundIdleSchedulerStatusBar(session: session),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('hw-codec-diagnostics-panel')));
        await tester.pumpAndSettle();

        for (final mode in EditingBaySkinMode.values) {
          themeController.setSkinMode(mode);
          themeController.setAccentPreset(EditingBayAccentPreset.coral);
          await tester.pumpAndSettle();
          final palette = themeController.palette;

          final hwSurfaces = _collectSurfaceColors(
            tester,
            find.byType(HwCodecDiagnosticsPanel),
          );
          final hwTexts = _collectTextColors(
            tester,
            find.byType(HwCodecDiagnosticsPanel),
          );
          expect(
            hwSurfaces.contains(palette.surfaceColor) ||
                hwSurfaces.contains(palette.surfaceRaisedColor),
            isTrue,
            reason:
                'HwCodecDiagnosticsPanel must reflect ${mode.name} surfaceColor',
          );
          expect(
            hwTexts.contains(palette.textPrimaryColor),
            isTrue,
            reason:
                'HwCodecDiagnosticsPanel must reflect ${mode.name} textPrimaryColor',
          );

          final barSurfaces = <Color>{
            ..._collectSurfaceColors(
              tester,
              find.byType(PreferProxyPreviewSwitch),
            ),
            ..._collectSurfaceColors(
              tester,
              find.byType(SmartPreRenderStatusBar),
            ),
            ..._collectSurfaceColors(
              tester,
              find.byType(BackgroundIdleSchedulerStatusBar),
            ),
          };
          final barTexts = <Color>{
            ..._collectTextColors(
              tester,
              find.byType(PreferProxyPreviewSwitch),
            ),
            ..._collectTextColors(tester, find.byType(SmartPreRenderStatusBar)),
            ..._collectTextColors(
              tester,
              find.byType(BackgroundIdleSchedulerStatusBar),
            ),
          };
          expect(
            barSurfaces.contains(palette.surfaceColor) ||
                barSurfaces.contains(palette.surfaceRaisedColor),
            isTrue,
            reason:
                'Proxy/Prerender/Idle bars must reflect ${mode.name} surfaceColor',
          );
          expect(
            barTexts.contains(palette.textPrimaryColor),
            isTrue,
            reason:
                'Proxy/Prerender/Idle bars must reflect ${mode.name} textPrimaryColor',
          );
        }
      },
    );

    testWidgets(
      'T3: lightStudio >= 4.5:1 AA & highContrastLight >= 7.0:1 AAA real contrast with zero darkPro residuals',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        final session = _buildOfflineSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final hwController = EditorHwCodecController(
          probe: const SimulatedHwCodecProbeDelegate(gplTainted: false),
        );
        addTearDown(hwController.dispose);

        await tester.pumpWidget(
          _themedHost(
            controller: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 300,
                  child: BackgroundTaskPipelinePanel(controller: controller),
                ),
                OfflineMediaRelinkPanel(session: session),
                HwCodecDiagnosticsPanel(controller: hwController),
                SmartPreRenderStatusBar(session: session),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final entry in <(EditingBaySkinMode, double)>[
          (EditingBaySkinMode.lightStudio, 4.5),
          (EditingBaySkinMode.highContrastLight, 7.0),
        ]) {
          themeController.setSkinMode(entry.$1);
          await tester.pumpAndSettle();
          final p = themeController.palette;
          expect(
            WorkbenchVisualAuditor.contrastRatio(p.textPrimary, p.surface),
            greaterThanOrEqualTo(entry.$2),
            reason: '${entry.$1.name} primary text on surface contrast',
          );
          expect(
            WorkbenchVisualAuditor.contrastRatio(p.textSecondary, p.surface),
            greaterThanOrEqualTo(entry.$2),
            reason: '${entry.$1.name} secondary text on surface contrast',
          );

          final allSurfaces = _collectSurfaceColors(
            tester,
            find.byType(Column).first,
          );
          final allTexts = _collectTextColors(
            tester,
            find.byType(Column).first,
          );
          expect(
            allSurfaces.contains(const Color(EditingBayTokens.surface)),
            isFalse,
            reason: 'No static darkPro surface in ${entry.$1.name}',
          );
          expect(
            allTexts.contains(const Color(EditingBayTokens.textPrimary)),
            isFalse,
            reason: 'No static darkPro textPrimary in ${entry.$1.name}',
          );
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & zero dialogs across 1280x800, 390x844, 844x390 under lightStudio',
      (tester) async {
        final themeController = EditingBayThemeController()
          ..setSkinMode(EditingBaySkinMode.lightStudio);
        addTearDown(themeController.dispose);

        final session = _buildOfflineSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final hwController = EditorHwCodecController(
          probe: const SimulatedHwCodecProbeDelegate(gplTainted: false),
        );
        addTearDown(hwController.dispose);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              viewport: size,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 320,
                    child: BackgroundTaskPipelinePanel(controller: controller),
                  ),
                  OfflineMediaRelinkPanel(session: session),
                  HwCodecDiagnosticsPanel(controller: hwController),
                  PreferProxyPreviewSwitch(session: session),
                  SmartPreRenderStatusBar(session: session),
                  BackgroundIdleSchedulerStatusBar(session: session),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Viewport $size');
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);
          expect(find.byType(BottomSheet), findsNothing);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test(
      'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 M51 files',
      () {
        const files = <String>[
          'lib/hw_codec_diagnostics_panel.dart',
          'lib/background_task_pipeline_panel.dart',
          'lib/offline_media_relink_panel.dart',
          'lib/proxy_prerender_workbench_bar.dart',
        ];
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|focusRing|disabled|statusOk|statusWarn|statusError|statusInfo|colorFor)\b',
        );
        final rawHexColor = RegExp(r'Color\(0x[0-9A-Fa-f]+\)');
        final forbidden = <String>[
          'package:flutter/material.dart',
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'showDialog(',
          'AlertDialog(',
          'SimpleDialog(',
          'showModalBottomSheet(',
          'DateTime.now(',
          'Timer.',
          '剪映式',
        ];

        for (final path in files) {
          final src = File(path).readAsStringSync();
          expect(
            staticColorPattern.allMatches(src).map((m) => m.group(0)).toList(),
            isEmpty,
            reason: '$path must have 0 residual static EditingBayTokens colors',
          );
          expect(
            rawHexColor.allMatches(src).map((m) => m.group(0)).toList(),
            isEmpty,
            reason: '$path must have 0 raw Color(0x...) literals',
          );
          for (final bad in forbidden) {
            expect(
              src.contains(bad),
              isFalse,
              reason: '$path must not contain $bad',
            );
          }
        }
      },
    );
  });
}
