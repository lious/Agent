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
  static const Key statusBadgeKey = Key(
    'caption-delivery-diagnostics-dock-status-badge',
  );
  static const Key filterAllKey = Key(
    'caption-delivery-diagnostics-dock-filter-all',
  );
  static const Key filterDeliveryKey = Key(
    'caption-delivery-diagnostics-dock-filter-delivery',
  );
  static const Key filterAuditKey = Key(
    'caption-delivery-diagnostics-dock-filter-audit',
  );
  static const Key filterImportKey = Key(
    'caption-delivery-diagnostics-dock-filter-import',
  );
  static const Key filterEmptyKey = Key(
    'caption-delivery-diagnostics-dock-filter-empty',
  );

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyZeroBurnIn=true',
    'burnInToMp4OrPreview=false',
    'asrOverwritesManualEdits=false',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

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
        d != null && d.deliveryManifestLabel != null && d.readinessGate != null;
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

enum _CaptionDockPartition { all, delivery, audit, importAsr }

class _CaptionDeliveryDiagnosticsDockState
    extends State<CaptionDeliveryDiagnosticsDock> {
  late bool _expanded = widget.initiallyExpanded;
  bool _showEvidenceJson = false;
  bool _copiedNoticeVisible = false;
  _CaptionDockPartition _partition = _CaptionDockPartition.all;

  @override
  void didUpdateWidget(covariant CaptionDeliveryDiagnosticsDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _copiedNoticeVisible = false;
    }
  }

  Future<void> _copyEvidenceJson(String json) async {
    await Clipboard.setData(ClipboardData(text: json));
    widget.onEvidenceJsonCopied?.call(json);
    if (!mounted) {
      return;
    }
    setState(() => _copiedNoticeVisible = true);
  }

  Widget _buildStatusBadge({
    required int activeCount,
    required int importActiveCount,
  }) {
    final String label;
    final int tone;
    if (activeCount == 0) {
      label = '状态：暂无证据';
      tone = EditingBayTokens.textSecondary;
    } else if (activeCount ==
        CaptionDeliveryDiagnosticsDock.supportedStripCount) {
      label = '状态：9/9 全就绪';
      tone = EditingBayTokens.statusOk;
    } else if (importActiveCount > 0) {
      label =
          '状态：含导入/ASR（$activeCount/${CaptionDeliveryDiagnosticsDock.supportedStripCount}）';
      tone = EditingBayTokens.statusInfo;
    } else {
      label =
          '状态：部分就绪（$activeCount/${CaptionDeliveryDiagnosticsDock.supportedStripCount}）';
      tone = EditingBayTokens.accent;
    }
    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: CaptionDeliveryDiagnosticsDock.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(EditingBayTokens.surfaceRaised),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: Color(tone)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(tone),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _CaptionDockPartition value,
  }) {
    final selected = _partition == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: key,
            onPressed: () => setState(() {
              _partition = value;
              _copiedNoticeVisible = false;
            }),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(
                EditingBayTokens.minTouch,
                EditingBayTokens.minTouch,
              ),
              backgroundColor: Color(
                selected
                    ? EditingBayTokens.accent
                    : EditingBayTokens.surfaceRaised,
              ),
              foregroundColor: Color(
                selected
                    ? EditingBayTokens.onAccent
                    : EditingBayTokens.textPrimary,
              ),
              side: BorderSide(
                color: Color(
                  selected
                      ? EditingBayTokens.accent
                      : EditingBayTokens.hairline,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final hasAny = d != null && d.hasAnyArtifact;
    final evidenceMap =
        CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceMap(d);
    final activeStrips = evidenceMap['activeStrips']! as Map<String, bool>;
    final activeCount = evidenceMap['activeStripCount']! as int;
    final deliveryActiveCount =
        (activeStrips['exportReadinessGate']! ? 1 : 0) +
        (activeStrips['sidecarBundleExport']! ? 1 : 0) +
        (activeStrips['sidecarDeliveryManifest']! ? 1 : 0) +
        (activeStrips['sidecarDeliveryPackage']! ? 1 : 0);
    final auditActiveCount =
        (activeStrips['sidecarRoundtripAudit']! ? 1 : 0) +
        (activeStrips['bilingualSidecarAudit']! ? 1 : 0);
    final importActiveCount =
        (activeStrips['sidecarImportDiagnostics']! ? 1 : 0) +
        (activeStrips['sidecarImportMerge']! ? 1 : 0) +
        (activeStrips['asrFieldMerge']! ? 1 : 0);
    final showDelivery =
        _partition == _CaptionDockPartition.all ||
        _partition == _CaptionDockPartition.delivery;
    final showAudit =
        _partition == _CaptionDockPartition.all ||
        _partition == _CaptionDockPartition.audit;
    final showImport =
        _partition == _CaptionDockPartition.all ||
        _partition == _CaptionDockPartition.importAsr;
    final visiblePartitionCount =
        (showDelivery ? deliveryActiveCount : 0) +
        (showAudit ? auditActiveCount : 0) +
        (showImport ? importActiveCount : 0);
    final evidenceJson =
        CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(d);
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
          MergeSemantics(
            child: Semantics(
              button: true,
              selected: _expanded,
              child: InkWell(
                key: CaptionDeliveryDiagnosticsDock.toggleHeaderKey,
                onTap: () => setState(() {
                  _expanded = !_expanded;
                  _copiedNoticeVisible = false;
                }),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: EditingBayTokens.minTouch,
                    minWidth: EditingBayTokens.minTouch,
                  ),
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
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    '外挂字幕交付与审计（9 项）',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(
                                        EditingBayTokens.textPrimary,
                                      ),
                                    ),
                                  ),
                                  _buildStatusBadge(
                                    activeCount: activeCount,
                                    importActiveCount: importActiveCount,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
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
                        Semantics(
                          liveRegion: true,
                          label: '已复制 JSON 摘要',
                          child: Container(
                            key: CaptionDeliveryDiagnosticsDock.copiedNoticeKey,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                EditingBayTokens.surfaceRaised,
                              ),
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              border: Border.all(
                                color: const Color(EditingBayTokens.statusOk),
                              ),
                            ),
                            child: const Text(
                              '已复制 JSON 摘要',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(EditingBayTokens.statusOk),
                              ),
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
                        onPressed: () => setState(() {
                          _showEvidenceJson = !_showEvidenceJson;
                          _copiedNoticeVisible = false;
                        }),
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
                          foregroundColor: const Color(EditingBayTokens.accent),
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
                      key:
                          CaptionDeliveryDiagnosticsDock.evidenceJsonPreviewKey,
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
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildFilterChip(
                          key: CaptionDeliveryDiagnosticsDock.filterAllKey,
                          label: '全部（$activeCount/9）',
                          value: _CaptionDockPartition.all,
                        ),
                        _buildFilterChip(
                          key: CaptionDeliveryDiagnosticsDock.filterDeliveryKey,
                          label: '导出与交付（$deliveryActiveCount/4）',
                          value: _CaptionDockPartition.delivery,
                        ),
                        _buildFilterChip(
                          key: CaptionDeliveryDiagnosticsDock.filterAuditKey,
                          label: '往返与双语（$auditActiveCount/2）',
                          value: _CaptionDockPartition.audit,
                        ),
                        _buildFilterChip(
                          key: CaptionDeliveryDiagnosticsDock.filterImportKey,
                          label: '导入与 ASR（$importActiveCount/3）',
                          value: _CaptionDockPartition.importAsr,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (visiblePartitionCount == 0)
                      Container(
                        key: CaptionDeliveryDiagnosticsDock.filterEmptyKey,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(EditingBayTokens.surfaceRaised),
                          borderRadius: BorderRadius.circular(
                            EditingBayTokens.cardRadius,
                          ),
                          border: Border.all(
                            color: const Color(EditingBayTokens.hairline),
                          ),
                        ),
                        child: const Text(
                          '当前筛选分区暂无真实外挂字幕产物；严守诚实边界，不伪造通过样例。',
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
                          if (showDelivery &&
                              d.readinessLabel != null &&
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
                          if (showDelivery && d.bundleDocument != null) ...[
                            CaptionSidecarBundleExportStrip(
                              document: d.bundleDocument!,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showDelivery &&
                              d.deliveryManifestLabel != null &&
                              d.readinessGate != null) ...[
                            CaptionSidecarDeliveryManifestStrip(
                              deliveryLabel: d.deliveryManifestLabel!,
                              readinessGate: d.readinessGate!,
                              bilingualAudits: d.bilingualAudits,
                              asrMergePlan: d.asrMergePlan,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showDelivery &&
                              d.preassembledPackage != null) ...[
                            CaptionSidecarDeliveryPackageStrip.verifyOnly(
                              package: d.preassembledPackage!,
                            ),
                            const SizedBox(height: 8),
                          ] else if (showDelivery &&
                              d.deliveryPackageBaseName != null &&
                              d.deliveryManifest != null &&
                              d.deliveryBundle != null) ...[
                            CaptionSidecarDeliveryPackageStrip(
                              baseFileName: d.deliveryPackageBaseName!,
                              manifest: d.deliveryManifest!,
                              bundle: d.deliveryBundle!,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showAudit && d.roundtripDocument != null) ...[
                            CaptionSidecarRoundtripAuditStrip(
                              document: d.roundtripDocument!,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showAudit && d.bilingualTrack != null) ...[
                            CaptionBilingualSidecarAuditStrip(
                              track: d.bilingualTrack!,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showImport &&
                              d.importDiagnosticsInitialText != null) ...[
                            CaptionSidecarImportDiagnosticsStrip(
                              initialText: d.importDiagnosticsInitialText!,
                              targetDocument: d.importDiagnosticsTargetDocument,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showImport && d.importMergeDocument != null) ...[
                            CaptionSidecarImportMergeStrip(
                              document: d.importMergeDocument!,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (showImport &&
                              d.asrExistingCues != null &&
                              d.asrCandidates != null)
                            CaptionAsrFieldMergeStrip(
                              existingCues: d.asrExistingCues!,
                              asrCandidates: d.asrCandidates!,
                            ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
