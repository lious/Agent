import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Widget _themedHost(
  EditingBayThemeController controller,
  Widget child,
) {
  return MaterialApp(
    home: WorkbenchThemeHost(
      controller: controller,
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

DesktopWorkbenchSession _makeSession() => DesktopWorkbenchSession();

void main() {
  group('Slice X42: Cross-Device Panels Dynamic Skin & X41 Telemetry Card', () {
    testWidgets(
      'T1: CrossDeviceProjectHandoffPanel updates surfaces & contrast live across darkPro, lightStudio, highContrastDark, highContrastLight',
      (tester) async {
        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);
        final session = _makeSession();

        await tester.pumpWidget(
          _themedHost(
            controller,
            CrossDeviceProjectHandoffPanel(session: session),
          ),
        );
        await tester.pumpAndSettle();

        final panelFinder = find.byKey(CrossDeviceProjectHandoffPanel.panelKey);
        expect(panelFinder, findsOneWidget);

        // Default darkPro keeps exact dark surface
        final darkPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        final darkMat = tester.widget<Material>(
          find.descendant(of: panelFinder, matching: find.byType(Material)).first,
        );
        expect(darkMat.color, darkPalette.surfaceColor);

        // Switch to lightStudio -> surface updates & WCAG AA >= 4.5:1
        controller.setSkinMode(EditingBaySkinMode.lightStudio);
        await tester.pumpAndSettle();
        final lightPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        final lightMat = tester.widget<Material>(
          find.descendant(of: panelFinder, matching: find.byType(Material)).first,
        );
        expect(lightMat.color, lightPalette.surfaceColor);
        expect(
          WorkbenchVisualAuditor.contrastRatio(
            lightPalette.textPrimary,
            lightPalette.surface,
          ),
          greaterThanOrEqualTo(4.5),
        );

        // Switch to highContrastLight -> WCAG AAA >= 7.0:1
        controller.setSkinMode(EditingBaySkinMode.highContrastLight);
        await tester.pumpAndSettle();
        final hcLightPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.highContrastLight,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        final hcLightMat = tester.widget<Material>(
          find.descendant(of: panelFinder, matching: find.byType(Material)).first,
        );
        expect(hcLightMat.color, hcLightPalette.surfaceColor);
        expect(
          WorkbenchVisualAuditor.contrastRatio(
            hcLightPalette.textPrimary,
            hcLightPalette.surface,
          ),
          greaterThanOrEqualTo(7.0),
        );

        // Switch to highContrastDark
        controller.setSkinMode(EditingBaySkinMode.highContrastDark);
        await tester.pumpAndSettle();
        final hcDarkPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.highContrastDark,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        final hcDarkMat = tester.widget<Material>(
          find.descendant(of: panelFinder, matching: find.byType(Material)).first,
        );
        expect(hcDarkMat.color, hcDarkPalette.surfaceColor);
      },
    );

    testWidgets(
      'T2: CrossDeviceDispatchDiagnosticsDock updates surfaces & contrast live across all 4 skins and accent presets',
      (tester) async {
        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _themedHost(
            controller,
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-x42-t2',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              initiallyExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dockFinder = find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey);
        expect(dockFinder, findsOneWidget);

        for (final skin in EditingBaySkinMode.values) {
          controller.setSkinMode(skin);
          controller.setAccentPreset(EditingBayAccentPreset.values.last);
          await tester.pumpAndSettle();
          final expected = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.values.last,
          );
          final surfaceContainers = find.descendant(
            of: dockFinder,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color ==
                      expected.surfaceColor,
            ),
          );
          expect(surfaceContainers, findsWidgets);
          final minRatio =
              skin == EditingBaySkinMode.highContrastLight ||
                  skin == EditingBaySkinMode.highContrastDark
              ? 7.0
              : 4.5;
          expect(
            WorkbenchVisualAuditor.contrastRatio(
              expected.textPrimary,
              expected.surface,
            ),
            greaterThanOrEqualTo(minRatio),
          );
        }
      },
    );

    testWidgets(
      'T3: CrossDeviceDispatchDiagnosticsDock renders X41 batchProgressSnapshotJson telemetry card and fails closed on forged directRtcAvailable=true or malformed payload',
      (tester) async {
        final controller = EditingBayThemeController();
        addTearDown(controller.dispose);

        final validTelemetry = <String, Object?>{
          'batchOperationId': 'op-x41-live',
          'sequence': 6,
          'totalChunks': 4,
          'completedChunks': 3,
          'failedChunks': 0,
          'inFlightChunks': 1,
          'remoteChunks': 3,
          'localFallbackChunks': 0,
          'resumedSkippedChunks': 0,
          'cancelledChunks': 0,
          'circuitStates': <String, Object?>{
            'peer-gpu': 'closed',
            'peer-cpu': 'halfOpen',
          },
          'directRtcAvailable': false,
        };

        await tester.pumpWidget(
          _themedHost(
            controller,
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-x42-t3',
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 2,
              initiallyExpanded: true,
              batchProgressSnapshotJson: validTelemetry,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.batchProgressCardKey),
          findsOneWidget,
        );
        expect(find.textContaining('op-x41-live'), findsOneWidget);
        expect(find.textContaining('3/4'), findsOneWidget);
        expect(find.textContaining('peer-gpu'), findsOneWidget);

        // Forged directRtcAvailable: true -> fail-closed alert, never renders telemetry card
        final forgedTelemetry = <String, Object?>{
          ...validTelemetry,
          'directRtcAvailable': true,
        };
        await tester.pumpWidget(
          _themedHost(
            controller,
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-x42-t3',
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 2,
              initiallyExpanded: true,
              batchProgressSnapshotJson: forgedTelemetry,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.batchProgressCardKey),
          findsNothing,
        );
        expect(
          find.byKey(
            CrossDeviceDispatchDiagnosticsDock.batchProgressPolicyAlertKey,
          ),
          findsOneWidget,
        );

        // Malformed payload -> fail-closed alert
        await tester.pumpWidget(
          _themedHost(
            controller,
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-x42-t3',
              localRole: ComputeSessionRole.coordinator,
              connectedPeerCount: 2,
              initiallyExpanded: true,
              batchProgressSnapshotJson: <String, Object?>{'sequence': -1},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.batchProgressCardKey),
          findsNothing,
        );
        expect(
          find.byKey(
            CrossDeviceDispatchDiagnosticsDock.batchProgressPolicyAlertKey,
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 1280x800, 390x844, 844x390 under lightStudio',
      (tester) async {
        final controller = EditingBayThemeController()
          ..setSkinMode(EditingBaySkinMode.lightStudio);
        addTearDown(controller.dispose);
        final session = _makeSession();

        final validTelemetry = <String, Object?>{
          'batchOperationId': 'op-x41-vp',
          'sequence': 4,
          'totalChunks': 2,
          'completedChunks': 2,
          'failedChunks': 0,
          'inFlightChunks': 0,
          'remoteChunks': 2,
          'localFallbackChunks': 0,
          'resumedSkippedChunks': 0,
          'cancelledChunks': 0,
          'circuitStates': <String, Object?>{'peer-a': 'closed'},
          'directRtcAvailable': false,
        };

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _themedHost(
              controller,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CrossDeviceProjectHandoffPanel(session: session),
                  CrossDeviceDispatchDiagnosticsDock(
                    sessionId: 'sess-x42-vp',
                    localRole: ComputeSessionRole.coordinator,
                    connectedPeerCount: 1,
                    initiallyExpanded: true,
                    batchProgressSnapshotJson: validTelemetry,
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );

    test(
      'T5: static redline & zero-residual static EditingBayTokens color guard on both cross-device panels',
      () {
        final colorTokens = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled)\b',
        );
        for (final relPath in const [
          'lib/cross_device_project_handoff_panel.dart',
          'lib/cross_device_dispatch_diagnostics_dock.dart',
        ]) {
          final src = File(relPath).readAsStringSync();
          expect(colorTokens.hasMatch(src), isFalse, reason: 'residual static color in $relPath');
          expect(src.contains('Color(0x'), isFalse, reason: 'hardcoded Color(0x in $relPath');
          expect(src.contains('package:flutter/material.dart'), isFalse);
          expect(src.contains('package:studio_peer_io/'), isFalse);
          expect(src.contains('DateTime.now'), isFalse);
          expect(src.contains('Timer.'), isFalse);
          expect(src.contains('showDialog'), isFalse);
          expect(src.contains('AlertDialog'), isFalse);
        }
      },
    );
  });
}
