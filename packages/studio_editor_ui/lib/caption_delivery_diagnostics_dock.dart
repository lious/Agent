/// P0-A UI Batch 26: Main-shell inline collapsible host for all 9 caption
/// sidecar delivery, export readiness, bilingual/roundtrip audit, and import
/// merge strips. Pure Flutter Web-safe; zero burn-in; honest empty state.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/caption_bilingual_sidecar_audit.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_fps_quantization_audit.dart';
import 'package:studio_document/caption_overlap_conflict_audit.dart';
import 'package:studio_document/caption_sidecar_bundle.dart';
import 'package:studio_document/caption_sidecar_delivery_manifest.dart';
import 'package:studio_document/caption_sidecar_delivery_package.dart';
import 'package:studio_document/caption_style_subset_audit.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_asr_field_merge_strip.dart';
import 'package:studio_editor_ui/caption_bilingual_sidecar_audit_strip.dart';
import 'package:studio_editor_ui/caption_export_readiness_gate_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_bundle_export_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_manifest_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_package_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_import_diagnostics_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_import_merge_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_roundtrip_audit_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

/// Optional real caption delivery / audit artifacts injected by the host or
/// current editing session. Any omitted field stays unrendered (never faked).
class CaptionDeliveryDiagnosticsData {
  const CaptionDeliveryDiagnosticsData({
    this.readinessLabel,
    this.styleAudit,
    this.fpsAudit,
    this.overlapAudit,
    this.bundleDocument,
    this.deliveryManifestLabel,
    this.readinessGate,
    this.bilingualAudits = const <BilingualCaptionSidecarAuditReport>[],
    this.asrMergePlan,
    this.deliveryPackageBaseName,
    this.deliveryManifest,
    this.deliveryBundle,
    this.preassembledPackage,
    this.roundtripDocument,
    this.bilingualTrack,
    this.importDiagnosticsInitialText,
    this.importDiagnosticsTargetDocument,
    this.importMergeDocument,
    this.asrExistingCues,
    this.asrCandidates,
  });

  final String? readinessLabel;
  final CaptionStyleSubsetAuditReport? styleAudit;
  final CaptionFpsQuantizationAuditReport? fpsAudit;
  final CaptionOverlapConflictAuditReport? overlapAudit;
  final doc.ProjectDocument? bundleDocument;
  final String? deliveryManifestLabel;
  final CaptionExportReadinessGateReport? readinessGate;
  final List<BilingualCaptionSidecarAuditReport> bilingualAudits;
  final CaptionAsrFieldMergePlan? asrMergePlan;
  final String? deliveryPackageBaseName;
  final CaptionSidecarDeliveryManifest? deliveryManifest;
  final CaptionSidecarBundleResult? deliveryBundle;
  final CaptionSidecarDeliveryPackage? preassembledPackage;
  final doc.ProjectDocument? roundtripDocument;
  final doc.BilingualSubtitleTrack? bilingualTrack;
  final String? importDiagnosticsInitialText;
  final doc.ProjectDocument? importDiagnosticsTargetDocument;
  final doc.ProjectDocument? importMergeDocument;
  final List<CaptionAsrFieldCueSnapshot>? asrExistingCues;
  final List<CaptionAsrCandidateCue>? asrCandidates;

  bool get hasAnyArtifact =>
      (readinessLabel != null && styleAudit != null && fpsAudit != null) ||
      bundleDocument != null ||
      (deliveryManifestLabel != null && readinessGate != null) ||
      preassembledPackage != null ||
      (deliveryPackageBaseName != null &&
          deliveryManifest != null &&
          deliveryBundle != null) ||
      roundtripDocument != null ||
      bilingualTrack != null ||
      importDiagnosticsInitialText != null ||
      importMergeDocument != null ||
      (asrExistingCues != null && asrCandidates != null);
}

/// Inline collapsible caption delivery & sidecar audit host mounted inside
/// `ProfessionalInspector` ('动态字幕' tab).
class CaptionDeliveryDiagnosticsDock extends StatefulWidget {
  const CaptionDeliveryDiagnosticsDock({
    super.key,
    this.data,
    this.initiallyExpanded = false,
  });

  static const int supportedStripCount = 9;
  static const Key dockKey = Key('caption-delivery-diagnostics-dock');
  static const Key toggleHeaderKey = Key(
    'caption-delivery-diagnostics-dock-toggle',
  );
  static const Key emptyStateKey = Key(
    'caption-delivery-diagnostics-dock-empty',
  );

  final CaptionDeliveryDiagnosticsData? data;
  final bool initiallyExpanded;

  @override
  State<CaptionDeliveryDiagnosticsDock> createState() =>
      _CaptionDeliveryDiagnosticsDockState();
}

class _CaptionDeliveryDiagnosticsDockState
    extends State<CaptionDeliveryDiagnosticsDock> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final hasAny = d != null && d.hasAnyArtifact;
    return Container(
      key: CaptionDeliveryDiagnosticsDock.dockKey,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.canvas),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: CaptionDeliveryDiagnosticsDock.toggleHeaderKey,
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.subtitles_outlined,
                      size: 18,
                      color: Color(EditingBayTokens.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '外挂字幕交付与审计（9 项）',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(EditingBayTokens.textPrimary),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            '外挂字幕零烧录（不烧录进 MP4/预览）· 仅限云端 Linux 本机验证',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(EditingBayTokens.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: const Color(EditingBayTokens.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: !hasAny
                  ? Container(
                      key: CaptionDeliveryDiagnosticsDock.emptyStateKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: const Text(
                        '当前会话尚未生成外挂字幕交付或导入审计产物；外挂字幕零烧录，不伪造通过样例。',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (d.readinessLabel != null &&
                            d.styleAudit != null &&
                            d.fpsAudit != null) ...[
                          CaptionExportReadinessGateStrip(
                            label: d.readinessLabel!,
                            styleAudit: d.styleAudit!,
                            fpsAudit: d.fpsAudit!,
                            overlapAudit: d.overlapAudit,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.bundleDocument != null) ...[
                          CaptionSidecarBundleExportStrip(
                            document: d.bundleDocument!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.deliveryManifestLabel != null &&
                            d.readinessGate != null) ...[
                          CaptionSidecarDeliveryManifestStrip(
                            deliveryLabel: d.deliveryManifestLabel!,
                            readinessGate: d.readinessGate!,
                            bilingualAudits: d.bilingualAudits,
                            asrMergePlan: d.asrMergePlan,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.preassembledPackage != null) ...[
                          CaptionSidecarDeliveryPackageStrip.verifyOnly(
                            package: d.preassembledPackage!,
                          ),
                          const SizedBox(height: 8),
                        ] else if (d.deliveryPackageBaseName != null &&
                            d.deliveryManifest != null &&
                            d.deliveryBundle != null) ...[
                          CaptionSidecarDeliveryPackageStrip(
                            baseFileName: d.deliveryPackageBaseName!,
                            manifest: d.deliveryManifest!,
                            bundle: d.deliveryBundle!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.roundtripDocument != null) ...[
                          CaptionSidecarRoundtripAuditStrip(
                            document: d.roundtripDocument!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.bilingualTrack != null) ...[
                          CaptionBilingualSidecarAuditStrip(
                            track: d.bilingualTrack!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.importDiagnosticsInitialText != null) ...[
                          CaptionSidecarImportDiagnosticsStrip(
                            initialText: d.importDiagnosticsInitialText!,
                            targetDocument: d.importDiagnosticsTargetDocument,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.importMergeDocument != null) ...[
                          CaptionSidecarImportMergeStrip(
                            document: d.importMergeDocument!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.asrExistingCues != null &&
                            d.asrCandidates != null)
                          CaptionAsrFieldMergeStrip(
                            existingCues: d.asrExistingCues!,
                            asrCandidates: d.asrCandidates!,
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
