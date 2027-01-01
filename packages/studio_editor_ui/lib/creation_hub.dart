/// Three-layer creation hub: a three-layer home that never stacks
/// settings, diagnostics, or compliance panels. Web-safe, no dart:io.
library;

import 'package:studio_editor_ui/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

enum _DraftInlineMode { none, menu, rename, confirmDelete }

class CreationHubScreen extends StatefulWidget {
  static const Key screenKey = Key('creation-hub-screen');
  static const Key bottomNavKey = Key('creation-hub-bottom-nav');
  static const Key honestyBadgeKey = Key('creation-hub-honesty-badge');
  static const Key themeToggleKey = Key('creation-hub-theme-toggle');
  static const Key webBannerKey = Key('creation-hub-web-banner');
  static const Key handoffKey = Key('creation-hub-handoff');
  static const Key startKey = Key('creation-hub-start');
  static const Key agentKey = Key('creation-hub-agent');
  static const Key scenesToggleKey = Key('creation-hub-scenes-toggle');
  static const Key draftsKey = Key('creation-hub-drafts');
  static const Key newDraftKey = Key('creation-hub-new-draft');
  static const Key searchKey = Key('creation-hub-search');
  static const Key draftsEmptyKey = Key('creation-hub-drafts-empty');
  static const Key draftsSearchEmptyKey = Key('creation-hub-drafts-search-empty');

  static Key draftCardKey(String id) => Key('creation-hub-draft-$id');
  static Key draftMenuKey(String id) => Key('creation-hub-draft-menu-$id');
  static Key inlineDraftPanelKey(String id) =>
      Key('creation-hub-inline-draft-panel-$id');

  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'cloudAccountSyncClaimed': false,
    'paidRemoteApiEnabled': false,
    'directRtcAvailable': false,
    'verifiedOnCloudLinuxOnly': true,
    'sixPlatformVerified': false,
    'previewExportConsistent': false,
  };

  static String buildDeterministicSummaryText(
    List<CreationDraft> drafts,
    StudioPlatformUxProfile profile,
  ) {
    return 'CreationHubSummary | '
        'drafts=${drafts.length} | '
        'storage=${profile.draftStorageLabel} | '
        'crossDeviceHandoff=${profile.showCrossDeviceHandoff} | '
        'verifiedOnCloudLinuxOnly=${permanentHonestyLocks['verifiedOnCloudLinuxOnly']} | '
        'sixPlatformVerified=${permanentHonestyLocks['sixPlatformVerified']} | '
        'previewExportConsistent=${permanentHonestyLocks['previewExportConsistent']} | '
        'directRtcAvailable=${permanentHonestyLocks['directRtcAvailable']}';
  }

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
    this.localeStore,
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
  final WorkbenchLocaleStore? localeStore;

  @override
  State<CreationHubScreen> createState() => _CreationHubScreenState();
}

class _CreationHubScreenState extends State<CreationHubScreen> {
  String? _activeDraftId;
  _DraftInlineMode _inlineMode = _DraftInlineMode.none;
  final TextEditingController _renameController = TextEditingController();
  final GlobalKey _inlinePanelKey = GlobalKey();
  bool _languagePickerOpen = false;
  bool _themeBarOpen = false;
  final FocusNode _languageToggleFocusNode = FocusNode();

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
    _languageToggleFocusNode.dispose();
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

  WorkbenchLocaleStore get _localeStore =>
      widget.localeStore ?? WorkbenchLocaleStore.shared;

  Widget _languageToggleButton(BuildContext context) {
    final label = workbenchTr(context, 'language.label');
    return MergeSemantics(
      child: Semantics(
        button: true,
        toggled: _languagePickerOpen,
        label: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: IconButton(
            key: const Key('creation-hub-language-toggle'),
            focusNode: _languageToggleFocusNode,
            tooltip: label,
            icon: const Icon(Icons.language),
            onPressed: () {
              setState(() {
                _languagePickerOpen = !_languagePickerOpen;
                if (_languagePickerOpen) _themeBarOpen = false;
              });
            },
          ),
        ),
      ),
    );
  }

  Widget _themeToggleButton(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Directionality(
          key: const Key('m68_creation_hub_technical_ltr'),
          textDirection: TextDirection.ltr,
          child: Text(
            'HUB:STUDIO',
            style: TextStyle(
              fontSize: 10,
              fontFamily: 'monospace',
              color: Color(EditingBayPalette.of(context).textSecondary),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 4),
        MergeSemantics(
          child: Semantics(
            button: true,
            selected: _themeBarOpen,
            enabled: true,
            label: m68AppearanceThemeLabel(m68LocaleOf(context)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: IconButton(
                key: CreationHubScreen.themeToggleKey,
                tooltip: m68AppearanceThemeLabel(m68LocaleOf(context)),
                icon: const Icon(Icons.palette_outlined),
                onPressed: () {
                  setState(() {
                    _themeBarOpen = !_themeBarOpen;
                    if (_themeBarOpen) _languagePickerOpen = false;
                  });
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget buildContent(BuildContext context) {
      return WorkbenchLocaleHost(
        store: _localeStore,
        builder: (context) {
          return ListenableBuilder(
            listenable: drafts,
            builder: (context, _) {
              final compact = profile.showBottomNavigation;
              final palette = EditingBayPalette.of(context);
              final body = _body(context);
              return KeyedSubtree(
                key: CreationHubScreen.screenKey,
                child: Material(
                  color: palette.canvasColor,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (!compact) _desktopNav(context),
                    ?mediaToolbar,
                    Expanded(child: body),
                    if (compact) _bottomNav(context),
                  ],
                  ),
                ),
              );
            },
          );
        },
      );
    }
    if (WorkbenchThemeHost.maybeControllerOf(context) != null) {
      return buildContent(context);
    }
    return WorkbenchThemeHost(
      child: Builder(builder: buildContent),
    );
  }

  Widget _desktopNav(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return Material(
      color: palette.surfaceColor,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            _navButton(
              palette: palette,
              key: 'creation-hub-nav-home',
              icon: Icons.home_outlined,
              label: workbenchTr(context, 'hub.create'),
              selected: drafts.section == CreationHubSection.home,
              onTap: () => drafts.setSection(CreationHubSection.home),
            ),
            _navButton(
              palette: palette,
              key: 'creation-hub-nav-drafts',
              icon: Icons.video_library_outlined,
              label: workbenchTr(context, 'hub.drafts'),
              selected: drafts.section == CreationHubSection.drafts,
              onTap: () => drafts.setSection(CreationHubSection.drafts),
            ),
            _navButton(
              palette: palette,
              key: 'creation-hub-nav-templates',
              icon: Icons.auto_awesome_motion_outlined,
              label: workbenchTr(context, 'hub.templates'),
              selected: drafts.section == CreationHubSection.templates,
              onTap: () => drafts.setSection(CreationHubSection.templates),
            ),
            const Spacer(),
            _navButton(
              palette: palette,
              key: 'creation-hub-nav-settings',
              icon: Icons.settings_outlined,
              label: workbenchTr(context, 'common.settingsCapabilities'),
              selected: false,
              onTap: onOpenSettings,
            ),
            _themeToggleButton(context),
            _languageToggleButton(context),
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
      destinations: [
        NavigationDestination(icon: const Icon(Icons.home_outlined), label: workbenchTr(context, 'hub.create')),
        NavigationDestination(
          icon: const Icon(Icons.video_library_outlined),
          label: workbenchTr(context, 'hub.drafts'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.auto_awesome_motion_outlined),
          label: workbenchTr(context, 'hub.templates'),
        ),
        NavigationDestination(icon: const Icon(Icons.settings_outlined), label: workbenchTr(context, 'common.settings')),
      ],
    );
  }

  Widget _navButton({
    required EditingBayPalette palette,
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
          foregroundColor: selected ? palette.accentColor : null,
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
    final compact = profile.showBottomNavigation;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  workbenchTr(context, 'hub.create'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              if (compact) _themeToggleButton(context),
              if (compact) _languageToggleButton(context),
            ],
          ),
          if (_languagePickerOpen)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: WorkbenchLanguagePickerBar(
                store: _localeStore,
                maxHeight: 144,
                returnFocusNode: _languageToggleFocusNode,
                onClose: () {
                  if (!mounted) return;
                  setState(() {
                    _languagePickerOpen = false;
                  });
                },
              ),
            ),
          if (_themeBarOpen)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: WorkbenchThemeQuickBar(),
            ),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: const Text(
              'code-layer creation hub / desktop shell',
              key: CreationHubScreen.honestyBadgeKey,
            ),
          ),
          if (profile.showWebBrowserDraftBanner)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  profile.draftStorageLabel,
                  key: CreationHubScreen.webBannerKey,
                ),
              ),
            ),
          if (profile.showCrossDeviceHandoff)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('creation-hub-handoff'),
                onPressed: onOpenHandoff,
                icon: const Icon(Icons.devices_outlined),
                label: Text(workbenchTr(context, 'hub.handoff')),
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
      final minSize = Size(160, buttonHeight);
      final child = primary
          ? FilledButton(
              key: key,
              style: FilledButton.styleFrom(minimumSize: minSize),
              onPressed: onPressed,
              child: Text(label),
            )
          : OutlinedButton(
              key: key,
              style: OutlinedButton.styleFrom(minimumSize: minSize),
              onPressed: onPressed,
              child: Text(label),
            );
      return MergeSemantics(
        child: Semantics(
          button: true,
          enabled: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: buttonHeight, minWidth: 160),
            child: child,
          ),
        ),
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
                label: workbenchFeatureTitle(context, StudioFeatureEntry.newVideoProject),
                primary: true,
                onPressed: () =>
                    onHubAction(StudioFeatureEntry.newVideoProject),
              ),
              cta(
                key: const Key('creation-hub-agent'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.agentConversation),
                onPressed: () =>
                    onHubAction(StudioFeatureEntry.agentConversation),
              ),
              cta(
                key: const Key('creation-hub-ai-script'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.aiScriptToFilm),
                onPressed: () => onHubAction(StudioFeatureEntry.aiScriptToFilm),
              ),
              cta(
key: const Key('creation-hub-image-edit'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.imageEditErase),
                onPressed: () => onHubAction(StudioFeatureEntry.imageEditErase),
              ),
              cta(
                key: const Key('creation-hub-cast'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.castCrew),
                onPressed: () => onHubAction(StudioFeatureEntry.castCrew),
              ),
              cta(
                key: const Key('creation-hub-murder'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.murderMystery),
                onPressed: () => onHubAction(StudioFeatureEntry.murderMystery),
              ),
              cta(
                key: const Key('creation-hub-crew-play'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.crewPlay),
                onPressed: () => onHubAction(StudioFeatureEntry.crewPlay),
              ),
              cta(
                key: const Key('creation-hub-mystery-play'),
                label: workbenchFeatureTitle(context, StudioFeatureEntry.mysteryPlay),
                onPressed: () => onHubAction(StudioFeatureEntry.mysteryPlay),
              ),
            ],
          ),
          const SizedBox(height: 8),
          MergeSemantics(
            child: Semantics(
              button: true,
              enabled: true,
              selected: drafts.scenesExpanded,
              child: TextButton(
                key: CreationHubScreen.scenesToggleKey,
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: drafts.toggleScenesExpanded,
                child: Text(drafts.scenesExpanded ? workbenchTr(context, 'hub.scenesCollapse') : workbenchTr(context, 'hub.scenesExpand')),
              ),
            ),
          ),
          if (drafts.scenesExpanded)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Material(
                color: EditingBayPalette.of(context).surfaceColor,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  side: BorderSide(
                    color: EditingBayPalette.of(context).hairlineColor,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: large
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
                                      child: Text(workbenchFeatureTitle(context, scene)),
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
                                key: Key(
                                  'creation-hub-scene-${sceneIdFor(scene)}',
                                ),
                                onPressed: () => onHubAction(scene),
                                child: Text(workbenchFeatureTitle(context, scene)),
                              ),
                          ],
                        ),
                ),
              ),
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
          Text(workbenchTr(context, 'hub.quickTools'), style: Theme.of(context).textTheme.titleMedium),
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
                    child: Text(workbenchFeatureTitle(context, item.$1)),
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
                  workbenchTr(context, 'hub.myDrafts'),
                  key: const Key('creation-hub-drafts'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: true,
                  child: OutlinedButton(
                    key: CreationHubScreen.newDraftKey,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                    ),
                    onPressed: () =>
                        onHubAction(StudioFeatureEntry.newVideoProject),
                    child: Text(workbenchTr(context, 'hub.newDraft')),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('creation-hub-search'),
            decoration: InputDecoration(hintText: workbenchTr(context, 'hub.searchDrafts'), isDense: true),
            onChanged: drafts.setQuery,
          ),
          const SizedBox(height: 8),
          if (drafts.drafts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  key: CreationHubScreen.draftsEmptyKey,
                  children: [
                    Text(workbenchTr(context, 'hub.emptyDrafts')),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const Key('creation-hub-empty-new-video'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      onPressed: () =>
                          onHubAction(StudioFeatureEntry.newVideoProject),
                      child: Text(workbenchTr(context, 'hub.newVideo')),
                    ),
                  ],
                ),
              ),
            )
          else if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  key: CreationHubScreen.draftsSearchEmptyKey,
                  children: [
                    Text(workbenchTr(context, 'hub.noMatchingDrafts')),
                  ],
                ),
              ),
            )
          else
            for (final draft in visible) _draftCard(context, draft),
        ],
      ),
    );
  }

  Widget _draftCard(BuildContext context, CreationDraft draft) {
    final palette = EditingBayPalette.of(context);
    final showInlinePanel =
        _activeDraftId == draft.id && _inlineMode != _DraftInlineMode.none;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Material(
          key: CreationHubScreen.draftCardKey(draft.id),
          color: palette.surfaceColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: palette.hairlineColor),
          ),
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
                    tooltip: workbenchTr(context, 'hub.draftMenu'),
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
      ),
    );
  }

  Widget _inlineDraftActionPanel(BuildContext context, CreationDraft draft) {
    final palette = EditingBayPalette.of(context);
    final minTouch = const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    );
    return KeyedSubtree(
      key: _inlinePanelKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Material(
          key: CreationHubScreen.inlineDraftPanelKey(draft.id),
          color: palette.surfaceRaisedColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: palette.hairlineColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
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
              child: Text(workbenchTr(context, 'hub.open')),
            ),
            OutlinedButton(
              key: const Key('draft-menu-rename'),
              style: OutlinedButton.styleFrom(minimumSize: minTouch),
              onPressed: () => _startInlineRename(draft),
              child: Text(workbenchTr(context, 'hub.rename')),
            ),
            OutlinedButton(
              key: const Key('draft-menu-duplicate'),
              style: OutlinedButton.styleFrom(minimumSize: minTouch),
              onPressed: () {
                drafts.duplicate(draft.id);
                _closeInlinePanel();
              },
              child: Text(workbenchTr(context, 'hub.duplicate')),
            ),
            OutlinedButton(
              key: const Key('draft-menu-delete'),
              style: OutlinedButton.styleFrom(
                minimumSize: minTouch,
                foregroundColor: Color(palette.statusError),
              ),
              onPressed: () => _startInlineDeleteConfirm(draft),
              child: Text(workbenchTr(context, 'hub.delete')),
            ),
            TextButton(
              key: const Key('creation-hub-inline-cancel'),
              style: TextButton.styleFrom(minimumSize: minTouch),
              onPressed: _closeInlinePanel,
              child: Text(workbenchTr(context, 'common.cancel')),
            ),
          ],
        ),
        _DraftInlineMode.rename => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              workbenchTr(context, 'hub.renameDraft'),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: palette.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('creation-hub-rename-field'),
              controller: _renameController,
              autofocus: true,
              decoration: InputDecoration(
                isDense: true,
                hintText: workbenchTr(context, 'hub.renameHint'),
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
                  child: Text(workbenchTr(context, 'common.confirm')),
                ),
                TextButton(
                  key: const Key('creation-hub-inline-cancel'),
                  style: TextButton.styleFrom(minimumSize: minTouch),
                  onPressed: _closeInlinePanel,
                  child: Text(workbenchTr(context, 'common.cancel')),
                ),
              ],
            ),
          ],
        ),
        _DraftInlineMode.confirmDelete => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              workbenchTr(context, 'hub.deleteConfirm', {'title': draft.title}),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Color(palette.statusError),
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
                    backgroundColor: Color(palette.statusError),
                    foregroundColor: palette.onAccentColor,
                  ),
                  onPressed: () {
                    drafts.delete(draft.id);
                    _closeInlinePanel();
                  },
                  child: Text(workbenchTr(context, 'hub.delete')),
                ),
                TextButton(
                  key: const Key('creation-hub-inline-cancel'),
                  style: TextButton.styleFrom(minimumSize: minTouch),
                  onPressed: _closeInlinePanel,
                  child: Text(workbenchTr(context, 'common.cancel')),
                ),
              ],
            ),
          ],
        ),
      },
          ),
        ),
      ),
    );
  }

  String _stamp(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }
}
