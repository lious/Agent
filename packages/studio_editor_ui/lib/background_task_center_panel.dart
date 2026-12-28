/// Unified in-page Background Task Center panel (Slice B3 + Slice M37 CapCut dark polish).
/// Web-safe: EditingBayTokens + material_ui + services only, zero modal dialogs, all touch targets >= 48x48dp.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

/// Builds a pure-Dart [TaskCenterSummary] from the live workbench controller.
TaskCenterSummary buildTaskCenterSummary(
  ProfessionalWorkbenchController controller, {
  bool showDemoJobs = false,
}) {
  final schedulerSnapshot = controller.session.backgroundScheduler.snapshot();
  final exportEntries = <TaskCenterExportEntry>[
    for (final job in controller.queue.jobs)
      TaskCenterExportEntry(
        id: job.id,
        outputName: job.outputName,
        statusWire: job.status.name,
        progress: job.progress,
        isStale: controller.session.staleExportJobIds.contains(job.id),
        errorMessage: job.errorMessage,
        cacheHit: controller.jobResults[job.id]?.cacheHit == true ||
            controller.jobCache[job.id]?.isFullHit == true,
      ),
  ];
  return TaskCenterSummary.build(
    schedulerSnapshot: schedulerSnapshot,
    isManuallyPaused: controller.backgroundCoordinator.isManuallyPaused,
    exportJobs: exportEntries,
    showDemoJobs: showDemoJobs,
  );
}

/// Compact one-line summary string for the [ProfessionalTaskBar] status pill.
String formatTaskBarPillSummary(TaskCenterSummary summary) {
  final parts = <String>['任务中心'];
  if (summary.runningCount > 0) {
    parts.add('运行${summary.runningCount}');
  }
  if (summary.queuedCount > 0) {
    parts.add('待${summary.queuedCount}');
  }
  if (summary.isPlaybackPaused) {
    parts.add('播放暂停');
  } else if (summary.isManuallyPaused) {
    parts.add('已暂停');
  }
  if (summary.staleExportCount > 0) {
    parts.add('需重排${summary.staleExportCount}');
  }
  if (summary.failedCount > 0) {
    parts.add('失败${summary.failedCount}');
  }
  if (summary.runningCount > 0 || summary.queuedCount > 0) {
    parts.add('${summary.overallProgressPercent}%');
  } else if (summary.totalCount > 0) {
    parts.add('${summary.totalCount}项');
  }
  return parts.join('·');
}

/// Expandable in-page Background Task Center drawer/panel.
/// Desktop (>=600dp): inline bottom/side sheet.
/// Mobile (<600dp): compact in-page bottom panel with zero overflow.
class BackgroundTaskCenterPanel extends StatefulWidget {
  const BackgroundTaskCenterPanel({
    super.key,
    required this.controller,
    required this.onClose,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('task-center-status-badge');
  static const Key copySummaryKey = Key('task-center-copy-summary');
  static const Key copiedNoticeKey = Key('task-center-copied-notice');
  static const Key demoModeToggleKey = Key('task-center-demo-mode-toggle');

  static const List<String> permanentHonestyLocks = <String>[
    'nonBlockingBackgroundQueue=true',
    'playbackPriorityPausesBackground=true',
    'staleExportExplicitNotice=true',
    'previewExportConsistent=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  /// Pure static, zero-clock deterministic summary of the task center queue.
  static String buildDeterministicTaskCenterSummary(TaskCenterSummary summary) {
    final lines = <String>[
      'studio.background_task_center.summary.v1',
      'totalCount=${summary.totalCount}',
      'runningCount=${summary.runningCount}',
      'queuedCount=${summary.queuedCount}',
      'staleExportCount=${summary.staleExportCount}',
      'failedCount=${summary.failedCount}',
      'isPlaybackPaused=${summary.isPlaybackPaused}',
      'isManuallyPaused=${summary.isManuallyPaused}',
      'overallProgressPercent=${summary.overallProgressPercent}',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  final ProfessionalWorkbenchController controller;
  final VoidCallback onClose;
  final ValueChanged<String>? onSummaryCopied;

  @override
  State<BackgroundTaskCenterPanel> createState() =>
      _BackgroundTaskCenterPanelState();
}

class _BackgroundTaskCenterPanelState extends State<BackgroundTaskCenterPanel> {
  TaskCenterFilter _filter = TaskCenterFilter.all;
  bool _copiedNoticeVisible = false;
  bool _showDemoJobs = false;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(covariant BackgroundTaskCenterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      if (_copiedNoticeVisible) {
        _copiedNoticeVisible = false;
      }
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (_copiedNoticeVisible && mounted) {
      setState(() => _copiedNoticeVisible = false);
    }
  }

  ({String label, Color color}) _overviewStatus(TaskCenterSummary summary) {
    if (summary.failedCount > 0) {
      return (
        label: '异常 · 失败 ${summary.failedCount}',
        color: const Color(EditingBayTokens.statusError),
      );
    }
    if (summary.staleExportCount > 0 ||
        summary.isPlaybackPaused ||
        summary.isManuallyPaused) {
      final detail = summary.staleExportCount > 0
          ? '需重排 ${summary.staleExportCount}'
          : (summary.isPlaybackPaused ? '播放暂停' : '已暂停');
      return (
        label: '告警 · $detail',
        color: const Color(EditingBayTokens.statusWarn),
      );
    }
    if (summary.runningCount > 0 || summary.queuedCount > 0) {
      return (
        label: '运行中 · ${summary.overallProgressPercent}%',
        color: const Color(EditingBayTokens.statusInfo),
      );
    }
    if (summary.totalCount > 0) {
      return (
        label: '已就绪 · ${summary.totalCount}项',
        color: const Color(EditingBayTokens.statusOk),
      );
    }
    return (
      label: '空闲 · 暂无后台任务',
      color: const Color(EditingBayTokens.textSecondary),
    );
  }

  Color _colorForState(TaskCenterRowState state) {
    return switch (state) {
      TaskCenterRowState.running => const Color(EditingBayTokens.statusInfo),
      TaskCenterRowState.queued => const Color(EditingBayTokens.textSecondary),
      TaskCenterRowState.playbackPaused ||
      TaskCenterRowState.manuallyPaused ||
      TaskCenterRowState.throttledPaused ||
      TaskCenterRowState.stale => const Color(EditingBayTokens.statusWarn),
      TaskCenterRowState.failed ||
      TaskCenterRowState.blockedByDependency =>
        const Color(EditingBayTokens.statusError),
      TaskCenterRowState.completed => const Color(EditingBayTokens.statusOk),
      TaskCenterRowState.canceled => const Color(EditingBayTokens.disabled),
    };
  }

  Widget _touchButton({
    required Key key,
    required String label,
    required String tooltip,
    required VoidCallback? onPressed,
    Color? foregroundColor,
    IconData? icon,
    bool? selected,
  }) {
    return MergeSemantics(
      key: key,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        label: tooltip,
        child: Tooltip(
          message: tooltip,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(
                foregroundColor:
                    foregroundColor ?? const Color(EditingBayTokens.textPrimary),
                minimumSize: const Size(
                  EditingBayTokens.minTouch,
                  EditingBayTokens.minTouch,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: EditingBayTokens.iconSize),
                    const SizedBox(width: 4),
                  ],
                  Text(label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _copySummary(TaskCenterSummary summary) async {
    final text = BackgroundTaskCenterPanel.buildDeterministicTaskCenterSummary(
      summary,
    );
    await Clipboard.setData(ClipboardData(text: text));
    widget.onSummaryCopied?.call(text);
    if (mounted) {
      setState(() => _copiedNoticeVisible = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c.session,
      builder: (context, _) {
        final summary = buildTaskCenterSummary(c, showDemoJobs: _showDemoJobs);
        final visibleItems = summary.filteredItems(_filter);

        return LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 600;
            final maxPanelHeight = isNarrow ? 260.0 : 320.0;

            return Container(
              key: const Key('background-task-center-panel'),
              constraints: BoxConstraints(maxHeight: maxPanelHeight),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surface),
                border: const Border(
                  top: BorderSide(color: Color(EditingBayTokens.hairline)),
                ),
                borderRadius: isNarrow
                    ? const BorderRadius.vertical(
                        top: Radius.circular(EditingBayTokens.cardRadius),
                      )
                    : BorderRadius.zero,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(c, summary, isNarrow),
                  LinearProgressIndicator(
                    key: const Key('task-center-overall-progress'),
                    value: summary.overallProgress,
                    minHeight: 3,
                    backgroundColor: const Color(EditingBayTokens.surfaceRaised),
                    color: summary.failedCount > 0
                        ? const Color(EditingBayTokens.statusError)
                        : (summary.isPlaybackPaused || summary.staleCount > 0
                            ? const Color(EditingBayTokens.statusWarn)
                            : const Color(EditingBayTokens.statusInfo)),
                  ),
                  _buildFilterBar(summary),
                  Flexible(
                    child: visibleItems.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: Semantics(
                              liveRegion: true,
                              child: const Text(
                                '当前筛选下暂无后台任务',
                                key: Key('task-center-empty-filter'),
                                style: TextStyle(
                                  color: Color(EditingBayTokens.textSecondary),
                                ),
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < visibleItems.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 6),
                                  _buildTaskRow(c, visibleItems[i], isNarrow),
                                ],
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHeader(
    ProfessionalWorkbenchController c,
    TaskCenterSummary summary,
    bool isNarrow,
  ) {
    final status = _overviewStatus(summary);
    return Container(
      color: const Color(EditingBayTokens.surfaceRaised),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                '任务中心',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: BackgroundTaskCenterPanel.statusBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    border: Border.all(color: status.color),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                  ),
                  child: Text(
                    status.label,
                    style: TextStyle(
                      color: status.color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Text(
                '进行中 ${summary.runningCount} · 排队 ${summary.queuedCount}'
                '${summary.staleExportCount > 0 ? " · 导出需重排 ${summary.staleExportCount}" : ""}'
                '${summary.failedCount > 0 ? " · 失败 ${summary.failedCount}" : ""}',
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          if (summary.isPlaybackPaused)
            Semantics(
              liveRegion: true,
              child: Container(
                key: const Key('task-center-playback-pause-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surface),
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusWarn),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  isNarrow ? '播放暂停' : '播放暂停 · 播放中已暂停后台任务',
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusWarn),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          if (_copiedNoticeVisible)
            Semantics(
              liveRegion: true,
              child: Container(
                key: BackgroundTaskCenterPanel.copiedNoticeKey,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surface),
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusOk),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: const Text(
                  '已复制任务摘要',
                  style: TextStyle(
                    color: Color(EditingBayTokens.statusOk),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              _touchButton(
                key: BackgroundTaskCenterPanel.demoModeToggleKey,
                label: _showDemoJobs ? '隐藏示例' : '演示模式',
                tooltip: _showDemoJobs ? '仅显示真实后台任务' : '显示演示模式示例作业',
                icon: Icons.science_outlined,
                selected: _showDemoJobs,
                foregroundColor: _showDemoJobs
                    ? const Color(EditingBayTokens.statusWarn)
                    : const Color(EditingBayTokens.textSecondary),
                onPressed: () {
                  setState(() => _showDemoJobs = !_showDemoJobs);
                },
              ),
              if (summary.totalCount > 0)
                _touchButton(
                  key: BackgroundTaskCenterPanel.copySummaryKey,
                  label: '复制摘要',
                  tooltip: '复制确定性任务队列摘要',
                  icon: Icons.copy_outlined,
                  foregroundColor: const Color(EditingBayTokens.accent),
                  selected: _copiedNoticeVisible,
                  onPressed: () {
                    _copySummary(summary);
                  },
                ),
              _touchButton(
                key: const Key('task-center-toggle-pause'),
                label: summary.isManuallyPaused ? '恢复全部' : '暂停全部',
                tooltip: summary.isManuallyPaused ? '恢复全部后台任务' : '暂停全部后台任务',
                icon: summary.isManuallyPaused ? Icons.play_arrow : Icons.pause,
                foregroundColor: summary.isManuallyPaused
                    ? const Color(EditingBayTokens.statusOk)
                    : const Color(EditingBayTokens.statusWarn),
                onPressed: () {
                  if (summary.isManuallyPaused) {
                    c.backgroundCoordinator.resumeAll();
                  } else {
                    c.backgroundCoordinator.pauseAll();
                  }
                  c.session.refreshUi();
                },
              ),
              _touchButton(
                key: const Key('task-center-clear-finished'),
                label: '清理已完成',
                tooltip: '清理已完成与已取消任务记录',
                icon: Icons.cleaning_services_outlined,
                onPressed: summary.hasFinishedItems
                    ? () {
                        c.backgroundCoordinator.clearFinished();
                        c.session.refreshUi();
                      }
                    : null,
              ),
              _touchButton(
                key: const Key('task-center-close'),
                label: '收起',
                tooltip: '收起任务中心',
                icon: Icons.expand_more,
                onPressed: widget.onClose,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(TaskCenterSummary summary) {
    return SizedBox(
      height: EditingBayTokens.minTouch,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            for (final filter in TaskCenterFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _touchButton(
                  key: Key('task-center-filter-${filter.name}'),
                  label:
                      '${filter.labelZh} (${summary.filteredItems(filter).length})',
                  tooltip: '筛选${filter.labelZh}任务',
                  selected: _filter == filter,
                  foregroundColor: _filter == filter
                      ? const Color(EditingBayTokens.accent)
                      : const Color(EditingBayTokens.textSecondary),
                  onPressed: () => setState(() {
                    _filter = filter;
                    _copiedNoticeVisible = false;
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskRow(
    ProfessionalWorkbenchController c,
    TaskCenterItem item,
    bool isNarrow,
  ) {
    final badgeColor = _colorForState(item.state);
    return Container(
      key: Key('task-center-row-${item.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(EditingBayTokens.surface),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      item.kindLabelZh,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.accent),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  if (item.isDemo) ...[
                    const SizedBox(width: 6),
                    Container(
                      key: Key('task-center-demo-badge-${item.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.statusWarn)
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: const Color(EditingBayTokens.statusWarn),
                        ),
                      ),
                      child: const Text(
                        '示例',
                        style: TextStyle(
                          color: Color(EditingBayTokens.statusWarn),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isNarrow ? 180 : 380,
                    ),
                    child: Text(
                      item.titleZh,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.state.labelZh,
                    key: Key('task-center-state-${item.id}'),
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.isProgressIndeterminate
                        ? '处理中'
                        : '${item.progressPercent}%',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: item.isProgressIndeterminate ? null : item.progress,
            minHeight: 4,
            backgroundColor: const Color(EditingBayTokens.surface),
            color: badgeColor,
          ),
          if (item.reasonZh != null && item.reasonZh!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.reasonZh!,
              key: Key('task-center-reason-${item.id}'),
              style: TextStyle(
                color: item.state == TaskCenterRowState.failed ||
                        item.state == TaskCenterRowState.blockedByDependency
                    ? const Color(EditingBayTokens.statusError)
                    : const Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              if (item.canPauseExport)
                _touchButton(
                  key: Key('task-center-pause-export-${item.id}'),
                  label: '暂停导出',
                  tooltip: '暂停导出任务 ${item.targetLabel}',
                  icon: Icons.pause,
                  foregroundColor: const Color(EditingBayTokens.statusWarn),
                  onPressed: () {
                    c.pauseRenderJob(item.id);
                  },
                ),
              if (item.canResumeExport)
                _touchButton(
                  key: Key('task-center-resume-export-${item.id}'),
                  label: '恢复导出',
                  tooltip: '恢复导出任务 ${item.targetLabel}',
                  icon: Icons.play_arrow,
                  foregroundColor: const Color(EditingBayTokens.statusOk),
                  onPressed: () {
                    c.resumeRenderJob(item.id);
                  },
                ),
              if (item.canReenqueueStale)
                _touchButton(
                  key: Key('task-center-reenqueue-${item.id}'),
                  label: '重新入队',
                  tooltip: '重新入队过期导出任务 ${item.targetLabel}',
                  icon: Icons.refresh,
                  foregroundColor: const Color(EditingBayTokens.statusWarn),
                  onPressed: () {
                    c.reEnqueueStaleExport(item.id);
                  },
                ),
              if (item.canRerunStaleBackground)
                _touchButton(
                  key: Key('task-center-rerun-${item.id}'),
                  label: '重跑',
                  tooltip: '重跑过期任务 ${item.titleZh}',
                  icon: Icons.replay,
                  foregroundColor: const Color(EditingBayTokens.statusWarn),
                  onPressed: () {
                    c.backgroundCoordinator.rerunStaleJob(item.id);
                    c.session.refreshUi();
                  },
                ),
              if (item.canRetry)
                _touchButton(
                  key: Key('task-center-retry-${item.id}'),
                  label: '重试',
                  tooltip: '重试失败任务 ${item.titleZh}',
                  icon: Icons.refresh,
                  foregroundColor: const Color(EditingBayTokens.accent),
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
                _touchButton(
                  key: Key('task-center-cancel-${item.id}'),
                  label: '取消',
                  tooltip: '取消任务 ${item.titleZh}',
                  icon: Icons.close,
                  foregroundColor: const Color(EditingBayTokens.statusError),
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
