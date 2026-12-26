/// P0 UI Batch 21 + Slice X27: XD10 same-session cross-device compute audit
/// evidence bundle & tamper-evident verification inline workbench strip.
///
/// Pure Flutter/Dart UI shell wired directly to
/// `packages/studio_peer_ui/lib/compute_session_audit_bundle_builder.dart`.
/// Strictly Web-safe, inline-only (zero popups), fail-closed on invalid or
/// tampered bundles, with all interactive targets >= 48x48dp, liveRegion
/// 4-state status badge, deterministic zero-clock summary copy, and permanent
/// honesty lock badges.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_session_workload_checkpoint_planner.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _AuditWorkloadFilter { all, ready, inProgress, blocked }

final class _ResolvedAuditState {
  const _ResolvedAuditState.ok({
    required this.bundle,
    required this.verification,
  }) : errorMessage = null;

  const _ResolvedAuditState.error(this.errorMessage)
    : bundle = null,
      verification = null;

  final ComputeSessionAuditBundle? bundle;
  final ComputeSessionAuditVerificationResult? verification;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

/// Inline dark-workbench strip for assembling, verifying, and inspecting an
/// XD10 same-session compute audit evidence bundle.
class CrossDeviceSessionAuditBundleStrip extends StatefulWidget {
  /// Builds and verifies a [ComputeSessionAuditBundle] directly from live
  /// XD10 artifacts. Fails closed into an inline error card if inputs are
  /// invalid or mismatched.
  const CrossDeviceSessionAuditBundleStrip({
    super.key,
    required this.sessionId,
    required this.finalizationReceipts,
    this.multiWorkloadSchedule,
    this.drainPlans = const <ComputeSessionPeerDrainPlan>[],
    this.checkpoints = const <ComputeSessionWorkloadCheckpoint>[],
    this.resumePlans = const <ComputeSessionWorkloadResumePlan>[],
    this.onAuditVerified,
    this.onSelectWorkload,
  }) : rawBundleJson = null;

  /// Deserializes and verifies a sealed [ComputeSessionAuditBundle] JSON
  /// payload. Fails closed on malformed JSON, schema mismatch, forged honesty
  /// locks, count mismatch, or tampered `bundleSha256`.
  const CrossDeviceSessionAuditBundleStrip.fromBundleJson({
    super.key,
    required String this.rawBundleJson,
    this.onAuditVerified,
    this.onSelectWorkload,
  }) :
       sessionId = '',
       finalizationReceipts = const <ComputeWorkloadFinalizationReceipt>[],
       multiWorkloadSchedule = null,
       drainPlans = const <ComputeSessionPeerDrainPlan>[],
       checkpoints = const <ComputeSessionWorkloadCheckpoint>[],
       resumePlans = const <ComputeSessionWorkloadResumePlan>[];

  static const Key statusBadgeKey = Key('xd10_audit_bundle_status_badge');
  static const Key filterEmptyKey = Key('xd10_audit_bundle_filter_empty');
  static const Key copySummaryKey = Key('xd10_audit_bundle_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_audit_bundle_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnLinuxOnly=true',
    'sixPlatformVerified=false',
    'physicalDeviceVerified=false',
    'previewExportConsistent=false',
  ];

  /// Pure zero-clock deterministic plain-text summary of a verified XD10
  /// session audit bundle, including its tamper-evident SHA256 digest and all
  /// permanent honesty locks.
  static String buildDeterministicAuditSummary({
    required ComputeSessionAuditBundle bundle,
    required ComputeSessionAuditVerificationResult verification,
  }) {
    final lines = <String>[
      'XD10 Session Audit Bundle Summary',
      'sessionId=${bundle.sessionId}',
      'auditStatus=${bundle.auditStatus.name}',
      'verified=${verification.valid}',
      'bundleSha256=${bundle.bundleSha256}',
      'workloads=${bundle.readyWorkloadCount}/${bundle.totalWorkloadCount} ready, blocked=${bundle.blockedWorkloadCount}',
      'chunks=remote:${bundle.totalRemoteCompletedChunks}, localFallback:${bundle.totalLocalFallbackCompletedChunks}',
      'drainPeers=${bundle.totalDrainedPeerCount}, drainPlans=${bundle.drainPlanSha256List.length}',
      'resumedChunks=${bundle.totalResumedChunkCount}, checkpoints=${bundle.checkpointSha256List.length}, resumePlans=${bundle.resumePlanSha256List.length}',
      'scheduleAttached=${bundle.scheduleSha256 != null}',
      'honestyLocks=${permanentHonestyLocks.join(', ')}',
    ];
    return lines.join('\n');
  }

  final String sessionId;
  final ComputeSessionMultiWorkloadSchedule? multiWorkloadSchedule;
  final List<ComputeWorkloadFinalizationReceipt> finalizationReceipts;
  final List<ComputeSessionPeerDrainPlan> drainPlans;
  final List<ComputeSessionWorkloadCheckpoint> checkpoints;
  final List<ComputeSessionWorkloadResumePlan> resumePlans;
  final String? rawBundleJson;

  final ValueChanged<ComputeSessionAuditVerificationResult>? onAuditVerified;
  final ValueChanged<String>? onSelectWorkload;

  @override
  State<CrossDeviceSessionAuditBundleStrip> createState() =>
      _CrossDeviceSessionAuditBundleStripState();
}

class _CrossDeviceSessionAuditBundleStripState
    extends State<CrossDeviceSessionAuditBundleStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _bgRaised = Color(EditingBayTokens.surfaceRaised);
  static const Color _border = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _green = Color(EditingBayTokens.statusOk);
  static const Color _amber = Color(EditingBayTokens.statusWarn);
  static const Color _red = Color(EditingBayTokens.statusError);
  static const Color _sky = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);

  late _ResolvedAuditState _resolved;
  _AuditWorkloadFilter _filter = _AuditWorkloadFilter.all;
  bool _showHashChain = false;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _resolveAndNotify();
  }

  @override
  void didUpdateWidget(covariant CrossDeviceSessionAuditBundleStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawBundleJson != widget.rawBundleJson ||
        oldWidget.sessionId != widget.sessionId ||
        oldWidget.multiWorkloadSchedule != widget.multiWorkloadSchedule ||
        oldWidget.finalizationReceipts != widget.finalizationReceipts ||
        oldWidget.drainPlans != widget.drainPlans ||
        oldWidget.checkpoints != widget.checkpoints ||
        oldWidget.resumePlans != widget.resumePlans) {
      _copiedSummary = false;
      _resolveAndNotify();
    }
  }

  void _resolveAndNotify() {
    _resolved = _resolve();
    final verification = _resolved.verification;
    if (verification != null && widget.onAuditVerified != null) {
      widget.onAuditVerified!(verification);
    }
  }

  _ResolvedAuditState _resolve() {
    try {
      final ComputeSessionAuditBundle bundle;
      final rawJson = widget.rawBundleJson;
      if (rawJson != null) {
        final decoded = jsonDecode(rawJson);
        if (decoded is! Map) {
          throw const FormatException('Audit bundle JSON root must be an object');
        }
        final normalized = decoded.map<String, Object?>(
          (dynamic k, dynamic v) => MapEntry<String, Object?>(k.toString(), v),
        );
        bundle = ComputeSessionAuditBundle.fromJson(normalized);
      } else {
        bundle = ComputeSessionAuditBundleBuilder.build(
          sessionId: widget.sessionId,
          multiWorkloadSchedule: widget.multiWorkloadSchedule,
          finalizationReceipts: widget.finalizationReceipts,
          drainPlans: widget.drainPlans,
          checkpoints: widget.checkpoints,
          resumePlans: widget.resumePlans,
        );
      }

      final verification = ComputeSessionAuditBundleBuilder.verify(bundle);
      if (!verification.valid) {
        return _ResolvedAuditState.error(
          '审计证据包验签失败：${verification.mismatchReasons.join('；')}',
        );
      }
      return _ResolvedAuditState.ok(bundle: bundle, verification: verification);
    } on ArgumentError catch (e) {
      return _ResolvedAuditState.error('审计证据包输入校验失败：${e.message ?? e}');
    } on FormatException catch (e) {
      return _ResolvedAuditState.error('审计证据包解析或完整性校验失败：${e.message}');
    }
  }

  Future<void> _copySummary(
    ComputeSessionAuditBundle bundle,
    ComputeSessionAuditVerificationResult verification,
  ) async {
    final text =
        CrossDeviceSessionAuditBundleStrip.buildDeterministicAuditSummary(
          bundle: bundle,
          verification: verification,
        );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    setState(() => _copiedSummary = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved.hasError) {
      return _buildErrorCard(_resolved.errorMessage!);
    }
    final bundle = _resolved.bundle!;
    final verification = _resolved.verification!;
    final filteredWorkloads = _applyFilter(bundle.workloadSummaries);

    return Container(
      key: const Key('xd10_audit_bundle_strip'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(bundle, verification),
          const SizedBox(height: 12),
          _buildKpiRow(bundle),
          const SizedBox(height: 12),
          _buildHashChainSection(bundle),
          const SizedBox(height: 12),
          _buildFilterRow(bundle),
          const SizedBox(height: 10),
          if (filteredWorkloads.isEmpty)
            Container(
              key: CrossDeviceSessionAuditBundleStrip.filterEmptyKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: _bgRaised,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _border),
              ),
              child: const Text(
                '当前筛选条件下暂无工作负载记录。',
                style: TextStyle(color: _textSecondary, fontSize: 13),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < filteredWorkloads.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  _buildWorkloadRow(filteredWorkloads[i]),
                ],
              ],
            ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: CrossDeviceSessionAuditBundleStrip.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('xd10_audit_bundle_error_card'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _red.withValues(alpha: 0.7)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _buildStatusBadge('状态：校验阻断', _red),
              _buildPill('审计证据包校验阻断', _red),
              const Text(
                'Fail-Closed 保护已触发',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgRaised,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _border),
            ),
            child: Text(
              message,
              style: const TextStyle(color: _textPrimary, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildHeader(
    ComputeSessionAuditBundle bundle,
    ComputeSessionAuditVerificationResult verification,
  ) {
    final statusColor = _auditStatusColor(bundle.auditStatus);
    final statusLabel = _auditStatusLabel(bundle.auditStatus);
    final liveStatusLabel = _liveStatusLabel(bundle.auditStatus);
    final shortSha = bundle.bundleSha256.length >= 12
        ? bundle.bundleSha256.substring(0, 12)
        : bundle.bundleSha256;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const Text(
          '同会话跨端计算审计证据包',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _buildStatusBadge(liveStatusLabel, statusColor),
        _buildPill('会话 ${bundle.sessionId}', _sky),
        _buildPill(statusLabel, statusColor),
        _buildPill(
          verification.valid ? '验签通过' : '验签失败',
          verification.valid ? _green : _red,
        ),
        _buildPill('SHA256 $shortSha…', _textSecondary),
        MergeSemantics(
          child: Semantics(
            button: true,
            label: '复制审计摘要',
            child: InkWell(
              key: CrossDeviceSessionAuditBundleStrip.copySummaryKey,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              onTap: () => _copySummary(bundle, verification),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: EditingBayTokens.minTouch,
                  minWidth: EditingBayTokens.minTouch,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _bgRaised,
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(color: _sky.withValues(alpha: 0.7)),
                  ),
                  child: const Text(
                    '复制审计摘要',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            child: Container(
              key: CrossDeviceSessionAuditBundleStrip.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _green.withValues(alpha: 0.65)),
              ),
              child: const Text(
                '已复制摘要',
                style: TextStyle(
                  color: _green,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildKpiRow(ComputeSessionAuditBundle bundle) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildKpiTile(
          '工作负载',
          '${bundle.readyWorkloadCount}/${bundle.totalWorkloadCount} 就绪',
          sub: '阻断 ${bundle.blockedWorkloadCount}',
          accent: bundle.blockedWorkloadCount > 0 ? _red : _green,
        ),
        _buildKpiTile(
          '分片来源',
          '远端 ${bundle.totalRemoteCompletedChunks}',
          sub: '本地回退 ${bundle.totalLocalFallbackCompletedChunks}',
          accent: _sky,
        ),
        _buildKpiTile(
          '节点排空',
          '${bundle.totalDrainedPeerCount} 节点',
          sub: '疏散计划 ${bundle.drainPlanSha256List.length}',
          accent: _amber,
        ),
        _buildKpiTile(
          '断点恢复',
          '${bundle.totalResumedChunkCount} 分片',
          sub: '快照 ${bundle.checkpointSha256List.length}',
          accent: _sky,
        ),
      ],
    );
  }

  Widget _buildKpiTile(
    String label,
    String value, {
    required String sub,
    required Color accent,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildHashChainSection(ComputeSessionAuditBundle bundle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MergeSemantics(
          child: Semantics(
            button: true,
            selected: _showHashChain,
            child: InkWell(
              key: const Key('xd10_audit_hash_chain_toggle'),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              onTap: () => setState(() {
                _showHashChain = !_showHashChain;
                _copiedSummary = false;
              }),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: EditingBayTokens.minTouch,
                  minWidth: EditingBayTokens.minTouch,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _bgRaised,
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(color: _showHashChain ? _sky : _border),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        _showHashChain ? '收起跨批次哈希证据链' : '展开跨批次哈希证据链',
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '调度 ${bundle.scheduleSha256 == null ? 0 : 1} · 排空 ${bundle.drainPlanSha256List.length} · 快照 ${bundle.checkpointSha256List.length} · 恢复 ${bundle.resumePlanSha256List.length}',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_showHashChain) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            key: const Key('xd10_audit_hash_chain_panel'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildHashLine('封签 bundleSha256', bundle.bundleSha256),
                if (bundle.scheduleSha256 != null)
                  _buildHashLine('多负载调度 scheduleSha256', bundle.scheduleSha256!),
                for (var i = 0; i < bundle.drainPlanSha256List.length; i++)
                  _buildHashLine(
                    '节点排空 drainPlan[${i + 1}]',
                    bundle.drainPlanSha256List[i],
                  ),
                for (var i = 0; i < bundle.checkpointSha256List.length; i++)
                  _buildHashLine(
                    '断点快照 checkpoint[${i + 1}]',
                    bundle.checkpointSha256List[i],
                  ),
                for (var i = 0; i < bundle.resumePlanSha256List.length; i++)
                  _buildHashLine(
                    '恢复计划 resumePlan[${i + 1}]',
                    bundle.resumePlanSha256List[i],
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHashLine(String label, String digest) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            digest,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(ComputeSessionAuditBundle bundle) {
    final inProgressCount =
        bundle.totalWorkloadCount -
        bundle.readyWorkloadCount -
        bundle.blockedWorkloadCount;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildFilterChip(
          key: const Key('xd10_audit_filter_all'),
          label: '全部 (${bundle.totalWorkloadCount})',
          target: _AuditWorkloadFilter.all,
        ),
        _buildFilterChip(
          key: const Key('xd10_audit_filter_ready'),
          label: '可提交 (${bundle.readyWorkloadCount})',
          target: _AuditWorkloadFilter.ready,
        ),
        _buildFilterChip(
          key: const Key('xd10_audit_filter_in_progress'),
          label: '进行中 ($inProgressCount)',
          target: _AuditWorkloadFilter.inProgress,
        ),
        _buildFilterChip(
          key: const Key('xd10_audit_filter_blocked'),
          label: '已阻断 (${bundle.blockedWorkloadCount})',
          target: _AuditWorkloadFilter.blocked,
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _AuditWorkloadFilter target,
  }) {
    final selected = _filter == target;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          onTap: () => setState(() {
            _filter = target;
            _copiedSummary = false;
          }),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EditingBayTokens.minTouch,
              minWidth: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _sky : _bgRaised,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: selected ? _sky : _border),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _onAccent : _textPrimary,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWorkloadRow(ComputeSessionAuditWorkloadSummary summary) {
    final statusColor = _workloadStatusColor(summary.status);
    final statusLabel = _workloadStatusLabel(summary.status);
    final shortManifest = summary.manifestSha256 == null
        ? '未封签'
        : '${summary.manifestSha256!.substring(0, 10)}…';

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          key: Key('xd10_audit_workload_${summary.workloadId}'),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          onTap: () {
            if (_copiedSummary) {
              setState(() => _copiedSummary = false);
            }
            widget.onSelectWorkload?.call(summary.workloadId);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EditingBayTokens.minTouch,
              minWidth: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        summary.workloadId,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      _buildPill(_kindLabel(summary.kind), _sky),
                      _buildPill(statusLabel, statusColor),
                      if (summary.canCommitOutput) _buildPill('允许提交产物', _green),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: <Widget>[
                      Text(
                        '分片 ${summary.completedChunkCount}/${summary.totalChunkCount}（远端 ${summary.remoteCompletedChunkCount} · 本地回退 ${summary.localFallbackCompletedChunkCount}）',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '清单 $shortManifest',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHonestyFooter() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _buildPill('直接 RTC 不可用（托管网络策略）', _amber),
        _buildPill('仅限云端 Linux 本机验证', _textSecondary),
        _buildPill('未完成六端真机验收', _textSecondary),
      ],
    );
  }

  Widget _buildPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  List<ComputeSessionAuditWorkloadSummary> _applyFilter(
    List<ComputeSessionAuditWorkloadSummary> items,
  ) {
    return switch (_filter) {
      _AuditWorkloadFilter.all => items,
      _AuditWorkloadFilter.ready =>
        items
            .where(
              (s) =>
                  s.status == ComputeWorkloadFinalizationStatus.readyToCommit,
            )
            .toList(growable: false),
      _AuditWorkloadFilter.inProgress =>
        items
            .where(
              (s) =>
                  s.status != ComputeWorkloadFinalizationStatus.readyToCommit &&
                  s.status !=
                      ComputeWorkloadFinalizationStatus
                          .blockedRequiresIntervention,
            )
            .toList(growable: false),
      _AuditWorkloadFilter.blocked =>
        items
            .where(
              (s) =>
                  s.status ==
                  ComputeWorkloadFinalizationStatus.blockedRequiresIntervention,
            )
            .toList(growable: false),
    };
  }

  static Color _auditStatusColor(ComputeSessionAuditStatus status) {
    return switch (status) {
      ComputeSessionAuditStatus.allReadyToCommit => _green,
      ComputeSessionAuditStatus.inProgressOrRetryable => _amber,
      ComputeSessionAuditStatus.blockedRequiresIntervention => _red,
    };
  }

  static String _auditStatusLabel(ComputeSessionAuditStatus status) {
    return switch (status) {
      ComputeSessionAuditStatus.allReadyToCommit => '全部可提交',
      ComputeSessionAuditStatus.inProgressOrRetryable => '进行中/可重试',
      ComputeSessionAuditStatus.blockedRequiresIntervention => '已阻断需介入',
    };
  }

  static String _liveStatusLabel(ComputeSessionAuditStatus status) {
    return switch (status) {
      ComputeSessionAuditStatus.allReadyToCommit => '状态：全部可提交',
      ComputeSessionAuditStatus.inProgressOrRetryable => '状态：进行中/可重试',
      ComputeSessionAuditStatus.blockedRequiresIntervention => '状态：已阻断需介入',
    };
  }

  static Color _workloadStatusColor(ComputeWorkloadFinalizationStatus status) {
    return switch (status) {
      ComputeWorkloadFinalizationStatus.readyToCommit => _green,
      ComputeWorkloadFinalizationStatus.blockedRequiresIntervention => _red,
      _ => _amber,
    };
  }

  static String _workloadStatusLabel(ComputeWorkloadFinalizationStatus status) {
    return switch (status) {
      ComputeWorkloadFinalizationStatus.readyToCommit => '可提交',
      ComputeWorkloadFinalizationStatus.blockedRequiresIntervention => '已阻断',
      _ => '进行中',
    };
  }

  static String _kindLabel(ComputeWorkloadKind kind) {
    return switch (kind) {
      ComputeWorkloadKind.renderSegment => '分段渲染',
      ComputeWorkloadKind.proxyTranscode => '代理转码',
      ComputeWorkloadKind.audioWaveform => '音频波形',
    };
  }
}
