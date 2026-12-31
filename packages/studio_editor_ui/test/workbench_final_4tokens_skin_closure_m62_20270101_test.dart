import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_dip_to_color_controls.dart';
import 'package:studio_editor_ui/inspector_iris_wipe_controls.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _wrap({
  required EditingBayThemeController themeController,
  required Widget child,
  Size viewport = const Size(1280, 800),
}) {
  return ListenableBuilder(
    listenable: themeController,
    builder: (context, _) => MaterialApp(
      theme: themeController.themeData,
      themeAnimationDuration: Duration.zero,
      home: MediaQuery(
        data: MediaQueryData(size: viewport),
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: SizedBox(width: viewport.width - 24, child: child),
          ),
        ),
      ),
    ),
  );
}

Widget _buildAll({
  required DesktopWorkbenchSession session,
  required ProfessionalWorkbenchController controller,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InspectorDipToColorTransitionControls(controller: controller),
      const SizedBox(height: 8),
      InspectorIrisWipeTransitionControls(controller: controller),
      const SizedBox(height: 8),
      SizedBox(
        height: 220,
        child: ProTimelineEditor(session: session),
      ),
    ],
  );
}

void main() {
  const targetFiles = <String>[
    'lib/inspector_dip_to_color_controls.dart',
    'lib/inspector_iris_wipe_controls.dart',
    'lib/media_bin_panel.dart',
    'lib/pointer_timeline.dart',
    'lib/pro_timeline_editor.dart',
  ];

  group('Slice M62: Final 4 Tokens 100% Dynamic Skin Closure', () {
    testWidgets('T1: default darkPro renders all target controls cleanly', (
      tester,
    ) async {
      final session = DesktopWorkbenchSession();
      session.selectClip(session.clips.first.id);
      final pro = ProfessionalWorkbenchController(session);
      final theme = EditingBayThemeController();
      addTearDown(theme.dispose);

      await tester.pumpWidget(
        _wrap(
          themeController: theme,
          child: _buildAll(session: session, controller: pro),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(InspectorDipToColorTransitionControls), findsOneWidget);
      expect(find.byType(InspectorIrisWipeTransitionControls), findsOneWidget);
      expect(find.byType(ProTimelineEditor), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'T2: 4 skins x 4 accents dynamically resolve palette & WCAG AA/AAA contrast',
      (tester) async {
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final pro = ProfessionalWorkbenchController(session);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrap(
            themeController: theme,
            child: _buildAll(session: session, controller: pro),
          ),
        );
        await tester.pumpAndSettle();

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            theme.setSkinMode(skin);
            theme.setAccentPreset(accent);
            await tester.pumpAndSettle();

            final palette = theme.palette;
            final minRatio =
                skin == EditingBaySkinMode.highContrastDark ||
                    skin == EditingBaySkinMode.highContrastLight
                ? 7.0
                : 4.5;
            expect(
              _contrastRatio(
                Color(palette.textPrimary),
                Color(palette.surface),
              ),
              greaterThanOrEqualTo(minRatio),
            );
            expect(
              EditingBayPalette.of(
                tester.element(find.byType(ProTimelineEditor)),
              ).focusRing,
              palette.focusRing,
            );
          }
        }
      },
    );

    testWidgets(
      'T3: lightStudio and highContrastLight render zero overflow across 3 viewports',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        final skins = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];

        for (final skin in skins) {
          for (final vp in viewports) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final session = DesktopWorkbenchSession();
            session.selectClip(session.clips.first.id);
            final pro = ProfessionalWorkbenchController(session);
            final theme = EditingBayThemeController(
              initial: EditingBayThemePreferences(
                skinMode: skin,
                accentPreset: EditingBayAccentPreset.amber,
              ),
            );
            addTearDown(theme.dispose);

            await tester.pumpWidget(
              _wrap(
                themeController: theme,
                viewport: vp,
                child: _buildAll(session: session, controller: pro),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test(
      'T4: multiline whole-package scan confirms 0 residual static EditingBayTokens color constants across ALL active studio_editor_ui/lib files',
      () {
        final staticColorPattern = RegExp(
          r'EditingBayTokens\s*\.\s*(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|disabled|statusOk|statusWarn|statusError|statusInfo|focusRing)\b',
          multiLine: true,
        );
        const excludedFiles = <String>{
          'workbench_editing_bay_theme.dart',
          'workbench_visual_language.dart',
          'caption_source_range_crop_panel.dart',
        };
        final libDir = Directory('lib');
        final dartFiles = libDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
        expect(dartFiles, isNotEmpty);

        final violations = <String>[];
        for (final file in dartFiles) {
          final base = file.uri.pathSegments.last;
          if (excludedFiles.contains(base)) continue;
          final codeOnly = file
              .readAsLinesSync()
              .where((line) => !line.trimLeft().startsWith('//'))
              .join('\n');
          for (final m in staticColorPattern.allMatches(codeOnly)) {
            violations.add('$base: ${m.group(0)!.replaceAll(RegExp(r"\s+"), "")}');
          }
        }
        expect(
          violations,
          isEmpty,
          reason:
              'Active studio_editor_ui/lib files still contain static EditingBayTokens color constants: $violations',
        );
      },
    );

    test('T5: Web-safe & commercial redlines hold across all 4 M62 files', () {
      final banned = <RegExp>[
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r"import\s+[']dart:io[']"),
        RegExp(r"import\s+[']dart:ffi[']"),
        RegExp(r"import\s+[']dart:isolate[']"),
        RegExp(r"import\s+[']dart:html[']"),
        RegExp(r'\bshowDialog\s*\('),
        RegExp(r'\bAlertDialog\s*\('),
        RegExp(r'\bSimpleDialog\s*\('),
        RegExp(r'\bshowModalBottomSheet\s*\('),
        RegExp(r'剪映式'),
      ];
      for (final rel in targetFiles) {
        final content = File(rel).readAsStringSync();
        for (final pat in banned) {
          expect(
            pat.hasMatch(content),
            isFalse,
            reason: '$rel matched banned pattern ${pat.pattern}',
          );
        }
      }
    });
  });
}
