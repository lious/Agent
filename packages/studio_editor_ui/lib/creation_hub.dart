/// Three-layer creation hub: a three-layer home that never stacks
/// settings, diagnostics, or compliance panels. Web-safe, no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

class CreationHubScreen extends StatelessWidget {
  const CreationHubScreen({
    super.key,
    required this.drafts,
    required this.profile,
    required this.onOpenDraft,
    required this.onHubAction,
    required this.onOpenSettings,
    this.onOpenHandoff,
    this.onUseTemplate,
    this.prefabLoader,
    this.prefabRegistry,
    this.mediaToolbar,
  });

  final CreationDraftsController drafts;
  final StudioPlatformUxProfile profile;
  final ValueChanged<CreationDraft> onOpenDraft;
  final ValueChanged<StudioFeatureEntry> onHubAction;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenHandoff;
  final ValueChanged<PrefabAsset>? onUseTemplate;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;
  final Widget? mediaToolbar;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: drafts,
      builder: (context, _) {
        final compact = profile.showBottomNavigation;
        final body = _body(context);
        return KeyedSubtree(
          key: const Key('creation-hub-screen'),
          child: Column(
            children: [
              if (!compact) _desktopNav(context),
              ?mediaToolbar,
              Expanded(child: body),
              if (compact) _bottomNav(context),
            ],
          ),
        );
      },
    );
  }

  Widget _desktopNav(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            _navButton(
              key: 'creation-hub-nav-home',
              icon: Icons.home_outlined,
              label: '创作',
              selected: drafts.section == CreationHubSection.home,
              onTap: () => drafts.setSection(CreationHubSection.home),
            ),
            _navButton(
              key: 'creation-hub-nav-drafts',
              icon: Icons.video_library_outlined,
              label: '草稿',
              selected: drafts.section == CreationHubSection.drafts,
              onTap: () => drafts.setSection(CreationHubSection.drafts),
            ),
            _navButton(
              key: 'creation-hub-nav-templates',
              icon: Icons.auto_awesome_motion_outlined,
              label: '模板',
              selected: drafts.section == CreationHubSection.templates,
              onTap: () => drafts.setSection(CreationHubSection.templates),
            ),
            const Spacer(),
            _navButton(
              key: 'creation-hub-nav-settings',
              icon: Icons.settings_outlined,
              label: '设置与能力',
              selected: false,
              onTap: onOpenSettings,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomNav(BuildContext context) {
    return NavigationBar(
      key: const Key('creation-hub-bottom-nav'),
      selectedIndex: switch (drafts.section) {
        CreationHubSection.home => 0,
        CreationHubSection.drafts => 1,
        CreationHubSection.templates => 2,
        CreationHubSection.settings => 3,
      },
      onDestinationSelected: (index) {
        if (index == 3) {
          onOpenSettings();
          return;
        }
        drafts.setSection(switch (index) {
          1 => CreationHubSection.drafts,
          2 => CreationHubSection.templates,
          _ => CreationHubSection.home,
        });
      },
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: '创作'),
        NavigationDestination(
          icon: Icon(Icons.video_library_outlined),
          label: '草稿',
        ),
        NavigationDestination(
          icon: Icon(Icons.auto_awesome_motion_outlined),
          label: '模板',
        ),
        NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置'),
      ],
    );
  }

  Widget _navButton({
    required String key,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextButton.icon(
        key: Key(key),
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
        style: TextButton.styleFrom(
          foregroundColor: selected ? Color(EditingBayTokens.accent) : null,
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (drafts.section == CreationHubSection.templates) {
      return Column(
        children: [
          _header(context),
          Expanded(child: _templates(context)),
        ],
      );
    }
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _header(context)),
        if (drafts.section == CreationHubSection.drafts)
          SliverToBoxAdapter(child: _draftsSection(context))
        else ...[
          SliverToBoxAdapter(child: _hero(context)),
          SliverToBoxAdapter(child: _shortcuts(context)),
          SliverToBoxAdapter(child: _draftsSection(context)),
        ],
      ],
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('创作', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          const Text(
            'code-layer creation hub / desktop shell',
            key: Key('creation-hub-honesty-badge'),
          ),
          if (profile.showWebBrowserDraftBanner)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                profile.draftStorageLabel,
                key: const Key('creation-hub-web-banner'),
              ),
            ),
          if (profile.showCrossDeviceHandoff)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('creation-hub-handoff'),
                onPressed: onOpenHandoff,
                icon: const Icon(Icons.devices_outlined),
                label: const Text('跨端协作接力'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final large = profile.useLargeTouchCtas;
    final buttonHeight = large ? minTouchLogicalPx + 8 : minTouchLogicalPx;
    Widget cta({
      required Key key,
      required String label,
      required VoidCallback onPressed,
      bool primary = false,
    }) {
      final child = primary
          ? FilledButton(key: key, onPressed: onPressed, child: Text(label))
          : OutlinedButton(key: key, onPressed: onPressed, child: Text(label));
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: buttonHeight, minWidth: 160),
        child: child,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              cta(
                key: const Key('creation-hub-start'),
                label: featureEntryTitle(StudioFeatureEntry.newVideoProject),
                primary: true,
                onPressed: () =>
                    onHubAction(StudioFeatureEntry.newVideoProject),
              ),
              cta(
                key: const Key('creation-hub-agent'),
                label: featureEntryTitle(StudioFeatureEntry.agentConversation),
                onPressed: () =>
                    onHubAction(StudioFeatureEntry.agentConversation),
              ),
              cta(
                key: const Key('creation-hub-ai-script'),
                label: featureEntryTitle(StudioFeatureEntry.aiScriptToFilm),
                onPressed: () => onHubAction(StudioFeatureEntry.aiScriptToFilm),
              ),
              cta(
key: const Key('creation-hub-image-edit'),
                label: featureEntryTitle(StudioFeatureEntry.imageEditErase),
                onPressed: () => onHubAction(StudioFeatureEntry.imageEditErase),
              ),
              cta(
                key: const Key('creation-hub-cast'),
                label: featureEntryTitle(StudioFeatureEntry.castCrew),
                onPressed: () => onHubAction(StudioFeatureEntry.castCrew),
              ),
              cta(
                key: const Key('creation-hub-murder'),
                label: featureEntryTitle(StudioFeatureEntry.murderMystery),
                onPressed: () => onHubAction(StudioFeatureEntry.murderMystery),
              ),
              cta(
                key: const Key('creation-hub-crew-play'),
                label: featureEntryTitle(StudioFeatureEntry.crewPlay),
                onPressed: () => onHubAction(StudioFeatureEntry.crewPlay),
              ),
              cta(
                key: const Key('creation-hub-mystery-play'),
                label: featureEntryTitle(StudioFeatureEntry.mysteryPlay),
                onPressed: () => onHubAction(StudioFeatureEntry.mysteryPlay),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('creation-hub-scenes-toggle'),
            onPressed: drafts.toggleScenesExpanded,
            child: Text(drafts.scenesExpanded ? '收起场景向导' : '展开场景向导'),
          ),
          if (drafts.scenesExpanded)
            large
                ? SizedBox(
                    height: buttonHeight + 16,
                    child: ListView(
                      key: const Key('creation-hub-scenes-scroll'),
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final scene in officialSceneEntries)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: buttonHeight,
                                minWidth: 140,
                              ),
                              child: OutlinedButton(
                                key: Key(
                                  'creation-hub-scene-${sceneIdFor(scene)}',
                                ),
                                onPressed: () => onHubAction(scene),
                                child: Text(featureEntryTitle(scene)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final scene in officialSceneEntries)
                        OutlinedButton(
                          key: Key('creation-hub-scene-${sceneIdFor(scene)}'),
                          onPressed: () => onHubAction(scene),
                          child: Text(featureEntryTitle(scene)),
                        ),
                    ],
                  ),
        ],
      ),
    );
  }

  Widget _shortcuts(BuildContext context) {
    const items = <(StudioFeatureEntry, Key)>[
      (StudioFeatureEntry.toolCaptions, Key('creation-hub-tool-captions')),
      (StudioFeatureEntry.toolAudio, Key('creation-hub-tool-audio')),
      (StudioFeatureEntry.toolErase, Key('creation-hub-tool-erase')),
      (StudioFeatureEntry.toolHdr, Key('creation-hub-tool-hdr')),
      (StudioFeatureEntry.toolPreview3d, Key('creation-hub-tool-preview3d')),
      (StudioFeatureEntry.toolCharacters, Key('creation-hub-tool-characters')),
      (StudioFeatureEntry.toolTemplates, Key('creation-hub-tool-templates')),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('快捷工具', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: profile.useLargeTouchCtas
                        ? minTouchLogicalPx
                        : 40,
                    minWidth: profile.useLargeTouchCtas ? 120 : 88,
                  ),
                  child: OutlinedButton(
                    key: item.$2,
                    onPressed: () => onHubAction(item.$1),
                    child: Text(featureEntryTitle(item.$1)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _templates(BuildContext context) {
    return CreationHubTemplateGallery(
      loader: prefabLoader,
      registry: prefabRegistry,
      compact: profile.showBottomNavigation,
      onUseTemplate: (asset) {
        final callback = onUseTemplate;
        if (callback != null) {
          callback(asset);
        } else {
          onHubAction(StudioFeatureEntry.toolTemplates);
        }
      },
    );
  }

  Widget _draftsSection(BuildContext context) {
    final visible = drafts.visible;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '我的草稿箱',
                  key: const Key('creation-hub-drafts'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              OutlinedButton(
                key: const Key('creation-hub-new-draft'),
                onPressed: () =>
                    onHubAction(StudioFeatureEntry.newVideoProject),
                child: const Text('新建草稿'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('creation-hub-search'),
            decoration: const InputDecoration(hintText: '搜索草稿', isDense: true),
            onChanged: drafts.setQuery,
          ),
          const SizedBox(height: 8),
          if (drafts.drafts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                key: const Key('creation-hub-drafts-empty'),
                children: [
                  const Text('草稿箱是空的'),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('creation-hub-empty-new-video'),
                    onPressed: () =>
                        onHubAction(StudioFeatureEntry.newVideoProject),
                    child: const Text('新建视频工程'),
                  ),
                ],
              ),
            )
          else if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                key: const Key('creation-hub-drafts-search-empty'),
                children: const [
                  Text('没有匹配的草稿'),
                ],
              ),
            )
          else
            for (final draft in visible) _draftCard(context, draft),
        ],
      ),
    );
  }

  Widget _draftCard(BuildContext context, CreationDraft draft) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onDoubleTap: () => onOpenDraft(draft),
        onSecondaryTapDown: (details) =>
            _showDraftMenu(context, draft, details.globalPosition),
        child: Card(
          key: Key('creation-hub-draft-${draft.id}'),
          child: ListTile(
            title: Text(draft.title),
            subtitle: Text(
              '${draftKindLabel(draft.kind)} · ${_stamp(draft.updatedAt)}',
            ),
            onTap: () {},
            trailing: IconButton(
              key: Key('creation-hub-draft-menu-${draft.id}'),
              tooltip: '草稿菜单',
              icon: const Icon(Icons.more_vert),
              onPressed: () =>
                  _showDraftMenu(context, draft, Offset.zero, useCenter: true),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDraftMenu(
    BuildContext context,
    CreationDraft draft,
    Offset globalPosition, {
    bool useCenter = false,
  }) async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('草稿菜单'),
        children: [
          SimpleDialogOption(
            key: const Key('draft-menu-open'),
            onPressed: () => Navigator.pop(context, 'open'),
            child: const Text('打开'),
          ),
          SimpleDialogOption(
            key: const Key('draft-menu-rename'),
            onPressed: () => Navigator.pop(context, 'rename'),
            child: const Text('重命名'),
          ),
          SimpleDialogOption(
            key: const Key('draft-menu-duplicate'),
            onPressed: () => Navigator.pop(context, 'duplicate'),
            child: const Text('复制'),
          ),
          SimpleDialogOption(
            key: const Key('draft-menu-delete'),
            onPressed: () => Navigator.pop(context, 'delete'),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'open':
        onOpenDraft(draft);
      case 'rename':
        final next = await _promptRename(context, draft.title);
        if (next != null) drafts.rename(draft.id, next);
      case 'duplicate':
        drafts.duplicate(draft.id);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('删除草稿？'),
            content: Text('确定删除「${draft.title}」？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                key: const Key('creation-hub-confirm-delete'),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('删除'),
              ),
            ],
          ),
        );
        if (ok == true) drafts.delete(draft.id);
    }
  }

  Future<String?> _promptRename(BuildContext context, String current) {
    final controller = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重命名草稿'),
        content: TextField(
          key: const Key('creation-hub-rename-field'),
          controller: controller,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const Key('creation-hub-rename-confirm'),
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  String _stamp(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }
}
