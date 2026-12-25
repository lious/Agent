import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _RetryAssignmentFilter { all, reassigned, local }

/// Pure Flutter/Dart inline strip for XD10 Batch 16 failed-chunk retry and
/// peer-avoidance orchestration.
///
/// - Permanently locks `directRtcAvailable=false` and `verifiedOnLinuxOnly=true`
///   with zero direct-RTC toggle or bypass.
/// - Zero modal overlays; all inline policy, filter and copy controls are
///   `>= 48x48dp` targets.
class CrossDeviceChunkRetryOrchestratorStrip extends StatefulWidget {
  const CrossDeviceChunkRetryOrchestratorStrip({
    super.key,
    required this.partitionPlan,
    required this.assemblyReport,
    required this.localRole,
    required this.availablePeers,
    this.initialPolicy = const ComputeChunkRetryPolicy(),
  });

  static const Key honestyBannerKey = Key('xd10_retry_orch_honesty_banner');
  static const Key failClosedBlockKey = Key('xd10_retry_orch_fail_closed');
  static const Key toggleExcludeFailedKey = Key('xd10_retry_orch_toggle_exclude_failed');
  static const Key toggleLocalFallbackKey = Key('xd10_retry_orch_toggle_local_fallback');
  static const Key decreaseAttemptsKey = Key('xd10_retry_orch_dec_attempts');
  static const Key increaseAttemptsKey = Key('xd10_retry_orch_inc_attempts');
  static const Key statusBadgeKey = Key('xd10_retry_orch_status_badge');
  static const Key filterAllKey = Key('xd10_retry_orch_filter_all');
  static const Key filterReassignedKey = Key('xd10_retry_orch_filter_reassigned');
  static const Key filterLocalKey = Key('xd10_retry_orch_filter_local');
  static const Key filterEmptyKey = Key('xd10_retry_orch_filter_empty');
  static const Key copySummaryKey = Key('xd10_retry_orch_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_retry_orch_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  static String buildDeterministicRetryPlanSummary(ComputeChunkRetryPlan plan) {
    final buf = StringBuffer()
      ..writeln('schema=${ComputeChunkRetryPlan.schemaId}')
      ..writeln('sessionId=${plan.sessionId}')
      ..writeln('workloadId=${plan.workloadId}')
      ..writeln('kind=${plan.kind.name}')
      ..writeln('localRole=${plan.localRole.name}')
      ..writeln('skippedCompleted=${plan.skippedCompletedChunkCount}')
      ..writeln('skippedPending=${plan.skippedPendingChunkCount}')
      ..writeln('reassignedPeerCount=${plan.reassignedPeerCount}')
      ..writeln('localFallbackRetryCount=${plan.localFallbackRetryCount}')
      ..writeln(
        'permanentlyBlockedChunkIds='
        '${plan.permanentlyBlockedChunkIds.isEmpty ? 'none' : plan.permanentlyBlockedChunkIds.join(',')}',
      );
    for (final item in plan.retryAssignments) {
      final target = item.decision.selectedPeerId ?? 'localFallback';
      final excluded =
          item.excludedPeerIds.isEmpty ? 'none' : item.excludedPeerIds.join(',');
      buf.writeln(
        'assignment=chunk#${item.chunkIndex}|jobId=${item.jobId}|'
        'nextAttempt=${item.nextAttemptNumber}|target=$target|'
        'excludedPeerIds=$excluded|finalLocalEscalation=${item.isFinalLocalFallbackEscalation}',
      );
    }
    for (final lock in permanentHonestyLocks) {
      buf.writeln('honestyLock=$lock');
    }
    return buf.toString().trimRight();
  }

  final ComputeWorkloadPartitionPlan partitionPlan;
  final ComputeWorkloadAssemblyReport assemblyReport;
  final ComputeSessionRole localRole;
  final List<ComputePeerCapabilityProfile> availablePeers;
  final ComputeChunkRetryPolicy initialPolicy;

  @override
  State<CrossDeviceChunkRetryOrchestratorStrip> createState() =>
      _CrossDeviceChunkRetryOrchestratorStripState();
}

class _CrossDeviceChunkRetryOrchestratorStripState
    extends State<CrossDeviceChunkRetryOrchestratorStrip> {
  static const Color _surfaceBg = Color(EditingBayTokens.canvas);
  static const Color _cardBg = Color(EditingBayTokens.surface);
  static const Color _surfaceRaised = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accent = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentAmber = Color(EditingBayTokens.statusWarn);
  static const Color _accentGreen = Color(EditingBayTokens.statusOk);
  static const Color _accentRed = Color(EditingBayTokens.statusError);
  static const Color _accentBlue = Color(EditingBayTokens.statusInfo);

  late int _maxAttemptsPerChunk;
  late bool _excludeFailedPeers;
  late bool _fallbackToLocalOnExhausted;
  _RetryAssignmentFilter _filter = _RetryAssignmentFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _maxAttemptsPerChunk = widget.initialPolicy.maxAttemptsPerChunk;
    _excludeFailedPeers = widget.initialPolicy.excludeFailedPeers;
    _fallbackToLocalOnExhausted = widget.initialPolicy.fallbackToLocalOnExhausted;
  }

  @override
  void didUpdateWidget(
    covariant CrossDeviceChunkRetryOrchestratorStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partitionPlan != widget.partitionPlan ||
        oldWidget.assemblyReport != widget.assemblyReport ||
        oldWidget.localRole != widget.localRole ||
        oldWidget.availablePeers != widget.availablePeers ||
        oldWidget.initialPolicy != widget.initialPolicy) {
      _copiedSummary = false;
    }
  }

  void _copySummary(ComputeChunkRetryPlan plan) {
    final text = CrossDeviceChunkRetryOrchestratorStrip
        .buildDeterministicRetryPlanSummary(plan);
    Clipboard.setData(ClipboardData(text: text));
    setState(() => _copiedSummary = true);
  }

  @override
  Widget build(BuildContext context) {
    ComputeChunkRetryPlan? plan;
    String? failClosedError;

    try {
      plan = ComputeChunkRetryOrchestrator.planRetries(
        partitionPlan: widget.partitionPlan,
        assemblyReport: widget.assemblyReport,
        localRole: widget.localRole,
        availablePeers: widget.availablePeers,
        policy: ComputeChunkRetryPolicy(
          maxAttemptsPerChunk: _maxAttemptsPerChunk,
          excludeFailedPeers: _excludeFailedPeers,
          fallbackToLocalOnExhausted: _fallbackToLocalOnExhausted,
        ),
      );
    } on ArgumentError catch (e) {
      failClosedError = e.toString();
    } on StateError catch (e) {
      failClosedError = e.toString();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceBg,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildHonestyBanner(plan),
          const SizedBox(height: 12),
          _buildHeader(plan: plan, failClosedError: failClosedError),
          const SizedBox(height: 10),
          _buildPolicyControls(),
          const SizedBox(height: 10),
          if (failClosedError != null)
            _buildFailClosedCard(failClosedError)
          else if (plan != null)
            _buildPlanBody(plan),
        ],
      ),
    );
  }

  Widget _buildHeader({
    required ComputeChunkRetryPlan? plan,
    required String? failClosedError,
  }) {
    final String badgeLabel;
    final Color badgeColor;
    if (failClosedError != null) {
      badgeLabel = '校验阻断';
      badgeColor = _accentRed;
    } else if (plan != null && plan.permanentlyBlockedChunkIds.isNotEmpty) {
      badgeLabel = '存在永久阻断';
      badgeColor = _accentRed;
    } else if (plan != null && plan.retryAssignments.isNotEmpty) {
      badgeLabel = '已排期重试';
      badgeColor = _accentGreen;
    } else {
      badgeLabel = '无待重试分片';
      badgeColor = _accentBlue;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const Text(
          'XD10 失败分片重试与故障节点避让编排条',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        Container(
          key: CrossDeviceChunkRetryOrchestratorStrip.statusBadgeKey,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: badgeColor.withValues(alpha: 0.65)),
          ),
          child: Text(
            badgeLabel,
            style: TextStyle(
              color: badgeColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (failClosedError == null && plan != null) ...<Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: OutlinedButton(
              key: CrossDeviceChunkRetryOrchestratorStrip.copySummaryKey,
              onPressed: () => _copySummary(plan),
              style: OutlinedButton.styleFrom(
                backgroundColor: _surfaceRaised,
                foregroundColor: _textPrimary,
                side: const BorderSide(color: _borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(EditingBayTokens.cardRadius),
                ),
                minimumSize: const Size(
                  EditingBayTokens.minTouch,
                  EditingBayTokens.minTouch,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              child: const Text('复制重试编排摘要', style: TextStyle(fontSize: 12)),
            ),
          ),
          if (_copiedSummary)
            Container(
              key: CrossDeviceChunkRetryOrchestratorStrip.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _accentGreen.withValues(alpha: 0.16),
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
                border: Border.all(color: _accentGreen.withValues(alpha: 0.65)),
              ),
              child: const Text(
                '已复制重试编排摘要',
                style: TextStyle(
                  color: _accentGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildHonestyBanner(ComputeChunkRetryPlan? plan) {
    final directRtc = plan?.directRtcAvailable ?? false;
    final linuxOnly = plan?.verifiedOnLinuxOnly ?? true;
    return Container(
      key: CrossDeviceChunkRetryOrchestratorStrip.honestyBannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusWarn).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.55)),
      ),
      child: Text(
        '不可关闭诚实口径（禁止重试或绕过直接 RTC；仅云端 Linux 验证）：'
        'directRtcAvailable=$directRtc · '
        'verifiedOnLinuxOnly=$linuxOnly · '
        'schema=${ComputeChunkRetryPlan.schemaId}',
        style: const TextStyle(
          color: _accentAmber,
          fontSize: 12,
          height: 1.4,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildPolicyControls() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        _policyButton(
          key: CrossDeviceChunkRetryOrchestratorStrip.toggleExcludeFailedKey,
          selected: _excludeFailedPeers,
          label: '避让故障节点: ${_excludeFailedPeers ? '开' : '关'}',
          onPressed: () => setState(() {
            _excludeFailedPeers = !_excludeFailedPeers;
            _copiedSummary = false;
          }),
        ),
        _policyButton(
          key: CrossDeviceChunkRetryOrchestratorStrip.toggleLocalFallbackKey,
          selected: _fallbackToLocalOnExhausted,
          label: '耗尽后本地兜底: ${_fallbackToLocalOnExhausted ? '开' : '关'}',
          onPressed: () => setState(() {
            _fallbackToLocalOnExhausted = !_fallbackToLocalOnExhausted;
            _copiedSummary = false;
          }),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: CrossDeviceChunkRetryOrchestratorStrip.decreaseAttemptsKey,
            onPressed: _maxAttemptsPerChunk > 1
                ? () => setState(() {
                      _maxAttemptsPerChunk -= 1;
                      _copiedSummary = false;
                    })
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: _textPrimary,
              backgroundColor: _cardBg,
              side: const BorderSide(color: _borderColor),
              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
              ),
              minimumSize: const Size(
                EditingBayTokens.minTouch,
                EditingBayTokens.minTouch,
              ),
            ),
            child: const Text('−'),
          ),
        ),
        Text(
          '最大尝试次数: $_maxAttemptsPerChunk',
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: OutlinedButton(
            key: CrossDeviceChunkRetryOrchestratorStrip.increaseAttemptsKey,
            onPressed: () => setState(() {
              _maxAttemptsPerChunk += 1;
              _copiedSummary = false;
            }),
            style: OutlinedButton.styleFrom(
              foregroundColor: _textPrimary,
              backgroundColor: _cardBg,
              side: const BorderSide(color: _borderColor),
              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
              ),
              minimumSize: const Size(
                EditingBayTokens.minTouch,
                EditingBayTokens.minTouch,
              ),
            ),
            child: const Text('+'),
          ),
        ),
      ],
    );
  }

  Widget _policyButton({
    required Key key,
    required bool selected,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      key: key,
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: selected ? _accent : _cardBg,
            foregroundColor: selected ? _onAccent : _textPrimary,
            side: BorderSide(color: selected ? _accent : _borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            ),
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
      ),
    );
  }

  Widget _buildFailClosedCard(String errorText) {
    return Container(
      key: CrossDeviceChunkRetryOrchestratorStrip.failClosedBlockKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusError).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentRed.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Fail-Closed 拦截：重试编排输入校验失败',
            style: TextStyle(
              color: _accentRed,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            errorText,
            style: const TextStyle(color: _textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanBody(ComputeChunkRetryPlan plan) {
    final totalCount = plan.retryAssignments.length;
    final reassignedItems = plan.retryAssignments
        .where((item) => item.decision.selectedPeerId != null)
        .toList(growable: false);
    final localItems = plan.retryAssignments
        .where((item) => item.decision.selectedPeerId == null)
        .toList(growable: false);

    final List<ComputeChunkRetryAssignment> visibleItems;
    switch (_filter) {
      case _RetryAssignmentFilter.all:
        visibleItems = plan.retryAssignments;
      case _RetryAssignmentFilter.reassigned:
        visibleItems = reassignedItems;
      case _RetryAssignmentFilter.local:
        visibleItems = localItems;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '会话 ${plan.sessionId} · 作业 ${plan.workloadId} (${plan.kind.name}, ${plan.localRole.name})',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '跳过已完成 ${plan.skippedCompletedChunkCount} · 跳过待执行 ${plan.skippedPendingChunkCount} · '
                '改派节点 ${plan.reassignedPeerCount} · 本地兜底重排 ${plan.localFallbackRetryCount}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              if (plan.permanentlyBlockedChunkIds.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '永久阻断分片（达到最大尝试次数）：${plan.permanentlyBlockedChunkIds.join(', ')}',
                  style: const TextStyle(
                    color: _accentRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _policyButton(
              key: CrossDeviceChunkRetryOrchestratorStrip.filterAllKey,
              selected: _filter == _RetryAssignmentFilter.all,
              label: '全部重排 ($totalCount)',
              onPressed: () => setState(() {
                _filter = _RetryAssignmentFilter.all;
                _copiedSummary = false;
              }),
            ),
            _policyButton(
              key: CrossDeviceChunkRetryOrchestratorStrip.filterReassignedKey,
              selected: _filter == _RetryAssignmentFilter.reassigned,
              label: '远端改派 (${reassignedItems.length})',
              onPressed: () => setState(() {
                _filter = _RetryAssignmentFilter.reassigned;
                _copiedSummary = false;
              }),
            ),
            _policyButton(
              key: CrossDeviceChunkRetryOrchestratorStrip.filterLocalKey,
              selected: _filter == _RetryAssignmentFilter.local,
              label: '本地兜底 (${localItems.length})',
              onPressed: () => setState(() {
                _filter = _RetryAssignmentFilter.local;
                _copiedSummary = false;
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: _borderColor),
          ),
          child: plan.retryAssignments.isEmpty
              ? const Text(
                  '当前无可重排的失败分片。',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                )
              : visibleItems.isEmpty
                  ? Container(
                      key: CrossDeviceChunkRetryOrchestratorStrip.filterEmptyKey,
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _surfaceRaised,
                        borderRadius:
                            BorderRadius.circular(EditingBayTokens.cardRadius),
                        border: Border.all(color: _borderColor),
                      ),
                      child: const Text(
                        '当前筛选条件下无匹配的重排分片，可切换回「全部重排」查看完整编排。',
                        style: TextStyle(color: _textSecondary, fontSize: 12),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final item in visibleItems)
                          _buildAssignmentRow(item),
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildAssignmentRow(ComputeChunkRetryAssignment item) {
    final target = item.decision.selectedPeerId ?? 'localFallback';
    final color = item.isFinalLocalFallbackEscalation
        ? _accentAmber
        : (item.decision.selectedPeerId != null ? _accentGreen : _accentBlue);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            '#${item.chunkIndex} try#${item.nextAttemptNumber}',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '${item.jobId} -> $target · '
            '避让=${item.excludedPeerIds.isEmpty ? 'none' : item.excludedPeerIds.join(',')} · '
            'finalLocalEscalation=${item.isFinalLocalFallbackEscalation}',
            style: const TextStyle(color: _textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
