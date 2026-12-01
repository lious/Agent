/// Product entry: creation hub ↔ four-zone workbench. Web-safe, no dart:io.
/// This does not rewrite FoundationApp or WebStudioApp constructors.
library;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

export 'settings_capability_center.dart';

enum StudioDesktopRoute { hub, workbench }

class StudioDesktopShellApp extends StatefulWidget {
  const StudioDesktopShellApp({
    super.key,
    this.kindOverride,
    this.interactionOverride,
    this.profileOverride,
    this.drafts,
    this.session,
    this.initialRoute = StudioDesktopRoute.hub,
    this.initialWidth,
    this.prefabLoader,
    this.prefabRegistry,
  });

  final StudioPlatformUxKind? kindOverride;
  final DesktopInteractionPlatform? interactionOverride;
  final StudioPlatformUxProfile? profileOverride;
  final CreationDraftsController? drafts;
  final DesktopWorkbenchSession? session;
  final StudioDesktopRoute initialRoute;
  final double? initialWidth;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;

  @override
  State<StudioDesktopShellApp> createState() => StudioDesktopShellAppState();
}

class StudioDesktopShellAppState extends State<StudioDesktopShellApp> {
  late final CreationDraftsController drafts;
  late final DesktopWorkbenchSession session;
  late final ShellPanelControllers controllers;
  late final PrefabAssetLoader prefabLoader;
  PrefabRegistry? prefabRegistry;
  late final bool _ownedDrafts;
  late final bool _ownedSession;
  late StudioDesktopRoute route;
  final _router = const DesktopKeyRouter();
  final _pointer = const DesktopPointerRouter();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ownedDrafts = widget.drafts == null;
    _ownedSession = widget.session == null;
    drafts = widget.drafts ?? CreationDraftsController();
    session = widget.session ?? DesktopWorkbenchSession();
    controllers = ShellPanelControllers();
    prefabLoader = widget.prefabLoader ?? PrefabAssetLoader();
    prefabRegistry = widget.prefabRegistry;
    route = widget.initialRoute;
    drafts.addListener(_onChange);
    session.addListener(_onChange);
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    drafts.removeListener(_onChange);
    session.removeListener(_onChange);
    if (_ownedDrafts) drafts.dispose();
    if (_ownedSession) session.dispose();
    controllers.dispose();
    _focus.dispose();
    super.dispose();
  }

  StudioPlatformUxProfile profileFor(double width) {
    return widget.profileOverride ??
        StudioPlatformUxProfile.resolve(
          kindOverride: widget.kindOverride,
          interactionOverride: widget.interactionOverride,
          width: width,
        );
  }

  void openHub() {
    drafts.close();
    session.closeSettings();
    session.cheatsheetOpen = false;
    setState(() => route = StudioDesktopRoute.hub);
  }

  void openWorkbench(CreationDraft draft) {
    drafts.open(draft.id);
    session.bindDraft(
      draftId: draft.id,
      prefabId: draft.prefabId,
      prefabLabel: draft.prefabLabel,
    );
    setState(() => route = StudioDesktopRoute.workbench);
  }

  void useTemplate(PrefabAsset asset) {
    final draft = drafts.create(
      kind: CreationDraftKind.template,
      title: asset.label,
      prefabId: asset.id,
      prefabLabel: asset.label,
    );
    openWorkbench(draft);
  }

  void handleHubAction(StudioFeatureEntry entry) {
    if (entry == StudioFeatureEntry.toolTemplates) {
      drafts.setSection(CreationHubSection.templates);
      return;
    }
    final kind = draftKindForScene(entry);
    final draft = drafts.create(kind: kind);
    final target = hubShortcutTargets[entry];
    if (target != null) session.openDrawer(target);
    if (entry == StudioFeatureEntry.imageEditErase ||
        entry == StudioFeatureEntry.toolErase) {
      session.openDrawer(StudioFeatureEntry.qaErase);
    }
    openWorkbench(draft);
  }

  void openSettings([StudioFeatureEntry? entry]) {
    session.openSettings(entry);
    setState(() {});
  }

  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    final width =
        MediaQuery.maybeOf(context)?.size.width ?? widget.initialWidth ?? 1280;
    final profile = profileFor(width);
    final id = _router.resolveKeyEvent(
      event,
      platform: profile.interactionPlatform,
      textFieldFocused: isTextEditingFocus(),
    );
    if (id == null) return KeyEventResult.ignored;
    if (id == DesktopShortcutId.newDraft) {
      handleHubAction(StudioFeatureEntry.newVideoProject);
      return KeyEventResult.handled;
    }
    session.handleShortcut(id);
    return KeyEventResult.handled;
  }

  KeyEventResult dispatchKeyForTest(KeyEvent event) => onKey(_focus, event);

  void onPointerSignal(PointerSignalEvent event, StudioPlatformUxProfile profile) {
    if (event is! PointerScrollEvent) return;
    final intent = _pointer.resolvePointerScroll(
      event,
      platform: profile.interactionPlatform,
    );
    session.handlePointerScroll(intent: intent, delta: event.scrollDelta.dy);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: EditingBayTokens.themeData(),
      home: LayoutBuilder(
        builder: (context, constraints) {
          final width = widget.initialWidth ?? constraints.maxWidth;
          final profile = profileFor(width);
          final body = route == StudioDesktopRoute.workbench
              ? DesktopWorkbenchShell(
                  session: session,
                  drafts: drafts,
                  profile: profile,
                  controllers: controllers,
                  onBackToHub: openHub,
                  onOpenSettings: openSettings,
                  widthOverride: width,
                  prefabLoader: prefabLoader,
                  prefabRegistry: prefabRegistry,
                )
              : CreationHubScreen(
                  drafts: drafts,
                  profile: profile,
                  onOpenDraft: openWorkbench,
                  onHubAction: handleHubAction,
                  onOpenSettings: openSettings,
                  onUseTemplate: useTemplate,
                  prefabLoader: prefabLoader,
                  prefabRegistry: prefabRegistry,
                  onOpenHandoff: () {
                    session.openDrawer(StudioFeatureEntry.collabConflict);
                    if (drafts.openDraft == null) {
                      handleHubAction(StudioFeatureEntry.newVideoProject);
                    } else {
                      setState(() => route = StudioDesktopRoute.workbench);
                    }
                  },
                );
          final stack = Stack(
            children: [
              body,
              if (route == StudioDesktopRoute.hub && session.settingsOpen)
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
          return EditingBayTheme(
            child: Scaffold(
              body: Focus(
                key: const Key('desktop-shell-focus'),
                focusNode: _focus,
                autofocus: true,
                onKeyEvent: onKey,
                child: Listener(
                  onPointerSignal: (event) => onPointerSignal(event, profile),
                  child: stack,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

