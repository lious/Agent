/// Page-internal export right rail + phase-1 task bar (render queue only).
/// Replaces the centered export/queue modal for product chrome.
/// Web-safe: no dart:io. Caption burn switch is UI-only honesty this slice.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'background_task_center_panel.dart';
import 'background_task_pipeline_panel.dart';
import 'workbench_editing_bay_theme.dart';

import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

/// Slice B6: merged button semantics + >=48x48dp touch target wrapper.
/// Keeps the wrapped control's own key, label and callback untouched.
Widget _b6MergedButton({
  required Widget child,
  required bool enabled,
  bool? selected,
}) {
  return MergeSemantics(
    child: Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: child,
      ),
    ),
  );
}

/// Slice B6: live-region wrapper for status / honesty text.
Widget _b6Live(Widget child) => Semantics(liveRegion: true, child: child);

/// Host-injected interchange file saver port (D7 / P-027; no dart:io in package).
typedef InterchangeFileSaver = Future<String?> Function({
  required String suggestedFileName,
  required String content,
});

/// Host-injected interchange file opener port (D7 / P-027; no dart:io in package).
typedef InterchangeFileOpener = Future<String?> Function({
  required List<String> allowedExtensions,
});

/// Core queue controls: presets, enqueue, run, per-job cancel/retry.
class ProfessionalRenderQueueCore extends StatelessWidget {
  const ProfessionalRenderQueueCore({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final ProfessionalWorkbenchController controller;
  final VoidCallback onChanged;

  /// Slice B6: permanent honesty locks (never claim burn-in, limiter default,
  /// PEC, six-platform or direct RTC).
  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'subtitleBurnInActive': false,
    'defaultLimiterEnabled': false,
    'previewExportConsistent': false,
    'verifiedOnCloudLinuxOnly': true,
    'sixPlatformVerified': false,
    'directRtcAvailable': false,
  };

  /// Slice B6: pure, zero-clock deterministic summary of the export queue.
  static String buildDeterministicSummaryText(
    ProfessionalWorkbenchController controller,
  ) {
    final jobs = controller.queue.jobs;
    final stale = controller.session.staleExportJobIds;
    final lines = <String>[
      'studio.export_rail_taskbar.summary.v1',
      'totalCount=${jobs.length}',
    ];
    for (final status in exchange.RenderJobStatus.values) {
      final count = jobs.where((j) => j.status == status).length;
      lines.add('${status.name}Count=$count');
    }
    lines.add('staleCount=${jobs.where((j) => stale.contains(j.id)).length}');
    for (final e in permanentHonestyLocks.entries) {
      lines.add('${e.key}=${e.value}');
    }
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final resultNote = c.jobResults.values.isEmpty
        ? ''
        : c.jobResults.entries
              .map(
                (e) =>
                    '${e.key}: ${e.value.cacheHit ? "缓存命中" : "新编码"} → ${e.value.outputPath}',
              )
              .join('\n');
    return Column(
      key: const Key('pro-export-rail-queue-core'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _b6Live(
          Text(
            c.renderQueueStorageNotice,
            key: const Key('pro-queue-storage-notice'),
          ),
        ),
        const SizedBox(height: 4),
        _b6Live(
          Text(
            c.renderExecutor.capabilityNote,
            key: const Key('pro-queue-capability'),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          children: [
            for (final preset in [
              exchange.ExportPreset.h264,
              exchange.ExportPreset.prores,
              exchange.ExportPreset.webm,
              exchange.ExportPreset.audioOnly,
            ])
              _b6MergedButton(
                enabled: true,
                selected: false,
                child: TextButton(
                  key: Key('pro-queue-enqueue-${preset.id.name}'),
                  onPressed: () {
                    final id = c.enqueue(preset);
                    c.session.staleExportJobIds.remove(id);
                    onChanged();
                  },
                  child: Text('入队 ${preset.id.name}'),
                ),
              ),
            _b6MergedButton(
              enabled: true,
              selected: false,
              child: TextButton(
                key: const Key('pro-queue-run'),
                onPressed: () async {
                  await c.runQueuedJob(null);
                  onChanged();
                },
                child: const Text('执行队列'),
              ),
            ),
          ],
        ),
        for (final job in c.visibleQueueJobs)
          Material(
            key: Key('pro-queue-job-${job.id}'),
            color: const Color(EditingBayTokens.surfaceRaised),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: const BorderSide(color: Color(EditingBayTokens.hairline)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _b6Live(
                    Text(
                      '${job.outputName} · ${c.isJobInterrupted(job.id) ? "中断" : job.status.name} · 进度 ${(job.progress * 100).round()}%'
                      ' · ${c.jobResults[job.id]?.cacheHit == true || c.jobCache[job.id]?.isFullHit == true ? '缓存命中' : '需真实编码'}'
                      '${c.session.staleExportJobIds.contains(job.id) ? ' · 工程已改，需重新入队' : ''}',
                      key: c.session.staleExportJobIds.contains(job.id)
                          ? Key('pro-queue-job-stale-${job.id}')
                          : Key('pro-queue-job-label-${job.id}'),
                      style: c.session.staleExportJobIds.contains(job.id)
                          ? const TextStyle(
                              color: Color(EditingBayTokens.statusWarn),
                            )
                          : null,
                    ),
                  ),
                  if (c.session.staleExportJobIds.contains(job.id))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        button: true,
                        label: '重新入队导出任务 ${job.outputName}',
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: EditingBayTokens.minTouch,
                            minHeight: EditingBayTokens.minTouch,
                          ),
                          child: TextButton(
                            key: Key('pro-queue-job-reenqueue-${job.id}'),
                            onPressed: () {
                              c.reEnqueueStaleExport(job.id);
                              onChanged();
                            },
                            child: const Text(
                              '重新入队',
                              style: TextStyle(
                                color: Color(EditingBayTokens.statusWarn),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (c.jobResults[job.id] != null)
                    Text(
                      '输出：${c.jobResults[job.id]!.outputPath}',
                      key: Key('pro-queue-output-${job.id}'),
                    ),
                  if (job.errorMessage != null) Text('错误：${job.errorMessage}'),
                  Wrap(
                    children: [
                      _b6MergedButton(
                        enabled: true,
                        selected: false,
                        child: TextButton(
                          onPressed: () async {
                            await c.runQueuedJob(job.id);
                            onChanged();
                          },
                          child: const Text('开始'),
                        ),
                      ),
                      _b6MergedButton(
                        enabled: true,
                        selected: false,
                        child: TextButton(
                          onPressed: () {
                            try {
                              c.pauseRenderJob(job.id);
                            } catch (e) {
                              c.status('队列约束：$e');
                            }
                            onChanged();
                          },
                          child: const Text('暂停'),
                        ),
                      ),
                      _b6MergedButton(
                        enabled: true,
                        selected: false,
                        child: TextButton(
                          onPressed: () {
                            try {
                              c.resumeRenderJob(job.id);
                            } catch (e) {
                              c.status('队列约束：$e');
                            }
                            onChanged();
                          },
                          child: const Text('恢复'),
                        ),
                      ),
                      _b6MergedButton(
                        enabled: true,
                        selected: false,
                        child: TextButton(
                          onPressed: () async {
                            await c.cancelRender(job.id);
                            onChanged();
                          },
                          child: const Text('取消'),
                        ),
                      ),
                      _b6MergedButton(
                        enabled: true,
                        selected: false,
                        child: TextButton(
                          key: Key('pro-queue-job-retry-${job.id}'),
                          onPressed: () {
                            try {
                              c.retryRenderJob(job.id);
                            } catch (e) {
                              c.status('队列约束：$e');
                            }
                            onChanged();
                          },
                          child: const Text('重试'),
                        ),
                      ),
                      if (c.isJobInterrupted(job.id) ||
                          job.status == exchange.RenderJobStatus.failed ||
                          job.status == exchange.RenderJobStatus.cancelled)
                        _b6MergedButton(
                          enabled: true,
                          selected: false,
                          child: TextButton(
                            key: Key('pro-queue-job-clear-${job.id}'),
                            onPressed: () async {
                              await c.clearRenderJob(job.id);
                              onChanged();
                            },
                            child: const Text('清除'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (resultNote.isNotEmpty)
          _b6Live(Text(resultNote, key: const Key('pro-queue-results'))),
      ],
    );
  }
}

/// Delivery-check host: former queue-dialog extras, no burn-in entry.
List<Widget> professionalDeliveryCheckWidgets(
  ProfessionalWorkbenchController c,
) => [
  ...phase6FiltergraphQueueWidgets(c),
  ...phase9AiPipelineCompileWidgets(c),
  ...phase10DeliveryMatrixWidgets(c),
  ...phase10ProjectArchiveWidgets(c),
  ...phase11HardwareCodecWidgets(c),
  ...phase12RoundtripWidgets(c),
  ...phase13SnapshotRecoveryWidgets(c),
  ...phase18MasterQcWidgets(c),
  ...phase18PublishMetaWidgets(c),
  ...phase23ChapterSuggestWidgets(c),
  ...phase24BroadcastLegalizeWidgets(c),
  ...phase25PrivacyBlurWidgets(c),
  ...phase26LetterboxCropWidgets(c),
  ...phase27DeliveryWatermarkWidgets(c),
  ...phase28DeliveryOrientationWidgets(c),
  ...phase29DeliveryFlipWidgets(c),
  ...phase30DeliveryPhotosensitivityWidgets(c),
  ...phase31DeliveryDelogoWidgets(c),
  ...phase32DeliveryFillbordersWidgets(c),
  ...phase33DeliveryScaleWidgets(c),
  ...phase34DeliveryCropWidgets(c),
  ...phase35DeliveryBlackPadWidgets(c),
  ...phase36FinisherBakeWidgets(c),
  ...phase19ExportBudgetWidgets(c),
  ...phase20DeliverableMatrixWidgets(c),
  ...phase21LookMatchWidgets(c),
  ...phase22ChromaKeyWidgets(c),
];

/// Export right rail: presets + queue; optional delivery host for reachability.
class ProfessionalExportRail extends StatelessWidget {
  const ProfessionalExportRail({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClose,
    required this.onOpenDelivery,
    this.includeDeliveryHost = false,
  });

  final ProfessionalWorkbenchController controller;
  final VoidCallback onChanged;
  final VoidCallback onClose;
  final VoidCallback onOpenDelivery;
  final bool includeDeliveryHost;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('pro-export-rail'),
      clipBehavior: Clip.antiAlias,
      color: const Color(EditingBayTokens.surface),
      child: Column(
        children: [
          ListTile(
            title: const Text('导出'),
            subtitle: const Text('页内右侧栏 · 渲染队列'),
            trailing: IconButton(
              key: const Key('pro-export-rail-close'),
              tooltip: '关闭导出栏',
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AnimatedBuilder(
              animation: controller.session,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('预设', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    ProfessionalRenderQueueCore(
                      controller: controller,
                      onChanged: onChanged,
                    ),
                    const SizedBox(height: 12),
                    Text('导出范围', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    SegmentedButton<bool>(
                      key: const Key('pro-export-range'),
                      segments: const [
                        ButtonSegment(value: true, label: Text('整段')),
                        ButtonSegment(value: false, label: Text('入点–出点')),
                      ],
                      selected: {controller.session.exportRangeWholeSequence},
                      onSelectionChanged: (next) {
                        controller.session.exportRangeWholeSequence =
                            next.first;
                        onChanged();
                      },
                    ),
                    if (!controller.session.exportRangeWholeSequence)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '入点 ${controller.session.inPointUs ?? "未标"} · 出点 ${controller.session.outPointUs ?? "未标"}',
                          key: const Key('pro-export-range-marks'),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text('字幕烧录', style: Theme.of(context).textTheme.titleSmall),
                    SwitchListTile(
                      key: const Key('pro-export-caption-burn'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('字幕烧录'),
                      subtitle: const Text('默认关闭 · 开启后按节目合成器烧录样式与动效字幕'),
                      value: controller.session.captionBurnEnabled,
                      onChanged: (v) {
                        controller.session.captionBurnEnabled = v;
                        onChanged();
                      },
                    ),
                    if (controller.session.exportCaptionsHaveMotion &&
                        !controller.session.captionBurnExecutionWired)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Chip(
                          key: Key('pro-export-burn-motion-note'),
                          avatar: Icon(Icons.info_outline, size: 16),
                          label: Text('导出的字幕不含动效'),
                        ),
                      ),
                    if (controller.session.captionBurnEnabled) ...[
                      if (controller.session.captionBurnWebLibassMissing ||
                          kIsWeb)
                        MergeSemantics(
                          child: _b6Live(
                            const Chip(
                              key: Key('pro-export-burn-web-fail'),
                              avatar: Icon(Icons.block, size: 16),
                              label: Text('Web 导出暂不支持字幕烧录（sm_export 不含字形绘制），开启时诚实拒绝'),
                            ),
                          ),
                        )
                      else if (!controller.session.captionBurnExecutionWired)
                        MergeSemantics(
                          child: _b6Live(
                            const Chip(
                              key: Key('pro-export-burn-unwired'),
                              avatar: Icon(
                                Icons.warning_amber_outlined,
                                size: 16,
                              ),
                              label: Text('字幕烧录尚未接通，不会假装已烧录'),
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 8),
                    const Text(
                      '导出消费当前工程 revision；改完时间线后已入队结果会标成需重新入队。',
                      key: Key('pro-export-stack-policy'),
                    ),
                    const SizedBox(height: 8),
                    _b6MergedButton(
                      enabled: true,
                      selected: false,
                      child: FilledButton.tonal(
                        key: const Key('pro-delivery-check-open'),
                        onPressed: onOpenDelivery,
                        child: const Text('交付检查'),
                      ),
                    ),
                    if (includeDeliveryHost) ...[
                      const SizedBox(height: 12),
                      const Text(
                        '交付检查（页内宿主）',
                        key: Key('pro-delivery-check-host-title'),
                      ),
                      ...professionalDeliveryCheckWidgets(controller),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Delivery check panel (mutual exclusive with export/inspector).
class ProfessionalDeliveryCheckPanel extends StatelessWidget {
  const ProfessionalDeliveryCheckPanel({
    super.key,
    required this.controller,
    required this.onClose,
    required this.onBackToExport,
  });

  final ProfessionalWorkbenchController controller;
  final VoidCallback onClose;
  final VoidCallback onBackToExport;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('pro-delivery-check-panel'),
      clipBehavior: Clip.antiAlias,
      color: const Color(EditingBayTokens.surface),
      child: Column(
        children: [
          ListTile(
            leading: IconButton(
              key: const Key('pro-delivery-check-back'),
              tooltip: '返回导出',
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              icon: const Icon(Icons.arrow_back),
              onPressed: onBackToExport,
            ),
            title: const Text('交付检查'),
            subtitle: const Text('返回导出'),
            trailing: IconButton(
              key: const Key('pro-delivery-check-close'),
              tooltip: '关闭交付检查',
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AnimatedBuilder(
              animation: controller.session,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: professionalDeliveryCheckWidgets(controller),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Unified compact status pill & expandable in-page Background Task Center bar.
/// Editing stays unblocked; zero modal dialogs; all touch targets >= 48x48dp.
class ProfessionalTaskBar extends StatefulWidget {
  const ProfessionalTaskBar({
    super.key,
    required this.controller,
    required this.onOpenExport,
    this.initiallyExpanded = false,
  });

  final ProfessionalWorkbenchController controller;
  final VoidCallback onOpenExport;
  final bool initiallyExpanded;

  @override
  State<ProfessionalTaskBar> createState() => _ProfessionalTaskBarState();
}

class _ProfessionalTaskBarState extends State<ProfessionalTaskBar> {
  late bool _expanded = widget.initiallyExpanded;
  bool _showPipelineView = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller.session,
      builder: (context, _) {
        final jobs = controller.queue.jobs;
        final summary = buildTaskCenterSummary(controller);
        if (summary.totalCount == 0 && !_expanded) {
          return const SizedBox.shrink(key: Key('pro-task-bar-empty'));
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_expanded)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 330),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        key: const Key('m4-taskbar-view-switcher'),
                        decoration: const BoxDecoration(
                          color: Color(EditingBayTokens.surface),
                          border: Border(
                            top: BorderSide(
                              color: Color(EditingBayTokens.hairline),
                            ),
                          ),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              MergeSemantics(
                                child: Semantics(
                                  button: true,
                                  enabled: true,
                                  selected: !_showPipelineView,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: EditingBayTokens.minTouch,
                                      minHeight: EditingBayTokens.minTouch,
                                    ),
                                    child: TextButton(
                                      key: const Key('m4-taskbar-tab-summary'),
                                      style: TextButton.styleFrom(
                                        backgroundColor: !_showPipelineView
                                            ? const Color(
                                                EditingBayTokens.accent,
                                              )
                                            : const Color(
                                                EditingBayTokens.surfaceRaised,
                                              ),
                                        foregroundColor: !_showPipelineView
                                            ? const Color(
                                                EditingBayTokens.onAccent,
                                              )
                                            : const Color(
                                                EditingBayTokens.textPrimary,
                                              ),
                                      ),
                                      onPressed: () => setState(
                                        () => _showPipelineView = false,
                                      ),
                                      child: const Text('队列摘要'),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              MergeSemantics(
                                child: Semantics(
                                  button: true,
                                  enabled: true,
                                  selected: _showPipelineView,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: EditingBayTokens.minTouch,
                                      minHeight: EditingBayTokens.minTouch,
                                    ),
                                    child: TextButton(
                                      key: const Key('m4-taskbar-tab-pipeline'),
                                      style: TextButton.styleFrom(
                                        backgroundColor: _showPipelineView
                                            ? const Color(
                                                EditingBayTokens.accent,
                                              )
                                            : const Color(
                                                EditingBayTokens.surfaceRaised,
                                              ),
                                        foregroundColor: _showPipelineView
                                            ? const Color(
                                                EditingBayTokens.onAccent,
                                              )
                                            : const Color(
                                                EditingBayTokens.textPrimary,
                                              ),
                                      ),
                                      onPressed: () => setState(
                                        () => _showPipelineView = true,
                                      ),
                                      child: const Text('管线依赖详情'),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_showPipelineView)
                        BackgroundTaskCenterPanel(
                          controller: controller,
                          onClose: () => setState(() => _expanded = false),
                        )
                      else
                        Container(
                          key: const Key('m4-taskbar-pipeline-host'),
                          child: BackgroundTaskPipelinePanel(
                            controller: controller,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Material(
              key: const Key('pro-task-bar'),
              clipBehavior: Clip.antiAlias,
              elevation: 2,
              color: const Color(EditingBayTokens.surfaceRaised),
              child: SizedBox(
                height: EditingBayTokens.minTouch + 4,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Semantics(
                        button: true,
                        label: _expanded ? '收起后台任务中心' : '展开后台任务中心',
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: EditingBayTokens.minTouch,
                            minHeight: EditingBayTokens.minTouch,
                          ),
                          child: TextButton(
                            key: const Key('pro-task-bar-toggle-center'),
                            onPressed: () =>
                                setState(() => _expanded = !_expanded),
                            child: _b6Live(
                              Text(
                                formatTaskBarPillSummary(summary),
                                style: TextStyle(
                                  color: summary.failedCount > 0
                                      ? const Color(
                                          EditingBayTokens.statusError,
                                        )
                                      : (summary.isPlaybackPaused ||
                                                summary.staleExportCount > 0
                                            ? const Color(
                                                EditingBayTokens.statusWarn,
                                              )
                                            : const Color(
                                                EditingBayTokens.accent,
                                              )),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: true,
                          selected: false,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: EditingBayTokens.minTouch,
                              minHeight: EditingBayTokens.minTouch,
                            ),
                            child: TextButton(
                              key: const Key('pro-task-bar-open-export'),
                              onPressed: widget.onOpenExport,
                              child: Text('导出 ${jobs.length}'),
                            ),
                          ),
                        ),
                      ),
                      for (final job in jobs) ...[
                        if (controller.session.staleExportJobIds.contains(
                          job.id,
                        ))
                          Semantics(
                            button: true,
                            label: '重新入队导出任务 ${job.outputName}',
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: EditingBayTokens.minTouch,
                                minHeight: EditingBayTokens.minTouch,
                              ),
                              child: TextButton(
                                key: Key('pro-task-bar-reenqueue-${job.id}'),
                                onPressed: () {
                                  controller.reEnqueueStaleExport(job.id);
                                },
                                child: const Text(
                                  '重新入队',
                                  style: TextStyle(
                                    color: Color(EditingBayTokens.statusWarn),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InputChip(
                            key: Key('pro-task-bar-job-${job.id}'),
                            label: Text(
                              '${job.outputName} ${(job.progress * 100).round()}%'
                              '${controller.session.staleExportJobIds.contains(job.id) ? " · 工程已改，需重新入队" : ""}'
                              '${job.status.name == "failed" ? " ·失败" : ""}',
                              style:
                                  controller.session.staleExportJobIds.contains(
                                    job.id,
                                  )
                                  ? const TextStyle(
                                      color: Color(EditingBayTokens.statusWarn),
                                    )
                                  : null,
                            ),
                            onPressed: widget.onOpenExport,
                            onDeleted: () async {
                              if (job.status.name == 'failed') {
                                try {
                                  controller.queue.retry(job.id);
                                } catch (_) {
                                  await controller.cancelRender(job.id);
                                }
                              } else {
                                await controller.cancelRender(job.id);
                              }
                              controller.session.refreshUi();
                            },
                            deleteIcon: Icon(
                              job.status.name == 'failed'
                                  ? Icons.refresh
                                  : Icons.close,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Opens the page-internal export rail (no centered modal).
void openProfessionalExportRail(
  ProfessionalWorkbenchController c, {
  bool includeDeliveryHost = false,
}) {
  c.session.openExportRail(includeDeliveryHost: includeDeliveryHost);
}

/// Page-internal interchange rail (replaces centered dialog).
class ProfessionalInterchangeRail extends StatefulWidget {
  const ProfessionalInterchangeRail({
    super.key,
    required this.controller,
    required this.onClose,
    this.interchangeFileSaver,
    this.interchangeFileOpener,
  });

  final ProfessionalWorkbenchController controller;
  final VoidCallback onClose;
  final InterchangeFileSaver? interchangeFileSaver;
  final InterchangeFileOpener? interchangeFileOpener;

  @override
  State<ProfessionalInterchangeRail> createState() =>
      _ProfessionalInterchangeRailState();
}

class _ProfessionalInterchangeRailState
    extends State<ProfessionalInterchangeRail> {
  String format = 'OTIO';
  String message = '';
  final input = TextEditingController();
  exchange.InterchangeTimeline? imported;
  List<exchange.InterchangeWarning> importWarnings = const [];
  bool hasImportPreview = false;

  String _extForFormat(String fmt) => switch (fmt) {
    'FCPXML' => 'fcpxml',
    'EDL' => 'edl',
    _ => 'otio',
  };

  List<String> _extensionsForFormat(String fmt) => switch (fmt) {
    'FCPXML' => const ['fcpxml', 'xml'],
    'EDL' => const ['edl'],
    _ => const ['otio', 'json'],
  };

  void _runPreview(String rawText) {
    final c = widget.controller;
    try {
      final r = c.importPreview(format, rawText);
      imported = r.timeline;
      importWarnings = List.unmodifiable(r.warnings);
      hasImportPreview = true;
      message =
          '导入预览：${r.timeline?.tracks.length ?? 0} 轨 · '
          '损失/告警 ${r.warnings.length} 条';
    } catch (e) {
      imported = null;
      importWarnings = const [];
      hasImportPreview = false;
      message = '解析失败：$e';
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final result = c.exportProject(format);
    final saver = widget.interchangeFileSaver;
    final opener = widget.interchangeFileOpener;
    final missingFilePort = saver == null || opener == null;
    return Material(
      key: const Key('pro-interchange-rail'),
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          ListTile(
            title: const Text('工程互通'),
            trailing: IconButton(
              key: const Key('pro-interchange-rail-close'),
              tooltip: '关闭工程互通栏',
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              icon: const Icon(Icons.close),
              onPressed: widget.onClose,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('页内右侧栏 · OTIO / FCPXML / EDL；未映射能力可能损失。'),
                  DropdownButton<String>(
                    value: format,
                    items: [
                      for (final v in ['OTIO', 'FCPXML', 'EDL'])
                        DropdownMenuItem(value: v, child: Text(v)),
                    ],
                    onChanged: (v) => setState(() {
                      format = v!;
                      imported = null;
                      importWarnings = const [];
                      hasImportPreview = false;
                    }),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      OutlinedButton(
                        key: const Key('pro-interchange-save-file'),
                        onPressed: saver == null
                            ? null
                            : () async {
                                final draftId =
                                    c.session.boundDraftId ?? 'workbench';
                                final savedPath = await saver(
                                  suggestedFileName:
                                      '$draftId.${_extForFormat(format)}',
                                  content: result.document,
                                );
                                if (!mounted) return;
                                setState(() {
                                  message = savedPath == null
                                      ? '已取消保存互通文件'
                                      : '已保存互通文件：$savedPath';
                                });
                              },
                        child: const Text('保存互通文件'),
                      ),
                      OutlinedButton(
                        key: const Key('pro-interchange-open-file'),
                        onPressed: opener == null
                            ? null
                            : () async {
                                final opened = await opener(
                                  allowedExtensions: _extensionsForFormat(
                                    format,
                                  ),
                                );
                                if (!mounted || opened == null) return;
                                input.text = opened;
                                setState(() {
                                  _runPreview(opened);
                                });
                              },
                        child: const Text('打开互通文件'),
                      ),
                    ],
                  ),
                  if (missingFilePort)
                    const Padding(
                      padding: EdgeInsets.only(top: 4, bottom: 4),
                      child: Text(
                        '此平台未配置本地文件读写端口，请使用下方文本复制/粘贴互通',
                        key: Key('pro-interchange-file-port-notice'),
                      ),
                    ),
                  SelectableText(
                    result.document,
                    key: const Key('pro-interchange-export'),
                  ),
                  TextField(
                    key: const Key('pro-interchange-input'),
                    controller: input,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: '粘贴工程文本'),
                  ),
                  TextButton(
                    key: const Key('pro-interchange-roundtrip'),
                    onPressed: () => setState(() {
                      _runPreview(
                        input.text.isEmpty ? result.document : input.text,
                      );
                    }),
                    child: const Text('往返预览'),
                  ),
                  Text(message, key: const Key('pro-interchange-result')),
                  if (hasImportPreview)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        importWarnings.isEmpty
                            ? '导入前损失报告：0 条结构告警（未映射的调色/特效/动态字幕在互通中可能损失，不宣称与外部商业软件无损互通）'
                            : '导入前损失报告（${importWarnings.length} 条）：'
                                '${importWarnings.map((w) => '[${w.severity.name}] ${w.code}: ${w.message}').join('；')}',
                        key: const Key('pro-interchange-loss-report'),
                      ),
                    ),
                  ...phase10ProjectArchiveWidgets(c),
                  ...phase12RoundtripWidgets(c),
                  TextButton(
                    key: const Key('pro-interchange-apply'),
                    onPressed: imported == null
                        ? null
                        : () {
                            c.importTimeline(imported!);
                            widget.onClose();
                          },
                    child: const Text('应用导入（可撤销）'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Page-internal review / snapshot rail.
class ProfessionalReviewRail extends StatelessWidget {
  const ProfessionalReviewRail({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final ProfessionalWorkbenchController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Material(
      key: const Key('pro-review-rail'),
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          ListTile(
            title: const Text('审片与快照'),
            trailing: IconButton(
              key: const Key('pro-review-rail-close'),
              tooltip: '关闭审片与快照栏',
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AnimatedBuilder(
              animation: c.session,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('p6-review-body'),
                      decoration: const InputDecoration(labelText: '批注内容'),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) c.addReviewNote(v.trim());
                      },
                    ),
                    OutlinedButton(
                      key: const Key('p6-review-add'),
                      onPressed: () => c.addReviewNote('playhead note'),
                      child: const Text('在当前时间码添加批注'),
                    ),
                    for (final note in c.reviewStore.list())
                      ListTile(
                        key: Key('p6-review-item-${note.id}'),
                        title: Text('${note.timecode} · ${note.body}'),
                        subtitle: Text(note.status.name),
                        trailing: note.status.name == 'open'
                            ? TextButton(
                                key: Key('p6-review-resolve-${note.id}'),
                                onPressed: () => c.resolveReviewNote(note.id),
                                child: const Text('解决'),
                              )
                            : null,
                      ),
                    if (c.reviewExportPreview != null)
                      Text(
                        c.reviewExportPreview!,
                        key: const Key('p6-review-markdown'),
                      ),
                    const Divider(),
                    OutlinedButton(
                      key: const Key('p6-snapshot-save'),
                      onPressed: c.saveProjectSnapshot,
                      child: const Text('保存工程快照'),
                    ),
                    OutlinedButton(
                      key: const Key('p6-snapshot-diff'),
                      onPressed: c.diffCurrentAgainstSnapshot,
                      child: const Text('查看结构化 Diff'),
                    ),
                    ...phase13SnapshotRecoveryWidgets(c),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
