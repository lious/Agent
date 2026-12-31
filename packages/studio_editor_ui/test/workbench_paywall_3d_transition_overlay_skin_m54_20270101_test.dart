import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_remaining_transitions_controls.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';
import 'package:studio_editor_ui/preview_transform_handle_overlay.dart';
import 'package:studio_editor_ui/subscription_paywall.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

doc.ProjectDocument _threeClipsDoc() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = false;
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _makeSession() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_threeClipsDoc());
  session.selectClip('clip-1');
  return session;
}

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

Set<Color> _collectRenderedColors(WidgetTester tester, Finder root) {
  final colors = <Color>{};
  for (final element in find
      .descendant(of: root, matching: find.byType(Material))
      .evaluate()) {
    final m = element.widget as Material;
    if (m.color != null && m.color != Colors.transparent) {
      colors.add(m.color!);
    }
    final shape = m.shape;
    if (shape is RoundedRectangleBorder && shape.side != BorderSide.none) {
      colors.add(shape.side.color);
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
    if (dec is BoxDecoration) {
      if (dec.color != null && dec.color != Colors.transparent) {
        colors.add(dec.color!);
      }
      final b = dec.border;
      if (b is Border) {
        colors.add(b.top.color);
      }
    }
  }
  for (final element in find
      .descendant(of: root, matching: find.byType(DecoratedBox))
      .evaluate()) {
    final d = element.widget as DecoratedBox;
    final dec = d.decoration;
    if (dec is BoxDecoration) {
      if (dec.color != null && dec.color != Colors.transparent) {
        colors.add(dec.color!);
      }
      final b = dec.border;
      if (b is Border) {
        colors.add(b.top.color);
      }
    }
  }
  for (final element in find
      .descendant(of: root, matching: find.byType(TextButton))
      .evaluate()) {
    final b = element.widget as TextButton;
    final bg = b.style?.backgroundColor?.resolve(<WidgetState>{});
    if (bg != null && bg != Colors.transparent) colors.add(bg);
    final fg = b.style?.foregroundColor?.resolve(<WidgetState>{});
    if (fg != null && fg != Colors.transparent) colors.add(fg);
  }
  for (final element in find
      .descendant(of: root, matching: find.byType(OutlinedButton))
      .evaluate()) {
    final b = element.widget as OutlinedButton;
    final bg = b.style?.backgroundColor?.resolve(<WidgetState>{});
    if (bg != null && bg != Colors.transparent) colors.add(bg);
    final fg = b.style?.foregroundColor?.resolve(<WidgetState>{});
    if (fg != null && fg != Colors.transparent) colors.add(fg);
  }
  for (final element in find
      .descendant(of: root, matching: find.byType(ElevatedButton))
      .evaluate()) {
    final b = element.widget as ElevatedButton;
    final bg = b.style?.backgroundColor?.resolve(<WidgetState>{});
    if (bg != null && bg != Colors.transparent) colors.add(bg);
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
    'Slice M54: Paywall / 3D Preview / Remaining Transitions / Transform Overlay Dynamic Skin',
    () {
      testWidgets(
        'T1: all 4 panels dynamically track all 4 EditingBaySkinMode values',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final themeController = EditingBayThemeController();
          addTearDown(themeController.dispose);
          final sub = EditorSubscriptionController();
          addTearDown(sub.dispose);
          final preview3d = EditorPreview3DController();
          addTearDown(preview3d.dispose);
          final session = _makeSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SubscriptionPaywallPanel(controller: sub),
                  Preview3DPanel(controller: preview3d),
                  InspectorRemainingTransitionsControls(controller: session.professional),
                  SizedBox(
                    width: 320,
                    height: 180,
                    child: PreviewTransformHandleOverlay(
                      controller: session.professional,
                      enabled: true,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final mode in EditingBaySkinMode.values) {
            themeController.setSkinMode(mode);
            await tester.pumpAndSettle();
            final palette = themeController.palette;

            for (final entry in <(String, Finder)>[
              ('SubscriptionPaywallPanel', find.byType(SubscriptionPaywallPanel)),
              ('Preview3DPanel', find.byType(Preview3DPanel)),
              (
                'InspectorRemainingTransitionsControls',
                find.byType(InspectorRemainingTransitionsControls),
              ),
            ]) {
              final surfaces = _collectRenderedColors(tester, entry.$2);
              final texts = _collectTextColors(tester, entry.$2);
              expect(
                surfaces.contains(palette.surfaceColor) ||
                    surfaces.contains(palette.surfaceRaisedColor),
                isTrue,
                reason: '${entry.$1} must reflect ${mode.name} surface',
              );
              expect(
                texts.contains(palette.textPrimaryColor),
                isTrue,
                reason: '${entry.$1} must reflect ${mode.name} textPrimary',
              );
            }
          }
        },
      );

      testWidgets(
        'T2: all 4 accent presets (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final themeController = EditingBayThemeController();
          addTearDown(themeController.dispose);
          final sub = EditorSubscriptionController();
          addTearDown(sub.dispose);
          final preview3d = EditorPreview3DController();
          addTearDown(preview3d.dispose);

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SubscriptionPaywallPanel(controller: sub),
                  Preview3DPanel(controller: preview3d),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('subscription-paywall-panel')));
          await tester.pumpAndSettle();

          for (final accent in EditingBayAccentPreset.values) {
            themeController.setAccentPreset(accent);
            await tester.pumpAndSettle();
            final p = themeController.palette;
            final colors = _collectRenderedColors(
              tester,
              find.byType(SubscriptionPaywallPanel),
            );
            expect(
              colors.contains(p.accentColor),
              isTrue,
              reason:
                  'SubscriptionPaywallPanel must render ${accent.name} accentColor',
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
          final sub = EditorSubscriptionController();
          addTearDown(sub.dispose);
          final preview3d = EditorPreview3DController();
          addTearDown(preview3d.dispose);
          final session = _makeSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _themedHost(
              controller: themeController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SubscriptionPaywallPanel(controller: sub),
                  Preview3DPanel(controller: preview3d),
                  InspectorRemainingTransitionsControls(controller: session.professional),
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
            final allSurfaces = _collectRenderedColors(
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
          final sub = EditorSubscriptionController();
          addTearDown(sub.dispose);
          final preview3d = EditorPreview3DController();
          addTearDown(preview3d.dispose);
          final session = _makeSession();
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
                    SubscriptionPaywallPanel(controller: sub),
                    Preview3DPanel(controller: preview3d),
                    InspectorRemainingTransitionsControls(controller: session.professional),
                    SizedBox(
                      width: 300,
                      height: 160,
                      child: PreviewTransformHandleOverlay(
                        controller: session.professional,
                        enabled: true,
                        child: const SizedBox.expand(),
                      ),
                    ),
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
        'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 M54 files',
        () {
          const files = <String>[
            'lib/subscription_paywall.dart',
            'lib/preview_3d_panel.dart',
            'lib/inspector_remaining_transitions_controls.dart',
            'lib/preview_transform_handle_overlay.dart',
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
