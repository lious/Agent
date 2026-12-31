import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_cloud_ports/studio_cloud_ports.dart';
import 'package:studio_editor_ui/cloud_jobs_quota_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _host(EditorCloudGatewayController controller) => MaterialApp(
  theme: EditingBayTokens.themeData(),
  home: Scaffold(
    body: SingleChildScrollView(
      child: CloudJobsQuotaPanel(controller: controller),
    ),
  ),
);

Future<void> _expandPanel(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('cloud-jobs-quota-panel')));
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M15: CloudJobsQuotaPanel dark hierarchy & >=48dp touch', () {
    testWidgets('T1: all 4 workflow buttons satisfy >=48x48dp touch targets', (
      tester,
    ) async {
      final controller = EditorCloudGatewayController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(controller));
      await _expandPanel(tester);

      const keys = <Key>[
        Key('cloud-quote-image'),
        Key('cloud-confirm-quote'),
        Key('cloud-submit-job'),
        Key('cloud-dispatch-job'),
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
      'T2: Quote -> Confirm -> Submit -> Dispatch advances accent highlight & summary badge',
      (tester) async {
        final billing = SubscriptionService.demo();
        await billing.purchase('sku-cloud-credits');
        final controller = EditorCloudGatewayController(billing: billing);
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller));
        await _expandPanel(tester);

        expect(
          find.byKey(const Key('cloud-active-summary-badge')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('cloud-quote-image')),
              )
              .style
              ?.backgroundColor
              ?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cloud-active-summary-badge')),
            matching: find.textContaining('Next: Quote'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('cloud-quote-image')));
        await tester.tap(find.byKey(const Key('cloud-quote-image')));
        await tester.pump();
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('cloud-confirm-quote')),
              )
              .style
              ?.backgroundColor
              ?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cloud-active-summary-badge')),
            matching: find.textContaining('Next: Confirm'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('cloud-confirm-quote')),
        );
        await tester.tap(find.byKey(const Key('cloud-confirm-quote')));
        await tester.pump();
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('cloud-submit-job')),
              )
              .style
              ?.backgroundColor
              ?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cloud-active-summary-badge')),
            matching: find.textContaining('Next: Submit'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('cloud-submit-job')));
        await tester.tap(find.byKey(const Key('cloud-submit-job')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('cloud-dispatch-job')),
              )
              .style
              ?.backgroundColor
              ?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('cloud-active-summary-badge')),
            matching: find.textContaining('Next: Dispatch'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('cloud-dispatch-job')));
        await tester.tap(find.byKey(const Key('cloud-dispatch-job')));
        await tester.pumpAndSettle();
        expect(controller.lastJob!.state, CloudJobState.completed);
      },
    );

    testWidgets(
      'T3: semantic error card renders inline & preserves all 4 permanent simulated honesty locks',
      (tester) async {
        final billing = SubscriptionService.demo();
        await billing.purchase('sku-cloud-credits');
        final controller = EditorCloudGatewayController(billing: billing);
        addTearDown(controller.dispose);
        await tester.pumpWidget(_host(controller));
        await _expandPanel(tester);

        await tester.ensureVisible(find.byKey(const Key('cloud-quote-image')));
        await tester.tap(find.byKey(const Key('cloud-quote-image')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const Key('cloud-submit-job')));
        await tester.tap(find.byKey(const Key('cloud-submit-job')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('cloud-last-error')), findsOneWidget);
        expect(find.byKey(const Key('cloud-simulated-badge')), findsOneWidget);
        expect(controller.simulated, isTrue);
        expect(controller.liveProviderConnected, isFalse);
        expect(controller.liveNetworkCalls, 0);
        expect(controller.paidApiSpendUsd, 0);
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

          final billing = SubscriptionService.demo();
          await billing.purchase('sku-cloud-credits');
          final controller = EditorCloudGatewayController(billing: billing);
          addTearDown(controller.dispose);
          await tester.pumpWidget(_host(controller));
          await _expandPanel(tester);

          await tester.ensureVisible(
            find.byKey(const Key('cloud-quote-image')),
          );
          await tester.tap(find.byKey(const Key('cloud-quote-image')));
          await tester.pump();
          await tester.ensureVisible(
            find.byKey(const Key('cloud-confirm-quote')),
          );
          await tester.tap(find.byKey(const Key('cloud-confirm-quote')));
          await tester.pump();
          await tester.ensureVisible(find.byKey(const Key('cloud-submit-job')));
          await tester.tap(find.byKey(const Key('cloud-submit-job')));
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const Key('cloud-dispatch-job')),
          );
          await tester.tap(find.byKey(const Key('cloud-dispatch-job')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'Overflow at $size');
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
        }
      },
    );

    test(
      'T5: static Web-safe and design-token redline guard on cloud_jobs_quota_panel.dart',
      () {
        final raw = File('lib/cloud_jobs_quota_panel.dart').readAsStringSync();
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
