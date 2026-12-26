/// Increment 4.80 subscription paywall and entitlement panel.
/// This library is Web-safe with no native platform I/O dependencies.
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

  Widget _sectionCard({
    required Key key,
    required Widget child,
    int borderColor = EditingBayTokens.hairline,
  }) {
    return Material(
      key: key,
      color: const Color(EditingBayTokens.surfaceRaised),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(borderColor)),
      ),
      child: Padding(padding: const EdgeInsets.all(10), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryButtonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      backgroundColor: const Color(EditingBayTokens.accent),
      foregroundColor: const Color(EditingBayTokens.onAccent),
      side: const BorderSide(color: Color(EditingBayTokens.accent)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );
    final secondaryButtonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      foregroundColor: const Color(EditingBayTokens.textPrimary),
      side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );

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
          child: Material(
            key: const Key('subscription-paywall-surface'),
            color: const Color(EditingBayTokens.surface),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: const BorderSide(color: Color(EditingBayTokens.hairline)),
            ),
            child: ExpansionTile(
              leading: editingBayPanelLeading(
                EditingBayPanelId.subscriptionPaywall,
              ),
              key: const Key('subscription-paywall-panel'),
              childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              title: const Text(
                'Subscription and entitlements',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${snap.product.displayName} · ${snap.state.name}',
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
              children: [
                Semantics(
                  liveRegion: true,
                  child: EditingBayHonestyFrame(
                    child: ListTile(
                      key: const Key('subscription-simulated-badge'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      title: Text(
                        controller.simulated && !controller.liveStoreConnected
                            ? 'simulated / not connected to live store'
                            : 'store connection state unknown',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'This is a code-layer simulator. It is not StoreKit, Play Billing, Microsoft Store, or a live web checkout, and it is not a V-022 pass.',
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _sectionCard(
                  key: const Key('subscription-entitlement-card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        key: const Key('subscription-tier'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Current plan: ${snap.product.displayName}',
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'SKU ${snap.productId}',
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textSecondary),
                          ),
                        ),
                      ),
                      ListTile(
                        key: const Key('subscription-state'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Entitlement: ${snap.state.name}',
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                          ),
                        ),
                        subtitle: Text(
                          'Local editing available: ${controller.localEditingAvailable}'
                          '${snap.transactionKey == null ? '' : ' · txn ${snap.transactionKey}'}',
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textSecondary),
                          ),
                        ),
                      ),
                      ListTile(
                        key: const Key('subscription-quota'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          quotaLabel,
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: LinearProgressIndicator(
                            key: const Key('subscription-quota-bar'),
                            value: limit <= 0 ? 0 : remaining / limit,
                            color: const Color(EditingBayTokens.accent),
                            backgroundColor: const Color(
                              EditingBayTokens.hairline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _sectionCard(
                  key: const Key('subscription-plans-card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const ListTile(
                        key: Key('subscription-plan-comparison'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Plan comparison (catalog prices, not live store)',
                          style: TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      for (final plan in controller.plans) ...[
                        const SizedBox(height: 6),
                        Material(
                          key: Key('subscription-plan-${plan.productId}'),
                          color: const Color(EditingBayTokens.surface),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            side: const BorderSide(
                              color: Color(EditingBayTokens.hairline),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '${plan.displayName} · ${plan.listPriceMinorUnits / 100} ${plan.currency}',
                                  style: const TextStyle(
                                    color: Color(EditingBayTokens.textPrimary),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Period ${plan.billingPeriod.name} · credits ${plan.includedCloudCredits}',
                                  style: const TextStyle(
                                    color: Color(
                                      EditingBayTokens.textSecondary,
                                    ),
                                  ),
                                ),
                                if (plan.tier != SubscriptionTier.free) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      OutlinedButton(
                                        key: Key(
                                          'subscription-purchase-${plan.productId}',
                                        ),
                                        style: primaryButtonStyle,
                                        onPressed: () =>
                                            controller.purchase(plan.productId),
                                        child: const Text('Purchase'),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _sectionCard(
                  key: const Key('subscription-actions-card'),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        key: const Key('subscription-start-trial'),
                        style: secondaryButtonStyle,
                        onPressed: controller.startTrial,
                        child: const Text('Start trial'),
                      ),
                      OutlinedButton(
                        key: const Key('subscription-restore'),
                        style: secondaryButtonStyle,
                        onPressed: controller.restore,
                        child: const Text('Restore purchases'),
                      ),
                      OutlinedButton(
                        key: const Key('subscription-manage'),
                        style: secondaryButtonStyle,
                        onPressed: controller.cancelRenewal,
                        child: const Text('Manage / cancel renewal'),
                      ),
                    ],
                  ),
                ),
                if (controller.lastError != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: _sectionCard(
                      key: const Key('subscription-last-error'),
                      borderColor: EditingBayTokens.statusError,
                      child: Text(
                        '${controller.lastError}',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusError),
                        ),
                      ),
                    ),
                  ),
                ],
                if (snap.state == SubscriptionEntitlementState.revoked ||
                    snap.state == SubscriptionEntitlementState.refunded) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: _sectionCard(
                      key: const Key('subscription-revocation'),
                      borderColor: EditingBayTokens.statusWarn,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Grant revoked or refunded (${snap.state.name})',
                            style: const TextStyle(
                              color: Color(EditingBayTokens.statusWarn),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Local free features stay available. Paid cloud features stay locked.',
                            style: TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
