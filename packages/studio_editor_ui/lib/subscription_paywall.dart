/// Increment 4.80 subscription paywall and entitlement panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// Purchase/restore actions use a deterministic store simulator in
/// dev/demo mode. This is not a live StoreKit, Play, Microsoft Store,
/// or web-checkout integration and does not claim V-022.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorSubscriptionController extends ChangeNotifier {
  EditorSubscriptionController({SubscriptionService? service})
    : service = service ?? SubscriptionService.demo();

  final SubscriptionService service;
  Object? lastError;
  String? lastAction;

  SubscriptionSnapshot get snapshot => service.current();
  List<CatalogProduct> get plans => service.plans;
  bool get simulated => service.simulated;
  bool get liveStoreConnected => service.liveStoreConnected;
  int get cloudCreditsRemaining => service.quota.cloudCreditsRemaining;
  int get cloudCreditsLimit => service.quota.cloudCreditsLimit;
  List<String> get warnings => service.warnings;
  bool get localEditingAvailable => snapshot.localFreeFeaturesAvailable;

  void refresh() => notifyListeners();

  QuotaEntry debit({
    required String idempotencyKey,
    required String featureId,
    int units = 1,
  }) {
    final entry = service.debit(
      idempotencyKey: idempotencyKey,
      featureId: featureId,
      units: units,
    );
    notifyListeners();
    return entry;
  }

  Future<void> purchase(String productId) => _run('purchase', () async {
    await service.purchase(productId);
  });

  Future<void> restore() => _run('restore', () async {
    await service.restorePurchases();
  });

  Future<void> startTrial() => _run('trial', () async {
    await service.startTrial();
  });

  Future<void> cancelRenewal() => _run('cancel', () async {
    await service.cancelRenewal();
  });

  Future<T> _run<T>(String action, Future<T> Function() body) async {
    lastError = null;
    lastAction = action;
    try {
      final result = await body();
      notifyListeners();
      return result;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }
}

class SubscriptionPaywallPanel extends StatelessWidget {
  const SubscriptionPaywallPanel({super.key, required this.controller});

  final EditorSubscriptionController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snap = controller.snapshot;
        final remaining = controller.cloudCreditsRemaining;
        final limit = controller.cloudCreditsLimit;
        final quotaLabel = limit <= 0
            ? 'Cloud credits: 0'
            : 'Cloud credits: $remaining / $limit';
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.subscriptionPaywall,
          child: ExpansionTile(
            leading: editingBayPanelLeading(
              EditingBayPanelId.subscriptionPaywall,
            ),
            key: const Key('subscription-paywall-panel'),
            title: const Text('Subscription and entitlements'),
            subtitle: Text('${snap.product.displayName} · ${snap.state.name}'),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('subscription-simulated-badge'),
                  title: Text(
                    controller.simulated && !controller.liveStoreConnected
                        ? 'simulated / not connected to live store'
                        : 'store connection state unknown',
                  ),
                  subtitle: const Text(
                    'This is a code-layer simulator. It is not StoreKit, Play Billing, Microsoft Store, or a live web checkout, and it is not a V-022 pass.',
                  ),
                ),
              ),
              ListTile(
                key: const Key('subscription-tier'),
                title: Text('Current plan: ${snap.product.displayName}'),
                subtitle: Text('SKU ${snap.productId}'),
              ),
              ListTile(
                key: const Key('subscription-state'),
                title: Text('Entitlement: ${snap.state.name}'),
                subtitle: Text(
                  'Local editing available: ${controller.localEditingAvailable}'
                  '${snap.transactionKey == null ? '' : ' · txn ${snap.transactionKey}'}',
                ),
              ),
              ListTile(
                key: const Key('subscription-quota'),
                title: Text(quotaLabel),
                subtitle: LinearProgressIndicator(
                  key: const Key('subscription-quota-bar'),
                  value: limit <= 0 ? 0 : remaining / limit,
                ),
              ),
              const ListTile(
                key: Key('subscription-plan-comparison'),
                title: Text('Plan comparison (catalog prices, not live store)'),
              ),
              for (final plan in controller.plans)
                ListTile(
                  key: Key('subscription-plan-${plan.productId}'),
                  title: Text(
                    '${plan.displayName} · ${plan.listPriceMinorUnits / 100} ${plan.currency}',
                  ),
                  subtitle: Text(
                    'Period ${plan.billingPeriod.name} · credits ${plan.includedCloudCredits}',
                  ),
                  trailing: plan.tier == SubscriptionTier.free
                      ? null
                      : OutlinedButton(
                          key: Key('subscription-purchase-${plan.productId}'),
                          onPressed: () => controller.purchase(plan.productId),
                          child: const Text('Purchase'),
                        ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('subscription-start-trial'),
                    onPressed: controller.startTrial,
                    child: const Text('Start trial'),
                  ),
                  OutlinedButton(
                    key: const Key('subscription-restore'),
                    onPressed: controller.restore,
                    child: const Text('Restore purchases'),
                  ),
                  OutlinedButton(
                    key: const Key('subscription-manage'),
                    onPressed: controller.cancelRenewal,
                    child: const Text('Manage / cancel renewal'),
                  ),
                ],
              ),
              if (controller.lastError != null)
                ListTile(
                  key: const Key('subscription-last-error'),
                  title: Text('${controller.lastError}'),
                ),
              if (snap.state == SubscriptionEntitlementState.revoked ||
                  snap.state == SubscriptionEntitlementState.refunded)
                ListTile(
                  key: const Key('subscription-revocation'),
                  title: Text('Grant revoked or refunded (${snap.state.name})'),
                  subtitle: const Text(
                    'Local free features stay available. Paid cloud features stay locked.',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
