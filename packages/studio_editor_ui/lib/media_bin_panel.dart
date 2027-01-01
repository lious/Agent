import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'workbench_editing_bay_theme.dart';
import 'offline_media_relink_panel.dart';
import 'professional_nle_adapter.dart';
import 'project_asset_lifecycle_controls.dart';
import 'streaming_archive_panel.dart';
import 'workbench_locale.dart';
import 'workbench_mediabin_keymaps_monitor_3panels_i18n.dart';
import 'workbench_session.dart';

/// Slice 2: inherit an ancestor language scope, otherwise bind the shared
/// workbench locale store so standalone mounts follow language switches.
Widget _mediaSettingsLocaleScope(BuildContext context, WidgetBuilder builder) {
  if (WorkbenchLocaleScope.maybeOf(context) != null) {
    return Builder(builder: builder);
  }
  return WorkbenchLocaleHost(
    store: WorkbenchLocaleStore.shared,
    builder: builder,
  );
}

StudioUiLocale _mediaSettingsLocale(BuildContext context) =>
    WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;

String _proxyModeDisplayLabel(BuildContext context, ProxyMode mode) =>
    switch (mode) {
      ProxyMode.original => workbenchTr(context, 'media.original'),
      ProxyMode.half => workbenchTr(context, 'media.half'),
      ProxyMode.quarter => workbenchTr(context, 'media.quarter'),
    };

String _mediaTypeLabel(BuildContext context, MediaBinType type) =>
    workbenchTr(context, 'media.type.${type.name}');

String _mediaStatusLabel(BuildContext context, MediaBinStatus status) =>
    workbenchTr(context, 'media.status.${status.name}');

String _proxyStatusLabel(BuildContext context, ProxyStatus status) =>
    workbenchTr(context, 'media.proxyStatus.${status.name}');

/// Maps a fixed host/service message to the current language. Unknown text
/// stays unchanged in Simplified Chinese; other languages show a localized
/// status followed by the original detail inside Unicode isolates.
String mediaSettingsExternalText(
  BuildContext context,
  String raw, {
  bool failed = false,
}) {
  final key = WorkbenchCatalog.mediaSettingsFixedTextKey(raw);
  if (key != null) return workbenchTr(context, key);
  if (_mediaSettingsLocale(context) == StudioUiLocale.zhHans) return raw;
  final generic = workbenchTr(
    context,
    failed ? 'media.externalFailed' : 'media.externalInfo',
  );
  return '$generic \u2068$raw\u2069';
}

/// Typed notice: either a local translation key or raw external text.
/// No string prefix encoding, so host text can never be misread as a key.
final class _LocalizedNotice {
  const _LocalizedNotice.key(String this.key) : raw = null;
  const _LocalizedNotice.external(String this.raw) : key = null;

  final String? key;
  final String? raw;

  String render(BuildContext context) {
    final k = key;
    if (k != null) return workbenchTr(context, k);
    return mediaSettingsExternalText(context, raw ?? '', failed: true);
  }
}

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
  Widget build(BuildContext context) =>
      _mediaSettingsLocaleScope(context, _buildScoped);

  Widget _buildScoped(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final offlineCount = session.media.where((e) => e.offline).length;
    return Material(
      color: Color(palette.surface),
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
                    foregroundColor: Color(palette.textPrimary),
                  ),
                  onPressed: onOpen,
                  child: Text(workbenchTr(context, 'wb.mediaBin')),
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
                        child: Text(_proxyModeDisplayLabel(context, mode)),
                      ),
                  ],
                  onChanged: (mode) {
                    if (mode != null) session.setProxyMode(mode);
                  },
                ),
              ),
            ),
            if (session.proxyMode != ProxyMode.original)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  workbenchTr(context, 'media.proxyUnavailable'),
                  style: TextStyle(color: Color(palette.statusWarn)),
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
                      foregroundColor: Color(palette.statusError),
                    ),
                    onPressed: onOpen,
                    child: Text(
                      workbenchTr(context, 'media.offlineBanner', {
                        'count': offlineCount,
                      }),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String proxyLabel(
  ProxyMode mode, {
  StudioUiLocale locale = StudioUiLocale.zhHans,
}) => A52MediaBinStrings(locale).proxyLabel(mode);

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
  _LocalizedNotice? message;
  bool busy = false;
  bool _assetLifecycleExpanded = false;
  bool _mediaCacheExpanded = false;
  MediaCacheUsage? _cacheUsage;
  _LocalizedNotice? _cacheMessage;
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
      if (mounted) setState(() => message = _LocalizedNotice.external('$e'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  final _pathInput = TextEditingController();
  Completer<String?>? _pathCompleter;
  String? _pendingRelinkName;
  bool _pendingPathIsRelink = false;
  bool get _pathPromptOpen => _pathCompleter != null;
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

  String _pendingPathTitleText(BuildContext context) {
    if (_pendingPathIsRelink) {
      return workbenchTr(context, 'media.relinkTitle', {
        'name': _pendingRelinkName ?? '',
      });
    }
    return workbenchTr(context, 'media.import');
  }

  Widget _mediaCacheSection(BuildContext context) {
    final palette = EditingBayPalette.of(context);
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
        border: Border.all(color: Color(palette.hairline)),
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(workbenchTr(context, 'media.cache'))),
                Icon(
                  _mediaCacheExpanded ? Icons.expand_less : Icons.expand_more,
                ),
              ],
            ),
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
                              ? workbenchTr(
                                  context,
                                  'media.cacheWebUnavailable',
                                )
                              : workbenchTr(context, 'media.cacheUnavailable'),
                          key: const Key('media-cache-unavailable'),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              key: const Key('media-cache-lru'),
                              onPressed: null,
                              child: Text(
                                workbenchTr(context, 'media.cacheLru'),
                              ),
                            ),
                            TextButton(
                              key: const Key('media-cache-clear'),
                              onPressed: null,
                              child: Text(
                                workbenchTr(context, 'media.cacheClear'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          workbenchTr(context, 'media.cacheUsage', {
                            'frames': _bytesLabel(
                              _cacheUsage?.framesBytes ?? 0,
                            ),
                            'peaks': _bytesLabel(_cacheUsage?.peaksBytes ?? 0),
                            'proxies': _bytesLabel(
                              _cacheUsage?.proxiesBytes ?? 0,
                            ),
                          }),
                          key: const Key('media-cache-usage'),
                        ),
                        Text(
                          workbenchTr(context, 'media.cacheQuota', {
                            'quota': _bytesLabel(
                              _cacheUsage?.quotaBytes ?? quota.quotaBytes,
                            ),
                            'pinned': _cacheUsage?.pinnedCount ?? 0,
                          }),
                          key: const Key('media-cache-quota'),
                        ),
                        TextField(
                          key: const Key('media-cache-quota-input'),
                          controller: _quotaMb,
                          decoration: InputDecoration(
                            labelText: workbenchTr(
                              context,
                              'media.cacheQuotaInput',
                            ),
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
                                setState(
                                  () => _cacheMessage =
                                      _LocalizedNotice.external(error.code),
                                );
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
                              child: Text(
                                workbenchTr(context, 'media.cacheLru'),
                              ),
                            ),
                            TextButton(
                              key: const Key('media-cache-clear'),
                              onPressed: _cacheBusy
                                  ? null
                                  : () => _runMediaCacheCleanup(
                                      clearUnpinned: true,
                                    ),
                              child: Text(
                                workbenchTr(context, 'media.cacheClear'),
                              ),
                            ),
                          ],
                        ),
                        if (_cacheMessage != null)
                          Text(
                            _cacheMessage!.render(context),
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
      _cacheMessage = _LocalizedNotice.key(
        clearUnpinned ? 'media.cacheClearing' : 'media.cacheLruRunning',
      );
    });

    String? cleanupJobId;
    Future<MediaCacheCleanupResult>? inFlightCleanupFuture;
    try {
      session.ensureBackgroundSchedulerReady();
      final nowUtc = session.backgroundSchedulerClock().toUtc();
      final seq = ++_cacheCleanupSeq;
      final operation = clearUnpinned ? 'clear_unpinned' : 'enforce_quota_lru';
      final titleZh = const A52MediaBinStrings(StudioUiLocale.zhHans).cacheCleanupTitle(clearUnpinned: clearUnpinned);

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
          _cacheMessage = result.message == null
              ? null
              : _LocalizedNotice.external(result.message!);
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
          _cacheMessage = const _LocalizedNotice.key('media.cacheCanceled');
          if (finished != null) {
            _cacheUsage = finished.usage;
          }
        });
      }
    } on MediaCacheException catch (error) {
      if (isSameContext()) {
        setState(() => _cacheMessage = _LocalizedNotice.external(error.code));
      }
    } catch (error) {
      if (isSameContext()) {
        setState(() => _cacheMessage = _LocalizedNotice.external('$error'));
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
      setState(() => _pendingPathIsRelink = false);
    } else {
      _pendingPathIsRelink = false;
    }
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }

  Future<String?> _path({required String? relinkName}) async {
    if (_pathCompleter != null && !_pathCompleter!.isCompleted) {
      _pathCompleter!.complete(null);
    }
    final completer = Completer<String?>();
    _pathInput.clear();
    setState(() {
      _pendingPathIsRelink = relinkName != null;
      _pendingRelinkName = relinkName;
      _pathCompleter = completer;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_pathCompleter, completer) ||
          completer.isCompleted ||
          !_pathPromptOpen) {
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
    if (collector == null ||
        effectiveRoot == null ||
        effectiveRoot.trim().isEmpty) {
      return entry;
    }
    return collector(
      entry,
      projectRoot: effectiveRoot,
      isCancelled: () => !mounted || widget.session.boundDraftId != draft,
    );
  }

  Future<void> _import() async {
    final path = await _path(relinkName: null);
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
    final path = await _path(relinkName: old.name);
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
        prepared = await coordinator.runScheduled<PreparedExternalMediaCollection>(
          BackgroundMediaJobRequest(
            fingerprint:
                'source-probe:collect-external:${nowUtc.microsecondsSinceEpoch}',
            priority: MediaJobPriority.playheadDirtyPrerender,
            kind: BackgroundTaskKind.sourceProbe,
            estimatedBytes: 256 * 1024,
            userInitiated: true,
            createdAt: nowUtc,
            metadata: {
              'operation': 'collect_external_media',
              'titleZh': const A52MediaBinStrings(StudioUiLocale.zhHans).collectExternalMediaTitle,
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
  Widget build(BuildContext context) =>
      _mediaSettingsLocaleScope(context, _buildScoped);

  Widget _buildScoped(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return Material(
      color: Color(palette.canvas),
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
                        Directionality(
                          key: const Key('a52_media_bin_technical_ltr'),
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '$totalMedia/$offlineMedia · ${widget.session.proxyMode.name}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(palette.textSecondary),
                            ),
                          ),
                        ),
                        Semantics(
                          key: MediaBinPanel.statusBadgeKey,
                          liveRegion: true,
                          child: Material(
                            color: Color(palette.surfaceRaised),
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: radius,
                              side: BorderSide(
                                color: Color(
                                  offlineMedia > 0
                                      ? palette.statusError
                                      : palette.hairline,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Text(
                                workbenchTr(context, 'media.summary', {
                                  'total': totalMedia,
                                  'offline': offlineMedia,
                                  'proxy': _proxyModeDisplayLabel(
                                    context,
                                    widget.session.proxyMode,
                                  ),
                                }),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(
                                    offlineMedia > 0
                                        ? palette.statusError
                                        : palette.textSecondary,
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
                              child: Text(workbenchTr(context, 'media.import')),
                            ),
                          ),
                        ),
                        if (widget.session.hasUncollectedExternalMedia) ...[
                          Text(
                            workbenchTr(context, 'media.uncollected'),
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
                                onPressed: canCollect
                                    ? _collectExternalMedia
                                    : null,
                                child: Text(
                                  workbenchTr(context, 'media.collect'),
                                ),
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
                              child: Text(
                                workbenchTr(context, 'media.detectOffline'),
                              ),
                            ),
                          ),
                        ),
                        IntrinsicWidth(
                          child: DropdownButton<MediaBinType>(
                            isExpanded: true,
                            hint: Text(workbenchTr(context, 'media.allTypes')),
                            value: filter.type,
                            items: [
                              DropdownMenuItem<MediaBinType>(
                                value: null,
                                child: Text(
                                  workbenchTr(context, 'media.allTypes'),
                                ),
                              ),
                              for (final t in MediaBinType.values)
                                DropdownMenuItem(
                                  value: t,
                                  child: Text(_mediaTypeLabel(context, t)),
                                ),
                            ],
                            onChanged: (v) => setState(() => filter.type = v),
                          ),
                        ),
                        IntrinsicWidth(
                          child: DropdownButton<MediaBinStatus>(
                            isExpanded: true,
                            hint: Text(
                              workbenchTr(context, 'media.allStatuses'),
                            ),
                            value: filter.status,
                            items: [
                              DropdownMenuItem<MediaBinStatus>(
                                value: null,
                                child: Text(
                                  workbenchTr(context, 'media.allStatuses'),
                                ),
                              ),
                              for (final t in MediaBinStatus.values)
                                DropdownMenuItem(
                                  value: t,
                                  child: Text(_mediaStatusLabel(context, t)),
                                ),
                            ],
                            onChanged: (v) => setState(() => filter.status = v),
                          ),
                        ),
                      ],
                    ),
                    if (widget.probe == null)
                      Text(
                        workbenchTr(context, 'media.noAdapter'),
                        style: TextStyle(color: Color(palette.textSecondary)),
                      ),
                    TextField(
                      key: MediaBinPanel.searchFieldKey,
                      decoration: InputDecoration(
                        labelText: workbenchTr(context, 'media.search'),
                      ),
                      onChanged: (v) => setState(() => filter.query = v),
                    ),
                    TextField(
                      decoration: InputDecoration(
                        labelText: workbenchTr(context, 'media.tags'),
                      ),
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
                          message!.render(context),
                          style: TextStyle(color: Color(palette.statusWarn)),
                        ),
                      ),
                    if (busy)
                      Text(
                        workbenchTr(context, 'media.busy'),
                        style: TextStyle(color: Color(palette.statusInfo)),
                      ),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_pathPromptOpen)
                      KeyedSubtree(
                        key: _pathCardRevealKey,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          child: Material(
                            key: MediaBinPanel.pathInlineCardKey,
                            color: Color(palette.surfaceRaised),
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: radius,
                              side: BorderSide(color: Color(palette.hairline)),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _pendingPathTitleText(context),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Color(palette.textPrimary),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: TextField(
                                      key: MediaBinPanel.pathFieldKey,
                                      controller: _pathInput,
                                      textDirection: TextDirection.ltr,
                                      decoration: InputDecoration(
                                        label: Directionality(
                                          textDirection: Directionality.of(
                                            context,
                                          ),
                                          child: Text(
                                            workbenchTr(
                                              context,
                                              'media.pathLabel',
                                            ),
                                          ),
                                        ),
                                      ),
                                      onSubmitted: _finishPathPrompt,
                                    ),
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
                                            onPressed: () =>
                                                _finishPathPrompt(null),
                                            child: Text(
                                              workbenchTr(
                                                context,
                                                'common.cancel',
                                              ),
                                            ),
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
                                            onPressed: () => _finishPathPrompt(
                                              _pathInput.text,
                                            ),
                                            child: Text(
                                              workbenchTr(
                                                context,
                                                'common.confirm',
                                              ),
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
                            color: Color(palette.surface),
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: radius,
                              side: BorderSide(color: Color(palette.hairline)),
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
                                    label: workbenchTr(
                                      context,
                                      'media.assetsSectionSemantics',
                                      {'count': videoCount},
                                    ),
                                    child: InkWell(
                                      key:
                                          MediaBinPanel.assetLifecycleToggleKey,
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
                                              Icon(
                                                Icons.video_settings_outlined,
                                                size: 18,
                                                color: Color(palette.accent),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  workbenchTr(
                                                    context,
                                                    'media.assetsSection',
                                                    {'count': videoCount},
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Color(
                                                      EditingBayPalette.of(
                                                        context,
                                                      ).textPrimary,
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
                                                color: Color(
                                                  EditingBayPalette.of(
                                                    context,
                                                  ).textSecondary,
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
                                  Divider(
                                    height: 1,
                                    color: Color(palette.hairline),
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
                          color: Color(palette.surface),
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: radius,
                            side: BorderSide(
                              color: Color(
                                e.offline
                                    ? palette.statusError
                                    : palette.hairline,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${e.offline ? workbenchTr(context, 'media.offlinePrefix') : ''}${e.name} · ${_mediaTypeLabel(context, e.type)}',
                                  style: TextStyle(
                                    color: Color(
                                      e.offline
                                          ? palette.statusError
                                          : palette.textPrimary,
                                    ),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  workbenchTr(context, 'media.proxyLine', {
                                    'status': _proxyStatusLabel(
                                      context,
                                      manager.status(
                                        e,
                                        widget.session.proxyMode ==
                                                ProxyMode.original
                                            ? ProxyMode.half
                                            : widget.session.proxyMode,
                                      ),
                                    ),
                                  }),
                                  style: TextStyle(
                                    color: Color(palette.textSecondary),
                                  ),
                                ),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    IntrinsicWidth(
                                      child: DropdownButton<ProxyMode>(
                                        isExpanded: true,
                                        hint: Text(
                                          workbenchTr(
                                            context,
                                            'media.followGlobal',
                                          ),
                                        ),
                                        value: e.proxyOverride,
                                        items: [
                                          DropdownMenuItem<ProxyMode>(
                                            value: null,
                                            child: Text(
                                              workbenchTr(
                                                context,
                                                'media.followGlobal',
                                              ),
                                            ),
                                          ),
                                          for (final p in ProxyMode.values)
                                            DropdownMenuItem(
                                              value: p,
                                              child: Text(
                                                _proxyModeDisplayLabel(
                                                  context,
                                                  p,
                                                ),
                                              ),
                                            ),
                                        ],
                                        onChanged: busy
                                            ? null
                                            : (p) {
                                                widget.session.putMedia(
                                                  e.copyWith(
                                                    proxyOverride: p,
                                                    clearProxyOverride:
                                                        p == null,
                                                  ),
                                                );
                                              },
                                      ),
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
                                      child: Text(
                                        workbenchTr(
                                          context,
                                          'media.generateProxy',
                                        ),
                                      ),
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
                                      child: Text(
                                        workbenchTr(context, 'media.relink'),
                                      ),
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
                                      child: Text(
                                        workbenchTr(context, 'media.insert'),
                                      ),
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
                  children: [_mediaCacheSection(context)],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
