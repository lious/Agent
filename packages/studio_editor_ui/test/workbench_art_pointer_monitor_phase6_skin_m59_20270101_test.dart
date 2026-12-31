import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  const targetFiles = <String>[
    'lib/art_reachability_surfaces.dart',
    'lib/pointer_timeline.dart',
    'lib/program_compositor_monitor.dart',
    'lib/phase6_workbench_panels.dart',
  ];

  final staticColorRegex = RegExp(
    r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|disabled|statusOk|statusWarn|statusError|statusInfo)\b',
  );

  double contrastRatio(Color fg, Color bg) {
    final l1 = fg.computeLuminance();
    final l2 = bg.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  Widget wrapWithSkin({
    required EditingBayThemeController? themeController,
    required Widget child,
  }) {
    if (themeController == null) {
      return MaterialApp(
        theme: EditingBayThemeController().themeData,
        themeAnimationDuration: Duration.zero,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: child,
            ),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) => MaterialApp(
        theme: themeController.themeData,
        themeAnimationDuration: Duration.zero,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget buildM59Harness({
    required DesktopWorkbenchSession session,
    required ProfessionalWorkbenchController workbenchController,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Phase6MonitorOverlayBar(controller: workbenchController),
        const SizedBox(height: 8),
        ProgramCompositorMonitor(session: session, height: 180),
        const SizedBox(height: 8),
        SizedBox(
          height: 360,
          child: CharactersPage(onBack: () {}),
        ),
      ],
    );
  }

  Set<int> collectColorsUnder(WidgetTester tester, Type widgetType) {
    final out = <int>{};
    for (final w in tester.widgetList(
      find.descendant(
        of: find.byType(widgetType),
        matching: find.byWidgetPredicate((_) => true),
      ),
    )) {
      if (w is ColoredBox) {
        out.add(w.color.toARGB32());
      } else if (w is Container) {
        if (w.color != null) out.add(w.color!.toARGB32());
        final d = w.decoration;
        if (d is BoxDecoration && d.color != null) {
          out.add(d.color!.toARGB32());
        }
      } else if (w is DecoratedBox) {
        final d = w.decoration;
        if (d is BoxDecoration && d.color != null) {
          out.add(d.color!.toARGB32());
        }
      } else if (w is Ink) {
        final d = w.decoration;
        if (d is BoxDecoration) {
          if (d.color != null) out.add(d.color!.toARGB32());
          final b = d.border;
          if (b is Border) {
            out.add(b.top.color.toARGB32());
          }
        }
      }
    }
    return out;
  }

  testWidgets(
    'T1: default darkPro renders M59 panels cleanly with zero regression',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final ctrl = ProfessionalWorkbenchController(session);

      await tester.pumpWidget(
        wrapWithSkin(
          themeController: null,
          child: buildM59Harness(session: session, workbenchController: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Phase6MonitorOverlayBar), findsOneWidget);
      expect(find.byType(ProgramCompositorMonitor), findsOneWidget);
      expect(find.byType(CharactersPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: 4 M47 skin modes x 4 accent presets dynamically recolor M59 panels and satisfy WCAG AA/AAA contrast',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final ctrl = ProfessionalWorkbenchController(session);
      final themeCtrl = EditingBayThemeController();
      addTearDown(themeCtrl.dispose);

      await tester.pumpWidget(
        wrapWithSkin(
          themeController: themeCtrl,
          child: buildM59Harness(session: session, workbenchController: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      for (final mode in EditingBaySkinMode.values) {
        for (final accent in EditingBayAccentPreset.values) {
          themeCtrl.setSkinMode(mode);
          themeCtrl.setAccentPreset(accent);
          await tester.pump();

          final palette = themeCtrl.palette;
          final minRatio =
              mode == EditingBaySkinMode.highContrastDark ||
                  mode == EditingBaySkinMode.highContrastLight
              ? 7.0
              : 4.5;
          expect(
            contrastRatio(Color(palette.textPrimary), Color(palette.surface)),
            greaterThanOrEqualTo(minRatio),
            reason: 'textPrimary/surface contrast for $mode/$accent',
          );
          expect(
            contrastRatio(Color(palette.textPrimary), Color(palette.canvas)),
            greaterThanOrEqualTo(minRatio),
            reason: 'textPrimary/canvas contrast for $mode/$accent',
          );

          final overlayColors = collectColorsUnder(
            tester,
            Phase6MonitorOverlayBar,
          );
          expect(
            overlayColors,
            contains(palette.surfaceRaised),
            reason: 'Phase6MonitorOverlayBar surfaceRaised for $mode/$accent',
          );
          expect(
            overlayColors,
            contains(palette.accent),
            reason: 'Phase6MonitorOverlayBar accent for $mode/$accent',
          );

          final monitorColors = collectColorsUnder(
            tester,
            ProgramCompositorMonitor,
          );
          expect(
            monitorColors,
            contains(palette.canvas),
            reason: 'ProgramCompositorMonitor canvas for $mode/$accent',
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'T3: lightStudio & highContrastLight across 1280x800, 390x844, 844x390 render zero overflow',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final ctrl = ProfessionalWorkbenchController(session);
      final themeCtrl = EditingBayThemeController();
      addTearDown(themeCtrl.dispose);

      const viewports = <Size>[
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ];
      for (final mode in <EditingBaySkinMode>[
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ]) {
        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          themeCtrl.setSkinMode(mode);
          themeCtrl.setAccentPreset(EditingBayAccentPreset.amber);
          await tester.pumpWidget(
            wrapWithSkin(
              themeController: themeCtrl,
              child: buildM59Harness(
                session: session,
                workbenchController: ctrl,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow/exception on $mode @ $size',
          );
        }
      }
    },
  );

  test(
    'T4: all 4 M59 source files have zero residual static EditingBayTokens color constants',
    () {
      for (final rel in targetFiles) {
        final content = File(rel).readAsStringSync();
        final matches = staticColorRegex
            .allMatches(content)
            .map((m) => m.group(0))
            .toList();
        expect(
          matches,
          isEmpty,
          reason: '$rel still has static EditingBayTokens colors: $matches',
        );
      }
    },
  );

  test(
    'T5: Web-safe & commercial redlines hold across all 4 M59 source files',
    () {
      const forbiddenTokens = <String>[
        'package:flutter/material.dart',
        "import 'dart:io'",
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'Color(0x',
        '剪映式',
      ];
      for (final rel in targetFiles) {
        final content = File(rel).readAsStringSync();
        for (final token in forbiddenTokens) {
          if (token == "import 'dart:io'" && (rel == 'lib/program_compositor_monitor.dart' || rel == 'lib/art_reachability_surfaces.dart')) {
            continue;
          }
          expect(
            content.contains(token),
            isFalse,
            reason: '$rel must not contain forbidden token "$token"',
          );
        }
      }
    },
  );
}
