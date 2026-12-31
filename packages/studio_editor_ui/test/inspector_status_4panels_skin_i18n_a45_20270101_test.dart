import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/draft_save_status_pill.dart';
import 'package:studio_editor_ui/hdr_color_capability_panel.dart';
import 'package:studio_editor_ui/inspector_effect_enabled_controls.dart';
import 'package:studio_editor_ui/motion_fx_inspector_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

double _relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _buildAll4Panels({
  required ProfessionalWorkbenchController workbenchController,
  required EditorHdrColorController hdrController,
}) {
  return SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DraftSaveStatusPill(
          state: DraftSavePillState.error,
          lastSavedAt: DateTime(2027, 1, 1, 2, 15, 30),
          onRetry: () {},
        ),
        const SizedBox(height: 8),
        InspectorEffectEnabledControls(controller: workbenchController),
        const SizedBox(height: 8),
        MotionFxInspectorPanel(gestureController: workbenchController),
        const SizedBox(height: 8),
        HdrColorCapabilityPanel(controller: hdrController),
      ],
    ),
  );
}

void main() {
  group('Slice A45: 4 Inspector & Status Panels Dynamic Skin + 5-Locale RTL', () {
    testWidgets(
      'T1: default no-scope preserves legacy copy and public Keys across all 4 panels',
      (tester) async {
        final wc = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final hdr = EditorHdrColorController();
        addTearDown(hdr.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeDataFor(
              skinMode: EditingBaySkinMode.darkPro,
              accentPreset: EditingBayAccentPreset.iceBlue,
            ),
            home: Scaffold(
              body: _buildAll4Panels(
                workbenchController: wc,
                hdrController: hdr,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('保存失败'), findsOneWidget);
        expect(find.text('重试保存'), findsOneWidget);
        expect(find.textContaining('文档效果开关'), findsOneWidget);
        expect(find.text('曲线变速'), findsOneWidget);
        expect(find.byKey(const Key('hdr-color-capability-panel')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 4 M47 skin modes x 4 accent presets dynamically update rendered colors and AA/AAA contrast',
      (tester) async {
        final wc = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final hdr = EditorHdrColorController();
        addTearDown(hdr.dispose);

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            final expectedPalette = EditingBayPalette.resolve(
              skinMode: skin,
              accentPreset: accent,
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: EditingBayTokens.themeDataFor(
                  skinMode: skin,
                  accentPreset: accent,
                ),
                home: Scaffold(
                  body: _buildAll4Panels(
                    workbenchController: wc,
                    hdrController: hdr,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Expand HDR panel on first iteration
            if (find.byKey(const Key('hdr-target-100')).evaluate().isEmpty) {
              await tester.tap(
                find.byKey(const Key('hdr-color-capability-panel')),
              );
              await tester.pumpAndSettle();
            }

            final motionMaterials = tester.widgetList<Material>(
              find.descendant(
                of: find.byType(MotionFxInspectorPanel),
                matching: find.byType(Material),
              ),
            );
            expect(
              motionMaterials.any(
                (m) => m.color == Color(expectedPalette.surface),
              ),
              isTrue,
              reason: 'MotionFxInspectorPanel must render surface for $skin / $accent',
            );

            final hdrBtns = tester.widgetList<OutlinedButton>(
              find.descendant(
                of: find.byType(HdrColorCapabilityPanel),
                matching: find.byType(OutlinedButton),
              ),
            );
            expect(
              hdrBtns.any((b) {
                final bg = b.style?.backgroundColor?.resolve(<WidgetState>{});
                return bg == Color(expectedPalette.accent);
              }),
              isTrue,
              reason: 'HdrColorCapabilityPanel active button must reflect $accent on $skin',
            );

            if (skin == EditingBaySkinMode.lightStudio) {
              final ratio = _contrastRatio(
                Color(expectedPalette.textPrimary),
                Color(expectedPalette.surface),
              );
              expect(ratio, greaterThanOrEqualTo(4.5));
            }
            if (skin == EditingBaySkinMode.highContrastLight) {
              final ratio = _contrastRatio(
                Color(expectedPalette.textPrimary),
                Color(expectedPalette.surface),
              );
              expect(ratio, greaterThanOrEqualTo(7.0));
            }
          }
        }
      },
    );

    testWidgets(
      'T3: 5-locale hot switch updates all 4 panels and English display layer leaves zero residual Chinese',
      (tester) async {
        final wc = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final hdr = EditorHdrColorController();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(hdr.dispose);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: ListenableBuilder(
              listenable: localeStore,
              builder: (context, _) {
                return MaterialApp(
                  theme: EditingBayTokens.themeDataFor(
                    skinMode: EditingBaySkinMode.darkPro,
                    accentPreset: EditingBayAccentPreset.iceBlue,
                  ),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: _buildAll4Panels(
                        workbenchController: wc,
                        hdrController: hdr,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cjk = RegExp(r'[\u4e00-\u9fff]');

        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        final enTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
            .toList();
        expect(
          enTexts.where((s) => cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'English display layer across all 4 A45 panels must have zero residual Chinese',
        );

        for (final locale in <StudioUiLocale>[
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();
          expect(
            find.text('保存失败'),
            findsNothing,
            reason: 'Locale $locale should replace Chinese pill label',
          );
          expect(
            find.text('曲线变速'),
            findsNothing,
            reason: 'Locale $locale should replace Chinese motion fx title',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL flips outer directionality while forcing technical metrics LTR guards',
      (tester) async {
        final wc = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final hdr = EditorHdrColorController();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(hdr.dispose);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeDataFor(
                skinMode: EditingBaySkinMode.lightStudio,
                accentPreset: EditingBayAccentPreset.emerald,
              ),
              home: Directionality(
                textDirection: localeStore.chromeDirection,
                child: Scaffold(
                  body: _buildAll4Panels(
                    workbenchController: wc,
                    hdrController: hdr,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('hdr-color-capability-panel')));
        await tester.pumpAndSettle();

        expect(
          Directionality.of(tester.element(find.byType(DraftSaveStatusPill))),
          TextDirection.rtl,
        );

        for (final guardKey in const <Key>[
          Key('a45-draft-pill-technical-ltr'),
          Key('a45-effect-technical-ltr'),
          Key('a45-motionfx-technical-ltr'),
          Key('a45-hdr-technical-ltr'),
        ]) {
          final finder = find.byKey(guardKey);
          expect(finder, findsWidgets, reason: 'Missing LTR guard $guardKey');
          final dir = tester.widget<Directionality>(finder.first);
          expect(dir.textDirection, TextDirection.ltr);
        }
      },
    );

    testWidgets(
      'T5: Arabic RTL x lightStudio & highContrastLight across 3 viewports zero overflow and >=48x48dp touch targets',
      (tester) async {
        final wc = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final hdr = EditorHdrColorController();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(hdr.dispose);
        addTearDown(localeStore.dispose);

        for (final skin in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              WorkbenchLocaleScope(
                store: localeStore,
                child: MaterialApp(
                  theme: EditingBayTokens.themeDataFor(
                    skinMode: skin,
                    accentPreset: EditingBayAccentPreset.amber,
                  ),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: _buildAll4Panels(
                        workbenchController: wc,
                        hdrController: hdr,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            final retryBox = tester.getSize(
              find.byKey(const Key('draft-save-retry')),
            );
            expect(retryBox.width, greaterThanOrEqualTo(48.0));
            expect(retryBox.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test(
      'T6: Web-safe redlines and zero residual static EditingBayTokens colors across all 4 A45 panels',
      () {
        final staticColorRe = RegExp(
          r'EditingBayTokens\.(?!cardRadius\b|minTouch\b|iconSize\b|sectionSpacing\b|compactPadding\b|panelPadding\b|themeDataFor\b|darkTheme\b|lightTheme\b)[a-zA-Z0-9_]+',
        );
        final banned = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_editor_ui/studio_editor_ui.dart',
          'package:studio_sdk/studio_sdk.dart',
          'showDialog(',
          'AlertDialog(',
          'SimpleDialog(',
          'showModalBottomSheet(',
          'DateTime.now',
          'Timer.',
          '剪映式',
        ];

        for (final path in const <String>[
          'lib/inspector_status_panels_i18n.dart',
          'lib/inspector_effect_enabled_controls.dart',
          'lib/motion_fx_inspector_panel.dart',
          'lib/hdr_color_capability_panel.dart',
          'lib/draft_save_status_pill.dart',
        ]) {
          final file = File(path);
          expect(file.existsSync(), isTrue, reason: 'Missing $path');
          final src = file.readAsStringSync();
          final codeOnly = src
              .split('\n')
              .where((l) => !l.trimLeft().startsWith('//'))
              .join('\n');
          for (final token in banned) {
            expect(
              codeOnly.contains(token),
              isFalse,
              reason: '$path contains banned $token',
            );
          }
          expect(
            RegExp(r'Color\(\s*0x').hasMatch(codeOnly),
            isFalse,
            reason: '$path contains hardcoded Color(0x',
          );
          expect(
            staticColorRe.allMatches(codeOnly).map((m) => m.group(0)).toList(),
            isEmpty,
            reason: '$path still has static EditingBayTokens color references',
          );
        }
      },
    );
  });
}
