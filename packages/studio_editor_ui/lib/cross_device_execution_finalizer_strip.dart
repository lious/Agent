import 'package:flutter/services.dart';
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

  /// Five non-dismissible honesty locks pinned in every deterministic summary.
  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  /// Pure deterministic zero-clock plain-text finalization summary for archival
  /// and peer review copy-out.
  static String buildDeterministicFinalizationSummary(
    ComputeWorkloadFinalizationReceipt receipt,
  ) {
    final buffer = StringBuffer()
      ..writeln('schema=${ComputeWorkloadFinalizationReceipt.schemaId}')
      ..writeln('workloadId=${receipt.workloadId}')
      ..writeln('status=${receipt.status.name}')
      ..writeln('canCommitOutput=${receipt.canCommitOutput}')
      ..writeln('manifestSha256=${receipt.manifestSha256 ?? "null"}')
      ..writeln(
        'chunks=completed:${receipt.completedChunkCount}/'
        'total:${receipt.totalChunkCount},'
        'remote:${receipt.remoteCompletedChunkCount},'
        'localFallback:${receipt.localFallbackCompletedChunkCount},'
        'scheduledRetry:${receipt.scheduledRetryChunkCount}',
      )
      ..writeln(
        'blockingReasons=${receipt.blockingReasons.isEmpty ? "none" : receipt.blockingReasons.join("; ")}',
      )
      ..writeln(
        'permanentlyBlockedChunkIds=${receipt.permanentlyBlockedChunkIds.isEmpty ? "none" : receipt.permanentlyBlockedChunkIds.join(",")}',
      );
    for (final entry in receipt.orderedEntries) {
      final executor = entry.executedViaLocalFallback
          ? 'localFallback'
          : (entry.producedByPeerId ?? 'remote');
      buffer.writeln(
        'entry[${entry.chunkIndex}]=jobId:${entry.jobId}|'
        'executor:$executor|digest:${entry.artifactDigest}|'
        'attempts:${entry.attemptCount}',
      );
    }
    for (final lock in permanentHonestyLocks) {
      buffer.writeln('lock=$lock');
    }
    return buffer.toString().trimRight();
  }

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
  static const Color _cardRaisedColor = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentColor = Color(EditingBayTokens.accent);
  static const Color _onAccentColor = Color(EditingBayTokens.onAccent);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);
  static const double _minTouch = EditingBayTokens.minTouch;
  static const double _cardRadius = EditingBayTokens.cardRadius;

  _FinalizerEntryFilter _filter = _FinalizerEntryFilter.all;
  bool _copied = false;

  @override
  void didUpdateWidget(covariant CrossDeviceExecutionFinalizerStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partitionPlan != widget.partitionPlan ||
        oldWidget.assemblyReport != widget.assemblyReport ||
        oldWidget.retryPlan != widget.retryPlan) {
      _copied = false;
    }
  }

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

  Future<void> _copySummary(ComputeWorkloadFinalizationReceipt receipt) async {
    final text =
        CrossDeviceExecutionFinalizerStrip.buildDeterministicFinalizationSummary(
          receipt,
        );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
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
          borderRadius: BorderRadius.circular(_cardRadius),
          border: Border.all(color: _accentBlock),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  '跨端交付门禁 · 输入校验失败（Fail-Closed）',
                  style: TextStyle(
                    color: _accentBlock,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                _statusBadge('校验阻断', _accentBlock),
              ],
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
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '跨端分片交付门禁（studio.computeWorkloadFinalizationReceipt.v1）',
                style: TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              _statusBadge(statusLabel, statusColor),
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
              borderRadius: BorderRadius.circular(_cardRadius),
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
            crossAxisAlignment: WrapCrossAlignment.center,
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
              _copySummaryButton(receipt),
              if (_copied)
                Container(
                  key: const Key('xd10_finalizer_copied_badge'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _accentReady.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _accentReady),
                  ),
                  child: const Text(
                    '已复制交付封印摘要',
                    style: TextStyle(
                      color: _accentReady,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
                borderRadius: BorderRadius.circular(_cardRadius),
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
          if (filteredEntries.isEmpty)
            Container(
              key: const Key('xd10_finalizer_filter_empty'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardRaisedColor,
                borderRadius: BorderRadius.circular(_cardRadius),
                border: Border.all(color: _borderColor),
              ),
              child: const Text(
                '当前筛选条件下暂无分片回执',
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
            )
          else
            for (final entry in filteredEntries)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(_cardRadius),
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

  Widget _statusBadge(String label, Color color) {
    return Container(
      key: const Key('xd10_finalizer_status_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _copySummaryButton(ComputeWorkloadFinalizationReceipt receipt) {
    return Semantics(
      button: true,
      label: '复制交付封印摘要',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: _minTouch,
          minHeight: _minTouch,
        ),
        child: Material(
          color: _cardRaisedColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_cardRadius),
            side: const BorderSide(color: _borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('xd10_finalizer_copy_summary'),
            onTap: () => _copySummary(receipt),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Text(
                '复制交付封印摘要',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterButton({
    required Key key,
    required String label,
    required _FinalizerEntryFilter target,
  }) {
    final active = _filter == target;
    return Semantics(
      button: true,
      selected: active,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: _minTouch,
          minHeight: _minTouch,
        ),
        child: Material(
          color: active ? _accentColor : _cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_cardRadius),
            side: BorderSide(color: active ? _accentColor : _borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: key,
            onTap: () => setState(() {
              _filter = target;
              _copied = false;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Text(
                label,
                style: TextStyle(
                  color: active ? _onAccentColor : _textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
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
        borderRadius: BorderRadius.circular(_cardRadius),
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
