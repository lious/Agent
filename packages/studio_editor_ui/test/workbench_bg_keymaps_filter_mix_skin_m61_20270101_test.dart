import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/inspector_basic_color_mix_controls.dart';
import 'package:studio_editor_ui/live_filter_preview.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/sequence_background_rgba_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_prefab_assets/lut_cube.dart';

doc.ProjectDocument _emptyDoc() {
  return doc.ProjectDocument.empty(
    projectId: 'proj-m61-skin-1',
    namespace: Namespace('studio', 'local', 'test'),
    title: 'Slice M61 Skin Test',
  );
}

CubeLut _identityLut() {
  return CubeLut.parse(
    Uint8List.fromList(
      utf8.encode(
        'TITLE "M61 Identity"\n'
        'LUT_3D_SIZE 2\n'
        '0 0 0\n1 0 0\n0 1 0\n1 1 0\n'
        '0 0 1\n1 0 1\n0 1 1\n1 1 1\n',
      ),
    ),
  );
}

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

Widget _buildAllFour({
  required doc.ProjectDocument document,
  required ProfessionalWorkbenchController proController,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SequenceBackgroundRgbaStrip(
        document: document,
        onEmitOperation: (_) {},
      ),
      const SizedBox(height: 8),
      ProfessionalKeymapsInlinePanel(
        controller: proController,
        platform: DesktopInteractionPlatform.linux,
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 90,
        child: LiveFilterPreviewCanvas(
          lut: _identityLut(),
          split: 0.5,
        ),
      ),
      const SizedBox(height: 8),
      InspectorBasicTransformCropOpacityControls(
        controller: proController,
      ),
    ],
  );
}

void main() {
  const targetFiles = <String>[
    'lib/sequence_background_rgba_strip.dart',
    'lib/professional_keymaps.dart',
    'lib/live_filter_preview.dart',
    'lib/inspector_basic_color_mix_controls.dart',
  ];

  group('Slice M61: 4 Remaining Workbench Files Dynamic Skin Closure', () {
    testWidgets('T1: default darkPro renders all 4 components cleanly', (
      tester,
    ) async {
      final document = _emptyDoc();
      final session = DesktopWorkbenchSession();
      session.selectClip(session.clips.first.id);
      final pro = ProfessionalWorkbenchController(session);
      final theme = EditingBayThemeController();
      addTearDown(theme.dispose);

      await tester.pumpWidget(
        _wrap(
          themeController: theme,
          child: _buildAllFour(
            document: document,
            proController: pro,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SequenceBackgroundRgbaStrip), findsOneWidget);
      expect(find.byKey(const Key('pro-keymap-inline-panel')), findsOneWidget);
      expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
      expect(find.byKey(const Key('inspector-crop-section')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'T2: 4 skins x 4 accents dynamically update rendered palette colors & WCAG contrast',
      (tester) async {
        final document = _emptyDoc();
        final session = DesktopWorkbenchSession();
        session.selectClip(session.clips.first.id);
        final pro = ProfessionalWorkbenchController(session);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrap(
            themeController: theme,
            child: _buildAllFour(
              document: document,
              proController: pro,
            ),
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

            final keymapPanel = tester.widget<Container>(
              find.byKey(const Key('pro-keymap-inline-panel')),
            );
            final keymapDeco = keymapPanel.decoration! as BoxDecoration;
            expect(keymapDeco.color, Color(palette.surfaceRaised));

            final customPaint = tester.widget<CustomPaint>(
              find.byKey(const Key('live-filter-preview-canvas')),
            );
            final painter = customPaint.painter! as LiveFilterPreviewPainter;
            expect(painter.splitLineColor, Color(palette.textPrimary));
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

            final document = _emptyDoc();
            final session = DesktopWorkbenchSession();
            session.selectClip(session.clips.first.id);
            final pro = ProfessionalWorkbenchController(session);
            final theme = EditingBayThemeController(
              initial: EditingBayThemePreferences(
                skinMode: skin,
                accentPreset: EditingBayAccentPreset.emerald,
              ),
            );
            addTearDown(theme.dispose);

            await tester.pumpWidget(
              _wrap(
                themeController: theme,
                viewport: vp,
                child: _buildAllFour(
                  document: document,
                  proController: pro,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test('T4: zero residual static EditingBayTokens color constants in 4 M61 files', () {
      final staticColorPattern = RegExp(
        r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|disabled|statusOk|statusWarn|statusError|statusInfo|focusRing)\b',
      );
      for (final rel in targetFiles) {
        final content = File(rel).readAsStringSync();
        expect(
          staticColorPattern.allMatches(content).map((m) => m.group(0)).toList(),
          isEmpty,
          reason: '$rel still contains static EditingBayTokens color constants',
        );
      }
    });

    test('T5: Web-safe and commercial redlines hold across all 4 M61 files', () {
      final banned = <RegExp>[
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r"import\s+[']dart:io[']"),
        RegExp(r"import\s+[']dart:ffi[']"),
        RegExp(r"import\s+[']dart:isolate[']"),
        RegExp(r"import\s+[']dart:html[']"),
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
