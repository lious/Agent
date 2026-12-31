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

  static ButtonStyle _panelActionStyle(EditingBayPalette palette, {required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      backgroundColor: Color(
        active ? palette.accent : palette.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? palette.onAccent : palette.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? palette.accent : palette.hairline,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  static Widget _framedSection({
    required EditingBayPalette palette,
    required Widget child,
    int? borderToken,
  }) {
    final resolvedBorder = borderToken ?? palette.hairline;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: Color(palette.surfaceRaised),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Color(resolvedBorder)),
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  static Widget _summaryBadge({
    required EditingBayPalette palette,
    required String regionLabel,
    required ManifestConsistencyReport? report,
  }) {
    final statusText = report == null
        ? 'No preflight'
        : (report.consistent ? 'Consistent' : 'Inconsistent');
    final statusToken = report == null
        ? palette.statusWarn
        : (report.consistent
              ? palette.statusOk
              : palette.statusError);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DecoratedBox(
          key: const Key('compliance-active-summary-badge'),
          decoration: BoxDecoration(
            color: Color(palette.surfaceRaised),
            border: Border.all(color: Color(statusToken)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              'Active: $regionLabel · Preflight: $statusText',
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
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
              _summaryBadge(palette: palette, regionLabel: policy.label, report: report),
              _framedSection(
                  palette: palette,
                child: ListTile(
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
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final region in ComplianceRegion.values)
                        OutlinedButton(
                          key: Key('compliance-region-${region.name}'),
                          style: _panelActionStyle(
                    palette,
                            active: controller.region == region,
                          ),
                          onPressed: () => controller.selectRegion(region),
                          child: Text(region.name.toUpperCase()),
                        ),
                    ],
                  ),
                ),
              ),
              _framedSection(
                  palette: palette,
                child: SwitchListTile(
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
              ),
              if (controller.lastRedactionPreview != null)
                _framedSection(
                  palette: palette,
                  borderToken: palette.statusInfo,
                  child: ListTile(
                    key: const Key('compliance-redaction-preview'),
                    title: const Text('Redacted preview'),
                    subtitle: Text(controller.lastRedactionPreview!),
                  ),
                ),
              if (report != null)
                _framedSection(
                  palette: palette,
                  borderToken: report.consistent
                      ? palette.statusOk
                      : palette.statusError,
                  child: ListTile(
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
                ),
              if (controller.lastError != null)
                _framedSection(
                  palette: palette,
                  borderToken: palette.statusError,
                  child: ListTile(
                    key: const Key('compliance-last-error'),
                    title: Text('${controller.lastError}'),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        key: const Key('compliance-run-preflight'),
                        style: _panelActionStyle(palette, active: true),
                        onPressed: () {
                          try {
                            controller.runPreflight();
                          } catch (_) {}
                        },
                        child: const Text('Run preflight'),
                      ),
                      OutlinedButton(
                        key: const Key('compliance-mark-store-pass'),
                        style: _panelActionStyle(palette, active: false),
                        onPressed: controller.tryMarkStoreReviewPassed,
                        child: const Text('Mark store review passed'),
                      ),
                      OutlinedButton(
                        key: const Key('compliance-preview-redaction'),
                        style: _panelActionStyle(palette, active: false),
                        onPressed: () => controller.previewRedaction(),
                        child: const Text('Preview redaction'),
                      ),
                      OutlinedButton(
                        key: const Key('compliance-request-export'),
                        style: _panelActionStyle(palette, active: false),
                        onPressed: controller.requestExport,
                        child: const Text('Export my data'),
                      ),
                      OutlinedButton(
                        key: const Key('compliance-request-deletion'),
                        style: _panelActionStyle(palette, active: false),
                        onPressed: controller.requestDeletion,
                        child: const Text('Delete my data'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
