import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

void main() {
  group('Slice M47: dynamic multi-skin theme tokens & switcher', () {
    test(
      'T1: all 16 skin x accent combinations pass WCAG AA/AAA contrast, '
      'ThemeExtension lerp/copyWith/equality hold, and legacy EditingBayTokens remain unchanged',
      () {
        // Legacy EditingBayTokens constants & audit remain 100% intact.
        expect(EditingBayTokens.canvas, 0xFF12141A);
        expect(EditingBayTokens.surface, 0xFF1B1E28);
        expect(EditingBayTokens.surfaceRaised, 0xFF242833);
        expect(EditingBayTokens.hairline, 0xFF4A5163);
        expect(EditingBayTokens.accent, 0xFF8EC0FF);
        expect(EditingBayTokens.onAccent, 0xFF0B1220);
        expect(EditingBayTokens.auditContrast, returnsNormally);
        expect(
          () => auditOfficialEditingBayChrome(reducedMotion: false),
          returnsNormally,
        );

        // Verify all 4 skins x 4 accents = 16 combinations.
        expect(EditingBaySkinMode.values.length, 4);
        expect(EditingBayAccentPreset.values.length, 4);

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            final palette = EditingBayPalette.resolve(
              skinMode: skin,
              accentPreset: accent,
            );
            expect(palette.auditContrast, returnsNormally);
            expect(palette.brightness, skin.brightness);

            // High-contrast skins must meet WCAG AAA >= 7.0:1 on primary text and accent.
            if (skin == EditingBaySkinMode.highContrastDark ||
                skin == EditingBaySkinMode.highContrastLight) {
              expect(
                WorkbenchVisualAuditor.contrastRatio(
                  palette.textPrimary,
                  palette.surface,
                ),
                greaterThanOrEqualTo(7.0),
                reason: '$skin/$accent primary text on surface must be >= 7:1',
              );
              expect(
                WorkbenchVisualAuditor.contrastRatio(
                  palette.accent,
                  palette.surface,
                ),
                greaterThanOrEqualTo(7.0),
                reason: '$skin/$accent accent on surface must be >= 7:1',
              );
              expect(
                WorkbenchVisualAuditor.contrastRatio(
                  palette.onAccent,
                  palette.accent,
                ),
                greaterThanOrEqualTo(7.0),
                reason: '$skin/$accent onAccent on accent must be >= 7:1',
              );
            }

            // Status color helper matches palette fields.
            expect(
              palette.colorFor(EditingBayStatus.ok),
              palette.statusOk,
            );
            expect(
              palette.colorFor(EditingBayStatus.warn),
              palette.statusWarn,
            );
            expect(
              palette.colorFor(EditingBayStatus.error),
              palette.statusError,
            );
            expect(
              palette.colorFor(EditingBayStatus.info),
              palette.statusInfo,
            );
          }
        }

        // Default darkPro + iceBlue matches legacy EditingBayTokens 1:1.
        final defaultPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        expect(defaultPalette.canvas, EditingBayTokens.canvas);
        expect(defaultPalette.surface, EditingBayTokens.surface);
        expect(defaultPalette.accent, EditingBayTokens.accent);

        // copyWith, lerp, and equality.
        final lightCoral = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.coral,
        );
        expect(defaultPalette.lerp(lightCoral, 0.0), defaultPalette);
        expect(defaultPalette.lerp(lightCoral, 1.0), lightCoral);
        final mid = defaultPalette.lerp(lightCoral, 0.5);
        expect(mid.surface, isNot(defaultPalette.surface));
        expect(mid.surface, isNot(lightCoral.surface));

        final copied = defaultPalette.copyWith(accent: lightCoral.accent);
        expect(copied.accent, lightCoral.accent);
        expect(copied.canvas, defaultPalette.canvas);
        expect(copied, isNot(defaultPalette));
      },
    );

    testWidgets(
      'T2: EditingBayThemeController drives ThemeExtension, EditingBayTheme.wrap preserves '
      'active dynamic skin instead of resetting to dark, and I-055 high-contrast stays protected',
      (tester) async {
        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);

        late EditingBayPalette seenInRoot;
        late EditingBayPalette seenInWrapped;
        late Brightness seenWrappedBrightness;

        await tester.pumpWidget(
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return MaterialApp(
                theme: controller.themeData,
                home: Builder(
                  builder: (ctx) {
                    seenInRoot = EditingBayPalette.of(ctx);
                    return EditingBayTheme.wrap(
                      child: Builder(
                        builder: (innerCtx) {
                          seenInWrapped = EditingBayPalette.of(innerCtx);
                          seenWrappedBrightness =
                              Theme.of(innerCtx).brightness;
                          return const SizedBox.shrink();
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        );

        expect(seenInRoot.skinMode, EditingBaySkinMode.darkPro);
        expect(seenInWrapped.skinMode, EditingBaySkinMode.darkPro);
        expect(seenWrappedBrightness, Brightness.dark);

        // Switch to Light Studio + Emerald: EditingBayTheme.wrap must NOT clobber to dark.
        controller.setSkinMode(EditingBaySkinMode.lightStudio);
        controller.setAccentPreset(EditingBayAccentPreset.emerald);
        await tester.pumpAndSettle();

        expect(seenInRoot.skinMode, EditingBaySkinMode.lightStudio);
        expect(seenInRoot.accentPreset, EditingBayAccentPreset.emerald);
        expect(seenInWrapped.skinMode, EditingBaySkinMode.lightStudio);
        expect(seenInWrapped.accentPreset, EditingBayAccentPreset.emerald);
        expect(seenWrappedBrightness, Brightness.light);

        // Switch to High-Contrast Light + Amber.
        controller.setSkinMode(EditingBaySkinMode.highContrastLight);
        controller.setAccentPreset(EditingBayAccentPreset.amber);
        await tester.pumpAndSettle();

        expect(seenInWrapped.skinMode, EditingBaySkinMode.highContrastLight);
        expect(seenInWrapped.accentPreset, EditingBayAccentPreset.amber);
        expect(seenWrappedBrightness, Brightness.light);

        // Verify legacy I-055 white/black high-contrast ThemeData is still preserved untouched.
        final i055Theme = ThemeData(
          brightness: Brightness.light,
          colorScheme: const ColorScheme.light(
            surface: Color(0xFFFFFFFF),
            onSurface: Color(0xFF000000),
            primary: Color(0xFF000000),
            error: Color(0xFF7A0000),
          ),
        );
        late ThemeData resolvedUnderI055;
        await tester.pumpWidget(
          MaterialApp(
            theme: i055Theme,
            home: EditingBayTheme.wrap(
              child: Builder(
                builder: (ctx) {
                  resolvedUnderI055 = Theme.of(ctx);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        expect(EditingBayTokens.looksLikeHighContrast(resolvedUnderI055), isTrue);
        expect(resolvedUnderI055.brightness, Brightness.light);
      },
    );

    test(
      'T3: EditingBayThemePreferences deterministic JSON round-trip, '
      'corrupted input fail-closed fallback, resetToDefaults, and zero-clock summary',
      () {
        const prefs = EditingBayThemePreferences(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.coral,
        );
        final json = prefs.toJson();
        expect(json['schemaVersion'], EditingBayThemePreferences.schemaVersion);
        expect(json['skinMode'], 'light_studio');
        expect(json['accentPreset'], 'coral');

        final restored = EditingBayThemePreferences.fromJson(json);
        expect(restored, prefs);

        // Corrupted / unknown JSON fails closed to defaults without throwing.
        final fromCorrupted = EditingBayThemePreferences.fromJson(<String, Object?>{
          'schemaVersion': 999,
          'skinMode': 'unknown_skin',
          'accentPreset': 12345,
        });
        expect(fromCorrupted.skinMode, EditingBaySkinMode.darkPro);
        expect(fromCorrupted.accentPreset, EditingBayAccentPreset.iceBlue);

        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);
        expect(controller.isDefault, isTrue);

        controller.restoreFromJson(json);
        expect(controller.isDefault, isFalse);
        expect(controller.skinMode, EditingBaySkinMode.lightStudio);
        expect(controller.accentPreset, EditingBayAccentPreset.coral);

        final summary1 = controller.buildDeterministicSummary();
        final summary2 = controller.buildDeterministicSummary();
        expect(summary1, summary2);
        expect(summary1, contains('light_studio'));
        expect(summary1, contains('coral'));

        controller.resetToDefaults();
        expect(controller.isDefault, isTrue);
        expect(controller.skinMode, EditingBaySkinMode.darkPro);
        expect(controller.accentPreset, EditingBayAccentPreset.iceBlue);
      },
    );

    testWidgets(
      'T4: WorkbenchThemeSwitcherPanel interactive switching, semantics, '
      '3-viewport zero overflow, >=48x48dp targets, and zero dialogs',
      (tester) async {
        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);

        for (final viewport in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await tester.pumpWidget(
              AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  return MaterialApp(
                    theme: controller.themeData,
                    home: Scaffold(
                      body: SingleChildScrollView(
                        child: WorkbenchThemeSwitcherPanel(
                          controller: controller,
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
            await tester.pumpAndSettle();

            // Check >= 48x48dp touch targets on all skin, accent, and reset controls.
            for (final skin in EditingBaySkinMode.values) {
              final size = tester.getSize(
                find.byKey(WorkbenchThemeSwitcherPanel.skinOptionKey(skin)),
              );
              expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
              expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            }
            for (final accent in EditingBayAccentPreset.values) {
              final size = tester.getSize(
                find.byKey(WorkbenchThemeSwitcherPanel.accentOptionKey(accent)),
              );
              expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
              expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            }
            final resetSize = tester.getSize(
              find.byKey(WorkbenchThemeSwitcherPanel.resetDefaultsKey),
            );
            expect(resetSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(resetSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

            expect(errors, isEmpty, reason: 'Zero overflow at $viewport');
          } finally {
            FlutterError.onError = prevOnError;
          }
        }

        // Interactive switching & semantics verification on desktop viewport.
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                return MaterialApp(
                  theme: controller.themeData,
                  home: Scaffold(
                    body: SingleChildScrollView(
                      child: WorkbenchThemeSwitcherPanel(
                        controller: controller,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
          await tester.pumpAndSettle();

          // Tap Light Studio + Emerald.
          await tester.tap(
            find.byKey(
              WorkbenchThemeSwitcherPanel.skinOptionKey(
                EditingBaySkinMode.lightStudio,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(controller.skinMode, EditingBaySkinMode.lightStudio);

          await tester.tap(
            find.byKey(
              WorkbenchThemeSwitcherPanel.accentOptionKey(
                EditingBayAccentPreset.emerald,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(controller.accentPreset, EditingBayAccentPreset.emerald);

          // Selected skin button semantics check via flagsCollection.
          final lightSem = tester.getSemantics(
            find.byKey(
              WorkbenchThemeSwitcherPanel.skinOptionKey(
                EditingBaySkinMode.lightStudio,
              ),
            ),
          );
          expect(lightSem.flagsCollection.isButton, isTrue);
          expect(lightSem.flagsCollection.isSelected, Tristate.isTrue);

          // Status line & honesty lock expose liveRegion.
          final statusSem = tester.getSemantics(
            find.byKey(WorkbenchThemeSwitcherPanel.activeStatusKey),
          );
          expect(statusSem.flagsCollection.isLiveRegion, isTrue);
          final honestySem = tester.getSemantics(
            find.byKey(WorkbenchThemeSwitcherPanel.honestyNoticeKey),
          );
          expect(honestySem.flagsCollection.isLiveRegion, isTrue);

          // Tap reset defaults.
          await tester.tap(
            find.byKey(WorkbenchThemeSwitcherPanel.resetDefaultsKey),
          );
          await tester.pumpAndSettle();
          expect(controller.isDefault, isTrue);
          expect(controller.skinMode, EditingBaySkinMode.darkPro);
          expect(controller.accentPreset, EditingBayAccentPreset.iceBlue);

          // Zero modal dialogs opened.
          expect(find.byType(Dialog), findsNothing);
        } finally {
          handle.dispose();
        }
      },
    );

    test(
      'T5: static Web-safe, zero-modal, zero-clock, zero hardcoded chrome color in panel, '
      'user-facing copy, and honesty lock guard',
      () {
        final themeSrc = File(
          'lib/workbench_editing_bay_theme.dart',
        ).readAsStringSync();
        final panelSrc = File(
          'lib/workbench_theme_switcher_panel.dart',
        ).readAsStringSync();

        for (final src in [themeSrc, panelSrc]) {
          expect(src, isNot(contains('package:flutter/material.dart')));
          expect(src, isNot(contains("import 'dart:io'")));
          expect(src, isNot(contains('dart:ffi')));
          expect(src, isNot(contains('dart:isolate')));
          expect(src, isNot(contains('dart:html')));
          expect(src, isNot(contains('package:studio_sdk/studio_sdk.dart')));
          expect(src, isNot(contains('DateTime.now')));
          expect(src, isNot(contains('Timer.')));
          expect(src, isNot(contains('showDialog')));
          expect(src, isNot(contains('AlertDialog')));
          expect(src, isNot(contains('SimpleDialog')));
          expect(src, isNot(contains('showModalBottomSheet')));
          expect(src, isNot(contains('剪映式')));
        }

        // Switcher panel must read all colors dynamically from EditingBayPalette (zero hardcoded Color(0x...)).
        expect(
          RegExp(r'Color\s*\(\s*0x[0-9A-Fa-f]+').hasMatch(panelSrc),
          isFalse,
          reason: 'workbench_theme_switcher_panel.dart must not hardcode hex colors',
        );
        expect(panelSrc, contains('EditingBayPalette.of(context)'));
        expect(panelSrc, contains('Clip.antiAlias'));
        expect(panelSrc, contains('liveRegion: true'));
      },
    );
  });
}
