import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_editor_ui/subscription_paywall.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _wrap(Widget child, {double? width}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: width == null ? child : SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('Slice M33: SubscriptionPaywallPanel dark bay & touch upgrade', () {
    testWidgets(
      'T1: renders EditingBayTokens surface/cards, legacy keys & liveRegion simulated honesty lock',
      (tester) async {
        final controller = EditorSubscriptionController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _wrap(SubscriptionPaywallPanel(controller: controller)),
        );
        await tester.pumpAndSettle();

        final surface = tester.widget<Material>(
          find.byKey(const Key('subscription-paywall-surface')),
        );
        expect(surface.color, const Color(EditingBayTokens.surface));

        await tester.tap(find.text('Subscription and entitlements'));
        await tester.pumpAndSettle();

        for (final cardKey in const <Key>[
          Key('subscription-entitlement-card'),
          Key('subscription-plans-card'),
          Key('subscription-actions-card'),
        ]) {
          final card = tester.widget<Material>(find.byKey(cardKey));
          expect(card.color, const Color(EditingBayTokens.surfaceRaised));
        }

        final honesty = find.byKey(const Key('subscription-simulated-badge'));
        expect(honesty, findsOneWidget);
        final semantics = tester.widget<Semantics>(
          find.ancestor(of: honesty, matching: find.byType(Semantics)).first,
        );
        expect(semantics.properties.liveRegion, isTrue);

        expect(find.byKey(const Key('subscription-tier')), findsOneWidget);
        expect(find.byKey(const Key('subscription-state')), findsOneWidget);
        expect(find.byKey(const Key('subscription-quota')), findsOneWidget);
        expect(find.byKey(const Key('subscription-quota-bar')), findsOneWidget);
        expect(
          find.byKey(const Key('subscription-plan-comparison')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('subscription-start-trial')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('subscription-restore')), findsOneWidget);
        expect(find.byKey(const Key('subscription-manage')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: simulated purchase, trial, restore & cancel renewal run inline with zero dialogs',
      (tester) async {
        final controller = EditorSubscriptionController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _wrap(SubscriptionPaywallPanel(controller: controller)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Subscription and entitlements'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('subscription-start-trial')));
        await tester.tap(find.byKey(const Key('subscription-start-trial')));
        await tester.pumpAndSettle();
        expect(controller.lastAction, 'trial');

        final paidPlan = controller.plans.firstWhere(
          (p) => p.tier != SubscriptionTier.free,
        );
        final purchaseFinder = find.byKey(Key('subscription-purchase-${paidPlan.productId}'));
        await tester.ensureVisible(purchaseFinder);
        await tester.tap(purchaseFinder);
        await tester.pumpAndSettle();
        expect(controller.snapshot.productId, paidPlan.productId);

        await tester.ensureVisible(find.byKey(const Key('subscription-manage')));
        await tester.tap(find.byKey(const Key('subscription-manage')));
        await tester.pumpAndSettle();
        expect(controller.lastAction, 'cancel');

        await tester.ensureVisible(find.byKey(const Key('subscription-restore')));
        await tester.tap(find.byKey(const Key('subscription-restore')));
        await tester.pumpAndSettle();
        expect(controller.lastAction, 'restore');

        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: zero RenderFlex overflow across 240dp, 390x844, 844x390 & 1280x800',
      (tester) async {
        final viewports = <(Size, double?)>[
          (const Size(1280, 800), 240),
          (const Size(390, 844), null),
          (const Size(844, 390), null),
          (const Size(1280, 800), null),
        ];
        for (final (size, panelWidth) in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final controller = EditorSubscriptionController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            _wrap(
              SubscriptionPaywallPanel(controller: controller),
              width: panelWidth,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Subscription and entitlements'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'T4: all interactive buttons meet >=48x48dp EditingBayTokens.minTouch',
      (tester) async {
        final controller = EditorSubscriptionController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _wrap(SubscriptionPaywallPanel(controller: controller)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Subscription and entitlements'));
        await tester.pumpAndSettle();

        final keys = <Key>[
          for (final p in controller.plans)
            if (p.tier != SubscriptionTier.free)
              Key('subscription-purchase-${p.productId}'),
          const Key('subscription-start-trial'),
          const Key('subscription-restore'),
          const Key('subscription-manage'),
        ];
        for (final key in keys) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height ${size.height} < 48dp',
          );
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width ${size.width} < 48dp',
          );
        }
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/subscription_paywall.dart',
      () {
        final raw = File('lib/subscription_paywall.dart').readAsStringSync();
        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ];
        for (final token in forbidden) {
          expect(
            raw.contains(token),
            isFalse,
            reason: 'Forbidden token found: $token',
          );
        }
        expect(raw.contains('EditingBayTokens.'), isTrue);
      },
    );
  });
}
