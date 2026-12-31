import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_session.dart';

/// Lists files inside a directory (host injected; UI stays free of dart:io).
typedef DirectoryFileLister = Future<List<String>> Function(String directory);

/// In-page offline media panel (CapCut / 剪映 style): marks offline media,
/// offers single 重新链接, 批量同目录重链, 替换素材, category filters, and
/// deterministic offline manifest copy, all inline (no dialogs).
class OfflineMediaRelinkPanel extends StatefulWidget {
  const OfflineMediaRelinkPanel({
    super.key,
    required this.session,
    this.probe,
    this.listDirectoryFiles,
    this.onSummaryCopied,
  });

  final DesktopWorkbenchSession session;
  final MediaProbe? probe;
  final DirectoryFileLister? listDirectoryFiles;
  final ValueChanged<String>? onSummaryCopied;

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

enum _PathAction { relink, replace, batchDirectory }

enum _OfflineFilter { all, media, captions }

class _OfflineMediaRelinkPanelState extends State<OfflineMediaRelinkPanel> {
  final _input = TextEditingController();
  _PathAction? _action;
  _OfflineFilter _filter = _OfflineFilter.all;
  String? _targetId;
  String? _message;
  bool _messageIsError = false;
  bool _copiedSummary = false;
  bool _busy = false;

  @override
  void didUpdateWidget(covariant OfflineMediaRelinkPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_copiedSummary &&
        (oldWidget.session != widget.session ||
            oldWidget.probe != widget.probe ||
            oldWidget.listDirectoryFiles != widget.listDirectoryFiles)) {
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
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
    final text = e.toString();
    if (text.contains('RELINK_IDENTITY_MISMATCH')) {
      return '重新链接失败：所选文件与原素材不一致（哈希 / 类型 / 时长），素材仍为离线。';
    }
    if (text.contains('REPLACE_TYPE_MISMATCH')) {
      return '替换失败：素材类型不一致，时间线未改动。';
    }
    if (text.contains('REPLACE_SOURCE_TOO_SHORT')) {
      return '替换失败：新素材时长不足，会破坏时间线上的片段，时间线未改动。';
    }
    if (text.contains('REPLACE_SOURCE_OFFLINE')) {
      return '替换失败：所选文件不可用。';
    }
    if (text.contains('MEDIA_IMPORT_CANCELLED')) {
      return '收纳已取消，素材未登记。';
    }
    return '操作失败：$text';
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
                    'titleZh': '重新链接素材',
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
                ? '草稿已切换，本次操作已取消'
                : '本次操作已取消，结果已丢弃';
            isError = true;
            return;
          }
          session.relinkMedia(old.id, collectResult.entry);
          message = collectResult.collected
              ? '已重新链接 ${old.name}（已收纳进工程）'
              : '已重新链接 ${old.name}';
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
                    'titleZh': '替换素材',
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
                ? '草稿已切换，本次操作已取消'
                : '本次操作已取消，结果已丢弃';
            isError = true;
            return;
          }
          session.replaceMedia(old.id, collectResult.entry);
          message = collectResult.collected
              ? '已替换 ${old.name}（已收纳进工程），时间线片段位置与结构保持不变'
              : '已替换 ${old.name}，时间线片段位置与结构保持不变';
        case _PathAction.batchDirectory:
          final lister = widget.listDirectoryFiles;
          if (lister == null) {
            message = '此平台未配置目录浏览适配器；无法批量重链';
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
                    'titleZh': '批量同目录重链',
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
                ? '草稿已切换，本次操作已取消'
                : '本次操作已取消，结果已丢弃';
            isError = true;
            return;
          }
          final report = session.commitBatchRelinkOfflineMedia(prepared);
          message =
              '批量重链完成：成功 ${report.relinkedIds.length} 个，仍离线 ${report.unresolvedIds.length} 个';
      }
      _action = null;
      _targetId = null;
    } on ScheduledTaskCanceledException {
      message = session.boundDraftId != startDraftId
          ? '草稿已切换，本次操作已取消'
          : '本次操作已取消';
      isError = true;
    } catch (e) {
      message = session.boundDraftId != startDraftId
          ? '草稿已切换，本次操作已取消'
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

  ButtonStyle get _touch => TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  Widget _buildBadge({
    required Key key,
    required String label,
    required int borderColorValue,
    required int textColorValue,
  }) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(EditingBayTokens.surface),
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
            selected ? EditingBayTokens.accent : EditingBayTokens.surface,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(
              color: Color(
                selected ? EditingBayTokens.accent : EditingBayTokens.hairline,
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
                            ? EditingBayTokens.onAccent
                            : EditingBayTokens.textPrimary,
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
  Widget build(BuildContext context) => ListenableBuilder(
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
          color: const Color(EditingBayTokens.surfaceRaised),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: const BorderSide(color: Color(EditingBayTokens.statusError)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '离线素材 $totalOffline 个 · 请重新链接或替换',
                  key: OfflineMediaRelinkPanel.titleKey,
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusError),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!hasProbe)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Semantics(
                      liveRegion: true,
                      child: const Text(
                        '此平台未配置媒体文件适配器；不伪造重连',
                        key: OfflineMediaRelinkPanel.noProbeNoticeKey,
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    ),
                  ),
                if (visibleMedia.isEmpty && visibleCaptions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Semantics(
                      liveRegion: true,
                      child: const Text(
                        '当前分类无离线项',
                        key: OfflineMediaRelinkPanel.filterEmptyKey,
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    ),
                  ),
                for (final e in visibleMedia)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Material(
                      color: const Color(EditingBayTokens.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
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
                            const Icon(
                              Icons.link_off,
                              size: 16,
                              color: Color(EditingBayTokens.statusError),
                            ),
                            Text(
                              '离线 · ${e.name}',
                              style: const TextStyle(
                                color: Color(EditingBayTokens.statusError),
                              ),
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
                                  child: const Text('重新链接'),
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
                                  child: const Text('替换素材'),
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
                      color: const Color(EditingBayTokens.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          '离线字幕 · ${c.id}',
                          key: OfflineMediaRelinkPanel.captionKeyFor(c.id),
                          style: const TextStyle(
                            color: Color(EditingBayTokens.statusError),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (action != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Material(
                      key: OfflineMediaRelinkPanel.inlineInputKey,
                      color: const Color(EditingBayTokens.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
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
                                    '重新链接 $targetName（本地路径 / URI）',
                                  _PathAction.replace =>
                                    '替换素材 $targetName（本地路径 / URI）',
                                  _PathAction.batchDirectory =>
                                    '批量同目录重链（目录路径）',
                                },
                              ),
                              onSubmitted: (_) => _confirm(),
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
                                      onPressed: _busy ? null : _cancel,
                                      child: const Text('取消'),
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
                                      child: const Text('确认'),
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
                                child: const Text('批量同目录重链'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        _buildFilterChip(
                          key: OfflineMediaRelinkPanel.filterAllKey,
                          label: '全部 ($totalOffline)',
                          value: _OfflineFilter.all,
                        ),
                        const SizedBox(width: 4),
                        _buildFilterChip(
                          key: OfflineMediaRelinkPanel.filterMediaKey,
                          label: '音视频 (${offline.length})',
                          value: _OfflineFilter.media,
                        ),
                        const SizedBox(width: 4),
                        _buildFilterChip(
                          key: OfflineMediaRelinkPanel.filterCaptionsKey,
                          label: '字幕 (${offlineCaptions.length})',
                          value: _OfflineFilter.captions,
                        ),
                        const SizedBox(width: 4),
                        Semantics(
                          liveRegion: true,
                          child: _buildBadge(
                            key: OfflineMediaRelinkPanel.statusBadgeKey,
                            label:
                                '媒体 ${offline.length} · 字幕 ${offlineCaptions.length} · '
                                '${hasProbe ? '可重链' : '缺文件适配器'}',
                            borderColorValue: hasProbe
                                ? EditingBayTokens.statusWarn
                                : EditingBayTokens.statusError,
                            textColorValue: hasProbe
                                ? EditingBayTokens.statusWarn
                                : EditingBayTokens.statusError,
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
                                side: const BorderSide(
                                  color: Color(EditingBayTokens.hairline),
                                ),
                              ),
                              onPressed: () => _copySummary(
                                offlineMedia: offline,
                                offlineCaptions: offlineCaptions,
                              ),
                              child: const Text('复制离线清单'),
                            ),
                          ),
                        ),
                        if (_copiedSummary) ...[
                          const SizedBox(width: 4),
                          Semantics(
                            liveRegion: true,
                            child: _buildBadge(
                              key: OfflineMediaRelinkPanel.copiedBadgeKey,
                              label: '已复制离线清单',
                              borderColorValue: EditingBayTokens.statusOk,
                              textColorValue: EditingBayTokens.statusOk,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Material(
                      color: const Color(EditingBayTokens.surface),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(
                          color: Color(
                            _messageIsError
                                ? EditingBayTokens.statusError
                                : EditingBayTokens.statusOk,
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
                                    ? EditingBayTokens.statusError
                                    : EditingBayTokens.statusOk,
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
