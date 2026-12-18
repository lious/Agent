import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';

/// Filter mode for inline chunk inspection in [CrossDeviceChunkAssemblyStrip].
enum ChunkAssemblyFilter { all, completed, failed, pending }

/// Pure Flutter/Dart inline strip for XD10 same-session cross-device chunk
/// artifact assembly and retry requirement collection.
///
/// - Permanently displays `directRtcAvailable=false` and
///   `verifiedOnLinuxOnly=true` with zero direct-RTC toggle or bypass.
/// - Zero modal overlays; all filter chips and action buttons are `>= 48x48dp`.
class CrossDeviceChunkAssemblyStrip extends StatefulWidget {
  const CrossDeviceChunkAssemblyStrip({
    super.key,
    required this.assembler,
    this.onCollectRetryRequirements,
  }) : assemblerBuilder = null;

  const CrossDeviceChunkAssemblyStrip.fromBuilder({
    super.key,
    required this.assemblerBuilder,
    this.onCollectRetryRequirements,
  }) : assembler = null;

  static const Key honestyBannerKey = Key('xd10_chunk_assembly_honesty_banner');
  static const Key failClosedBlockKey = Key('xd10_chunk_assembly_fail_closed');
  static const Key filterAllKey = Key('xd10_chunk_assembly_filter_all');
  static const Key filterCompletedKey = Key('xd10_chunk_assembly_filter_completed');
  static const Key filterFailedKey = Key('xd10_chunk_assembly_filter_failed');
  static const Key filterPendingKey = Key('xd10_chunk_assembly_filter_pending');
  static const Key collectRetryButtonKey = Key('xd10_chunk_assembly_collect_retry');

  final ComputeWorkloadChunkAssembler? assembler;
  final ComputeWorkloadChunkAssembler Function()? assemblerBuilder;
  final ValueChanged<List<ComputeJobRequirement>>? onCollectRetryRequirements;

  @override
  State<CrossDeviceChunkAssemblyStrip> createState() =>
      _CrossDeviceChunkAssemblyStripState();
}

class _CrossDeviceChunkAssemblyStripState
    extends State<CrossDeviceChunkAssemblyStrip> {
  static const Color _surfaceBg = Color(EditingBayTokens.canvas);
  static const Color _cardBg = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentAmber = Color(EditingBayTokens.statusWarn);
  static const Color _accentGreen = Color(EditingBayTokens.statusOk);
  static const Color _accentRed = Color(EditingBayTokens.statusError);
  static const Color _accentBlue = Color(EditingBayTokens.statusInfo);

  ChunkAssemblyFilter _filter = ChunkAssemblyFilter.all;

  @override
  Widget build(BuildContext context) {
    ComputeWorkloadChunkAssembler? assembler;
    ComputeWorkloadAssemblyReport? report;
    String? failClosedError;

    try {
      assembler = widget.assembler ?? widget.assemblerBuilder?.call();
      if (assembler == null) {
        throw StateError('assembler instance is required');
      }
      report = assembler.buildReport();
      if (report.totalChunkCount != report.chunks.length) {
        throw StateError(
          'chunk count mismatch: totalChunkCount=${report.totalChunkCount} '
          'vs chunks.length=${report.chunks.length}',
        );
      }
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildHonestyBanner(report),
          const SizedBox(height: 12),
          const Text(
            'XD10 跨设备分片产物汇合与待重试收集条',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          if (failClosedError != null)
            _buildFailClosedCard(failClosedError)
          else if (assembler != null && report != null)
            _buildReportBody(assembler, report),
        ],
      ),
    );
  }

  Widget _buildHonestyBanner(ComputeWorkloadAssemblyReport? report) {
    final directRtc = report?.directRtcAvailable ?? false;
    final linuxOnly = report?.verifiedOnLinuxOnly ?? true;
    return Container(
      key: CrossDeviceChunkAssemblyStrip.honestyBannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusWarn).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.55)),
      ),
      child: Text(
        '不可关闭诚实口径（禁止重试或绕过直接 RTC；仅云端 Linux 验证）：'
        'directRtcAvailable=$directRtc · '
        'verifiedOnLinuxOnly=$linuxOnly · '
        'schema=${ComputeWorkloadAssemblyReport.schemaId}',
        style: const TextStyle(
          color: _accentAmber,
          fontSize: 12,
          height: 1.4,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildFailClosedCard(String errorText) {
    return Container(
      key: CrossDeviceChunkAssemblyStrip.failClosedBlockKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusError).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentRed.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Fail-Closed 拦截：分片汇合状态不一致或存在冲突回放',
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

  Widget _buildReportBody(
    ComputeWorkloadChunkAssembler assembler,
    ComputeWorkloadAssemblyReport report,
  ) {
    final visibleChunks = report.chunks.where((chunk) {
      return switch (_filter) {
        ChunkAssemblyFilter.all => true,
        ChunkAssemblyFilter.completed =>
          chunk.state == ComputeChunkAssemblyState.completed,
        ChunkAssemblyFilter.failed =>
          chunk.state == ComputeChunkAssemblyState.failed,
        ChunkAssemblyFilter.pending =>
          chunk.state == ComputeChunkAssemblyState.pending,
      };
    }).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '会话 ${report.sessionId} · 作业 ${report.workloadId} (${report.kind.name}) · '
                'assemblyReady=${report.assemblyReady}',
                style: TextStyle(
                  color: report.assemblyReady ? _accentGreen : _accentAmber,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '进度：${report.completedDurationUs} / ${report.totalDurationUs} us · '
                '完成 ${report.completedChunkCount} / 失败 ${report.failedChunkCount} / '
                '待执行 ${report.pendingChunkCount}（共 ${report.totalChunkCount} 片）',
                style: const TextStyle(color: _textPrimary, fontSize: 12),
              ),
              if (report.blockingReasons.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '阻断原因：${report.blockingReasons.join(' | ')}',
                  style: const TextStyle(color: _accentRed, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterAllKey,
              label: '全部 (${report.totalChunkCount})',
              mode: ChunkAssemblyFilter.all,
            ),
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterCompletedKey,
              label: '已完成 (${report.completedChunkCount})',
              mode: ChunkAssemblyFilter.completed,
            ),
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterFailedKey,
              label: '失败 (${report.failedChunkCount})',
              mode: ChunkAssemblyFilter.failed,
            ),
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterPendingKey,
              label: '待执行 (${report.pendingChunkCount})',
              mode: ChunkAssemblyFilter.pending,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: ElevatedButton.icon(
                key: CrossDeviceChunkAssemblyStrip.collectRetryButtonKey,
                onPressed: widget.onCollectRetryRequirements == null
                    ? null
                    : () => widget.onCollectRetryRequirements!(
                          assembler.collectRetryRequirements(),
                        ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accentBlue,
                  foregroundColor: const Color(EditingBayTokens.onAccent),
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                icon: const Icon(Icons.playlist_add_check, size: 18),
                label: const Text('收集待重试分片'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: visibleChunks.isEmpty
              ? const Text(
                  '当前筛选条件下无分片记录。',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final chunk in visibleChunks) _buildChunkRow(chunk),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildFilterButton({
    required Key key,
    required String label,
    required ChunkAssemblyFilter mode,
  }) {
    final selected = _filter == mode;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: OutlinedButton(
        key: key,
        onPressed: () => setState(() => _filter = mode),
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? _accentBlue.withValues(alpha: 0.22) : _cardBg,
          foregroundColor: selected ? _accentBlue : _textPrimary,
          side: BorderSide(color: selected ? _accentBlue : _borderColor),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _buildChunkRow(ComputeChunkArtifactRecord chunk) {
    final stateColor = switch (chunk.state) {
      ComputeChunkAssemblyState.completed => _accentGreen,
      ComputeChunkAssemblyState.failed => _accentRed,
      ComputeChunkAssemblyState.pending => _accentAmber,
    };
    final source = chunk.executedViaLocalFallback
        ? 'localFallback'
        : (chunk.producedByPeerId ?? 'unassigned');
    final detail = switch (chunk.state) {
      ComputeChunkAssemblyState.completed => 'digest=${chunk.artifactDigest ?? '-'}',
      ComputeChunkAssemblyState.failed => 'error=${chunk.failureReason ?? '-'}',
      ComputeChunkAssemblyState.pending => 'waiting',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(
              '#${chunk.chunkIndex} ${chunk.state.name}',
              style: TextStyle(
                color: stateColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${chunk.jobId} [${chunk.startUs}, ${chunk.endUs}) us · '
              'src=$source · attempts=${chunk.attemptCount} · $detail',
              style: const TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
