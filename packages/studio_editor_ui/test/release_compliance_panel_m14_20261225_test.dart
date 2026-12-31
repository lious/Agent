import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/release_compliance_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_release_compliance/studio_release_compliance.dart';

Widget _host(EditorComplianceController controller) => MaterialApp(
  theme: EditingBayTokens.themeData(),
  home: Scaffold(
    body: SingleChildScrollView(
      child: ReleaseCompliancePanel(controller: controller),
    ),
  ),
);

Future<void> _expandPanel(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('release-compliance-panel')));
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M14: ReleaseCompliancePanel dark hierarchy & >=48dp touch', () {
    testWidgets('T1: all region & action buttons satisfy >=48x48dp touch targets', (
      tester,
    ) async {
      final controller = EditorComplianceController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(controller));
      await _expandPanel(tester);

      final keys = <Key>[
        for (final region in ComplianceRegion.values)
          Key('compliance-region-${region.name}'),
        const Key('compliance-run-preflight'),
        const Key('compliance-mark-store-pass'),
        const Key('compliance-preview-redaction'),
        const Key('compliance-request-export'),
        const Key('compliance-request-deletion'),
      ];

      for (final key in keys) {
        final finder = find.byKey(key);
        expect(finder, findsOneWidget, reason: 'Missing button $key');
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
      'T2: active region button uses accent highlight and syncs summary badge',
      (tester) async {
        final controller = EditorComplianceController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller));
        await _expandPanel(tester);

        expect(
          find.byKey(const Key('compliance-active-summary-badge')),
          findsOneWidget,
        );

        final initialKey = Key('compliance-region-${controller.region.name}');
        final initialButton = tester.widget<OutlinedButton>(
          find.byKey(initialKey),
        );
        expect(
          initialButton.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );

        final targetRegion = ComplianceRegion.cn;
        await tester.ensureVisible(
          find.byKey(Key('compliance-region-${targetRegion.name}')),
        );
        await tester.tap(
          find.byKey(Key('compliance-region-${targetRegion.name}')),
        );
        await tester.pump();

        final activeButton = tester.widget<OutlinedButton>(
          find.byKey(Key('compliance-region-${targetRegion.name}')),
        );
        expect(
          activeButton.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('compliance-active-summary-badge')),
            matching: find.textContaining(controller.policy.label),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('compliance-run-preflight')),
        );
        await tester.tap(find.byKey(const Key('compliance-run-preflight')));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byKey(const Key('compliance-active-summary-badge')),
            matching: find.textContaining('Consistent'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: semantic feedback cards render inline & preserve all 4 permanent honesty locks',
      (tester) async {
        final controller = EditorComplianceController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller));
        await _expandPanel(tester);

        await tester.ensureVisible(
          find.byKey(const Key('compliance-run-preflight')),
        );
        await tester.tap(find.byKey(const Key('compliance-run-preflight')));
        await tester.pump();
        expect(
          find.byKey(const Key('compliance-preflight-result')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('compliance-preview-redaction')),
        );
        await tester.tap(find.byKey(const Key('compliance-preview-redaction')));
        await tester.pump();
        expect(
          find.byKey(const Key('compliance-redaction-preview')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('compliance-mark-store-pass')),
        );
        await tester.tap(find.byKey(const Key('compliance-mark-store-pass')));
        await tester.pump();
        expect(find.byKey(const Key('compliance-last-error')), findsOneWidget);

        expect(find.byKey(const Key('compliance-preflight-badge')), findsOneWidget);
        expect(controller.v022Claimed, isFalse);
        expect(controller.storeReviewPassed, isFalse);
        expect(controller.liveVendorConnected, isFalse);
        expect(controller.networkRequestCount, 0);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and zero dialogs across 1280x800, 390x844, 844x390',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final controller = EditorComplianceController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(_host(controller));
          await _expandPanel(tester);

          await tester.ensureVisible(
            find.byKey(const Key('compliance-run-preflight')),
          );
          await tester.tap(find.byKey(const Key('compliance-run-preflight')));
          await tester.pump();

          await tester.ensureVisible(
            find.byKey(const Key('compliance-preview-redaction')),
          );
          await tester.tap(
            find.byKey(const Key('compliance-preview-redaction')),
          );
          await tester.pump();

          await tester.ensureVisible(
            find.byKey(const Key('compliance-mark-store-pass')),
          );
          await tester.tap(find.byKey(const Key('compliance-mark-store-pass')));
          await tester.pump();

          expect(tester.takeException(), isNull, reason: 'Overflow at $size');
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
        }
      },
    );

    test(
      'T5: static Web-safe and design-token redline guard on release_compliance_panel.dart',
      () {
        final raw = File('lib/release_compliance_panel.dart').readAsStringSync();
        final codeOnly = raw
            .split('\n')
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
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found: $forbidden',
          );
        }
        expect(codeOnly.contains('EditingBayTokens.minTouch'), isTrue);
        expect(codeOnly.contains('EditingBayPalette.of(context)'), isTrue);
      expect(codeOnly.contains('palette.accent'), isTrue);
      },
    );
  });
}
