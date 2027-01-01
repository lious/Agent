import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'media_archive_lut_3panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_relink_handoff_2panels_i18n.dart';
export 'workbench_relink_handoff_2panels_i18n.dart' show A53RelinkHandoffJobKind, WorkbenchRelinkHandoffI18n;
import 'workbench_session.dart';

/// Lists files inside a directory (host injected; UI stays free of dart:io).
typedef DirectoryFileLister = Future<List<String>> Function(String directory);

/// Entry returned by a host-injected recursive directory scanner.
final class RelinkScanEntry {
  const RelinkScanEntry({required this.path, this.sha256, this.bytes});
  final String path;
  final String? sha256; // 'sha256:<hex>', or null when not computed
  final int? bytes;
}

/// Host-injected recursive directory scanner (UI stays free of dart:io).
typedef RecursiveDirectoryScanner = Future<List<RelinkScanEntry>> Function(
  String directory, {
  required bool computeSha256,
});

/// Error raised by host-injected recursive relink scanners.
final class WorkbenchRelinkException implements Exception {
  const WorkbenchRelinkException(this.code, this.messageZh);
  final String code;
  final String messageZh;
  @override
  String toString() => messageZh;
}

/// Host-injected recursive directory scanner that can be cancelled mid-scan.
typedef CancellableRecursiveDirectoryScanner =
    Future<List<RelinkScanEntry>> Function(
      String directory, {
      required bool computeSha256,
      required bool Function() isCancelled,
    });

/// Web-safe root scope through which a desktop host injects recursive relink
/// scanning, cancellation and (optionally) an OS directory picker.
class WorkbenchRelinkHostScope extends InheritedWidget {
  const WorkbenchRelinkHostScope({
    super.key,
    required this.scanner,
    required this.cancellableScanner,
    this.pickDirectory,
    required super.child,
  });

  final RecursiveDirectoryScanner scanner;
  final CancellableRecursiveDirectoryScanner cancellableScanner;
  final Future<String?> Function()? pickDirectory;

  static WorkbenchRelinkHostScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkbenchRelinkHostScope>();

  @override
  bool updateShouldNotify(WorkbenchRelinkHostScope oldWidget) =>
      scanner != oldWidget.scanner ||
      cancellableScanner != oldWidget.cancellableScanner ||
      pickDirectory != oldWidget.pickDirectory;
}

/// In-page offline media panel (CapCut / 剪映 style): marks offline media,
/// offers single 重新链接, 批量同目录重链, 按文件夹递归搜索重连, 替换素材,
/// category filters, and deterministic offline manifest copy, all inline
/// (no dialogs).
class OfflineMediaRelinkPanel extends StatefulWidget {
  const OfflineMediaRelinkPanel({
    super.key,
    required this.session,
    this.probe,
    this.listDirectoryFiles,
    this.onSummaryCopied,
    this.recursiveDirectoryScanner,
    this.onLocateMissingMedia,
  });

  final DesktopWorkbenchSession session;
  final MediaProbe? probe;
  final DirectoryFileLister? listDirectoryFiles;
  final ValueChanged<String>? onSummaryCopied;
  final RecursiveDirectoryScanner? recursiveDirectoryScanner;
  final ValueChanged<String>? onLocateMissingMedia;

  static const Key panelKey = Key('offline-relink-panel');
  static const Key titleKey = Key('offline-relink-title');
  static const Key noProbeNoticeKey = Key('offline-relink-no-probe-notice');
  static const Key filterEmptyKey = Key('offline-relink-filter-empty');
  static const Key inlineInputKey = Key('offline-relink-inline-input');
  static const Key pathFieldKey = Key('offline-relink-path-field');
  static const Key cancelButtonKey = Key('offline-relink-cancel');
  static const Key confirmButtonKey = Key('offline-relink-confirm');
  static const Key batchRelinkButtonKey = Key('offline-batch-relink');
  static const Key filterAllKey = Key('offline-relink-filter-all');
  static const Key filterMediaKey = Key('offline-relink-filter-media');
  static const Key filterCaptionsKey = Key('offline-relink-filter-captions');
  static const Key statusBadgeKey = Key('offline-relink-status-badge');
  static const Key copySummaryButtonKey = Key('offline-relink-copy-summary');
  static const Key copiedBadgeKey = Key('offline-relink-copied-badge');
  static const Key messageKey = Key('offline-relink-message');

  static Key rowKeyFor(String mediaId) => Key('offline-relink-row-$mediaId');
  static Key relinkButtonKeyFor(String mediaId) =>
      Key('offline-relink-$mediaId');
  static Key replaceButtonKeyFor(String mediaId) =>
      Key('offline-replace-$mediaId');
  static Key captionKeyFor(String captionId) =>
      Key('offline-caption-$captionId');
  static const Key recursiveRelinkButtonKey = Key('offline-recursive-relink');
  static const Key recursiveVerifyHashKey = Key(
    'offline-recursive-verify-hash',
  );
  static const Key recursivePreviewKey = Key('offline-recursive-preview');
  static const Key recursiveApplyButtonKey = Key('offline-recursive-apply');
  static Key recursiveMatchKeyFor(String mediaId) =>
      Key('offline-recursive-match-$mediaId');
  static Key recursiveUnmatchedKeyFor(String mediaId) =>
      Key('offline-recursive-unmatched-$mediaId');
  static Key recursiveIncludeKeyFor(String mediaId) =>
      Key('offline-recursive-include-$mediaId');
  static Key locateButtonKeyFor(String mediaId) =>
      Key('offline-locate-$mediaId');
  static const Key recursivePickDirectoryKey = Key(
    'offline-recursive-pick-directory',
  );
  static const Key recursiveUnsupportedKey = Key(
    'offline-recursive-relink-unsupported',
  );

  static const String permanentHonestyLocks =
      'directRtcAvailable=false; sixPlatformVerified=false; '
      'physicalPresentationVerified=false; previewExportConsistent=false; '
      'captionBurnIn=false';

  /// Pure deterministic offline manifest summary (zero timestamps).
  static String buildDeterministicOfflineSummaryText({
    required List<MediaBinEntry> offlineMedia,
    required List<WorkbenchCaptionSidecar> offlineCaptions,
    required bool hasMediaProbe,
    required bool hasDirectoryLister,
    String? boundDraftId,
    String? lastMessage,
  }) {
    final lines = <String>[
      'draft=${boundDraftId ?? 'unbound'}; '
          'offlineMedia=${offlineMedia.length}; '
          'offlineCaptions=${offlineCaptions.length}; '
          'hasMediaProbe=$hasMediaProbe; '
          'hasDirectoryLister=$hasDirectoryLister',
      for (final e in offlineMedia) 'media:${e.id}|${e.type.name}|${e.name}',
      for (final c in offlineCaptions) 'caption:${c.id}|${c.format}',
      if (lastMessage != null && lastMessage.isNotEmpty)
        'lastMessage=$lastMessage',
      permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  @override
  State<OfflineMediaRelinkPanel> createState() =>
      _OfflineMediaRelinkPanelState();
}

enum _PathAction { relink, replace, batchDirectory, recursiveDirectory }

final class _RecursiveMatchItem {
  _RecursiveMatchItem({
    required this.mediaId,
    required this.mediaName,
    required this.candidatePath,
    required this.relativePath,
    required this.reason,
    required this.multipleNameMatches,
  });

  final String mediaId;
  final String mediaName;
  final String candidatePath;
  final String relativePath;
  final String reason;
  final bool multipleNameMatches;
  bool included = true;
}

final class _RecursiveUnmatchedItem {
  const _RecursiveUnmatchedItem({
    required this.mediaId,
    required this.mediaName,
    required this.reason,
  });

  final String mediaId;
  final String mediaName;
  final String reason;
}

final class _RecursiveRelinkPreview {
  const _RecursiveRelinkPreview({
    required this.directory,
    required this.verifyHash,
    required this.startDraftId,
    required this.startGeneration,
    required this.matches,
    required this.unmatched,
  });

  final String directory;
  final bool verifyHash;
  final String? startDraftId;
  final int startGeneration;
  final List<_RecursiveMatchItem> matches;
  final List<_RecursiveUnmatchedItem> unmatched;
}

enum _OfflineFilter { all, media, captions }

class _OfflineMediaRelinkPanelState extends State<OfflineMediaRelinkPanel> {
  MediaArchiveLut3PanelsStrings get _t =>
      MediaArchiveLut3PanelsStrings.of(context);
  final _input = TextEditingController();
  _PathAction? _action;
  _OfflineFilter _filter = _OfflineFilter.all;
  String? _targetId;
  String? _message;
  bool _messageIsError = false;
  bool _copiedSummary = false;
  bool _busy = false;
  bool _recursiveVerifyHash = true;
  _RecursiveRelinkPreview? _recursivePreview;
  WorkbenchRelinkHostScope? _hostScope;
  bool _scopeResolved = false;
  int _scanEpoch = 0;
  bool _scanCancelled = false;
  bool _recursiveScanInFlight = false;
  String? _scanStartDraftId;
  int? _scanStartGeneration;

  bool get _hasRecursiveScanner =>
      widget.recursiveDirectoryScanner != null || _hostScope != null;

  bool _scanIsCancelled(int epoch) =>
      _scanCancelled ||
      epoch != _scanEpoch ||
      !mounted ||
      widget.session.boundDraftId != _scanStartDraftId ||
      widget.session.projectGeneration != _scanStartGeneration;

  void _invalidateRunningScan() {
    if (_recursiveScanInFlight) {
      _scanCancelled = true;
      _scanEpoch++;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = WorkbenchRelinkHostScope.maybeOf(context);
    if (_scopeResolved &&
        widget.recursiveDirectoryScanner == null &&
        (next?.scanner != _hostScope?.scanner ||
            next?.cancellableScanner != _hostScope?.cancellableScanner)) {
      _invalidateRunningScan();
      _recursivePreview = null;
    }
    _hostScope = next;
    _scopeResolved = true;
  }

  static String _baseName(String path) {
    final normalized = path.replaceAll(String.fromCharCode(92), '/');
    final idx = normalized.lastIndexOf('/');
    return idx < 0 ? normalized : normalized.substring(idx + 1);
  }

  static String _relativeToRoot(String root, String fullPath) {
    final normRoot = root.replaceAll(String.fromCharCode(92), '/');
    final normFull = fullPath.replaceAll(String.fromCharCode(92), '/');
    final prefix = normRoot.endsWith('/') ? normRoot : '$normRoot/';
    if (normFull.startsWith(prefix)) {
      return normFull.substring(prefix.length);
    }
    return normFull;
  }

  static String _normalizeSha256(String raw) {
    final trimmed = raw.trim().toLowerCase();
    return trimmed.startsWith('sha256:') ? trimmed.substring(7) : trimmed;
  }

  @override
  void didUpdateWidget(covariant OfflineMediaRelinkPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_copiedSummary &&
        (oldWidget.session != widget.session ||
            oldWidget.probe != widget.probe ||
            oldWidget.listDirectoryFiles != widget.listDirectoryFiles)) {
      _copiedSummary = false;
    }
    if (oldWidget.session != widget.session ||
        oldWidget.recursiveDirectoryScanner !=
            widget.recursiveDirectoryScanner) {
      _invalidateRunningScan();
      _recursivePreview = null;
    }
  }

  @override
  void dispose() {
    _scanCancelled = true;
    _scanEpoch++;
    _input.dispose();
    super.dispose();
  }

  void _cancelRunningRecursiveScan() {
    if (!_recursiveScanInFlight) return;
    setState(() {
      _scanCancelled = true;
      _scanEpoch++;
      _recursivePreview = null;
      _message = _t.relinkMsgRecursiveCancelled;
      _messageIsError = true;
    });
  }

  Future<void> _pickRecursiveDirectory() async {
    final picker = _hostScope?.pickDirectory;
    if (picker == null || widget.recursiveDirectoryScanner != null) return;
    final session = widget.session;
    final draft = session.boundDraftId;
    final generation = session.projectGeneration;
    String? picked;
    try {
      picked = await picker();
    } catch (_) {
      if (!mounted ||
          widget.session != session ||
          session.boundDraftId != draft ||
          session.projectGeneration != generation) {
        return;
      }
      setState(() {
        _message = _t.relinkMsgFolderPickerFailed;
        _messageIsError = true;
      });
      return;
    }
    if (!mounted ||
        widget.session != session ||
        session.boundDraftId != draft ||
        session.projectGeneration != generation) {
      return;
    }
    if (picked == null || picked.trim().isEmpty) {
      return;
    }
    setState(() {
      _input.text = picked!.trim();
    });
  }

  void _locateMissingMedia(String mediaId) {
    final explicit = widget.onLocateMissingMedia;
    if (explicit != null) {
      explicit(mediaId);
      return;
    }
    final matches =
        [
          for (final c in widget.session.clips)
            if (c.assetId == mediaId) c,
        ]..sort((a, b) {
          final byStart = a.startUs.compareTo(b.startUs);
          return byStart != 0 ? byStart : a.id.compareTo(b.id);
        });
    if (matches.isEmpty) {
      setState(() {
        _message = _t.relinkMsgNotOnTimeline;
        _messageIsError = true;
      });
      return;
    }
    widget.session.selectClip(matches.first.id);
    widget.session.scrubTo(matches.first.startUs);
    setState(() {
      _message = _t.relinkMsgLocatedOnTimeline;
      _messageIsError = false;
    });
  }

  void _setFilter(_OfflineFilter next) {
    if (_filter == next && !_copiedSummary) return;
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  void _open(_PathAction action, [String? id]) {
    setState(() {
      _action = action;
      _targetId = id;
      _recursivePreview = null;
      _message = null;
      _messageIsError = false;
      _copiedSummary = false;
      _input.clear();
    });
  }

  void _cancel() {
    setState(() {
      _action = null;
      _targetId = null;
      _recursivePreview = null;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary({
    required List<MediaBinEntry> offlineMedia,
    required List<WorkbenchCaptionSidecar> offlineCaptions,
  }) async {
    final text = OfflineMediaRelinkPanel.buildDeterministicOfflineSummaryText(
      offlineMedia: offlineMedia,
      offlineCaptions: offlineCaptions,
      hasMediaProbe: widget.probe != null,
      hasDirectoryLister: widget.listDirectoryFiles != null,
      boundDraftId: widget.session.boundDraftId,
      lastMessage: _message,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      setState(() => _copiedSummary = true);
      widget.onSummaryCopied?.call(text);
    }
  }

  String _describe(Object e) {
    if (e is WorkbenchRelinkException) {
      return e.messageZh;
    }
    final text = e.toString();
    if (text.contains('RELINK_IDENTITY_MISMATCH')) {
      return _t.relinkErrMismatch;
    }
    if (text.contains('REPLACE_TYPE_MISMATCH')) {
      return _t.relinkErrReplaceType;
    }
    if (text.contains('REPLACE_SOURCE_TOO_SHORT')) {
      return _t.relinkErrReplaceDuration;
    }
    if (text.contains('REPLACE_SOURCE_OFFLINE')) {
      return _t.relinkErrReplaceUnavailable;
    }
    if (text.contains('MEDIA_IMPORT_CANCELLED')) {
      return _t.relinkErrCollectCancelled;
    }
    return _t.relinkErrGeneric(text);
  }

  String? _effectiveProjectRoot(
    DesktopWorkbenchSession session, {
    required String? draft,
  }) {
    final root = session.projectRoot?.trim();
    if (root != null && root.isNotEmpty) {
      return root;
    }
    if (session.webLogicalRelativePaths) {
      final draftId = draft?.trim();
      if (draftId != null && draftId.isNotEmpty) {
        return draftId;
      }
    }
    return null;
  }

  Future<({MediaBinEntry entry, bool collected})> _collectIfConfigured(
    MediaBinEntry entry, {
    required DesktopWorkbenchSession session,
    required String? draft,
    bool Function()? isCancelled,
  }) async {
    final collector = session.mediaCollector;
    final effectiveRoot = _effectiveProjectRoot(session, draft: draft);
    if (collector == null || effectiveRoot == null) {
      return (entry: entry, collected: false);
    }
    final collectedEntry = await collector(
      entry,
      projectRoot: effectiveRoot,
      isCancelled: () =>
          !mounted ||
          session.boundDraftId != draft ||
          (isCancelled?.call() == true),
    );
    return (entry: collectedEntry, collected: true);
  }

  void _validateReplaceCandidate(
    DesktopWorkbenchSession session,
    MediaBinEntry old,
    MediaBinEntry candidate,
  ) {
    if (candidate.offline) {
      throw const MediaCacheException('REPLACE_SOURCE_OFFLINE');
    }
    if (candidate.type != old.type) {
      throw const MediaCacheException('REPLACE_TYPE_MISMATCH');
    }
    final newDuration = candidate.source.durationUs;
    for (final c in session.clips) {
      if (c.assetId != old.id) continue;
      final needed = c.sourceInUs + (c.durationUs * c.rate).round();
      if (needed > newDuration) {
        throw const MediaCacheException('REPLACE_SOURCE_TOO_SHORT');
      }
    }
  }

  Future<void> _confirm() async {
    final action = _action;
    final value = _input.text.trim();
    final probe = widget.probe;
    if (action == null || value.isEmpty || probe == null || _busy) return;
    final session = widget.session;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    setState(() {
      _busy = true;
      _copiedSummary = false;
    });
    String message = '';
    bool isError = false;
    try {
      session.ensureBackgroundSchedulerReady();
      final coordinator = session.professional.backgroundCoordinator;
      final scheduler = session.backgroundScheduler;
      final nowUtc = session.backgroundSchedulerClock().toUtc();

      switch (action) {
        case _PathAction.relink:
          final old = session.media.firstWhere((e) => e.id == _targetId);
          String? jobId;
          Future<({MediaBinEntry entry, bool collected})>? inFlightFuture;

          bool isCanceledOrStale() =>
              !mounted ||
              isBackgroundJobCanceledOrStale(
                session,
                jobId,
                startDraftId: startDraftId,
                startGeneration: startGeneration,
              );

          void cancelIfActive() {
            final id = jobId;
            if (id == null) return;
            final job = scheduler.job(id);
            if (job != null && job.status.isActive) {
              coordinator.cancel(id);
            }
          }

          final collectResult = await coordinator
              .runScheduled<({MediaBinEntry entry, bool collected})>(
                BackgroundMediaJobRequest(
                  fingerprint:
                      'source-probe:offline-relink:${old.id}:$value:${nowUtc.microsecondsSinceEpoch}',
                  priority: MediaJobPriority.playheadDirtyPrerender,
                  kind: BackgroundTaskKind.sourceProbe,
                  sourceId: old.id,
                  estimatedBytes: 256 * 1024,
                  userInitiated: true,
                  createdAt: nowUtc,
                  metadata: {
                    'operation': 'relink',
                    'assetId': old.id,
                    'path': value,
                    'titleZh': WorkbenchRelinkHandoffI18n.jobTitle(A53RelinkHandoffJobKind.relink),
                  },
                ),
                (context) async {
                  jobId = context.job.jobId;
                  bool checkCanceled() =>
                      isTrueBackgroundTaskCancelReason(
                        context.cancellationToken.reason,
                      ) ||
                      isCanceledOrStale();

                  if (checkCanceled()) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'RELINK_CANCELED',
                    );
                  }
                  inFlightFuture ??= () async {
                    context.reportIndeterminateProgress(stage: 'probing_relink');
                    final candidate = await probe(value);
                    if (checkCanceled()) {
                      cancelIfActive();
                      throw ScheduledTaskCanceledException(
                        context.job.jobId,
                        'RELINK_CANCELED',
                      );
                    }
                    // Validate identity before copying bytes into the project.
                    const OfflineRelinkService().relink(old, candidate);
                    context.reportProgress(0.6, stage: 'collecting_media');
                    final result = await _collectIfConfigured(
                      candidate,
                      session: session,
                      draft: startDraftId,
                      isCancelled: checkCanceled,
                    );
                    if (checkCanceled()) {
                      cancelIfActive();
                      throw ScheduledTaskCanceledException(
                        context.job.jobId,
                        'RELINK_CANCELED',
                      );
                    }
                    return result;
                  }();
                  final result = await inFlightFuture!;
                  if (checkCanceled()) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'RELINK_CANCELED',
                    );
                  }
                  context.reportProgress(1.0, stage: 'completed');
                  return result;
                },
                supportsCooperativePause: true,
                retryOnFailure: false,
                onJobEnqueued: (id) => jobId = id,
              );
          if (!mounted) return;
          if (session.boundDraftId != startDraftId ||
              session.projectGeneration != startGeneration ||
              isBackgroundJobCanceledOrStale(
                session,
                jobId,
                startDraftId: startDraftId,
                startGeneration: startGeneration,
              )) {
            message = session.boundDraftId != startDraftId
                ? _t.relinkMsgDraftSwitchedCancel
                : _t.relinkMsgOpCancelledDiscarded;
            isError = true;
            return;
          }
          session.relinkMedia(old.id, collectResult.entry);
          message = _t.relinkMsgRelinked(old.name, collectResult.collected);
        case _PathAction.replace:
          final old = session.media.firstWhere((e) => e.id == _targetId);
          String? jobId;
          Future<({MediaBinEntry entry, bool collected})>? inFlightFuture;

          bool isCanceledOrStale() =>
              !mounted ||
              isBackgroundJobCanceledOrStale(
                session,
                jobId,
                startDraftId: startDraftId,
                startGeneration: startGeneration,
              );

          void cancelIfActive() {
            final id = jobId;
            if (id == null) return;
            final job = scheduler.job(id);
            if (job != null && job.status.isActive) {
              coordinator.cancel(id);
            }
          }

          final collectResult = await coordinator
              .runScheduled<({MediaBinEntry entry, bool collected})>(
                BackgroundMediaJobRequest(
                  fingerprint:
                      'source-probe:offline-replace:${old.id}:$value:${nowUtc.microsecondsSinceEpoch}',
                  priority: MediaJobPriority.playheadDirtyPrerender,
                  kind: BackgroundTaskKind.sourceProbe,
                  sourceId: old.id,
                  estimatedBytes: 256 * 1024,
                  userInitiated: true,
                  createdAt: nowUtc,
                  metadata: {
                    'operation': 'replace',
                    'assetId': old.id,
                    'path': value,
                    'titleZh': WorkbenchRelinkHandoffI18n.jobTitle(A53RelinkHandoffJobKind.replace),
                  },
                ),
                (context) async {
                  jobId = context.job.jobId;
                  bool checkCanceled() =>
                      isTrueBackgroundTaskCancelReason(
                        context.cancellationToken.reason,
                      ) ||
                      isCanceledOrStale();

                  if (checkCanceled()) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'REPLACE_CANCELED',
                    );
                  }
                  inFlightFuture ??= () async {
                    context.reportIndeterminateProgress(stage: 'probing_replace');
                    final candidate = await probe(value);
                    if (checkCanceled()) {
                      cancelIfActive();
                      throw ScheduledTaskCanceledException(
                        context.job.jobId,
                        'REPLACE_CANCELED',
                      );
                    }
                    // Validate offline/type/duration before copying bytes into the project.
                    _validateReplaceCandidate(session, old, candidate);
                    context.reportProgress(0.6, stage: 'collecting_media');
                    final result = await _collectIfConfigured(
                      candidate,
                      session: session,
                      draft: startDraftId,
                      isCancelled: checkCanceled,
                    );
                    if (checkCanceled()) {
                      cancelIfActive();
                      throw ScheduledTaskCanceledException(
                        context.job.jobId,
                        'REPLACE_CANCELED',
                      );
                    }
                    return result;
                  }();
                  final result = await inFlightFuture!;
                  if (checkCanceled()) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'REPLACE_CANCELED',
                    );
                  }
                  context.reportProgress(1.0, stage: 'completed');
                  return result;
                },
                supportsCooperativePause: true,
                retryOnFailure: false,
                onJobEnqueued: (id) => jobId = id,
              );
          if (!mounted) return;
          if (session.boundDraftId != startDraftId ||
              session.projectGeneration != startGeneration ||
              isBackgroundJobCanceledOrStale(
                session,
                jobId,
                startDraftId: startDraftId,
                startGeneration: startGeneration,
              )) {
            message = session.boundDraftId != startDraftId
                ? _t.relinkMsgDraftSwitchedCancel
                : _t.relinkMsgOpCancelledDiscarded;
            isError = true;
            return;
          }
          session.replaceMedia(old.id, collectResult.entry);
          message = _t.relinkMsgReplaced(old.name, collectResult.collected);
        case _PathAction.batchDirectory:
          final lister = widget.listDirectoryFiles;
          if (lister == null) {
            message = _t.relinkMsgNoDirLister;
            isError = true;
            break;
          }
          String? jobId;
          Future<PreparedBatchRelinkOfflineMedia>? inFlightFuture;

          bool isCanceledOrStale() =>
              !mounted ||
              isBackgroundJobCanceledOrStale(
                session,
                jobId,
                startDraftId: startDraftId,
                startGeneration: startGeneration,
              );

          void cancelIfActive() {
            final id = jobId;
            if (id == null) return;
            final job = scheduler.job(id);
            if (job != null && job.status.isActive) {
              coordinator.cancel(id);
            }
          }

          final prepared = await coordinator
              .runScheduled<PreparedBatchRelinkOfflineMedia>(
                BackgroundMediaJobRequest(
                  fingerprint:
                      'source-probe:batch-relink:$value:${nowUtc.microsecondsSinceEpoch}',
                  priority: MediaJobPriority.playheadDirtyPrerender,
                  kind: BackgroundTaskKind.sourceProbe,
                  estimatedBytes: 256 * 1024,
                  userInitiated: true,
                  createdAt: nowUtc,
                  metadata: {
                    'operation': 'batch_directory_relink',
                    'path': value,
                    'titleZh': WorkbenchRelinkHandoffI18n.jobTitle(A53RelinkHandoffJobKind.batchDirectoryRelink),
                  },
                ),
                (context) async {
                  jobId = context.job.jobId;
                  bool checkCanceled() =>
                      isTrueBackgroundTaskCancelReason(
                        context.cancellationToken.reason,
                      ) ||
                      isCanceledOrStale();

                  if (checkCanceled()) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'BATCH_RELINK_CANCELED',
                    );
                  }
                  inFlightFuture ??= () async {
                    context.reportIndeterminateProgress(
                      stage: 'listing_directory',
                    );
                    final files = await lister(value);
                    if (checkCanceled()) {
                      cancelIfActive();
                      throw ScheduledTaskCanceledException(
                        context.job.jobId,
                        'BATCH_RELINK_CANCELED',
                      );
                    }
                    context.reportProgress(0.4, stage: 'probing_batch_relink');
                    final result = await session.prepareBatchRelinkOfflineMedia(
                      candidatePaths: files,
                      probe: probe,
                      isCancelled: checkCanceled,
                    );
                    if (checkCanceled()) {
                      cancelIfActive();
                      throw ScheduledTaskCanceledException(
                        context.job.jobId,
                        'BATCH_RELINK_CANCELED',
                      );
                    }
                    return result;
                  }();
                  final result = await inFlightFuture!;
                  if (checkCanceled()) {
                    cancelIfActive();
                    throw ScheduledTaskCanceledException(
                      context.job.jobId,
                      'BATCH_RELINK_CANCELED',
                    );
                  }
                  context.reportProgress(1.0, stage: 'completed');
                  return result;
                },
                supportsCooperativePause: true,
                retryOnFailure: false,
                onJobEnqueued: (id) => jobId = id,
              );
          if (!mounted) return;
          if (session.boundDraftId != startDraftId ||
              session.projectGeneration != startGeneration ||
              isBackgroundJobCanceledOrStale(
                session,
                jobId,
                startDraftId: startDraftId,
                startGeneration: startGeneration,
              )) {
            message = session.boundDraftId != startDraftId
                ? _t.relinkMsgDraftSwitchedCancel
                : _t.relinkMsgOpCancelledDiscarded;
            isError = true;
            return;
          }
          final report = session.commitBatchRelinkOfflineMedia(prepared);
          message =
              _t.relinkMsgBatchDone(report.relinkedIds.length, report.unresolvedIds.length);
        case _PathAction.recursiveDirectory:
          final explicitScanner = widget.recursiveDirectoryScanner;
          final scope = _hostScope;
          if (explicitScanner == null && scope == null) {
            message = _t.relinkMsgNoRecursiveScanner;
            isError = true;
            break;
          }
          final verifyHash = _recursiveVerifyHash;
          final epoch = ++_scanEpoch;
          _scanCancelled = false;
          _recursiveScanInFlight = true;
          _scanStartDraftId = startDraftId;
          _scanStartGeneration = startGeneration;
          final List<RelinkScanEntry> scanned;
          try {
            if (explicitScanner != null) {
              scanned = await explicitScanner(value, computeSha256: verifyHash);
            } else {
              scanned = await scope!.cancellableScanner(
                value,
                computeSha256: verifyHash,
                isCancelled: () => _scanIsCancelled(epoch),
              );
            }
          } finally {
            _recursiveScanInFlight = false;
          }
          if (!mounted) return;
          if (_scanCancelled || epoch != _scanEpoch) {
            message = _t.relinkMsgRecursiveCancelled;
            isError = true;
            _recursivePreview = null;
            return;
          }
          if (!mounted ||
              session.boundDraftId != startDraftId ||
              session.projectGeneration != startGeneration) {
            message = session.boundDraftId != startDraftId
                ? _t.relinkMsgRecursiveDraftSwitched
                : _t.relinkMsgRecursiveProjectChanged;
            isError = true;
            return;
          }
          final byName = <String, List<RelinkScanEntry>>{};
          for (final item in scanned) {
            final base = _baseName(item.path);
            if (base.isEmpty) continue;
            byName.putIfAbsent(base, () => <RelinkScanEntry>[]).add(item);
          }
          final matches = <_RecursiveMatchItem>[];
          final unmatched = <_RecursiveUnmatchedItem>[];
          for (final entry in session.media.where((e) => e.offline)) {
            final candidateNames = <String>{
              entry.name,
              _baseName(entry.source.uri),
            };
            final seenPaths = <String>{};
            final candidates = <RelinkScanEntry>[];
            for (final name in candidateNames) {
              for (final item in byName[name] ?? const <RelinkScanEntry>[]) {
                if (seenPaths.add(item.path)) {
                  candidates.add(item);
                }
              }
            }
            candidates.sort((a, b) => a.path.compareTo(b.path));
            if (candidates.isEmpty) {
              unmatched.add(
                _RecursiveUnmatchedItem(
                  mediaId: entry.id,
                  mediaName: entry.name,
                  reason: _t.relinkReasonNotFound,
                ),
              );
              continue;
            }
            RelinkScanEntry? matchedEntry;
            var matchReason = '';
            var multipleNameMatches = false;
            if (verifyHash) {
              final expectedHash = _normalizeSha256(entry.source.sourceHash);
              for (final cand in candidates) {
                if (cand.sha256 != null && cand.sha256!.trim().isNotEmpty) {
                  if (_normalizeSha256(cand.sha256!) == expectedHash) {
                    matchedEntry = cand;
                    matchReason = _t.relinkReasonShaOk;
                    break;
                  }
                } else {
                  try {
                    final probed = await probe(cand.path);
                    const OfflineRelinkService().relink(entry, probed);
                    matchedEntry = cand;
                    matchReason = _t.relinkReasonProbeOk;
                    break;
                  } catch (_) {
                    // Try next candidate
                  }
                }
              }
            } else {
              for (final cand in candidates) {
                try {
                  final probed = await probe(cand.path);
                  if (!probed.offline && probed.type == entry.type) {
                    matchedEntry = cand;
                    multipleNameMatches = candidates.length > 1;
                    matchReason = multipleNameMatches
                        ? _t.relinkReasonMultiName
                        : _t.relinkReasonNameType;
                    break;
                  }
                } catch (_) {
                  // Try next candidate
                }
              }
            }
            if (!mounted ||
                session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration) {
              message = session.boundDraftId != startDraftId
                  ? _t.relinkMsgRecursiveDraftSwitched
                  : _t.relinkMsgRecursiveProjectChanged;
              isError = true;
              return;
            }
            if (matchedEntry != null) {
              matches.add(
                _RecursiveMatchItem(
                  mediaId: entry.id,
                  mediaName: entry.name,
                  candidatePath: matchedEntry.path,
                  relativePath: _relativeToRoot(value, matchedEntry.path),
                  reason: matchReason,
                  multipleNameMatches: multipleNameMatches,
                ),
              );
            } else {
              unmatched.add(
                _RecursiveUnmatchedItem(
                  mediaId: entry.id,
                  mediaName: entry.name,
                  reason: _t.relinkReasonVerifyFailed(verifyHash),
                ),
              );
            }
          }
          _recursivePreview = _RecursiveRelinkPreview(
            directory: value,
            verifyHash: verifyHash,
            startDraftId: startDraftId,
            startGeneration: startGeneration,
            matches: matches,
            unmatched: unmatched,
          );
          message =
              _t.relinkMsgRecursiveFound(matches.length, unmatched.length);
          // Keep preview open; do not clear _recursivePreview
          return;
      }
      _action = null;
      _targetId = null;
    } on ScheduledTaskCanceledException {
      message = session.boundDraftId != startDraftId
          ? _t.relinkMsgDraftSwitchedCancel
          : _t.relinkMsgOpCancelled;
      isError = true;
    } catch (e) {
      message = session.boundDraftId != startDraftId
          ? _t.relinkMsgDraftSwitchedCancel
          : _describe(e);
      isError = true;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = message;
          _messageIsError = isError;
        });
      }
    }
  }

  Future<void> _applyRecursivePreview() async {
    final preview = _recursivePreview;
    final probe = widget.probe;
    if (preview == null || probe == null || _busy) return;
    final session = widget.session;
    if (session.boundDraftId != preview.startDraftId ||
        session.projectGeneration != preview.startGeneration) {
      setState(() {
        _recursivePreview = null;
        _action = null;
        _message = _t.relinkMsgPreviewDropped;
        _messageIsError = true;
      });
      return;
    }
    final selected = [
      for (final m in preview.matches)
        if (m.included) m,
    ];
    if (selected.isEmpty) {
      setState(() {
        _message = _t.relinkMsgNoneChecked;
        _messageIsError = true;
      });
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
      _messageIsError = false;
      _copiedSummary = false;
    });

    String? message;
    var isError = false;
    try {
      final selectedPaths = [for (final m in selected) m.candidatePath];
      final conflictMessage = _t.relinkMsgConflict;
      final selectedIds = {for (final m in selected) m.mediaId};
      final previewPathById = {
        for (final m in selected) m.mediaId: m.candidatePath,
      };
      final selectedByName = <String, Set<String>>{};
      for (final path in selectedPaths) {
        selectedByName.putIfAbsent(_baseName(path), () => <String>{}).add(path);
      }
      var hasConflict = false;
      for (final entry in session.media.where((e) => e.offline)) {
        final names = <String>{entry.name, _baseName(entry.source.uri)};
        final matched = <String>{for (final n in names) ...?selectedByName[n]};
        if (!selectedIds.contains(entry.id)) {
          if (matched.isNotEmpty) {
            hasConflict = true;
            break;
          }
        } else if (matched.any((p) => p != previewPathById[entry.id])) {
          hasConflict = true;
          break;
        }
      }
      if (hasConflict) {
        message = conflictMessage;
        isError = true;
        return;
      }
      final entryByPath = <String, MediaBinEntry>{};
      if (!preview.verifyHash) {
        final offlineById = {for (final e in session.media) if (e.offline) e.id: e};
        for (final m in selected) {
          final target = offlineById[m.mediaId];
          if (target != null) {
            entryByPath[m.candidatePath] = target;
          }
        }
      }
      Future<MediaBinEntry> effectiveProbe(String path) async {
        final probed = await probe(path);
        if (preview.verifyHash) return probed;
        final target = entryByPath[path];
        if (target == null || probed.offline || probed.type != target.type) {
          return probed;
        }
        return probed.copyWith(
          source: MediaCacheSource(
            assetId: probed.source.assetId,
            sourceHash: target.source.sourceHash,
            uri: probed.source.uri,
            durationUs: target.source.durationUs,
            sampleRate: target.source.sampleRate,
            channels: target.source.channels,
          ),
        );
      }

      final prepared = await session.prepareBatchRelinkOfflineMedia(
        candidatePaths: selectedPaths,
        probe: effectiveProbe,
        isCancelled: () =>
            !mounted ||
            session.boundDraftId != preview.startDraftId ||
            session.projectGeneration != preview.startGeneration,
      );
      if (!mounted ||
          session.boundDraftId != preview.startDraftId ||
          session.projectGeneration != preview.startGeneration) {
        message = _t.relinkMsgRecursiveCommitCancelled;
        isError = true;
        return;
      }
      if (prepared.replacements.keys.any((id) => !selectedIds.contains(id))) {
        message = conflictMessage;
        isError = true;
        return;
      }
      final report = session.commitBatchRelinkOfflineMedia(prepared);
      message =
          _t.relinkMsgRecursiveCommitDone(report.relinkedIds.length, report.unresolvedIds.length);
      _recursivePreview = null;
      _action = null;
      _targetId = null;
    } catch (e) {
      message = _describe(e);
      isError = true;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = message;
          _messageIsError = isError;
        });
      }
    }
  }

  ButtonStyle get _touch => TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  Widget _buildBadge({
    required EditingBayPalette palette,
    required Key key,
    required String label,
    required int borderColorValue,
    required int textColorValue,
  }) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Color(palette.surface),
      border: Border.all(color: Color(borderColorValue)),
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: Color(textColorValue),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildFilterChip({
    required EditingBayPalette palette,
    required Key key,
    required String label,
    required _OfflineFilter value,
  }) {
    final selected = _filter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        child: Material(
          color: Color(
            selected ? palette.accent : palette.surface,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(
              color: Color(
                selected ? palette.accent : palette.hairline,
              ),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: key,
            onTap: () => _setFilter(value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: Color(
                        selected
                            ? palette.onAccent
                            : palette.textPrimary,
                      ),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) {
      final offline = [
        for (final e in widget.session.media)
          if (e.offline) e,
      ];
      final offlineCaptions = [
        for (final c in widget.session.captionSidecars)
          if (c.offline) c,
      ];
      if (offline.isEmpty && offlineCaptions.isEmpty) {
        return const SizedBox.shrink();
      }
      final action = _action;
      final targetName = _targetId == null
          ? ''
          : widget.session.media
                .where((e) => e.id == _targetId)
                .map((e) => e.name)
                .join();
      final totalOffline = offline.length + offlineCaptions.length;
      final showMedia =
          _filter == _OfflineFilter.all || _filter == _OfflineFilter.media;
      final showCaptions =
          _filter == _OfflineFilter.all || _filter == _OfflineFilter.captions;
      final visibleMedia = showMedia ? offline : const <MediaBinEntry>[];
      final visibleCaptions =
          showCaptions ? offlineCaptions : const <WorkbenchCaptionSidecar>[];
      final hasProbe = widget.probe != null;

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: Material(
          key: OfflineMediaRelinkPanel.panelKey,
          color: Color(palette.surfaceRaised),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: Color(palette.statusError)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _t.relinkTitle(totalOffline),
                      key: OfflineMediaRelinkPanel.titleKey,
                      style: TextStyle(
                        color: Color(palette.statusError),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Directionality(
                      key: const Key('a53_offline_relink_technical_ltr'),
                      textDirection: TextDirection.ltr,
                      child: Text(
                        'OFFLINE ${offline.length}/${widget.session.media.length} · CAP ${offlineCaptions.length}',
                        style: TextStyle(
                          color: Color(palette.textSecondary),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!hasProbe)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _t.relinkNoProbeNotice,
                        key: OfflineMediaRelinkPanel.noProbeNoticeKey,
                        style: TextStyle(
                          color: Color(palette.textSecondary),
                        ),
                      ),
                    ),
                  ),
                if (visibleMedia.isEmpty && visibleCaptions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _t.relinkFilterEmpty,
                        key: OfflineMediaRelinkPanel.filterEmptyKey,
                        style: TextStyle(
                          color: Color(palette.textSecondary),
                        ),
                      ),
                    ),
                  ),
                for (final e in visibleMedia)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Material(
                      color: Color(palette.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(color: Color(palette.hairline),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Wrap(
                          key: OfflineMediaRelinkPanel.rowKeyFor(e.id),
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4,
                          children: [
                            Icon(
                              Icons.link_off,
                              size: 16,
                              color: Color(palette.statusError),
                            ),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _t.relinkOfflinePrefix,
                                  style: TextStyle(
                                    color: Color(palette.statusError),
                                  ),
                                ),
                                Directionality(
                                  key: const Key('c48-relink-technical-ltr'),
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    e.name,
                                    style: TextStyle(
                                      color: Color(palette.statusError),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            MergeSemantics(
                              child: Semantics(
                                button: true,
                                enabled: !_busy && hasProbe,
                                child: TextButton(
                                  key: OfflineMediaRelinkPanel
                                      .relinkButtonKeyFor(e.id),
                                  style: _touch,
                                  onPressed: _busy || !hasProbe
                                      ? null
                                      : () => _open(_PathAction.relink, e.id),
                                  child: Text(_t.relinkActionBtn),
                                ),
                              ),
                            ),
                            MergeSemantics(
                              child: Semantics(
                                button: true,
                                enabled: !_busy && hasProbe,
                                child: TextButton(
                                  key: OfflineMediaRelinkPanel
                                      .replaceButtonKeyFor(e.id),
                                  style: _touch,
                                  onPressed: _busy || !hasProbe
                                      ? null
                                      : () => _open(_PathAction.replace, e.id),
                                  child: Text(_t.relinkReplaceBtn),
                                ),
                              ),
                            ),
                            if (widget.onLocateMissingMedia != null ||
                                _hostScope != null)
                              MergeSemantics(
                                child: Semantics(
                                  button: true,
                                  enabled: !_busy,
                                  child: TextButton(
                                    key: OfflineMediaRelinkPanel
                                        .locateButtonKeyFor(e.id),
                                    style: _touch,
                                    onPressed: _busy
                                        ? null
                                        : () => _locateMissingMedia(e.id),
                                    child: Text(_t.relinkLocateBtn),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                for (final c in visibleCaptions)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Material(
                      color: Color(palette.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(color: Color(palette.hairline),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          _t.relinkOfflineCaptionRow(c.id),
                          key: OfflineMediaRelinkPanel.captionKeyFor(c.id),
                          style: TextStyle(
                            color: Color(palette.statusError),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (action != null && _recursivePreview == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Material(
                      key: OfflineMediaRelinkPanel.inlineInputKey,
                      color: Color(palette.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(color: Color(palette.hairline),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              key: OfflineMediaRelinkPanel.pathFieldKey,
                              controller: _input,
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: switch (action) {
                                  _PathAction.relink =>
                                    _t.relinkInlineLabel('relink', targetName),
                                  _PathAction.replace =>
                                    _t.relinkInlineLabel('replace', targetName),
                                  _PathAction.batchDirectory =>
                                    _t.relinkInlineLabel('batch', ''),
                                  _PathAction.recursiveDirectory =>
                                    _t.relinkInlineLabel('recursive', ''),
                                },
                              ),
                              onSubmitted: (_) => _confirm(),
                            ),
                            if (action == _PathAction.recursiveDirectory &&
                                widget.recursiveDirectoryScanner == null &&
                                _hostScope?.pickDirectory != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: MergeSemantics(
                                    child: Semantics(
                                      button: true,
                                      enabled: !_busy,
                                      child: OutlinedButton(
                                        key: OfflineMediaRelinkPanel
                                            .recursivePickDirectoryKey,
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(
                                            EditingBayTokens.minTouch,
                                            EditingBayTokens.minTouch,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          side: BorderSide(
                                            color: Color(
                                              palette.hairline,
                                            ),
                                          ),
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : _pickRecursiveDirectory,
                                        child: Text(_t.relinkChooseFolderBtn),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (action == _PathAction.recursiveDirectory)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: MergeSemantics(
                                  child: Semantics(
                                    toggled: _recursiveVerifyHash,
                                    enabled: !_busy,
                                    child: InkWell(
                                      key: OfflineMediaRelinkPanel
                                          .recursiveVerifyHashKey,
                                      onTap: _busy
                                          ? null
                                          : () => setState(() {
                                              _recursiveVerifyHash =
                                                  !_recursiveVerifyHash;
                                            }),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: EditingBayTokens.minTouch,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Checkbox(
                                              value: _recursiveVerifyHash,
                                              onChanged: _busy
                                                  ? null
                                                  : (v) => setState(() {
                                                      _recursiveVerifyHash =
                                                          v ?? true;
                                                    }),
                                            ),
                                            Text(
                                              _t.relinkVerifyShaLabel,
                                              style: TextStyle(
                                                color: Color(
                                                  palette.textPrimary,
                                                ),
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 4),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 6,
                              children: [
                                MergeSemantics(
                                  child: Semantics(
                                    button: true,
                                    enabled: !_busy,
                                    child: TextButton(
                                      key: OfflineMediaRelinkPanel
                                          .cancelButtonKey,
                                      style: _touch,
                                      onPressed: _busy
                                          ? (_recursiveScanInFlight
                                                ? _cancelRunningRecursiveScan
                                                : null)
                                          : _cancel,
                                      child: Text(_t.relinkCancelBtn),
                                    ),
                                  ),
                                ),
                                MergeSemantics(
                                  child: Semantics(
                                    button: true,
                                    enabled: !_busy,
                                    child: FilledButton(
                                      key: OfflineMediaRelinkPanel
                                          .confirmButtonKey,
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(
                                          EditingBayTokens.minTouch,
                                          EditingBayTokens.minTouch,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: _busy ? null : _confirm,
                                      child: Text(
                                        action == _PathAction.recursiveDirectory
                                            ? _t.relinkSearchBtn
                                            : _t.relinkConfirmBtn,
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
                  ),
                if (_recursivePreview != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Material(
                      key: OfflineMediaRelinkPanel.recursivePreviewKey,
                      color: Color(palette.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(color: Color(palette.accent),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _t.relinkRecursivePreviewHeader(_recursivePreview!.directory),
                              style: TextStyle(
                                color: Color(palette.textPrimary),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            for (final m in _recursivePreview!.matches)
                              Row(
                                key: OfflineMediaRelinkPanel
                                    .recursiveMatchKeyFor(m.mediaId),
                                children: [
                                  Checkbox(
                                    key: OfflineMediaRelinkPanel
                                        .recursiveIncludeKeyFor(m.mediaId),
                                    value: m.included,
                                    onChanged: _busy
                                        ? null
                                        : (v) => setState(() {
                                            m.included = v ?? false;
                                          }),
                                  ),
                                  Expanded(
                                    child: Text(
                                      '${m.mediaName} → ${m.relativePath}（${m.reason}）',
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
                            for (final u in _recursivePreview!.unmatched)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Text(
                                  _t.relinkStillMissingRow(u.mediaName, u.reason),
                                  key: OfflineMediaRelinkPanel
                                      .recursiveUnmatchedKeyFor(u.mediaId),
                                  style: TextStyle(
                                    color: Color(palette.statusWarn),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 6,
                              children: [
                                MergeSemantics(
                                  child: Semantics(
                                    button: true,
                                    enabled: !_busy,
                                    child: TextButton(
                                      key: OfflineMediaRelinkPanel
                                          .cancelButtonKey,
                                      style: _touch,
                                      onPressed: _busy ? null : _cancel,
                                      child: Text(_t.relinkCancelBtn),
                                    ),
                                  ),
                                ),
                                MergeSemantics(
                                  child: Semantics(
                                    button: true,
                                    enabled:
                                        !_busy &&
                                        _recursivePreview!.matches.any(
                                          (m) => m.included,
                                        ),
                                    child: FilledButton(
                                      key: OfflineMediaRelinkPanel
                                          .recursiveApplyButtonKey,
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(
                                          EditingBayTokens.minTouch,
                                          EditingBayTokens.minTouch,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed:
                                          _busy ||
                                              !_recursivePreview!.matches.any(
                                                (m) => m.included,
                                              )
                                          ? null
                                          : _applyRecursivePreview,
                                      child: Text(
                                        _t.relinkConfirmCount(_recursivePreview!.matches.where((m) => m.included).length),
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
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (visibleMedia.isNotEmpty) ...[
                          MergeSemantics(
                            child: Semantics(
                              button: true,
                              enabled:
                                  !_busy &&
                                  hasProbe &&
                                  widget.listDirectoryFiles != null,
                              child: TextButton(
                                key: OfflineMediaRelinkPanel
                                    .batchRelinkButtonKey,
                                style: _touch,
                                onPressed:
                                    _busy ||
                                        !hasProbe ||
                                        widget.listDirectoryFiles == null
                                    ? null
                                    : () => _open(_PathAction.batchDirectory),
                                child: Text(_t.relinkBatchBtn),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        _buildFilterChip(
                        palette: palette,
                          key: OfflineMediaRelinkPanel.filterAllKey,
                          label: _t.relinkFilterAll(totalOffline),
                          value: _OfflineFilter.all,
                        ),
                        const SizedBox(width: 4),
                        _buildFilterChip(
                        palette: palette,
                          key: OfflineMediaRelinkPanel.filterMediaKey,
                          label: _t.relinkFilterMedia(offline.length),
                          value: _OfflineFilter.media,
                        ),
                        const SizedBox(width: 4),
                        _buildFilterChip(
                        palette: palette,
                          key: OfflineMediaRelinkPanel.filterCaptionsKey,
                          label: _t.relinkFilterCaptions(offlineCaptions.length),
                          value: _OfflineFilter.captions,
                        ),
                        const SizedBox(width: 4),
                        Semantics(
                          liveRegion: true,
                          child: _buildBadge(
                              palette: palette,
                            key: OfflineMediaRelinkPanel.statusBadgeKey,
                            label:
                                _t.relinkStatusBadge(offline.length, offlineCaptions.length, hasProbe),
                            borderColorValue: hasProbe
                                ? palette.statusWarn
                                : palette.statusError,
                            textColorValue: hasProbe
                                ? palette.statusWarn
                                : palette.statusError,
                          ),
                        ),
                        const SizedBox(width: 4),
                        MergeSemantics(
                          child: Semantics(
                            button: true,
                            enabled: true,
                            child: OutlinedButton(
                              key: OfflineMediaRelinkPanel.copySummaryButtonKey,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(
                                  EditingBayTokens.minTouch,
                                  EditingBayTokens.minTouch,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                side: BorderSide(color: Color(palette.hairline),
                                ),
                              ),
                              onPressed: () => _copySummary(
                                offlineMedia: offline,
                                offlineCaptions: offlineCaptions,
                              ),
                              child: Text(_t.relinkCopySummaryBtn),
                            ),
                          ),
                        ),
                        if (_copiedSummary) ...[
                          const SizedBox(width: 4),
                          Semantics(
                            liveRegion: true,
                            child: _buildBadge(
                              palette: palette,
                              key: OfflineMediaRelinkPanel.copiedBadgeKey,
                              label: _t.relinkCopiedBadge,
                              borderColorValue: palette.statusOk,
                              textColorValue: palette.statusOk,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (visibleMedia.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        MergeSemantics(
                          child: Semantics(
                            button: true,
                            enabled: !_busy && hasProbe && _hasRecursiveScanner,
                            child: TextButton(
                              key: OfflineMediaRelinkPanel
                                  .recursiveRelinkButtonKey,
                              style: _touch,
                              onPressed:
                                  _busy || !hasProbe || !_hasRecursiveScanner
                                  ? null
                                  : () =>
                                        _open(_PathAction.recursiveDirectory),
                              child: Text(_t.relinkRecursiveBtn),
                            ),
                          ),
                        ),
                        if (!_hasRecursiveScanner)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _t.relinkRecursiveUnsupported,
                              key: OfflineMediaRelinkPanel
                                  .recursiveUnsupportedKey,
                              style: TextStyle(
                                color: Color(palette.textSecondary),
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Material(
                      color: Color(palette.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(
                          color: Color(
                            _messageIsError
                                ? palette.statusError
                                : palette.statusOk,
                          ),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _message!,
                            key: OfflineMediaRelinkPanel.messageKey,
                            style: TextStyle(
                              color: Color(
                                _messageIsError
                                    ? palette.statusError
                                    : palette.statusOk,
                              ),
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
      );
    },
  );
  }
}
