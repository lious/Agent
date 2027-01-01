/// Unified in-page Background Task Center panel (Slice B3 + Slice M37 + i18n Slice 3).
/// Web-safe: EditingBayPalette + material_ui + services only, zero modal dialogs,
/// all touch targets >= 48x48dp, 5 locales + RTL + M47 dynamic skinning.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_relink_handoff_2panels_i18n.dart';
import 'workbench_locale.dart';
import 'workbench_task_pipeline_chrome_4panels_i18n.dart';

export 'workbench_task_pipeline_chrome_4panels_i18n.dart'
    show A51TaskPipelineStrings;

const WorkbenchOpsCatalog _opsCatalog = WorkbenchOpsCatalog();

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
/// Preserved verbatim in zh-CN for external callers and legacy tests.
String formatTaskBarPillSummary(
  TaskCenterSummary summary, {
  StudioUiLocale locale = StudioUiLocale.zhHans,
}) {
  return A51TaskCenterStrings.formatTaskBarPillSummary(summary, locale: locale);
}

String _filterLabel(StudioUiLocale locale, TaskCenterFilter filter) {
  final key = switch (filter) {
    TaskCenterFilter.all => WorkbenchOpsKey.taskFilterAll,
    TaskCenterFilter.running => WorkbenchOpsKey.taskFilterRunning,
    TaskCenterFilter.queued => WorkbenchOpsKey.taskFilterQueued,
    TaskCenterFilter.paused => WorkbenchOpsKey.taskFilterPaused,
    TaskCenterFilter.stale => WorkbenchOpsKey.taskFilterStale,
    TaskCenterFilter.failed => WorkbenchOpsKey.taskFilterFailed,
    TaskCenterFilter.finished => WorkbenchOpsKey.taskFilterFinished,
  };
  return _opsCatalog.text(locale, key);
}

String _rowStateLabel(StudioUiLocale locale, TaskCenterRowState state) {
  final key = switch (state) {
    TaskCenterRowState.queued => WorkbenchOpsKey.taskStateQueued,
    TaskCenterRowState.running => WorkbenchOpsKey.taskStateRunning,
    TaskCenterRowState.playbackPaused => WorkbenchOpsKey.taskStatePlaybackPaused,
    TaskCenterRowState.manuallyPaused ||
    TaskCenterRowState.throttledPaused => WorkbenchOpsKey.taskStatePaused,
    TaskCenterRowState.stale => WorkbenchOpsKey.taskStateStale,
    TaskCenterRowState.completed => WorkbenchOpsKey.taskStateCompleted,
    TaskCenterRowState.failed => WorkbenchOpsKey.taskStateFailed,
    TaskCenterRowState.canceled => WorkbenchOpsKey.taskStateCanceled,
    TaskCenterRowState.blockedByDependency =>
      WorkbenchOpsKey.taskStateBlockedByDependency,
  };
  return _opsCatalog.text(locale, key);
}

String _localizeKindLabel(StudioUiLocale locale, String kindLabelZh) {
  if (locale == StudioUiLocale.zhHans) return kindLabelZh;
  final key = WorkbenchOpsCatalog.fixedTextKeys[kindLabelZh];
  if (key != null) {
    return _opsCatalog.text(locale, key);
  }
  return kindLabelZh;
}

String _localizeItemTitle(StudioUiLocale locale, TaskCenterItem item) {
  if (locale == StudioUiLocale.zhHans) return item.titleZh;
  const exportPrefix = A51TaskCenterStrings.exportRenderTitlePrefixZh;
  if (item.titleZh.startsWith(exportPrefix)) {
    final outputName = item.titleZh.substring(exportPrefix.length);
    return _opsCatalog.text(locale, WorkbenchOpsKey.taskExportTitle, {
      'outputName': outputName,
    });
  }
  final a53Title = WorkbenchRelinkHandoffI18n.localizeJobTitleZh(
    item.titleZh,
    locale,
  );
  if (a53Title != null) {
    return a53Title;
  }
  final fixedKey = WorkbenchOpsCatalog.fixedTextKeys[item.titleZh];
  if (fixedKey != null) {
    return _opsCatalog.text(locale, fixedKey);
  }
  const sep = ' · ';
  final sepIdx = item.titleZh.indexOf(sep);
  if (sepIdx > 0) {
    final head = item.titleZh.substring(0, sepIdx);
    final tail = item.titleZh.substring(sepIdx + sep.length);
    final a53Head = WorkbenchRelinkHandoffI18n.localizeJobTitleZh(head, locale);
    if (a53Head != null && tail == item.targetLabel) {
      return '$a53Head · $tail';
    }
    final headKey = WorkbenchOpsCatalog.fixedTextKeys[head];
    if (headKey != null && tail == item.targetLabel) {
      return '${_opsCatalog.text(locale, headKey)} · $tail';
    }
  }
  return item.titleZh;
}

String _isolateLtr(String value) => '\u2066$value\u2069';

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
    for (final item in summary.items) {
      lines.add(
        'item=${item.id}|${item.state.name}|${item.progressPercent}%|${item.targetLabel}|demo=${item.isDemo}',
      );
    }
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

  ({String label, Color color}) _overviewStatus(
    TaskCenterSummary summary,
    StudioUiLocale locale,
    EditingBayPalette palette,
  ) {
    if (summary.failedCount > 0) {
      return (
        label: _opsCatalog.text(locale, WorkbenchOpsKey.taskOverviewError, {
          'count': summary.failedCount,
        }),
        color: Color(palette.statusError),
      );
    }
    if (summary.staleCount > 0 ||
        summary.isPlaybackPaused ||
        summary.isManuallyPaused) {
      final detail = summary.staleCount > 0
          ? _opsCatalog.text(locale, WorkbenchOpsKey.taskOverviewWarnStale, {
              'count': summary.staleCount,
            })
          : (summary.isPlaybackPaused
                ? _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskOverviewWarnPlaybackPaused,
                  )
                : _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskOverviewWarnPaused,
                  ));
      return (
        label: _opsCatalog.text(locale, WorkbenchOpsKey.taskOverviewWarn, {
          'detail': detail,
        }),
        color: Color(palette.statusWarn),
      );
    }
    if (summary.runningCount > 0 || summary.queuedCount > 0) {
      return (
        label: _opsCatalog.text(locale, WorkbenchOpsKey.taskOverviewRunning, {
          'percent': summary.overallProgressPercent,
        }),
        color: Color(palette.statusInfo),
      );
    }
    if (summary.totalCount > 0) {
      return (
        label: _opsCatalog.text(locale, WorkbenchOpsKey.taskOverviewReady, {
          'count': summary.totalCount,
        }),
        color: Color(palette.statusOk),
      );
    }
    return (
      label: _opsCatalog.text(locale, WorkbenchOpsKey.taskOverviewIdle),
      color: Color(palette.textSecondary),
    );
  }

  Color _colorForState(TaskCenterRowState state, EditingBayPalette palette) {
    return switch (state) {
      TaskCenterRowState.running => Color(palette.statusInfo),
      TaskCenterRowState.queued => Color(palette.textSecondary),
      TaskCenterRowState.playbackPaused ||
      TaskCenterRowState.manuallyPaused ||
      TaskCenterRowState.throttledPaused ||
      TaskCenterRowState.stale => Color(palette.statusWarn),
      TaskCenterRowState.failed ||
      TaskCenterRowState.blockedByDependency => Color(palette.statusError),
      TaskCenterRowState.completed => Color(palette.statusOk),
      TaskCenterRowState.canceled => Color(palette.disabled),
    };
  }

  Widget _touchButton({
    required Key key,
    required String label,
    required String tooltip,
    required VoidCallback? onPressed,
    required EditingBayPalette palette,
    IconData? icon,
    Color? foregroundColor,
    bool selected = false,
  }) {
    final enabled = onPressed != null;
    final fg = foregroundColor ?? Color(palette.textPrimary);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        label: tooltip,
        child: Tooltip(
          message: tooltip,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: TextButton(
              key: key,
              onPressed: onPressed,
              style: TextButton.styleFrom(
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(
                  EditingBayTokens.minTouch,
                  EditingBayTokens.minTouch,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: fg),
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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[c.session, store]),
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        final summary = buildTaskCenterSummary(c, showDemoJobs: _showDemoJobs);
        final visibleItems = summary.filteredItems(_filter);

        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 600;
                  final maxPanelHeight = isNarrow ? 260.0 : 320.0;

                  return Material(
                    key: const Key('background-task-center-panel'),
                    color: Color(palette.surface),
                    borderRadius: isNarrow
                        ? const BorderRadius.vertical(
                            top: Radius.circular(EditingBayTokens.cardRadius),
                          )
                        : BorderRadius.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Container(
                      constraints: BoxConstraints(maxHeight: maxPanelHeight),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(palette.hairline)),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(c, summary, isNarrow, locale, isRtl, palette),
                          LinearProgressIndicator(
                            key: const Key('task-center-overall-progress'),
                            value: summary.overallProgress,
                            minHeight: 3,
                            backgroundColor: Color(palette.surfaceRaised),
                            color: summary.failedCount > 0
                                ? Color(palette.statusError)
                                : (summary.isPlaybackPaused ||
                                          summary.staleCount > 0
                                      ? Color(palette.statusWarn)
                                      : Color(palette.statusInfo)),
                          ),
                          _buildFilterBar(summary, locale, isRtl, palette),
                          Flexible(
                            child: visibleItems.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        _opsCatalog.text(
                                          locale,
                                          WorkbenchOpsKey.taskEmptyFilter,
                                        ),
                                        key: const Key(
                                          'task-center-empty-filter',
                                        ),
                                        style: TextStyle(
                                          color: Color(palette.textSecondary),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var i = 0;
                                          i < visibleItems.length;
                                          i++
                                        ) ...[
                                          if (i > 0) const SizedBox(height: 6),
                                          _buildTaskRow(
                                            c,
                                            visibleItems[i],
                                            isNarrow,
                                            locale,
                                            isRtl,
                                            palette,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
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
    bool isNarrow,
    StudioUiLocale locale,
    bool isRtl,
    EditingBayPalette palette,
  ) {
    final status = _overviewStatus(summary, locale, palette);
    final summaryText =
        _opsCatalog.text(locale, WorkbenchOpsKey.taskSummaryLine, {
          'running': summary.runningCount,
          'queued': summary.queuedCount,
        }) +
        (summary.staleExportCount > 0
            ? _opsCatalog.text(locale, WorkbenchOpsKey.taskSummaryStaleSuffix, {
                'count': summary.staleExportCount,
              })
            : '') +
        (summary.failedCount > 0
            ? _opsCatalog.text(
                locale,
                WorkbenchOpsKey.taskSummaryFailedSuffix,
                {'count': summary.failedCount},
              )
            : '');

    return Container(
      color: Color(palette.surfaceRaised),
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
              Text(
                _opsCatalog.text(locale, WorkbenchOpsKey.taskTitle),
                style: TextStyle(
                  color: Color(palette.textPrimary),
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
                    color: Color(palette.surface),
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
              Directionality(
                key: const Key('a51_task_center_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  '${summary.totalCount} · ${summary.overallProgressPercent}%',
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                summaryText,
                style: TextStyle(
                  color: Color(palette.textSecondary),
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
                  color: Color(palette.surface),
                  border: Border.all(color: Color(palette.statusWarn)),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  isNarrow
                      ? _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.taskPlaybackPausedShort,
                        )
                      : _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.taskPlaybackPausedLong,
                        ),
                  style: TextStyle(
                    color: Color(palette.statusWarn),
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
                  color: Color(palette.surface),
                  border: Border.all(color: Color(palette.statusOk)),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  _opsCatalog.text(locale, WorkbenchOpsKey.taskCopiedSummary),
                  style: TextStyle(
                    color: Color(palette.statusOk),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
              _touchButton(
                key: BackgroundTaskCenterPanel.demoModeToggleKey,
                label: _showDemoJobs
                    ? _opsCatalog.text(locale, WorkbenchOpsKey.taskDemoHide)
                    : _opsCatalog.text(locale, WorkbenchOpsKey.taskDemoShow),
                tooltip: _showDemoJobs
                    ? _opsCatalog.text(
                        locale,
                        WorkbenchOpsKey.taskDemoHideTooltip,
                      )
                    : _opsCatalog.text(
                        locale,
                        WorkbenchOpsKey.taskDemoShowTooltip,
                      ),
                icon: _showDemoJobs ? Icons.visibility_off : Icons.science,
                selected: _showDemoJobs,
                foregroundColor: _showDemoJobs
                    ? Color(palette.statusWarn)
                    : Color(palette.textSecondary),
                palette: palette,
                onPressed: () => setState(() {
                  _showDemoJobs = !_showDemoJobs;
                  _copiedNoticeVisible = false;
                }),
              ),
              if (summary.totalCount > 0)
                _touchButton(
                  key: BackgroundTaskCenterPanel.copySummaryKey,
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskCopySummary,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskCopySummaryTooltip,
                  ),
                  icon: Icons.copy_outlined,
                  foregroundColor: Color(palette.accent),
                  selected: _copiedNoticeVisible,
                  palette: palette,
                  onPressed: () => _copySummary(summary),
                ),
              _touchButton(
                key: const Key('task-center-toggle-pause'),
                label: summary.isManuallyPaused
                    ? _opsCatalog.text(locale, WorkbenchOpsKey.taskResumeAll)
                    : _opsCatalog.text(locale, WorkbenchOpsKey.taskPauseAll),
                tooltip: summary.isManuallyPaused
                    ? _opsCatalog.text(
                        locale,
                        WorkbenchOpsKey.taskResumeAllTooltip,
                      )
                    : _opsCatalog.text(
                        locale,
                        WorkbenchOpsKey.taskPauseAllTooltip,
                      ),
                icon: summary.isManuallyPaused ? Icons.play_arrow : Icons.pause,
                foregroundColor: summary.isManuallyPaused
                    ? Color(palette.statusOk)
                    : Color(palette.statusWarn),
                palette: palette,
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
                label: _opsCatalog.text(
                  locale,
                  WorkbenchOpsKey.taskClearFinished,
                ),
                tooltip: _opsCatalog.text(
                  locale,
                  WorkbenchOpsKey.taskClearFinishedTooltip,
                ),
                icon: Icons.cleaning_services_outlined,
                palette: palette,
                onPressed: summary.hasFinishedItems
                    ? () {
                        c.backgroundCoordinator.clearFinished();
                        c.session.refreshUi();
                      }
                    : null,
              ),
              _touchButton(
                key: const Key('task-center-close'),
                label: _opsCatalog.text(locale, WorkbenchOpsKey.taskCollapse),
                tooltip: _opsCatalog.text(
                  locale,
                  WorkbenchOpsKey.taskCollapseTooltip,
                ),
                icon: Icons.expand_more,
                palette: palette,
                onPressed: widget.onClose,
              ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(
    TaskCenterSummary summary,
    StudioUiLocale locale,
    bool isRtl,
    EditingBayPalette palette,
  ) {
    return SizedBox(
      height: EditingBayTokens.minTouch,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            for (final filter in TaskCenterFilter.values)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: _touchButton(
                  key: Key('task-center-filter-${filter.name}'),
                  label:
                      '${_filterLabel(locale, filter)} (${summary.filteredItems(filter).length})',
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskFilterTooltip,
                    {'filter': _filterLabel(locale, filter)},
                  ),
                  selected: _filter == filter,
                  foregroundColor: _filter == filter
                      ? Color(palette.accent)
                      : Color(palette.textSecondary),
                  palette: palette,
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
    StudioUiLocale locale,
    bool isRtl,
    EditingBayPalette palette,
  ) {
    final stateColor = _colorForState(item.state, palette);
    final kindLabel = _localizeKindLabel(locale, item.kindLabelZh);
    final titleLabel = _localizeItemTitle(locale, item);
    final stateLabel = _rowStateLabel(locale, item.state);

    return Container(
      key: Key('task-center-row-${item.id}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        border: Border.all(color: Color(palette.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Color(palette.surface),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        kindLabel,
                        style: TextStyle(
                          color: Color(palette.accent),
                          fontSize: 11,
                        ),
                      ),
                    ),
                    if (item.isDemo)
                      Container(
                        key: Key('task-center-demo-badge-${item.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Color(palette.statusWarn).withValues(
                            alpha: 0.14,
                          ),
                          border: Border.all(color: Color(palette.statusWarn)),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _opsCatalog.text(
                            locale,
                            WorkbenchOpsKey.taskDemoBadge,
                          ),
                          style: TextStyle(
                            color: Color(palette.statusWarn),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      titleLabel,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(palette.textPrimary),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  stateLabel,
                  style: TextStyle(
                    color: stateColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (item.isProgressIndeterminate)
                Text(
                  _opsCatalog.text(locale, WorkbenchOpsKey.taskProcessing),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                )
              else
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${item.progressPercent}%',
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          if (locale != StudioUiLocale.zhHans) ...[
            const SizedBox(height: 2),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  item.id,
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: item.isProgressIndeterminate ? null : item.progress,
            minHeight: 3,
            backgroundColor: Color(palette.surface),
            color: stateColor,
          ),
          if (item.reasonZh != null && item.reasonZh!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              A51TaskPipelineStrings(locale).localizeDynamicText(
                item.reasonZh!,
                fallbackKind: 'reason',
              ),
              style: TextStyle(
                color: item.state == TaskCenterRowState.failed
                    ? Color(palette.statusError)
                    : Color(palette.textSecondary),
                fontSize: 11,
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
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionPauseExport,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionPauseExportTooltip,
                    {'target': isRtl ? _isolateLtr(item.targetLabel) : item.targetLabel},
                  ),
                  icon: Icons.pause,
                  foregroundColor: Color(palette.statusWarn),
                  palette: palette,
                  onPressed: () {
                    c.pauseRenderJob(item.id);
                  },
                ),
              if (item.canResumeExport)
                _touchButton(
                  key: Key('task-center-resume-export-${item.id}'),
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionResumeExport,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionResumeExportTooltip,
                    {'target': isRtl ? _isolateLtr(item.targetLabel) : item.targetLabel},
                  ),
                  icon: Icons.play_arrow,
                  foregroundColor: Color(palette.statusOk),
                  palette: palette,
                  onPressed: () {
                    c.resumeRenderJob(item.id);
                  },
                ),
              if (item.canReenqueueStale)
                _touchButton(
                  key: Key('task-center-reenqueue-${item.id}'),
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionReenqueue,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionReenqueueTooltip,
                    {'target': isRtl ? _isolateLtr(item.targetLabel) : item.targetLabel},
                  ),
                  icon: Icons.refresh,
                  foregroundColor: Color(palette.statusWarn),
                  palette: palette,
                  onPressed: () {
                    c.reEnqueueStaleExport(item.id);
                  },
                ),
              if (item.canRerunStaleBackground)
                _touchButton(
                  key: Key('task-center-rerun-${item.id}'),
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionRerun,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionRerunTooltip,
                    {'title': titleLabel},
                  ),
                  icon: Icons.replay,
                  foregroundColor: Color(palette.statusWarn),
                  palette: palette,
                  onPressed: () {
                    c.backgroundCoordinator.rerunStaleJob(item.id);
                    c.session.refreshUi();
                  },
                ),
              if (item.canRetry)
                _touchButton(
                  key: Key('task-center-retry-${item.id}'),
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionRetry,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionRetryTooltip,
                    {'title': titleLabel},
                  ),
                  icon: Icons.refresh,
                  foregroundColor: Color(palette.accent),
                  palette: palette,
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
                  label: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionCancel,
                  ),
                  tooltip: _opsCatalog.text(
                    locale,
                    WorkbenchOpsKey.taskActionCancelTooltip,
                    {'title': titleLabel},
                  ),
                  icon: Icons.close,
                  foregroundColor: Color(palette.statusError),
                  palette: palette,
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
