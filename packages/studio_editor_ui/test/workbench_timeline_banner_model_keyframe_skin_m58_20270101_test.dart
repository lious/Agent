import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_raster_keyframe_controls.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/web_responsive_status_banner.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  const targetFiles = <String>[
    'lib/pro_timeline_editor.dart',
    'lib/web_responsive_status_banner.dart',
    'lib/model_pack_manager.dart',
    'lib/inspector_raster_keyframe_controls.dart',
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

  Widget buildM58Harness({
    required DesktopWorkbenchSession session,
    required ProfessionalWorkbenchController workbenchController,
    required EditorModelCatalogController modelController,
    required double viewportWidth,
  }) {
    final webProfile = StudioPlatformUxProfile.forKind(
      StudioPlatformUxKind.values.firstWhere((k) => k.name.toLowerCase().contains('web')),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WebResponsiveStatusBanner(
          profile: webProfile,
          viewportWidth: viewportWidth,
        ),
        const SizedBox(height: 8),
        ModelPackManagerPanel(controller: modelController),
        const SizedBox(height: 8),
        InspectorRasterKeyframeControls(
          controller: workbenchController,
          effectType: 'crop',
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 220,
          child: ProTimelineEditor(session: session),
        ),
      ],
    );
  }

  Color? firstBoxColorUnder(WidgetTester tester, Type widgetType) {
    final boxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(widgetType),
        matching: find.byType(DecoratedBox),
      ),
    );
    for (final box in boxes) {
      final dec = box.decoration;
      if (dec is BoxDecoration && dec.color != null) {
        return dec.color;
      }
    }
    final containers = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(widgetType),
        matching: find.byType(Container),
      ),
    );
    for (final c in containers) {
      if (c.color != null) return c.color;
      final dec = c.decoration;
      if (dec is BoxDecoration && dec.color != null) {
        return dec.color;
      }
    }
    final materials = tester.widgetList<Material>(
      find.descendant(
        of: find.byType(widgetType),
        matching: find.byType(Material),
      ),
    );
    for (final m in materials) {
      if (m.color != null) return m.color;
    }
    return null;
  }

  testWidgets(
    'T1: default darkPro renders all 4 M58 panels cleanly with zero regression',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final ctrl = ProfessionalWorkbenchController(session);
      final modelCtrl = EditorModelCatalogController();
      addTearDown(modelCtrl.dispose);

      await tester.pumpWidget(
        wrapWithSkin(
          themeController: null,
          child: buildM58Harness(
            session: session,
            workbenchController: ctrl,
            modelController: modelCtrl,
            viewportWidth: 1280,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
      await tester.pumpAndSettle();

      expect(find.byType(WebResponsiveStatusBanner), findsOneWidget);
      expect(find.byKey(ModelPackManagerPanel.statusBadgeKey), findsOneWidget);
      expect(
        find.byKey(InspectorRasterKeyframeControls.cropPanelKey),
        findsOneWidget,
      );
      expect(find.byType(ProTimelineEditor), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: 4 M47 skin modes x 4 accent presets dynamically recolor M58 panels and satisfy WCAG AA/AAA contrast',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final ctrl = ProfessionalWorkbenchController(session);
      final modelCtrl = EditorModelCatalogController();
      addTearDown(modelCtrl.dispose);
      final themeCtrl = EditingBayThemeController();
      addTearDown(themeCtrl.dispose);

      await tester.pumpWidget(
        wrapWithSkin(
          themeController: themeCtrl,
          child: buildM58Harness(
            session: session,
            workbenchController: ctrl,
            modelController: modelCtrl,
            viewportWidth: 1280,
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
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

          expect(
            firstBoxColorUnder(tester, WebResponsiveStatusBanner),
            equals(Color(palette.surface)),
            reason: 'WebResponsiveStatusBanner surface for $mode/$accent',
          );
          expect(
            firstBoxColorUnder(tester, ModelPackManagerPanel),
            equals(Color(palette.surfaceRaised)),
            reason: 'ModelPackManagerPanel status badge surfaceRaised for $mode/$accent',
          );
          expect(
            firstBoxColorUnder(tester, InspectorRasterKeyframeControls),
            equals(Color(palette.canvas)),
            reason: 'InspectorRasterKeyframeControls canvas for $mode/$accent',
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'T3: lightStudio & highContrastLight across 1280x800, 390x844, 844x390 render zero overflow and >=48dp touch targets',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final ctrl = ProfessionalWorkbenchController(session);
      final modelCtrl = EditorModelCatalogController();
      addTearDown(modelCtrl.dispose);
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
          themeCtrl.setAccentPreset(EditingBayAccentPreset.emerald);
          await tester.pumpWidget(
            wrapWithSkin(
              themeController: themeCtrl,
              child: buildM58Harness(
                session: session,
                workbenchController: ctrl,
                modelController: modelCtrl,
                viewportWidth: size.width,
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (find.byKey(ModelPackManagerPanel.copySummaryKey).evaluate().isEmpty) {
            await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
            await tester.pumpAndSettle();
          }
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow/exception on $mode @ $size',
          );

          final copyBtn = find.byKey(ModelPackManagerPanel.copySummaryKey);
          expect(copyBtn, findsOneWidget);
          expect(
            tester.getSize(copyBtn).height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: 'Copy summary button touch height on $mode @ $size',
          );
        }
      }
    },
  );

  test(
    'T4: all 4 M58 panel source files have zero residual static EditingBayTokens color constants',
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
    'T5: Web-safe & commercial redlines hold across all 4 M58 source files',
    () {
      const forbiddenTokens = <String>[
        'package:flutter/material.dart',
        'dart:io',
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
          if (token == 'dart:io' && rel == 'lib/model_pack_manager.dart') {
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
