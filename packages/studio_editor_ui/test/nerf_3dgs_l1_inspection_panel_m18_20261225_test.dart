import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/nerf_3dgs_l1_inspection_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const _sample3dgsPly = '''ply
format binary_little_endian 1.0
element vertex 1234
property float x
property float y
property float z
property float f_dc_0
property float f_dc_1
property float f_dc_2
property float opacity
property float scale_0
property float scale_1
property float scale_2
property float rot_0
property float rot_1
property float rot_2
property float rot_3
end_header
''';

const _truncatedPly = '''ply
format ascii 1.0
element vertex 9
property float x
''';

Future<void> _pumpPanel(
  WidgetTester tester, {
  Size viewport = const Size(1280, 800),
  Nerf3dgsHeaderTextPicker? picker,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Nerf3dgsL1InspectionPanel(headerTextPicker: picker),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M18: Nerf3dgsL1InspectionPanel dark hierarchy & touch polish', () {
    testWidgets(
      'T1: dark EditingBayTokens surface, initial status badge, L1 accent badge, and honesty lock',
      (tester) async {
        await _pumpPanel(tester);

        final panel = tester.widget<Material>(
          find.byKey(const Key('nerf3dgs-l1-panel')),
        );
        expect(panel.color, const Color(EditingBayTokens.surface));

        final badge = find.byKey(const Key('nerf3dgs-l1-status-badge'));
        expect(badge, findsOneWidget);
        expect(
          find.descendant(of: badge, matching: find.text('L1 就绪')),
          findsOneWidget,
        );

        final l1Chip = tester.widget<Material>(
          find.byKey(const Key('nerf3dgs-l1-chip-l1')),
        );
        expect(l1Chip.color, const Color(EditingBayTokens.accent));
        final l1Text = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('nerf3dgs-l1-chip-l1')),
            matching: find.byType(Text),
          ),
        );
        expect(l1Text.style?.color, const Color(EditingBayTokens.onAccent));

        expect(
          find.byKey(const Key('nerf3dgs-l1-refusal-banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('NERF_3DGS_RUNTIME_NOT_AVAILABLE'),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'T2: status badge tracks inspect success, refusal, L2 runtime refusal, and clear reset',
      (tester) async {
        await _pumpPanel(tester);
        final badge = find.byKey(const Key('nerf3dgs-l1-status-badge'));

        await tester.enterText(
          find.byKey(const Key('nerf3dgs-l1-paste')),
          _sample3dgsPly,
        );
        await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-inspect')));
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-inspect')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('nerf3dgs-l1-report')), findsOneWidget);
        expect(
          find.descendant(
            of: badge,
            matching: find.text('已检视 · gaussianSplatPly'),
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('nerf3dgs-l1-paste')),
          _truncatedPly,
        );
        await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-inspect')));
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-inspect')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: badge, matching: find.text('检视拒绝')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('nerf3dgs-l1-preview-neural')),
        );
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-preview-neural')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: badge, matching: find.text('运行时未开放')),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('nerf3dgs-l1-status'))).data,
          contains('NERF_3DGS_RUNTIME_NOT_AVAILABLE'),
        );
        expect(find.byType(AlertDialog), findsNothing);

        await tester.ensureVisible(
          find.byKey(const Key('nerf3dgs-l1-export-neural')),
        );
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-export-neural')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: badge, matching: find.text('运行时未开放')),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);

        await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-clear')));
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-clear')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: badge, matching: find.text('L1 就绪')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('nerf3dgs-l1-report')), findsNothing);
      },
    );

    testWidgets(
      'T3: host picker fills and updates badge; picker failure reports honest refusal',
      (tester) async {
        await _pumpPanel(tester, picker: () async => _sample3dgsPly);
        await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-pick')));
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-pick')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('nerf3dgs-l1-status-badge')),
            matching: find.text('已检视 · gaussianSplatPly'),
          ),
          findsOneWidget,
        );

        await _pumpPanel(
          tester,
          picker: () async => throw StateError('picker read error'),
        );
        await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-pick')));
        await tester.tap(find.byKey(const Key('nerf3dgs-l1-pick')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('nerf3dgs-l1-status-badge')),
            matching: find.text('检视拒绝'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('nerf3dgs-l1-status'))).data,
          contains('NERF_3DGS_UNRECOGNIZED_ASSET'),
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow and >=48x48dp touch targets',
      (tester) async {
        for (final viewport in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await _pumpPanel(
            tester,
            viewport: viewport,
            picker: () async => _sample3dgsPly,
          );
          await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-pick')));
          await tester.tap(find.byKey(const Key('nerf3dgs-l1-pick')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$viewport');

          for (final keyName in const [
            'nerf3dgs-l1-inspect',
            'nerf3dgs-l1-pick',
            'nerf3dgs-l1-clear',
            'nerf3dgs-l1-preview-neural',
            'nerf3dgs-l1-export-neural',
          ]) {
            final size = tester.getSize(find.byKey(Key(keyName)));
            expect(
              size.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$viewport $keyName width',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$viewport $keyName height',
            );
          }
        }
      },
    );

    test('T5: static Web-safe, EditingBayTokens, and UI redline guard', () {
      final raw = File('lib/nerf_3dgs_l1_inspection_panel.dart')
          .readAsStringSync();
      final code = raw
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final requiredToken in const [
        'EditingBayTokens.minTouch',
        'EditingBayPalette.of(context)',
        'palette.surface',
        'palette.surfaceRaised',
        'palette.accent',
      ]) {
        expect(code, contains(requiredToken), reason: 'missing $requiredToken');
      }

      for (final forbidden in const [
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(code, isNot(contains(forbidden)), reason: 'forbidden $forbidden');
      }
    });
  });
}
