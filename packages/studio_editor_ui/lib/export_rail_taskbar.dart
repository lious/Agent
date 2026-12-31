/// Page-internal export right rail + phase-1 task bar (render queue only).
/// Replaces the centered export/queue modal for product chrome.
/// Web-safe: no dart:io. Caption burn switch is UI-only honesty this slice.
/// Full-App i18n Slice 3: 5 locales + RTL + M47 dynamic skinning.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'background_task_center_panel.dart';
import 'background_task_pipeline_panel.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';

import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

const WorkbenchOpsCatalog _opsCatalog = WorkbenchOpsCatalog();

final RegExp _savedProjectStoragePattern = RegExp(
  r'^队列持久化：已保存工程（(.+)）；重开后未完成任务恢复为「中断」$',
);

String _localizeStorageNotice(StudioUiLocale locale, String notice) {
  if (locale == StudioUiLocale.zhHans) return notice;
  final fixedKey = WorkbenchOpsCatalog.fixedTextKeys[notice];
  if (fixedKey != null) {
    return _opsCatalog.text(locale, fixedKey);
  }
  final m = _savedProjectStoragePattern.firstMatch(notice);
  if (m != null) {
    return _opsCatalog.text(locale, WorkbenchOpsKey.exportStorageSavedProject, {
      'path': m.group(1)!,
    });
  }
  return notice;
}

String _localizeRenderJobStatus(
  StudioUiLocale locale,
  exchange.RenderJobStatus status,
) {
  if (locale == StudioUiLocale.zhHans) return status.name;
  final key = switch (status) {
    exchange.RenderJobStatus.queued => WorkbenchOpsKey.exportStatusQueued,
    exchange.RenderJobStatus.running => WorkbenchOpsKey.exportStatusRunning,
    exchange.RenderJobStatus.paused => WorkbenchOpsKey.exportStatusPaused,
    exchange.RenderJobStatus.completed => WorkbenchOpsKey.exportStatusCompleted,
    exchange.RenderJobStatus.failed => WorkbenchOpsKey.exportStatusFailed,
    exchange.RenderJobStatus.cancelled => WorkbenchOpsKey.exportStatusCancelled,
  };
  return _opsCatalog.text(locale, key);
}

String _localizeReviewStatus(StudioUiLocale locale, String statusName) {
  if (locale == StudioUiLocale.zhHans) return statusName;
  return switch (statusName) {
    'open' => _opsCatalog.text(locale, WorkbenchOpsKey.reviewStatusOpen),
    'resolved' => _opsCatalog.text(
      locale,
      WorkbenchOpsKey.reviewStatusResolved,
    ),
    _ => statusName,
  };
}

String _formatLocalizedTaskBarPillSummary(
  StudioUiLocale locale,
  TaskCenterSummary summary,
) {
  if (locale == StudioUiLocale.zhHans) {
    return formatTaskBarPillSummary(summary);
  }
  final parts = <String>[
    _opsCatalog.text(locale, WorkbenchOpsKey.taskTitle),
  ];
  if (summary.runningCount > 0) {
    parts.add(
      _opsCatalog.text(locale, WorkbenchOpsKey.taskPillRunning, {
        'count': summary.runningCount,
      }),
    );
  }
  if (summary.queuedCount > 0) {
    parts.add(
      _opsCatalog.text(locale, WorkbenchOpsKey.taskPillQueued, {
        'count': summary.queuedCount,
      }),
    );
  }
  if (summary.isPlaybackPaused) {
    parts.add(
      _opsCatalog.text(locale, WorkbenchOpsKey.taskPillPlaybackPaused),
    );
  } else if (summary.isManuallyPaused) {
    parts.add(_opsCatalog.text(locale, WorkbenchOpsKey.taskPillPaused));
  }
  if (summary.staleExportCount > 0) {
    parts.add(
      _opsCatalog.text(locale, WorkbenchOpsKey.taskPillStale, {
        'count': summary.staleExportCount,
      }),
    );
  }
  if (summary.failedCount > 0) {
    parts.add(
      _opsCatalog.text(locale, WorkbenchOpsKey.taskPillFailed, {
        'count': summary.failedCount,
      }),
    );
  }
  if (summary.runningCount > 0 || summary.queuedCount > 0) {
    parts.add('${summary.overallProgressPercent}%');
  } else if (summary.totalCount > 0) {
    parts.add(
      _opsCatalog.text(locale, WorkbenchOpsKey.taskPillTotal, {
        'count': summary.totalCount,
      }),
    );
  }
  return parts.join(' · ');
}

Widget _buildLtrSpanText({
  Key? key,
  required StudioUiLocale locale,
  required bool isRtl,
  required WorkbenchOpsKey msgKey,
  Map<String, Object> args = const {},
  Set<String> ltrArgs = const {},
  TextStyle? style,
}) {
  if (!isRtl || ltrArgs.isEmpty || locale == StudioUiLocale.zhHans) {
    return Text(
      _opsCatalog.text(locale, msgKey, args),
      key: key,
      style: style,
    );
  }
  final segs = _opsCatalog.segments(locale, msgKey, args);
  return Text.rich(
    TextSpan(
      style: style,
      children: [
        for (final seg in segs)
          if (seg.argName != null && ltrArgs.contains(seg.argName))
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(seg.text, style: style),
              ),
            )
          else
            TextSpan(text: seg.text),
      ],
    ),
    key: key,
  );
}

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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        final cacheHitLabel = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportCacheHit,
        );
        final newEncodeLabel = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportNewEncode,
        );
        final needsRealEncodeLabel = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportNeedsRealEncode,
        );
        final interruptedLabel = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportInterrupted,
        );
        final staleSuffix = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportStaleSuffix,
        );
        final resultNote = c.jobResults.values.isEmpty
            ? ''
            : c.jobResults.entries
                  .map(
                    (e) =>
                        '${e.key}: ${e.value.cacheHit ? cacheHitLabel : newEncodeLabel} → ${e.value.outputPath}',
                  )
                  .join('\n');
        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: Column(
              key: const Key('pro-export-rail-queue-core'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _b6Live(
                  Text(
                    _localizeStorageNotice(locale, c.renderQueueStorageNotice),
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
                          child: _buildLtrSpanText(
                            locale: locale,
                            isRtl: isRtl,
                            msgKey: WorkbenchOpsKey.exportEnqueuePreset,
                            args: {'preset': preset.id.name},
                            ltrArgs: const {'preset'},
                          ),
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
                        child: Text(
                          _opsCatalog.text(
                            locale,
                            WorkbenchOpsKey.exportRunQueue,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                for (final job in c.visibleQueueJobs)
                  Material(
                    key: Key('pro-queue-job-${job.id}'),
                    color: Color(palette.surfaceRaised),
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      side: BorderSide(color: Color(palette.hairline)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _b6Live(
                            isRtl
                                ? Text.rich(
                                    TextSpan(
                                      style: c.session.staleExportJobIds
                                              .contains(job.id)
                                          ? TextStyle(
                                              color: Color(palette.statusWarn),
                                            )
                                          : null,
                                      children: [
                                        WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.baseline,
                                          baseline: TextBaseline.alphabetic,
                                          child: Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              job.outputName,
                                              style: c.session.staleExportJobIds
                                                      .contains(job.id)
                                                  ? TextStyle(
                                                      color: Color(
                                                        palette.statusWarn,
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                        ),
                                        TextSpan(
                                          text:
                                              ' · ${c.isJobInterrupted(job.id) ? interruptedLabel : _localizeRenderJobStatus(locale, job.status)} · ',
                                        ),
                                        WidgetSpan(
                                          alignment:
                                              PlaceholderAlignment.baseline,
                                          baseline: TextBaseline.alphabetic,
                                          child: Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              '${(job.progress * 100).round()}%',
                                              style: c.session.staleExportJobIds
                                                      .contains(job.id)
                                                  ? TextStyle(
                                                      color: Color(
                                                        palette.statusWarn,
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                        ),
                                        TextSpan(
                                          text:
                                              ' · ${c.jobResults[job.id]?.cacheHit == true || c.jobCache[job.id]?.isFullHit == true ? cacheHitLabel : needsRealEncodeLabel}'
                                              '${c.session.staleExportJobIds.contains(job.id) ? staleSuffix : ''}',
                                        ),
                                      ],
                                    ),
                                    key: c.session.staleExportJobIds
                                            .contains(job.id)
                                        ? Key('pro-queue-job-stale-${job.id}')
                                        : Key('pro-queue-job-label-${job.id}'),
                                  )
                                : Text(
                                    '${job.outputName} · ${c.isJobInterrupted(job.id) ? interruptedLabel : _localizeRenderJobStatus(locale, job.status)} · ${_opsCatalog.text(locale, WorkbenchOpsKey.exportProgress, {'percent': (job.progress * 100).round()})}'
                                    ' · ${c.jobResults[job.id]?.cacheHit == true || c.jobCache[job.id]?.isFullHit == true ? cacheHitLabel : needsRealEncodeLabel}'
                                    '${c.session.staleExportJobIds.contains(job.id) ? staleSuffix : ''}',
                                    key: c.session.staleExportJobIds
                                            .contains(job.id)
                                        ? Key('pro-queue-job-stale-${job.id}')
                                        : Key('pro-queue-job-label-${job.id}'),
                                    style: c.session.staleExportJobIds
                                            .contains(job.id)
                                        ? TextStyle(
                                            color: Color(palette.statusWarn),
                                          )
                                        : null,
                                  ),
                          ),
                          if (c.session.staleExportJobIds.contains(job.id))
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Semantics(
                                button: true,
                                label: _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.exportReenqueueSemantics,
                                  {'outputName': job.outputName},
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: EditingBayTokens.minTouch,
                                    minHeight: EditingBayTokens.minTouch,
                                  ),
                                  child: TextButton(
                                    key: Key(
                                      'pro-queue-job-reenqueue-${job.id}',
                                    ),
                                    onPressed: () {
                                      c.reEnqueueStaleExport(job.id);
                                      onChanged();
                                    },
                                    child: Text(
                                      _opsCatalog.text(
                                        locale,
                                        WorkbenchOpsKey.exportReenqueue,
                                      ),
                                      style: TextStyle(
                                        color: Color(palette.statusWarn),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (c.jobResults[job.id] != null)
                            _buildLtrSpanText(
                              key: Key('pro-queue-output-${job.id}'),
                              locale: locale,
                              isRtl: isRtl,
                              msgKey: WorkbenchOpsKey.exportOutputPath,
                              args: {'path': c.jobResults[job.id]!.outputPath},
                              ltrArgs: const {'path'},
                            ),
                          if (job.errorMessage != null)
                            Text(
                              _opsCatalog.text(
                                locale,
                                WorkbenchOpsKey.exportError,
                                {'error': job.errorMessage!},
                              ),
                            ),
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
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportActionStart,
                                    ),
                                  ),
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
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportActionPause,
                                    ),
                                  ),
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
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportActionResume,
                                    ),
                                  ),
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
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportActionCancel,
                                    ),
                                  ),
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
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportActionRetry,
                                    ),
                                  ),
                                ),
                              ),
                              if (c.isJobInterrupted(job.id) ||
                                  job.status ==
                                      exchange.RenderJobStatus.failed ||
                                  job.status ==
                                      exchange.RenderJobStatus.cancelled)
                                _b6MergedButton(
                                  enabled: true,
                                  selected: false,
                                  child: TextButton(
                                    key: Key('pro-queue-job-clear-${job.id}'),
                                    onPressed: () async {
                                      await c.clearRenderJob(job.id);
                                      onChanged();
                                    },
                                    child: Text(
                                      _opsCatalog.text(
                                        locale,
                                        WorkbenchOpsKey.exportActionClear,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (resultNote.isNotEmpty)
                  _b6Live(
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        resultNote,
                        key: const Key('pro-queue-results'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        final sectionTitleStyle = Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Color(palette.textPrimary));
        final unmarked = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportUnmarked,
        );

        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: Material(
                key: const Key('pro-export-rail'),
                clipBehavior: Clip.antiAlias,
                color: Color(palette.surface),
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        _opsCatalog.text(locale, WorkbenchOpsKey.exportTitle),
                        style: TextStyle(color: Color(palette.textPrimary)),
                      ),
                      subtitle: Text(
                        _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.exportSubtitle,
                        ),
                        style: TextStyle(color: Color(palette.textSecondary)),
                      ),
                      trailing: IconButton(
                        key: const Key('pro-export-rail-close'),
                        tooltip: _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.exportCloseTooltip,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        icon: const Icon(Icons.close),
                        onPressed: onClose,
                      ),
                    ),
                    Divider(height: 1, color: Color(palette.hairline)),
                    Expanded(
                      child: AnimatedBuilder(
                        animation: controller.session,
                        builder: (context, _) => SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.exportSectionPresets,
                                ),
                                style: sectionTitleStyle,
                              ),
                              const SizedBox(height: 4),
                              ProfessionalRenderQueueCore(
                                controller: controller,
                                onChanged: onChanged,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.exportSectionRange,
                                ),
                                style: sectionTitleStyle,
                              ),
                              const SizedBox(height: 4),
                              SegmentedButton<bool>(
                                key: const Key('pro-export-range'),
                                segments: [
                                  ButtonSegment(
                                    value: true,
                                    label: Text(
                                      _opsCatalog.text(
                                        locale,
                                        WorkbenchOpsKey.exportRangeWhole,
                                      ),
                                    ),
                                  ),
                                  ButtonSegment(
                                    value: false,
                                    label: Text(
                                      _opsCatalog.text(
                                        locale,
                                        WorkbenchOpsKey.exportRangeInOut,
                                      ),
                                    ),
                                  ),
                                ],
                                selected: {
                                  controller.session.exportRangeWholeSequence,
                                },
                                onSelectionChanged: (next) {
                                  controller.session.exportRangeWholeSequence =
                                      next.first;
                                  onChanged();
                                },
                              ),
                              if (!controller.session.exportRangeWholeSequence)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: _buildLtrSpanText(
                                    key: const Key('pro-export-range-marks'),
                                    locale: locale,
                                    isRtl: isRtl,
                                    msgKey: WorkbenchOpsKey.exportRangeMarks,
                                    args: {
                                      'inMark':
                                          controller.session.inPointUs ??
                                          unmarked,
                                      'outMark':
                                          controller.session.outPointUs ??
                                          unmarked,
                                    },
                                    ltrArgs: const {'inMark', 'outMark'},
                                  ),
                                ),
                              const SizedBox(height: 12),
                              Text(
                                _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.exportSectionCaptionBurn,
                                ),
                                style: sectionTitleStyle,
                              ),
                              SwitchListTile(
                                key: const Key('pro-export-caption-burn'),
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.exportCaptionBurnTitle,
                                  ),
                                  style: TextStyle(
                                    color: Color(palette.textPrimary),
                                  ),
                                ),
                                subtitle: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.exportCaptionBurnSubtitle,
                                  ),
                                  style: TextStyle(
                                    color: Color(palette.textSecondary),
                                  ),
                                ),
                                value: controller.session.captionBurnEnabled,
                                onChanged: (v) {
                                  controller.session.captionBurnEnabled = v;
                                  onChanged();
                                },
                              ),
                              if (controller.session.exportCaptionsHaveMotion &&
                                  !controller.session.captionBurnExecutionWired)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Chip(
                                    key: const Key(
                                      'pro-export-burn-motion-note',
                                    ),
                                    avatar: const Icon(
                                      Icons.info_outline,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _opsCatalog.text(
                                        locale,
                                        WorkbenchOpsKey
                                            .exportCaptionBurnNoMotion,
                                      ),
                                    ),
                                  ),
                                ),
                              if (controller.session.captionBurnEnabled) ...[
                                if (controller
                                        .session
                                        .captionBurnWebLibassMissing ||
                                    kIsWeb)
                                  MergeSemantics(
                                    child: _b6Live(
                                      Chip(
                                        key: const Key(
                                          'pro-export-burn-web-fail',
                                        ),
                                        avatar: const Icon(
                                          Icons.block,
                                          size: 16,
                                        ),
                                        label: Text(
                                          _opsCatalog.text(
                                            locale,
                                            WorkbenchOpsKey
                                                .exportCaptionBurnWebRefused,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                else if (!controller
                                    .session
                                    .captionBurnExecutionWired)
                                  MergeSemantics(
                                    child: _b6Live(
                                      Chip(
                                        key: const Key(
                                          'pro-export-burn-unwired',
                                        ),
                                        avatar: const Icon(
                                          Icons.warning_amber_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          _opsCatalog.text(
                                            locale,
                                            WorkbenchOpsKey
                                                .exportCaptionBurnNotWired,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.exportRevisionNotice,
                                ),
                                key: const Key('pro-export-stack-policy'),
                              ),
                              const SizedBox(height: 8),
                              _b6MergedButton(
                                enabled: true,
                                selected: false,
                                child: FilledButton.tonal(
                                  key: const Key('pro-delivery-check-open'),
                                  onPressed: onOpenDelivery,
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportDeliveryCheck,
                                    ),
                                  ),
                                ),
                              ),
                              if (includeDeliveryHost) ...[
                                const SizedBox(height: 12),
                                Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.exportDeliveryCheckHost,
                                  ),
                                  key: const Key(
                                    'pro-delivery-check-host-title',
                                  ),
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
              ),
            ),
          ),
        );
      },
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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: Material(
                key: const Key('pro-delivery-check-panel'),
                clipBehavior: Clip.antiAlias,
                color: Color(palette.surface),
                child: Column(
                  children: [
                    ListTile(
                      leading: IconButton(
                        key: const Key('pro-delivery-check-back'),
                        tooltip: _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.exportDeliveryBackTooltip,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        icon: const Icon(Icons.arrow_back),
                        onPressed: onBackToExport,
                      ),
                      title: Text(
                        _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.exportDeliveryTitle,
                        ),
                        style: TextStyle(color: Color(palette.textPrimary)),
                      ),
                      subtitle: Text(
                        _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.exportDeliveryBackTooltip,
                        ),
                        style: TextStyle(color: Color(palette.textSecondary)),
                      ),
                      trailing: IconButton(
                        key: const Key('pro-delivery-check-close'),
                        tooltip: _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.exportDeliveryCloseTooltip,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        icon: const Icon(Icons.close),
                        onPressed: onClose,
                      ),
                    ),
                    Divider(height: 1, color: Color(palette.hairline)),
                    Expanded(
                      child: AnimatedBuilder(
                        animation: controller.session,
                        builder: (context, _) => SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: professionalDeliveryCheckWidgets(
                              controller,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[controller.session, store]),
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        final jobs = controller.queue.jobs;
        final summary = buildTaskCenterSummary(controller);
        if (summary.totalCount == 0 && !_expanded) {
          return const SizedBox.shrink(key: Key('pro-task-bar-empty'));
        }
        final staleSuffix = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportStaleSuffix,
        );
        final failedSuffix = _opsCatalog.text(
          locale,
          WorkbenchOpsKey.exportTaskBarFailedSuffix,
        );

        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: Column(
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
                              decoration: BoxDecoration(
                                color: Color(palette.surface),
                                border: Border(
                                  top: BorderSide(
                                    color: Color(palette.hairline),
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
                                            minHeight:
                                                EditingBayTokens.minTouch,
                                          ),
                                          child: TextButton(
                                            key: const Key(
                                              'm4-taskbar-tab-summary',
                                            ),
                                            style: TextButton.styleFrom(
                                              backgroundColor:
                                                  !_showPipelineView
                                                      ? Color(palette.accent)
                                                      : Color(
                                                          palette.surfaceRaised,
                                                        ),
                                              foregroundColor:
                                                  !_showPipelineView
                                                      ? Color(palette.onAccent)
                                                      : Color(
                                                          palette.textPrimary,
                                                        ),
                                            ),
                                            onPressed: () => setState(
                                              () => _showPipelineView = false,
                                            ),
                                            child: Text(
                                              _opsCatalog.text(
                                                locale,
                                                WorkbenchOpsKey
                                                    .exportTaskBarSummaryTab,
                                              ),
                                            ),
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
                                            minHeight:
                                                EditingBayTokens.minTouch,
                                          ),
                                          child: TextButton(
                                            key: const Key(
                                              'm4-taskbar-tab-pipeline',
                                            ),
                                            style: TextButton.styleFrom(
                                              backgroundColor: _showPipelineView
                                                  ? Color(palette.accent)
                                                  : Color(
                                                      palette.surfaceRaised,
                                                    ),
                                              foregroundColor: _showPipelineView
                                                  ? Color(palette.onAccent)
                                                  : Color(palette.textPrimary),
                                            ),
                                            onPressed: () => setState(
                                              () => _showPipelineView = true,
                                            ),
                                            child: Text(
                                              _opsCatalog.text(
                                                locale,
                                                WorkbenchOpsKey
                                                    .exportTaskBarPipelineTab,
                                              ),
                                            ),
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
                                onClose: () =>
                                    setState(() => _expanded = false),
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
                    color: Color(palette.surfaceRaised),
                    child: SizedBox(
                      height: EditingBayTokens.minTouch + 4,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            Semantics(
                              button: true,
                              label: _expanded
                                  ? _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey
                                          .exportTaskBarCollapseCenter,
                                    )
                                  : _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.exportTaskBarExpandCenter,
                                    ),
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
                                      _formatLocalizedTaskBarPillSummary(
                                        locale,
                                        summary,
                                      ),
                                      style: TextStyle(
                                        color: summary.failedCount > 0
                                            ? Color(palette.statusError)
                                            : (summary.isPlaybackPaused ||
                                                      summary.staleExportCount >
                                                          0
                                                  ? Color(palette.statusWarn)
                                                  : Color(palette.accent)),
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
                                    child: _buildLtrSpanText(
                                      locale: locale,
                                      isRtl: isRtl,
                                      msgKey: WorkbenchOpsKey
                                          .exportTaskBarExportCount,
                                      args: {'count': jobs.length},
                                      ltrArgs: const {'count'},
                                    ),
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
                                  label: _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.exportReenqueueSemantics,
                                    {'outputName': job.outputName},
                                  ),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: EditingBayTokens.minTouch,
                                      minHeight: EditingBayTokens.minTouch,
                                    ),
                                    child: TextButton(
                                      key: Key(
                                        'pro-task-bar-reenqueue-${job.id}',
                                      ),
                                      onPressed: () {
                                        controller.reEnqueueStaleExport(job.id);
                                      },
                                      child: Text(
                                        _opsCatalog.text(
                                          locale,
                                          WorkbenchOpsKey.exportReenqueue,
                                        ),
                                        style: TextStyle(
                                          color: Color(palette.statusWarn),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: InputChip(
                                  key: Key('pro-task-bar-job-${job.id}'),
                                  label: Text(
                                    '${job.outputName} ${(job.progress * 100).round()}%'
                                    '${controller.session.staleExportJobIds.contains(job.id) ? staleSuffix : ""}'
                                    '${job.status.name == "failed" ? failedSuffix : ""}',
                                    style:
                                        controller.session.staleExportJobIds
                                            .contains(job.id)
                                        ? TextStyle(
                                            color: Color(palette.statusWarn),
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
              ),
            ),
          ),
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

typedef _InterchangeMessageRecord = ({
  WorkbenchOpsKey key,
  Map<String, Object> args,
  Set<String> ltrArgs,
});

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
  _InterchangeMessageRecord? _messageRecord;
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
      _messageRecord = (
        key: WorkbenchOpsKey.interchangeImportPreviewSummary,
        args: {
          'tracks': r.timeline?.tracks.length ?? 0,
          'warnings': r.warnings.length,
        },
        ltrArgs: const {'tracks', 'warnings'},
      );
    } catch (e) {
      imported = null;
      importWarnings = const [];
      hasImportPreview = false;
      _messageRecord = (
        key: WorkbenchOpsKey.interchangeParseFailed,
        args: {'error': '$e'},
        ltrArgs: const <String>{},
      );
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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    final result = c.exportProject(format);
    final saver = widget.interchangeFileSaver;
    final opener = widget.interchangeFileOpener;
    final missingFilePort = saver == null || opener == null;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        final msgRec = _messageRecord;

        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: Material(
                key: const Key('pro-interchange-rail'),
                color: Color(palette.surface),
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.interchangeTitle,
                        ),
                        style: TextStyle(color: Color(palette.textPrimary)),
                      ),
                      trailing: IconButton(
                        key: const Key('pro-interchange-rail-close'),
                        tooltip: _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.interchangeCloseTooltip,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        icon: const Icon(Icons.close),
                        onPressed: widget.onClose,
                      ),
                    ),
                    Divider(height: 1, color: Color(palette.hairline)),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _opsCatalog.text(
                                locale,
                                WorkbenchOpsKey.interchangeSubtitle,
                              ),
                            ),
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
                                              c.session.boundDraftId ??
                                              'workbench';
                                          final savedPath = await saver(
                                            suggestedFileName:
                                                '$draftId.${_extForFormat(format)}',
                                            content: result.document,
                                          );
                                          if (!mounted) return;
                                          setState(() {
                                            _messageRecord = savedPath == null
                                                ? (
                                                    key: WorkbenchOpsKey
                                                        .interchangeSaveCancelled,
                                                    args: const {},
                                                    ltrArgs: const <String>{},
                                                  )
                                                : (
                                                    key: WorkbenchOpsKey
                                                        .interchangeSavedFile,
                                                    args: {'path': savedPath},
                                                    ltrArgs: const {'path'},
                                                  );
                                          });
                                        },
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.interchangeSaveFile,
                                    ),
                                  ),
                                ),
                                OutlinedButton(
                                  key: const Key('pro-interchange-open-file'),
                                  onPressed: opener == null
                                      ? null
                                      : () async {
                                          final opened = await opener(
                                            allowedExtensions:
                                                _extensionsForFormat(format),
                                          );
                                          if (!mounted || opened == null) {
                                            return;
                                          }
                                          input.text = opened;
                                          setState(() {
                                            _runPreview(opened);
                                          });
                                        },
                                  child: Text(
                                    _opsCatalog.text(
                                      locale,
                                      WorkbenchOpsKey.interchangeOpenFile,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (missingFilePort)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 4,
                                ),
                                child: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.interchangeMissingFilePort,
                                  ),
                                  key: const Key(
                                    'pro-interchange-file-port-notice',
                                  ),
                                ),
                              ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: SelectableText(
                                result.document,
                                key: const Key('pro-interchange-export'),
                              ),
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: TextField(
                                key: const Key('pro-interchange-input'),
                                controller: input,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  labelText: _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.interchangePasteLabel,
                                  ),
                                ),
                              ),
                            ),
                            TextButton(
                              key: const Key('pro-interchange-roundtrip'),
                              onPressed: () => setState(() {
                                _runPreview(
                                  input.text.isEmpty
                                      ? result.document
                                      : input.text,
                                );
                              }),
                              child: Text(
                                _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.interchangeRoundtripPreview,
                                ),
                              ),
                            ),
                            if (msgRec == null)
                              const Text(
                                '',
                                key: Key('pro-interchange-result'),
                              )
                            else
                              _buildLtrSpanText(
                                key: const Key('pro-interchange-result'),
                                locale: locale,
                                isRtl: isRtl,
                                msgKey: msgRec.key,
                                args: msgRec.args,
                                ltrArgs: msgRec.ltrArgs,
                              ),
                            if (hasImportPreview)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Text(
                                  importWarnings.isEmpty
                                      ? _opsCatalog.text(
                                          locale,
                                          WorkbenchOpsKey
                                              .interchangeLossReportZero,
                                        )
                                      : '${_opsCatalog.text(locale, WorkbenchOpsKey.interchangeLossReportCount, {'count': importWarnings.length})}'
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
                              child: Text(
                                _opsCatalog.text(
                                  locale,
                                  WorkbenchOpsKey.interchangeApplyImport,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final isRtl = direction == TextDirection.rtl;
        return Directionality(
          textDirection: direction,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: Color(palette.textPrimary)),
            child: IconTheme.merge(
              data: IconThemeData(color: Color(palette.textPrimary)),
              child: Material(
                key: const Key('pro-review-rail'),
                color: Color(palette.surface),
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        _opsCatalog.text(locale, WorkbenchOpsKey.reviewTitle),
                        style: TextStyle(color: Color(palette.textPrimary)),
                      ),
                      trailing: IconButton(
                        key: const Key('pro-review-rail-close'),
                        tooltip: _opsCatalog.text(
                          locale,
                          WorkbenchOpsKey.reviewCloseTooltip,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        icon: const Icon(Icons.close),
                        onPressed: onClose,
                      ),
                    ),
                    Divider(height: 1, color: Color(palette.hairline)),
                    Expanded(
                      child: AnimatedBuilder(
                        animation: c.session,
                        builder: (context, _) => SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                key: const Key('p6-review-input'),
                                decoration: InputDecoration(
                                  labelText: _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.reviewNoteInputLabel,
                                  ),
                                ),
                                onSubmitted: (v) {
                                  if (v.trim().isNotEmpty) {
                                    c.addReviewNote(v.trim());
                                  }
                                },
                              ),
                              OutlinedButton(
                                key: const Key('p6-review-add'),
                                onPressed: () =>
                                    c.addReviewNote('playhead note'),
                                child: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.reviewAddNoteAtTimecode,
                                  ),
                                ),
                              ),
                              for (final note in c.reviewStore.list())
                                ListTile(
                                  key: Key('p6-review-item-${note.id}'),
                                  title: isRtl
                                      ? Text.rich(
                                          TextSpan(
                                            children: [
                                              WidgetSpan(
                                                alignment: PlaceholderAlignment
                                                    .baseline,
                                                baseline:
                                                    TextBaseline.alphabetic,
                                                child: Directionality(
                                                  textDirection:
                                                      TextDirection.ltr,
                                                  child: Text(note.timecode),
                                                ),
                                              ),
                                              TextSpan(
                                                text: ' · ${note.body}',
                                              ),
                                            ],
                                          ),
                                        )
                                      : Text('${note.timecode} · ${note.body}'),
                                  subtitle: Text(
                                    _localizeReviewStatus(
                                      locale,
                                      note.status.name,
                                    ),
                                    style: TextStyle(
                                      color: Color(palette.textSecondary),
                                    ),
                                  ),
                                  trailing: note.status.name == 'open'
                                      ? TextButton(
                                          key: Key(
                                            'p6-review-resolve-${note.id}',
                                          ),
                                          onPressed: () =>
                                              c.resolveReviewNote(note.id),
                                          child: Text(
                                            _opsCatalog.text(
                                              locale,
                                              WorkbenchOpsKey.reviewResolve,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              if (c.reviewExportPreview != null)
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    c.reviewExportPreview!,
                                    key: const Key('p6-review-markdown'),
                                  ),
                                ),
                              Divider(color: Color(palette.hairline)),
                              OutlinedButton(
                                key: const Key('p6-snapshot-save'),
                                onPressed: c.saveProjectSnapshot,
                                child: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.reviewSaveSnapshot,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                key: const Key('p6-snapshot-diff'),
                                onPressed: c.diffCurrentAgainstSnapshot,
                                child: Text(
                                  _opsCatalog.text(
                                    locale,
                                    WorkbenchOpsKey.reviewViewStructuredDiff,
                                  ),
                                ),
                              ),
                              ...phase13SnapshotRecoveryWidgets(c),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
