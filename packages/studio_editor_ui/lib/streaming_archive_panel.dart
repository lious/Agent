import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'workbench_session.dart';

/// Archive export mode (mirrors store ArchiveExportMode without depending on
/// studio_store, which is not a runtime dependency of studio_editor_ui).
enum WorkbenchArchiveUiMode { originals, proxies, linked }

/// Cooperative cancellation signal shared between the panel and the host port.
final class WorkbenchArchiveCancelSignal {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

final class WorkbenchArchiveUiProgress {
  const WorkbenchArchiveUiProgress({
    required this.phase,
    required this.entriesCompleted,
    required this.entriesTotal,
    this.bytesProcessed = 0,
    this.bytesTotal = 0,
  });

  final String phase;
  final int entriesCompleted;
  final int entriesTotal;
  final int bytesProcessed;
  final int bytesTotal;

  double? get fraction =>
      entriesTotal <= 0 ? null : (entriesCompleted / entriesTotal).clamp(0, 1);
}

final class WorkbenchArchiveUiOutcome {
  const WorkbenchArchiveUiOutcome({
    required this.ok,
    this.outputPath,
    this.missingExternalRefs = const [],
    this.errorCode,
    this.errorDetail,
    this.deduplicatedCount = 0,
    this.projectJson,
    this.excludedUnusedAssetCount = 0,
    this.excludedUnusedAssetBytes = 0,
  });

  final bool ok;
  final String? outputPath;
  final List<String> missingExternalRefs;
  final String? errorCode;
  final String? errorDetail;
  final int deduplicatedCount;

  /// Unpacked workbench project JSON (unpack only).
  final Map<String, dynamic>? projectJson;
  final int excludedUnusedAssetCount;
  final int excludedUnusedAssetBytes;
}

/// Host-injected real archive service (e.g. backed by StreamingProjectArchive).
abstract interface class WorkbenchArchivePort {
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  });

  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  });
}

/// Optional archive port capability for excluding unused media-bin assets
/// without changing the existing [WorkbenchArchivePort] signature.
abstract interface class WorkbenchArchiveUnusedAssetOptionPort {
  Future<WorkbenchArchiveUiOutcome> packWithUnusedAssetOption({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
    bool includeUnusedAssets = true,
  });
}

enum _ArchiveUiPhase { idle, running, cancelling, done, failed, cancelled }

final class _ArchiveOutcomeFailureException implements Exception {
  const _ArchiveOutcomeFailureException(this.outcome);
  final WorkbenchArchiveUiOutcome outcome;
}

/// In-page streaming archive panel (CapCut / 剪映 style): real pack / unpack
/// with inline progress, cancel, explicit missing / external asset list and a
/// fail-closed checksum mismatch message. Never opens a dialog and never
/// reports a partial archive as complete.
String _normalizeArchiveGuardPath(String rawPath) {
  final trimmed = rawPath.trim();
  if (trimmed.isEmpty) return '';
  final slash = trimmed.replaceAll('\\', '/');
  final windowsDriveMatch = RegExp(r'^([a-zA-Z]:)(?:/(.*))?$').firstMatch(slash);
  if (windowsDriveMatch != null) {
    final drive = windowsDriveMatch.group(1)!.toLowerCase();
    final rest = windowsDriveMatch.group(2) ?? '';
    final segments = <String>[];
    for (final part in rest.split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (segments.isNotEmpty) segments.removeLast();
        continue;
      }
      segments.add(part.toLowerCase());
    }
    return segments.isEmpty ? '$drive/' : '$drive/${segments.join('/')}';
  }
  if (slash.startsWith('/')) {
    final segments = <String>[];
    for (final part in slash.substring(1).split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (segments.isNotEmpty) segments.removeLast();
        continue;
      }
      segments.add(part);
    }
    return segments.isEmpty ? '/' : '/${segments.join('/')}';
  }
  final segments = <String>[];
  for (final part in slash.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (segments.isNotEmpty && segments.last != '..') {
        segments.removeLast();
      } else {
        segments.add('..');
      }
      continue;
    }
    segments.add(part);
  }
  return segments.join('/');
}

/// Pure Dart three-way guard preventing archive unpack from targeting or
/// overlapping the currently active project root directory.
bool isArchiveDestinationConflictingWithProjectRoot(
  String destinationDirectory,
  String? activeProjectRoot,
) {
  if (activeProjectRoot == null) return false;
  final dest = _normalizeArchiveGuardPath(destinationDirectory);
  final root = _normalizeArchiveGuardPath(activeProjectRoot);
  if (dest.isEmpty || root.isEmpty) return false;
  if (dest == root) return true;
  final destPrefix = dest.endsWith('/') ? dest : '$dest/';
  final rootPrefix = root.endsWith('/') ? root : '$root/';
  return root.startsWith(destPrefix) || dest.startsWith(rootPrefix);
}

class StreamingArchivePanel extends StatefulWidget {
  const StreamingArchivePanel({
    super.key,
    required this.session,
    this.port,
    this.defaultArchivePath,
    this.defaultUnpackDirectory,
    this.onUnpacked,
    this.onSummaryCopied,
  });

  static const Key panelKey = Key('streaming-archive-panel');
  static const Key toggleKey = Key('streaming-archive-toggle');
  static const Key statusBadgeKey = Key('streaming-archive-status-badge');
  static const Key unavailableKey = Key('streaming-archive-unavailable');
  static Key modeKey(WorkbenchArchiveUiMode mode) =>
      Key('streaming-archive-mode-${mode.name}');
  static const Key modeHintKey = Key('streaming-archive-mode-hint');
  static const Key pathFieldKey = Key('streaming-archive-path-field');
  static const Key unpackDirFieldKey = Key(
    'streaming-archive-unpack-dir-field',
  );
  static const Key offlineWarningKey = Key('streaming-archive-offline-warning');
  static const Key packButtonKey = Key('streaming-archive-pack');
  static const Key unpackButtonKey = Key('streaming-archive-unpack');
  static const Key copySummaryButtonKey = Key('streaming-archive-copy-summary');
  static const Key cancelButtonKey = Key('streaming-archive-cancel');
  static const Key copiedBadgeKey = Key('streaming-archive-copied-badge');
  static const Key progressKey = Key('streaming-archive-progress');
  static const Key progressTextKey = Key('streaming-archive-progress-text');
  static const Key cancelledKey = Key('streaming-archive-cancelled');
  static const Key errorKey = Key('streaming-archive-error');
  static const Key resultKey = Key('streaming-archive-result');
  static const Key missingListKey = Key('streaming-archive-missing-list');
  static Key missingItemKey(String ref) => Key('streaming-archive-missing-$ref');
  static const Key onlyUsedAssetsKey = Key('streaming-archive-only-used-assets');
  static const Key onlyUsedUnsupportedKey = Key(
    'streaming-archive-only-used-unsupported',
  );
  static const Key excludedUnusedKey = Key('streaming-archive-excluded-unused');

  static const List<String> permanentHonestyLocks = <String>[
    'partialArchiveReportedComplete=false',
    'cloudSyncClaimed=false',
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
  ];

  final DesktopWorkbenchSession session;
  final WorkbenchArchivePort? port;
  final String? defaultArchivePath;
  final String? defaultUnpackDirectory;
  final void Function(WorkbenchArchiveUiOutcome outcome)? onUnpacked;
  final VoidCallback? onSummaryCopied;

  /// Deterministic, timestamp-free archive summary for cross-device handoff
  /// and troubleshooting. Never claims partial completion, cloud sync, or
  /// six-platform verification.
  static String buildDeterministicSummaryText({
    required WorkbenchArchiveUiMode mode,
    required String archivePath,
    required String unpackDirectory,
    required int offlineCount,
    required String phase,
    WorkbenchArchiveUiOutcome? outcome,
  }) {
    final sortedMissing = outcome == null
        ? const <String>[]
        : (List<String>.of(outcome.missingExternalRefs)..sort());
    final lines = <String>[
      'Studio Streaming Archive Summary',
      'mode=${mode.name}',
      'phase=$phase',
      'archivePath=${archivePath.trim().isEmpty ? '(unset)' : archivePath.trim()}',
      'unpackDirectory=${unpackDirectory.trim().isEmpty ? '(unset)' : unpackDirectory.trim()}',
      'offlineCount=$offlineCount',
      if (outcome != null) ...[
        'ok=${outcome.ok}',
        if (outcome.outputPath != null && outcome.outputPath!.isNotEmpty)
          'outputPath=${outcome.outputPath}',
        'deduplicatedCount=${outcome.deduplicatedCount}',
        if (outcome.excludedUnusedAssetCount > 0) ...[
          'excludedUnusedAssetCount=${outcome.excludedUnusedAssetCount}',
          'excludedUnusedAssetBytes=${outcome.excludedUnusedAssetBytes}',
        ],
        if (outcome.errorCode != null && outcome.errorCode!.isNotEmpty)
          'errorCode=${outcome.errorCode}',
        'missingExternalRefs(${sortedMissing.length}): ${sortedMissing.isEmpty ? 'none' : sortedMissing.join(', ')}',
      ],
      'honesty: ${permanentHonestyLocks.join('; ')}',
    ];
    return lines.join('\n');
  }

  @override
  State<StreamingArchivePanel> createState() => _StreamingArchivePanelState();
}

class _StreamingArchivePanelState extends State<StreamingArchivePanel> {
  late final TextEditingController _archivePath = TextEditingController(
    text: widget.defaultArchivePath ?? '',
  );
  late final TextEditingController _unpackDir = TextEditingController(
    text: widget.defaultUnpackDirectory ?? '',
  );
  WorkbenchArchiveUiMode _mode = WorkbenchArchiveUiMode.originals;
  _ArchiveUiPhase _phase = _ArchiveUiPhase.idle;
  WorkbenchArchiveUiProgress? _progress;
  WorkbenchArchiveUiOutcome? _outcome;
  WorkbenchArchiveCancelSignal? _signal;
  String? _activeJobId;
  Future<WorkbenchArchiveUiOutcome>? _inFlightPortFuture;
  bool _waitingForSchedule = false;
  bool _unpacking = false;
  bool _expanded = false;
  bool _copied = false;
  bool _onlyUsedAssets = false;

  bool get _supportsOnlyUsedAssets =>
      widget.port is WorkbenchArchiveUnusedAssetOptionPort;

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  void didUpdateWidget(covariant StreamingArchivePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.port, widget.port) ||
        !identical(oldWidget.session, widget.session)) {
      _copied = false;
    }
  }

  @override
  void dispose() {
    _signal?.cancel();
    final activeJobId = _activeJobId;
    if (activeJobId != null) {
      final job = widget.session.backgroundScheduler.job(activeJobId);
      if (job != null && job.status.isActive) {
        widget.session.professional.backgroundCoordinator.cancel(activeJobId);
      }
    }
    _archivePath.dispose();
    _unpackDir.dispose();
    super.dispose();
  }

  Future<void> _run({required bool unpack}) async {
    final port = widget.port;
    if (port == null ||
        _phase == _ArchiveUiPhase.running ||
        _phase == _ArchiveUiPhase.cancelling) {
      return;
    }
    final session = widget.session;
    if (!unpack &&
        session.hasActivePanelSession &&
        session.activePanelSessionHasChanges) {
      setState(() {
        _phase = _ArchiveUiPhase.failed;
        _outcome = WorkbenchArchiveUiOutcome(
          ok: false,
          errorCode: 'ARCHIVE_UNAPPLIED_PANEL_SESSION',
          errorDetail: _t.archiveErrUnappliedEdits,
        );
      });
      return;
    }
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    final archivePath = _archivePath.text.trim();
    final unpackDir = _unpackDir.text.trim();
    if (unpack &&
        isArchiveDestinationConflictingWithProjectRoot(
          unpackDir,
          session.projectRoot,
        )) {
      setState(() {
        _phase = _ArchiveUiPhase.failed;
        _outcome = WorkbenchArchiveUiOutcome(
          ok: false,
          errorCode: 'ARCHIVE_DESTINATION_IN_USE',
          errorDetail:
              _t.archiveErrRootOverlap,
        );
      });
      return;
    }
    final mode = _mode;
    final signal = WorkbenchArchiveCancelSignal();
    session.ensureBackgroundSchedulerReady();
    final scheduler = session.backgroundScheduler;
    final coordinator = session.professional.backgroundCoordinator;
    final nowUtc = session.backgroundSchedulerClock().toUtc();

    String? archiveJobId;
    Future<WorkbenchArchiveUiOutcome>? inFlightPortFuture;
    var discardedDueToProjectSwitch = false;

    bool isCanceledOrStale() => isBackgroundJobCanceledOrStale(
      session,
      archiveJobId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
    );

    void cancelIfActive() {
      final id = archiveJobId;
      if (id == null) return;
      final job = scheduler.job(id);
      if (job != null && job.status.isActive) {
        coordinator.cancel(id);
      }
    }

    setState(() {
      _signal = signal;
      _activeJobId = null;
      _inFlightPortFuture = null;
      _waitingForSchedule = true;
      _unpacking = unpack;
      _phase = _ArchiveUiPhase.running;
      _progress = null;
      _outcome = null;
      _copied = false;
    });

    void onProgress(WorkbenchArchiveUiProgress p) {
      if (isCanceledOrStale()) {
        signal.cancel();
      }
      final id = archiveJobId;
      if (id != null) {
        final job = scheduler.job(id);
        if (job != null && job.status == BackgroundMediaJobStatus.running) {
          final ratio = p.entriesTotal > 0
              ? (p.entriesCompleted / p.entriesTotal).clamp(0.0, 1.0)
              : 0.0;
          scheduler.updateProgress(
            id,
            ratio,
            indeterminate: p.entriesTotal <= 0,
          );
        }
      }
      if (!mounted || !identical(_signal, signal)) return;
      setState(() => _progress = p);
    }

    try {
      final outcome = await coordinator.runScheduled<WorkbenchArchiveUiOutcome>(
        BackgroundMediaJobRequest(
          fingerprint:
              'archive:${unpack ? 'unpack' : 'pack'}:${nowUtc.microsecondsSinceEpoch}',
          priority: MediaJobPriority.playheadDirtyPrerender,
          kind: BackgroundTaskKind.projectArchive,
          userInitiated: true,
          writeLocks: const {'archive:write'},
          estimatedBytes: 1024 * 1024,
          createdAt: nowUtc,
          metadata: {
            'operation': unpack ? 'unpack' : 'pack',
            'titleZh': _ArchivePanelI18n.zhJobTitle(unpack),
          },
        ),
        (context) async {
          archiveJobId = context.job.jobId;
          _activeJobId = archiveJobId;

          context.cancellationToken.addListener(() {
            if (isTrueBackgroundTaskCancelReason(
              context.cancellationToken.reason,
            )) {
              signal.cancel();
              if (inFlightPortFuture != null &&
                  mounted &&
                  identical(_signal, signal) &&
                  _phase == _ArchiveUiPhase.running) {
                setState(() {
                  _phase = _ArchiveUiPhase.cancelling;
                  _copied = false;
                });
              }
            }
          });

          if (inFlightPortFuture == null) {
            if (signal.isCancelled ||
                isTrueBackgroundTaskCancelReason(
                  context.cancellationToken.reason,
                ) ||
                isCanceledOrStale()) {
              signal.cancel();
              cancelIfActive();
              throw ScheduledTaskCanceledException(
                context.job.jobId,
                'ARCHIVE_CANCELLED',
              );
            }
            if (mounted && identical(_signal, signal) && _waitingForSchedule) {
              setState(() => _waitingForSchedule = false);
            }
            final future = () async {
              try {
                return unpack
                    ? await port.unpack(
                        archivePath: archivePath,
                        destinationDirectory: unpackDir,
                        cancelSignal: signal,
                        onProgress: onProgress,
                      )
                    : (_onlyUsedAssets &&
                              port is WorkbenchArchiveUnusedAssetOptionPort)
                          ? await (port as WorkbenchArchiveUnusedAssetOptionPort)
                                .packWithUnusedAssetOption(
                                  projectJson: session.toCommittedProjectJson(),
                                  destinationPath: archivePath,
                                  mode: mode,
                                  cancelSignal: signal,
                                  onProgress: onProgress,
                                  runtimeSourcePaths: session
                                      .runtimeSourcePathsForArchive(),
                                  includeUnusedAssets: false,
                                )
                          : await port.pack(
                              projectJson: session.toCommittedProjectJson(),
                              destinationPath: archivePath,
                              mode: mode,
                              cancelSignal: signal,
                              onProgress: onProgress,
                              runtimeSourcePaths: session
                                  .runtimeSourcePathsForArchive(),
                            );
              } catch (e) {
                return WorkbenchArchiveUiOutcome(
                  ok: false,
                  errorCode: 'ARCHIVE_FAILED',
                  errorDetail: '$e',
                );
              }
            }();
            inFlightPortFuture = future;
            _inFlightPortFuture = future;
          }

          final outcome = await inFlightPortFuture!;
          final switchedProject =
              session.boundDraftId != startDraftId ||
              session.projectGeneration != startGeneration;
          if (signal.isCancelled ||
              outcome.errorCode == 'ARCHIVE_CANCELLED' ||
              isTrueBackgroundTaskCancelReason(
                context.cancellationToken.reason,
              ) ||
              isCanceledOrStale()) {
            if (unpack && outcome.ok && !signal.isCancelled && switchedProject) {
              discardedDueToProjectSwitch = true;
            }
            signal.cancel();
            cancelIfActive();
            throw ScheduledTaskCanceledException(
              context.job.jobId,
              'ARCHIVE_CANCELLED',
            );
          }
          if (!outcome.ok) {
            throw _ArchiveOutcomeFailureException(outcome);
          }
          return outcome;
        },
        supportsCooperativePause: true,
        retryOnFailure: false,
        onJobEnqueued: (id) {
          archiveJobId = id;
          _activeJobId = id;
        },
      );

      if (!mounted || !identical(_signal, signal)) return;
      final switchedProject =
          session.boundDraftId != startDraftId ||
          session.projectGeneration != startGeneration;
      if (unpack && (signal.isCancelled || switchedProject)) {
        setState(() {
          _waitingForSchedule = false;
          _phase = _ArchiveUiPhase.cancelled;
          _outcome = switchedProject
              ? WorkbenchArchiveUiOutcome(
                  ok: false,
                  errorCode: 'ARCHIVE_DISCARDED',
                  errorDetail: _t.archiveErrProjectSwitched,
                )
              : outcome;
        });
        return;
      }
      setState(() {
        _waitingForSchedule = false;
        _outcome = outcome;
        _phase = _ArchiveUiPhase.done;
      });
      if (unpack) {
        widget.onUnpacked?.call(outcome);
      }
    } on _ArchiveOutcomeFailureException catch (e) {
      if (!mounted || !identical(_signal, signal)) return;
      setState(() {
        _waitingForSchedule = false;
        _outcome = e.outcome;
        _phase = _ArchiveUiPhase.failed;
      });
    } on ScheduledTaskCanceledException {
      if (inFlightPortFuture != null) {
        signal.cancel();
        if (mounted &&
            identical(_signal, signal) &&
            _phase != _ArchiveUiPhase.cancelling) {
          setState(() {
            _waitingForSchedule = false;
            _phase = _ArchiveUiPhase.cancelling;
            _copied = false;
          });
        }
        try {
          await inFlightPortFuture;
        } catch (_) {}
      }
      if (!mounted || !identical(_signal, signal)) return;
      final switchedProject =
          session.boundDraftId != startDraftId ||
          session.projectGeneration != startGeneration;
      setState(() {
        _waitingForSchedule = false;
        _phase = _ArchiveUiPhase.cancelled;
        if (discardedDueToProjectSwitch || (unpack && switchedProject)) {
          _outcome = WorkbenchArchiveUiOutcome(
            ok: false,
            errorCode: 'ARCHIVE_DISCARDED',
            errorDetail: _t.archiveErrProjectSwitched,
          );
        }
      });
    } finally {
      if (identical(_signal, signal)) {
        _activeJobId = null;
        _inFlightPortFuture = null;
      }
    }
  }

  void _cancel() {
    final signal = _signal;
    if (signal == null || _phase != _ArchiveUiPhase.running) return;
    signal.cancel();
    final activeJobId = _activeJobId;
    if (activeJobId != null) {
      final job = widget.session.backgroundScheduler.job(activeJobId);
      if (job != null && job.status.isActive) {
        widget.session.professional.backgroundCoordinator.cancel(activeJobId);
      }
    }
    if (_inFlightPortFuture != null) {
      setState(() {
        _phase = _ArchiveUiPhase.cancelling;
        _copied = false;
      });
    }
  }

  Future<void> _copySummary(int offlineCount) async {
    final summary = StreamingArchivePanel.buildDeterministicSummaryText(
      mode: _mode,
      archivePath: _archivePath.text,
      unpackDirectory: _unpackDir.text,
      offlineCount: offlineCount,
      phase: _phase.name,
      outcome: _outcome,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    setState(() => _copied = true);
    widget.onSummaryCopied?.call();
  }

  _ArchivePanelI18n get _t => _ArchivePanelI18n.of(context);

  String _modeLabel(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals => _t.archiveModeOriginals,
    WorkbenchArchiveUiMode.proxies => _t.archiveModeProxies,
    WorkbenchArchiveUiMode.linked => _t.archiveModeLinked,
  };

  String _modeHint(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals => _t.archiveHintOriginals,
    WorkbenchArchiveUiMode.proxies => _t.archiveHintProxies,
    WorkbenchArchiveUiMode.linked => _t.archiveHintLinked,
  };

  String _phaseBadgeLabel(int offlineCount, {required bool hasPort}) =>
      switch (_phase) {
        _ArchiveUiPhase.idle =>
          !hasPort
              ? _t.archiveStatusUnconfigured(_modeLabel(_mode))
              : offlineCount > 0
              ? _t.archiveStatusOffline(_modeLabel(_mode), offlineCount)
              : _t.archiveStatusStandby(_modeLabel(_mode)),
        _ArchiveUiPhase.running =>
          _waitingForSchedule ? _t.archivePhaseWaiting : (_unpacking ? _t.archivePhaseUnpacking : _t.archivePhasePacking),
        _ArchiveUiPhase.cancelling => _t.archivePhaseCancelling,
        _ArchiveUiPhase.done => _unpacking ? _t.archivePhaseUnpackDone : _t.archivePhasePackDone,
        _ArchiveUiPhase.failed => _t.archivePhaseFailed,
        _ArchiveUiPhase.cancelled => _t.archivePhaseCancelled,
      };

  int _phaseBadgeColor(int offlineCount, {required bool hasPort}) {
    final palette = EditingBayPalette.of(context);
    return switch (_phase) {
      _ArchiveUiPhase.idle =>
        !hasPort
            ? palette.textSecondary
            : offlineCount > 0
            ? palette.statusWarn
            : palette.statusInfo,
      _ArchiveUiPhase.running || _ArchiveUiPhase.cancelling =>
        palette.statusInfo,
      _ArchiveUiPhase.done => palette.statusOk,
      _ArchiveUiPhase.failed => palette.statusError,
      _ArchiveUiPhase.cancelled => palette.textSecondary,
    };
  }

  String _failureText(WorkbenchArchiveUiOutcome o) {
    final code = o.errorCode ?? 'ARCHIVE_FAILED';
    final detail = o.errorDetail;
    final suffix = detail == null || detail.isEmpty ? '' : '（$detail）';
    return switch (code) {
      'ARCHIVE_CHECKSUM_MISMATCH' =>
        _t.archiveErrChecksum,
      'ARCHIVE_MISSING_SOURCE' =>
        _t.archiveErrMissingSource(suffix),
      'ARCHIVE_PATH_SYNC_FAILED' =>
        _t.archiveErrPathSync,
      'ARCHIVE_PATH_TRAVERSAL' || 'ARCHIVE_UNSAFE_ENTRY' =>
        _t.archiveErrUnsafePath(code),
      _ => _t.archiveErrGeneric(code, suffix),
    };
  }

  ButtonStyle get _touch => TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
  );

  Widget _semanticCard({
    required int borderColor,
    required Widget child,
  }) {
    final palette = EditingBayPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: Color(palette.surface),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Color(borderColor)),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
        child: Padding(padding: const EdgeInsets.all(8), child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final port = widget.port;
    final running =
        _phase == _ArchiveUiPhase.running ||
        _phase == _ArchiveUiPhase.cancelling;
    final outcome = _outcome;
    final progress = _progress;
    final offline = [
      for (final e in widget.session.media)
        if (e.offline) e.name,
      for (final c in widget.session.captionSidecars)
        if (c.offline) c.id,
    ];
    final badgeColor = _phaseBadgeColor(offline.length, hasPort: port != null);
    final packEnabled = port != null && !running;
    final cancelEnabled = _phase != _ArchiveUiPhase.cancelling;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Material(
        key: StreamingArchivePanel.panelKey,
        color: Color(palette.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Color(palette.hairline)),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MergeSemantics(
                    key: StreamingArchivePanel.toggleKey,
                    child: Semantics(
                      button: true,
                      enabled: true,
                      selected: _expanded,
                      child: TextButton.icon(
                        style: _touch,
                        onPressed: () => setState(() {
                          _expanded = !_expanded;
                          _copied = false;
                        }),
                        icon: Icon(
                          _expanded
                              ? Icons.expand_less
                              : Icons.inventory_2_outlined,
                          size: EditingBayTokens.iconSize,
                        ),
                        label: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(_t.archiveTitle, style: TextStyle(color: Color(palette.textPrimary))),
                            Directionality(
                              key: const Key('m65_streaming_archive_technical_ltr'),
                              textDirection: TextDirection.ltr,
                              child: Text(
                                'Archive',
                                style: TextStyle(
                                  color: Color(palette.textSecondary),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Directionality(
                              key: const Key('c48-archive-technical-ltr'),
                              textDirection: TextDirection.ltr,
                              child: Text(
                                '.zip',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(palette.textSecondary),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    key: StreamingArchivePanel.statusBadgeKey,
                    container: true,
                    liveRegion: true,
                    child: Material(
                      color: Color(palette.surface),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: Color(badgeColor)),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          _phaseBadgeLabel(
                            offline.length,
                            hasPort: port != null,
                          ),
                          style: TextStyle(
                            color: Color(badgeColor),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_expanded) ...[
                if (port == null)
                  _semanticCard(
                    borderColor: palette.hairline,
                    child: Text(
                      _t.archiveUnavailable,
                      key: StreamingArchivePanel.unavailableKey,
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final m in WorkbenchArchiveUiMode.values)
                      MergeSemantics(
                        key: StreamingArchivePanel.modeKey(m),
                        child: Semantics(
                          button: true,
                          enabled: !running,
                          selected: _mode == m,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                EditingBayTokens.minTouch,
                                EditingBayTokens.minTouch,
                              ),
                              backgroundColor: _mode == m
                                  ? Color(palette.accent)
                                  : Color(palette.surface),
                              foregroundColor: _mode == m
                                  ? Color(palette.onAccent)
                                  : Color(palette.textPrimary),
                              side: BorderSide(
                                color: _mode == m
                                    ? Color(palette.accent)
                                    : Color(palette.hairline),
                              ),
                            ),
                            onPressed: running
                                ? null
                                : () => setState(() {
                                    _mode = m;
                                    _copied = false;
                                  }),
                            child: Text(_modeLabel(m)),
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _modeHint(_mode),
                    key: StreamingArchivePanel.modeHintKey,
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MergeSemantics(
                        child: Semantics(
                          toggled: _supportsOnlyUsedAssets && _onlyUsedAssets,
                          enabled: !running && _supportsOnlyUsedAssets,
                          child: InkWell(
                            key: StreamingArchivePanel.onlyUsedAssetsKey,
                            onTap: running || !_supportsOnlyUsedAssets
                                ? null
                                : () => setState(() {
                                    _onlyUsedAssets = !_onlyUsedAssets;
                                    _copied = false;
                                  }),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: EditingBayTokens.minTouch,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Checkbox(
                                    value:
                                        _supportsOnlyUsedAssets &&
                                        _onlyUsedAssets,
                                    onChanged:
                                        running || !_supportsOnlyUsedAssets
                                        ? null
                                        : (v) => setState(() {
                                            _onlyUsedAssets = v ?? false;
                                            _copied = false;
                                          }),
                                  ),
                                  Flexible(
                                    child: Text(
                                      _t.archiveOnlyUsedLabel,
                                      style: TextStyle(
                                        color: Color(
                                          palette.textPrimary,
                                        ),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (widget.port != null && !_supportsOnlyUsedAssets)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, bottom: 2),
                          child: Text(
                            _t.archiveOnlyUsedUnsupported,
                            key: StreamingArchivePanel.onlyUsedUnsupportedKey,
                            style: TextStyle(
                              color: Color(palette.textSecondary),
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                TextField(
                  key: StreamingArchivePanel.pathFieldKey,
                  controller: _archivePath,
                  enabled: !running,
                  decoration: InputDecoration(labelText: _t.archivePathFieldLabel),
                ),
                TextField(
                  key: StreamingArchivePanel.unpackDirFieldKey,
                  controller: _unpackDir,
                  enabled: !running,
                  decoration: InputDecoration(labelText: _t.archiveUnpackDirFieldLabel),
                ),
                if (offline.isNotEmpty)
                  _semanticCard(
                    borderColor: palette.statusWarn,
                    child: Text(
                      _t.archiveOfflineWarning(offline.length, offline.join('、')),
                      key: StreamingArchivePanel.offlineWarningKey,
                      style: TextStyle(
                        color: Color(palette.statusWarn),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MergeSemantics(
                      key: StreamingArchivePanel.packButtonKey,
                      child: Semantics(
                        button: true,
                        enabled: packEnabled,
                        selected: running && !_unpacking,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                          ),
                          onPressed: !packEnabled
                              ? null
                              : () => unawaited(_run(unpack: false)),
                          child: Text(_t.archivePackBtn),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      key: StreamingArchivePanel.unpackButtonKey,
                      child: Semantics(
                        button: true,
                        enabled: packEnabled,
                        selected: running && _unpacking,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                          ),
                          onPressed: !packEnabled
                              ? null
                              : () => unawaited(_run(unpack: true)),
                          child: Text(_t.archiveUnpackBtn),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      key: StreamingArchivePanel.copySummaryButtonKey,
                      child: Semantics(
                        button: true,
                        enabled: true,
                        selected: _copied,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                          ),
                          onPressed: () =>
                              unawaited(_copySummary(offline.length)),
                          icon: const Icon(
                            Icons.copy_all_outlined,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: Text(_t.archiveCopySummaryBtn),
                        ),
                      ),
                    ),
                    if (running)
                      MergeSemantics(
                        key: StreamingArchivePanel.cancelButtonKey,
                        child: Semantics(
                          button: true,
                          enabled: cancelEnabled,
                          selected: _phase == _ArchiveUiPhase.cancelling,
                          child: TextButton(
                            style: _touch,
                            onPressed: cancelEnabled ? _cancel : null,
                            child: Text(_t.archiveCancelBtn),
                          ),
                        ),
                      ),
                    if (_copied)
                      Semantics(
                        key: StreamingArchivePanel.copiedBadgeKey,
                        container: true,
                        liveRegion: true,
                        child: Material(
                          color: Color(palette.surface),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            side: BorderSide(
                              color: Color(palette.statusOk),
                            ),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              _t.archiveCopiedBadge,
                              style: TextStyle(
                                color: Color(palette.statusOk),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (running) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    key: StreamingArchivePanel.progressKey,
                    value: progress?.fraction,
                  ),
                  Text(
                    _phase == _ArchiveUiPhase.cancelling
                        ? _t.archiveCancellingProgress
                        : _waitingForSchedule
                        ? _t.archiveWaitingProgress
                        : _t.archiveRunningProgress(_unpacking, progress == null ? '' : ' · ${progress.phase} ${progress.entriesCompleted}/${progress.entriesTotal}'),
                    key: StreamingArchivePanel.progressTextKey,
                  ),
                ],
                if (_phase == _ArchiveUiPhase.cancelled)
                  _semanticCard(
                    borderColor: palette.hairline,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        (outcome?.errorDetail != null &&
                                outcome!.errorDetail!.isNotEmpty)
                            ? outcome.errorDetail!
                            : _t.archiveCancelledNotice,
                        key: StreamingArchivePanel.cancelledKey,
                      ),
                    ),
                  ),
                if (_phase == _ArchiveUiPhase.failed && outcome != null)
                  _semanticCard(
                    borderColor: palette.statusError,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        _failureText(outcome),
                        key: StreamingArchivePanel.errorKey,
                        style: TextStyle(
                          color: Color(palette.statusError),
                        ),
                      ),
                    ),
                  ),
                if (_phase == _ArchiveUiPhase.done && outcome != null)
                  _semanticCard(
                    borderColor: palette.statusOk,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        _t.archiveDoneSummary(_unpacking, outcome.outputPath ?? '', outcome.deduplicatedCount),
                        key: StreamingArchivePanel.resultKey,
                        style: TextStyle(
                          color: Color(palette.statusOk),
                        ),
                      ),
                    ),
                  ),
                if (_phase == _ArchiveUiPhase.done &&
                    outcome != null &&
                    outcome.ok &&
                    outcome.excludedUnusedAssetCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _t.archiveExcludedUnused(outcome.excludedUnusedAssetCount, _formatBytes(outcome.excludedUnusedAssetBytes)),
                        key: StreamingArchivePanel.excludedUnusedKey,
                        style: TextStyle(
                          color: Color(palette.accent),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                if (outcome != null &&
                    outcome.missingExternalRefs.isNotEmpty &&
                    _phase != _ArchiveUiPhase.cancelled)
                  _semanticCard(
                    borderColor: palette.statusWarn,
                    child: Column(
                      key: StreamingArchivePanel.missingListKey,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _t.archiveMissingRefsHeader(outcome.missingExternalRefs.length),
                          style: TextStyle(
                            color: Color(palette.statusWarn),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        for (final ref in outcome.missingExternalRefs)
                          Text(
                            '· $ref',
                            key: StreamingArchivePanel.missingItemKey(ref),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


final class _ArchivePanelI18n {
  const _ArchivePanelI18n(this.tag);

  static String zhJobTitle(bool unpack) => unpack ? '解包工程归档' : '打包工程归档';
  final String tag;

  static _ArchivePanelI18n of(BuildContext context) {
    var tag = 'zh-CN';
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is InheritedNotifier && element is InheritedElement) {
        final notifier = widget.notifier;
        if (notifier != null) {
          try {
            final dynamic loc = (notifier as dynamic).locale;
            if (loc is Enum) {
              context.dependOnInheritedElement(element);
              tag = switch (loc.index) {
                0 => 'en',
                1 => 'zh-CN',
                2 => 'ja',
                3 => 'es',
                4 => 'ar',
                _ => 'zh-CN',
              };
              return false;
            }
          } on NoSuchMethodError {
            // Different InheritedNotifier; keep walking ancestors.
          }
        }
      }
      return true;
    });
    return _ArchivePanelI18n(tag);
  }

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) => switch (tag) {
    'en' => en,
    'ja' => ja,
    'es' => es,
    'ar' => ar,
    _ => zh,
  };

  String get archiveTitle => _pick(zh: '工程归档 / 解包', en: 'Project Archive / Unpack', ja: 'プロジェクト書庫 / 展開', es: 'Archivar / Desempaquetar proyecto', ar: 'أرشفة / فك حزمة المشروع');
  String get archiveUnavailable => _pick(zh: '此平台未配置归档服务；不生成演示归档', en: 'Archive service not configured on this platform; no demo archive generated', ja: 'この環境では書庫サービス未設定；デモ書庫は生成しません', es: 'Servicio de archivo no configurado en esta plataforma; sin archivo de demostración', ar: 'خدمة الأرشفة غير مهيأة على هذه المنصة؛ لن يتم إنشاء أرشيف تجريبي');
  String get archiveModeOriginals => _pick(zh: '完整原件', en: 'Originals', ja: '原本一式', es: 'Originales', ar: 'الأصول الكاملة');
  String get archiveModeProxies => _pick(zh: '代理', en: 'Proxies', ja: 'プロキシ', es: 'Proxies', ar: 'الوسائط البديلة');
  String get archiveModeLinked => _pick(zh: '仅链接', en: 'Linked Only', ja: 'リンクのみ', es: 'Solo enlaces', ar: 'الروابط فقط');
  String get archiveHintOriginals => _pick(zh: '完整原件模式：打包工程与全部本地源素材；存在离线素材时 fail-closed 拒绝打包。', en: 'Originals mode: packs project and all local source media; fails closed when offline media exist.', ja: '原本モード：プロジェクトと全ローカル原本を梱包；オフライン素材がある場合は fail-closed で拒否します。', es: 'Modo originales: empaqueta el proyecto y todos los medios locales; falla cerrado si hay medios sin conexión.', ar: 'وضع الأصول: يحزم المشروع وكل الوسائط المحلية؛ يرفض بشكل مغلق عند وجود وسائط غير متصلة.');
  String get archiveHintProxies => _pick(zh: '代理模式：打包工程与轻量代理素材，适合移动端或低带宽跨设备接力。', en: 'Proxies mode: packs project with lightweight proxy media for mobile or low-bandwidth handoff.', ja: 'プロキシモード：軽量プロキシ素材と共に梱包し、モバイルや低帯域引き継ぎに最適です。', es: 'Modo proxies: empaqueta el proyecto con medios proxy ligeros para móvil o baja banda.', ar: 'وضع الوسائط البديلة: يحزم المشروع مع وسائط بديلة خفيفة للهاتف أو الشبكات المحدودة.');
  String get archiveHintLinked => _pick(zh: '仅链接模式：仅打包工程并将外部/离线素材列入缺件清单，不复制源媒体。', en: 'Linked-only mode: packs project only and lists external/offline media as missing without copying sources.', ja: 'リンクのみモード：プロジェクトのみ梱包し、外部/オフライン素材を欠品一覧へ記録します。', es: 'Modo solo enlaces: empaqueta solo el proyecto y lista medios externos/sin conexión sin copiar fuentes.', ar: 'وضع الروابط فقط: يحزم المشروع فقط ويدرج الوسائط الخارجية/غير المتصلة في قائمة النواقص دون نسخ المصادر.');
  String archiveStatusUnconfigured(String m) => _pick(zh: '$m · 未配置', en: '$m · Unconfigured', ja: '$m · 未設定', es: '$m · Sin configurar', ar: '$m · غير مهيأ');
  String archiveStatusOffline(String m, int c) => _pick(zh: '$m · 离线 $c', en: '$m · Offline $c', ja: '$m · オフライン $c', es: '$m · Sin conexión $c', ar: '$m · غير متصل $c');
  String archiveStatusStandby(String m) => _pick(zh: '$m · 待命', en: '$m · Ready', ja: '$m · 待機中', es: '$m · Listo', ar: '$m · جاهز');
  String get archivePhaseWaiting => _pick(zh: '等待调度', en: 'Queued', ja: '待機中', es: 'En cola', ar: 'في الانتظار');
  String get archivePhaseUnpacking => _pick(zh: '解包中', en: 'Unpacking', ja: '展開中', es: 'Desempaquetando', ar: 'جارٍ فك الحزمة');
  String get archivePhasePacking => _pick(zh: '打包中', en: 'Packing', ja: '梱包中', es: 'Empaquetando', ar: 'جارٍ التحزيم');
  String get archivePhaseCancelling => _pick(zh: '正在取消', en: 'Cancelling', ja: 'キャンセル中', es: 'Cancelando', ar: 'جارٍ الإلغاء');
  String get archivePhaseUnpackDone => _pick(zh: '解包完成', en: 'Unpack Complete', ja: '展開完了', es: 'Desempaquetado', ar: 'اكتمل فك الحزمة');
  String get archivePhasePackDone => _pick(zh: '归档完成', en: 'Archive Complete', ja: '書庫完了', es: 'Archivado', ar: 'اكتملت الأرشفة');
  String get archivePhaseFailed => _pick(zh: '归档失败', en: 'Archive Failed', ja: '書庫失敗', es: 'Error de archivo', ar: 'فشلت الأرشفة');
  String get archivePhaseCancelled => _pick(zh: '已取消', en: 'Cancelled', ja: 'キャンセル済', es: 'Cancelado', ar: 'تم الإلغاء');
  String get archiveOnlyUsedLabel => _pick(zh: '仅打包时间线在用素材（排除素材箱未使用素材）', en: 'Pack timeline-used assets only (exclude unused bin assets)', ja: 'タイムライン使用中素材のみ梱包（未使用素材を除外）', es: 'Empaquetar solo medios usados en la línea de tiempo (excluir no usados)', ar: 'تحزيم الوسائط المستخدمة في المخطط الزمني فقط (استبعاد غير المستخدمة)');
  String get archiveOnlyUsedUnsupported => _pick(zh: '当前归档服务不支持排除未使用素材', en: 'Current archive service does not support excluding unused assets', ja: '現在の書庫サービスは未使用素材の除外に非対応です', es: 'El servicio actual no admite excluir medios sin usar', ar: 'خدمة الأرشفة الحالية لا تدعم استبعاد الوسائط غير المستخدمة');
  String get archivePathFieldLabel => _pick(zh: '归档包路径 (.zip)', en: 'Archive Path (.zip)', ja: '書庫パス (.zip)', es: 'Ruta del archivo (.zip)', ar: 'مسار الأرشيف (.zip)');
  String get archiveUnpackDirFieldLabel => _pick(zh: '解包到目录（新目录）', en: 'Unpack Directory (new folder)', ja: '展開先フォルダ（新規）', es: 'Directorio de destino (nuevo)', ar: 'مجلد فك الحزمة (مجلد جديد)');
  String archiveOfflineWarning(int c, String names) => _pick(zh: '当前离线素材 $c 个：$names。完整原件模式将拒绝打包；仅链接模式会列入外部引用清单。', en: '$c offline asset(s): $names. Originals mode rejects packing; Linked-only mode lists them as external refs.', ja: 'オフライン素材 $c 件：$names。原本モードは梱包を拒否し、リンクのみモードは外部参照に記録します。', es: '$c medio(s) sin conexión: $names. Modo originales rechaza empaquetar; solo enlaces los lista como externos.', ar: '$c وسائط غير متصلة: $names. وضع الأصول يرفض التحزيم؛ وضع الروابط فقط يدرجها كمراجع خارجية.');
  String get archivePackBtn => _pick(zh: '一键归档', en: 'Archive Now', ja: '一括書庫化', es: 'Archivar ahora', ar: 'أرشفة الآن');
  String get archiveUnpackBtn => _pick(zh: '解包归档', en: 'Unpack Archive', ja: '書庫を展開', es: 'Desempaquetar', ar: 'فك الأرشيف');
  String get archiveCopySummaryBtn => _pick(zh: '复制归档摘要', en: 'Copy Archive Summary', ja: '書庫要約をコピー', es: 'Copiar resumen', ar: 'نسخ ملخص الأرشيف');
  String get archiveCancelBtn => _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء');
  String get archiveCopiedBadge => _pick(zh: '已复制归档摘要', en: 'Archive summary copied', ja: '書庫要約をコピー済', es: 'Resumen copiado', ar: 'تم نسخ ملخص الأرشيف');
  String get archiveCancellingProgress => _pick(zh: '正在取消并清理暂存…', en: 'Cancelling and cleaning staging…', ja: 'キャンセルおよび一時ファイル清掃中…', es: 'Cancelando y limpiando temporales…', ar: 'جارٍ الإلغاء وتنظيف الملفات المؤقتة…');
  String get archiveWaitingProgress => _pick(zh: '等待调度…', en: 'Waiting for scheduler…', ja: 'スケジュール待機中…', es: 'Esperando programación…', ar: 'في انتظار الجدولة…');
  String get archiveCancelledNotice => _pick(zh: '已取消归档；未生成半成品，暂存文件已清理。', en: 'Archive cancelled; no partial artifact created, staging cleaned.', ja: '書庫化をキャンセルしました；中間成果物はなく一時ファイルを清掃しました。', es: 'Archivo cancelado; sin artefactos parciales, temporales limpiados.', ar: 'تم إلغاء الأرشفة؛ لم يُنشأ ملف جزئي وتم تنظيف الملفات المؤقتة.');
  String archiveExcludedUnused(int c, String b) => _pick(zh: '已排除未使用素材 $c 个 · 节省 $b', en: 'Excluded $c unused asset(s) · saved $b', ja: '未使用素材 $c 件を除外 · $b 節約', es: 'Excluidos $c medios sin usar · ahorrados $b', ar: 'تم استبعاد $c وسائط غير مستخدمة · توفير $b');
  String archiveMissingRefsHeader(int c) => _pick(zh: '缺件 / 外部引用清单（$c）', en: 'Missing / External Refs ($c)', ja: '欠品 / 外部参照一覧（$c）', es: 'Faltantes / Referencias externas ($c)', ar: 'النواقص / المراجع الخارجية ($c)');

  String get archiveErrUnappliedEdits => _pick(zh: '当前面板有未应用的修改，请先应用或取消后再开始归档。', en: 'Unapplied panel edits exist; apply or cancel before archiving.', ja: '未適用の編集があります；適用またはキャンセル後に書庫化してください。', es: 'Hay ediciones sin aplicar; aplique o cancele antes de archivar.', ar: 'توجد تعديلات غير مطبقة؛ طبّقها أو ألغها قبل الأرشفة.');
  String get archiveErrRootOverlap => _pick(zh: '解包目标目录与当前工程根目录重叠，为防止误删已打开工程素材已拦截，请改用独立解包目录。', en: 'Unpack target overlaps current project root; blocked to protect open project media. Use a separate folder.', ja: '展開先が現在のプロジェクトルートと重複しているため保護のため遮断しました；別フォルダを指定してください。', es: 'El destino coincide con la raíz del proyecto; bloqueado por seguridad. Use otra carpeta.', ar: 'مجلد فك الحزمة يتداخل مع جذر المشروع الحالي؛ تم الحظر لحماية الوسائط. استخدم مجلداً منفصلاً.');
  String get archiveErrProjectSwitched => _pick(zh: '工程已切换，本次解包结果已丢弃', en: 'Project switched; unpack result discarded', ja: 'プロジェクト切替により展開結果を破棄しました', es: 'Proyecto cambiado; resultado de desempaquetado descartado', ar: 'تم تبديل المشروع؛ تم تجاهل نتيجة فك الحزمة');
  String get archiveErrChecksum => _pick(zh: '归档校验失败：ARCHIVE_CHECKSUM_MISMATCH。包内文件已被篡改或损坏，已拒绝解包，未写入目标目录。', en: 'Archive verification failed: ARCHIVE_CHECKSUM_MISMATCH. Archive is corrupted; unpack rejected.', ja: '書庫検証失敗：ARCHIVE_CHECKSUM_MISMATCH。破損または改ざんのため展開を拒否しました。', es: 'Error de verificación: ARCHIVE_CHECKSUM_MISMATCH. Archivo dañado; desempaquetado rechazado.', ar: 'فشل التحقق من الأرشيف: ARCHIVE_CHECKSUM_MISMATCH. الملف تالف؛ تم رفض فك الحزمة.');
  String archiveErrMissingSource(String suffix) => _pick(zh: '归档失败：ARCHIVE_MISSING_SOURCE。存在缺失的源素材，未生成不完整的归档包。$suffix', en: 'Archive failed: ARCHIVE_MISSING_SOURCE. Missing source media; incomplete archive not written.$suffix', ja: '書庫失敗：ARCHIVE_MISSING_SOURCE。欠落素材があるため不完全な書庫は生成しませんでした。$suffix', es: 'Error de archivo: ARCHIVE_MISSING_SOURCE. Faltan medios fuente; no se creó archivo incompleto.$suffix', ar: 'فشلت الأرشفة: ARCHIVE_MISSING_SOURCE. توجد وسائط مفقودة؛ لم يُنشأ أرشيف ناقص.$suffix');
  String get archiveErrPathSync => _pick(zh: '归档失败：ARCHIVE_PATH_SYNC_FAILED。时间线路径未能同步为包内相对路径，已整体失败。', en: 'Archive failed: ARCHIVE_PATH_SYNC_FAILED. Could not sync timeline paths to relative archive paths.', ja: '書庫失敗：ARCHIVE_PATH_SYNC_FAILED。タイムライン相対パス同期に失敗しました。', es: 'Error de archivo: ARCHIVE_PATH_SYNC_FAILED. No se sincronizaron las rutas relativas.', ar: 'فشلت الأرشفة: ARCHIVE_PATH_SYNC_FAILED. تعذرت مزامنة مسارات المخطط الزمني النسبية.');
  String archiveErrUnsafePath(String code) => _pick(zh: '归档失败：$code。检测到不安全的包内路径，已拒绝。', en: 'Archive failed: $code. Unsafe archive path detected and rejected.', ja: '書庫失敗：$code。安全でない書庫内パスを検出し拒否しました。', es: 'Error de archivo: $code. Ruta insegura detectada y rechazada.', ar: 'فشلت الأرشفة: $code. تم اكتشاف مسار غير آمن ورفضه.');
  String archiveErrGeneric(String code, String suffix) => _pick(zh: '归档失败：$code$suffix', en: 'Archive failed: $code$suffix', ja: '書庫失敗：$code$suffix', es: 'Error de archivo: $code$suffix', ar: 'فشلت الأرشفة: $code$suffix');
  String archiveRunningProgress(bool unpacking, String detail) => '${unpacking ? archivePhaseUnpacking : archivePhasePacking}$detail';
  String archiveDoneSummary(bool unpacking, String outputPath, int dedup) {
    final base = _pick(zh: '${unpacking ? '解包完成' : '归档完成'}：$outputPath', en: '${unpacking ? 'Unpack complete' : 'Archive complete'}: $outputPath', ja: '${unpacking ? '展開完了' : '書庫完了'}：$outputPath', es: '${unpacking ? 'Desempaquetado' : 'Archivado'}: $outputPath', ar: '${unpacking ? 'اكتمل فك الحزمة' : 'اكتملت الأرشفة'}: $outputPath');
    if (dedup <= 0) return base;
    return '$base${_pick(zh: ' · 去重 $dedup 项', en: ' · $dedup deduplicated', ja: ' · 重複除外 $dedup 件', es: ' · $dedup deduplicados', ar: ' · إزالة تكرار $dedup')}';
  }
}
