import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_chunk_retry_orchestrator.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _FinalizerEntryFilter { all, remoteOnly, localFallbackOnly }

/// Read-only inline high-contrast dark workbench strip for XD10 Batch 17
/// `ComputeWorkloadExecutionFinalizer` (`studio.computeWorkloadFinalizationReceipt.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, zero write switches, and zero direct-RTC toggles.
class CrossDeviceExecutionFinalizerStrip extends StatefulWidget {
  const CrossDeviceExecutionFinalizerStrip({
    super.key,
    required this.partitionPlan,
    required this.assemblyReport,
    this.retryPlan,
  });

  final ComputeWorkloadPartitionPlan partitionPlan;
  final ComputeWorkloadAssemblyReport assemblyReport;
  final ComputeChunkRetryPlan? retryPlan;

  @override
  State<CrossDeviceExecutionFinalizerStrip> createState() =>
      _CrossDeviceExecutionFinalizerStripState();
}

class _CrossDeviceExecutionFinalizerStripState
    extends State<CrossDeviceExecutionFinalizerStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  _FinalizerEntryFilter _filter = _FinalizerEntryFilter.all;

  (ComputeWorkloadFinalizationReceipt?, String?) _computeReceipt() {
    try {
      final receipt = ComputeWorkloadExecutionFinalizer.finalize(
        partitionPlan: widget.partitionPlan,
        assemblyReport: widget.assemblyReport,
        retryPlan: widget.retryPlan,
      );
      return (receipt, null);
    } on ArgumentError catch (err) {
      return (null, err.toString());
    }
  }

  (String, Color) _statusStyle(ComputeWorkloadFinalizationStatus status) {
    switch (status) {
      case ComputeWorkloadFinalizationStatus.readyToCommit:
        return ('可提交交付 (readyToCommit)', _accentReady);
      case ComputeWorkloadFinalizationStatus.awaitingPending:
        return ('等待在途分片 (awaitingPending)', _accentWarn);
      case ComputeWorkloadFinalizationStatus.retryablePartial:
        return ('可重试部分完成 (retryablePartial)', _accentWarn);
      case ComputeWorkloadFinalizationStatus.blockedRequiresIntervention:
        return ('阻断需介入 (blockedRequiresIntervention)', _accentBlock);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (receipt, error) = _computeReceipt();
    if (error != null || receipt == null) {
      return Container(
        key: const Key('xd10_finalizer_error_card'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _accentBlock),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '跨端交付门禁 · 输入校验失败（Fail-Closed）',
              style: TextStyle(
                color: _accentBlock,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error ?? '未知校验错误',
              style: const TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final (statusLabel, statusColor) = _statusStyle(receipt.status);
    final filteredEntries = receipt.orderedEntries.where((entry) {
      switch (_filter) {
        case _FinalizerEntryFilter.all:
          return true;
        case _FinalizerEntryFilter.remoteOnly:
          return !entry.executedViaLocalFallback;
        case _FinalizerEntryFilter.localFallbackOnly:
          return entry.executedViaLocalFallback;
      }
    }).toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '跨端分片交付门禁（studio.computeWorkloadFinalizationReceipt.v1）',
                  style: TextStyle(
                    color: _textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                key: const Key('xd10_finalizer_status_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 3 non-dismissible honesty locks.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _honestyChip('directRtcAvailable = ${receipt.directRtcAvailable}'),
              _honestyChip('verifiedOnLinuxOnly = ${receipt.verifiedOnLinuxOnly}'),
              _honestyChip(
                'sixPlatformHardwareVerified = ${receipt.sixPlatformHardwareVerified}',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: receipt.canCommitOutput ? _accentReady : _borderColor,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  receipt.canCommitOutput
                      ? '交付封印 SHA-256（canCommitOutput = true）'
                      : '交付封印（canCommitOutput = false）',
                  style: TextStyle(
                    color: receipt.canCommitOutput ? _accentReady : _textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  receipt.manifestSha256 ?? '未就绪（manifestSha256 = null）',
                  key: const Key('xd10_finalizer_manifest_sha256'),
                  style: const TextStyle(color: _textPrimary, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metricPill(
                '已完成：${receipt.completedChunkCount}/${receipt.totalChunkCount}',
                _textPrimary,
              ),
              _metricPill('远端完成：${receipt.remoteCompletedChunkCount}', _accentReady),
              _metricPill(
                '本地回退：${receipt.localFallbackCompletedChunkCount}',
                _accentWarn,
              ),
              _metricPill(
                '已排期重试：${receipt.scheduledRetryChunkCount}',
                _textSecondary,
              ),
            ],
          ),
          if (receipt.blockingReasons.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('xd10_finalizer_blocking_reasons'),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentBlock),
              ),
              child: Text(
                '阻断原因：${receipt.blockingReasons.join(' · ')}',
                style: const TextStyle(color: _accentBlock, fontSize: 12),
              ),
            ),
          ],
          if (receipt.permanentlyBlockedChunkIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '永久阻断分片：${receipt.permanentlyBlockedChunkIds.join(', ')}',
              style: const TextStyle(color: _accentBlock, fontSize: 11),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterButton(
                key: const Key('xd10_finalizer_filter_all'),
                label: '全部分片 (${receipt.orderedEntries.length})',
                target: _FinalizerEntryFilter.all,
              ),
              _filterButton(
                key: const Key('xd10_finalizer_filter_remote'),
                label: '远端节点 (${receipt.remoteCompletedChunkCount})',
                target: _FinalizerEntryFilter.remoteOnly,
              ),
              _filterButton(
                key: const Key('xd10_finalizer_filter_local'),
                label: '本地回退 (${receipt.localFallbackCompletedChunkCount})',
                target: _FinalizerEntryFilter.localFallbackOnly,
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final entry in filteredEntries)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                '#${entry.chunkIndex} · ${entry.jobId} · '
                '${entry.executedViaLocalFallback ? "localFallback" : (entry.producedByPeerId ?? "remote")} · '
                '${entry.artifactDigest} · attempts=${entry.attemptCount}',
                style: const TextStyle(color: _textPrimary, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filterButton({
    required Key key,
    required String label,
    required _FinalizerEntryFilter target,
  }) {
    final active = _filter == target;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: InkWell(
        key: key,
        onTap: () => setState(() => _filter = target),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: active ? _accentReady.withValues(alpha: 0.16) : _cardColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: active ? _accentReady : _borderColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? _accentReady : _textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _metricPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _honestyChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        label,
        style: const TextStyle(color: _textSecondary, fontSize: 10),
      ),
    );
  }
}
