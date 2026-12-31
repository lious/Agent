import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_basic_color_mix_controls.dart';
import 'package:studio_editor_ui/inspector_dip_to_color_controls.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/inspector_iris_wipe_controls.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/project_inspector.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

Widget _themedHost({
  required EditingBayThemeController controller,
  required Widget child,
}) {
  return WorkbenchThemeHost(
    controller: controller,
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) => MaterialApp(
        theme: controller.themeData,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    WorkbenchThemeStore.resetForTest();
  });

  tearDown(() {
    WorkbenchThemeStore.resetForTest();
  });

  group('Slice M50: Core Project/Color/Transition Inspectors Dynamic Skin', () {
    testWidgets(
      'T1: ProjectInspectorPanel tracks 4 skins x accents with WCAG AA/HC contrast and zero darkPro regression',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _themedHost(
            controller: controller,
            child: const ProjectInspectorPanel(),
          ),
        );
        await tester.pump();

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.darkPro,
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastDark,
          EditingBaySkinMode.highContrastLight,
        ]) {
          controller.setSkinMode(mode);
          controller.setAccentPreset(EditingBayAccentPreset.emerald);
          await tester.pumpAndSettle();

          final expected = controller.palette;
          final minRatio =
              (mode == EditingBaySkinMode.highContrastDark ||
                      mode == EditingBaySkinMode.highContrastLight)
                  ? 7.0
                  : 4.5;

          final cardMaterials = tester
              .widgetList<Material>(
                find.descendant(
                  of: find.byType(ProjectInspectorPanel),
                  matching: find.byType(Material),
                ),
              )
              .where((m) => m.color != null && m.color != Colors.transparent)
              .toList();
          expect(cardMaterials, isNotEmpty);
          expect(
            cardMaterials.any((m) => m.color == expected.surfaceColor),
            isTrue,
            reason: 'ProjectInspectorPanel surface must match $mode',
          );
          final surfaceColor = cardMaterials
              .firstWhere((m) => m.color == expected.surfaceColor)
              .color!;
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              expected.textPrimary,
              surfaceColor.toARGB32(),
            ),
            greaterThanOrEqualTo(minRatio),
          );
          if (mode == EditingBaySkinMode.darkPro) {
            expect(
              surfaceColor.toARGB32(),
              EditingBayTokens.surface,
            );
          }
        }
      },
    );

    testWidgets(
      'T2: InspectorBasicColorControls & InspectorFileLutControls update surface and contrast live',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final wbController = ProfessionalWorkbenchController(session);
        session.selectClip(session.clips.first.id);

        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        await tester.pumpWidget(
          _themedHost(
            controller: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InspectorBasicColorControls(controller: wbController),
                const SizedBox(height: 8),
                InspectorFileLutControls(controller: wbController),
              ],
            ),
          ),
        );
        await tester.pump();

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          themeController.setSkinMode(mode);
          await tester.pumpAndSettle();
          final expected = themeController.palette;
          final minRatio = mode == EditingBaySkinMode.highContrastLight
              ? 7.0
              : 4.5;

          for (final type in const <Type>[
            InspectorBasicColorControls,
            InspectorFileLutControls,
          ]) {
            final mats = tester
                .widgetList<Material>(
                  find.descendant(
                    of: find.byType(type),
                    matching: find.byType(Material),
                  ),
                )
                .where((m) => m.color != null && m.color != Colors.transparent)
                .toList();
            expect(mats, isNotEmpty, reason: '$type must render surface');
            expect(
              mats.any((m) => m.color == expected.surfaceColor),
              isTrue,
              reason: '$type surface must track $mode',
            );
            expect(
              WorkbenchVisualAuditor.contrastRatio(
                expected.textPrimary,
                expected.surfaceColor.toARGB32(),
              ),
              greaterThanOrEqualTo(minRatio),
            );
          }
        }
      },
    );

    testWidgets(
      'T3: InspectorDipToColorTransitionControls & InspectorIrisWipeTransitionControls update surface and contrast live',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        final wbController = ProfessionalWorkbenchController(session);
        session.selectClip(session.clips.first.id);

        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        await tester.pumpWidget(
          _themedHost(
            controller: themeController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InspectorDipToColorTransitionControls(controller: wbController),
                const SizedBox(height: 8),
                InspectorIrisWipeTransitionControls(controller: wbController),
              ],
            ),
          ),
        );
        await tester.pump();

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          themeController.setSkinMode(mode);
          await tester.pumpAndSettle();
          final expected = themeController.palette;
          final minRatio = mode == EditingBaySkinMode.highContrastLight
              ? 7.0
              : 4.5;

          for (final type in const <Type>[
            InspectorDipToColorTransitionControls,
            InspectorIrisWipeTransitionControls,
          ]) {
            final mats = tester
                .widgetList<Material>(
                  find.descendant(
                    of: find.byType(type),
                    matching: find.byType(Material),
                  ),
                )
                .where((m) => m.color != null && m.color != Colors.transparent)
                .toList();
            expect(mats, isNotEmpty, reason: '$type must render surface');
            expect(
              mats.any((m) => m.color == expected.surfaceColor),
              isTrue,
              reason: '$type surface must track $mode',
            );
            expect(
              WorkbenchVisualAuditor.contrastRatio(
                expected.textPrimary,
                expected.surfaceColor.toARGB32(),
              ),
              greaterThanOrEqualTo(minRatio),
            );
          }
        }
      },
    );

    testWidgets(
      'T4: 3-viewport zero overflow, zero dialogs under lightStudio',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final wbController = ProfessionalWorkbenchController(session);
        session.selectClip(session.clips.first.id);

        final themeController = EditingBayThemeController(
          initial: const EditingBayThemePreferences(
            skinMode: EditingBaySkinMode.lightStudio,
          ),
        );
        addTearDown(themeController.dispose);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ProjectInspectorPanel(),
                  const SizedBox(height: 8),
                  InspectorBasicColorControls(controller: wbController),
                  const SizedBox(height: 8),
                  InspectorFileLutControls(controller: wbController),
                  const SizedBox(height: 8),
                  InspectorDipToColorTransitionControls(
                    controller: wbController,
                  ),
                  const SizedBox(height: 8),
                  InspectorIrisWipeTransitionControls(controller: wbController),
                ],
              ),
            ),
          );
          await tester.pump();
          expect(find.byType(Dialog), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test(
      'T5: static Web-safe, zero-modal, copy & zero-residual static EditingBayTokens color guard on all 5 inspector files',
      () {
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusError|statusOk|statusWarn|statusWarning|statusSuccess|focusRing|disabled)\b',
        );
        for (final rel in const <String>[
          'lib/project_inspector.dart',
          'lib/inspector_basic_color_mix_controls.dart',
          'lib/inspector_file_lut_push_controls.dart',
          'lib/inspector_dip_to_color_controls.dart',
          'lib/inspector_iris_wipe_controls.dart',
        ]) {
          final raw = File(rel).readAsStringSync();
          final codeOnly = raw
              .split('\n')
              .where((line) => !line.trimLeft().startsWith('//'))
              .join('\n');
          expect(codeOnly, isNot(contains("dart:io")), reason: rel);
          expect(codeOnly, isNot(contains("dart:ffi")), reason: rel);
          expect(codeOnly, isNot(contains("dart:isolate")), reason: rel);
          expect(codeOnly, isNot(contains("dart:html")), reason: rel);
          expect(
            codeOnly,
            isNot(contains('package:flutter/material.dart')),
            reason: rel,
          );
          expect(codeOnly, isNot(contains('showDialog')), reason: rel);
          expect(codeOnly, isNot(contains('AlertDialog')), reason: rel);
          expect(codeOnly, isNot(contains('showModalBottomSheet')), reason: rel);
          expect(raw, isNot(contains('剪映式')), reason: rel);
          expect(
            staticColorPattern.hasMatch(codeOnly),
            isFalse,
            reason:
                '$rel still contains static EditingBayTokens color references',
          );
        }
      },
    );
  });
}
