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
        _outcome = const WorkbenchArchiveUiOutcome(
          ok: false,
          errorCode: 'ARCHIVE_UNAPPLIED_PANEL_SESSION',
          errorDetail: '当前面板有未应用的修改，请先应用或取消后再开始归档。',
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
        _outcome = const WorkbenchArchiveUiOutcome(
          ok: false,
          errorCode: 'ARCHIVE_DESTINATION_IN_USE',
          errorDetail:
              '解包目标目录与当前工程根目录重叠，为防止误删已打开工程素材已拦截，请改用独立解包目录。',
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
            'titleZh': unpack ? '解包工程归档' : '打包工程归档',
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
              ? const WorkbenchArchiveUiOutcome(
                  ok: false,
                  errorCode: 'ARCHIVE_DISCARDED',
                  errorDetail: '工程已切换，本次解包结果已丢弃',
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
          _outcome = const WorkbenchArchiveUiOutcome(
            ok: false,
            errorCode: 'ARCHIVE_DISCARDED',
            errorDetail: '工程已切换，本次解包结果已丢弃',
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

  String _modeLabel(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals => '完整原件',
    WorkbenchArchiveUiMode.proxies => '代理',
    WorkbenchArchiveUiMode.linked => '仅链接',
  };

  String _modeHint(WorkbenchArchiveUiMode m) => switch (m) {
    WorkbenchArchiveUiMode.originals =>
      '完整原件模式：打包工程与全部本地源素材；存在离线素材时 fail-closed 拒绝打包。',
    WorkbenchArchiveUiMode.proxies =>
      '代理模式：打包工程与轻量代理素材，适合移动端或低带宽跨设备接力。',
    WorkbenchArchiveUiMode.linked =>
      '仅链接模式：仅打包工程并将外部/离线素材列入缺件清单，不复制源媒体。',
  };

  String _phaseBadgeLabel(int offlineCount, {required bool hasPort}) =>
      switch (_phase) {
        _ArchiveUiPhase.idle =>
          !hasPort
              ? '${_modeLabel(_mode)} · 未配置'
              : offlineCount > 0
              ? '${_modeLabel(_mode)} · 离线 $offlineCount'
              : '${_modeLabel(_mode)} · 待命',
        _ArchiveUiPhase.running =>
          _waitingForSchedule ? '等待调度' : (_unpacking ? '解包中' : '打包中'),
        _ArchiveUiPhase.cancelling => '正在取消',
        _ArchiveUiPhase.done => _unpacking ? '解包完成' : '归档完成',
        _ArchiveUiPhase.failed => '归档失败',
        _ArchiveUiPhase.cancelled => '已取消',
      };

  int _phaseBadgeColor(int offlineCount, {required bool hasPort}) =>
      switch (_phase) {
        _ArchiveUiPhase.idle =>
          !hasPort
              ? EditingBayTokens.textSecondary
              : offlineCount > 0
              ? EditingBayTokens.statusWarn
              : EditingBayTokens.statusInfo,
        _ArchiveUiPhase.running || _ArchiveUiPhase.cancelling =>
          EditingBayTokens.statusInfo,
        _ArchiveUiPhase.done => EditingBayTokens.statusOk,
        _ArchiveUiPhase.failed => EditingBayTokens.statusError,
        _ArchiveUiPhase.cancelled => EditingBayTokens.textSecondary,
      };

  String _failureText(WorkbenchArchiveUiOutcome o) {
    final code = o.errorCode ?? 'ARCHIVE_FAILED';
    final detail = o.errorDetail;
    final suffix = detail == null || detail.isEmpty ? '' : '（$detail）';
    return switch (code) {
      'ARCHIVE_CHECKSUM_MISMATCH' =>
        '归档校验失败：ARCHIVE_CHECKSUM_MISMATCH。包内文件已被篡改或损坏，已拒绝解包，未写入目标目录。',
      'ARCHIVE_MISSING_SOURCE' =>
        '归档失败：ARCHIVE_MISSING_SOURCE。存在缺失的源素材，未生成不完整的归档包。$suffix',
      'ARCHIVE_PATH_SYNC_FAILED' =>
        '归档失败：ARCHIVE_PATH_SYNC_FAILED。时间线路径未能同步为包内相对路径，已整体失败。',
      'ARCHIVE_PATH_TRAVERSAL' || 'ARCHIVE_UNSAFE_ENTRY' =>
        '归档失败：$code。检测到不安全的包内路径，已拒绝。',
      _ => '归档失败：$code$suffix',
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
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: const Color(EditingBayTokens.surface),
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
        color: const Color(EditingBayTokens.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(EditingBayTokens.hairline)),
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
                        label: const Text('工程归档 / 解包'),
                      ),
                    ),
                  ),
                  Semantics(
                    key: StreamingArchivePanel.statusBadgeKey,
                    container: true,
                    liveRegion: true,
                    child: Material(
                      color: const Color(EditingBayTokens.surface),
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
                    borderColor: EditingBayTokens.hairline,
                    child: const Text(
                      '此平台未配置归档服务；不生成演示归档',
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
                                  ? const Color(EditingBayTokens.accent)
                                  : const Color(EditingBayTokens.surface),
                              foregroundColor: _mode == m
                                  ? const Color(EditingBayTokens.onAccent)
                                  : const Color(EditingBayTokens.textPrimary),
                              side: BorderSide(
                                color: _mode == m
                                    ? const Color(EditingBayTokens.accent)
                                    : const Color(EditingBayTokens.hairline),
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
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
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
                                  const Flexible(
                                    child: Text(
                                      '仅打包时间线在用素材（排除素材箱未使用素材）',
                                      style: TextStyle(
                                        color: Color(
                                          EditingBayTokens.textPrimary,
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
                            '当前归档服务不支持排除未使用素材',
                            key: StreamingArchivePanel.onlyUsedUnsupportedKey,
                            style: const TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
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
                  decoration: const InputDecoration(labelText: '归档包路径 (.zip)'),
                ),
                TextField(
                  key: StreamingArchivePanel.unpackDirFieldKey,
                  controller: _unpackDir,
                  enabled: !running,
                  decoration: const InputDecoration(labelText: '解包到目录（新目录）'),
                ),
                if (offline.isNotEmpty)
                  _semanticCard(
                    borderColor: EditingBayTokens.statusWarn,
                    child: Text(
                      '当前离线素材 ${offline.length} 个：${offline.join('、')}。完整原件模式将拒绝打包；仅链接模式会列入外部引用清单。',
                      key: StreamingArchivePanel.offlineWarningKey,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusWarn),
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
                          child: const Text('一键归档'),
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
                          child: const Text('解包归档'),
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
                          label: const Text('复制归档摘要'),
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
                            child: const Text('取消'),
                          ),
                        ),
                      ),
                    if (_copied)
                      Semantics(
                        key: StreamingArchivePanel.copiedBadgeKey,
                        container: true,
                        liveRegion: true,
                        child: Material(
                          color: const Color(EditingBayTokens.surface),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            side: const BorderSide(
                              color: Color(EditingBayTokens.statusOk),
                            ),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              '已复制归档摘要',
                              style: TextStyle(
                                color: Color(EditingBayTokens.statusOk),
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
                        ? '正在取消并清理暂存…'
                        : _waitingForSchedule
                        ? '等待调度…'
                        : '${_unpacking ? '解包中' : '打包中'}${progress == null ? '' : ' · ${progress.phase} ${progress.entriesCompleted}/${progress.entriesTotal}'}',
                    key: StreamingArchivePanel.progressTextKey,
                  ),
                ],
                if (_phase == _ArchiveUiPhase.cancelled)
                  _semanticCard(
                    borderColor: EditingBayTokens.hairline,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        (outcome?.errorDetail != null &&
                                outcome!.errorDetail!.isNotEmpty)
                            ? outcome.errorDetail!
                            : '已取消归档；未生成半成品，暂存文件已清理。',
                        key: StreamingArchivePanel.cancelledKey,
                      ),
                    ),
                  ),
                if (_phase == _ArchiveUiPhase.failed && outcome != null)
                  _semanticCard(
                    borderColor: EditingBayTokens.statusError,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        _failureText(outcome),
                        key: StreamingArchivePanel.errorKey,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusError),
                        ),
                      ),
                    ),
                  ),
                if (_phase == _ArchiveUiPhase.done && outcome != null)
                  _semanticCard(
                    borderColor: EditingBayTokens.statusOk,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        '${_unpacking ? '解包完成' : '归档完成'}：${outcome.outputPath ?? ''}'
                        '${outcome.deduplicatedCount > 0 ? ' · 去重 ${outcome.deduplicatedCount} 项' : ''}',
                        key: StreamingArchivePanel.resultKey,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusOk),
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
                        '已排除未使用素材 ${outcome.excludedUnusedAssetCount} 个 · 节省 ${_formatBytes(outcome.excludedUnusedAssetBytes)}',
                        key: StreamingArchivePanel.excludedUnusedKey,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.accent),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                if (outcome != null &&
                    outcome.missingExternalRefs.isNotEmpty &&
                    _phase != _ArchiveUiPhase.cancelled)
                  _semanticCard(
                    borderColor: EditingBayTokens.statusWarn,
                    child: Column(
                      key: StreamingArchivePanel.missingListKey,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '缺件 / 外部引用清单（${outcome.missingExternalRefs.length}）',
                          style: const TextStyle(
                            color: Color(EditingBayTokens.statusWarn),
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
