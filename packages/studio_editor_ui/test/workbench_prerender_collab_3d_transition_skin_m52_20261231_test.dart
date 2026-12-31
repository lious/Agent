import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/live_transition_preview.dart';
import 'package:studio_editor_ui/nerf_3dgs_l1_inspection_panel.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

ProjectDocument _emptyProject() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'test'),
  projectId: 'm52-project',
  title: 'M52',
);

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

void main() {
  setUp(() {
    WorkbenchThemeStore.resetForTest();
  });

  tearDown(() {
    WorkbenchThemeStore.resetForTest();
  });

  group(
    'Slice M52: SmartPreRenderStatusBar Empty-State Fix + 3 Panels Dynamic Skin',
    () {
      testWidgets(
        'T1: SmartPreRenderStatusBar shows both empty-state hint & valid/stale counters/icons in empty session',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final themeController = EditingBayThemeController();
          addTearDown(themeController.dispose);
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: ListenableBuilder(
                listenable: session,
                builder: (_, _) => SmartPreRenderStatusBar(session: session),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Empty session: empty-state hint AND valid/stale counters/icons all present
          expect(
            find.byKey(const Key('smart-prerender-empty-state')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('smart-prerender-valid-count')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('smart-prerender-stale-count')),
            findsOneWidget,
          );
          expect(find.byIcon(Icons.bolt), findsOneWidget);
          expect(find.byIcon(Icons.warning_amber), findsOneWidget);

          // After seeding segments: empty-state hint disappears while counters stay
          session.seedDemoPreRenderSegments();
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('smart-prerender-empty-state')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('smart-prerender-valid-count')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('smart-prerender-stale-count')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'T2: CollabEditPanel, Nerf3dgsL1InspectionPanel & LiveTransitionPreview track 4 skins + accent live',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final themeController = EditingBayThemeController();
          addTearDown(themeController.dispose);

          final port = MemoryProjectCommandPort(_emptyProject());
          final collab = EditorCollabEditController(
            port: ProjectCommandCollabPort(port),
            deviceId: 'linux-desktop',
            deviceLabel: 'Linux desktop',
          );
          addTearDown(collab.dispose);

          final workbench = StudioWorkbenchController();
          addTearDown(workbench.dispose);

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CollabEditPanel(controller: collab, persisted: true),
                  const Nerf3dgsL1InspectionPanel(),
                  LiveTransitionPreviewControls(controller: workbench),
                  SizedBox(
                    height: 120,
                    child: LiveTransitionPreviewCanvas(
                      technique: 'dissolve',
                      progress: 0.5,
                    ),
                  ),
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

            for (final entry in <(String, Finder)>[
              ('CollabEditPanel', find.byType(CollabEditPanel)),
              (
                'Nerf3dgsL1InspectionPanel',
                find.byType(Nerf3dgsL1InspectionPanel),
              ),
              (
                'LiveTransitionPreviewControls',
                find.byType(LiveTransitionPreviewControls),
              ),
            ]) {
              final surfaces = _collectSurfaceColors(tester, entry.$2);
              final texts = _collectTextColors(tester, entry.$2);
              expect(
                surfaces.contains(palette.surfaceColor) ||
                    surfaces.contains(palette.surfaceRaisedColor),
                isTrue,
                reason: '${entry.$1} must reflect ${mode.name} surfaceColor',
              );
              expect(
                texts.contains(palette.textPrimaryColor),
                isTrue,
                reason:
                    '${entry.$1} must reflect ${mode.name} textPrimaryColor',
              );
            }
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
          final port = MemoryProjectCommandPort(_emptyProject());
          final collab = EditorCollabEditController(
            port: ProjectCommandCollabPort(port),
            deviceId: 'linux-desktop',
            deviceLabel: 'Linux desktop',
          );
          addTearDown(collab.dispose);
          final workbench = StudioWorkbenchController();
          addTearDown(workbench.dispose);
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SmartPreRenderStatusBar(session: session),
                  CollabEditPanel(controller: collab, persisted: true),
                  const Nerf3dgsL1InspectionPanel(),
                  LiveTransitionPreviewControls(controller: workbench),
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
            );
            expect(
              WorkbenchVisualAuditor.contrastRatio(p.textSecondary, p.surface),
              greaterThanOrEqualTo(entry.$2),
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
          final port = MemoryProjectCommandPort(_emptyProject());
          final collab = EditorCollabEditController(
            port: ProjectCommandCollabPort(port),
            deviceId: 'linux-desktop',
            deviceLabel: 'Linux desktop',
          );
          addTearDown(collab.dispose);
          final workbench = StudioWorkbenchController();
          addTearDown(workbench.dispose);
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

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
                    SmartPreRenderStatusBar(session: session),
                    CollabEditPanel(controller: collab, persisted: true),
                    const Nerf3dgsL1InspectionPanel(),
                    LiveTransitionPreviewControls(controller: workbench),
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
        'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 M52 files',
        () {
          const files = <String>[
            'lib/proxy_prerender_workbench_bar.dart',
            'lib/collab_edit_panel.dart',
            'lib/nerf_3dgs_l1_inspection_panel.dart',
            'lib/live_transition_preview.dart',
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
              staticColorPattern
                  .allMatches(src)
                  .map((m) => m.group(0))
                  .toList(),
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
    },
  );
}
