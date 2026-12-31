import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/project_inspector.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_monitor.dart';
import 'package:studio_editor_ui/studio_workbench_timeline.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

Widget _wrapSkin(
  Widget child, {
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
}) {
  return MaterialApp(
    themeAnimationDuration: Duration.zero,
    theme: EditingBayTokens.themeDataFor(
      skinMode: skinMode,
      accentPreset: accentPreset,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  const targetFiles = <String>[
    'lib/workbench_editing_bay_components.dart',
    'lib/studio_workbench_timeline.dart',
    'lib/studio_workbench_monitor.dart',
    'lib/project_inspector.dart',
  ];

  testWidgets(
    'T1: default darkPro renders all 4 A47 core workbench components cleanly with zero regression',
    (tester) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapSkin(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const EditingBayHonestyFrame(
                status: EditingBayStatus.info,
                child: Text('Baseline honesty status frame.'),
              ),
              const SizedBox(height: 8),
              const EditingBayMetricBar(
                label: 'Render readiness',
                value: 0.65,
                status: EditingBayStatus.ok,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 360,
                child: WorkbenchProgramMonitor(controller: controller),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 360,
                child: WorkbenchTimeline(controller: controller),
              ),
              const SizedBox(height: 8),
              const ProjectInspectorPanel(),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(EditingBayHonestyFrame), findsOneWidget);
      expect(find.byType(EditingBayMetricBar), findsOneWidget);
      expect(find.byType(WorkbenchProgramMonitor), findsOneWidget);
      expect(find.byType(WorkbenchTimeline), findsOneWidget);
      expect(find.byType(ProjectInspectorPanel), findsOneWidget);
    },
  );

  testWidgets(
    'T2: 4 M47 skin modes x 4 accent presets dynamically recolor A47 components and meet WCAG contrast',
    (tester) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final skinMode in EditingBaySkinMode.values) {
        for (final accentPreset in EditingBayAccentPreset.values) {
          final palette = EditingBayPalette.resolve(
            skinMode: skinMode,
            accentPreset: accentPreset,
          );
          final minRatio = (skinMode == EditingBaySkinMode.highContrastDark ||
                  skinMode == EditingBaySkinMode.highContrastLight)
              ? 7.0
              : 4.5;
          expect(
            WorkbenchVisualAuditor.contrastRatio(palette.textPrimary, palette.surface),
            greaterThanOrEqualTo(minRatio),
          );

          await tester.pumpWidget(
            _wrapSkin(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const EditingBayHonestyFrame(
                    status: EditingBayStatus.warn,
                    child: Text('Dynamic palette check.'),
                  ),
                  const SizedBox(height: 8),
                  const EditingBayMetricBar(
                    label: 'Metric check',
                    value: 0.5,
                    status: EditingBayStatus.error,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 360,
                    child: WorkbenchProgramMonitor(controller: controller),
                  ),
                ],
              ),
              skinMode: skinMode,
              accentPreset: accentPreset,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          final frameBox = tester.widget<DecoratedBox>(
            find
                .descendant(
                  of: find.byType(EditingBayHonestyFrame),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          final frameDeco = frameBox.decoration as BoxDecoration;
          expect(
            frameDeco.color,
            Color(palette.surfaceRaised).withValues(alpha: 0.65),
            reason:
                'EditingBayHonestyFrame must use palette.surfaceRaised for $skinMode/$accentPreset',
          );

          final progress = tester.widget<LinearProgressIndicator>(
            find.descendant(
              of: find.byType(EditingBayMetricBar),
              matching: find.byType(LinearProgressIndicator),
            ),
          );
          expect(
            progress.color,
            Color(palette.colorFor(EditingBayStatus.error)),
            reason:
                'EditingBayMetricBar must use palette.colorFor for $skinMode/$accentPreset',
          );

          final monitorMaterial = tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(WorkbenchProgramMonitor),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(
            monitorMaterial.color,
            Color(palette.canvas),
            reason:
                'WorkbenchProgramMonitor must use palette.canvas for $skinMode/$accentPreset',
          );
        }
      }
    },
  );

  testWidgets(
    'T3: lightStudio & highContrastLight across 1280x800, 390x844, 844x390 render zero overflow & zero modal dialogs',
    (tester) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const viewports = <Size>[
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ];
      const skins = <EditingBaySkinMode>[
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ];

      for (final skinMode in skins) {
        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _wrapSkin(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const EditingBayHonestyFrame(
                    status: EditingBayStatus.info,
                    child: Text('Compact responsive honesty frame.'),
                  ),
                  const SizedBox(height: 8),
                  const EditingBayMetricBar(
                    label: 'Progress',
                    value: 0.4,
                    status: EditingBayStatus.ok,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 360,
                    child: WorkbenchProgramMonitor(controller: controller),
                  ),
                  const SizedBox(height: 8),
                  const ProjectInspectorPanel(),
                ],
              ),
              skinMode: skinMode,
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or exception in $skinMode @ $size',
          );
          expect(find.byType(Dialog), findsNothing);
        }
      }
    },
  );

  test(
    'T4: all 4 A47 source files have zero residual static EditingBayTokens color constants or colorFor',
    () {
      final staticColorRe = RegExp(
        r'EditingBayTokens\.(?!cardRadius\b|minTouch\b|iconSizePanel\b|iconSize\b|sectionSpacing\b|compactPadding\b|panelPadding\b|looksLikeHighContrast\b|themeDataFor\b|darkTheme\b|lightTheme\b)[a-zA-Z0-9_]+',
      );
      for (final relPath in targetFiles) {
        final src = File(relPath).readAsStringSync();
        final codeOnly = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        final matches =
            staticColorRe.allMatches(codeOnly).map((m) => m.group(0)).toList();
        expect(
          matches,
          isEmpty,
          reason: 'Residual static EditingBayTokens color refs in $relPath: $matches',
        );
      }
    },
  );

  test(
    'T5: Web-safe & commercial redlines hold across all 4 A47 source files',
    () {
      const forbidden = <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        '剪映式',
      ];
      for (final relPath in targetFiles) {
        final src = File(relPath).readAsStringSync();
        final codeOnly = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        for (final token in forbidden) {
          expect(
            codeOnly.contains(token),
            isFalse,
            reason: 'Forbidden token "$token" found in $relPath',
          );
        }
      }
    },
  );
}
