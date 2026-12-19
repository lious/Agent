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

enum _DraftInlineMode { none, menu, rename, confirmDelete }

class CreationHubScreen extends StatefulWidget {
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
  State<CreationHubScreen> createState() => _CreationHubScreenState();
}

class _CreationHubScreenState extends State<CreationHubScreen> {
  String? _activeDraftId;
  _DraftInlineMode _inlineMode = _DraftInlineMode.none;
  final TextEditingController _renameController = TextEditingController();
  final GlobalKey _inlinePanelKey = GlobalKey();

  CreationDraftsController get drafts => widget.drafts;
  StudioPlatformUxProfile get profile => widget.profile;
  ValueChanged<CreationDraft> get onOpenDraft => widget.onOpenDraft;
  ValueChanged<StudioFeatureEntry> get onHubAction => widget.onHubAction;
  VoidCallback get onOpenSettings => widget.onOpenSettings;
  VoidCallback? get onOpenHandoff => widget.onOpenHandoff;
  ValueChanged<PrefabAsset>? get onUseTemplate => widget.onUseTemplate;
  PrefabAssetLoader? get prefabLoader => widget.prefabLoader;
  PrefabRegistry? get prefabRegistry => widget.prefabRegistry;
  Widget? get mediaToolbar => widget.mediaToolbar;

  @override
  void dispose() {
    _renameController.dispose();
    super.dispose();
  }

  void _scrollInlinePanelIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final panelContext = _inlinePanelKey.currentContext;
      if (panelContext != null) {
        Scrollable.ensureVisible(
          panelContext,
          alignment: 0.5,
          duration: Duration.zero,
        );
      }
    });
  }

  void _toggleDraftInlineMenu(CreationDraft draft) {
    final opening =
        !(_activeDraftId == draft.id && _inlineMode == _DraftInlineMode.menu);
    setState(() {
      if (!opening) {
        _activeDraftId = null;
        _inlineMode = _DraftInlineMode.none;
      } else {
        _activeDraftId = draft.id;
        _inlineMode = _DraftInlineMode.menu;
      }
    });
    if (opening) _scrollInlinePanelIntoView();
  }

  void _closeInlinePanel() {
    setState(() {
      _activeDraftId = null;
      _inlineMode = _DraftInlineMode.none;
    });
  }

  void _startInlineRename(CreationDraft draft) {
    _renameController.text = draft.title;
    setState(() {
      _activeDraftId = draft.id;
      _inlineMode = _DraftInlineMode.rename;
    });
    _scrollInlinePanelIntoView();
  }

  void _commitInlineRename(CreationDraft draft) {
    drafts.rename(draft.id, _renameController.text);
    _closeInlinePanel();
  }

  void _startInlineDeleteConfirm(CreationDraft draft) {
    setState(() {
      _activeDraftId = draft.id;
      _inlineMode = _DraftInlineMode.confirmDelete;
    });
    _scrollInlinePanelIntoView();
  }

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
    final showInlinePanel =
        _activeDraftId == draft.id && _inlineMode != _DraftInlineMode.none;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Card(
        key: Key('creation-hub-draft-${draft.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onDoubleTap: () => onOpenDraft(draft),
                    onSecondaryTapDown: (_) => _toggleDraftInlineMenu(draft),
                    child: ListTile(
                      title: Text(draft.title),
                      subtitle: Text(
                        '${draftKindLabel(draft.kind)} · ${_stamp(draft.updatedAt)}',
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    key: Key('creation-hub-draft-menu-${draft.id}'),
                    tooltip: '草稿菜单',
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => _toggleDraftInlineMenu(draft),
                  ),
                ),
              ],
            ),
            if (showInlinePanel) _inlineDraftActionPanel(context, draft),
          ],
        ),
      ),
    );
  }

  Widget _inlineDraftActionPanel(BuildContext context, CreationDraft draft) {
    final minTouch = const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    );
    return KeyedSubtree(
      key: _inlinePanelKey,
      child: Container(
        key: Key('creation-hub-inline-draft-panel-${draft.id}'),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: switch (_inlineMode) {
        _DraftInlineMode.none => const SizedBox.shrink(),
        _DraftInlineMode.menu => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(
              key: const Key('draft-menu-open'),
              style: FilledButton.styleFrom(minimumSize: minTouch),
              onPressed: () {
                _closeInlinePanel();
                onOpenDraft(draft);
              },
              child: const Text('打开'),
            ),
            OutlinedButton(
              key: const Key('draft-menu-rename'),
              style: OutlinedButton.styleFrom(minimumSize: minTouch),
              onPressed: () => _startInlineRename(draft),
              child: const Text('重命名'),
            ),
            OutlinedButton(
              key: const Key('draft-menu-duplicate'),
              style: OutlinedButton.styleFrom(minimumSize: minTouch),
              onPressed: () {
                drafts.duplicate(draft.id);
                _closeInlinePanel();
              },
              child: const Text('复制'),
            ),
            OutlinedButton(
              key: const Key('draft-menu-delete'),
              style: OutlinedButton.styleFrom(
                minimumSize: minTouch,
                foregroundColor: const Color(EditingBayTokens.statusError),
              ),
              onPressed: () => _startInlineDeleteConfirm(draft),
              child: const Text('删除'),
            ),
            TextButton(
              key: const Key('creation-hub-inline-cancel'),
              style: TextButton.styleFrom(minimumSize: minTouch),
              onPressed: _closeInlinePanel,
              child: const Text('取消'),
            ),
          ],
        ),
        _DraftInlineMode.rename => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '重命名草稿',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: const Color(EditingBayTokens.textPrimary),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('creation-hub-rename-field'),
              controller: _renameController,
              autofocus: true,
              decoration: const InputDecoration(
                isDense: true,
                hintText: '输入新草稿名称',
              ),
              onSubmitted: (_) => _commitInlineRename(draft),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const Key('creation-hub-rename-confirm'),
                  style: FilledButton.styleFrom(minimumSize: minTouch),
                  onPressed: () => _commitInlineRename(draft),
                  child: const Text('确定'),
                ),
                TextButton(
                  key: const Key('creation-hub-inline-cancel'),
                  style: TextButton.styleFrom(minimumSize: minTouch),
                  onPressed: _closeInlinePanel,
                  child: const Text('取消'),
                ),
              ],
            ),
          ],
        ),
        _DraftInlineMode.confirmDelete => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '确定删除「${draft.title}」？',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: const Color(EditingBayTokens.statusError),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const Key('creation-hub-confirm-delete'),
                  style: FilledButton.styleFrom(
                    minimumSize: minTouch,
                    backgroundColor: const Color(EditingBayTokens.statusError),
                    foregroundColor: const Color(EditingBayTokens.onAccent),
                  ),
                  onPressed: () {
                    drafts.delete(draft.id);
                    _closeInlinePanel();
                  },
                  child: const Text('删除'),
                ),
                TextButton(
                  key: const Key('creation-hub-inline-cancel'),
                  style: TextButton.styleFrom(minimumSize: minTouch),
                  onPressed: _closeInlinePanel,
                  child: const Text('取消'),
                ),
              ],
            ),
          ],
        ),
      },
    ),
    );
  }

  String _stamp(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }
}
