/// Slice X2 / X17 / X34: CapCut-style inline cross-device session & project
/// handoff wizard. Combines XD10 same-session compute scheduling status, P1-P3
/// portable path migration & offline media relink, and P4 streaming project
/// archive/verify. Pure Flutter Web-safe; uses EditingBayTokens; zero dialogs
/// or wall-clock timers; permanently displays non-dismissible honesty locks.
library;

import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';

/// Transactional handle returned by [UnpackedArchiveAdopter] so host storage
/// can stage unpacked bundle assets into the active draft root and either
/// commit or byte-for-byte rollback if project restoration fails or becomes stale.
final class UnpackedArchiveAdoptTransaction {
  const UnpackedArchiveAdoptTransaction({
    required this.projectRoot,
    required this.commit,
    required this.rollback,
  });

  final String projectRoot;
  final Future<void> Function() commit;
  final Future<void> Function() rollback;
}

typedef UnpackedArchiveAdopter =
    Future<UnpackedArchiveAdoptTransaction> Function({
      required String unpackedDirectory,
      required String targetProjectRoot,
    });

/// Three progressive steps of the CapCut-style cross-device handoff wizard.
enum CrossDeviceHandoffStep {
  compute('1. 同会话算力', Icons.hub_outlined),
  relink('2. 路径与重连', Icons.link_outlined),
  archive('3. 归档与校验', Icons.inventory_2_outlined);

  const CrossDeviceHandoffStep(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Pure Flutter Web-safe inline wizard for XD10 compute scheduling status +
/// P1-P3 portable path/relink + P4 streaming archive handoff.
class CrossDeviceProjectHandoffPanel extends StatefulWidget {
  const CrossDeviceProjectHandoffPanel({
    super.key,
    required this.session,
    this.computeSchedule,
    this.computeDiagnostics,
    this.onRefreshComputeSchedule,
    this.mediaProbe,
    this.listDirectoryFiles,
    this.archivePort,
    this.defaultArchivePath,
    this.defaultUnpackDirectory,
    this.onUnpacked,
    this.adoptUnpackedArchive,
    this.onSummaryCopied,
    this.initialStep = CrossDeviceHandoffStep.compute,
  });

  static const panelKey = Key('cross-device-project-handoff-panel');
  static const readinessBannerKey = Key('cross-device-handoff-readiness');
  static const refreshKey = Key('cross-device-handoff-refresh');
  static const applyUnpackedButtonKey = Key('x5-apply-unpacked-project-button');
  static const dismissUnpackedButtonKey = Key(
    'x5-dismiss-unpacked-project-button',
  );
  static const applyUnpackedSuccessKey = Key('x5-apply-unpacked-success');
  static const applyUnpackedErrorKey = Key('x5-apply-unpacked-error');
  static const jumpToRelinkButtonKey = Key('x5-jump-to-relink-button');
  static const statusBadgeKey = Key('cross-device-handoff-status-badge');
  static const quickJumpKey = Key('cross-device-handoff-quick-jump');
  static const copySummaryKey = Key('cross-device-handoff-copy-summary');
  static const copiedBadgeKey = Key('cross-device-handoff-copied-badge');

  static Key stepTabKey(CrossDeviceHandoffStep step) =>
      Key('cross-device-handoff-tab-${step.name}');

  static Key stepCardKey(CrossDeviceHandoffStep step) =>
      Key('cross-device-handoff-card-${step.name}');

  /// Non-dismissible honesty locks required across all cross-device surfaces.
  static const List<String> honestyLocks = <String>[
    'directRtcAvailable == false（直连 RTC 受托管网络策略不可用）',
    'sixPlatformVerified == false（仅云端 Linux 口径，非六端/真机验收）',
    'previewExportConsistent == false（预览与导出整体尚未一致）',
  ];

  /// Six structured permanent honesty locks driving deterministic summaries.
  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  /// Pure deterministic plain-text diagnostic summary (zero wall-clock).
  static String buildDeterministicHandoffSummary({
    required CrossDeviceHandoffStep activeStep,
    required ComputeSessionScheduleSnapshot schedule,
    required int offlineMediaCount,
    required int offlineCaptionCount,
    required int missingFontCount,
    required bool hasArchivePort,
    required bool hasPendingUnpacked,
  }) {
    final buffer = StringBuffer()
      ..writeln('CrossDeviceProjectHandoffSummary')
      ..writeln('activeStep=${activeStep.name}')
      ..writeln('localRole=${schedule.localRole.name}')
      ..writeln('connectedPeerCount=${schedule.connectedPeerCount}')
      ..writeln('offlineMediaCount=$offlineMediaCount')
      ..writeln('offlineCaptionCount=$offlineCaptionCount')
      ..writeln('missingFontCount=$missingFontCount')
      ..writeln('hasArchivePort=$hasArchivePort')
      ..writeln('hasPendingUnpacked=$hasPendingUnpacked');
    for (var i = 0; i < permanentHonestyLocks.length; i++) {
      if (i < permanentHonestyLocks.length - 1) {
        buffer.writeln(permanentHonestyLocks[i]);
      } else {
        buffer.write(permanentHonestyLocks[i]);
      }
    }
    return buffer.toString();
  }

  final DesktopWorkbenchSession session;
  final ComputeSessionScheduleSnapshot? computeSchedule;
  final ComputeSessionDiagnosticsSnapshot? computeDiagnostics;
  final VoidCallback? onRefreshComputeSchedule;
  final MediaProbe? mediaProbe;
  final DirectoryFileLister? listDirectoryFiles;
  final WorkbenchArchivePort? archivePort;
  final String? defaultArchivePath;
  final String? defaultUnpackDirectory;
  final void Function(WorkbenchArchiveUiOutcome outcome)? onUnpacked;
  final UnpackedArchiveAdopter? adoptUnpackedArchive;
  final VoidCallback? onSummaryCopied;
  final CrossDeviceHandoffStep initialStep;

  @override
  State<CrossDeviceProjectHandoffPanel> createState() =>
      _CrossDeviceProjectHandoffPanelState();
}

class _CrossDeviceProjectHandoffPanelState
    extends State<CrossDeviceProjectHandoffPanel> {
  late CrossDeviceHandoffStep _activeStep = widget.initialStep;
  WorkbenchArchiveUiOutcome? _pendingUnpackedOutcome;
  String? _lastAppliedSummary;
  String? _applyUnpackedError;
  bool _applyingUnpacked = false;
  bool _copiedSummary = false;
  String? _activeAdoptJobId;
  int _adoptSequence = 0;

  void _cancelActiveAdoptJobFor(DesktopWorkbenchSession session) {
    final jobId = _activeAdoptJobId;
    if (jobId == null) return;
    _activeAdoptJobId = null;
    final status = session.backgroundScheduler.job(jobId)?.status;
    if (status != null && status.isActive) {
      session.professional.backgroundCoordinator.cancel(jobId);
    }
  }

  @override
  void dispose() {
    _cancelActiveAdoptJobFor(widget.session);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CrossDeviceProjectHandoffPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _cancelActiveAdoptJobFor(oldWidget.session);
    }
    if (oldWidget.computeSchedule != widget.computeSchedule ||
        oldWidget.computeDiagnostics != widget.computeDiagnostics ||
        oldWidget.archivePort != widget.archivePort ||
        oldWidget.session != widget.session) {
      _copiedSummary = false;
    }
  }

  void _selectStep(CrossDeviceHandoffStep step) {
    setState(() {
      _activeStep = step;
      _copiedSummary = false;
    });
  }

  void _handleRefreshTap() {
    if (_copiedSummary) {
      setState(() => _copiedSummary = false);
    }
    widget.onRefreshComputeSchedule?.call();
  }

  Future<void> _copyDeterministicSummary({
    required ComputeSessionScheduleSnapshot schedule,
    required int offlineMediaCount,
    required int offlineCaptionCount,
    required int missingFontCount,
  }) async {
    final text =
        CrossDeviceProjectHandoffPanel.buildDeterministicHandoffSummary(
          activeStep: _activeStep,
          schedule: schedule,
          offlineMediaCount: offlineMediaCount,
          offlineCaptionCount: offlineCaptionCount,
          missingFontCount: missingFontCount,
          hasArchivePort: widget.archivePort != null,
          hasPendingUnpacked: _pendingUnpackedOutcome != null,
        );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedSummary = true);
    widget.onSummaryCopied?.call();
  }

  void _handleArchiveUnpacked(WorkbenchArchiveUiOutcome outcome) {
    widget.onUnpacked?.call(outcome);
    if (!mounted) return;
    if (outcome.ok && outcome.projectJson != null) {
      setState(() {
        _pendingUnpackedOutcome = outcome;
        _lastAppliedSummary = null;
        _applyUnpackedError = null;
      });
    }
  }

  void _dismissPendingUnpacked() {
    _cancelActiveAdoptJobFor(widget.session);
    setState(() {
      _pendingUnpackedOutcome = null;
      _applyUnpackedError = null;
      _copiedSummary = false;
    });
  }

  Future<void> _applyPendingUnpacked() async {
    if (_applyingUnpacked) return;
    final pending = _pendingUnpackedOutcome;
    final projectJson = pending?.projectJson;
    if (pending == null || projectJson == null) return;

    final profController = widget.session.professional;
    final startDraftId = widget.session.boundDraftId;
    final startGeneration = widget.session.projectGeneration;
    final previousRoot = widget.session.projectRoot;
    final previousRootTrimmed = previousRoot?.trim();
    final unpackedRoot = pending.outputPath?.trim();
    final previousBlockMigration =
        profController.isUnsavedQueueMigrationBlocked;
    final shouldAdopt =
        widget.adoptUnpackedArchive != null &&
        previousRootTrimmed != null &&
        previousRootTrimmed.isNotEmpty &&
        unpackedRoot != null &&
        unpackedRoot.isNotEmpty &&
        unpackedRoot != previousRootTrimmed;

    UnpackedArchiveAdoptTransaction? tx;
    String? effectiveRoot = unpackedRoot;
    var adoptedIntoDraftRoot = false;
    var queuePersistSuspended = false;
    var flushPersistAfterResume = false;

    bool isStale() =>
        !mounted ||
        widget.session.boundDraftId != startDraftId ||
        widget.session.projectGeneration != startGeneration ||
        widget.session.projectRoot?.trim() != previousRootTrimmed ||
        !identical(_pendingUnpackedOutcome, pending);

    String? adoptJobId;
    Future<UnpackedArchiveAdoptTransaction?>? inFlightAdoptFuture;
    Future<void>? rollbackFuture;
    Future<void> rollbackOnce(UnpackedArchiveAdoptTransaction target) =>
        rollbackFuture ??= target.rollback();

    try {
      if (shouldAdopt) {
        setState(() {
          _applyingUnpacked = true;
          _copiedSummary = false;
            _applyUnpackedError = null;
        });
        widget.session.ensureBackgroundSchedulerReady();

        bool isCanceledOrStale() =>
            isStale() ||
            isBackgroundJobCanceledOrStale(
              widget.session,
              adoptJobId,
              startDraftId: startDraftId,
              startGeneration: startGeneration,
            );

        void cancelIfActive() {
          final id = adoptJobId;
          if (id == null) return;
          if (widget.session.backgroundScheduler.job(id)?.status.isActive ==
              true) {
            widget.session.professional.backgroundCoordinator.cancel(id);
          }
        }

        final nowUtc = widget.session.backgroundSchedulerClock().toUtc();
        try {
          tx = await widget.session.professional.backgroundCoordinator
              .runScheduled<UnpackedArchiveAdoptTransaction>(
                BackgroundMediaJobRequest(
                  fingerprint:
                      'archive:adopt:${nowUtc.microsecondsSinceEpoch}:${++_adoptSequence}',
                  priority: MediaJobPriority.playheadDirtyPrerender,
                  kind: BackgroundTaskKind.projectArchive,
                  userInitiated: true,
                  writeLocks: const {'archive:write'},
                  estimatedBytes: 1024 * 1024,
                  projectId: (startDraftId != null && startDraftId.isNotEmpty)
                      ? startDraftId
                      : null,
                  generation: startGeneration,
                  createdAt: nowUtc,
                  metadata: const {
                    'operation': 'adopt_unpacked_archive',
                    'titleZh': '收纳解包归档到工程目录',
                  },
                ),
                (context) async {
                  adoptJobId = context.job.jobId;
                  _activeAdoptJobId = adoptJobId;

                  if (inFlightAdoptFuture == null &&
                      (isTrueBackgroundTaskCancelReason(
                            context.cancellationToken.reason,
                          ) ||
                          isCanceledOrStale())) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'ARCHIVE_ADOPT_CANCELLED',
                    );
                  }
                  if (inFlightAdoptFuture != null) {
                    context.reportIndeterminateProgress(
                      stage: 'adopting_unpacked_archive',
                    );
                  }

                  inFlightAdoptFuture ??= () async {
                    if (!queuePersistSuspended) {
                      queuePersistSuspended = true;
                      await profController.suspendRenderQueuePersistence();
                    }
                    if (isTrueBackgroundTaskCancelReason(
                          context.cancellationToken.reason,
                        ) ||
                        isCanceledOrStale()) {
                      return null;
                    }
                    context.reportIndeterminateProgress(
                      stage: 'adopting_unpacked_archive',
                    );
                    return widget.adoptUnpackedArchive!(
                      unpackedDirectory: unpackedRoot,
                      targetProjectRoot: previousRootTrimmed,
                    );
                  }();

                  final adoptedTx = await inFlightAdoptFuture!;
                  if (adoptedTx == null ||
                      isTrueBackgroundTaskCancelReason(
                        context.cancellationToken.reason,
                      ) ||
                      isCanceledOrStale()) {
                    if (adoptedTx != null) {
                      await rollbackOnce(adoptedTx);
                    }
                    if (!isStale()) {
                      flushPersistAfterResume = true;
                    }
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'ARCHIVE_ADOPT_CANCELLED',
                    );
                  }
                  return adoptedTx;
                },
                supportsCooperativePause: false,
                retryOnFailure: false,
                onJobEnqueued: (id) {
                  adoptJobId = id;
                  _activeAdoptJobId = id;
                },
              );
        } on ScheduledTaskCanceledException {
          if (inFlightAdoptFuture != null) {
            try {
              final orphanTx = await inFlightAdoptFuture;
              if (orphanTx != null) {
                await rollbackOnce(orphanTx);
              }
            } catch (_) {}
          }
          if (!isStale()) {
            flushPersistAfterResume = true;
            if (mounted) {
              setState(() {
                _copiedSummary = false;
            _lastAppliedSummary = null;
                _copiedSummary = false;
            _applyUnpackedError = '已取消解包归档收纳，已保留当前工作台状态。';
              });
            }
          }
          return;
        } catch (e) {
          flushPersistAfterResume = true;
          if (mounted) {
            setState(() {
              _copiedSummary = false;
            _lastAppliedSummary = null;
              _copiedSummary = false;
            _applyUnpackedError = '解包素材收纳到当前工程目录失败，已保留当前工作台状态：$e';
            });
          }
          return;
        }

        if (isStale()) {
          await rollbackOnce(tx);
          return;
        }

        effectiveRoot = tx.projectRoot.trim().isNotEmpty
            ? tx.projectRoot.trim()
            : previousRootTrimmed;
        adoptedIntoDraftRoot = true;
      } else {
        effectiveRoot = unpackedRoot;
      }

      final willChangeRoot =
          effectiveRoot != null &&
          effectiveRoot.isNotEmpty &&
          effectiveRoot != previousRoot;
      final shouldResetRenderQueue = willChangeRoot || adoptedIntoDraftRoot;
      if (shouldResetRenderQueue) {
        profController.setUnsavedQueueMigrationBlocked(true);
      }
      if (effectiveRoot != null && effectiveRoot.isNotEmpty) {
        widget.session.projectRoot = effectiveRoot;
      }

      final restored = widget.session.restoreProjectJson(
        projectJson,
        previousProjectRoot: previousRoot,
      );
      if (!restored) {
        widget.session.projectRoot = previousRoot;
        if (shouldResetRenderQueue) {
          profController.setUnsavedQueueMigrationBlocked(
            previousBlockMigration,
          );
        }
        if (tx != null) {
          await rollbackOnce(tx);
          flushPersistAfterResume = true;
        }
        if (mounted) {
          setState(() {
            _copiedSummary = false;
            _lastAppliedSummary = null;
            _copiedSummary = false;
            _applyUnpackedError = '解包工程 JSON 校验失败，已按 fail-closed 回滚并保留当前工作台状态。';
          });
        }
        return;
      }

      if (tx != null) {
        await tx.commit();
      }
      if (shouldResetRenderQueue) {
        profController.resetRenderQueueForProjectSwitch();
        if (queuePersistSuspended) {
          profController.resumeRenderQueuePersistence();
          queuePersistSuspended = false;
        }
        unawaited(
          profController.restoreRenderQueue(
            draftId: widget.session.boundDraftId,
            projectRoot: effectiveRoot,
            savedProjectOnly: true,
          ),
        );
      }

      final clipsCount = widget.session.clips.length;
      final migratedCount =
          widget.session.lastMigrationReport?.migratedCount ?? 0;
      final offlineMedia = widget.session.offlineMediaIds.length;
      final offlineCaptions = widget.session.captionSidecars
          .where((c) => c.offline)
          .length;
      if (mounted) {
        setState(() {
          _pendingUnpackedOutcome = null;
          _copiedSummary = false;
            _applyUnpackedError = null;
          _copiedSummary = false;
            _lastAppliedSummary =
              '已载入解包工程：$clipsCount 条片段、迁移 $migratedCount 条路径、离线素材 $offlineMedia 条、离线字幕 $offlineCaptions 条。';
        });
      }
    } finally {
      if (adoptJobId != null && _activeAdoptJobId == adoptJobId) {
        _activeAdoptJobId = null;
      }
      if (queuePersistSuspended) {
        final hadSuppressed = profController.resumeRenderQueuePersistence();
        final stillSameDraft =
            mounted &&
            widget.session.boundDraftId == startDraftId &&
            widget.session.projectGeneration == startGeneration &&
            widget.session.projectRoot?.trim() == previousRootTrimmed;
        if (flushPersistAfterResume && hadSuppressed && stillSameDraft) {
          unawaited(
            profController.persistRenderQueue(
              draftId: startDraftId,
              projectRoot: previousRootTrimmed,
            ),
          );
        }
      }
      if (mounted && _applyingUnpacked) {
        setState(() => _applyingUnpacked = false);
      }
    }
  }

  ComputeSessionScheduleSnapshot get _effectiveSchedule =>
      widget.computeSchedule ??
      ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'local-standalone',
        localRole: ComputeSessionRole.standalone,
        connectedPeerCount: 0,
        jobs: const [],
      );

  String _roleLabel(ComputeSessionRole role) => switch (role) {
    ComputeSessionRole.coordinator => '主控协调端（Coordinator）',
    ComputeSessionRole.worker => '协算工作端（Worker）',
    ComputeSessionRole.standalone => '单机本地（Standalone）',
  };

  Widget _buildSurfaceCard({
    Key? key,
    required Color backgroundColor,
    required Color borderColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(10),
    required Widget child,
  }) {
    return Material(
      key: key,
      color: backgroundColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final schedule = _effectiveSchedule;
        final offlineMediaCount = widget.session.offlineMediaIds.length;
        final offlineCaptionCount = widget.session.captionSidecars
            .where((c) => c.offline)
            .length;
        final migration = widget.session.lastMigrationReport;
        final missingFontCount = migration?.missingFontRefs.length ?? 0;
        final totalOffline = offlineMediaCount + offlineCaptionCount;

        return Semantics(
          key: CrossDeviceProjectHandoffPanel.panelKey,
          container: true,
          child: _buildSurfaceCard(
            backgroundColor: const Color(EditingBayTokens.surface),
            borderColor: const Color(EditingBayTokens.hairline),
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 960;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(
                      schedule: schedule,
                      offlineMediaCount: offlineMediaCount,
                      offlineCaptionCount: offlineCaptionCount,
                      missingFontCount: missingFontCount,
                      totalOffline: totalOffline,
                    ),
                    const SizedBox(height: 8),
                    _buildReadinessBanner(
                      schedule: schedule,
                      offlineMediaCount: offlineMediaCount,
                      offlineCaptionCount: offlineCaptionCount,
                      missingFontCount: missingFontCount,
                      totalOffline: totalOffline,
                      wide: wide,
                    ),
                    const SizedBox(height: 10),
                    if (wide)
                      _buildDesktopOverview(schedule, migration)
                    else
                      _buildCompactWizard(schedule, migration),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({
    required ComputeSessionScheduleSnapshot schedule,
    required int offlineMediaCount,
    required int offlineCaptionCount,
    required int missingFontCount,
    required int totalOffline,
  }) {
    final bool hasArchivePort = widget.archivePort != null;
    final bool canRefresh = widget.onRefreshComputeSchedule != null;
    final String badgeLabel;
    final Color badgeColor;
    if (totalOffline > 0) {
      badgeLabel = '待重连 $totalOffline 项';
      badgeColor = const Color(EditingBayTokens.statusWarn);
    } else if (missingFontCount > 0) {
      badgeLabel = '缺字体 $missingFontCount 项';
      badgeColor = const Color(EditingBayTokens.statusWarn);
    } else if (!hasArchivePort) {
      badgeLabel = '仅本地检查';
      badgeColor = const Color(EditingBayTokens.statusInfo);
    } else {
      badgeLabel = '就绪可交接';
      badgeColor = const Color(EditingBayTokens.statusOk);
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.devices_other,
              size: EditingBayTokens.iconSizePanel,
              color: Color(EditingBayTokens.accent),
            ),
            const Text(
              '跨端同会话与工程交接向导',
              style: TextStyle(
                color: Color(EditingBayTokens.textPrimary),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            Semantics(
              key: CrossDeviceProjectHandoffPanel.statusBadgeKey,
              liveRegion: true,
              container: true,
              child: _buildSurfaceCard(
                backgroundColor: const Color(EditingBayTokens.surfaceRaised),
                borderColor: badgeColor,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (_copiedSummary)
              Semantics(
                key: CrossDeviceProjectHandoffPanel.copiedBadgeKey,
                liveRegion: true,
                container: true,
                child: _buildSurfaceCard(
                  backgroundColor: const Color(EditingBayTokens.surfaceRaised),
                  borderColor: const Color(EditingBayTokens.statusOk),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: const Text(
                    '已复制交接诊断摘要',
                    style: TextStyle(
                      color: Color(EditingBayTokens.statusOk),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MergeSemantics(
              key: CrossDeviceProjectHandoffPanel.copySummaryKey,
              child: Semantics(
                button: true,
                enabled: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: OutlinedButton.icon(
                    onPressed: () => _copyDeterministicSummary(
                      schedule: schedule,
                      offlineMediaCount: offlineMediaCount,
                      offlineCaptionCount: offlineCaptionCount,
                      missingFontCount: missingFontCount,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(
                        EditingBayTokens.textPrimary,
                      ),
                      side: const BorderSide(
                        color: Color(EditingBayTokens.hairline),
                      ),
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                    ),
                    icon: const Icon(
                      Icons.copy_all_outlined,
                      size: EditingBayTokens.iconSize,
                    ),
                    label: const Text('复制摘要'),
                  ),
                ),
              ),
            ),
            MergeSemantics(
              key: CrossDeviceProjectHandoffPanel.refreshKey,
              child: Semantics(
                button: true,
                enabled: canRefresh,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: OutlinedButton.icon(
                    onPressed: canRefresh ? _handleRefreshTap : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(EditingBayTokens.accent),
                      disabledForegroundColor: const Color(
                        EditingBayTokens.textSecondary,
                      ),
                      side: const BorderSide(
                        color: Color(EditingBayTokens.hairline),
                      ),
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                    ),
                    icon: const Icon(
                      Icons.refresh,
                      size: EditingBayTokens.iconSize,
                    ),
                    label: const Text('刷新状态'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReadinessBanner({
    required ComputeSessionScheduleSnapshot schedule,
    required int offlineMediaCount,
    required int offlineCaptionCount,
    required int missingFontCount,
    required int totalOffline,
    required bool wide,
  }) {
    final bool hasArchivePort = widget.archivePort != null;
    final bool allReady =
        totalOffline == 0 && missingFontCount == 0 && hasArchivePort;
    final Color statusColor = allReady
        ? const Color(EditingBayTokens.statusOk)
        : const Color(EditingBayTokens.statusWarn);

    final String summaryText;
    if (totalOffline > 0) {
      summaryText =
          '需先重连：$offlineMediaCount 条离线素材、$offlineCaptionCount 条离线字幕外挂'
          '${missingFontCount > 0 ? '、$missingFontCount 个缺失字体引用' : ''}';
    } else if (missingFontCount > 0) {
      summaryText = '素材已在线，但存在 $missingFontCount 个缺失字体引用（可继续归档，导入端将按字体策略回退）';
    } else if (!hasArchivePort) {
      summaryText =
          '全部素材已就绪（${_roleLabel(schedule.localRole)}）；当前宿主未配置归档适配器，仅可本地检查。';
    } else {
      summaryText =
          '全部素材已就绪，可流式归档交接（${_roleLabel(schedule.localRole)}，在线节点 ${schedule.connectedPeerCount}）。';
    }

    CrossDeviceHandoffStep? quickJumpTarget;
    String? quickJumpLabel;
    if (!wide) {
      if (totalOffline > 0 && _activeStep != CrossDeviceHandoffStep.relink) {
        quickJumpTarget = CrossDeviceHandoffStep.relink;
        quickJumpLabel = '前往重连';
      } else if (totalOffline == 0 &&
          hasArchivePort &&
          _activeStep != CrossDeviceHandoffStep.archive) {
        quickJumpTarget = CrossDeviceHandoffStep.archive;
        quickJumpLabel = '前往归档';
      }
    }

    return Semantics(
      key: CrossDeviceProjectHandoffPanel.readinessBannerKey,
      liveRegion: true,
      container: true,
      child: _buildSurfaceCard(
        backgroundColor: const Color(EditingBayTokens.surfaceRaised),
        borderColor: statusColor,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  allReady
                      ? Icons.check_circle_outline
                      : Icons.warning_amber_rounded,
                  size: EditingBayTokens.iconSize,
                  color: statusColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    summaryText,
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            if (quickJumpTarget != null && quickJumpLabel != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: MergeSemantics(
                  key: CrossDeviceProjectHandoffPanel.quickJumpKey,
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton(
                        onPressed: () => _selectStep(quickJumpTarget!),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(EditingBayTokens.accent),
                          side: BorderSide(color: statusColor),
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                        ),
                        child: Text(quickJumpLabel),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompactWizard(
    ComputeSessionScheduleSnapshot schedule,
    ProjectAssetMigrationReport? migration,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var i = 0; i < CrossDeviceHandoffStep.values.length; i++) ...[
              Expanded(child: _buildStepTab(CrossDeviceHandoffStep.values[i])),
              if (i < CrossDeviceHandoffStep.values.length - 1)
                const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 10),
        switch (_activeStep) {
          CrossDeviceHandoffStep.compute => _buildComputeStepCard(schedule),
          CrossDeviceHandoffStep.relink => _buildRelinkStepCard(migration),
          CrossDeviceHandoffStep.archive => _buildArchiveStepCard(),
        },
      ],
    );
  }

  Widget _buildDesktopOverview(
    ComputeSessionScheduleSnapshot schedule,
    ProjectAssetMigrationReport? migration,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildComputeStepCard(schedule)),
        const SizedBox(width: 10),
        Expanded(child: _buildRelinkStepCard(migration)),
        const SizedBox(width: 10),
        Expanded(child: _buildArchiveStepCard()),
      ],
    );
  }

  Widget _buildStepTab(CrossDeviceHandoffStep step) {
    final selected = _activeStep == step;
    final bg = selected
        ? const Color(EditingBayTokens.accent)
        : const Color(EditingBayTokens.surfaceRaised);
    final fg = selected
        ? const Color(EditingBayTokens.onAccent)
        : const Color(EditingBayTokens.textPrimary);

    return MergeSemantics(
      key: CrossDeviceProjectHandoffPanel.stepTabKey(step),
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: bg,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(
                color: selected
                    ? const Color(EditingBayTokens.accent)
                    : const Color(EditingBayTokens.hairline),
              ),
            ),
            child: InkWell(
              onTap: () => _selectStep(step),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(step.icon, size: 16, color: fg),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        step.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepShell({
    required CrossDeviceHandoffStep step,
    required Widget child,
  }) {
    return _buildSurfaceCard(
      key: CrossDeviceProjectHandoffPanel.stepCardKey(step),
      backgroundColor: const Color(EditingBayTokens.surfaceRaised),
      borderColor: const Color(EditingBayTokens.hairline),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                step.icon,
                size: EditingBayTokens.iconSize,
                color: const Color(EditingBayTokens.accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  step.label,
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _buildComputeStepCard(ComputeSessionScheduleSnapshot schedule) {
    final diag = widget.computeDiagnostics;
    final modeLabel = schedule.executionMode == ComputeExecutionMode.peerOffload
        ? '同会话跨设备算力分担'
        : '本地回退执行';
    return _buildStepShell(
      step: CrossDeviceHandoffStep.compute,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '会话：${schedule.sessionId} · 角色：${_roleLabel(schedule.localRole)}',
            style: const TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '模式：$modeLabel · 在线节点 ${schedule.connectedPeerCount} · '
            '可用远端协算 ${schedule.availableRemoteWorkerCount} · '
            '任务（排队 ${schedule.queuedJobs} / 运行 ${schedule.runningJobs} / 完成 ${schedule.completedJobs}）',
            style: const TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 12,
            ),
          ),
          if (schedule.fallbackReason != null &&
              schedule.fallbackReason!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '回退说明：${schedule.fallbackReason}',
              style: const TextStyle(
                color: Color(EditingBayTokens.statusWarn),
                fontSize: 12,
              ),
            ),
          ],
          if (diag != null) ...[
            const SizedBox(height: 4),
            Text(
              '诊断快照：${diag.sessionId} · ${diag.executionMode.name}',
              style: const TextStyle(
                color: Color(EditingBayTokens.statusInfo),
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final lock in CrossDeviceProjectHandoffPanel.honestyLocks)
                _buildSurfaceCard(
                  backgroundColor: const Color(EditingBayTokens.surface),
                  borderColor: const Color(EditingBayTokens.statusWarn),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    lock,
                    style: const TextStyle(
                      color: Color(EditingBayTokens.statusWarn),
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRelinkStepCard(ProjectAssetMigrationReport? migration) {
    final root = widget.session.projectRoot;
    final offlineCount = widget.session.offlineMediaIds.length;
    final offlineCaptions = widget.session.captionSidecars
        .where((c) => c.offline)
        .length;

    return _buildStepShell(
      step: CrossDeviceHandoffStep.relink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            root == null || root.isEmpty
                ? '工程根目录：未绑定（序列化将按原始路径或回退相对路径保存）'
                : '工程根目录：$root（已启用便携相对路径）',
            style: const TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '素材总数 ${widget.session.media.length} · 离线素材 $offlineCount · 离线字幕外挂 $offlineCaptions',
            style: TextStyle(
              color: (offlineCount + offlineCaptions) == 0
                  ? const Color(EditingBayTokens.statusOk)
                  : const Color(EditingBayTokens.statusWarn),
              fontSize: 12,
            ),
          ),
          if (migration != null) ...[
            const SizedBox(height: 6),
            _buildSurfaceCard(
              backgroundColor: const Color(EditingBayTokens.surface),
              borderColor:
                  migration.missingFontRefs.isNotEmpty ||
                      migration.offlineEntryIds.isNotEmpty
                  ? const Color(EditingBayTokens.statusWarn)
                  : const Color(EditingBayTokens.hairline),
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '路径迁移记录：历史绝对路径=${migration.hadLegacyAbsolutePaths ? '是' : '否'} · '
                    '已迁移 ${migration.migratedCount} 项 · 丢弃失效代理 ${migration.droppedUnresolvedProxies} 项',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 11,
                    ),
                  ),
                  if (migration.missingFontRefs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '缺失字体引用：${migration.missingFontRefs.join(', ')}',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusWarn),
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          OfflineMediaRelinkPanel(
            session: widget.session,
            probe: widget.mediaProbe,
            listDirectoryFiles: widget.listDirectoryFiles,
          ),
        ],
      ),
    );
  }

  Widget _buildArchiveStepCard() {
    return _buildStepShell(
      step: CrossDeviceHandoffStep.archive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '支持原素材 / 代理 / 仅链接三档流式归档，解包自动校验完整性（校验失败时 fail-closed 报错，不覆盖当前工程）。',
            style: TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          StreamingArchivePanel(
            session: widget.session,
            port: widget.archivePort,
            defaultArchivePath: widget.defaultArchivePath,
            defaultUnpackDirectory: widget.defaultUnpackDirectory,
            onUnpacked: _handleArchiveUnpacked,
          ),
          if (_pendingUnpackedOutcome != null) ...[
            const SizedBox(height: 8),
            _buildPendingUnpackedCard(_pendingUnpackedOutcome!),
          ],
          if (_applyUnpackedError != null) ...[
            const SizedBox(height: 8),
            _buildApplyUnpackedErrorBanner(_applyUnpackedError!),
          ],
          if (_lastAppliedSummary != null) ...[
            const SizedBox(height: 8),
            _buildAppliedSuccessBanner(_lastAppliedSummary!),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingUnpackedCard(WorkbenchArchiveUiOutcome outcome) {
    final targetDir = outcome.outputPath?.trim();
    return _buildSurfaceCard(
      backgroundColor: const Color(EditingBayTokens.surface),
      borderColor: const Color(EditingBayTokens.accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '已解包工程就绪',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (targetDir != null && targetDir.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '解包目录：$targetDir',
              style: const TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: !_applyingUnpacked,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: FilledButton(
                      key: CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
                      onPressed: _applyingUnpacked ? null : _applyPendingUnpacked,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(EditingBayTokens.accent),
                        foregroundColor: const Color(EditingBayTokens.onAccent),
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      child: const Text('载入到当前工作台'),
                    ),
                  ),
                ),
              ),
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: !_applyingUnpacked,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: OutlinedButton(
                      key: CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey,
                      onPressed: _applyingUnpacked ? null : _dismissPendingUnpacked,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(
                          EditingBayTokens.textPrimary,
                        ),
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
                        ),
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      child: const Text('暂不载入'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildApplyUnpackedErrorBanner(String message) {
    return Semantics(
      key: CrossDeviceProjectHandoffPanel.applyUnpackedErrorKey,
      liveRegion: true,
      container: true,
      child: _buildSurfaceCard(
        backgroundColor: const Color(EditingBayTokens.surface),
        borderColor: const Color(EditingBayTokens.statusError),
        child: Text(
          message,
          style: const TextStyle(
            color: Color(EditingBayTokens.statusError),
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildAppliedSuccessBanner(String summary) {
    final offlineTotal =
        widget.session.offlineMediaIds.length +
        widget.session.captionSidecars.where((c) => c.offline).length;
    return Semantics(
      key: CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey,
      liveRegion: true,
      container: true,
      child: _buildSurfaceCard(
        backgroundColor: const Color(EditingBayTokens.surface),
        borderColor: const Color(EditingBayTokens.statusOk),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              summary,
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
                fontSize: 12,
              ),
            ),
            if (offlineTotal > 0) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: MergeSemantics(
                  key: CrossDeviceProjectHandoffPanel.jumpToRelinkButtonKey,
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _selectStep(CrossDeviceHandoffStep.relink),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(EditingBayTokens.accent),
                          side: const BorderSide(
                            color: Color(EditingBayTokens.accent),
                          ),
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                        ),
                        icon: const Icon(
                          Icons.link_outlined,
                          size: EditingBayTokens.iconSize,
                        ),
                        label: const Text('去重连离线素材'),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
