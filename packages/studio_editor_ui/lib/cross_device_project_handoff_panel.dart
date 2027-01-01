/// Slice X2 / X17 / X34: CapCut-style inline cross-device session & project
/// handoff wizard. Combines XD10 same-session compute scheduling status, P1-P3
/// portable path migration & offline media relink, and P4 streaming project
/// archive/verify. Pure Flutter Web-safe; uses EditingBayTokens; zero dialogs
/// or wall-clock timers; permanently displays non-dismissible honesty locks.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_panels_i18n.dart';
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
  compute(Icons.hub_outlined),
  relink(Icons.link_outlined),
  archive(Icons.inventory_2_outlined);

  const CrossDeviceHandoffStep(this.icon);
  final IconData icon;

  String get label => WorkbenchRelinkHandoffI18n.stepLabelZh(index);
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
  static const technicalMetaLtrKey = Key('cross-device-handoff-technical-meta-ltr');

  static Key stepTabKey(CrossDeviceHandoffStep step) =>
      Key('cross-device-handoff-tab-${step.name}');

  static Key stepCardKey(CrossDeviceHandoffStep step) =>
      Key('cross-device-handoff-card-${step.name}');

  /// Non-dismissible honesty locks required across all cross-device surfaces.
  static const List<String> honestyLocks =
      WorkbenchRelinkHandoffI18n.honestyLocksZh;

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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDevicePanelsStrings get _s => CrossDevicePanelsStrings.of(context);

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
                  metadata: {
                    'operation': 'adopt_unpacked_archive',
                    'titleZh': WorkbenchRelinkHandoffI18n.jobTitle(
                      A53RelinkHandoffJobKind.adoptUnpackedArchive,
                    ),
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
            _applyUnpackedError = _s.unpackedCancelError;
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
            _applyUnpackedError = '${_s.unpackedStageFailedPrefix}$e';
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
            _applyUnpackedError = _s.unpackedJsonInvalidError;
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
              '${_s.unpackedLoadedPrefix}$clipsCount${_s.unpackedLoadedClipsLabel}$migratedCount${_s.unpackedLoadedMigratedLabel}$offlineMedia${_s.unpackedLoadedOfflineMediaLabel}$offlineCaptions${_s.unpackedLoadedOfflineCaptionsLabel}';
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

  String _stepLabel(CrossDeviceHandoffStep step) => switch (step) {
        CrossDeviceHandoffStep.compute => _s.stepCompute,
        CrossDeviceHandoffStep.relink => _s.stepRelink,
        CrossDeviceHandoffStep.archive => _s.stepArchive,
      };

  String _roleLabel(ComputeSessionRole role) => switch (role) {
    ComputeSessionRole.coordinator => _s.roleCoordinator,
    ComputeSessionRole.worker => _s.roleWorker,
    ComputeSessionRole.standalone => _s.roleStandalone,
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
    // Register direct Theme dependency so live skin/accent switches rebuild even inside ListenableBuilder/LayoutBuilder.
    EditingBayPalette.of(context);
    CrossDevicePanelsStrings.of(context);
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
            backgroundColor: Color(_palette.surface),
            borderColor: Color(_palette.hairline),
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
      badgeLabel = '${_s.badgePendingRelinkPrefix}$totalOffline${_s.badgeItemsSuffix}';
      badgeColor = Color(_palette.statusWarn);
    } else if (missingFontCount > 0) {
      badgeLabel = '${_s.badgeMissingFontsPrefix}$missingFontCount${_s.badgeItemsSuffix}';
      badgeColor = Color(_palette.statusWarn);
    } else if (!hasArchivePort) {
      badgeLabel = _s.badgeLocalCheckOnly;
      badgeColor = Color(_palette.statusInfo);
    } else {
      badgeLabel = _s.badgeReadyToHandoff;
      badgeColor = Color(_palette.statusOk);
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
            Icon(
              Icons.devices_other,
              size: EditingBayTokens.iconSizePanel,
              color: Color(_palette.accent),
            ),
            Text(
              _s.handoffTitle,
              style: TextStyle(
                color: Color(_palette.textPrimary),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            Directionality(
              key: const Key('a53_handoff_panel_technical_ltr'),
              textDirection: TextDirection.ltr,
              child: Text(
                'STEP ${_activeStep.index + 1}/3 · directRtcAvailable == false · sixPlatformVerified == false · previewExportConsistent == false',
                style: TextStyle(
                  color: Color(_palette.textSecondary),
                  fontSize: 11,
                ),
              ),
            ),
            Semantics(
              key: CrossDeviceProjectHandoffPanel.statusBadgeKey,
              liveRegion: true,
              container: true,
              child: _buildSurfaceCard(
                backgroundColor: Color(_palette.surfaceRaised),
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
                  backgroundColor: Color(_palette.surfaceRaised),
                  borderColor: Color(_palette.statusOk),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    _s.copiedHandoffSummary,
                    style: TextStyle(
                      color: Color(_palette.statusOk),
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
                      foregroundColor: Color(
                        _palette.textPrimary,
                      ),
                      side: BorderSide(
                        color: Color(_palette.hairline),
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
                    label: Text(_s.copySummary),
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
                      foregroundColor: Color(_palette.accent),
                      disabledForegroundColor: Color(
                        _palette.textSecondary,
                      ),
                      side: BorderSide(
                        color: Color(_palette.hairline),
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
                    label: Text(_s.refreshStatus),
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
        ? Color(_palette.statusOk)
        : Color(_palette.statusWarn);

    final String summaryText;
    if (totalOffline > 0) {
      summaryText =
          '${_s.needRelinkPrefix}$offlineMediaCount${_s.offlineMediaUnit}$offlineCaptionCount${_s.offlineCaptionUnit}${missingFontCount > 0 ? ' · $missingFontCount${_s.missingFontUnit}' : ''}';
    } else if (missingFontCount > 0) {
      summaryText = '${_s.onlineWithMissingFontsPrefix}$missingFontCount${_s.onlineWithMissingFontsSuffix}';
    } else if (!hasArchivePort) {
      summaryText =
          '${_s.readyLocalOnlyPrefix}${_roleLabel(schedule.localRole)}${_s.readyLocalOnlySuffix}';
    } else {
      summaryText =
          '${_s.readyArchivePrefix}${_roleLabel(schedule.localRole)}${_s.readyArchivePeersLabel}${schedule.connectedPeerCount}）。';
    }

    CrossDeviceHandoffStep? quickJumpTarget;
    String? quickJumpLabel;
    if (!wide) {
      if (totalOffline > 0 && _activeStep != CrossDeviceHandoffStep.relink) {
        quickJumpTarget = CrossDeviceHandoffStep.relink;
        quickJumpLabel = _s.quickJumpToRelink;
      } else if (totalOffline == 0 &&
          hasArchivePort &&
          _activeStep != CrossDeviceHandoffStep.archive) {
        quickJumpTarget = CrossDeviceHandoffStep.archive;
        quickJumpLabel = _s.quickJumpToArchive;
      }
    }

    return Semantics(
      key: CrossDeviceProjectHandoffPanel.readinessBannerKey,
      liveRegion: true,
      container: true,
      child: _buildSurfaceCard(
        backgroundColor: Color(_palette.surfaceRaised),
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
                    style: TextStyle(
                      color: Color(_palette.textPrimary),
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
                          foregroundColor: Color(_palette.accent),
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
        ? Color(_palette.accent)
        : Color(_palette.surfaceRaised);
    final fg = selected
        ? Color(_palette.onAccent)
        : Color(_palette.textPrimary);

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
                    ? Color(_palette.accent)
                    : Color(_palette.hairline),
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
                        _stepLabel(step),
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
      backgroundColor: Color(_palette.surfaceRaised),
      borderColor: Color(_palette.hairline),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                step.icon,
                size: EditingBayTokens.iconSize,
                color: Color(_palette.accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _stepLabel(step),
                  style: TextStyle(
                    color: Color(_palette.textPrimary),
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
        ? _s.modeSharedCompute
        : _s.modeLocalFallback;
    return _buildStepShell(
      step: CrossDeviceHandoffStep.compute,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Directionality(
            key: CrossDeviceProjectHandoffPanel.technicalMetaLtrKey,
            textDirection: TextDirection.ltr,
            child: Text(
            '${_s.sessionLabel}：${schedule.sessionId} · ${_s.roleLabel}：${_roleLabel(schedule.localRole)}',
            style: TextStyle(
              color: Color(_palette.textPrimary),
              fontSize: 12,
            )
          ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_s.modeLabel}：$modeLabel · ${_s.onlinePeersLabel} ${schedule.connectedPeerCount} · '
            '${_s.availableWorkersLabel} ${schedule.availableRemoteWorkerCount} · '
            '${_s.jobsLabel}（${_s.queuedLabel} ${schedule.queuedJobs} / ${_s.runningLabel} ${schedule.runningJobs} / ${_s.completedLabel} ${schedule.completedJobs}）',
            style: TextStyle(
              color: Color(_palette.textSecondary),
              fontSize: 12,
            ),
          ),
          if (schedule.fallbackReason != null &&
              schedule.fallbackReason!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${_s.fallbackNoteLabel}${schedule.fallbackReason}',
              style: TextStyle(
                color: Color(_palette.statusWarn),
                fontSize: 12,
              ),
            ),
          ],
          if (diag != null) ...[
            const SizedBox(height: 4),
            Text(
              '${_s.diagSnapshotLabel}${diag.sessionId} · ${diag.executionMode.name}',
              style: TextStyle(
                color: Color(_palette.statusInfo),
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
                  backgroundColor: Color(_palette.surface),
                  borderColor: Color(_palette.statusWarn),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    _s.translateHandoffHonestyLock(lock),
                    style: TextStyle(
                      color: Color(_palette.statusWarn),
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
                ? _s.projectRootUnbound
                : '${_s.projectRootBoundPrefix}$root${_s.projectRootBoundSuffix}',
            style: TextStyle(
              color: Color(_palette.textSecondary),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_s.mediaTotalLabel} ${widget.session.media.length} · ${_s.offlineMediaLabel} $offlineCount · ${_s.offlineCaptionsLabel} $offlineCaptions',
            style: TextStyle(
              color: (offlineCount + offlineCaptions) == 0
                  ? Color(_palette.statusOk)
                  : Color(_palette.statusWarn),
              fontSize: 12,
            ),
          ),
          if (migration != null) ...[
            const SizedBox(height: 6),
            _buildSurfaceCard(
              backgroundColor: Color(_palette.surface),
              borderColor:
                  migration.missingFontRefs.isNotEmpty ||
                      migration.offlineEntryIds.isNotEmpty
                  ? Color(_palette.statusWarn)
                  : Color(_palette.hairline),
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _s.formatMigrationRecord(
                      hadLegacyAbsolutePaths: migration.hadLegacyAbsolutePaths,
                      migratedCount: migration.migratedCount,
                      droppedUnresolvedProxies:
                          migration.droppedUnresolvedProxies,
                    ),
                    style: TextStyle(
                      color: Color(_palette.textSecondary),
                      fontSize: 11,
                    ),
                  ),
                  if (migration.missingFontRefs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${_s.missingFontRefsLabel}${migration.missingFontRefs.join(', ')}',
                        style: TextStyle(
                          color: Color(_palette.statusWarn),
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
          Text(
            _s.archiveIntro,
            style: TextStyle(
              color: Color(_palette.textSecondary),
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
      backgroundColor: Color(_palette.surface),
      borderColor: Color(_palette.accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _s.unpackedReadyTitle,
            style: TextStyle(
              color: Color(_palette.textPrimary),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (targetDir != null && targetDir.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${_s.unpackedDirLabel}$targetDir',
              style: TextStyle(
                color: Color(_palette.textSecondary),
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
                        backgroundColor: Color(_palette.accent),
                        foregroundColor: Color(_palette.onAccent),
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      child: Text(_s.loadIntoWorkbench),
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
                        foregroundColor: Color(
                          _palette.textPrimary,
                        ),
                        side: BorderSide(
                          color: Color(_palette.hairline),
                        ),
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      child: Text(_s.deferLoad),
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
        backgroundColor: Color(_palette.surface),
        borderColor: Color(_palette.statusError),
        child: Text(
          message,
          style: TextStyle(
            color: Color(_palette.statusError),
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
        backgroundColor: Color(_palette.surface),
        borderColor: Color(_palette.statusOk),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              summary,
              style: TextStyle(
                color: Color(_palette.textPrimary),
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
                          foregroundColor: Color(_palette.accent),
                          side: BorderSide(
                            color: Color(_palette.accent),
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
                        label: Text(_s.jumpToRelinkOffline),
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
