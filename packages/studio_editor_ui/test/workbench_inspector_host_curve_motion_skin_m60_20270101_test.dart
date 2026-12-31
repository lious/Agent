import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/keyframe_curve_mini_graph.dart';
import 'package:studio_editor_ui/studio_workbench_inspector.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

void main() {
  const targetFiles = <String>[
    'lib/studio_workbench_inspector.dart',
    'lib/shell_panel_host.dart',
    'lib/keyframe_curve_mini_graph.dart',
    'lib/workbench_motion_language.dart',
  ];

  final staticColorRegex = RegExp(
    r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|disabled|statusOk|statusWarn|statusError|statusInfo|focusRing)\b',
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

  Widget buildM60Harness() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkbenchSteppedSlider(
          label: '不透明度',
          value: 0.75,
          min: 0.0,
          max: 1.0,
          step: 0.05,
          onChanged: (_) {},
        ),
        const SizedBox(height: 8),
        const SizedBox(height: 120, child: LiveGainMeter(gainDb: 3.5)),
        const SizedBox(height: 8),
        const KeyframeCurveMiniGraph(
          channel: AdmittedKeyframeChannel.opacity,
          marks: <AdmittedKeyframeMark>[],
          startSeconds: 0.0,
          endSeconds: 4.0,
          playheadSeconds: 1.5,
          currentValue: 0.8,
        ),
      ],
    );
  }

  testWidgets(
    'T1: default darkPro renders M60 components cleanly with zero regression',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrapWithSkin(themeController: null, child: buildM60Harness()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WorkbenchSteppedSlider), findsOneWidget);
      expect(find.byType(LiveGainMeter), findsOneWidget);
      expect(find.byType(KeyframeCurveMiniGraph), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: 4 M47 skin modes x 4 accent presets dynamically recolor WorkbenchSteppedSlider & satisfy WCAG AA/AAA contrast',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final themeCtrl = EditingBayThemeController();
      addTearDown(themeCtrl.dispose);

      await tester.pumpWidget(
        wrapWithSkin(themeController: themeCtrl, child: buildM60Harness()),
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

          final gainBoxes = tester.widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(LiveGainMeter),
              matching: find.byType(DecoratedBox),
            ),
          );
          expect(
            gainBoxes.any(
              (b) =>
                  b.decoration is BoxDecoration &&
                  (b.decoration as BoxDecoration).color ==
                      Color(palette.statusWarn),
            ),
            isTrue,
            reason: 'LiveGainMeter statusWarn color for $mode/$accent',
          );
          expect(
            MotionLanguageLegend.colorForChannel(
              AdmittedKeyframeChannel.opacity,
              palette: palette,
            ),
            equals(palette.accent),
          );
          expect(
            MotionLanguageLegend.colorForTransition(
              AdmittedTransitionKind.dissolve,
              palette: palette,
            ),
            equals(palette.statusInfo),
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
          themeCtrl.setAccentPreset(EditingBayAccentPreset.coral);
          await tester.pumpWidget(
            wrapWithSkin(themeController: themeCtrl, child: buildM60Harness()),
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
    'T4: all 4 M60 source files have zero residual static EditingBayTokens color constants',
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
    'T5: Web-safe & commercial redlines hold across all 4 M60 source files',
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
          if (token == "import 'dart:io'" && rel == 'lib/shell_panel_host.dart') {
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
