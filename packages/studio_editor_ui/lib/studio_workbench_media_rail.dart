/// Left media and prefab rail for the four-zone editing bay.
/// This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/prefab_asset_library_panel.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

@Deprecated('Use DesktopWorkbenchShell / _MediaPane instead. Retained temporarily for backward-compatible tests.')
class WorkbenchMediaRail extends StatelessWidget {
  const WorkbenchMediaRail({
    super.key,
    required this.controller,
    this.panelControllers,
    this.prefabLoader,
    this.prefabRegistry,
    this.iconOnly = false,
    this.showContent = true,
  });

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panelControllers;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;
  final bool iconOnly;
  final bool showContent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const Key('workbench-left-rail'),
      color: theme.colorScheme.surface,
      child: Row(
        children: [
          _IconColumn(controller: controller),
          if (showContent && !iconOnly)
            VerticalDivider(width: 1, color: theme.dividerColor),
          if (showContent && !iconOnly)
            Expanded(
              child: WorkbenchRailContent(
                controller: controller,
                panelControllers: panelControllers,
                prefabLoader: prefabLoader,
                prefabRegistry: prefabRegistry,
              ),
            ),
        ],
      ),
    );
  }
}

class _IconColumn extends StatelessWidget {
  const _IconColumn({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          for (final dest in WorkbenchRailDestination.values)
            Tooltip(
              message: dest.label,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: minTouchLogicalPx,
                  minHeight: minTouchLogicalPx,
                ),
                child: IconButton(
                  key: Key(dest.keyName),
                  isSelected: controller.rail == dest,
                  tooltip: dest.label,
                  onPressed: () => controller.selectRail(dest),
                  icon: Icon(
                    dest.icon,
                    color: controller.rail == dest
                        ? theme.colorScheme.primary
                        : theme.iconTheme.color,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: controller.rail == dest
                        ? theme.colorScheme.primary.withValues(alpha: 0.16)
                        : null,
                    side: controller.rail == dest
                        ? BorderSide(color: theme.colorScheme.primary)
                        : BorderSide.none,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

@Deprecated('Use DesktopWorkbenchShell / _MediaPane instead. Retained temporarily for backward-compatible tests.')
class WorkbenchRailContent extends StatelessWidget {
  const WorkbenchRailContent({
    super.key,
    required this.controller,
    this.panelControllers,
    this.prefabLoader,
    this.prefabRegistry,
  });

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panelControllers;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('workbench-rail-content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            key: const Key('workbench-rail-search'),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search ${controller.rail.label.toLowerCase()}',
              prefixIcon: const Icon(Icons.search, size: 20),
            ),
            onChanged: controller.setRailQuery,
          ),
        ),
        Expanded(child: _body(context)),
      ],
    );
  }

  Widget _body(BuildContext context) {
    switch (controller.rail) {
      case WorkbenchRailDestination.media:
        return _MediaBin(controller: controller);
      case WorkbenchRailDestination.filters:
      case WorkbenchRailDestination.transitions:
      case WorkbenchRailDestination.captions:
      case WorkbenchRailDestination.stickers:
      case WorkbenchRailDestination.playTemplates:
        return _PrefabHost(
          loader: prefabLoader,
          registry: prefabRegistry,
        );
      case WorkbenchRailDestination.tools:
        return _ToolsHost(
          controller: controller,
          panelControllers: panelControllers,
        );
    }
  }
}

class _MediaBin extends StatelessWidget {
  const _MediaBin({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final query = controller.railQuery.trim().toLowerCase();
    final clips = [
      for (final track in controller.tracks)
        for (final clip in track.clips)
          if (query.isEmpty || clip.label.toLowerCase().contains(query))
            (track, clip),
    ];
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        const EditingBaySectionTitle('Project media'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            'Local media bin / no cloud ingest claimed',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        for (final entry in clips)
          ListTile(
            key: Key('workbench-media-${entry.$2.id}'),
            leading: Icon(
              entry.$1.kind == WorkbenchTrackKind.audio
                  ? Icons.audiotrack_outlined
                  : Icons.movie_outlined,
            ),
            title: Text(entry.$2.label),
            subtitle: Text(entry.$1.label),
            selected: controller.selectedClipId == entry.$2.id,
            onTap: () =>
                controller.selectClip(entry.$2.id, trackId: entry.$1.id),
          ),
        if (clips.isEmpty)
          const ListTile(title: Text('No clips match the current filter')),
      ],
    );
  }
}

class _PrefabHost extends StatelessWidget {
  const _PrefabHost({this.loader, this.registry});

  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle(PrefabAssetLibraryPanel.title),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Original packable starter library · local preview',
            key: Key('workbench-prefab-honesty'),
          ),
        ),
        Expanded(
          child: PrefabAssetBrowser(loader: loader, registry: registry),
        ),
      ],
    );
  }
}

class _ToolsHost extends StatelessWidget {
  const _ToolsHost({required this.controller, this.panelControllers});

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panelControllers;

  @override
  Widget build(BuildContext context) {
    final selected = controller.selectedToolPanel;
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        const EditingBaySectionTitle('Capability panels'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final panel in EditingBayPanelId.values)
                ChoiceChip(
                  key: Key('workbench-tool-${panel.panelKey}'),
                  label: Text(panel.title),
                  avatar: Icon(panel.icon, size: 16),
                  selected: selected == panel,
                  onSelected: (_) => controller.selectToolPanel(panel),
                ),
            ],
          ),
        ),
        if (selected == null)
          const ListTile(
            title: Text('Select a capability panel to open it here'),
          )
        else if (panelControllers == null)
          ListTile(
            leading: EditingBayPanelIcon(selected),
            title: Text(selected.title),
            subtitle: const Text(
              'Panel host not attached · local preview only',
            ),
          )
        else
          KeyedSubtree(
            key: const Key('workbench-tool-panel-host'),
            child: panelControllers!.buildPanel(
              featureEntryForPanel(selected),
            ),
          ),
      ],
    );
  }
}
