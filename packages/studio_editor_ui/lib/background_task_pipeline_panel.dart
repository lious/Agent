/// CapCut-style inline Background Task Pipeline & Queue Center panel (Slice M3).
/// Surfaces DAG dependencies (`dependsOn`), mutex/resource wait hints
/// (`writeLocks`, `requiredResources`, `waitReason`), upstream-change
/// invalidation (`stale`, `staleReason`) with one-click recompute, and
/// unified progress/cancel/retry/pause controls without blocking modals.
///
/// Web-safe: `material_ui` + `EditingBayTokens` only; zero `dart:io`, zero
/// `flutter/material.dart`, zero dialogs, zero hardcoded colors, zero wall clock.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'background_task_center_panel.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const double _kTouch = EditingBayTokens.minTouch;

/// Inline CapCut-style Background Task Pipeline & Queue status panel.
class BackgroundTaskPipelinePanel extends StatefulWidget {
  const BackgroundTaskPipelinePanel({
    super.key,
    required this.controller,
    this.onClose,
  });

  static const Key statusBadgeKey = Key('task-pipeline-b5-status-badge');

  static const List<String> permanentHonestyLocks = <String>[
    'nonBlockingBackgroundQueue=true',
    'playbackPriorityPausesBackground=true',
    'staleExportExplicitNotice=true',
    'previewExportConsistent=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  /// Pure static, zero-clock deterministic summary of the pipeline queue.
  static String buildDeterministicSummaryText(TaskCenterSummary summary) {
    final lines = <String>[
      'studio.background_task_pipeline.summary.v1',
      'totalCount=${summary.totalCount}',
      'runningCount=${summary.runningCount}',
      'queuedCount=${summary.queuedCount}',
      'failedCount=${summary.failedCount}',
      'staleCount=${summary.staleCount}',
      'staleExportCount=${summary.staleExportCount}',
      'isPlaybackPaused=${summary.isPlaybackPaused}',
      'isManuallyPaused=${summary.isManuallyPaused}',
      'overallProgressPercent=${summary.overallProgressPercent}',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  final ProfessionalWorkbenchController controller;
  final VoidCallback? onClose;

  @override
  State<BackgroundTaskPipelinePanel> createState() =>
      _BackgroundTaskPipelinePanelState();
}

class _BackgroundTaskPipelinePanelState
    extends State<BackgroundTaskPipelinePanel> {
  TaskCenterFilter _filter = TaskCenterFilter.all;

  Color _stateColor(TaskCenterRowState state, EditingBayPalette palette) {
    return switch (state) {
      TaskCenterRowState.running => Color(palette.statusInfo),
      TaskCenterRowState.queued => Color(palette.textSecondary),
      TaskCenterRowState.playbackPaused ||
      TaskCenterRowState.manuallyPaused ||
      TaskCenterRowState.throttledPaused ||
      TaskCenterRowState.stale => Color(palette.statusWarn),
      TaskCenterRowState.failed || TaskCenterRowState.blockedByDependency =>
        Color(palette.statusError),
      TaskCenterRowState.completed => Color(palette.statusOk),
      TaskCenterRowState.canceled => Color(palette.disabled),
    };
  }

  String _resourceLabel(TaskResourceSlot slot) {
    return switch (slot) {
      TaskResourceSlot.playbackExclusive => '播放独占',
      TaskResourceSlot.cpuDecodeEncode => 'CPU编解码',
      TaskResourceSlot.gpuOrNeural => 'GPU/推理',
      TaskResourceSlot.diskIo => '磁盘IO',
      TaskResourceSlot.exportExclusive => '导出独占',
    };
  }

  Widget _badge({required EditingBayPalette palette, Key? key, required String text, required int colorHex}) {
    final c = Color(colorHex);
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: c),
      ),
      child: Text(
        text,
        style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _actionButton({
    required EditingBayPalette palette,
    required Key key,
    required String label,
    required String tooltip,
    required VoidCallback? onPressed,
    int? foregroundHex,
    bool primary = false,
  }) {
    final fg = Color(
      primary
          ? palette.onAccent
          : (foregroundHex ?? palette.textPrimary),
    );
    final bg = Color(
      primary ? palette.accent : palette.surfaceRaised,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        selected: primary,
        label: tooltip,
        child: Tooltip(
          message: tooltip,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: _kTouch,
              minHeight: _kTouch,
            ),
            child: TextButton(
              key: key,
              onPressed: onPressed,
              style: TextButton.styleFrom(
                minimumSize: const Size(_kTouch, _kTouch),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                backgroundColor: bg,
                foregroundColor: fg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                  side: BorderSide(
                    color: Color(
                      primary
                          ? palette.accent
                          : palette.hairline,
                    ),
                  ),
                ),
              ),
              child: Text(label, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c.session,
      builder: (context, _) {
        final snapshot = c.session.backgroundScheduler.snapshot();
        final summary = buildTaskCenterSummary(c);
        final jobsById = <String, BackgroundMediaJob>{
          for (final j in snapshot.jobs) j.jobId: j,
        };
        final visibleItems = summary.filteredItems(_filter);

        return Material(
          key: const Key('m3-task-pipeline-panel'),
          color: Color(palette.surface),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: Color(palette.hairline)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(c, summary),
                  const SizedBox(height: 8),
                  _buildSummaryMetrics(summary),
                  const SizedBox(height: 8),
                  _buildFilterRow(summary),
                  const SizedBox(height: 10),
                  if (visibleItems.isEmpty)
                    _buildEmptyState()
                  else
                    for (final item in visibleItems) ...[
                      _buildTaskCard(c, item, jobsById[item.id], jobsById),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    ProfessionalWorkbenchController c,
    TaskCenterSummary summary,
  ) {
    final palette = EditingBayPalette.of(context);
    final isPaused = summary.isManuallyPaused;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '后台任务中心与队列管线',
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Semantics(
              key: BackgroundTaskPipelinePanel.statusBadgeKey,
              liveRegion: true,
              child: Text(
                formatTaskBarPillSummary(summary),
                key: const Key('m3-task-pipeline-pill-summary'),
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _actionButton(
                palette: palette,
              key: const Key('m3-task-pipeline-pause-toggle'),
              label: isPaused ? '恢复队列' : '暂停队列',
              tooltip: isPaused ? '恢复全部后台任务队列' : '暂停全部后台任务队列',
              primary: isPaused,
              foregroundHex: isPaused
                  ? palette.onAccent
                  : palette.statusWarn,
              onPressed: () {
                if (isPaused) {
                  c.backgroundCoordinator.resumeAll();
                } else {
                  c.backgroundCoordinator.pauseAll();
                }
                c.session.refreshUi();
              },
            ),
            _actionButton(
                palette: palette,
              key: const Key('m3-task-pipeline-clear-finished'),
              label: '清理已完成',
              tooltip: '清理已完成或已取消的任务记录',
              onPressed: (summary.completedCount + summary.canceledCount) > 0
                  ? () {
                      c.backgroundCoordinator.clearFinished();
                      c.session.refreshUi();
                    }
                  : null,
            ),
            if (widget.onClose != null)
              _actionButton(
                palette: palette,
                key: const Key('m3-task-pipeline-close'),
                label: '收起',
                tooltip: '收起后台任务中心',
                onPressed: widget.onClose,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryMetrics(TaskCenterSummary summary) {
    final palette = EditingBayPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge(
                palette: palette,
                text: '进行中 ${summary.runningCount}',
                colorHex: palette.statusInfo,
              ),
              _badge(
                palette: palette,
                text: '排队 ${summary.queuedCount}',
                colorHex: palette.textSecondary,
              ),
              if (summary.isPlaybackPaused)
                _badge(
                palette: palette,
                  key: const Key('m3-task-pipeline-playback-paused-badge'),
                  text: '播放中已自动让路暂停',
                  colorHex: palette.statusWarn,
                ),
              if (summary.isManuallyPaused)
                _badge(
                palette: palette,
                  key: const Key('m3-task-pipeline-manual-paused-badge'),
                  text: '已手动暂停',
                  colorHex: palette.statusWarn,
                ),
              if (summary.staleCount > 0 || summary.staleExportCount > 0)
                _badge(
                palette: palette,
                  text: '待重算 ${summary.staleCount + summary.staleExportCount}',
                  colorHex: palette.statusWarn,
                ),
              if (summary.failedCount > 0)
                _badge(
                palette: palette,
                  text: '失败 ${summary.failedCount}',
                  colorHex: palette.statusError,
                ),
              _badge(
                palette: palette,
                key: const Key('m3-task-pipeline-zero-burnin-badge'),
                text: '零烧录守卫：字幕改动不失效视频缓存',
                colorHex: palette.statusOk,
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: summary.overallProgress.clamp(0.0, 1.0),
            backgroundColor: Color(palette.surface),
            color: Color(palette.accent),
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(TaskCenterSummary summary) {
    final palette = EditingBayPalette.of(context);
    return Wrap(
      key: const Key('m3-task-pipeline-filters'),
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final filter in TaskCenterFilter.values)
          _actionButton(
                palette: palette,
            key: Key('m3-task-filter-${filter.name}'),
            label: '${filter.labelZh}(${summary.filteredItems(filter).length})',
            tooltip: '筛选：${filter.labelZh}',
            primary: _filter == filter,
            onPressed: () => setState(() => _filter = filter),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final palette = EditingBayPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('m3-task-pipeline-empty'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Color(palette.surfaceRaised),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Color(palette.hairline)),
        ),
        child: Text(
          '当前筛选下暂无后台任务。所有重任务均在后台排队执行，不阻塞当前剪辑。',
          style: TextStyle(
            color: Color(palette.textSecondary),
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildTaskCard(
    ProfessionalWorkbenchController c,
    TaskCenterItem item,
    BackgroundMediaJob? job,
    Map<String, BackgroundMediaJob> jobsById,
  ) {
    final palette = EditingBayPalette.of(context);
    final stateColor = _stateColor(item.state, palette);
    final dependsOn = job?.dependsOn ?? const <String>[];
    final writeLocks = job?.writeLocks ?? const <String>{};
    final resources = job?.requiredResources ?? const <TaskResourceSlot>{};
    final waitReason = job?.waitReason;
    final staleReason = job?.staleReason;
    final isStale =
        item.state == TaskCenterRowState.stale || (job?.stale ?? false);

    return Container(
      key: Key('m3-task-card-${item.id}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '${item.titleZh} · ${item.id}',
                      style: TextStyle(
                        color: Color(palette.textPrimary),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _badge(
                palette: palette,
                    key: Key('m3-task-state-${item.id}'),
                    text: item.state.labelZh,
                    colorHex: stateColor.toARGB32(),
                  ),
                  if (job != null && job.attempt > 1)
                    _badge(
                palette: palette,
                      text: '第 ${job.attempt} 次尝试',
                      colorHex: palette.textSecondary,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          // DAG dependencies + cascade upstream/topo + mutex writeLocks + resource slots
          if (dependsOn.isNotEmpty ||
              writeLocks.isNotEmpty ||
              resources.isNotEmpty ||
              (job?.metadata['cascadeUpstreamLabel']?.isNotEmpty ?? false)) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (job?.metadata['cascadeUpstreamLabel'] != null &&
                    job!.metadata['cascadeUpstreamLabel']!.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-cascade-topo-${item.id}'),
                    text:
                        '拓扑序 #${(int.tryParse(job.metadata['cascadeTopoIndex'] ?? '') ?? 0) + 1} · 上游：${job.metadata['cascadeUpstreamLabel']}',
                    colorHex: palette.statusInfo,
                  ),
                if (dependsOn.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-deps-${item.id}'),
                    text:
                        '依赖顺序：${dependsOn.map((d) => jobsById[d] != null ? '$d(${jobsById[d]!.status.name})' : d).join(' → ')}',
                    colorHex:
                        item.state == TaskCenterRowState.blockedByDependency
                        ? palette.statusError
                        : palette.statusInfo,
                  ),
                if (writeLocks.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-mutex-${item.id}'),
                    text: '互斥写锁：${writeLocks.join(', ')}',
                    colorHex: palette.statusWarn,
                  ),
                if (resources.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-resources-${item.id}'),
                    text: '资源槽：${resources.map(_resourceLabel).join(' / ')}',
                    colorHex: palette.textSecondary,
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          if (waitReason != null && waitReason.isNotEmpty) ...[
            Text(
              '排队原因：$waitReason',
              key: Key('m3-task-wait-${item.id}'),
              style: TextStyle(
                color: Color(palette.statusWarn),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (isStale) ...[
            Semantics(
              liveRegion: true,
              child: Container(
                key: Key('m3-task-stale-banner-${item.id}'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(palette.surface),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: Color(palette.statusWarn),
                  ),
                ),
                child: Text(
                  '前序参数已变动，结果已失效：${staleReason ?? item.reasonZh ?? '需重新计算以保持一致'}',
                  style: TextStyle(
                    color: Color(palette.statusWarn),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ] else if (item.reasonZh != null && item.reasonZh!.isNotEmpty) ...[
            Text(
              item.reasonZh!,
              style: TextStyle(
                color:
                    item.state == TaskCenterRowState.failed ||
                        item.state == TaskCenterRowState.blockedByDependency
                    ? Color(palette.statusError)
                    : Color(palette.textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: item.progress.clamp(0.0, 1.0),
                  backgroundColor: Color(palette.surface),
                  color: stateColor,
                  minHeight: 4,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${item.progressPercent}%',
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (item.canRerunStaleBackground)
                _actionButton(
                palette: palette,
                  key: Key('m3-task-rerun-${item.id}'),
                  label: '一键重算',
                  tooltip: '重新计算已失效任务 ${item.titleZh}',
                  primary: true,
                  onPressed: () {
                    c.backgroundCoordinator.rerunStaleJob(item.id);
                    c.session.refreshUi();
                  },
                ),
              if (item.canReenqueueStale)
                _actionButton(
                palette: palette,
                  key: Key('m3-task-reenqueue-${item.id}'),
                  label: '重排导出',
                  tooltip: '重新入队过期导出任务 ${item.targetLabel}',
                  primary: true,
                  onPressed: () {
                    c.reEnqueueStaleExport(item.id);
                  },
                ),
              if (item.canRetry)
                _actionButton(
                palette: palette,
                  key: Key('m3-task-retry-${item.id}'),
                  label: '重试',
                  tooltip: '重试失败任务 ${item.titleZh}',
                  foregroundHex: palette.accent,
                  onPressed: () {
                    if (item.isExportJob) {
                      c.queue.retry(item.id);
                    } else {
                      c.backgroundCoordinator.retryFailed(item.id);
                    }
                    c.session.refreshUi();
                  },
                ),
              if (item.canCancel)
                _actionButton(
                palette: palette,
                  key: Key('m3-task-cancel-${item.id}'),
                  label: '取消',
                  tooltip: '取消任务 ${item.titleZh}',
                  foregroundHex: palette.statusError,
                  onPressed: () async {
                    if (item.isExportJob) {
                      await c.cancelRender(item.id);
                    } else {
                      c.backgroundCoordinator.cancel(item.id);
                    }
                    c.session.refreshUi();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
