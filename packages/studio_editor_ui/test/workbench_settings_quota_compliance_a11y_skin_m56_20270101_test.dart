import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cloud_jobs_quota_panel.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';
import 'package:studio_editor_ui/release_compliance_panel.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

Set<int> _collectRenderedColors(WidgetTester tester, Finder root) {
  final out = <int>{};
  for (final widget in tester.widgetList(
    find.descendant(of: root, matching: find.byWidgetPredicate((_) => true)),
  )) {
    if (widget is Material && widget.color != null) {
      out.add(widget.color!.toARGB32());
      final shape = widget.shape;
      if (shape is RoundedRectangleBorder) {
        out.add(shape.side.color.toARGB32());
      }
    } else if (widget is Container) {
      if (widget.color != null) out.add(widget.color!.toARGB32());
      final dec = widget.decoration;
      if (dec is BoxDecoration) {
        if (dec.color != null) out.add(dec.color!.toARGB32());
        final border = dec.border;
        if (border is Border) {
          out.add(border.top.color.toARGB32());
          out.add(border.bottom.color.toARGB32());
        }
      }
    } else if (widget is DecoratedBox) {
      final dec = widget.decoration;
      if (dec is BoxDecoration) {
        if (dec.color != null) out.add(dec.color!.toARGB32());
        final border = dec.border;
        if (border is Border) {
          out.add(border.top.color.toARGB32());
          out.add(border.bottom.color.toARGB32());
        }
      }
    } else if (widget is Text && widget.style?.color != null) {
      out.add(widget.style!.color!.toARGB32());
    } else if (widget is Icon && widget.color != null) {
      out.add(widget.color!.toARGB32());
    } else if (widget is ButtonStyleButton) {
      final bg = widget.style?.backgroundColor?.resolve(<WidgetState>{});
      if (bg != null) out.add(bg.toARGB32());
      final side = widget.style?.side?.resolve(<WidgetState>{});
      if (side != null) out.add(side.color.toARGB32());
    } else if (widget is ChoiceChip) {
      if (widget.selectedColor != null) {
        out.add(widget.selectedColor!.toARGB32());
      }
      if (widget.backgroundColor != null) {
        out.add(widget.backgroundColor!.toARGB32());
      }
    } else if (widget is Switch) {
      if (widget.activeThumbColor != null) {
        out.add(widget.activeThumbColor!.toARGB32());
      }
    }
  }
  return out;
}

Widget _wrapWithController(EditingBayThemeController theme, Widget child) {
  return ListenableBuilder(
    listenable: theme,
    builder: (context, _) => MaterialApp(
      theme: theme.themeData,
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  group(
    'Slice M56: ModelRuntime / CloudQuota / ReleaseCompliance / LocaleA11y Dynamic Skin',
    () {
      testWidgets(
        'T1: all 4 panels dynamically track all 4 EditingBaySkinMode values',
        (tester) async {
          final theme = EditingBayThemeController();
          final cloudCtrl = EditorCloudGatewayController();
          final compCtrl = EditorComplianceController();
          final a11yCtrl = EditorLocaleA11yController();
          addTearDown(() {
            cloudCtrl.dispose();
            compCtrl.dispose();
            a11yCtrl.dispose();
          });

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m56-runtime-host'),
                    width: 480,
                    child: Phase7ModelRuntimeSettingsCard(
                      profile: StudioPlatformUxProfile.forKind(
                        StudioPlatformUxKind.linuxDesktop,
                      ),
                    ),
                  ),
                  SizedBox(
                    key: const Key('m56-cloud-host'),
                    width: 480,
                    child: CloudJobsQuotaPanel(controller: cloudCtrl),
                  ),
                  SizedBox(
                    key: const Key('m56-compliance-host'),
                    width: 480,
                    child: ReleaseCompliancePanel(controller: compCtrl),
                  ),
                  SizedBox(
                    key: const Key('m56-a11y-host'),
                    width: 480,
                    child: LocaleAccessibilityPanel(controller: a11yCtrl),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();

          for (final mode in EditingBaySkinMode.values) {
            theme.setSkinMode(mode);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            final p = theme.palette;

            for (final key in const [
              Key('m56-runtime-host'),
              Key('m56-cloud-host'),
              Key('m56-compliance-host'),
              Key('m56-a11y-host'),
            ]) {
              final colors = _collectRenderedColors(tester, find.byKey(key));
              expect(
                colors.contains(p.surface) || colors.contains(p.surfaceRaised),
                isTrue,
                reason: '$key must reflect ${mode.name} surface',
              );
            }
          }
        },
      );

      testWidgets(
        'T2: all 4 accent presets (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
        (tester) async {
          final theme = EditingBayThemeController();
          final cloudCtrl = EditorCloudGatewayController();
          final compCtrl = EditorComplianceController();
          final a11yCtrl = EditorLocaleA11yController();
          addTearDown(() {
            cloudCtrl.dispose();
            compCtrl.dispose();
            a11yCtrl.dispose();
          });

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m56-accent-runtime'),
                    width: 480,
                    child: Phase7ModelRuntimeSettingsCard(
                      profile: StudioPlatformUxProfile.forKind(
                        StudioPlatformUxKind.linuxDesktop,
                      ),
                    ),
                  ),
                  SizedBox(
                    key: const Key('m56-accent-cloud'),
                    width: 480,
                    child: CloudJobsQuotaPanel(controller: cloudCtrl),
                  ),
                  SizedBox(
                    key: const Key('m56-accent-compliance'),
                    width: 480,
                    child: ReleaseCompliancePanel(controller: compCtrl),
                  ),
                  SizedBox(
                    key: const Key('m56-accent-a11y'),
                    width: 480,
                    child: LocaleAccessibilityPanel(controller: a11yCtrl),
                  ),
                ],
              ),
            ),
          );
          tester.view.physicalSize = const Size(1280, 3200);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          await tester.pump();
          await tester.tap(find.byKey(const Key('cloud-jobs-quota-panel')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('release-compliance-panel')));
          await tester.pumpAndSettle();
          final a11yTile = find.descendant(
            of: find.byKey(const Key('m56-accent-a11y')),
            matching: find.byType(ExpansionTile),
          );
          if (a11yTile.evaluate().isNotEmpty) {
            await tester.tap(a11yTile.first);
            await tester.pumpAndSettle();
          }

          for (final accent in EditingBayAccentPreset.values) {
            theme.setAccentPreset(accent);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            final expectedAccent = theme.palette.accent;
            for (final key in const [
              Key('m56-accent-runtime'),
              Key('m56-accent-cloud'),
              Key('m56-accent-compliance'),
              Key('m56-accent-a11y'),
            ]) {
              final colors = _collectRenderedColors(tester, find.byKey(key));
              expect(
                colors.contains(expectedAccent),
                isTrue,
                reason: '$key must render ${accent.name} accent color',
              );
            }
          }
        },
      );

      testWidgets(
        'T3: lightStudio >= 4.5:1 AA & highContrastLight >= 7.0:1 AAA real contrast with zero darkPro residuals',
        (tester) async {
          final theme = EditingBayThemeController();
          final cloudCtrl = EditorCloudGatewayController();
          final compCtrl = EditorComplianceController();
          final a11yCtrl = EditorLocaleA11yController();
          addTearDown(() {
            cloudCtrl.dispose();
            compCtrl.dispose();
            a11yCtrl.dispose();
          });

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                key: const Key('m56-contrast-root'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Phase7ModelRuntimeSettingsCard(
                    profile: StudioPlatformUxProfile.forKind(
                      StudioPlatformUxKind.linuxDesktop,
                    ),
                  ),
                  CloudJobsQuotaPanel(controller: cloudCtrl),
                  ReleaseCompliancePanel(controller: compCtrl),
                  LocaleAccessibilityPanel(controller: a11yCtrl),
                ],
              ),
            ),
          );

          for (final entry in <(EditingBaySkinMode, double)>[
            (EditingBaySkinMode.lightStudio, 4.5),
            (EditingBaySkinMode.highContrastLight, 7.0),
          ]) {
            theme.setSkinMode(entry.$1);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            final p = theme.palette;
            expect(
              WorkbenchVisualAuditor.contrastRatio(p.textPrimary, p.surface),
              greaterThanOrEqualTo(entry.$2),
            );
            final colors = _collectRenderedColors(
              tester,
              find.byKey(const Key('m56-contrast-root')),
            );
            expect(colors.contains(EditingBayTokens.surface), isFalse);
            expect(colors.contains(EditingBayTokens.surfaceRaised), isFalse);
          }
        },
      );

      testWidgets(
        'T4: zero RenderFlex overflow & zero dialogs across 1280x800, 390x844, 844x390 under lightStudio',
        (tester) async {
          final theme = EditingBayThemeController()
            ..setSkinMode(EditingBaySkinMode.lightStudio);
          final cloudCtrl = EditorCloudGatewayController();
          final compCtrl = EditorComplianceController();
          final a11yCtrl = EditorLocaleA11yController();
          addTearDown(() {
            cloudCtrl.dispose();
            compCtrl.dispose();
            a11yCtrl.dispose();
          });

          for (final vp in const [
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(
              _wrapWithController(
                theme,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Phase7ModelRuntimeSettingsCard(
                      profile: StudioPlatformUxProfile.forKind(
                        StudioPlatformUxKind.linuxDesktop,
                      ),
                    ),
                    CloudJobsQuotaPanel(controller: cloudCtrl),
                    ReleaseCompliancePanel(controller: compCtrl),
                    LocaleAccessibilityPanel(controller: a11yCtrl),
                  ],
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'No overflow at $vp');
            expect(find.byType(Dialog), findsNothing);
          }
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
        },
      );

      test(
        'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 M56 files',
        () {
          final staticColorPattern = RegExp(
            r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|disabled|statusOk|statusWarn|statusError|statusInfo)\b',
          );
          for (final rel in const [
            'lib/phase7_model_runtime_settings.dart',
            'lib/cloud_jobs_quota_panel.dart',
            'lib/release_compliance_panel.dart',
            'lib/locale_accessibility_panel.dart',
          ]) {
            final src = File(rel).readAsStringSync();
            expect(
              staticColorPattern.allMatches(src).length,
              0,
              reason: '$rel must have zero residual static EditingBayTokens color refs',
            );
            expect(src.contains('EditingBayPalette.of(context)'), isTrue, reason: rel);
            expect(src.contains('package:flutter/material.dart'), isFalse, reason: rel);
            expect(src.contains("import 'dart:io'"), isFalse, reason: rel);
            expect(src.contains('dart:ffi'), isFalse, reason: rel);
            expect(src.contains('showDialog('), isFalse, reason: rel);
            expect(src.contains('AlertDialog('), isFalse, reason: rel);
            expect(src.contains('showModalBottomSheet('), isFalse, reason: rel);
            expect(src.contains('DateTime.now'), isFalse, reason: rel);
            expect(src.contains('Timer.'), isFalse, reason: rel);
            expect(src.contains('剪映式'), isFalse, reason: rel);
          }
        },
      );
    },
  );
}
