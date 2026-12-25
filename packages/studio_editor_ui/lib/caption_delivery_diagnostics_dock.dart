/// P0-A UI Batch 26: Main-shell inline collapsible host for all 9 caption
/// sidecar delivery, export readiness, bilingual/roundtrip audit, and import
/// merge strips. Pure Flutter Web-safe; zero burn-in; honest empty state.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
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

  /// Deterministic read-only evidence summary map for this diagnostics snapshot.
  Map<String, Object?> toDeterministicEvidenceMap() =>
      CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceMap(this);

  /// Deterministic read-only JSON evidence summary string for this snapshot.
  String toDeterministicEvidenceJson({bool pretty = true}) =>
      CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(
        this,
        pretty: pretty,
      );
}

/// Inline collapsible caption delivery & sidecar audit host mounted inside
/// `ProfessionalInspector` ('动态字幕' tab).
class CaptionDeliveryDiagnosticsDock extends StatefulWidget {
  const CaptionDeliveryDiagnosticsDock({
    super.key,
    this.data,
    this.initiallyExpanded = false,
    this.onEvidenceJsonCopied,
  });

  static const int supportedStripCount = 9;
  static const Key dockKey = Key('caption-delivery-diagnostics-dock');
  static const Key toggleHeaderKey = Key(
    'caption-delivery-diagnostics-dock-toggle',
  );
  static const Key emptyStateKey = Key(
    'caption-delivery-diagnostics-dock-empty',
  );
  static const Key toggleEvidenceJsonKey = Key(
    'caption-delivery-diagnostics-dock-toggle-json',
  );
  static const Key copyEvidenceJsonKey = Key(
    'caption-delivery-diagnostics-dock-copy-json',
  );
  static const Key evidenceJsonPreviewKey = Key(
    'caption-delivery-diagnostics-dock-json-preview',
  );
  static const Key copiedNoticeKey = Key(
    'caption-delivery-diagnostics-dock-copied-notice',
  );

  final CaptionDeliveryDiagnosticsData? data;
  final bool initiallyExpanded;
  final ValueChanged<String>? onEvidenceJsonCopied;

  /// Pure-Dart byte-deterministic read-only evidence summary map for the
  /// current caption delivery & audit artifacts. Never fabricates passing data
  /// and permanently locks all 6 sidecar caption honesty invariants.
  static Map<String, Object?> buildDeterministicEvidenceMap(
    CaptionDeliveryDiagnosticsData? data,
  ) {
    final d = data;
    final hasExportReadinessGate =
        d != null &&
        d.readinessLabel != null &&
        d.styleAudit != null &&
        d.fpsAudit != null;
    final hasSidecarBundleExport = d != null && d.bundleDocument != null;
    final hasSidecarDeliveryManifest =
        d != null &&
        d.deliveryManifestLabel != null &&
        d.readinessGate != null;
    final hasSidecarDeliveryPackage =
        d != null &&
        (d.preassembledPackage != null ||
            (d.deliveryPackageBaseName != null &&
                d.deliveryManifest != null &&
                d.deliveryBundle != null));
    final hasSidecarRoundtripAudit = d != null && d.roundtripDocument != null;
    final hasBilingualSidecarAudit = d != null && d.bilingualTrack != null;
    final hasSidecarImportDiagnostics =
        d != null && d.importDiagnosticsInitialText != null;
    final hasSidecarImportMerge = d != null && d.importMergeDocument != null;
    final hasAsrFieldMerge =
        d != null && d.asrExistingCues != null && d.asrCandidates != null;

    final activeStrips = <String, bool>{
      'exportReadinessGate': hasExportReadinessGate,
      'sidecarBundleExport': hasSidecarBundleExport,
      'sidecarDeliveryManifest': hasSidecarDeliveryManifest,
      'sidecarDeliveryPackage': hasSidecarDeliveryPackage,
      'sidecarRoundtripAudit': hasSidecarRoundtripAudit,
      'bilingualSidecarAudit': hasBilingualSidecarAudit,
      'sidecarImportDiagnostics': hasSidecarImportDiagnostics,
      'sidecarImportMerge': hasSidecarImportMerge,
      'asrFieldMerge': hasAsrFieldMerge,
    };
    final activeStripCount = activeStrips.values.where((v) => v).length;
    final hasAnyArtifact = d != null && d.hasAnyArtifact;

    return <String, Object?>{
      'schema': 'studio.caption.delivery.evidence.v1',
      'supportedStripCount': supportedStripCount,
      'activeStripCount': activeStripCount,
      'hasAnyArtifact': hasAnyArtifact,
      'activeStrips': activeStrips,
      'counts': <String, Object?>{
        'bilingualAuditCount': d?.bilingualAudits.length ?? 0,
        'asrExistingCueCount': d?.asrExistingCues?.length ?? 0,
        'asrCandidateCount': d?.asrCandidates?.length ?? 0,
        'hasPreassembledPackage': d?.preassembledPackage != null,
        'hasImportDiagnosticsText': d?.importDiagnosticsInitialText != null,
        'hasReadinessGate': d?.readinessGate != null,
      },
      'captionHonestyLocks': const <String, Object?>{
        'sidecarOnlyZeroBurnIn': true,
        'burnInToMp4OrPreview': false,
        'asrOverwritesManualEdits': false,
        'arbitraryAssLosslessRoundtrip': false,
        'previewExportConsistent': false,
        'verifiedOnCloudLinuxOnly': true,
      },
    };
  }

  /// Pure-Dart byte-deterministic JSON string encoding of
  /// [buildDeterministicEvidenceMap].
  static String buildDeterministicEvidenceJson(
    CaptionDeliveryDiagnosticsData? data, {
    bool pretty = true,
  }) {
    final map = buildDeterministicEvidenceMap(data);
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(map);
    }
    return jsonEncode(map);
  }

  @override
  State<CaptionDeliveryDiagnosticsDock> createState() =>
      _CaptionDeliveryDiagnosticsDockState();
}

class _CaptionDeliveryDiagnosticsDockState
    extends State<CaptionDeliveryDiagnosticsDock> {
  late bool _expanded = widget.initiallyExpanded;
  bool _showEvidenceJson = false;
  bool _copiedNoticeVisible = false;

  Future<void> _copyEvidenceJson(String json) async {
    await Clipboard.setData(ClipboardData(text: json));
    widget.onEvidenceJsonCopied?.call(json);
    if (!mounted) {
      return;
    }
    setState(() => _copiedNoticeVisible = true);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final hasAny = d != null && d.hasAnyArtifact;
    final evidenceJson = CaptionDeliveryDiagnosticsDock
        .buildDeterministicEvidenceJson(d);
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (_copiedNoticeVisible)
                        Container(
                          key: CaptionDeliveryDiagnosticsDock.copiedNoticeKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(EditingBayTokens.surface),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(EditingBayTokens.accent),
                            ),
                          ),
                          child: const Text(
                            '已复制 JSON 摘要',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(EditingBayTokens.textPrimary),
                            ),
                          ),
                        ),
                      OutlinedButton(
                        key: CaptionDeliveryDiagnosticsDock
                            .toggleEvidenceJsonKey,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          backgroundColor: const Color(
                            EditingBayTokens.surface,
                          ),
                          foregroundColor: const Color(
                            EditingBayTokens.textPrimary,
                          ),
                          side: const BorderSide(
                            color: Color(EditingBayTokens.hairline),
                          ),
                        ),
                        onPressed: () => setState(
                          () => _showEvidenceJson = !_showEvidenceJson,
                        ),
                        child: Text(
                          _showEvidenceJson ? '收起 JSON 摘要' : '查看 JSON 摘要',
                        ),
                      ),
                      OutlinedButton(
                        key: CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          backgroundColor: const Color(
                            EditingBayTokens.surface,
                          ),
                          foregroundColor: const Color(
                            EditingBayTokens.accent,
                          ),
                          side: const BorderSide(
                            color: Color(EditingBayTokens.accent),
                          ),
                        ),
                        onPressed: () => _copyEvidenceJson(evidenceJson),
                        child: const Text('复制 JSON 摘要'),
                      ),
                    ],
                  ),
                  if (_showEvidenceJson) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: CaptionDeliveryDiagnosticsDock.evidenceJsonPreviewKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: SelectableText(
                        evidenceJson,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: Color(EditingBayTokens.textPrimary),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (!hasAny)
                    Container(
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
                  else
                    Column(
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
                ],
              ),
            ),
        ],
      ),
    );
  }
}
