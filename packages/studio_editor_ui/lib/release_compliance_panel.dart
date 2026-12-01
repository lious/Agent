/// Increment 4.82 store-release compliance preflight panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer preflight. It is not submitted to live stores
/// and is not a V-022 qualification.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_release_compliance/studio_release_compliance.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorComplianceController extends ChangeNotifier {
  EditorComplianceController({ReleaseComplianceCoordinator? coordinator})
    : coordinator = coordinator ?? ReleaseComplianceCoordinator();

  final ReleaseComplianceCoordinator coordinator;
  Object? lastError;
  String? lastRedactionPreview;
  static const samplePii =
      'Bearer abc.def api_key=sk-live-123 ada@example.com /home/ada/project +1-555-123-4567';

  ManifestConsistencyReport? get lastReport => coordinator.lastReport;
  RegionPolicy get policy => coordinator.policy;
  ComplianceRegion get region => coordinator.region;
  bool get crashTelemetryOptIn => coordinator.crash.crashTelemetryOptIn;
  bool get liveVendorConnected => coordinator.liveVendorConnected;
  int get networkRequestCount => coordinator.networkRequestCount;
  bool get v022Claimed => coordinator.v022Claimed;
  bool get storeReviewPassed => lastReport?.storeReviewPassed ?? false;

  void selectRegion(ComplianceRegion region) {
    lastError = null;
    coordinator.region = region;
    notifyListeners();
  }

  void setCrashOptIn(bool value) {
    lastError = null;
    coordinator.crash.setOptIn(value);
    notifyListeners();
  }

  ManifestConsistencyReport runPreflight() {
    lastError = null;
    try {
      final report = coordinator.runPreflight();
      notifyListeners();
      return report;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  void tryMarkStoreReviewPassed() {
    lastError = null;
    try {
      coordinator.markStoreReviewPassed();
    } catch (error) {
      lastError = error;
      notifyListeners();
    }
  }

  void previewRedaction([String? raw]) {
    lastRedactionPreview = coordinator.crash.previewRedaction(raw ?? samplePii);
    notifyListeners();
  }

  void requestExport() {
    lastError = null;
    try {
      coordinator.requestExport();
      notifyListeners();
    } catch (error) {
      lastError = error;
      notifyListeners();
    }
  }

  void requestDeletion() {
    lastError = null;
    try {
      coordinator.requestDeletion();
      notifyListeners();
    } catch (error) {
      lastError = error;
      notifyListeners();
    }
  }
}

class ReleaseCompliancePanel extends StatelessWidget {
  const ReleaseCompliancePanel({super.key, required this.controller});

  final EditorComplianceController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final report = controller.lastReport;
        final policy = controller.policy;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.compliancePreflight,
          child: ExpansionTile(
            leading: editingBayPanelLeading(
              EditingBayPanelId.compliancePreflight,
            ),
            key: const Key('release-compliance-panel'),
            title: const Text('Store release compliance'),
            subtitle: Text(
              report == null
                  ? 'No preflight yet · ${policy.label}'
                  : 'Preflight ${report.consistent ? 'consistent' : 'inconsistent'} · ${policy.label}',
            ),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('compliance-preflight-badge'),
                  title: const Text(
                    'code-layer preflight / not submitted to live stores',
                  ),
                  subtitle: const Text(
                    'This is not a live store submission, not a crash-vendor session, and not a V-022 pass.',
                  ),
                ),
              ),
              ListTile(
                key: const Key('compliance-region-policy'),
                title: Text('Region: ${policy.label}'),
                subtitle: Text(
                  'telemetryDefaultOptIn=${policy.telemetryDefaultOptIn}'
                  ' · cloudAi=${policy.cloudAiAvailable}'
                  ' · storeRestricted=${policy.storeRestricted}'
                  ' · rights delete/export=${policy.rightToDelete}/${policy.rightToExportData}'
                  ' · storeDistributionReady=${policy.storeDistributionReady}',
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final region in ComplianceRegion.values)
                    OutlinedButton(
                      key: Key('compliance-region-${region.name}'),
                      onPressed: () => controller.selectRegion(region),
                      child: Text(region.name.toUpperCase()),
                    ),
                ],
              ),
              SwitchListTile(
                key: const Key('compliance-crash-opt-in'),
                title: const Text('Crash telemetry opt-in'),
                subtitle: Text(
                  'optIn=${controller.crashTelemetryOptIn}'
                  ' · liveVendorConnected=${controller.liveVendorConnected}'
                  ' · networkRequestCount=${controller.networkRequestCount}',
                ),
                value: controller.crashTelemetryOptIn,
                onChanged: controller.setCrashOptIn,
              ),
              if (controller.lastRedactionPreview != null)
                ListTile(
                  key: const Key('compliance-redaction-preview'),
                  title: const Text('Redacted preview'),
                  subtitle: Text(controller.lastRedactionPreview!),
                ),
              if (report != null)
                ListTile(
                  key: const Key('compliance-preflight-result'),
                  title: Text(
                    report.consistent
                        ? 'Manifest consistent (code-layer only)'
                        : 'Manifest inconsistent',
                  ),
                  subtitle: Text(
                    'commercialRisk=${report.commercialRiskPresent}'
                    ' · storeReviewPassed=${report.storeReviewPassed}'
                    ' · v022Claimed=${report.v022Claimed}'
                    '${report.findings.isEmpty ? '' : ' · ${report.findings.map((item) => item.code).join(', ')}'}',
                  ),
                ),
              if (controller.lastError != null)
                ListTile(
                  key: const Key('compliance-last-error'),
                  title: Text('${controller.lastError}'),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('compliance-run-preflight'),
                    onPressed: () {
                      try {
                        controller.runPreflight();
                      } catch (_) {}
                    },
                    child: const Text('Run preflight'),
                  ),
                  OutlinedButton(
                    key: const Key('compliance-mark-store-pass'),
                    onPressed: controller.tryMarkStoreReviewPassed,
                    child: const Text('Mark store review passed'),
                  ),
                  OutlinedButton(
                    key: const Key('compliance-preview-redaction'),
                    onPressed: () => controller.previewRedaction(),
                    child: const Text('Preview redaction'),
                  ),
                  OutlinedButton(
                    key: const Key('compliance-request-export'),
                    onPressed: controller.requestExport,
                    child: const Text('Export my data'),
                  ),
                  OutlinedButton(
                    key: const Key('compliance-request-deletion'),
                    onPressed: controller.requestDeletion,
                    child: const Text('Delete my data'),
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
