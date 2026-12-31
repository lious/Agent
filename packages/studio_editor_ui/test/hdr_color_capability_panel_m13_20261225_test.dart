import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_editor_ui/hdr_color_capability_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _host(EditorHdrColorController controller) => MaterialApp(
  theme: EditingBayTokens.themeData().copyWith(
    splashFactory: NoSplash.splashFactory,
  ),
  home: Scaffold(
    body: SingleChildScrollView(
      child: HdrColorCapabilityPanel(controller: controller),
    ),
  ),
);

Future<void> _pumpAt(
  WidgetTester tester,
  EditorHdrColorController controller,
  Size viewport,
) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(controller));
}

Future<void> _expandPanel(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('hdr-color-capability-panel')));
  await tester.pumpAndSettle();
}

Color? _buttonBackground(WidgetTester tester, Key key) {
  final button = tester.widget<OutlinedButton>(find.byKey(key));
  return button.style?.backgroundColor?.resolve(<WidgetState>{});
}

void main() {
  group('Slice M13: HdrColorCapabilityPanel dark hierarchy & >=48dp touch', () {
    testWidgets('T1: all 7 interactive buttons satisfy >=48x48dp touch target', (
      tester,
    ) async {
      final controller = EditorHdrColorController();
      addTearDown(controller.dispose);

      await _pumpAt(tester, controller, const Size(1280, 1200));
      await _expandPanel(tester);

      const buttonKeys = <Key>[
        Key('hdr-operator-reinhard'),
        Key('hdr-operator-hable'),
        Key('hdr-operator-bt2390Eetf'),
        Key('hdr-target-100'),
        Key('hdr-target-203'),
        Key('hdr-preview-sdr'),
        Key('hdr-export-sdr'),
      ];

      for (final key in buttonKeys) {
        final finder = find.byKey(key);
        expect(finder, findsOneWidget, reason: 'missing $key');
        final size = tester.getSize(finder);
        expect(
          size.width,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: '$key width ${size.width} < ${EditingBayTokens.minTouch}',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: '$key height ${size.height} < ${EditingBayTokens.minTouch}',
        );
      }
    });

    testWidgets(
      'T2: active operator/target highlight and hdr-active-summary-badge sync',
      (tester) async {
        final controller = EditorHdrColorController();
        addTearDown(controller.dispose);

        await _pumpAt(tester, controller, const Size(1280, 1200));
        await _expandPanel(tester);

        expect(
          find.byKey(const Key('hdr-active-summary-badge')),
          findsOneWidget,
        );
        expect(
          _buttonBackground(tester, const Key('hdr-operator-bt2390Eetf')),
          equals(const Color(EditingBayTokens.accent)),
        );
        expect(
          _buttonBackground(tester, const Key('hdr-operator-reinhard')),
          equals(const Color(EditingBayTokens.surfaceRaised)),
        );
        expect(
          _buttonBackground(tester, const Key('hdr-target-100')),
          equals(const Color(EditingBayTokens.accent)),
        );
        expect(
          _buttonBackground(tester, const Key('hdr-target-203')),
          equals(const Color(EditingBayTokens.surfaceRaised)),
        );

        await tester.ensureVisible(
          find.byKey(const Key('hdr-operator-reinhard')),
        );
        await tester.tap(find.byKey(const Key('hdr-operator-reinhard')));
        await tester.pump();

        await tester.ensureVisible(find.byKey(const Key('hdr-target-203')));
        await tester.tap(find.byKey(const Key('hdr-target-203')));
        await tester.pump();

        expect(
          _buttonBackground(tester, const Key('hdr-operator-reinhard')),
          equals(const Color(EditingBayTokens.accent)),
        );
        expect(
          _buttonBackground(tester, const Key('hdr-operator-bt2390Eetf')),
          equals(const Color(EditingBayTokens.surfaceRaised)),
        );
        expect(
          _buttonBackground(tester, const Key('hdr-target-203')),
          equals(const Color(EditingBayTokens.accent)),
        );
        expect(
          _buttonBackground(tester, const Key('hdr-target-100')),
          equals(const Color(EditingBayTokens.surfaceRaised)),
        );

        final badgeText = find.descendant(
          of: find.byKey(const Key('hdr-active-summary-badge')),
          matching: find.textContaining('Reinhard'),
        );
        expect(badgeText, findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('hdr-active-summary-badge')),
            matching: find.textContaining('203 nits'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('hdr-tonemap-confirm')),
        );
        await tester.tap(find.byKey(const Key('hdr-tonemap-confirm')));
        await tester.pump();

        expect(
          find.descendant(
            of: find.byKey(const Key('hdr-active-summary-badge')),
            matching: find.textContaining('Confirmed'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: inline error/readout frames keep all 4 permanent HDR honesty locks false',
      (tester) async {
        final controller = EditorHdrColorController();
        addTearDown(controller.dispose);

        await _pumpAt(tester, controller, const Size(1280, 1200));
        await _expandPanel(tester);

        await tester.ensureVisible(find.byKey(const Key('hdr-preview-sdr')));
        await tester.tap(find.byKey(const Key('hdr-preview-sdr')));
        await tester.pump();

        expect(find.byKey(const Key('hdr-tonemap-error')), findsOneWidget);
        expect(find.text(hdrTonemapConfirmationRequired), findsOneWidget);
        expect(controller.i059Claimed, isFalse);
        expect(controller.v006Claimed, isFalse);
        expect(controller.appearanceQualified, isFalse);
        expect(controller.hdrDisplayVerifiedOnHost, isFalse);

        await tester.ensureVisible(
          find.byKey(const Key('hdr-tonemap-confirm')),
        );
        await tester.tap(find.byKey(const Key('hdr-tonemap-confirm')));
        await tester.pump();

        await tester.ensureVisible(find.byKey(const Key('hdr-preview-sdr')));
        await tester.tap(find.byKey(const Key('hdr-preview-sdr')));
        await tester.pump();

        expect(find.byKey(const Key('hdr-eetf-readout')), findsOneWidget);
        expect(find.byKey(const Key('i059-honesty-badge')), findsOneWidget);
        expect(controller.i059Claimed, isFalse);
        expect(controller.v006Claimed, isFalse);
        expect(controller.appearanceQualified, isFalse);
        expect(controller.hdrDisplayVerifiedOnHost, isFalse);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow and zero dialogs',
      (tester) async {
        for (final viewport in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          final controller = EditorHdrColorController();
          addTearDown(controller.dispose);

          await _pumpAt(tester, controller, viewport);
          await _expandPanel(tester);

          await tester.ensureVisible(find.byKey(const Key('hdr-preview-sdr')));
          await tester.tap(find.byKey(const Key('hdr-preview-sdr')));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'error @ $viewport');

          await tester.ensureVisible(
            find.byKey(const Key('hdr-tonemap-confirm')),
          );
          await tester.tap(find.byKey(const Key('hdr-tonemap-confirm')));
          await tester.pump();

          await tester.ensureVisible(find.byKey(const Key('hdr-preview-sdr')));
          await tester.tap(find.byKey(const Key('hdr-preview-sdr')));
          await tester.pump();

          expect(tester.takeException(), isNull, reason: 'readout @ $viewport');
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );

    test('T5: static Web-safe and UI redline guard on hdr_color_capability_panel.dart', () {
      final source = File('lib/hdr_color_capability_panel.dart')
          .readAsLinesSync()
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'Timer.',
        'DateTime.now',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found in hdr_color_capability_panel.dart: $forbidden',
        );
      }

      expect(source.contains('EditingBayTokens.minTouch'), isTrue);
      expect(source.contains('EditingBayPalette.of(context)'), isTrue);
      expect(source.contains('palette.accent'), isTrue);
      expect(source.contains('palette.statusError'), isTrue);
      expect(source.contains('palette.statusOk'), isTrue);
    });
  });
}
