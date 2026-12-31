import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_speed_curve_editor.dart';
import 'package:studio_editor_ui/playback_perf_hud_strip.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_transport.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

double _relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.7152 * 0 + 0.0722 * channel(c.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _buildPanels({
  required DesktopWorkbenchSession session,
  required StudioWorkbenchController transportController,
  required ProfessionalWorkbenchController speedController,
}) {
  return SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkbenchTransportBar(
          controller: transportController,
          onExport: () {},
        ),
        const SizedBox(height: 8),
        PlaybackPerfHudStrip(session: session),
        const SizedBox(height: 8),
        InspectorSpeedCurveEditor(controller: speedController),
      ],
    ),
  );
}

void main() {
  group('Slice A46: 4 Playback/Transport/Speed/Snap Panels Dynamic Skin + 5-Locale RTL', () {
    testWidgets(
      'T1: default no-scope preserves legacy copy and public Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final transport = StudioWorkbenchController();
        final speed = ProfessionalWorkbenchController(session);
        addTearDown(session.dispose);
        addTearDown(transport.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeDataFor(
              skinMode: EditingBaySkinMode.darkPro,
              accentPreset: EditingBayAccentPreset.iceBlue,
            ),
            home: Scaffold(
              body: _buildPanels(
                session: session,
                transportController: transport,
                speedController: speed,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('workbench-top-transport')), findsOneWidget);
        expect(find.byKey(const Key('playback-perf-hud-strip')), findsOneWidget);
        expect(find.textContaining('目标'), findsWidgets);
        expect(find.textContaining('变速曲线'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 4 M47 skin modes x 4 accent presets dynamically update rendered colors and AA/AAA contrast',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final transport = StudioWorkbenchController();
        final speed = ProfessionalWorkbenchController(session);
        addTearDown(session.dispose);
        addTearDown(transport.dispose);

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
                  body: _buildPanels(
                    session: session,
                    transportController: transport,
                    speedController: speed,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final transportMat = tester.widget<Material>(
              find.byKey(const Key('workbench-top-transport')),
            );
            expect(
              transportMat.color,
              Color(expectedPalette.surface),
              reason: 'WorkbenchTransportBar must track surface for $skin/$accent',
            );

            final speedIcon = tester.widget<Icon>(
              find.descendant(
                of: find.byKey(const Key('playback-perf-hud-strip')),
                matching: find.byIcon(Icons.speed),
              ),
            );
            expect(
              speedIcon.color,
              Color(expectedPalette.accent),
              reason: 'PlaybackPerfHudStrip icon must track accent for $skin/$accent',
            );

            if (skin == EditingBaySkinMode.lightStudio) {
              expect(
                _contrastRatio(
                  Color(expectedPalette.textPrimary),
                  Color(expectedPalette.surface),
                ),
                greaterThanOrEqualTo(4.5),
              );
            }
            if (skin == EditingBaySkinMode.highContrastLight) {
              expect(
                _contrastRatio(
                  Color(expectedPalette.textPrimary),
                  Color(expectedPalette.surface),
                ),
                greaterThanOrEqualTo(7.0),
              );
            }
          }
        }
      },
    );

    testWidgets(
      'T3: 5-locale hot switch updates transport, perf HUD, and speed curve editor with zero CJK in English',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final transport = StudioWorkbenchController();
        final speed = ProfessionalWorkbenchController(session);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(session.dispose);
        addTearDown(transport.dispose);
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
                      body: _buildPanels(
                        session: session,
                        transportController: transport,
                        speedController: speed,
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
            .where((s) => s != transport.projectTitle)
            .toList();
        expect(
          enTexts.where((s) => cjk.hasMatch(s)).toList(),
          isEmpty,
          reason: 'English display layer must have zero residual Chinese',
        );

        for (final locale in const <StudioUiLocale>[
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();
          expect(find.text('添加控制点'), findsNothing);
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL flips outer directionality while forcing technical LTR guards',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final transport = StudioWorkbenchController();
        final speed = ProfessionalWorkbenchController(session);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(session.dispose);
        addTearDown(transport.dispose);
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
                  body: _buildPanels(
                    session: session,
                    transportController: transport,
                    speedController: speed,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(tester.element(find.byType(PlaybackPerfHudStrip))),
          TextDirection.rtl,
        );

        for (final guardKey in const <Key>[
          Key('a46-transport-technical-ltr'),
          Key('a46-perf-hud-technical-ltr'),
          Key('a46-speed-curve-technical-ltr'),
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
        final session = DesktopWorkbenchSession();
        final transport = StudioWorkbenchController();
        final speed = ProfessionalWorkbenchController(session);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(session.dispose);
        addTearDown(transport.dispose);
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
                      body: _buildPanels(
                        session: session,
                        transportController: transport,
                        speedController: speed,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            final exportBox = tester.getSize(
              find.byKey(const Key('workbench-export')),
            );
            expect(exportBox.width, greaterThanOrEqualTo(48.0));
            expect(exportBox.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test(
      'T6: Web-safe redlines and zero residual static EditingBayTokens colors across all 4 A46 files + i18n helper',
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
          'lib/playback_controls_i18n.dart',
          'lib/snap_controls.dart',
          'lib/playback_perf_hud_strip.dart',
          'lib/studio_workbench_transport.dart',
          'lib/inspector_speed_curve_editor.dart',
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
