/// Increment 4.81 cloud quote, confirmation, outbox, and budget panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// All actions use the deterministic FakeCloudProviderAdapter. This is
/// not a live provider and not a V-019 or V-021 qualification.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_cloud_ports/studio_cloud_ports.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorCloudGatewayController extends ChangeNotifier {
  EditorCloudGatewayController({
    SubscriptionService? billing,
    CloudJobOutboxCoordinator? coordinator,
    BillingClock? clock,
  }) : billing = billing ?? SubscriptionService.demo(clock: clock) {
    this.coordinator =
        coordinator ??
        CloudJobOutboxCoordinator(
          clock: this.billing.clock,
          credits: BillingQuotaCloudCreditPort(this.billing),
        );
  }

  final SubscriptionService billing;
  late final CloudJobOutboxCoordinator coordinator;
  CloudJobQuote? lastQuote;
  CloudQuoteConfirmation? lastConfirmation;
  CloudOutboxJob? lastJob;
  Object? lastError;
  bool localPackMissing = true;

  bool get simulated => !coordinator.liveProviderConnected;
  bool get liveProviderConnected => coordinator.liveProviderConnected;
  int get liveNetworkCalls => coordinator.liveNetworkCalls;
  int get paidApiSpendUsd => coordinator.paidApiSpendUsd;
  int get remainingCredits => coordinator.credits.remainingCredits;
  List<CloudOutboxJob> get jobs => coordinator.jobs;
  List<CloudCapabilityDescriptor> get capabilities =>
      CloudCapabilityCatalog.all;
  bool get circuitOpen =>
      lastError is StudioException &&
      ((lastError as StudioException).code == cloudBudgetCapExceeded ||
          (lastError as StudioException).code == cloudCostSpikeBlocked);

  CloudJobQuote quote(String capabilityId, String mode) {
    lastError = null;
    try {
      lastQuote = coordinator.quote(
        capabilityId: capabilityId,
        mode: mode,
        localPackMissing: localPackMissing,
      );
      lastConfirmation = null;
      notifyListeners();
      return lastQuote!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  CloudQuoteConfirmation confirmQuote() {
    final quote = lastQuote;
    if (quote == null) {
      throw const StudioException(cloudQuoteUnknown, 'confirm');
    }
    lastError = null;
    lastConfirmation = coordinator.confirm(quote.quoteId);
    notifyListeners();
    return lastConfirmation!;
  }

  Future<CloudOutboxJob> submit({
    required String idempotencyKey,
    int maxBudgetMicroUsd = 500000,
  }) async {
    final quote = lastQuote;
    if (quote == null) {
      throw const StudioException(cloudQuoteUnknown, 'submit');
    }
    lastError = null;
    try {
      lastJob = coordinator.submit(
        idempotencyKey: idempotencyKey,
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: maxBudgetMicroUsd,
        confirmationToken: lastConfirmation?.token,
      );
      notifyListeners();
      return lastJob!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  CloudOutboxJob dispatchCurrent() {
    final job = lastJob;
    if (job == null) {
      throw const StudioException(cloudJobNotFound, 'dispatch');
    }
    lastError = null;
    try {
      lastJob = coordinator.dispatch(job.idempotencyKey);
      notifyListeners();
      return lastJob!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  void refresh() => notifyListeners();
}

class CloudJobsQuotaPanel extends StatelessWidget {
  const CloudJobsQuotaPanel({super.key, required this.controller});

  final EditorCloudGatewayController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final quote = controller.lastQuote;
        final job = controller.lastJob;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.cloudQuota,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.cloudQuota),
            key: const Key('cloud-jobs-quota-panel'),
            title: const Text('Cloud jobs and budget'),
            subtitle: Text(
              job == null
                  ? 'No outbox job'
                  : 'Job ${job.idempotencyKey} · ${job.state.name}',
            ),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('cloud-simulated-badge'),
                  title: Text(
                    controller.simulated
                        ? 'simulated / live cloud provider disabled'
                        : 'store connection state unknown',
                  ),
                  subtitle: const Text(
                    'This is a code-layer simulator. It is not a live provider, does not call a paid API, and is not a V-019 or V-021 pass.',
                  ),
                ),
              ),
              ListTile(
                key: const Key('cloud-budget-indicator'),
                title: Text(
                  controller.circuitOpen
                      ? 'Circuit breaker open'
                      : 'Circuit breaker closed',
                ),
                subtitle: Text(
                  'Credits remaining: ${controller.remainingCredits}'
                  ' · liveNetworkCalls=${controller.liveNetworkCalls}'
                  ' · paidApiSpendUsd=${controller.paidApiSpendUsd}',
                ),
              ),
              if (quote != null)
                ListTile(
                  key: const Key('cloud-quote-preview'),
                  title: Text(
                    'Quote ${quote.quoteId}: ${quote.creditCost} credits / ${quote.estimatedMicroUsd} µUSD',
                  ),
                  subtitle: Text(
                    '${quote.capabilityId} · ${quote.mode}'
                    '${quote.localPackMissing ? ' · local pack missing, confirmation required' : ''}',
                  ),
                ),
              if (controller.lastConfirmation != null)
                ListTile(
                  key: const Key('cloud-confirmation'),
                  title: const Text('Quote confirmed'),
                  subtitle: Text(controller.lastConfirmation!.token),
                ),
              if (job != null)
                ListTile(
                  key: const Key('cloud-outbox-status'),
                  title: Text('Outbox: ${job.state.name}'),
                  subtitle: Text(
                    'attempts ${job.attemptCount} · ${job.detail}',
                  ),
                ),
              if (controller.lastError != null)
                ListTile(
                  key: const Key('cloud-last-error'),
                  title: Text('${controller.lastError}'),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('cloud-quote-image'),
                    onPressed: () {
                      try {
                        controller.quote('cloud-image-gen', 'text-to-image');
                      } catch (_) {}
                    },
                    child: const Text('Quote image job'),
                  ),
                  OutlinedButton(
                    key: const Key('cloud-confirm-quote'),
                    onPressed: controller.lastQuote == null
                        ? null
                        : controller.confirmQuote,
                    child: const Text('Confirm quote'),
                  ),
                  OutlinedButton(
                    key: const Key('cloud-submit-job'),
                    onPressed: () async {
                      try {
                        await controller.submit(
                          idempotencyKey:
                              'ui-${controller.lastQuote?.quoteId ?? 'none'}',
                        );
                      } catch (_) {}
                    },
                    child: const Text('Submit job'),
                  ),
                  OutlinedButton(
                    key: const Key('cloud-dispatch-job'),
                    onPressed: controller.lastJob == null
                        ? null
                        : () {
                            try {
                              controller.dispatchCurrent();
                            } catch (_) {}
                          },
                    child: const Text('Dispatch job'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
