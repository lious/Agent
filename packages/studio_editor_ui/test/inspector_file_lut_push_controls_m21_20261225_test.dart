import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapM21({
  required ProfessionalWorkbenchController controller,
  Size viewport = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: viewport),
      child: Scaffold(
        backgroundColor: const Color(EditingBayTokens.canvas),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InspectorFileLutControls(controller: controller),
              const SizedBox(height: 8),
              InspectorPushTransitionControls(controller: controller),
              const SizedBox(height: 8),
              InspectorSlideTransitionControls(controller: controller),
              const SizedBox(height: 8),
              InspectorWipeTransitionControls(controller: controller),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: dark editing bay cards, 4 live status badges & direction updates',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);
      session.selectClip(session.clips.first.id);

      await tester.pumpWidget(_wrapM21(controller: controller));
      await tester.pumpAndSettle();

      // 4 sections & 4 live status badges exist.
      expect(find.byKey(const Key('inspector-file-lut-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-file-lut-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-push-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-push-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-slide-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-slide-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-wipe-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-wipe-status-badge')), findsOneWidget);

      // Tapping right direction on Push updates its live status badge.
      await tester.ensureVisible(
        find.byKey(const Key('inspector-push-dir-right')),
      );
      await tester.tap(find.byKey(const Key('inspector-push-dir-right')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-push-status-badge')),
          matching: find.textContaining('向右'),
        ),
        findsOneWidget,
      );

      // Tapping up direction on Slide updates its live status badge.
      await tester.ensureVisible(
        find.byKey(const Key('inspector-slide-dir-up')),
      );
      await tester.tap(find.byKey(const Key('inspector-slide-dir-up')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-slide-status-badge')),
          matching: find.textContaining('向上'),
        ),
        findsOneWidget,
      );

      // Tapping down direction on Wipe updates its live status badge.
      await tester.ensureVisible(
        find.byKey(const Key('inspector-wipe-dir-down')),
      );
      await tester.tap(find.byKey(const Key('inspector-wipe-dir-down')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-wipe-status-badge')),
          matching: find.textContaining('向下'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T2: empty selection & official LUT / transition buttons stay wired with inline feedback',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);
      session.clearSelection();

      await tester.pumpWidget(_wrapM21(controller: controller));
      await tester.pumpAndSettle();

      // Empty selection shows honest inline state without throwing.
      expect(find.byKey(const Key('inspector-push-pair')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Clicking apply with empty selection surfaces inline error cleanly.
      await tester.ensureVisible(find.byKey(const Key('inspector-push-apply')));
      await tester.tap(find.byKey(const Key('inspector-push-apply')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-push-error')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Clicking LUT apply with empty paste surfaces inline error cleanly.
      await tester.ensureVisible(
        find.byKey(const Key('inspector-file-lut-pick')),
      );
      await tester.tap(find.byKey(const Key('inspector-file-lut-pick')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-file-lut-error')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
    (tester) async {
      final viewports = <Size>[
        const Size(1280, 800),
        const Size(390, 844),
        const Size(844, 390),
      ];

      final touchKeys = <Key>[
        const Key('inspector-file-lut-pick'),
        const Key('inspector-file-lut-clear'),
        const Key('inspector-push-dir-left'),
        const Key('inspector-push-dir-right'),
        const Key('inspector-push-apply'),
        const Key('inspector-push-remove'),
        const Key('inspector-slide-dir-left'),
        const Key('inspector-slide-apply'),
        const Key('inspector-slide-remove'),
        const Key('inspector-wipe-dir-left'),
        const Key('inspector-wipe-apply'),
        const Key('inspector-wipe-remove'),
      ];

      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final session = DesktopWorkbenchSession();
        final controller = ProfessionalWorkbenchController(session);
        session.selectClip(session.clips.first.id);

        await tester.pumpWidget(
          _wrapM21(controller: controller, viewport: viewport),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'overflow at $viewport');

        for (final key in touchKeys) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48dp at $viewport',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48dp at $viewport',
          );
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  test(
    'T4: closed-items boundary guard (no ExplicitSourceCaptionCrop, syncLock, SetAudioTrackState)',
    () {
      final file = File('lib/inspector_file_lut_push_controls.dart');
      expect(file.existsSync(), isTrue);
      final codeOnly = file
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');

      expect(codeOnly, isNot(contains('ExplicitSourceCaptionCrop')));
      expect(codeOnly, isNot(contains('syncLock')));
      expect(codeOnly, isNot(contains('SetAudioTrackState')));
    },
  );

  test(
    'T5: static Web-safe & EditingBayTokens UI redline guard',
    () {
      final file = File('lib/inspector_file_lut_push_controls.dart');
      expect(file.existsSync(), isTrue);
      final src = file.readAsStringSync();

      final forbidden = <RegExp>[
        RegExp(r'Color\(0x'),
        RegExp(r'\bshowDialog\b'),
        RegExp(r'\bAlertDialog\b'),
        RegExp(r'\bSimpleDialog\b'),
        RegExp(r'\bshowModalBottomSheet\b'),
        RegExp(r"import\s+'dart:io'"),
        RegExp(r"import\s+'dart:ffi'"),
        RegExp(r"import\s+'dart:isolate'"),
        RegExp(r"import\s+'dart:html'"),
        RegExp(r"import\s+'package:flutter/material\.dart'"),
        RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
        RegExp(r'\bDateTime\.now\b'),
        RegExp(r'\bTimer\.'),
      ];
      for (final pattern in forbidden) {
        expect(
          pattern.hasMatch(src),
          isFalse,
          reason: 'Forbidden pattern matched: ${pattern.pattern}',
        );
      }
      expect(src, contains('EditingBayTokens'));
      expect(src, contains('EditingBayTokens.minTouch'));
      expect(src, contains('EditingBayTokens.cardRadius'));
    },
  );
}
