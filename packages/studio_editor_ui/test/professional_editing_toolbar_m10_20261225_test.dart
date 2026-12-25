import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Future<void> _pumpToolbar(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  Size viewport = const Size(1280, 200),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: session,
          builder: (context, _) => ProfessionalEditingToolbar(
            controller: session.professional,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpFullShell(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  required Size viewport,
  required StudioPlatformUxKind kind,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      session: session,
      initialWidth: viewport.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M10: ProfessionalEditingToolbar touch targets and CapCut hierarchy', () {
    testWidgets(
      'T1: toolbar uses EditingBayTokens.surface + hairline borders, >=48dp height, and 3-cluster vertical dividers',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        await _pumpToolbar(tester, session);

        final toolbarFinder = find.byKey(const Key('pro-editing-toolbar'));
        expect(toolbarFinder, findsOneWidget);

        final toolbarBox = tester.widget<DecoratedBox>(toolbarFinder);
        final decoration = toolbarBox.decoration as BoxDecoration;
        expect(decoration.color, const Color(EditingBayTokens.surface));
        final border = decoration.border as Border;
        expect(border.top.color, const Color(EditingBayTokens.hairline));
        expect(border.bottom.color, const Color(EditingBayTokens.hairline));

        final toolbarSize = tester.getSize(toolbarFinder);
        expect(toolbarSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        expect(
          find.byKey(const Key('pro-toolbar-divider-modes')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pro-toolbar-divider-steps')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: all 13 interactive controls (5 edit modes + 8 actions) enforce >=48x48dp touch targets',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        await _pumpToolbar(tester, session, viewport: const Size(1600, 200));

        final controlKeys = <String>[
          for (final mode in ProfessionalEditMode.values)
            'pro-mode-${mode.name}',
          'pro-step-back',
          'pro-step',
          'pro-detach',
          'pro-relink',
          'pro-jcut',
          'pro-lcut',
          'pro-compound',
          'pro-sync',
        ];
        expect(controlKeys.length, 13);

        for (final keyName in controlKeys) {
          final finder = find.byKey(Key(keyName));
          expect(finder, findsOneWidget, reason: 'Missing control $keyName');
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName width ${size.width} < ${EditingBayTokens.minTouch}',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName height ${size.height} < ${EditingBayTokens.minTouch}',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: edit mode selection uses EditingBayTokens.accent and all actions run inline with zero modals',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        await _pumpToolbar(tester, session, viewport: const Size(1600, 200));

        for (final mode in ProfessionalEditMode.values) {
          final finder = find.byKey(Key('pro-mode-${mode.name}'));
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();

          expect(session.professional.mode, mode);
          final chip = tester.widget<ChoiceChip>(finder);
          expect(chip.selected, isTrue);
          expect(chip.selectedColor, const Color(EditingBayTokens.accent));
        }

        for (final keyName in const <String>[
          'pro-step-back',
          'pro-step',
          'pro-detach',
          'pro-relink',
          'pro-jcut',
          'pro-lcut',
          'pro-compound',
          'pro-sync',
        ]) {
          final finder = find.byKey(Key(keyName));
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(SimpleDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: full StudioDesktopShellApp renders across 4 viewports (1280x800, 390x844, 844x390, 844x360) with zero overflow and zero modals',
      (tester) async {
        final cases = <(Size, StudioPlatformUxKind)>[
          (const Size(1280, 800), StudioPlatformUxKind.linuxDesktop),
          (const Size(390, 844), StudioPlatformUxKind.mobileCompact),
          (const Size(844, 390), StudioPlatformUxKind.mobileCompact),
          (const Size(844, 360), StudioPlatformUxKind.mobileCompact),
        ];

        for (final (viewport, kind) in cases) {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          await _pumpFullShell(
            tester,
            session,
            viewport: viewport,
            kind: kind,
          );

          expect(
            find.byKey(const Key('pro-editing-toolbar')),
            findsOneWidget,
            reason: 'Toolbar missing at ${viewport.width}x${viewport.height}',
          );
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Unexpected overflow/exception at ${viewport.width}x${viewport.height}',
          );
        }
      },
    );

    test('T5: static Web-safe and redline guard on professional_workbench_panels.dart', () {
      final source = File('lib/professional_workbench_panels.dart').readAsStringSync();
      final fileForbidden = <RegExp>[
        RegExp(r"import\s+'dart:io'"),
        RegExp(r"import\s+'dart:ffi'"),
        RegExp(r"import\s+'dart:isolate'"),
        RegExp(r"import\s+'dart:html'"),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'Color\(0x'),
        RegExp(r'\bDateTime\.now\b'),
        RegExp(r'\bTimer\.'),
        RegExp(r'\bsyncLock\b'),
      ];
      for (final pattern in fileForbidden) {
        expect(
          pattern.hasMatch(source),
          isFalse,
          reason: 'Forbidden pattern ${pattern.pattern} matched in lib/professional_workbench_panels.dart',
        );
      }

      final startIdx = source.indexOf('class ProfessionalEditingToolbar');
      final endIdx = source.indexOf('class ProfessionalInspector');
      expect(startIdx, greaterThanOrEqualTo(0));
      expect(endIdx, greaterThan(startIdx));
      final toolbarSlice = source.substring(startIdx, endIdx);
      for (final modalPattern in <RegExp>[
        RegExp(r'\bshowDialog\b'),
        RegExp(r'\bAlertDialog\b'),
        RegExp(r'\bSimpleDialog\b'),
        RegExp(r'\bshowModalBottomSheet\b'),
      ]) {
        expect(
          modalPattern.hasMatch(toolbarSlice),
          isFalse,
          reason: 'Modal pattern ${modalPattern.pattern} matched in ProfessionalEditingToolbar',
        );
      }
    });
  });
}
