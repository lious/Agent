import 'dart:async';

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
  final DesktopWorkbenchSession session;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        TextButton(
          key: const Key('media-bin-open'),
          onPressed: onOpen,
          child: const Text('素材箱'),
        ),
        DropdownButton<ProxyMode>(
          key: const Key('global-proxy-mode'),
          value: session.proxyMode,
          items: [
            for (final mode in ProxyMode.values)
              DropdownMenuItem(value: mode, child: Text(proxyLabel(mode))),
          ],
          onChanged: (mode) {
            if (mode != null) session.setProxyMode(mode);
          },
        ),
        if (session.proxyMode != ProxyMode.original) const Text('未生成的代理不可用'),
        if (session.media.any((e) => e.offline))
          TextButton(
            key: const Key('offline-media-banner'),
            onPressed: onOpen,
            child: Text(
              '离线媒体 ${session.media.where((e) => e.offline).length} · Relink',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
  );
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
  });
  final DesktopWorkbenchSession session;
  final MediaProbe? probe;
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
  @override
  State<MediaBinPanel> createState() => _MediaBinPanelState();
}

class _MediaBinPanelState extends State<MediaBinPanel> {
  final filter = MediaBinController();
  late final manager = ProxyMediaManager(generator: widget.generator);
  String? message;
  bool busy = false;
  bool _assetLifecycleExpanded = false;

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
    Future.microtask(_refresh);
  }

  Future<void> _refresh() async {
    if (widget.exists == null) return;
    await _run(() async {
      final before = widget.session.media;
      final result = await const OfflineRelinkService().detect(
        before,
        widget.exists!,
      );
      if (!mounted ||
          widget.session.media.map((e) => e.source.uri).join() !=
              before.map((e) => e.source.uri).join()) {
        return;
      }
      widget.session.refreshMediaStatus(result);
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

  @override
  void dispose() {
    if (_pathCompleter != null && !_pathCompleter!.isCompleted) {
      _pathCompleter!.complete(null);
    }
    _pathInput.dispose();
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
    final value = await completer.future;
    return value?.trim().isEmpty == true ? null : value;
  }

  Future<void> _import() async {
    final path = await _path('导入媒体');
    if (path == null || widget.probe == null) return;
    final draft = widget.session.boundDraftId;
    await _run(() async {
      final entry = await widget.probe!(path);
      if (!mounted || widget.session.boundDraftId != draft) return;
      widget.session.putMedia(entry);
    });
  }

  Future<void> _relink(MediaBinEntry old) async {
    final path = await _path('Relink ${old.name}');
    if (path == null || widget.probe == null) return;
    final draft = widget.session.boundDraftId;
    await _run(() async {
      final candidate = await widget.probe!(path);
      if (!mounted || widget.session.boundDraftId != draft) return;
      widget.session.relinkMedia(old.id, candidate);
    });
  }

  Future<void> _proxy(MediaBinEntry entry) async {
    final draft = widget.session.boundDraftId;
    await _run(() async {
      final requested = entry.proxyOverride ?? widget.session.proxyMode;
      final mode = requested == ProxyMode.original ? ProxyMode.half : requested;
      final result = await manager.generate(entry, mode);
      if (!mounted || widget.session.boundDraftId != draft) return;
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
  Widget build(BuildContext context) => Material(
    child: ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) => Column(
        key: const Key('media-bin-panel'),
        children: [
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                key: const Key('media-bin-import'),
                onPressed: busy || widget.probe == null ? null : _import,
                child: const Text('导入媒体'),
              ),
              TextButton(
                onPressed: busy || widget.exists == null ? null : _refresh,
                child: const Text('检测离线'),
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
          if (widget.probe == null) const Text('此平台未配置媒体文件适配器；不伪造导入/重连'),
          TextField(
            key: const Key('media-bin-search'),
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
            Text(message!, key: const Key('media-bin-message')),
          if (busy) const Text('处理中 / generating'),
          if (_pendingPathTitle != null)
            Container(
              key: const Key('media-path-inline-card'),
              margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _pendingPathTitle!,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('media-path-field'),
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
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                        ),
                        onPressed: () => _finishPathPrompt(null),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        key: const Key('media-path-confirm'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                        ),
                        onPressed: () => _finishPathPrompt(_pathInput.text),
                        child: const Text('确认'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              children: [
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
                    return Container(
                      key: const Key('media-bin-asset-lifecycle-section'),
                      margin: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            button: true,
                            toggled: _assetLifecycleExpanded,
                            label: '资产与预览代理，已登记 $videoCount 项',
                            child: InkWell(
                              key: const Key(
                                'media-bin-asset-lifecycle-toggle',
                              ),
                              borderRadius: BorderRadius.circular(8),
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
                                        color: Color(EditingBayTokens.accent),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '资产与预览代理 · 已登记 $videoCount 项',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(
                                              EditingBayTokens.textPrimary,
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
                                          EditingBayTokens.textSecondary,
                                        ),
                                      ),
                                    ],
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
                    );
                  },
                ),
                for (final e in filter.filter(widget.session.media).where((e) {
                  final q = widget.session.railQuery.trim().toLowerCase();
                  if (q.isEmpty) return true;
                  return e.name.toLowerCase().contains(q) ||
                      e.source.assetId.toLowerCase().contains(q) ||
                      e.tags.any((tag) => tag.toLowerCase().contains(q));
                }))
                  Column(
                    key: Key('media-entry-${e.id}'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${e.offline ? '离线 OFFLINE · ' : ''}${e.name} · ${e.type.name}',
                        style: TextStyle(
                          color: e.offline
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                      ),
                      Text(
                        'Proxy: ${manager.status(e, widget.session.proxyMode == ProxyMode.original ? ProxyMode.half : widget.session.proxyMode).name}',
                      ),
                      Wrap(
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
                            onPressed: busy || widget.probe == null
                                ? null
                                : () => _relink(e),
                            child: const Text('Relink'),
                          ),
                          TextButton(
                            onPressed: !_canInsert(e)
                                ? null
                                : () {
                                    widget.session.insertClip(
                                      assetId: e.id,
                                      label: e.name,
                                      durationUs: e.source.durationUs,
                                      trackId: e.type == MediaBinType.audio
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
              ],
            ),
          ),
        ],
      ),
    ),
  );
}


