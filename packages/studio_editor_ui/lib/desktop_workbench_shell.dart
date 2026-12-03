/// Responsive four-zone desktop workbench shell with drawer tools,
/// desktop splitters, and a timeline. Web-safe, no dart:io.
library;

import 'mounted_cast_panel.dart';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

class DesktopWorkbenchShell extends StatelessWidget {
  const DesktopWorkbenchShell({
    super.key,
    required this.session,
    required this.drafts,
    required this.profile,
    required this.controllers,
    required this.onBackToHub,
    required this.onOpenSettings,
    this.widthOverride,
    this.prefabLoader,
    this.prefabRegistry,
  });

  final DesktopWorkbenchSession session;
  final CreationDraftsController drafts;
  final StudioPlatformUxProfile profile;
  final ShellPanelControllers controllers;
  final VoidCallback onBackToHub;
  final VoidCallback onOpenSettings;
  final double? widthOverride;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([session, drafts]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = widthOverride ?? constraints.maxWidth;
            final layout = layoutWidthFor(width);
            return Stack(
              key: const Key('desktop-workbench-shell'),
              children: [
                Column(
                  children: [
                    _TopBar(
                      session: session,
                      drafts: drafts,
                      profile: profile,
                      onBackToHub: onBackToHub,
                      onOpenSettings: onOpenSettings,
                    ),
                    Expanded(
                      child: _UpperStage(
                        session: session,
                        profile: profile,
                        controllers: controllers,
                        layout: layout,
                        width: width,
                        prefabLoader: prefabLoader,
                        prefabRegistry: prefabRegistry,
                      ),
                    ),
                    _TimelineDock(
                      session: session,
                      profile: profile,
                      layout: layout,
                      height:
                          constraints.maxHeight *
                          (layout == WorkbenchLayoutWidth.compact
                              ? 0.28
                              : session.timelineFraction),
                    ),
                  ],
                ),
                if (session.cheatsheetOpen)
                  _Cheatsheet(profile: profile, session: session),
                if (session.settingsOpen)
                  Positioned.fill(
                    child: SettingsCapabilityCenter(
                      profile: profile,
                      controllers: controllers,
                      selected: session.settingsEntry,
                      onSelect: session.openSettings,
                      onClose: session.closeSettings,
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.session,
    required this.drafts,
    required this.profile,
    required this.onBackToHub,
    required this.onOpenSettings,
  });

  final DesktopWorkbenchSession session;
  final CreationDraftsController drafts;
  final StudioPlatformUxProfile profile;
  final VoidCallback onBackToHub;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final modifier = profile.primaryModifierLabel;
    final title = drafts.openDraft?.title ?? '未命名工程';
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            IconButton(
              key: const Key('workbench-back-to-hub'),
              tooltip: '返回创作首页',
              onPressed: onBackToHub,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: _TitleField(drafts: drafts, title: title),
            ),

            _iconAction(
              key: 'workbench-undo',
              icon: Icons.undo,
              tooltip: profile.showShortcutBadges ? '撤销 $modifier+Z' : '撤销',
              onPressed: session.canUndo ? session.undo : null,
            ),
            _iconAction(
              key: 'workbench-redo',
              icon: Icons.redo,
              tooltip: profile.showShortcutBadges
                  ? '重做 $modifier+Shift+Z'
                  : '重做',
              onPressed: session.canRedo ? session.redo : null,
            ),
            Text(
              '${(session.zoom * 100).round()}%',
              key: const Key('workbench-zoom-label'),
            ),
            EditingBayActionButton(
              key: const Key('workbench-export'),
              label: profile.showShortcutBadges ? '导出 $modifier+E' : '导出',
              onPressed: () => session.handleShortcut(DesktopShortcutId.export),
            ),
            IconButton(
              key: const Key('workbench-cheatsheet-toggle'),
              tooltip: '快捷键速查',
              onPressed: () =>
                  session.handleShortcut(DesktopShortcutId.toggleCheatsheet),
              icon: const Icon(Icons.help_outline),
            ),
            IconButton(
              key: const Key('workbench-settings'),
              tooltip: '设置与能力',
              onPressed: onOpenSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconAction({
    required String key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      key: Key(key),
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }
}

class _TitleField extends StatefulWidget {
  const _TitleField({required this.drafts, required this.title});

  final CreationDraftsController drafts;
  final String title;

  @override
  State<_TitleField> createState() => _TitleFieldState();
}

class _TitleFieldState extends State<_TitleField> {
  late final TextEditingController _controller;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.title);
  }

  @override
  void didUpdateWidget(covariant _TitleField old) {
    super.didUpdateWidget(old);
    if (old.title != widget.title && _controller.text != widget.title) {
      _controller.text = widget.title;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_editing) {
      return GestureDetector(
        onTap: () => setState(() => _editing = true),
        child: Text(
          widget.title,
          key: const Key('workbench-title'),
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      );
    }
    return TextField(
      key: const Key('workbench-title-field'),
      controller: _controller,
      autofocus: true,
      decoration: const InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: '工程标题',
      ),
      onSubmitted: (value) {
        final id = widget.drafts.openDraftId;
        if (id != null) widget.drafts.rename(id, value);
        setState(() => _editing = false);
      },
    );
  }
}

class _UpperStage extends StatelessWidget {
  const _UpperStage({
    required this.session,
    required this.profile,
    required this.controllers,
    required this.layout,
    required this.width,
    this.prefabLoader,
    this.prefabRegistry,
  });

  final DesktopWorkbenchSession session;
  final StudioPlatformUxProfile profile;
  final ShellPanelControllers controllers;
  final WorkbenchLayoutWidth layout;
  final double width;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;

  @override
  Widget build(BuildContext context) {
    final compact =
        layout == WorkbenchLayoutWidth.compact ||
        !profile.showDesktopPointerSplitters;
    if (compact) {
      return DefaultTabController(
        length: 3,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(key: Key('workbench-compact-preview-tab'), text: '预览'),
                Tab(key: Key('workbench-compact-media-tab'), text: '素材'),
                Tab(key: Key('workbench-compact-inspector-tab'), text: '检查器'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _Preview(session: session),
                  _MediaPane(
                    session: session,
                    loader: prefabLoader,
                    registry: prefabRegistry,
                  ),
                  _DrawerPane(session: session, controllers: controllers),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final left = width * session.leftFraction;
    final right = width * session.rightFraction;
    return Row(
      children: [
        SizedBox(
          width: left.clamp(160, width * 0.4),
          child: _MediaPane(
            session: session,
            loader: prefabLoader,
            registry: prefabRegistry,
          ),
        ),
        _Splitter(
          keyName: 'workbench-splitter-left',
          cursor: SystemMouseCursors.resizeColumn,
          onDrag: (dx) =>
              session.setLeftFraction(session.leftFraction + dx / width),
          onReset: session.resetLayout,
        ),
        Expanded(child: _Preview(session: session)),
        _Splitter(
          keyName: 'workbench-splitter-right',
          cursor: SystemMouseCursors.resizeColumn,
          onDrag: (dx) =>
              session.setRightFraction(session.rightFraction - dx / width),
          onReset: session.resetLayout,
        ),
        SizedBox(
          width: right.clamp(200, width * 0.45),
          child: _DrawerPane(session: session, controllers: controllers),
        ),
      ],
    );
  }
}

class _MediaPane extends StatelessWidget {
  const _MediaPane({required this.session, this.loader, this.registry});

  final DesktopWorkbenchSession session;
  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Wrap(
          children: [
            TextButton(
              key: const Key('media-insert'),
              onPressed: () => session.insertClip(
                assetId: session.appliedPrefabs.isEmpty
                    ? null
                    : session.appliedPrefabs.last.assetId,
                label: session.appliedPrefabs.isEmpty
                    ? '新素材'
                    : session.appliedPrefabs.last.label,
              ),
              child: const Text('插入素材片段'),
            ),
            TextButton(
              key: const Key('media-overwrite'),
              onPressed: () => session.insertClip(
                assetId: session.appliedPrefabs.isEmpty
                    ? null
                    : session.appliedPrefabs.last.assetId,
                label: session.appliedPrefabs.isEmpty
                    ? '新素材'
                    : session.appliedPrefabs.last.label,
                overwrite: true,
              ),
              child: const Text('覆盖素材片段'),
            ),
          ],
        ),
        Expanded(
          child: WorkbenchPrefabMediaPane(
            loader: loader,
            registry: registry,
            onApply: (asset) => session.applyPrefab(
              assetId: asset.id,
              label: asset.label,
              type: asset.type,
            ),
          ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.session});

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ColoredBox(
            color: const Color(EditingBayTokens.canvas),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: MountedCastPanel(session: session)),
                  Text(
                    _timecode(session.playheadUs),
                    key: const Key('workbench-preview'),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
        AppliedPrefabStatusBar(
          items: session.appliedPrefabs,
          onRemove: session.removePrefab,
        ),
        if (session.mountedTemplateLabel != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '已挂载模板：${session.mountedTemplateLabel}',
              key: const Key('workbench-mounted-template'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                IconButton(
                  key: const Key('workbench-frame-back'),
                  tooltip: '上一帧',
                  onPressed: () =>
                      session.handleShortcut(DesktopShortcutId.frameBack),
                  icon: const Icon(Icons.skip_previous),
                ),
                IconButton(
                  key: const Key('workbench-play'),
                  tooltip: session.isPlaying ? '暂停' : '播放',
                  onPressed: () =>
                      session.handleShortcut(DesktopShortcutId.playPause),
                  icon: Icon(
                    session.isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                ),
                IconButton(
                  key: const Key('workbench-frame-forward'),
                  tooltip: '下一帧',
                  onPressed: () =>
                      session.handleShortcut(DesktopShortcutId.frameForward),
                  icon: const Icon(Icons.skip_next),
                ),
                Text(
                  _timecode(session.playheadUs),
                  key: const Key('workbench-timecode'),
                ),
                TextButton(
                  key: const Key('workbench-mark-in'),
                  onPressed: () =>
                      session.handleShortcut(DesktopShortcutId.markIn),
                  child: Text('入点 ${session.inPointUs ?? '—'}'),
                ),
                TextButton(
                  key: const Key('workbench-mark-out'),
                  onPressed: () =>
                      session.handleShortcut(DesktopShortcutId.markOut),
                  child: Text('出点 ${session.outPointUs ?? '—'}'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DrawerPane extends StatelessWidget {
  const _DrawerPane({required this.session, required this.controllers});

  final DesktopWorkbenchSession session;
  final ShellPanelControllers controllers;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in workbenchDrawerEntries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ChoiceChip(
                      key: Key('workbench-drawer-tab-${entry.name}'),
                      label: Text(featureEntryTitle(entry)),
                      selected: session.drawerTool == entry,
                      onSelected: (_) => session.openDrawer(entry),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          AppliedPrefabStatusBar(
            items: session.appliedPrefabs,
            onRemove: session.removePrefab,
          ),
          Expanded(
            child: session.drawerTool == null
                ? MountedCastPanel(session: session, controls: true)
                : SingleChildScrollView(
                    key: const Key('workbench-drawer-body'),
                    child: controllers.buildPanel(session.drawerTool!),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TimelineDock extends StatelessWidget {
  const _TimelineDock({
    required this.session,
    required this.profile,
    required this.layout,
    required this.height,
  });

  final DesktopWorkbenchSession session;
  final StudioPlatformUxProfile profile;
  final WorkbenchLayoutWidth layout;
  final double height;

  @override
  Widget build(BuildContext context) {
    final showSplitter =
        profile.showDesktopPointerSplitters &&
        layout != WorkbenchLayoutWidth.compact;
    return Column(
      children: [
        if (showSplitter)
          _Splitter(
            keyName: 'workbench-splitter-timeline',
            cursor: SystemMouseCursors.resizeRow,
            vertical: true,
            onDrag: (dy) {
              final total =
                  (context.findRenderObject() as RenderBox?)?.size.height;
              // dy is movement of the splitter; shrink/grow the dock.
              session.setTimelineFraction(
                session.timelineFraction - dy / (total ?? 600),
              );
            },
            onReset: session.resetLayout,
          ),
        if (session.appliedPrefabs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '时间线预制：${session.appliedPrefabs.map((item) => item.label).join(' · ')}',
              key: const Key('workbench-timeline-applied'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        SizedBox(
          height: height.clamp(120, 480),
          child: _TimelineBody(session: session),
        ),
      ],
    );
  }
}

class _TimelineBody extends StatelessWidget {
  const _TimelineBody({required this.session});

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final duration = session.timelineDurationUs;
    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          // Modifier state is applied by the parent shell; default to pan
          // here only if the shell already resolved the intent.
        }
      },
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(
                  onPressed: session.splitAtPlayhead,
                  child: const Text('分割'),
                ),
                TextButton(
                  onPressed: session.deleteSelected,
                  child: const Text('提升删除'),
                ),
                TextButton(
                  onPressed: session.extractSelected,
                  child: const Text('提取删除'),
                ),
                TextButton(
                  onPressed: session.duplicateSelected,
                  child: const Text('复制片段'),
                ),
                for (final rate in [0.5, 1.0, 1.5, 2.0])
                  TextButton(
                    onPressed: () => session.rateStretchSelected(rate),
                    child: Text('${rate}x'),
                  ),
                TextButton(
                  onPressed: () =>
                      session.trimSelected(leftDeltaUs: frameDurationUs),
                  child: const Text('入点+'),
                ),
                TextButton(
                  onPressed: () =>
                      session.trimSelected(leftDeltaUs: -frameDurationUs),
                  child: const Text('入点−'),
                ),
                TextButton(
                  onPressed: () =>
                      session.trimSelected(rightDeltaUs: frameDurationUs),
                  child: const Text('出点+'),
                ),
                TextButton(
                  onPressed: () =>
                      session.trimSelected(rightDeltaUs: -frameDurationUs),
                  child: const Text('出点−'),
                ),
                TextButton(onPressed: session.undo, child: const Text('撤销')),
                TextButton(onPressed: session.redo, child: const Text('重做')),
              ],
            ),
          ),
          SizedBox(
            height: 28,
            child: GestureDetector(
              key: const Key('workbench-ruler'),
              onTapDown: (details) =>
                  _scrub(details.localPosition.dx, duration),
              onHorizontalDragUpdate: (details) =>
                  _scrub(details.localPosition.dx, duration),
              child: CustomPaint(
                painter: _RulerPainter(
                  durationUs: duration,
                  playheadUs: session.playheadUs,
                  zoom: session.zoom,
                  scrollOffset: session.scrollOffset,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final track in session.tracks)
                  _TrackLane(
                    session: session,
                    track: track,
                    duration: duration,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _scrub(double dx, int duration) {
    // 800 px default mapping; LayoutBuilder would be more precise.
    final visual = (dx + session.scrollOffset) / session.zoom;
    final us = (visual / 800 * duration).round();
    session.scrubTo(us);
  }
}

class _TrackLane extends StatelessWidget {
  const _TrackLane({
    required this.session,
    required this.track,
    required this.duration,
  });

  final DesktopWorkbenchSession session;
  final WorkbenchTrack track;
  final int duration;

  @override
  Widget build(BuildContext context) {
    final clips = session.clips.where((c) => c.trackId == track.id);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(
              '${track.id}${track.locked ? ' 锁' : ''}${track.muted ? ' 静音' : ''}',
              key: Key('workbench-track-${track.id}'),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                for (final clip in clips)
                  _ClipBlock(session: session, clip: clip, duration: duration),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClipBlock extends StatelessWidget {
  const _ClipBlock({
    required this.session,
    required this.clip,
    required this.duration,
  });

  final DesktopWorkbenchSession session;
  final WorkbenchClip clip;
  final int duration;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final left =
              clip.startUs / duration * width * session.zoom -
              session.scrollOffset;
          final clipWidth = clip.durationUs / duration * width * session.zoom;
          return Stack(
            children: [
              Positioned(
                left: left.clamp(-40, width),
                width: clipWidth.clamp(24, width * 2),
                top: 4,
                bottom: 4,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => session.selectClip(clip.id),
                    onSecondaryTapDown: (details) =>
                        _clipMenu(context, details.globalPosition),
                    child: DecoratedBox(
                      key: Key('workbench-clip-${clip.id}'),
                      decoration: BoxDecoration(
                        color: Color(
                          clip.selected
                              ? EditingBayTokens.accent
                              : EditingBayTokens.surfaceRaised,
                        ),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          clip.muted ? '${clip.label} 静音' : clip.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _clipMenu(BuildContext context, Offset global) async {
    session.selectClip(clip.id);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        global.dx,
        global.dy,
        global.dx,
        global.dy,
      ),
      items: [
        PopupMenuItem(value: 'split', child: Text('分割')),
        PopupMenuItem(value: 'duplicate', child: Text('复制')),
        PopupMenuItem(value: 'mute', child: Text('静音')),
        PopupMenuItem(value: 'delete', child: Text('删除')),
        PopupMenuItem(value: 'extract', child: Text('涟漪提取删除')),
        for (final rate in ['0.5', '1.0', '1.5', '2.0'])
          PopupMenuItem(value: 'rate-$rate', child: Text('${rate}x')),
        PopupMenuItem(value: 'trim-left', child: Text('入点 +1帧')),
        PopupMenuItem(value: 'trim-right', child: Text('出点 -1帧')),
      ],
    );
    if (action == null) return;
    switch (action) {
      case 'extract':
        session.extractSelected();
      case 'trim-left':
        session.trimSelected(leftDeltaUs: frameDurationUs);
      case 'trim-right':
        session.trimSelected(rightDeltaUs: -frameDurationUs);
      case 'rate-0.5':
        session.rateStretchSelected(0.5);
      case 'rate-1.0':
        session.rateStretchSelected(1);
      case 'rate-1.5':
        session.rateStretchSelected(1.5);
      case 'rate-2.0':
        session.rateStretchSelected(2);
      case 'split':
        session.splitAtPlayhead();
      case 'duplicate':
        session.duplicateSelected();
      case 'mute':
        session.toggleMuteSelected();
      case 'delete':
        session.deleteSelected();
    }
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({
    required this.durationUs,
    required this.playheadUs,
    required this.zoom,
    required this.scrollOffset,
  });

  final int durationUs;
  final int playheadUs;
  final double zoom;
  final double scrollOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(EditingBayTokens.hairline);
    canvas.drawRect(
      Offset.zero & size,
      paint..color = const Color(EditingBayTokens.surface),
    );
    final playX = playheadUs / durationUs * size.width * zoom - scrollOffset;
    final head = Paint()..color = const Color(EditingBayTokens.accent);
    canvas.drawRect(Rect.fromLTWH(playX - 1, 0, 2, size.height), head);
  }

  @override
  bool shouldRepaint(covariant _RulerPainter old) =>
      old.playheadUs != playheadUs ||
      old.zoom != zoom ||
      old.scrollOffset != scrollOffset;
}

class _Splitter extends StatelessWidget {
  const _Splitter({
    required this.keyName,
    required this.cursor,
    required this.onDrag,
    required this.onReset,
    this.vertical = false,
  });

  final String keyName;
  final MouseCursor cursor;
  final ValueChanged<double> onDrag;
  final VoidCallback onReset;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: cursor,
      child: GestureDetector(
        key: Key(keyName),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: vertical
            ? null
            : (details) => onDrag(details.delta.dx),
        onVerticalDragUpdate: vertical
            ? (details) => onDrag(details.delta.dy)
            : null,
        onPanUpdate: (details) =>
            onDrag(vertical ? details.delta.dy : details.delta.dx),
        onDoubleTap: onReset,
        child: SizedBox(
          width: vertical ? null : 12,
          height: vertical ? 12 : null,
          child: ColoredBox(color: Color(EditingBayTokens.hairline)),
        ),
      ),
    );
  }
}

class _Cheatsheet extends StatelessWidget {
  const _Cheatsheet({required this.profile, required this.session});

  final StudioPlatformUxProfile profile;
  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        onTap: () => session.handleShortcut(DesktopShortcutId.toggleCheatsheet),
        child: ColoredBox(
          color: const Color(0x88000000),
          child: Center(
            child: Material(
              key: const Key('workbench-cheatsheet'),
              color: Theme.of(context).colorScheme.surface,
              child: SizedBox(
                width: 420,
                height: 520,
                child: ListView(
                  children: [
                    const ListTile(title: Text('快捷键速查')),
                    for (final spec in officialDesktopShortcutSpecs)
                      ListTile(
                        dense: true,
                        title: Text(spec.label),
                        trailing: Text(
                          spec.hintFor(profile.interactionPlatform),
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
}

String _timecode(int us) {
  final totalMs = us ~/ 1000;
  final ms = totalMs % 1000;
  final totalSec = totalMs ~/ 1000;
  final s = totalSec % 60;
  final m = (totalSec ~/ 60) % 60;
  final h = totalSec ~/ 3600;
  String two(int n) => n.toString().padLeft(2, '0');
  String three(int n) => n.toString().padLeft(3, '0');
  return '${two(h)}:${two(m)}:${two(s)}.${three(ms)}';
}
