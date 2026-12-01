/// Four-zone high-contrast editing-bay workbench shell.
///
/// [StudioWorkbenchShell] (also exported as [EditingBayWorkbench]) is an
/// independently mountable product-chrome surface. It does not rewrite
/// FoundationApp, does not import dart:io, and does not claim I-025,
/// I-055, I-061, V-026, or I-008 complete.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_workbench_inspector.dart';
import 'package:studio_editor_ui/studio_workbench_media_rail.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_monitor.dart';
import 'package:studio_editor_ui/studio_workbench_timeline.dart';
import 'package:studio_editor_ui/studio_workbench_transport.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

export 'studio_workbench_inspector.dart';
export 'studio_workbench_media_rail.dart';
export 'studio_workbench_models.dart';
export 'studio_workbench_monitor.dart';
export 'studio_workbench_timeline.dart';
export 'studio_workbench_transport.dart';

/// Alias requested by the Increment 4.95 contract.
typedef EditingBayWorkbench = StudioWorkbenchShell;

class StudioWorkbenchShell extends StatefulWidget {
  const StudioWorkbenchShell({
    super.key,
    this.controller,
    this.panelControllers,
    this.prefabLoader,
    this.prefabRegistry,
    this.widthOverride,
    this.onExport,
    this.onUndo,
    this.onRedo,
  });

  final StudioWorkbenchController? controller;
  final ShellPanelControllers? panelControllers;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;
  final double? widthOverride;
  final VoidCallback? onExport;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;

  static const shellKey = Key('studio-workbench-shell');
  static const honestyKey = Key('workbench-honesty-badge');
  static const honestyCopy = StudioWorkbenchController.honestyCopy;

  @override
  State<StudioWorkbenchShell> createState() => StudioWorkbenchShellState();
}

class StudioWorkbenchShellState extends State<StudioWorkbenchShell> {
  late final StudioWorkbenchController controller;
  late final bool _ownedController;
  ShellPanelControllers? _ownedPanels;

  @override
  void initState() {
    super.initState();
    _ownedController = widget.controller == null;
    controller = widget.controller ?? StudioWorkbenchController();
    if (_ownedController) controller.addListener(_onChange);
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  ShellPanelControllers? get _panels {
    if (widget.panelControllers != null) return widget.panelControllers;
    if (controller.rail != WorkbenchRailDestination.tools &&
        controller.inspectorTab != WorkbenchInspectorTab.capabilities &&
        controller.selectedToolPanel == null) {
      return null;
    }
    return _ownedPanels ??= ShellPanelControllers();
  }

  @override
  void dispose() {
    if (_ownedController) {
      controller.removeListener(_onChange);
      controller.dispose();
    }
    _ownedPanels?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EditingBayTheme(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final width = widget.widthOverride ??
                  (constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : MediaQuery.sizeOf(context).width);
              final layout = layoutWidthFor(width);
              final policy = MotionLanguagePolicy.of(context);
              return Shortcuts(
                shortcuts: const {
                  SingleActivator(LogicalKeyboardKey.arrowLeft):
                      _StepIntent(-1),
                  SingleActivator(LogicalKeyboardKey.arrowRight):
                      _StepIntent(1),
                  SingleActivator(LogicalKeyboardKey.space): _PlayIntent(),
                },
                child: Actions(
                  actions: {
                    _StepIntent: CallbackAction<_StepIntent>(
                      onInvoke: (intent) {
                        controller.stopPlaying();
                        controller.stepFrame(intent.delta);
                        return null;
                      },
                    ),
                    _PlayIntent: CallbackAction<_PlayIntent>(
                      onInvoke: (intent) {
                        controller.togglePlaying();
                        return null;
                      },
                    ),
                  },
                  child: Focus(
                    autofocus: true,
                    child: Material(
                      key: StudioWorkbenchShell.shellKey,
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: Column(
                        children: [
                          WorkbenchTransportBar(
                            controller: controller,
                            onExport: widget.onExport,
                            onUndo: widget.onUndo,
                            onRedo: widget.onRedo,
                          ),
                          Divider(
                            height: 1,
                            color: Theme.of(context).dividerColor,
                          ),
                          Expanded(
                            child: _Stage(
                              controller: controller,
                              layout: layout,
                              panels: _panels,
                              prefabLoader: widget.prefabLoader,
                              prefabRegistry: widget.prefabRegistry,
                              chromeDuration: policy.chromeFeedbackDuration,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.delta);
  final int delta;
}

class _PlayIntent extends Intent {
  const _PlayIntent();
}

class _Stage extends StatelessWidget {
  const _Stage({
    required this.controller,
    required this.layout,
    required this.panels,
    required this.prefabLoader,
    required this.prefabRegistry,
    required this.chromeDuration,
  });

  final StudioWorkbenchController controller;
  final WorkbenchLayoutWidth layout;
  final ShellPanelControllers? panels;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;
  final Duration chromeDuration;

  @override
  Widget build(BuildContext context) {
    final key = Key('workbench-layout-${layout.name}');
    switch (layout) {
      case WorkbenchLayoutWidth.wide:
        return KeyedSubtree(
          key: key,
          child: _WideStage(
            controller: controller,
            panels: panels,
            prefabLoader: prefabLoader,
            prefabRegistry: prefabRegistry,
          ),
        );
      case WorkbenchLayoutWidth.medium:
        return KeyedSubtree(
          key: key,
          child: _MediumStage(
            controller: controller,
            panels: panels,
            prefabLoader: prefabLoader,
            prefabRegistry: prefabRegistry,
            chromeDuration: chromeDuration,
          ),
        );
      case WorkbenchLayoutWidth.narrow:
      case WorkbenchLayoutWidth.compact:
        return KeyedSubtree(
          key: key,
          child: _PagedStage(
            controller: controller,
            panels: panels,
            prefabLoader: prefabLoader,
            prefabRegistry: prefabRegistry,
          ),
        );
    }
  }
}

class _WideStage extends StatelessWidget {
  const _WideStage({
    required this.controller,
    required this.panels,
    required this.prefabLoader,
    required this.prefabRegistry,
  });

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panels;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Row(
            children: [
              SizedBox(
                width: 364,
                child: WorkbenchMediaRail(
                  controller: controller,
                  panelControllers: panels,
                  prefabLoader: prefabLoader,
                  prefabRegistry: prefabRegistry,
                ),
              ),
              VerticalDivider(
                width: 1,
                color: Theme.of(context).dividerColor,
              ),
              Expanded(flex: 3, child: WorkbenchProgramMonitor(controller: controller)),
              VerticalDivider(
                width: 1,
                color: Theme.of(context).dividerColor,
              ),
              SizedBox(
                width: 320,
                child: WorkbenchInspector(
                  controller: controller,
                  panelControllers: panels,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: Theme.of(context).dividerColor),
        SizedBox(
          height: 260,
          child: WorkbenchTimeline(controller: controller),
        ),
      ],
    );
  }
}

class _MediumStage extends StatelessWidget {
  const _MediumStage({
    required this.controller,
    required this.panels,
    required this.prefabLoader,
    required this.prefabRegistry,
    required this.chromeDuration,
  });

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panels;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;
  final Duration chromeDuration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Stack(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: WorkbenchMediaRail(
                      controller: controller,
                      panelControllers: panels,
                      prefabLoader: prefabLoader,
                      prefabRegistry: prefabRegistry,
                      iconOnly: true,
                      showContent: false,
                    ),
                  ),
                  VerticalDivider(width: 1, color: theme.dividerColor),
                  Expanded(child: WorkbenchProgramMonitor(controller: controller)),
                  VerticalDivider(width: 1, color: theme.dividerColor),
                  SizedBox(
                    width: 300,
                    child: WorkbenchInspector(
                      controller: controller,
                      panelControllers: panels,
                    ),
                  ),
                ],
              ),
              if (controller.railExpanded)
                Positioned(
                  left: 64,
                  top: 0,
                  bottom: 0,
                  width: 300,
                  child: Material(
                    elevation: 8,
                    color: theme.colorScheme.surface,
                    child: WorkbenchRailContent(
                      controller: controller,
                      panelControllers: panels,
                      prefabLoader: prefabLoader,
                      prefabRegistry: prefabRegistry,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: theme.dividerColor),
        SizedBox(
          height: 240,
          child: WorkbenchTimeline(controller: controller),
        ),
      ],
    );
  }
}

class _PagedStage extends StatelessWidget {
  const _PagedStage({
    required this.controller,
    required this.panels,
    required this.prefabLoader,
    required this.prefabRegistry,
  });

  final StudioWorkbenchController controller;
  final ShellPanelControllers? panels;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Material(
          color: theme.colorScheme.surface,
          child: SizedBox(
            key: const Key('workbench-zone-switcher'),
            height: 56,
            child: Row(
              children: [
                for (final zone in WorkbenchShellZone.values)
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: TextButton(
                        key: Key(zone.keyName),
                        onPressed: () => controller.setNarrowZone(zone),
                        style: TextButton.styleFrom(
                          backgroundColor: controller.narrowZone == zone
                              ? theme.colorScheme.primary.withValues(alpha: 0.16)
                              : null,
                        ),
                        child: Text(
                          zone.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: theme.dividerColor),
        Expanded(child: _page()),
      ],
    );
  }

  Widget _page() {
    switch (controller.narrowZone) {
      case WorkbenchShellZone.media:
        return WorkbenchMediaRail(
          controller: controller,
          panelControllers: panels,
          prefabLoader: prefabLoader,
          prefabRegistry: prefabRegistry,
        );
      case WorkbenchShellZone.monitor:
        return WorkbenchProgramMonitor(controller: controller);
      case WorkbenchShellZone.inspector:
        return WorkbenchInspector(
          controller: controller,
          panelControllers: panels,
        );
      case WorkbenchShellZone.timeline:
        return WorkbenchTimeline(controller: controller);
    }
  }
}
