/// Responsive four-zone desktop workbench shell with drawer tools,
/// desktop splitters, and a timeline. Web-safe, no dart:io.
library;

import 'package:studio_editor_ui/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;
import 'package:studio_document/studio_document.dart' as doc;

import 'pro_timeline_editor.dart';
import 'workbench_locale.dart';
import 'workbench_theme_switcher_panel.dart';
import 'professional_workbench_panels.dart';
import 'closed_items_entry_shell.dart';
import 'nested_compound_editor_view.dart';
import 'phase6_workbench_panels.dart';
import 'default_workbench_live_preview.dart';
import 'preview_transform_handle_overlay.dart';
import 'program_compositor_monitor.dart';
import 'mounted_cast_panel.dart';

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart'
    show
        SavedWorkspaceLayout,
        WorkbenchWorkspacePreset,
        WorkspaceLayoutController,
        WorkspaceLayoutStoragePort;
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/undo_history_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/prefab_asset_library_panel.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/playback_perf_hud_strip.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/touch_trim_preview_overlay.dart';
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/workbench_task_progress_badge.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

class DesktopWorkbenchShell extends StatefulWidget {
  static const Key themeToggleKey = Key('desktop-workbench-theme-toggle');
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
    this.audioPeaks = const {},
    this.mediaSources = const {},
    this.filmstripCache,
    this.professionalPcmLoader,
    this.renderExecutor,
    this.asrTranscriber,
    this.visionTracker,
    this.portraitMatter,
    this.voiceEnhancer,
    this.sceneCutDetector,
    this.captionTranslator,
    this.renderOutputDirectory,
    this.renderPayloadExists,
    this.waveformCache,
    this.mediaBin,
    this.mediaToolbar,
    this.programCompositor,
    this.programAudioEvaluator,
    this.programAudioScratchDirectory,
    this.fileLutCubeTextPicker,
    this.interchangeFileSaver,
    this.interchangeFileOpener,
    this.touchTrimPreviewController,
    this.onCommitTouchTrim,
    this.workspaceLayoutStorage,
    this.workspaceLayouts,
    this.localeStore,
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
  final Map<String, AudioWaveformPeaks> audioPeaks;
  final Map<String, MediaCacheSource> mediaSources;
  final FilmstripCachePort? filmstripCache;
  final ProfessionalPcmLoader? professionalPcmLoader;
  final exchange.RenderJobExecutor? renderExecutor;
  final LocalAsrTranscriber? asrTranscriber;
  final motion.LocalVisionTracker? visionTracker;
  final motion.LocalPortraitMatter? portraitMatter;
  final audio.LocalVoiceEnhancer? voiceEnhancer;
  final nle.LocalSceneCutDetector? sceneCutDetector;
  final doc.LocalCaptionTranslator? captionTranslator;
  final String? renderOutputDirectory;
  final exchange.RenderPayloadExists? renderPayloadExists;
  final WaveformPeakCachePort? waveformCache;
  final Widget? mediaBin, mediaToolbar;
  final doc.S1ProgramCompositor? programCompositor;
  final doc.ProductShellProgramAudioEvaluator? programAudioEvaluator;
  final String? programAudioScratchDirectory;
  final FileLutCubeTextPicker? fileLutCubeTextPicker;
  final InterchangeFileSaver? interchangeFileSaver;
  final InterchangeFileOpener? interchangeFileOpener;
  final TouchTrimPreviewController? touchTrimPreviewController;
  final ValueChanged<doc.EditOperation>? onCommitTouchTrim;
  final WorkspaceLayoutStoragePort? workspaceLayoutStorage;
  final WorkspaceLayoutController? workspaceLayouts;
  final WorkbenchLocaleStore? localeStore;

  @override
  State<DesktopWorkbenchShell> createState() => _DesktopWorkbenchShellState();
}

class _DesktopWorkbenchShellState extends State<DesktopWorkbenchShell> {
  WorkspaceLayoutController? _ownedLayouts;
  bool _layoutBarOpen = false;
  bool _historyPanelOpen = false;
  bool _languagePickerOpen = false;
  bool _themeBarOpen = false;
  bool _taskProgressOpen = false;
  final FocusNode _languageToggleFocusNode = FocusNode();
  final FocusNode _taskBadgeFocusNode = FocusNode();
  bool _initialLayoutSynced = false;
  String? _lastOpenDraftId;
  double _lastViewportWidth = 1280.0;

  WorkspaceLayoutController get _layouts =>
      widget.workspaceLayouts ?? _ownedLayouts!;

  WorkbenchLocaleStore get _localeStore =>
      widget.localeStore ?? WorkbenchLocaleStore.shared;

  @override
  void initState() {
    super.initState();
    if (widget.workspaceLayouts == null) {
      _ownedLayouts = WorkspaceLayoutController(
        storage: widget.workspaceLayoutStorage,
      );
    }
    _lastOpenDraftId = widget.drafts.openDraftId;
    _localeStore.attach(widget.controllers.localeA11y);
    widget.drafts.addListener(_onDraftsChanged);
    widget.session.leftCollapsed = _layouts.leftCollapsed;
    if (_layouts.basePreset != WorkbenchWorkspacePreset.edit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyPresetToSession(_layouts.basePreset);
      });
    }
  }

  @override
  void didUpdateWidget(covariant DesktopWorkbenchShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.localeStore != widget.localeStore ||
        oldWidget.controllers != widget.controllers) {
      (oldWidget.localeStore ?? WorkbenchLocaleStore.shared)
          .detach(oldWidget.controllers.localeA11y);
      _localeStore.attach(widget.controllers.localeA11y);
    }
    if (oldWidget.drafts != widget.drafts) {
      oldWidget.drafts.removeListener(_onDraftsChanged);
      _lastOpenDraftId = widget.drafts.openDraftId;
      widget.drafts.addListener(_onDraftsChanged);
    }
    if (oldWidget.workspaceLayouts != widget.workspaceLayouts ||
        (widget.workspaceLayouts == null &&
            oldWidget.workspaceLayoutStorage != widget.workspaceLayoutStorage)) {
      _ownedLayouts?.dispose();
      _ownedLayouts = widget.workspaceLayouts == null
          ? WorkspaceLayoutController(storage: widget.workspaceLayoutStorage)
          : null;
      _initialLayoutSynced = false;
    }
  }

  @override
  void dispose() {
    _localeStore.detach(widget.controllers.localeA11y);
    _languageToggleFocusNode.dispose();
    _taskBadgeFocusNode.dispose();
    widget.drafts.removeListener(_onDraftsChanged);
    _ownedLayouts?.dispose();
    super.dispose();
  }

  void _onDraftsChanged() {
    final current = widget.drafts.openDraftId;
    if (current != _lastOpenDraftId) {
      _lastOpenDraftId = current;
      if (_taskProgressOpen) {
        setState(() => _taskProgressOpen = false);
      }
      _layouts.onProjectSwitched(current);
      _syncSessionFromLayouts(_lastViewportWidth);
    }
  }

  void _applyPresetToSession(WorkbenchWorkspacePreset preset) {
    final tab = switch (preset) {
      WorkbenchWorkspacePreset.edit => '',
      WorkbenchWorkspacePreset.color => m68InspectorTabColor,
      WorkbenchWorkspacePreset.captions => m68InspectorTabDynamicCaptions,
      WorkbenchWorkspacePreset.play => m68InspectorTabMotion,
      WorkbenchWorkspacePreset.diagnostics => '',
    };
    widget.session.professional.selectInspector(tab);
  }

  void _syncSessionFromLayouts(double viewportWidth) {
    widget.session.leftCollapsed = _layouts.leftCollapsed;
    if (viewportWidth >= 600) {
      widget.session.setLeftFraction(_layouts.leftRailWidth / viewportWidth);
      widget.session.setRightFraction(
        _layouts.rightInspectorWidth / viewportWidth,
      );
    }
    _applyPresetToSession(_layouts.basePreset);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final drafts = widget.drafts;
    final profile = widget.profile;
    final controllers = widget.controllers;
    final onBackToHub = widget.onBackToHub;
    final onOpenSettings = widget.onOpenSettings;
    final widthOverride = widget.widthOverride;
    final prefabLoader = widget.prefabLoader;
    final prefabRegistry = widget.prefabRegistry;
    final audioPeaks = widget.audioPeaks;
    final mediaSources = widget.mediaSources;
    final filmstripCache = widget.filmstripCache;
    final professionalPcmLoader = widget.professionalPcmLoader;
    final renderExecutor = widget.renderExecutor;
    final asrTranscriber = widget.asrTranscriber;
    final visionTracker = widget.visionTracker;
    final portraitMatter = widget.portraitMatter;
    final voiceEnhancer = widget.voiceEnhancer;
    final sceneCutDetector = widget.sceneCutDetector;
    final captionTranslator = widget.captionTranslator;
    final renderOutputDirectory = widget.renderOutputDirectory;
    final renderPayloadExists = widget.renderPayloadExists;
    final waveformCache = widget.waveformCache;
    final mediaBin = widget.mediaBin;
    final mediaToolbar = widget.mediaToolbar;
    final programCompositor = widget.programCompositor;
    final programAudioEvaluator = widget.programAudioEvaluator;
    final programAudioScratchDirectory = widget.programAudioScratchDirectory;
    final fileLutCubeTextPicker = widget.fileLutCubeTextPicker;
    final interchangeFileSaver = widget.interchangeFileSaver;
    final interchangeFileOpener = widget.interchangeFileOpener;
    final touchTrimPreviewController = widget.touchTrimPreviewController;
    final onCommitTouchTrim = widget.onCommitTouchTrim;
    session.professional.filmstripCache = filmstripCache;
    session.professional.pcmLoader = professionalPcmLoader;
    if (renderExecutor != null) {
      session.professional.renderExecutor = renderExecutor;
    }
    if (asrTranscriber != null) {
      session.professional.asrTranscriber = asrTranscriber;
    }
    if (visionTracker != null) {
      session.professional.visionTracker = visionTracker;
    }
    if (portraitMatter != null) {
      session.professional.portraitMatter = portraitMatter;
    }
    if (voiceEnhancer != null) {
      session.professional.voiceEnhancer = voiceEnhancer;
    }
    if (sceneCutDetector != null) {
      session.professional.sceneCutDetector = sceneCutDetector;
    }
    if (captionTranslator != null) {
      session.professional.captionTranslator = captionTranslator;
    }
    session.professional.renderOutputDirectory = renderOutputDirectory;
    session.professional.renderPayloadExists = renderPayloadExists;
    if (programCompositor != null) {
      session.professional.programCompositor = programCompositor;
    }
    if (programAudioEvaluator != null) {
      session.professional.programAudioEvaluator = programAudioEvaluator;
    }
    if (programAudioScratchDirectory != null) {
      session.professional.programAudioScratchDirectory =
          programAudioScratchDirectory;
    }
    return ListenableBuilder(
      listenable: Listenable.merge([session, drafts, _layouts]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = widthOverride ?? constraints.maxWidth;
            _lastViewportWidth = width;
            if (!_initialLayoutSynced && width >= 600) {
              _initialLayoutSynced = true;
              if (_layouts.activeLayoutId != WorkbenchWorkspacePreset.edit.id ||
                  _layouts.leftCollapsed ||
                  _layouts.rightCollapsed) {
                session.leftCollapsed = _layouts.leftCollapsed;
                session.leftFraction = (_layouts.leftRailWidth / width).clamp(
                  minLeftFraction,
                  0.4,
                );
                session.rightFraction =
                    (_layouts.rightInspectorWidth / width).clamp(
                      minRightFraction,
                      0.45,
                    );
              }
            }
            final layout = layoutWidthFor(width);
            final compactLayout =
                layout == WorkbenchLayoutWidth.compact ||
                !profile.showDesktopPointerSplitters;
            final requestedDockHeight =
                constraints.maxHeight *
                (compactLayout ? 0.28 : session.timelineFraction);
            // Keep a usable preview stage: the dock used to size only its
            // editor and then grow by HUD / proxy / scheduler chrome, which
            // could crush _Preview to ~68px and overflow by one chip row.
            final shortViewport = constraints.maxHeight <= 420;
            final layoutBarMaxHeight = shortViewport
                ? 72.0
                : (compactLayout ? 116.0 : 168.0);
            final historyPanelMaxHeight = shortViewport
                ? 140.0
                : (compactLayout ? 200.0 : 240.0);
            final languageBarMaxHeight = shortViewport ? 96.0 : 144.0;
            final reservedTop =
                56.0 +
                (_languagePickerOpen ? languageBarMaxHeight : 0.0) +
                (_themeBarOpen ? languageBarMaxHeight : 0.0) +
                (_layoutBarOpen ? layoutBarMaxHeight : 0.0) +
                (_historyPanelOpen ? historyPanelMaxHeight : 0.0) +
                (mediaToolbar != null ? 48.0 : 0.0) +
                (compactLayout ? 56.0 : 0.0);
            final reservedUpper = (constraints.maxHeight * 0.28).clamp(
              120.0,
              280.0,
            );
            final dockMax =
                (constraints.maxHeight - reservedTop - reservedUpper).clamp(
                  constraints.maxHeight * minTimelineFraction,
                  constraints.maxHeight * maxTimelineFraction,
                );
            final dockHeight = requestedDockHeight.clamp(
              constraints.maxHeight * minTimelineFraction,
              dockMax,
            );
            final shellTree = WorkbenchLocaleHost(
              store: _localeStore,
              builder: (context) => CompactWorkbenchDrawerHost(
              compactLayout: compactLayout,
              maxHeight: constraints.maxHeight,
              maxWidth: width,
              onDrawerOpened: () {
                session.professional.openMobileDrawerSession(
                  tab: session.professional.inspectorTab,
                );
              },
              onSelectCategory: (category) {
                final tab = switch (category) {
                  CompactBottomCategory.edit => '',
                  CompactBottomCategory.audio => m68InspectorTabMix,
                  CompactBottomCategory.text => m68InspectorTabDynamicCaptions,
                  CompactBottomCategory.sticker => m68InspectorTabBrand,
                  CompactBottomCategory.effects => m68InspectorTabColor,
                  CompactBottomCategory.transitions => m68InspectorTabMotion,
                };
                session.professional.openMobileDrawerSession(tab: tab);
              },
              onRequestLeaveDrawer: (destinationLabel, onLeave) =>
                  session.professional.requestLeavePanelSession(
                destinationLabel: destinationLabel,
                onLeave: onLeave,
              ),
              onOpenExport: () => session.openExportRail(),
              onOpenSettings: onOpenSettings,
              drawerBuilder: (context) => _RightRailHost(
                session: session,
                controllers: controllers,
                profile: profile,
                fileLutCubeTextPicker: fileLutCubeTextPicker,
                interchangeFileSaver: interchangeFileSaver,
                interchangeFileOpener: interchangeFileOpener,
              ),
              builder: (context, compactBottomBar) {
                Widget shellStack({required bool shortLandscapeMediaFocus}) =>
                    Stack(
                key: const Key('desktop-workbench-shell'),
                children: [
                  Column(
                    children: [
                    // P3 taps offline-relink-m1 immediately after ensureVisible,
                    // before the scroll animation settles. On 844x390 the
                    // relink button center sits ~13px below the screen, so the
                    // short-landscape media tab also reclaims the 56px top bar.
                    // Preview and inspector tabs keep the top bar.
                    if (!shortLandscapeMediaFocus)
                      _TopBar(
                        session: session,
                        drafts: drafts,
                        profile: profile,
                        onBackToHub: onBackToHub,
                        onOpenSettings: onOpenSettings,
                        languagePickerOpen: _languagePickerOpen,
                        languageToggleFocusNode: _languageToggleFocusNode,
                        onToggleLanguagePicker: () => setState(() {
                          _languagePickerOpen = !_languagePickerOpen;
                          if (_languagePickerOpen) {
                            _themeBarOpen = false;
                            _layoutBarOpen = false;
                            _historyPanelOpen = false;
                            _taskProgressOpen = false;
                          }
                        }),
                        themeBarOpen: _themeBarOpen,
                        onToggleThemeBar: () => setState(() {
                          _themeBarOpen = !_themeBarOpen;
                          if (_themeBarOpen) {
                            _languagePickerOpen = false;
                            _layoutBarOpen = false;
                            _historyPanelOpen = false;
                            _taskProgressOpen = false;
                          }
                        }),
                        layoutBarOpen: _layoutBarOpen,
                        onToggleLayoutBar: () => setState(() {
                          _layoutBarOpen = !_layoutBarOpen;
                          if (_layoutBarOpen) {
                            _languagePickerOpen = false;
                            _themeBarOpen = false;
                            _historyPanelOpen = false;
                            _taskProgressOpen = false;
                          }
                        }),
                        historyPanelOpen: _historyPanelOpen,
                        onToggleHistoryPanel: () => setState(() {
                          _historyPanelOpen = !_historyPanelOpen;
                          if (_historyPanelOpen) {
                            _languagePickerOpen = false;
                            _themeBarOpen = false;
                            _layoutBarOpen = false;
                            _taskProgressOpen = false;
                          }
                        }),
                        taskProgressOpen: _taskProgressOpen,
                        taskBadgeFocusNode: _taskBadgeFocusNode,
                        onToggleTaskProgress: () => setState(() {
                          _taskProgressOpen = !_taskProgressOpen;
                          if (_taskProgressOpen) {
                            _languagePickerOpen = false;
                            _themeBarOpen = false;
                            _layoutBarOpen = false;
                            _historyPanelOpen = false;
                          }
                        }),
                      ),
                    if (!shortLandscapeMediaFocus && _languagePickerOpen)
                      WorkbenchLanguagePickerBar(
                        store: _localeStore,
                        maxHeight: languageBarMaxHeight,
                        returnFocusNode: _languageToggleFocusNode,
                        onClose: () {
                          if (!mounted) return;
                          setState(() => _languagePickerOpen = false);
                        },
                      ),
                    if (!shortLandscapeMediaFocus && _themeBarOpen)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: languageBarMaxHeight,
                        ),
                        child: const SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: WorkbenchThemeQuickBar(),
                        ),
                      ),
                    if (!shortLandscapeMediaFocus && _layoutBarOpen)
                      _WorkspaceLayoutInlineBar(
                        layouts: _layouts,
                        compactLayout: compactLayout,
                        maxHeight: layoutBarMaxHeight,
                        onBeforeSave: () {
                          if (!compactLayout && width >= 600) {
                            _layouts.updateLiveGeometry(
                              leftRailWidth: session.leftFraction * width,
                              rightInspectorWidth: session.rightFraction * width,
                            );
                          }
                        },
                        onSelectLayout: (id) {
                          _layouts.selectLayout(id);
                          _syncSessionFromLayouts(width);
                        },
                        onResetLayout: () {
                          _layouts.resetToDefaultLayout();
                          session.resetLayout();
                          _applyPresetToSession(_layouts.basePreset);
                        },
                        onToggleLeftCollapsed: () {
                          final next = !_layouts.leftCollapsed;
                          _layouts.updateLiveGeometry(leftCollapsed: next);
                          session.leftCollapsed = next;
                        },
                        onToggleRightCollapsed: () {
                          _layouts.updateLiveGeometry(
                            rightCollapsed: !_layouts.rightCollapsed,
                          );
                        },
                        onClose: () => setState(() => _layoutBarOpen = false),
                      ),
                    if (!shortLandscapeMediaFocus && _historyPanelOpen)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: UndoHistoryPanel(
                          session: session,
                          maxHeight: historyPanelMaxHeight,
                          onClose: () =>
                              setState(() => _historyPanelOpen = false),
                        ),
                      ),
                    if (!shortLandscapeMediaFocus && _taskProgressOpen)
                      WorkbenchTaskProgressList(
                        session: session,
                        maxHeight: MediaQuery.sizeOf(context).height * 0.35,
                        onClose: () {
                          setState(() => _taskProgressOpen = false);
                          _taskBadgeFocusNode.requestFocus();
                        },
                      ),
                    if (!shortLandscapeMediaFocus) ?mediaToolbar,
                    Expanded(
                      child: _UpperStage(
                        session: session,
                        layouts: _layouts,
                        profile: profile,
                        controllers: controllers,
                        layout: layout,
                        width: width,
                        prefabLoader: prefabLoader,
                        prefabRegistry: prefabRegistry,
                        mediaBin: mediaBin,
                        fileLutCubeTextPicker: fileLutCubeTextPicker,
                        interchangeFileSaver: interchangeFileSaver,
                        interchangeFileOpener: interchangeFileOpener,
                        shortLandscapeMediaFocus: shortLandscapeMediaFocus,
                        externalCompactTabController: compactLayout,
                      ),
                    ),
                    ProfessionalTaskBar(
                      controller: session.professional,
                      onOpenExport: () => session.openExportRail(),
                    ),
                    if (!shortLandscapeMediaFocus)
                      SizedBox(
                        height: dockHeight,
                        child: _TimelineDock(
                          session: session,
                          audioPeaks: audioPeaks,
                          mediaSources: mediaSources,
                          filmstripCache: filmstripCache,
                          waveformCache: waveformCache,
                          profile: profile,
                          layout: layout,
                          height: requestedDockHeight,
                          touchTrimPreviewController: touchTrimPreviewController,
                          onCommitTouchTrim: onCommitTouchTrim,
                        ),
                      ),
                    if (!shortLandscapeMediaFocus) ?compactBottomBar,
                  ],
                ),
                if (session.cheatsheetOpen)
                  _Cheatsheet(profile: profile, session: session),
                if (session.settingsOpen)
                  Positioned.fill(
                    child: SettingsCapabilityCenter(
                      profile: profile,
                      controllers: controllers,
                      professional: session.professional,
                      hasWaveformCache: waveformCache != null,
                      hasInterchangeFiles:
                          interchangeFileSaver != null ||
                          interchangeFileOpener != null,
                      selected: session.settingsEntry,
                      onSelect: session.openSettings,
                      onClose: session.closeSettings,
                    ),
                  ),
                if (profile.showBottomNavigation &&
                    session.rightRail != WorkbenchRightRailKind.tools)
                  Positioned.fill(
                    key: const Key('pro-export-fullwidth-layer'),
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      child: SafeArea(
                        child: _RightRailHost(
                          session: session,
                          controllers: controllers,
                          profile: profile,
                          fileLutCubeTextPicker: fileLutCubeTextPicker,
                          interchangeFileSaver: interchangeFileSaver,
                          interchangeFileOpener: interchangeFileOpener,
                        ),
                      ),
                    ),
                  ),
              ],
            );
                if (!compactLayout) {
                  return shellStack(shortLandscapeMediaFocus: false);
                }
                // Short landscape (phone landscape, e.g. 844x390): the compact
                // tab controller lives above the shell column so the media tab
                // can reclaim the toolbar, timeline dock and bottom bar height.
                final shortLandscape =
                    constraints.maxHeight <= 420 &&
                    width > constraints.maxHeight;
                return DefaultTabController(
                  length: 3,
                  child: Builder(
                    builder: (tabContext) {
                      final tabs = DefaultTabController.of(tabContext);
                      return ListenableBuilder(
                        listenable: tabs,
                        builder: (context, _) => shellStack(
                          shortLandscapeMediaFocus:
                              shortLandscape && tabs.index == 1,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            );
            if (WorkbenchThemeHost.maybeControllerOf(context) != null) {
              return shellTree;
            }
            return WorkbenchThemeHost(child: shellTree);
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
    required this.languagePickerOpen,
    required this.languageToggleFocusNode,
    required this.onToggleLanguagePicker,
    required this.themeBarOpen,
    required this.onToggleThemeBar,
    required this.layoutBarOpen,
    required this.onToggleLayoutBar,
    required this.historyPanelOpen,
    required this.onToggleHistoryPanel,
    required this.taskProgressOpen,
    required this.taskBadgeFocusNode,
    required this.onToggleTaskProgress,
  });

  final DesktopWorkbenchSession session;
  final CreationDraftsController drafts;
  final StudioPlatformUxProfile profile;
  final VoidCallback onBackToHub;
  final VoidCallback onOpenSettings;
  final bool languagePickerOpen;
  final FocusNode languageToggleFocusNode;
  final VoidCallback onToggleLanguagePicker;
  final bool themeBarOpen;
  final VoidCallback onToggleThemeBar;
  final bool layoutBarOpen;
  final VoidCallback onToggleLayoutBar;
  final bool historyPanelOpen;
  final VoidCallback onToggleHistoryPanel;
  final bool taskProgressOpen;
  final FocusNode taskBadgeFocusNode;
  final VoidCallback onToggleTaskProgress;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final tight = width < 1100;
    final modifier = profile.primaryModifierLabel;
    final title = drafts.openDraft?.title ?? workbenchTr(context, 'wb.untitled');
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            IconButton(
              key: const Key('workbench-back-to-hub'),
              tooltip: workbenchTr(context, 'wb.back'),
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              onPressed: onBackToHub,
              icon: const Icon(Icons.arrow_back),
            ),
            MergeSemantics(
              child: Semantics(
                button: true,
                toggled: languagePickerOpen,
                label: workbenchTr(context, 'language.label'),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: IconButton(
                    key: const Key('workbench-language-toggle'),
                    focusNode: languageToggleFocusNode,
                    tooltip: workbenchTr(context, 'language.label'),
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    onPressed: onToggleLanguagePicker,
                    icon: const Icon(Icons.language),
                  ),
                ),
              ),
            ),
            MergeSemantics(
              child: Semantics(
                button: true,
                selected: themeBarOpen,
                enabled: true,
                label: m68AppearanceThemeLabel(m68LocaleOf(context)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: IconButton(
                    key: DesktopWorkbenchShell.themeToggleKey,
                    tooltip: m68AppearanceThemeLabel(m68LocaleOf(context)),
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    onPressed: onToggleThemeBar,
                    icon: const Icon(Icons.palette_outlined),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Directionality(
                key: const Key('m68_desktop_workbench_shell_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  'STUDIO:SHELL',
                  style: TextStyle(
                    fontSize: 10,
                    fontFamily: 'monospace',
                    color: Color(EditingBayPalette.of(context).textSecondary),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            Expanded(
              child: _TitleField(
                drafts: drafts,
                title: title,
                onCommitProjectTitle: (value) {
                  session.professional.renameProject(value);
                },
              ),
            ),
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!compact)
                        IconButton(
                          key: const Key('pro-interchange'),
                          tooltip: workbenchTr(context, 'wb.interchange'),
                          constraints: const BoxConstraints(
                            minWidth: EditingBayTokens.minTouch,
                            minHeight: EditingBayTokens.minTouch,
                          ),
                          icon: const Icon(Icons.swap_horiz),
                          onPressed: () => session.openInterchangeRail(),
                        ),
                      if (!compact)
                        IconButton(
                          key: const Key('pro-render-queue'),
                          tooltip: workbenchTr(context, 'wb.renderQueue'),
                          constraints: const BoxConstraints(
                            minWidth: EditingBayTokens.minTouch,
                            minHeight: EditingBayTokens.minTouch,
                          ),
                          icon: const Icon(Icons.queue),
                          onPressed: () => session.openExportRail(
                            includeDeliveryHost: true,
                          ),
                        ),
                      if (!compact)
                        IconButton(
                          key: const Key('p6-review-open'),
                          tooltip: workbenchTr(context, 'wb.review'),
                          constraints: const BoxConstraints(
                            minWidth: EditingBayTokens.minTouch,
                            minHeight: EditingBayTokens.minTouch,
                          ),
                          icon: const Icon(Icons.rate_review_outlined),
                          onPressed: () => session.openReviewRail(),
                        ),
                      _iconAction(
                        key: 'workbench-undo',
                        icon: Icons.undo,
                        tooltip: profile.showShortcutBadges
                            ? '${workbenchTr(context, 'edit.undo')} $modifier+Z'
                            : workbenchTr(context, 'edit.undo'),
                        onPressed: (!session.hasActivePanelSession && session.canUndo) ? session.undo : null,
                      ),
                      _iconAction(
                        key: 'workbench-redo',
                        icon: Icons.redo,
                        tooltip: profile.showShortcutBadges
                            ? '${workbenchTr(context, 'edit.redo')} $modifier+Shift+Z'
                            : workbenchTr(context, 'edit.redo'),
                        onPressed: (!session.hasActivePanelSession && session.canRedo) ? session.redo : null,
                      ),
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          selected: historyPanelOpen,
                          label: workbenchTr(context, 'wb.historySemantics', {'count': '${session.undoDepth}'}),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: EditingBayTokens.minTouch,
                              minHeight: EditingBayTokens.minTouch,
                            ),
                            child: tight
                                ? IconButton(
                                    key: const Key('workbench-history-toggle'),
                                    tooltip: workbenchTr(context, 'wb.historyTooltip', {'count': '${session.undoDepth}'}),
                                    constraints: const BoxConstraints(
                                      minWidth: EditingBayTokens.minTouch,
                                      minHeight: EditingBayTokens.minTouch,
                                    ),
                                    onPressed: onToggleHistoryPanel,
                                    icon: Icon(
                                      Icons.history,
                                      color: historyPanelOpen
                                          ? EditingBayPalette.of(context).accentColor
                                          : null,
                                    ),
                                  )
                                : TextButton.icon(
                                    key: const Key('workbench-history-toggle'),
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(
                                        EditingBayTokens.minTouch,
                                        EditingBayTokens.minTouch,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: onToggleHistoryPanel,
                                    icon: Icon(
                                      Icons.history,
                                      size: EditingBayTokens.iconSize,
                                      color: historyPanelOpen
                                          ? EditingBayPalette.of(context).accentColor
                                          : null,
                                    ),
                                    label: Text(workbenchTr(context, 'wb.history', {'count': '${session.undoDepth}'})),
                                  ),
                          ),
                        ),
                      ),
                      if (!tight)
                        Text(
                          '${(session.zoom * 100).round()}%',
                          key: const Key('workbench-zoom-label'),
                        ),
                      EditingBayActionButton(
                        key: const Key('workbench-export'),
                        label: tight
                            ? workbenchTr(context, 'edit.export')
                            : (profile.showShortcutBadges
                                  ? '${workbenchTr(context, 'edit.export')} $modifier+E'
                                  : workbenchTr(context, 'edit.export')),
                        onPressed: () =>
                            session.handleShortcut(DesktopShortcutId.export),
                      ),
                      if (compact)
                        PopupMenuButton<String>(
                          key: const Key('pro-compact-menu'),
                          tooltip: workbenchTr(context, 'wb.moreTools'),
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'interchange',
                              child: Text(workbenchTr(context, 'wb.interchange')),
                            ),
                            PopupMenuItem(value: 'queue', child: Text(workbenchTr(context, 'wb.renderQueue'))),
                            PopupMenuItem(
                              value: 'review',
                              child: Text(workbenchTr(context, 'wb.review')),
                            ),
                            PopupMenuItem(
                              value: 'shortcuts',
                              child: Text(workbenchTr(context, 'wb.shortcuts')),
                            ),
                          ],
                          onSelected: (value) {
                            switch (value) {
                              case 'interchange':
                                session.openInterchangeRail();
                              case 'queue':
                                session.openExportRail(
                                  includeDeliveryHost: true,
                                );
                              case 'review':
                                session.openReviewRail();
                              case 'shortcuts':
                                session.handleShortcut(
                                  DesktopShortcutId.toggleCheatsheet,
                                );
                            }
                          },
                        )
                      else
                        IconButton(
                          key: const Key('workbench-cheatsheet-toggle'),
                          tooltip: workbenchTr(context, 'wb.shortcuts'),
                          constraints: const BoxConstraints(
                            minWidth: EditingBayTokens.minTouch,
                            minHeight: EditingBayTokens.minTouch,
                          ),
                          onPressed: () => session.handleShortcut(
                            DesktopShortcutId.toggleCheatsheet,
                          ),
                          icon: const Icon(Icons.help_outline),
                        ),
                      PreferProxyPreviewSwitch(session: session),
                      IconButton(
                        key: const Key('workbench-layout-toggle'),
                        tooltip: workbenchTr(context, 'wb.layout'),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        onPressed: onToggleLayoutBar,
                        icon: Icon(
                          layoutBarOpen
                              ? Icons.dashboard_customize
                              : Icons.dashboard_customize_outlined,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: const Key('workbench-settings'),
                        tooltip: workbenchTr(context, 'common.settingsCapabilities'),
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            WorkbenchTaskProgressBadge(
              session: session,
              isOpen: taskProgressOpen,
              compact: width < 1100,
              focusNode: taskBadgeFocusNode,
              onToggle: onToggleTaskProgress,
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
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }
}

class _TitleField extends StatefulWidget {
  const _TitleField({
    required this.drafts,
    required this.title,
    this.onCommitProjectTitle,
  });

  final CreationDraftsController drafts;
  final String title;
  final ValueChanged<String>? onCommitProjectTitle;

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

  void _commitTitle(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      final id = widget.drafts.openDraftId;
      if (id != null) widget.drafts.rename(id, trimmed);
      widget.onCommitProjectTitle?.call(trimmed);
    }
    if (mounted) setState(() => _editing = false);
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
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: workbenchTr(context, 'wb.titleHint'),
      ),
      onSubmitted: _commitTitle,
      onTapOutside: (_) => _commitTitle(_controller.text),
    );
  }
}

class _UpperStage extends StatelessWidget {
  const _UpperStage({
    required this.session,
    required this.layouts,
    required this.profile,
    required this.controllers,
    required this.layout,
    required this.width,
    this.prefabLoader,
    this.prefabRegistry,
    this.mediaBin,
    this.fileLutCubeTextPicker,
    this.interchangeFileSaver,
    this.interchangeFileOpener,
    this.shortLandscapeMediaFocus = false,
    this.externalCompactTabController = false,
  });

  final DesktopWorkbenchSession session;
  final WorkspaceLayoutController layouts;
  final StudioPlatformUxProfile profile;
  final ShellPanelControllers controllers;
  final WorkbenchLayoutWidth layout;
  final double width;
  final PrefabAssetLoader? prefabLoader;
  final PrefabRegistry? prefabRegistry;
  final Widget? mediaBin;
  final FileLutCubeTextPicker? fileLutCubeTextPicker;
  final InterchangeFileSaver? interchangeFileSaver;
  final InterchangeFileOpener? interchangeFileOpener;
  final bool shortLandscapeMediaFocus;
  final bool externalCompactTabController;

  @override
  Widget build(BuildContext context) {
    final compact =
        layout == WorkbenchLayoutWidth.compact ||
        !profile.showDesktopPointerSplitters;
    if (compact) {
      final compactTabs = Column(
          children: [
            TabBar(
              tabs: [
                Tab(key: const Key('workbench-compact-preview-tab'), text: workbenchTr(context, 'wb.preview')),
                Tab(key: const Key('workbench-compact-media-tab'), text: workbenchTr(context, 'wb.media')),
                Tab(key: const Key('workbench-compact-inspector-tab'), text: workbenchTr(context, 'wb.inspector')),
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
                    mediaBin: mediaBin,
                    shortLandscapeMediaFocus: shortLandscapeMediaFocus,
                  ),
                  _RightRailHost(
                    session: session,
                    controllers: controllers,
                    profile: profile,
                    fileLutCubeTextPicker: fileLutCubeTextPicker,
                    interchangeFileSaver: interchangeFileSaver,
                    interchangeFileOpener: interchangeFileOpener,
                  ),
                ],
              ),
            ),
          ],
        );
      if (externalCompactTabController) return compactTabs;
      return DefaultTabController(length: 3, child: compactTabs);
    }
    final left = width * session.leftFraction;
    final right = width * session.rightFraction;
    return Row(
      children: [
        if (!layouts.leftCollapsed) ...[
          SizedBox(
            key: const Key('workbench-left-pane'),
            width: layout == WorkbenchLayoutWidth.medium
                ? left.clamp(140, width * 0.32)
                : left.clamp(160, width * 0.4),
            child: _MediaPane(
              session: session,
              loader: prefabLoader,
              registry: prefabRegistry,
              mediaBin: mediaBin,
            ),
          ),
          _Splitter(
            keyName: 'workbench-splitter-left',
            cursor: SystemMouseCursors.resizeColumn,
            onDrag: (dx) {
              final rtl = Directionality.of(context) == TextDirection.rtl;
              final signedDx = rtl ? -dx : dx;
              session.setLeftFraction(session.leftFraction + signedDx / width);
              layouts.updateLiveGeometry(
                leftRailWidth: session.leftFraction * width,
              );
            },
            onReset: () {
              session.resetLayout();
              layouts.resetToDefaultLayout();
            },
          ),
        ],
        Expanded(child: _Preview(session: session)),
        if (!layouts.rightCollapsed) ...[
          _Splitter(
            keyName: 'workbench-splitter-right',
            cursor: SystemMouseCursors.resizeColumn,
            onDrag: (dx) {
              final rtl = Directionality.of(context) == TextDirection.rtl;
              final signedDx = rtl ? -dx : dx;
              session.setRightFraction(session.rightFraction - signedDx / width);
              layouts.updateLiveGeometry(
                rightInspectorWidth: session.rightFraction * width,
              );
            },
            onReset: () {
              session.resetLayout();
              layouts.resetToDefaultLayout();
            },
          ),
          SizedBox(
            key: const Key('workbench-right-pane'),
            width: layout == WorkbenchLayoutWidth.medium
                ? right.clamp(180, width * 0.36)
                : right.clamp(200, width * 0.45),
            child: _RightRailHost(
              session: session,
              controllers: controllers,
              profile: profile,
              fileLutCubeTextPicker: fileLutCubeTextPicker,
              interchangeFileSaver: interchangeFileSaver,
              interchangeFileOpener: interchangeFileOpener,
            ),
          ),
        ],
      ],
    );
  }
}

class _MediaPane extends StatelessWidget {
  const _MediaPane({
    required this.session,
    this.loader,
    this.registry,
    this.mediaBin,
    this.shortLandscapeMediaFocus = false,
  });

  final DesktopWorkbenchSession session;
  final PrefabAssetLoader? loader;
  final PrefabRegistry? registry;
  final Widget? mediaBin;
  final bool shortLandscapeMediaFocus;

  @override
  Widget build(BuildContext context) {
    // ADR 0591: mount EditingBay-compatible workbench-rail-search on the
    // commercial desktop shell (closes honesty gap rail-search-not-on-shell).
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final body = mediaBin == null
            ? _content(context)
            : DefaultTabController(
                key: ValueKey('left-media-tab-${session.leftMediaTabIndex}'),
                length: 2,
                initialIndex: session.leftMediaTabIndex.clamp(0, 1),
                child: Column(
                  children: [
                    TabBar(
                      tabs: [
                        Tab(text: workbenchTr(context, 'wb.presets')),
                        Tab(key: const Key('media-bin-tab'), text: workbenchTr(context, 'wb.mediaBin')),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [_content(context), mediaBin!],
                      ),
                    ),
                  ],
                ),
              );
        final mediaHits = session.railMatchingMedia.toList();
        final clipHits = session.railMatchingClips.toList();
        final searching = session.railQuery.trim().isNotEmpty;
        final headerWidgets = <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              key: const Key('workbench-rail-search'),
              decoration: InputDecoration(
                isDense: true,
                hintText: workbenchTr(context, 'wb.search'),
                prefixIcon: const Icon(Icons.search, size: 20),
              ),
              onChanged: session.setRailQuery,
            ),
          ),
          if (searching)
            SizedBox(
              height: 96,
              child: ListView(
                key: const Key('workbench-rail-search-results'),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  if (mediaHits.isEmpty && clipHits.isEmpty)
                    Text(
                      workbenchTr(context, 'wb.noMatch'),
                      key: const Key('workbench-rail-search-empty'),
                    ),
                  for (final e in mediaHits)
                    ListTile(
                      dense: true,
                      key: Key('workbench-rail-hit-media-${e.id}'),
                      title: Text(e.name),
                      subtitle: Text(e.type.name),
                    ),
                  for (final c in clipHits)
                    ListTile(
                      dense: true,
                      key: Key('workbench-rail-hit-clip-${c.id}'),
                      title: Text(c.label),
                      subtitle: Text(c.trackId),
                      onTap: () => session.selectClip(c.id),
                    ),
                ],
              ),
            ),
        ];
        return LayoutBuilder(
          builder: (context, constraints) {
            // Adopted from 美术设计: reclaiming the toolbar, timeline dock and
            // bottom bar raises this pane above 220px, so the short-landscape
            // media tab must still use the compact scroll wrapper and drop the
            // rail search header. The body is fitted to the viewport instead of
            // a fixed 280px block that pushed the media bin below the fold.
            if (constraints.maxHeight < 220 || shortLandscapeMediaFocus) {
              return SingleChildScrollView(
                key: const Key('workbench-left-media-compact-scroll'),
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [Expanded(child: body)],
                  ),
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...headerWidgets,
                Expanded(child: body),
              ],
            );
          },
        );
      },
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                            ? m68NewAssetLabel(m68LocaleOf(context))
                            : session.appliedPrefabs.last.label,
                      ),
                      child: Text(workbenchTr(context, 'wb.insert')),
                    ),
                    TextButton(
                      key: const Key('media-overwrite'),
                      onPressed: () => session.insertClip(
                        assetId: session.appliedPrefabs.isEmpty
                            ? null
                            : session.appliedPrefabs.last.assetId,
                        label: session.appliedPrefabs.isEmpty
                            ? m68NewAssetLabel(m68LocaleOf(context))
                            : session.appliedPrefabs.last.label,
                        overwrite: true,
                      ),
                      child: Text(workbenchTr(context, 'wb.overwrite')),
                    ),
                  ],
                ),
                ...phase17RelinkWidgets(session.professional),
                ...phase19ProxyCacheWidgets(session.professional),
                ...phase20TimelineHealthWidgets(session.professional),
                ...phase21ClientReviewWidgets(session.professional),
                PrefabAssetLibraryPanel(loader: loader, registry: registry),
              ],
            ),
          ),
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

class _Preview extends StatefulWidget {
  const _Preview({required this.session});

  final DesktopWorkbenchSession session;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  bool _showTransformHandles = false;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return LayoutBuilder(
      builder: (context, constraints) {
        final palette = EditingBayPalette.of(context);
        return Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: palette.canvasColor,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                children: [
                                  Phase6MonitorOverlayBar(
                                    controller: session.professional,
                                  ),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    child: TextButton.icon(
                                      key: const Key(
                                        'monitor-transform-handles-toggle',
                                      ),
                                      onPressed: () => setState(
                                        () => _showTransformHandles =
                                            !_showTransformHandles,
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: _showTransformHandles
                                            ? palette.accentColor
                                            : palette.textSecondaryColor,
                                        minimumSize: const Size(48, 48),
                                      ),
                                      icon: const Icon(
                                        Icons.transform,
                                        size: EditingBayTokens.iconSize,
                                      ),
                                      label: Text(workbenchTr(context, 'wb.transformHandles')),
                                    ),
                                  ),
                                ],
                              ),
                              WorkbenchLtrMedia(
                                child: PreviewTransformHandleOverlay(
                                  controller: session.professional,
                                  enabled: _showTransformHandles,
                                  child: ProgramCompositorMonitor(
                                    session: session,
                                    compositor:
                                        session.professional.programCompositor,
                                  ),
                                ),
                              ),
                              // User t506u: center program preview shows only the
                              // program compositor monitor (NLE via compositor).
                              // No appliedPrefabs schematic, no MountedCastPanel
                              // 「原创 2D 占位」. Sidebar controls:true instances stay.
                              Text(
                                _timecode(session.playheadUs),
                                key: const Key('workbench-preview'),
                                style: (Theme.of(context).textTheme.titleLarge ??
                                        const TextStyle(fontSize: 20))
                                    .copyWith(
                                      color: palette.textPrimaryColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppliedPrefabStatusBar(
                      items: session.appliedPrefabs,
                      onRemove: session.removePrefab,
                    ),
                    if (session.mountedTemplateLabel != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          workbenchTr(context, 'wb.mountedTemplate', {'name': '${session.mountedTemplateLabel}'}),
                          key: const Key('workbench-mounted-template'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    WorkbenchLtrMedia(
                      key: const Key('workbench-transport-ltr'),
                      child: DecoratedBox(
                      key: const Key('workbench-transport-bar'),
                      decoration: BoxDecoration(
                        color: palette.surfaceColor,
                        border: Border(
                          top: BorderSide(
                            color: palette.hairlineColor,
                            width: 1.0,
                          ),
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              IconButton(
                                key: const Key('workbench-frame-back'),
                                tooltip: workbenchTr(context, 'wb.frameBack'),
                                constraints: const BoxConstraints(
                                  minWidth: EditingBayTokens.minTouch,
                                  minHeight: EditingBayTokens.minTouch,
                                ),
                                onPressed: () => session.handleShortcut(
                                  DesktopShortcutId.frameBack,
                                ),
                                icon: const Icon(Icons.skip_previous),
                              ),
                              IconButton(
                                key: const Key('workbench-play'),
                                tooltip: session.isPlaying ? workbenchTr(context, 'transport.pause') : workbenchTr(context, 'transport.play'),
                                constraints: const BoxConstraints(
                                  minWidth: EditingBayTokens.minTouch,
                                  minHeight: EditingBayTokens.minTouch,
                                ),
                                onPressed: () => session.handleShortcut(
                                  DesktopShortcutId.playPause,
                                ),
                                icon: Icon(
                                  session.isPlaying
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                ),
                              ),
                              IconButton(
                                key: const Key('workbench-frame-forward'),
                                tooltip: workbenchTr(context, 'wb.frameForward'),
                                constraints: const BoxConstraints(
                                  minWidth: EditingBayTokens.minTouch,
                                  minHeight: EditingBayTokens.minTouch,
                                ),
                                onPressed: () => session.handleShortcut(
                                  DesktopShortcutId.frameForward,
                                ),
                                icon: const Icon(Icons.skip_next),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  _timecode(session.playheadUs),
                                  key: const Key('workbench-timecode'),
                                  style: (Theme.of(context)
                                              .textTheme
                                              .titleSmall ??
                                          const TextStyle(fontSize: 14))
                                      .copyWith(
                                        color: palette.textPrimaryColor,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                              TextButton(
                                key: const Key('workbench-mark-in'),
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(
                                    EditingBayTokens.minTouch,
                                    EditingBayTokens.minTouch,
                                  ),
                                ),
                                onPressed: () => session.handleShortcut(
                                  DesktopShortcutId.markIn,
                                ),
                                child: Text(workbenchTr(context, 'wb.markIn', {'value': '${session.inPointUs ?? '—'}'})),
                              ),
                              TextButton(
                                key: const Key('workbench-mark-out'),
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(
                                    EditingBayTokens.minTouch,
                                    EditingBayTokens.minTouch,
                                  ),
                                ),
                                onPressed: () => session.handleShortcut(
                                  DesktopShortcutId.markOut,
                                ),
                                child: Text(workbenchTr(context, 'wb.markOut', {'value': '${session.outPointUs ?? '—'}'})),
                              ),
                              OutlinedButton(
                                key: const Key('slip'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(
                                    EditingBayTokens.minTouch,
                                    EditingBayTokens.minTouch,
                                  ),
                                ),
                                onPressed: () => session.slipSelected(),
                                child: const Text('Slip'),
                              ),
                              OutlinedButton(
                                key: const Key('slide'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(
                                    EditingBayTokens.minTouch,
                                    EditingBayTokens.minTouch,
                                  ),
                                ),
                                onPressed: () => session.slideSelected(),
                                child: const Text('Slide'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}


class _RightRailHost extends StatelessWidget {
  const _RightRailHost({
    required this.session,
    required this.controllers,
    required this.profile,
    this.fileLutCubeTextPicker,
    this.interchangeFileSaver,
    this.interchangeFileOpener,
  });

  final DesktopWorkbenchSession session;
  final ShellPanelControllers controllers;
  final StudioPlatformUxProfile profile;
  final FileLutCubeTextPicker? fileLutCubeTextPicker;
  final InterchangeFileSaver? interchangeFileSaver;
  final InterchangeFileOpener? interchangeFileOpener;

  @override
  Widget build(BuildContext context) {
    switch (session.rightRail) {
      case WorkbenchRightRailKind.export:
        return ProfessionalExportRail(
          controller: session.professional,
          onChanged: session.refreshUi,
          onClose: session.closeRightRail,
          onOpenDelivery: session.openDeliveryCheckRail,
          includeDeliveryHost: session.exportRailShowDeliveryHost,
        );
      case WorkbenchRightRailKind.delivery:
        return ProfessionalDeliveryCheckPanel(
          controller: session.professional,
          onClose: session.closeRightRail,
          onBackToExport: () => session.openExportRail(),
        );
      case WorkbenchRightRailKind.smartCaptions:
        final palette = EditingBayPalette.of(context);
        return Material(
          key: const Key('shell-smart-captions-rail'),
          color: palette.surfaceColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            workbenchTr(context, 'entry.toolCaptions'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            workbenchTr(context, 'wb.captionDescription'),
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('shell-smart-captions-rail-close'),
                      tooltip: workbenchTr(context, 'wb.closeCaptions'),
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: session.closeRightRail,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: session.professional.isNestedEditorActive
                    ? NestedInspectorRedirectNotice(
                        session: session,
                        profile: profile,
                      )
                    : ProfessionalInspector(
                        controller: session.professional,
                        tab: m68InspectorTabDynamicCaptions,
                        captionDeliveryDiagnostics:
                            controllers.resolveCaptionDeliveryDiagnostics(
                              session,
                            ),
                      ),
              ),
            ],
          ),
        );
      case WorkbenchRightRailKind.interchange:
        return ProfessionalInterchangeRail(
          controller: session.professional,
          onClose: session.closeRightRail,
          interchangeFileSaver: interchangeFileSaver,
          interchangeFileOpener: interchangeFileOpener,
        );
      case WorkbenchRightRailKind.review:
        return ProfessionalReviewRail(
          controller: session.professional,
          onClose: session.closeRightRail,
        );
      case WorkbenchRightRailKind.tools:
        return _DrawerPane(
          session: session,
          controllers: controllers,
          profile: profile,
          fileLutCubeTextPicker: fileLutCubeTextPicker,
        );
    }
  }
}

class _DrawerPane extends StatelessWidget {
  const _DrawerPane({
    required this.session,
    required this.controllers,
    required this.profile,
    this.fileLutCubeTextPicker,
  });

  final DesktopWorkbenchSession session;
  final ShellPanelControllers controllers;
  final StudioPlatformUxProfile profile;
  final FileLutCubeTextPicker? fileLutCubeTextPicker;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tab in m68InspectorDrawerTabs)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ChoiceChip(
                        key: Key('pro-tab-$tab'),
                        label: Text(workbenchInspectorTabLabel(context, tab)),
                        selected:
                            session.professional.inspectorTab ==
                            (tab == m68InspectorTabBasic ? '' : tab),
                        onSelected: (_) => session.professional.selectInspector(
                          tab == m68InspectorTabBasic ? '' : tab,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in workbenchDrawerEntries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ChoiceChip(
                      key: Key('workbench-drawer-tab-${entry.name}'),
                      label: Text(workbenchFeatureTitle(context, entry)),
                      selected: session.drawerTool == entry,
                      onSelected: (_) {
                        session.professional.selectInspector('');
                        session.openDrawer(entry);
                      },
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
            child: session.professional.isNestedEditorActive &&
                    session.professional.inspectorTab.isNotEmpty
                ? NestedInspectorRedirectNotice(
                    session: session,
                    profile: profile,
                  )
                : session.professional.inspectorTab.isNotEmpty
                ? ProfessionalInspector(
                    controller: session.professional,
                    tab: session.professional.inspectorTab,
                    loudnessController: controllers.loudness,
                    closedItemsPlatform:
                        ClosedItemsPlatformX.fromProfile(profile),
                    fileLutCubeTextPicker: fileLutCubeTextPicker,
                    audioDiagnostics: controllers.audioDiagnostics,
                    audioDiagnosticsListenable:
                        controllers.audioDiagnosticsListenable,
                    onResetAudioLiveCapture:
                        controllers.onResetAudioLiveCapture,
                    captionDeliveryDiagnostics:
                        controllers.resolveCaptionDeliveryDiagnostics(session),
                  )
                : session.drawerTool == null
                ? SingleChildScrollView(
                    child: Column(
                      children: [
                        DefaultWorkbenchLivePreview(
                          session: session,
                          controls: true,
                        ),
                        MountedCastPanel(session: session, controls: true),
                      ],
                    ),
                  )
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
    this.audioPeaks = const {},
    this.mediaSources = const {},
    this.filmstripCache,
    this.waveformCache,
    required this.profile,
    required this.layout,
    required this.height,
    this.touchTrimPreviewController,
    this.onCommitTouchTrim,
  });

  final DesktopWorkbenchSession session;
  final Map<String, AudioWaveformPeaks> audioPeaks;
  final Map<String, MediaCacheSource> mediaSources;
  final FilmstripCachePort? filmstripCache;
  final WaveformPeakCachePort? waveformCache;
  final StudioPlatformUxProfile profile;
  final WorkbenchLayoutWidth layout;
  final double height;
  final TouchTrimPreviewController? touchTrimPreviewController;
  final ValueChanged<doc.EditOperation>? onCommitTouchTrim;

  @override
  Widget build(BuildContext context) {
    final showSplitter =
        profile.showDesktopPointerSplitters &&
        layout != WorkbenchLayoutWidth.compact;
    return LayoutBuilder(
      builder: (context, constraints) {
        final chromeMax = (constraints.maxHeight * 0.5).clamp(
          40.0,
          constraints.maxHeight,
        );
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
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: chromeMax),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (session.appliedPrefabs.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          workbenchTr(context, 'wb.timelinePrefabs', {'names': session.appliedPrefabs.map((item) => item.label).join(' · ')}),
                          key: const Key('workbench-timeline-applied'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    PlaybackPerfHudStrip(session: session),
                    SmartPreRenderStatusBar(session: session),
                    BackgroundIdleSchedulerStatusBar(session: session),
                    if (!session.professional.isNestedEditorActive)
                      ProfessionalEditingToolbar(
                        controller: session.professional,
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: WorkbenchLtrMedia(
                key: const Key('workbench-timeline-ltr'),
                child: ListenableBuilder(
                listenable: Listenable.merge([
                  session,
                  session.closedItems,
                ]),
                builder: (context, _) {
                  final platform =
                      ClosedItemsPlatformX.fromProfile(profile);
                  final nested = session.closedItems.nested;
                  if (nested != null) {
                    return NestedTimelineBreadcrumbSurface(
                      state: nested,
                      platform: platform,
                      onReturn: () {
                        session.closedItems.returnToParent();
                        session.bumpClosedItems();
                      },
                    );
                  }
                  if (session.professional.isNestedEditorActive) {
                    return NestedCompoundEditorView(
                      session: session,
                      profile: profile,
                    );
                  }
                  return Column(
                    children: [
                      NestedRootEntryBar(
                        session: session,
                        profile: profile,
                      ),
                      if (session.closedItems.cutTransitionOpen &&
                          session.closedItems.selectedCutId != null)
                        CutPointTransitionPanel(
                          platform: platform,
                          cutId: session.closedItems.selectedCutId!,
                          onClose: () {
                            session.closedItems.closeCutTransition();
                            session.bumpClosedItems();
                          },
                        ),
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ProTimelineEditor(
                                session: session,
                                audioPeaks: audioPeaks,
                                mediaSources: mediaSources,
                                filmstripCache: filmstripCache,
                                waveformCache: waveformCache,
                                touchGestureCoordinator:
                                    touchTrimPreviewController
                                        ?.gestureCoordinator,
                              ),
                            ),
                            if (touchTrimPreviewController != null)
                              Positioned(
                                top: 6,
                                left: 8,
                                right: 8,
                                child: TouchTrimPreviewOverlay(
                                  controller: touchTrimPreviewController!,
                                  onCommitOperation: onCommitTouchTrim,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              ),
            ),
          ],
        );
      },
    );
  }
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
          width: vertical ? double.infinity : 12,
          height: vertical ? 12 : double.infinity,
          child: ColoredBox(
            color: EditingBayPalette.of(context).hairlineColor,
          ),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = (constraints.maxWidth - 24).clamp(240.0, 420.0);
          final cardHeight = (constraints.maxHeight - 24).clamp(220.0, 520.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () =>
                session.handleShortcut(DesktopShortcutId.toggleCheatsheet),
            child: ColoredBox(
              color: EditingBayPalette.of(
                context,
              ).canvasColor.withValues(alpha: 0.72),
              child: Center(
                child: GestureDetector(
                  onTap: () {},
                  child: Material(
                    key: const Key('workbench-cheatsheet'),
                    color: Theme.of(context).colorScheme.surface,
                    child: SizedBox(
                      width: cardWidth,
                      height: cardHeight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    workbenchTr(context, 'wb.shortcuts'),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: const Key('workbench-cheatsheet-close'),
                                  tooltip: workbenchTr(context, 'common.closeShortcuts'),
                                  constraints: const BoxConstraints(
                                    minWidth: EditingBayTokens.minTouch,
                                    minHeight: EditingBayTokens.minTouch,
                                  ),
                                  icon: const Icon(Icons.close),
                                  onPressed: () => session.handleShortcut(
                                    DesktopShortcutId.toggleCheatsheet,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          Expanded(
                            child: ListView(
                              children: [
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
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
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

/// P-030 inline workspace layout manager (strictly in-page, zero modal dialogs).
class _WorkspaceLayoutInlineBar extends StatefulWidget {
  const _WorkspaceLayoutInlineBar({
    required this.layouts,
    required this.compactLayout,
    required this.maxHeight,
    required this.onBeforeSave,
    required this.onSelectLayout,
    required this.onResetLayout,
    required this.onToggleLeftCollapsed,
    required this.onToggleRightCollapsed,
    required this.onClose,
  });

  final WorkspaceLayoutController layouts;
  final bool compactLayout;
  final double maxHeight;
  final VoidCallback onBeforeSave;
  final ValueChanged<String> onSelectLayout;
  final VoidCallback onResetLayout;
  final VoidCallback onToggleLeftCollapsed;
  final VoidCallback onToggleRightCollapsed;
  final VoidCallback onClose;

  @override
  State<_WorkspaceLayoutInlineBar> createState() =>
      _WorkspaceLayoutInlineBarState();
}

class _WorkspaceLayoutInlineBarState extends State<_WorkspaceLayoutInlineBar> {
  late final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layouts = widget.layouts;
    final theme = Theme.of(context);
    final all = layouts.allLayouts;
    return Material(
      key: const Key('workbench-layout-inline-bar'),
      color: theme.colorScheme.surfaceContainerHighest,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: widget.maxHeight,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(workbenchTr(context, 'wb.layout')),
                  DropdownButton<String>(
                    key: const Key('workbench-layout-dropdown'),
                    value: layouts.activeLayoutId,
                    isDense: true,
                    items: [
                      for (final SavedWorkspaceLayout item in all)
                        DropdownMenuItem<String>(
                          key: Key('workbench-layout-option-${item.id}'),
                          value: item.id,
                          child: Text(
                            item.isBuiltIn ? workbenchTr(context, 'layout.builtin', {'name': item.name}) : item.name,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) widget.onSelectLayout(value);
                    },
                  ),
                  SizedBox(
                    width: widget.compactLayout ? 136 : 168,
                    child: TextField(
                      key: const Key('workbench-layout-name-input'),
                      controller: _nameController,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: workbenchTr(context, 'layout.nameHint'),
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('workbench-layout-save'),
                    onPressed: () {
                      widget.onBeforeSave();
                      final ok = layouts.saveCurrentLayout(
                        _nameController.text,
                      );
                      if (ok) _nameController.clear();
                    },
                    child: Text(workbenchTr(context, 'layout.save')),
                  ),
                  OutlinedButton(
                    key: const Key('workbench-layout-delete'),
                    onPressed: layouts.isActiveBuiltIn
                        ? null
                        : () => layouts.deleteLayout(layouts.activeLayoutId),
                    child: Text(workbenchTr(context, 'layout.delete')),
                  ),
                  TextButton(
                    key: const Key('workbench-layout-reset'),
                    onPressed: widget.onResetLayout,
                    child: Text(workbenchTr(context, 'layout.reset')),
                  ),
                  TextButton(
                    key: const Key('workbench-layout-toggle-left'),
                    onPressed: widget.onToggleLeftCollapsed,
                    child: Text(layouts.leftCollapsed ? workbenchTr(context, 'layout.expandLeft') : workbenchTr(context, 'layout.collapseLeft')),
                  ),
                  TextButton(
                    key: const Key('workbench-layout-toggle-right'),
                    onPressed: widget.onToggleRightCollapsed,
                    child: Text(layouts.rightCollapsed ? workbenchTr(context, 'layout.expandRight') : workbenchTr(context, 'layout.collapseRight')),
                  ),
                  IconButton(
                    key: const Key('workbench-layout-bar-close'),
                    tooltip: workbenchTr(context, 'layout.close'),
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              if (layouts.pendingOverwriteName != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        workbenchTr(context, 'layout.overwriteAsk', {'name': '${layouts.pendingOverwriteName}'}),
                        key: const Key('workbench-layout-overwrite-prompt'),
                      ),
                      OutlinedButton(
                        key: const Key('workbench-layout-overwrite-confirm'),
                        onPressed: () {
                          final target = layouts.pendingOverwriteName!;
                          widget.onBeforeSave();
                          if (layouts.saveCurrentLayout(
                            target,
                            allowOverwrite: true,
                          )) {
                            _nameController.clear();
                          }
                        },
                        child: Text(workbenchTr(context, 'layout.overwrite')),
                      ),
                      TextButton(
                        key: const Key('workbench-layout-overwrite-cancel'),
                        onPressed: layouts.cancelPendingOverwrite,
                        child: Text(workbenchTr(context, 'common.cancel')),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  layouts.storageNotice,
                  key: const Key('workbench-layout-storage-notice'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (layouts.statusMessage != null &&
                  layouts.statusMessage != layouts.storageNotice)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    layouts.statusMessage!,
                    key: const Key('workbench-layout-status'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
