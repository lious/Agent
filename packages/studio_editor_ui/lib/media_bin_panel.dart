import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'workbench_editing_bay_theme.dart';
import 'offline_media_relink_panel.dart';
import 'professional_nle_adapter.dart';
import 'project_asset_lifecycle_controls.dart';
import 'streaming_archive_panel.dart';
import 'workbench_session.dart';

class MediaProxyToolbar extends StatelessWidget {
  const MediaProxyToolbar({
    super.key,
    required this.session,
    required this.onOpen,
  });

  static const Key openButtonKey = Key('media-bin-open');
  static const Key globalProxyModeKey = Key('global-proxy-mode');
  static const Key offlineBannerKey = Key('offline-media-banner');

  final DesktopWorkbenchSession session;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final offlineCount = session.media.where((e) => e.offline).length;
    return Material(
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            MergeSemantics(
              child: Semantics(
                button: true,
                enabled: true,
                child: TextButton(
                  key: openButtonKey,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    foregroundColor: const Color(EditingBayTokens.textPrimary),
                  ),
                  onPressed: onOpen,
                  child: const Text('素材箱'),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: Center(
                child: DropdownButton<ProxyMode>(
                  key: globalProxyModeKey,
                  value: session.proxyMode,
                  items: [
                    for (final mode in ProxyMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(proxyLabel(mode)),
                      ),
                  ],
                  onChanged: (mode) {
                    if (mode != null) session.setProxyMode(mode);
                  },
                ),
              ),
            ),
            if (session.proxyMode != ProxyMode.original)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '未生成的代理不可用',
                  style: TextStyle(color: Color(EditingBayTokens.statusWarn)),
                ),
              ),
            if (offlineCount > 0)
              MergeSemantics(
                child: Semantics(
                  liveRegion: true,
                  button: true,
                  enabled: true,
                  child: TextButton(
                    key: offlineBannerKey,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      foregroundColor: const Color(
                        EditingBayTokens.statusError,
                      ),
                    ),
                    onPressed: onOpen,
                    child: Text('离线媒体 $offlineCount · Relink'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String proxyLabel(ProxyMode mode) => switch (mode) {
  ProxyMode.original => '原片',
  ProxyMode.half => '1/2 代理',
  ProxyMode.quarter => '1/4 代理',
};

class MediaBinPanel extends StatefulWidget {
  const MediaBinPanel({
    super.key,
    required this.session,
    this.probe,
    this.collectMedia,
    this.generator,
    this.exists,
    this.onInsert,
    this.listDirectoryFiles,
    this.archivePort,
    this.defaultArchivePath,
    this.defaultUnpackDirectory,
    this.onArchiveUnpacked,
    this.onRequestAppendVideoAsset,
    this.onRequestAttachPreviewProxies,
    this.mediaCacheQuota,
  });

  static const Key panelKey = Key('media-bin-panel');
  static const Key statusBadgeKey = Key('media-bin-status-badge');
  static const Key importButtonKey = Key('media-bin-import');
  static const Key searchFieldKey = Key('media-bin-search');
  static const Key messageKey = Key('media-bin-message');
  static const Key pathInlineCardKey = Key('media-path-inline-card');
  static const Key pathFieldKey = Key('media-path-field');
  static const Key pathConfirmKey = Key('media-path-confirm');
  static const Key assetLifecycleSectionKey = Key(
    'media-bin-asset-lifecycle-section',
  );
  static const Key assetLifecycleToggleKey = Key(
    'media-bin-asset-lifecycle-toggle',
  );

  static Key mediaEntryKey(String id) => Key('media-entry-$id');

  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'autoCloudMediaSyncClaimed': false,
    'offlineMediaSilentlyRepaired': false,
    'directRtcAvailable': false,
    'verifiedOnCloudLinuxOnly': true,
    'sixPlatformVerified': false,
    'previewExportConsistent': false,
  };

  static String buildDeterministicSummaryText(DesktopWorkbenchSession session) {
    final total = session.media.length;
    final offline = session.media.where((e) => e.offline).length;
    final buffer = StringBuffer()
      ..writeln('MediaBinSummary')
      ..writeln('mediaCount=$total')
      ..writeln('offlineCount=$offline')
      ..writeln('proxyMode=${session.proxyMode.name}');
    for (final entry in permanentHonestyLocks.entries) {
      buffer.writeln('${entry.key}=${entry.value}');
    }
    return buffer.toString().trimRight();
  }

  final DesktopWorkbenchSession session;
  final MediaProbe? probe;
  final MediaCollector? collectMedia;
  final ProxyGeneratorPort? generator;
  final Future<bool> Function(String)? exists;
  final VoidCallback? onInsert;

  /// Host directory lister for 批量同目录重链 (keeps UI free of dart:io).
  final DirectoryFileLister? listDirectoryFiles;

  /// Host real streaming archive service; null shows an unavailable note.
  final WorkbenchArchivePort? archivePort;
  final String? defaultArchivePath;
  final String? defaultUnpackDirectory;
  final void Function(WorkbenchArchiveUiOutcome outcome)? onArchiveUnpacked;

  /// Optional host callback for registering a validated video asset into the
  /// project via `AppendVideoAsset` (keeps UI free of dart:io).
  final AppendVideoAssetCallback? onRequestAppendVideoAsset;

  /// Optional host callback for attaching validated CAS preview proxies via
  /// `AttachPreviewProxies` (keeps UI free of dart:io).
  final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;

  /// Optional quota manager. When omitted, the registered local cache is used.
  /// Web registers none and shows the unavailable reason.
  final MediaCacheQuotaPort? mediaCacheQuota;
  @override
  State<MediaBinPanel> createState() => _MediaBinPanelState();
}

class _MediaBinPanelState extends State<MediaBinPanel> {
  final filter = MediaBinController();
  late final manager = ProxyMediaManager(generator: widget.generator);
  String? message;
  bool busy = false;
  bool _assetLifecycleExpanded = false;
  bool _mediaCacheExpanded = false;
  MediaCacheUsage? _cacheUsage;
  String? _cacheMessage;
  bool _cacheBusy = false;
  int _cacheCleanupSeq = 0;
  String? _activeCacheCleanupJobId;
  Future<MediaCacheCleanupResult>? _inFlightCacheCleanupFuture;
  final _quotaMb = TextEditingController();

  int _registeredVideoAssetCount() {
    final rawAssets =
        widget.session.professional.nleDocument.toJson()['assets'] as List? ??
        const [];
    var count = 0;
    for (final item in rawAssets) {
      if (item is Map && item['kind'] == 'video') {
        count++;
      }
    }
    return count;
  }
  @override
  void initState() {
    super.initState();
    Future.microtask(() => _refresh(userInitiated: false));
  }

  /// Group A #4: offline detection runs through the session so it is
  /// registered in the background task center. The scan belongs to the
  /// session: unmounting this panel does not cancel it.
  Future<void> _refresh({required bool userInitiated}) async {
    final exists = widget.exists;
    if (exists == null) return;
    final session = widget.session;
    await _run(() async {
      await session.detectOfflineMedia(
        exists,
        includeCaptionSidecars: false,
        userInitiated: userInitiated,
      );
    });
  }

  Future<void> _run(Future<void> Function() work) async {
    if (!mounted || busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => message = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  final _pathInput = TextEditingController();
  Completer<String?>? _pathCompleter;
  String? _pendingPathTitle;
  final GlobalKey _pathCardRevealKey = GlobalKey();


  MediaCacheQuotaPort? get _quota =>
      widget.mediaCacheQuota ?? MediaCacheDirectoryRegistry.manager;

  Future<void> _refreshCacheUsage() async {
    final quota = _quota;
    if (quota == null) return;
    quota.setProjectSourceHashes(
      widget.session.media.map((e) => e.source.sourceHash),
    );
    final usage = await quota.usage();
    if (!mounted) return;
    setState(() {
      _cacheUsage = usage;
      if (_quotaMb.text.isEmpty) {
        _quotaMb.text = (usage.quotaBytes / (1024 * 1024)).round().toString();
      }
    });
  }

  String _bytesLabel(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Widget _mediaCacheSection() {
    final quota = _quota;
    quota?.setProjectSourceHashes(
      widget.session.media.map((entry) => entry.source.sourceHash),
    );
    final unavailable = quota == null;
    return Container(
      key: const Key('media-cache-section'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            key: const Key('media-cache-toggle'),
            onPressed: () {
              setState(() => _mediaCacheExpanded = !_mediaCacheExpanded);
              if (_mediaCacheExpanded) unawaited(_refreshCacheUsage());
            },
            child: Text(_mediaCacheExpanded ? '媒体缓存 ▾' : '媒体缓存 ▸'),
          ),
          if (_mediaCacheExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: unavailable
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          kIsWeb
                              ? mediaCacheWebUnavailableMessage
                              : '此平台未配置本地媒体缓存目录',
                          key: const Key('media-cache-unavailable'),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              key: const Key('media-cache-lru'),
                              onPressed: null,
                              child: const Text('按配额清理 LRU'),
                            ),
                            TextButton(
                              key: const Key('media-cache-clear'),
                              onPressed: null,
                              child: const Text('清空非 pin 缓存'),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'frames ${_bytesLabel(_cacheUsage?.framesBytes ?? 0)} · peaks ${_bytesLabel(_cacheUsage?.peaksBytes ?? 0)} · proxies ${_bytesLabel(_cacheUsage?.proxiesBytes ?? 0)}',
                          key: const Key('media-cache-usage'),
                        ),
                        Text(
                          '总配额 ${_bytesLabel(_cacheUsage?.quotaBytes ?? quota.quotaBytes)} · pin ${_cacheUsage?.pinnedCount ?? 0}',
                          key: const Key('media-cache-quota'),
                        ),
                        TextField(
                          key: const Key('media-cache-quota-input'),
                          controller: _quotaMb,
                          decoration: const InputDecoration(
                            labelText: '总配额 MB（256–16384）',
                          ),
                          keyboardType: TextInputType.number,
                          onSubmitted: (value) async {
                            final mb = int.tryParse(value.trim());
                            if (mb == null) return;
                            try {
                              await quota.setQuotaBytes(mb * 1024 * 1024);
                              await _refreshCacheUsage();
                            } on MediaCacheException catch (error) {
                              if (mounted) {
                                setState(() => _cacheMessage = error.code);
                              }
                            }
                          },
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              key: const Key('media-cache-lru'),
                              onPressed: _cacheBusy
                                  ? null
                                  : () => _runMediaCacheCleanup(
                                      clearUnpinned: false,
                                    ),
                              child: const Text('按配额清理 LRU'),
                            ),
                            TextButton(
                              key: const Key('media-cache-clear'),
                              onPressed: _cacheBusy
                                  ? null
                                  : () => _runMediaCacheCleanup(
                                      clearUnpinned: true,
                                    ),
                              child: const Text('清空非 pin 缓存'),
                            ),
                          ],
                        ),
                        if (_cacheMessage != null)
                          Text(
                            _cacheMessage!,
                            key: const Key('media-cache-message'),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  void _cancelActiveCacheCleanupFor(DesktopWorkbenchSession session) {
    final jobId = _activeCacheCleanupJobId;
    if (jobId == null) return;
    _activeCacheCleanupJobId = null;
    final status = session.backgroundScheduler.job(jobId)?.status;
    if (status != null && status.isActive) {
      session.professional.backgroundCoordinator.cancel(jobId);
    }
  }

  Future<void> _runMediaCacheCleanup({required bool clearUnpinned}) async {
    final quota = _quota;
    if (!mounted ||
        _cacheBusy ||
        _inFlightCacheCleanupFuture != null ||
        quota == null) {
      return;
    }
    final session = widget.session;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    bool isSameContext() =>
        mounted &&
        widget.session == session &&
        identical(_quota, quota) &&
        session.boundDraftId == startDraftId &&
        session.projectGeneration == startGeneration;

    setState(() {
      _cacheBusy = true;
      _cacheMessage = clearUnpinned ? '清空非 pin 缓存中…' : '按配额清理 LRU 中…';
    });

    String? cleanupJobId;
    Future<MediaCacheCleanupResult>? inFlightCleanupFuture;
    try {
      session.ensureBackgroundSchedulerReady();
      final nowUtc = session.backgroundSchedulerClock().toUtc();
      final seq = ++_cacheCleanupSeq;
      final operation = clearUnpinned ? 'clear_unpinned' : 'enforce_quota_lru';
      final titleZh = clearUnpinned ? '清空非 pin 媒体缓存' : '按配额清理 LRU 媒体缓存';

      bool isCanceledOrStale() =>
          !isSameContext() ||
          isBackgroundJobCanceledOrStale(
            session,
            cleanupJobId,
            startDraftId: startDraftId,
            startGeneration: startGeneration,
          );

      void cancelIfActive() {
        final id = cleanupJobId;
        if (id == null) return;
        if (session.backgroundScheduler.job(id)?.status.isActive == true) {
          session.professional.backgroundCoordinator.cancel(id);
        }
      }

      final request = BackgroundMediaJobRequest(
        fingerprint:
            'media-cache-cleanup:$operation:${nowUtc.microsecondsSinceEpoch}:$seq',
        priority: MediaJobPriority.playheadDirtyPrerender,
        kind: BackgroundTaskKind.projectArchive,
        writeLocks: const {'media-cache:write'},
        requiredResources: const {TaskResourceSlot.diskIo},
        estimatedBytes: (_cacheUsage?.totalBytes ?? 0)
            .clamp(0, 1 << 30)
            .toInt(),
        projectId: (startDraftId != null && startDraftId.isNotEmpty)
            ? startDraftId
            : null,
        generation: startGeneration,
        createdAt: nowUtc,
        userInitiated: true,
        metadata: {
          'operation': operation,
          'scope': 'media_cache',
          'titleZh': titleZh,
          'pinnedSourceCount': '${session.media.length}',
        },
      );

      final result = await session.professional.backgroundCoordinator
          .runScheduled<MediaCacheCleanupResult>(
            request,
            (context) async {
              cleanupJobId = context.job.jobId;
              _activeCacheCleanupJobId = cleanupJobId;
              if (inFlightCleanupFuture == null &&
                  (isTrueBackgroundTaskCancelReason(
                        context.cancellationToken.reason,
                      ) ||
                      isCanceledOrStale())) {
                cancelIfActive();
                throw ScheduledTaskCanceledException(
                  context.job.jobId,
                  'MEDIA_CACHE_CLEANUP_CANCELLED',
                );
              }
              context.reportIndeterminateProgress(
                stage: clearUnpinned
                    ? 'clearing_unpinned_media_cache'
                    : 'evicting_media_cache_lru',
              );
              if (inFlightCleanupFuture == null) {
                final future = () async {
                  quota.setProjectSourceHashes(
                    session.media.map((entry) => entry.source.sourceHash),
                  );
                  return clearUnpinned
                      ? await quota.clearUnpinned()
                      : await quota.enforceQuota();
                }();
                inFlightCleanupFuture = future;
                _inFlightCacheCleanupFuture = future;
              }
              final result = await inFlightCleanupFuture!;
              if (isTrueBackgroundTaskCancelReason(
                    context.cancellationToken.reason,
                  ) ||
                  isCanceledOrStale()) {
                cancelIfActive();
                throw ScheduledTaskCanceledException(
                  context.job.jobId,
                  'MEDIA_CACHE_CLEANUP_CANCELLED',
                );
              }
              context.reportProgress(1.0, stage: 'completed');
              return result;
            },
            supportsCooperativePause: false,
            retryOnFailure: false,
            onJobEnqueued: (id) {
              cleanupJobId = id;
              _activeCacheCleanupJobId = id;
            },
          );
      if (isSameContext()) {
        setState(() {
          _cacheUsage = result.usage;
          _cacheMessage = result.message;
        });
      }
    } on ScheduledTaskCanceledException {
      MediaCacheCleanupResult? finishedResult;
      if (inFlightCleanupFuture != null) {
        try {
          finishedResult = await inFlightCleanupFuture;
        } catch (_) {}
      }
      final finished = finishedResult;
      if (isSameContext()) {
        setState(() {
          _cacheMessage = '媒体缓存清理已取消';
          if (finished != null) {
            _cacheUsage = finished.usage;
          }
        });
      }
    } on MediaCacheException catch (error) {
      if (isSameContext()) {
        setState(() => _cacheMessage = error.code);
      }
    } catch (error) {
      if (isSameContext()) {
        setState(() => _cacheMessage = '$error');
      }
    } finally {
      if (_activeCacheCleanupJobId == cleanupJobId) {
        _activeCacheCleanupJobId = null;
      }
      if (identical(_inFlightCacheCleanupFuture, inFlightCleanupFuture)) {
        _inFlightCacheCleanupFuture = null;
      }
      if (mounted && _inFlightCacheCleanupFuture == null) {
        setState(() => _cacheBusy = false);
      }
    }
  }

  @override
  void didUpdateWidget(MediaBinPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _cancelActiveCacheCleanupFor(oldWidget.session);
      _cacheMessage = null;
    }
  }

  @override
  void dispose() {
    if (_pathCompleter != null && !_pathCompleter!.isCompleted) {
      _pathCompleter!.complete(null);
    }
    _pathInput.dispose();
    _quotaMb.dispose();
    _cancelActiveCacheCleanupFor(widget.session);
    super.dispose();
  }

  void _finishPathPrompt(String? value) {
    final completer = _pathCompleter;
    _pathCompleter = null;
    if (mounted) {
      setState(() => _pendingPathTitle = null);
    } else {
      _pendingPathTitle = null;
    }
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }

  Future<String?> _path(String title) async {
    if (_pathCompleter != null && !_pathCompleter!.isCompleted) {
      _pathCompleter!.complete(null);
    }
    final completer = Completer<String?>();
    _pathInput.clear();
    setState(() {
      _pendingPathTitle = title;
      _pathCompleter = completer;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_pathCompleter, completer) ||
          completer.isCompleted ||
          _pendingPathTitle == null) {
        return;
      }
      final cardContext = _pathCardRevealKey.currentContext;
      if (cardContext != null && cardContext.mounted) {
        Scrollable.ensureVisible(cardContext);
      }
    });
    final value = await completer.future;
    return value?.trim().isEmpty == true ? null : value;
  }

  Future<MediaBinEntry> _collectIfConfigured(
    MediaBinEntry entry, {
    required String? draft,
  }) async {
    final collector = widget.collectMedia ?? widget.session.mediaCollector;
    final root = widget.session.projectRoot;
    final effectiveRoot = (root != null && root.trim().isNotEmpty)
        ? root
        : (widget.session.webLogicalRelativePaths ? draft : null);
    if (collector == null || effectiveRoot == null || effectiveRoot.trim().isEmpty) {
      return entry;
    }
    return collector(
      entry,
      projectRoot: effectiveRoot,
      isCancelled: () => !mounted || widget.session.boundDraftId != draft,
    );
  }

  Future<void> _import() async {
    final path = await _path('导入媒体');
    if (path == null || widget.probe == null) return;
    final draft = widget.session.boundDraftId;
    final startGeneration = widget.session.projectGeneration;
    widget.session.ensureBackgroundSchedulerReady();
    await _run(() async {
      final nowUtc = widget.session.backgroundSchedulerClock().toUtc();
      MediaBinEntry? collected;
      try {
        collected = await widget.session.professional.backgroundCoordinator
            .runScheduled<MediaBinEntry>(
              BackgroundMediaJobRequest(
                fingerprint:
                    'source-probe:import:$path:${nowUtc.microsecondsSinceEpoch}',
                priority: MediaJobPriority.playheadDirtyPrerender,
                kind: BackgroundTaskKind.sourceProbe,
                estimatedBytes: 256 * 1024,
                createdAt: nowUtc,
                metadata: {'operation': 'import', 'path': path},
              ),
              (context) async {
                context.reportIndeterminateProgress(stage: 'probing_media');
                final probed = await widget.probe!(path);
                if (!mounted ||
                    widget.session.boundDraftId != draft ||
                    widget.session.projectGeneration != startGeneration ||
                    context.cancellationToken.isCanceled) {
                  return probed;
                }
                context.reportProgress(0.6, stage: 'collecting_media');
                final c = await _collectIfConfigured(probed, draft: draft);
                context.reportProgress(1.0, stage: 'completed');
                return c;
              },
            );
      } on ScheduledTaskCanceledException {
        return;
      }
      if (!mounted ||
          widget.session.boundDraftId != draft ||
          widget.session.projectGeneration != startGeneration) {
        return;
      }
      widget.session.putMedia(collected);
    });
  }

  Future<void> _relink(MediaBinEntry old) async {
    final path = await _path('Relink ${old.name}');
    if (path == null || widget.probe == null) return;
    final draft = widget.session.boundDraftId;
    final startGeneration = widget.session.projectGeneration;
    widget.session.ensureBackgroundSchedulerReady();
    await _run(() async {
      final nowUtc = widget.session.backgroundSchedulerClock().toUtc();
      MediaBinEntry? collected;
      try {
        collected = await widget.session.professional.backgroundCoordinator
            .runScheduled<MediaBinEntry>(
              BackgroundMediaJobRequest(
                fingerprint:
                    'source-probe:relink:${old.id}:$path:${nowUtc.microsecondsSinceEpoch}',
                priority: MediaJobPriority.playheadDirtyPrerender,
                kind: BackgroundTaskKind.sourceProbe,
                sourceId: old.id,
                estimatedBytes: 256 * 1024,
                createdAt: nowUtc,
                metadata: {
                  'operation': 'relink',
                  'assetId': old.id,
                  'path': path,
                },
              ),
              (context) async {
                context.reportIndeterminateProgress(stage: 'probing_relink');
                final candidate = await widget.probe!(path);
                if (!mounted ||
                    widget.session.boundDraftId != draft ||
                    widget.session.projectGeneration != startGeneration ||
                    context.cancellationToken.isCanceled) {
                  return candidate;
                }
                // Validate identity before copying bytes into projectRoot.
                const OfflineRelinkService().relink(old, candidate);
                context.reportProgress(0.6, stage: 'collecting_media');
                final c = await _collectIfConfigured(candidate, draft: draft);
                context.reportProgress(1.0, stage: 'completed');
                return c;
              },
            );
      } on ScheduledTaskCanceledException {
        return;
      }
      if (!mounted ||
          widget.session.boundDraftId != draft ||
          widget.session.projectGeneration != startGeneration) {
        return;
      }
      widget.session.relinkMedia(old.id, collected);
    });
  }

  Future<void> _collectExternalMedia() async {
    final collector = widget.collectMedia ?? widget.session.mediaCollector;
    if (collector == null) return;
    final session = widget.session;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    session.ensureBackgroundSchedulerReady();
    await _run(() async {
      final nowUtc = session.backgroundSchedulerClock().toUtc();
      final coordinator = session.professional.backgroundCoordinator;
      final scheduler = session.backgroundScheduler;
      String? jobId;
      Future<PreparedExternalMediaCollection>? inFlightFuture;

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

      PreparedExternalMediaCollection? prepared;
      try {
        prepared = await coordinator
            .runScheduled<PreparedExternalMediaCollection>(
              BackgroundMediaJobRequest(
                fingerprint:
                    'source-probe:collect-external:${nowUtc.microsecondsSinceEpoch}',
                priority: MediaJobPriority.playheadDirtyPrerender,
                kind: BackgroundTaskKind.sourceProbe,
                estimatedBytes: 256 * 1024,
                userInitiated: true,
                createdAt: nowUtc,
                metadata: const {
                  'operation': 'collect_external_media',
                  'titleZh': '收纳工程素材',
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
                    'COLLECT_EXTERNAL_CANCELED',
                  );
                }
                context.reportIndeterminateProgress(stage: 'collecting_media');
                inFlightFuture ??= session.prepareExternalMediaCollection(
                  collector,
                  isCancelled: checkCanceled,
                );
                final result = await inFlightFuture!;
                if (checkCanceled()) {
                  cancelIfActive();
                  throw ScheduledTaskCanceledException(
                    context.job.jobId,
                    'COLLECT_EXTERNAL_CANCELED',
                  );
                }
                context.reportProgress(1.0, stage: 'completed');
                return result;
              },
              supportsCooperativePause: true,
              retryOnFailure: false,
              onJobEnqueued: (id) => jobId = id,
            );
      } on ScheduledTaskCanceledException {
        return;
      }
      if (!mounted ||
          session.boundDraftId != startDraftId ||
          session.projectGeneration != startGeneration ||
          isBackgroundJobCanceledOrStale(
            session,
            jobId,
            startDraftId: startDraftId,
            startGeneration: startGeneration,
          )) {
        return;
      }
      session.commitExternalMediaCollection(prepared);
    });
  }

  Future<void> _proxy(MediaBinEntry entry) async {
    final draft = widget.session.boundDraftId;
    final startGeneration = widget.session.projectGeneration;
    widget.session.ensureBackgroundSchedulerReady();
    await _run(() async {
      final requested = entry.proxyOverride ?? widget.session.proxyMode;
      final mode = requested == ProxyMode.original ? ProxyMode.half : requested;
      final nowUtc = widget.session.backgroundSchedulerClock().toUtc();
      ProxyArtifact? result;
      try {
        result = await widget.session.professional.backgroundCoordinator
            .runScheduled<ProxyArtifact>(
              BackgroundMediaJobRequest(
                fingerprint:
                    'media-bin-proxy:${entry.source.sourceHash}:${mode.name}',
                priority: MediaJobPriority.selectedHighResProxy,
                kind: BackgroundTaskKind.highResProxy,
                writeLocks: {'proxy:${entry.source.sourceHash}:${mode.name}'},
                sourceId: entry.id,
                estimatedBytes: 1024 * 1024,
                createdAt: nowUtc,
                metadata: {
                  'assetId': entry.id,
                  'sourceHash': entry.source.sourceHash,
                  'mode': mode.name,
                },
              ),
              (context) async {
                context.reportIndeterminateProgress(stage: 'generating_proxy');
                final artifact = await manager.generate(entry, mode);
                context.reportProgress(1.0, stage: 'completed');
                return artifact;
              },
            );
      } on ScheduledTaskCanceledException {
        return;
      }
      if (!mounted ||
          widget.session.boundDraftId != draft ||
          widget.session.projectGeneration != startGeneration) {
        return;
      }
      final matches = widget.session.media.where(
        (e) =>
            e.id == entry.id && e.source.sourceHash == entry.source.sourceHash,
      );
      if (matches.isEmpty) return;
      final current = matches.first;
      widget.session.putMedia(
        current.copyWith(
          proxies: [...current.proxies.where((p) => p.mode != mode), result],
        ),
      );
    });
  }

  bool _canInsert(MediaBinEntry entry) {
    if (!entry.offline) return true;
    manager.globalMode = widget.session.proxyMode;
    try {
      manager.playbackSource(entry);
      return true;
    } on MediaCacheException {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return Material(
      color: const Color(EditingBayTokens.canvas),
      clipBehavior: Clip.antiAlias,
      child: ListenableBuilder(
        listenable: widget.session,
        builder: (context, _) {
          final totalMedia = widget.session.media.length;
          final offlineMedia = widget.session.media
              .where((e) => e.offline)
              .length;
          final canImport = !busy && widget.probe != null;
          final canRefresh = !busy && widget.exists != null;
          final canCollect =
              !busy &&
              (widget.collectMedia ?? widget.session.mediaCollector) != null;
          return CustomScrollView(
            key: MediaBinPanel.panelKey,
            scrollDirection: Axis.vertical,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        key: MediaBinPanel.statusBadgeKey,
                        liveRegion: true,
                        child: Material(
                          color: const Color(EditingBayTokens.surfaceRaised),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: radius,
                            side: BorderSide(
                              color: Color(
                                offlineMedia > 0
                                    ? EditingBayTokens.statusError
                                    : EditingBayTokens.hairline,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              '素材 $totalMedia · 离线 $offlineMedia · ${proxyLabel(widget.session.proxyMode)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(
                                  offlineMedia > 0
                                      ? EditingBayTokens.statusError
                                      : EditingBayTokens.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: canImport,
                          child: TextButton(
                            key: MediaBinPanel.importButtonKey,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(
                                EditingBayTokens.minTouch,
                                EditingBayTokens.minTouch,
                              ),
                            ),
                            onPressed: canImport ? _import : null,
                            child: const Text('导入媒体'),
                          ),
                        ),
                      ),
                      if (widget.session.hasUncollectedExternalMedia) ...[
                        const Text(
                          '有素材未收纳',
                          key: Key('media-bin-uncollected-notice'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        MergeSemantics(
                          child: Semantics(
                            button: true,
                            enabled: canCollect,
                            child: TextButton(
                              key: const Key('media-bin-collect-external'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(
                                  EditingBayTokens.minTouch,
                                  EditingBayTokens.minTouch,
                                ),
                              ),
                              onPressed: canCollect ? _collectExternalMedia : null,
                              child: const Text('收纳工程素材'),
                            ),
                          ),
                        ),
                      ],
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: canRefresh,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(
                                EditingBayTokens.minTouch,
                                EditingBayTokens.minTouch,
                              ),
                            ),
                            onPressed: canRefresh
                                ? () => _refresh(userInitiated: true)
                                : null,
                            child: const Text('检测离线'),
                          ),
                        ),
                      ),
                      DropdownButton<MediaBinType>(
                        hint: const Text('全部类型'),
                        value: filter.type,
                        items: [
                          const DropdownMenuItem<MediaBinType>(
                            value: null,
                            child: Text('全部类型'),
                          ),
                          for (final t in MediaBinType.values)
                            DropdownMenuItem(value: t, child: Text(t.name)),
                        ],
                        onChanged: (v) => setState(() => filter.type = v),
                      ),
                      DropdownButton<MediaBinStatus>(
                        hint: const Text('全部状态'),
                        value: filter.status,
                        items: [
                          const DropdownMenuItem<MediaBinStatus>(
                            value: null,
                            child: Text('全部状态'),
                          ),
                          for (final t in MediaBinStatus.values)
                            DropdownMenuItem(value: t, child: Text(t.name)),
                        ],
                        onChanged: (v) => setState(() => filter.status = v),
                      ),
                    ],
                  ),
                  if (widget.probe == null)
                    const Text(
                      '此平台未配置媒体文件适配器；不伪造导入/重连',
                      style: TextStyle(color: Color(EditingBayTokens.textSecondary)),
                    ),
                  TextField(
                    key: MediaBinPanel.searchFieldKey,
                    decoration: const InputDecoration(labelText: '搜索素材'),
                    onChanged: (v) => setState(() => filter.query = v),
                  ),
                  TextField(
                    decoration: const InputDecoration(labelText: '标签（逗号分隔）'),
                    onChanged: (v) => setState(
                      () => filter.tags = v
                          .split(',')
                          .map((v) => v.trim())
                          .where((v) => v.isNotEmpty)
                          .toSet(),
                    ),
                  ),
                  if (message != null)
                    Semantics(
                      key: MediaBinPanel.messageKey,
                      liveRegion: true,
                      child: Text(
                        message!,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusWarn),
                        ),
                      ),
                    ),
                  if (busy)
                    const Text(
                      '处理中 / generating',
                      style: TextStyle(color: Color(EditingBayTokens.statusInfo)),
                    ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_pendingPathTitle != null)
                      KeyedSubtree(
                        key: _pathCardRevealKey,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 6,
                              horizontal: 4,
                            ),
                            child: Material(
                              key: MediaBinPanel.pathInlineCardKey,
                              color: const Color(EditingBayTokens.surfaceRaised),
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: radius,
                                side: const BorderSide(
                                  color: Color(EditingBayTokens.hairline),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _pendingPathTitle!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Color(EditingBayTokens.textPrimary),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      key: MediaBinPanel.pathFieldKey,
                                      controller: _pathInput,
                                      decoration: const InputDecoration(
                                        labelText: '本地文件路径 / 适配器 URI',
                                      ),
                                      onSubmitted: _finishPathPrompt,
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      alignment: WrapAlignment.end,
                                      spacing: 8,
                                      children: [
                                        MergeSemantics(
                                          child: Semantics(
                                            button: true,
                                            enabled: true,
                                            child: TextButton(
                                              style: TextButton.styleFrom(
                                                minimumSize: const Size(
                                                  EditingBayTokens.minTouch,
                                                  EditingBayTokens.minTouch,
                                                ),
                                              ),
                                              onPressed: () => _finishPathPrompt(null),
                                              child: const Text('取消'),
                                            ),
                                          ),
                                        ),
                                        MergeSemantics(
                                          child: Semantics(
                                            button: true,
                                            enabled: true,
                                            child: FilledButton(
                                              key: MediaBinPanel.pathConfirmKey,
                                              style: FilledButton.styleFrom(
                                                minimumSize: const Size(
                                                  EditingBayTokens.minTouch,
                                                  EditingBayTokens.minTouch,
                                                ),
                                              ),
                                              onPressed: () =>
                                                  _finishPathPrompt(_pathInput.text),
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
                      ),
                    OfflineMediaRelinkPanel(
                      session: widget.session,
                      probe: widget.probe,
                      listDirectoryFiles: widget.listDirectoryFiles,
                    ),
                    StreamingArchivePanel(
                      session: widget.session,
                      port: widget.archivePort,
                      defaultArchivePath: widget.defaultArchivePath,
                      defaultUnpackDirectory: widget.defaultUnpackDirectory,
                      onUnpacked: widget.onArchiveUnpacked,
                    ),
                    Builder(
                      builder: (context) {
                        final videoCount = _registeredVideoAssetCount();
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 4,
                          ),
                          child: Material(
                            key: MediaBinPanel.assetLifecycleSectionKey,
                            color: const Color(EditingBayTokens.surface),
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: radius,
                              side: const BorderSide(
                                color: Color(EditingBayTokens.hairline),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MergeSemantics(
                                  child: Semantics(
                                    button: true,
                                    enabled: true,
                                    toggled: _assetLifecycleExpanded,
                                    selected: _assetLifecycleExpanded,
                                    label: '资产与预览代理，已登记 $videoCount 项',
                                    child: InkWell(
                                      key: MediaBinPanel.assetLifecycleToggleKey,
                                      borderRadius: radius,
                                      onTap: () => setState(() {
                                        _assetLifecycleExpanded =
                                            !_assetLifecycleExpanded;
                                      }),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: EditingBayTokens.minTouch,
                                          minWidth: EditingBayTokens.minTouch,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.video_settings_outlined,
                                                size: 18,
                                                color: Color(
                                                  EditingBayTokens.accent,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  '资产与预览代理 · 已登记 $videoCount 项',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Color(
                                                      EditingBayTokens
                                                          .textPrimary,
                                                    ),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                _assetLifecycleExpanded
                                                    ? Icons.expand_less
                                                    : Icons.expand_more,
                                                size: 20,
                                                color: const Color(
                                                  EditingBayTokens
                                                      .textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (_assetLifecycleExpanded) ...[
                                  const Divider(
                                    height: 1,
                                    color: Color(EditingBayTokens.hairline),
                                  ),
                                  ProjectAssetLifecycleStrip(
                                    session: widget.session,
                                    onRequestAppendVideoAsset:
                                        widget.onRequestAppendVideoAsset,
                                    onRequestAttachPreviewProxies:
                                        widget.onRequestAttachPreviewProxies,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    for (final e in filter.filter(widget.session.media).where((
                      e,
                    ) {
                      final q = widget.session.railQuery.trim().toLowerCase();
                      if (q.isEmpty) return true;
                      return e.name.toLowerCase().contains(q) ||
                          e.source.assetId.toLowerCase().contains(q) ||
                          e.tags.any((tag) => tag.toLowerCase().contains(q));
                    }))
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 4,
                        ),
                        child: Material(
                          key: MediaBinPanel.mediaEntryKey(e.id),
                          color: const Color(EditingBayTokens.surface),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: radius,
                            side: BorderSide(
                              color: Color(
                                e.offline
                                    ? EditingBayTokens.statusError
                                    : EditingBayTokens.hairline,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${e.offline ? '离线 OFFLINE · ' : ''}${e.name} · ${e.type.name}',
                                  style: TextStyle(
                                    color: Color(
                                      e.offline
                                          ? EditingBayTokens.statusError
                                          : EditingBayTokens.textPrimary,
                                    ),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Proxy: ${manager.status(e, widget.session.proxyMode == ProxyMode.original ? ProxyMode.half : widget.session.proxyMode).name}',
                                  style: const TextStyle(
                                    color: Color(
                                      EditingBayTokens.textSecondary,
                                    ),
                                  ),
                                ),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    DropdownButton<ProxyMode>(
                                      hint: const Text('跟随全局'),
                                      value: e.proxyOverride,
                                      items: [
                                        const DropdownMenuItem<ProxyMode>(
                                          value: null,
                                          child: Text('跟随全局'),
                                        ),
                                        for (final p in ProxyMode.values)
                                          DropdownMenuItem(
                                            value: p,
                                            child: Text(proxyLabel(p)),
                                          ),
                                      ],
                                      onChanged: busy
                                          ? null
                                          : (p) {
                                              widget.session.putMedia(
                                                e.copyWith(
                                                  proxyOverride: p,
                                                  clearProxyOverride: p == null,
                                                ),
                                              );
                                            },
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(
                                          EditingBayTokens.minTouch,
                                          EditingBayTokens.minTouch,
                                        ),
                                      ),
                                      onPressed:
                                          busy ||
                                              widget.generator == null ||
                                              e.offline ||
                                              e.type != MediaBinType.video
                                          ? null
                                          : () => _proxy(e),
                                      child: const Text('生成代理'),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(
                                          EditingBayTokens.minTouch,
                                          EditingBayTokens.minTouch,
                                        ),
                                      ),
                                      onPressed: busy || widget.probe == null
                                          ? null
                                          : () => _relink(e),
                                      child: const Text('Relink'),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(
                                          EditingBayTokens.minTouch,
                                          EditingBayTokens.minTouch,
                                        ),
                                      ),
                                      onPressed: !_canInsert(e)
                                          ? null
                                          : () {
                                              widget.session.insertClip(
                                                assetId: e.id,
                                                label: e.name,
                                                durationUs: e.source.durationUs,
                                                trackId:
                                                    e.type == MediaBinType.audio
                                                    ? 'A1'
                                                    : 'V1',
                                              );
                                              widget.onInsert?.call();
                                            },
                                      child: const Text('插入时间线'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _mediaCacheSection(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
