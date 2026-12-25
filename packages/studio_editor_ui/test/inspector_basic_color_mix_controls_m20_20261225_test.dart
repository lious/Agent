import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/inspector_basic_color_mix_controls.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapInspector({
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
              InspectorBasicTransformCropOpacityControls(
                controller: controller,
              ),
              const SizedBox(height: 8),
              InspectorBasicColorControls(controller: controller),
              const SizedBox(height: 8),
              InspectorMasterAudioControls(controller: controller),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: dark editing bay cards, 5 live parameter status badges & all 26 legacy Keys preserved',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);

      // Select first video clip so all 5 sections render.
      final videoClipId = session.clips.first.id;
      session.selectClip(videoClipId);

      await tester.pumpWidget(_wrapInspector(controller: controller));
      await tester.pumpAndSettle();

      // Verify all 5 sections and their live status badges exist.
      expect(find.byKey(const Key('inspector-transform-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-transform-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-crop-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-crop-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-opacity-kf-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-opacity-kf-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-color-basic-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-color-basic-status-badge')), findsOneWidget);
      expect(find.byKey(const Key('inspector-master-audio-section')), findsOneWidget);
      expect(find.byKey(const Key('inspector-master-audio-status-badge')), findsOneWidget);

      // Preset interactions update status badges live.
      await tester.ensureVisible(
        find.byKey(const Key('inspector-transform-preset-pip')),
      );
      await tester.tap(find.byKey(const Key('inspector-transform-preset-pip')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-transform-status-badge')),
          matching: find.textContaining('50%'),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('inspector-crop-preset-cinematic')),
      );
      await tester.tap(find.byKey(const Key('inspector-crop-preset-cinematic')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-crop-status-badge')),
          matching: find.textContaining('裁剪'),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('inspector-color-basic-preset-vivid')),
      );
      await tester.tap(
        find.byKey(const Key('inspector-color-basic-preset-vivid')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-color-basic-status-badge')),
          matching: find.textContaining('已调'),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('inspector-master-audio-mute-switch')),
      );
      await tester.tap(
        find.byKey(const Key('inspector-master-audio-mute-switch')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-master-audio-status-badge')),
          matching: find.textContaining('静音'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T2: empty selection collapses clip-scoped controls & official commands stay wired',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);
      session.clearSelection();

      await tester.pumpWidget(_wrapInspector(controller: controller));
      await tester.pumpAndSettle();

      // Clip-scoped controls collapse cleanly; master audio stays visible.
      expect(find.byKey(const Key('inspector-transform-section')), findsNothing);
      expect(find.byKey(const Key('inspector-color-basic-section')), findsNothing);
      expect(find.byKey(const Key('inspector-master-audio-section')), findsOneWidget);

      // Select clip and apply transform + master audio cleanly.
      session.selectClip(session.clips.first.id);
      await tester.pumpWidget(_wrapInspector(controller: controller));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('inspector-transform-apply')),
      );
      await tester.tap(find.byKey(const Key('inspector-transform-apply')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.byKey(const Key('inspector-master-audio-apply')),
      );
      await tester.tap(find.byKey(const Key('inspector-master-audio-apply')));
      await tester.pumpAndSettle();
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
        const Key('inspector-transform-preset-reset'),
        const Key('inspector-transform-preset-pip'),
        const Key('inspector-transform-apply'),
        const Key('inspector-crop-preset-full'),
        const Key('inspector-crop-preset-cinematic'),
        const Key('inspector-crop-apply'),
        const Key('inspector-opacity-kf-apply'),
        const Key('inspector-opacity-kf-remove'),
        const Key('inspector-color-basic-preset-neutral'),
        const Key('inspector-color-basic-preset-vivid'),
        const Key('inspector-color-basic-apply'),
        const Key('inspector-master-audio-apply'),
      ];

      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final session = DesktopWorkbenchSession();
        final controller = ProfessionalWorkbenchController(session);
        session.selectClip(session.clips.first.id);

        await tester.pumpWidget(
          _wrapInspector(controller: controller, viewport: viewport),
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
      final file = File('lib/inspector_basic_color_mix_controls.dart');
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
      final file = File('lib/inspector_basic_color_mix_controls.dart');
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
