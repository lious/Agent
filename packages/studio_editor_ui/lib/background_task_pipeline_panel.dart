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

  String _resourceLabel(TaskResourceSlot slot, _M63PipelineI18n i18n) =>
      i18n.resourceSlot(slot);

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
    final i18n = _M63PipelineI18n.of(context);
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
              i18n.panelTitle,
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
                i18n.pillSummary(summary),
                key: const Key('m3-task-pipeline-pill-summary'),
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            ),
            Directionality(
              key: const Key('m63_task_pipeline_technical_ltr'),
              textDirection: TextDirection.ltr,
              child: Text(
                'queue:${summary.totalCount} · ${summary.overallProgressPercent}%',
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 11,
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
              label: isPaused ? i18n.resumeQueue : i18n.pauseQueue,
              tooltip: isPaused ? i18n.resumeQueueTooltip : i18n.pauseQueueTooltip,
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
              label: i18n.clearCompleted,
              tooltip: i18n.clearCompletedTooltip,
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
                label: i18n.collapse,
                tooltip: i18n.collapseTooltip,
                onPressed: widget.onClose,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryMetrics(TaskCenterSummary summary) {
    final palette = EditingBayPalette.of(context);
    final i18n = _M63PipelineI18n.of(context);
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
                text: i18n.runningCount(summary.runningCount),
                colorHex: palette.statusInfo,
              ),
              _badge(
                palette: palette,
                text: i18n.queuedCount(summary.queuedCount),
                colorHex: palette.textSecondary,
              ),
              if (summary.isPlaybackPaused)
                _badge(
                palette: palette,
                  key: const Key('m3-task-pipeline-playback-paused-badge'),
                  text: i18n.playbackPaused,
                  colorHex: palette.statusWarn,
                ),
              if (summary.isManuallyPaused)
                _badge(
                palette: palette,
                  key: const Key('m3-task-pipeline-manual-paused-badge'),
                  text: i18n.manualPaused,
                  colorHex: palette.statusWarn,
                ),
              if (summary.staleCount > 0 || summary.staleExportCount > 0)
                _badge(
                palette: palette,
                  text: i18n.staleCount(summary.staleCount + summary.staleExportCount),
                  colorHex: palette.statusWarn,
                ),
              if (summary.failedCount > 0)
                _badge(
                palette: palette,
                  text: i18n.failedCount(summary.failedCount),
                  colorHex: palette.statusError,
                ),
              _badge(
                palette: palette,
                key: const Key('m3-task-pipeline-zero-burnin-badge'),
                text: i18n.zeroBurnInGuard,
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
    final i18n = _M63PipelineI18n.of(context);
    return Wrap(
      key: const Key('m3-task-pipeline-filters'),
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final filter in TaskCenterFilter.values)
          _actionButton(
                palette: palette,
            key: Key('m3-task-filter-${filter.name}'),
            label: '${i18n.filterLabel(filter)}(${summary.filteredItems(filter).length})',
            tooltip: i18n.filterTooltip(i18n.filterLabel(filter)),
            primary: _filter == filter,
            onPressed: () => setState(() => _filter = filter),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final palette = EditingBayPalette.of(context);
    final i18n = _M63PipelineI18n.of(context);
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
          i18n.emptyState,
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
    final i18n = _M63PipelineI18n.of(context);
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
                      text: i18n.attemptLabel(job.attempt),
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
                        i18n.topoLabel((int.tryParse(job.metadata['cascadeTopoIndex'] ?? '') ?? 0) + 1, job.metadata['cascadeUpstreamLabel'] ?? ''),
                    colorHex: palette.statusInfo,
                  ),
                if (dependsOn.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-deps-${item.id}'),
                    text:
                        i18n.dependsOnLabel(dependsOn.map((d) => jobsById[d] != null ? '$d(${jobsById[d]!.status.name})' : d).join(' → ')),
                    colorHex:
                        item.state == TaskCenterRowState.blockedByDependency
                        ? palette.statusError
                        : palette.statusInfo,
                  ),
                if (writeLocks.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-mutex-${item.id}'),
                    text: i18n.writeLocksLabel(writeLocks.join(', ')),
                    colorHex: palette.statusWarn,
                  ),
                if (resources.isNotEmpty)
                  _badge(
                palette: palette,
                    key: Key('m3-task-resources-${item.id}'),
                    text: i18n.resourcesLabel(resources.map((r) => _resourceLabel(r, i18n)).join(' / ')),
                    colorHex: palette.textSecondary,
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          if (waitReason != null && waitReason.isNotEmpty) ...[
            Text(
              i18n.waitReasonLabel(waitReason),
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
                  i18n.staleNotice(staleReason ?? item.reasonZh),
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
                  label: i18n.recomputeNow,
                  tooltip: i18n.recomputeTooltip(item.titleZh),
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
                  label: i18n.requeueExport,
                  tooltip: i18n.requeueExportTooltip(item.targetLabel),
                  primary: true,
                  onPressed: () {
                    c.reEnqueueStaleExport(item.id);
                  },
                ),
              if (item.canRetry)
                _actionButton(
                palette: palette,
                  key: Key('m3-task-retry-${item.id}'),
                  label: i18n.retry,
                  tooltip: i18n.retryTooltip(item.titleZh),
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
                  label: i18n.cancel,
                  tooltip: i18n.cancelTooltip(item.titleZh),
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

// m63-inline-i18n-start
final class _M63PipelineI18n {
  const _M63PipelineI18n._(this._idx);

  final int _idx;

  static _M63PipelineI18n of(BuildContext context) {
    int? resolved;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (element is InheritedElement && widget is InheritedNotifier<ChangeNotifier>) {
        final dynamic notifier = widget.notifier;
        if (notifier != null) {
          try {
            final dynamic locale = notifier.locale;
            if (locale is Enum && locale.index >= 0 && locale.index <= 4) {
              context.dependOnInheritedElement(element);
              resolved = locale.index;
              return false;
            }
          } catch (_) {
            // Not a locale InheritedNotifier; keep walking ancestors.
          }
        }
      }
      return true;
    });
    return _M63PipelineI18n._(resolved ?? 1);
  }

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) => switch (_idx) {
    0 => en,
    2 => ja,
    3 => es,
    4 => ar,
    _ => zh,
  };

  String get panelTitle => _pick(
    zh: '后台任务中心与队列管线',
    en: 'Background Task Pipeline',
    ja: 'バックグラウンドタスクキュー',
    es: 'Cola de tareas en segundo plano',
    ar: 'مركز مهام الخلفية وصف الانتظار',
  );

  String get resumeQueue => _pick(zh: '恢复队列', en: 'Resume Queue', ja: 'キューを再開', es: 'Reanudar cola', ar: 'استئناف الصف');
  String get pauseQueue => _pick(zh: '暂停队列', en: 'Pause Queue', ja: 'キューを一時停止', es: 'Pausar cola', ar: 'إيقاف الصف مؤقتاً');
  String get resumeQueueTooltip => _pick(zh: '恢复全部后台任务队列', en: 'Resume all background task queues', ja: 'すべてのバックグラウンドタスクキューを再開', es: 'Reanudar todas las colas en segundo plano', ar: 'استئناف جميع صفوف مهام الخلفية');
  String get pauseQueueTooltip => _pick(zh: '暂停全部后台任务队列', en: 'Pause all background task queues', ja: 'すべてのバックグラウンドタスクキューを一時停止', es: 'Pausar todas las colas en segundo plano', ar: 'إيقاف جميع صفوف مهام الخلفية مؤقتاً');
  String get clearCompleted => _pick(zh: '清理已完成', en: 'Clear Completed', ja: '完了済みをクリア', es: 'Limpiar completadas', ar: 'مسح المكتملة');
  String get clearCompletedTooltip => _pick(zh: '清理已完成或已取消的任务记录', en: 'Clear completed or canceled task records', ja: '完了またはキャンセル済みのタスク履歴を削除', es: 'Limpiar registros de tareas completadas o canceladas', ar: 'مسح سجلات المهام المكتملة أو الملغاة');
  String get collapse => _pick(zh: '收起', en: 'Collapse', ja: '折りたたむ', es: 'Contraer', ar: 'طي');
  String get collapseTooltip => _pick(zh: '收起后台任务中心', en: 'Collapse background task center', ja: 'バックグラウンドタスクセンターを折りたたむ', es: 'Contraer centro de tareas', ar: 'طي مركز مهام الخلفية');
  String runningCount(int n) => _pick(zh: '进行中 $n', en: 'Running $n', ja: '実行中 $n', es: 'En curso $n', ar: 'قيد التشغيل $n');
  String queuedCount(int n) => _pick(zh: '排队 $n', en: 'Queued $n', ja: '待機中 $n', es: 'En cola $n', ar: 'في الانتظار $n');
  String get playbackPaused => _pick(zh: '播放中已自动让路暂停', en: 'Auto-paused for playback priority', ja: '再生優先のため自動一時停止中', es: 'En pausa automática por reproducción', ar: 'تم الإيقاف تلقائياً لأولوية التشغيل');
  String get manualPaused => _pick(zh: '已手动暂停', en: 'Paused Manually', ja: '手動一時停止中', es: 'En pausa manual', ar: 'متوقف يدوياً');
  String staleCount(int n) => _pick(zh: '待重算 $n', en: 'Needs Recompute $n', ja: '再計算待ち $n', es: 'Por recalcular $n', ar: 'بحاجة لإعادة حساب $n');
  String failedCount(int n) => _pick(zh: '失败 $n', en: 'Failed $n', ja: '失敗 $n', es: 'Fallidas $n', ar: 'فشل $n');
  String get zeroBurnInGuard => _pick(zh: '零烧录守卫：字幕改动不失效视频缓存', en: 'Zero burn-in guard: caption edits do not invalidate video cache', ja: '焼き込み禁止ガード：字幕変更で映像キャッシュは無効化されません', es: 'Sin incrustación: editar subtítulos no invalida la caché de vídeo', ar: 'حماية عدم الحرق: تعديل الترجمة لا يبطل ذاكرة الفيديو');

  String filterLabel(TaskCenterFilter filter) => switch (filter) {
    TaskCenterFilter.all => _pick(zh: '全部', en: 'All', ja: 'すべて', es: 'Todo', ar: 'الكل'),
    TaskCenterFilter.running => _pick(zh: '进行中', en: 'Running', ja: '実行中', es: 'En curso', ar: 'قيد التشغيل'),
    TaskCenterFilter.queued => _pick(zh: '排队中', en: 'Queued', ja: '待機中', es: 'En cola', ar: 'في الانتظار'),
    TaskCenterFilter.paused => _pick(zh: '已暂停', en: 'Paused', ja: '一時停止', es: 'En pausa', ar: 'متوقف'),
    TaskCenterFilter.stale => _pick(zh: '已失效', en: 'Stale', ja: '失効', es: 'Obsoletas', ar: 'قديمة'),
    TaskCenterFilter.failed => _pick(zh: '失败', en: 'Failed', ja: '失敗', es: 'Fallidas', ar: 'فاشلة'),
    TaskCenterFilter.finished => _pick(zh: '已完成', en: 'Completed', ja: '完了', es: 'Completadas', ar: 'مكتملة'),
  };

  String filterTooltip(String label) => _pick(zh: '筛选：$label', en: 'Filter: $label', ja: 'フィルター：$label', es: 'Filtrar: $label', ar: 'تصفية: $label');
  String get emptyState => _pick(zh: '当前筛选下暂无后台任务。所有重任务均在后台排队执行，不阻塞当前剪辑。', en: 'No background tasks match this filter. Heavy jobs run queued in the background without blocking editing.', ja: 'この条件に一致するタスクはありません。重い処理は編集を妨げずバックグラウンドで順次実行されます。', es: 'No hay tareas en segundo plano para este filtro. Los trabajos pesados se ejecutan sin bloquear la edición.', ar: 'لا توجد مهام خلفية لهذا المرشح. تعمل المهام الثقيلة في الخلفية دون إعاقة التحرير.');
  String attemptLabel(int attempt) => _pick(zh: '第 $attempt 次尝试', en: 'Attempt $attempt', ja: '試行 $attempt 回目', es: 'Intento $attempt', ar: 'المحاولة $attempt');
  String topoLabel(int indexPlusOne, String upstream) => _pick(zh: '拓扑序 #$indexPlusOne · 上游：$upstream', en: 'Topo #$indexPlusOne · Upstream: $upstream', ja: 'トポ順 #$indexPlusOne · 上流：$upstream', es: 'Orden #$indexPlusOne · Origen: $upstream', ar: 'الترتيب #$indexPlusOne · المصدر: $upstream');
  String dependsOnLabel(String chain) => _pick(zh: '依赖顺序：$chain', en: 'Dependencies: $chain', ja: '依存順：$chain', es: 'Dependencias: $chain', ar: 'الاعتماديات: $chain');
  String writeLocksLabel(String locks) => _pick(zh: '互斥写锁：$locks', en: 'Mutex Write Locks: $locks', ja: '排他書込ロック：$locks', es: 'Bloqueos de escritura: $locks', ar: 'أقفال الكتابة الحصرية: $locks');
  String resourcesLabel(String res) => _pick(zh: '资源槽：$res', en: 'Resource Slots: $res', ja: 'リソース枠：$res', es: 'Ranuras de recurso: $res', ar: 'موارد التنفيذ: $res');

  String resourceSlot(TaskResourceSlot slot) => switch (slot) {
    TaskResourceSlot.playbackExclusive => _pick(zh: '播放独占', en: 'Playback Exclusive', ja: '再生占有', es: 'Exclusivo de reproducción', ar: 'حصري للتشغيل'),
    TaskResourceSlot.cpuDecodeEncode => _pick(zh: 'CPU编解码', en: 'CPU Codec', ja: 'CPU コーデック', es: 'Códec CPU', ar: 'ترميز المعالج'),
    TaskResourceSlot.gpuOrNeural => _pick(zh: 'GPU/推理', en: 'GPU/Neural', ja: 'GPU/推論', es: 'GPU/Inferencia', ar: 'الرسوميات/الاستدلال'),
    TaskResourceSlot.diskIo => _pick(zh: '磁盘IO', en: 'Disk I/O', ja: 'ディスク I/O', es: 'E/S de disco', ar: 'إدخال وإخراج القرص'),
    TaskResourceSlot.exportExclusive => _pick(zh: '导出独占', en: 'Export Exclusive', ja: '書き出し占有', es: 'Exclusivo de exportación', ar: 'حصري للتصدير'),
  };

  String waitReasonLabel(String reason) => _pick(zh: '排队原因：$reason', en: 'Wait Reason: $reason', ja: '待機理由：$reason', es: 'Motivo de espera: $reason', ar: 'سبب الانتظار: $reason');
  String staleNotice(String? detail) => _pick(zh: '前序参数已变动，结果已失效：${detail ?? '需重新计算以保持一致'}', en: 'Upstream parameters changed; result stale: ${detail ?? 'recompute required for consistency'}', ja: '上流パラメーターが変更され結果が失効しました：${detail ?? '整合性のため再計算が必要です'}', es: 'Los parámetros previos cambiaron; resultado obsoleto: ${detail ?? 'se requiere recalcular'}', ar: 'تغيرت المعاملات السابقة وأصبحت النتيجة قديمة: ${detail ?? 'يلزم إعادة الحساب للاتساق'}');
  String get recomputeNow => _pick(zh: '一键重算', en: 'Recompute', ja: '再計算', es: 'Recalcular', ar: 'إعادة الحساب');
  String recomputeTooltip(String title) => _pick(zh: '重新计算已失效任务 $title', en: 'Recompute stale task $title', ja: '失効タスク $title を再計算', es: 'Recalcular tarea obsoleta $title', ar: 'إعادة حساب المهمة القديمة $title');
  String get requeueExport => _pick(zh: '重排导出', en: 'Requeue Export', ja: '書き出し再登録', es: 'Reencolar exportación', ar: 'إعادة جدولة التصدير');
  String requeueExportTooltip(String target) => _pick(zh: '重新入队过期导出任务 $target', en: 'Requeue stale export task $target', ja: '期限切れ書き出しタスク $target を再登録', es: 'Reencolar exportación obsoleta $target', ar: 'إعادة جدولة مهمة التصدير القديمة $target');
  String get retry => _pick(zh: '重试', en: 'Retry', ja: '再試行', es: 'Reintentar', ar: 'إعادة المحاولة');
  String retryTooltip(String title) => _pick(zh: '重试失败任务 $title', en: 'Retry failed task $title', ja: '失敗したタスク $title を再試行', es: 'Reintentar tarea fallida $title', ar: 'إعادة محاولة المهمة الفاشلة $title');
  String get cancel => _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء');
  String cancelTooltip(String title) => _pick(zh: '取消任务 $title', en: 'Cancel task $title', ja: 'タスク $title をキャンセル', es: 'Cancelar tarea $title', ar: 'إلغاء المهمة $title');

  String pillSummary(TaskCenterSummary summary) {
    if (_idx == 1) return formatTaskBarPillSummary(summary);
    return _pick(
      zh: formatTaskBarPillSummary(summary),
      en: '${summary.runningCount} running · ${summary.queuedCount} queued · ${summary.overallProgressPercent}%',
      ja: '実行中 ${summary.runningCount} · 待機 ${summary.queuedCount} · ${summary.overallProgressPercent}%',
      es: '${summary.runningCount} en curso · ${summary.queuedCount} en cola · ${summary.overallProgressPercent}%',
      ar: '${summary.runningCount} قيد التشغيل · ${summary.queuedCount} بالانتظار · ${summary.overallProgressPercent}%',
    );
  }
}
// m63-inline-i18n-end
