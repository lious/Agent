/// Product entry: creation hub ↔ four-zone workbench. Web-safe, no dart:io.
/// This does not rewrite FoundationApp or WebStudioApp constructors.
library;

import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'professional_workbench_controller.dart';
import 'professional_nle_adapter.dart';
import 'professional_keymaps.dart';
import 'professional_workbench_panels.dart';
import 'media_bin_panel.dart';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;

import 'dart:async';

import 'creation_drafts_storage.dart';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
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
    this.storage,
    this.storageLabel,
    this.mediaSources = const {},
    this.filmstripCache,
    this.professionalPcmLoader,
    this.renderExecutor,
    this.renderOutputDirectory,
    this.renderPayloadExists,
    this.asrTranscriber,
    this.visionTracker,
    this.portraitMatter,
    this.voiceEnhancer,
    this.sceneCutDetector,
    this.captionTranslator,
    this.waveformCache,
    this.mediaProbe,
    this.proxyGenerator,
    this.mediaExists,
    this.proxyTranscoder,
    this.preRenderExecutor,
    this.packTransferDelegate,
    this.programCompositor,
    this.programAudioEvaluator,
    this.programAudioScratchDirectory,
    this.liveProgramDocument,
    this.onComposeLiveDocumentBound,
    this.onPreviewAssetUriResolverBound,
    this.onWorkbenchSessionBound,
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
  final CreationDraftsStorage? storage;
  final String? storageLabel;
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
  final MediaProbe? mediaProbe;
  final ProxyGeneratorPort? proxyGenerator;
  final Future<bool> Function(String)? mediaExists;
  final ProxyTranscoderPort? proxyTranscoder;
  final PreRenderExecutorPort? preRenderExecutor;
  final ModelPackTransferDelegate? packTransferDelegate;

  /// Optional S1 program compositor (native frame source required for pixels).
  final doc.S1ProgramCompositor? programCompositor;

  /// Shared prepareAudio / Pulse evaluator for monitor + S1 (optional).
  final doc.ProductShellProgramAudioEvaluator? programAudioEvaluator;

  /// Scratch dir for prepareAudio mix.f32 (host path string; no dart:io here).
  final String? programAudioScratchDirectory;

  /// Optional live ProjectDocument. Ignored for S1 compose sampling — the shell
  /// always binds the workbench session timeline (nleDocument). Kept for API
  /// compatibility with older call sites that passed StudioWorkspace.current.
  final doc.ProjectDocument Function()? liveProgramDocument;

  /// Product native frame source rebind: shell installs workbench nleDocument.
  final void Function(doc.ProjectDocument Function() getter)?
      onComposeLiveDocumentBound;

  /// Bind a side-channel resolver from workbench media-bin original URIs.
  /// Picture sampling uses it; it is not persisted as externalLocator.
  final void Function(String? Function(String assetId) resolver)?
      onPreviewAssetUriResolverBound;

  /// Host can attach a dart:io dimension probe to the workbench session.
  final void Function(DesktopWorkbenchSession session)? onWorkbenchSessionBound;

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
  bool _syncing = false;
  bool _loading = false;
  bool _storageBlocked = false;
  String saveStatus = '尚未保存';
  Future<void> _writes = Future.value();

  Future<void> _load() async {
    try {
      final raw = await widget.storage!.read();
      if (!mounted) return;
      final result = CreationDraftsCodec.decode(raw);
      _syncing = true;
      if (raw != null && result.warning == null) drafts.restore(result.drafts);
      _storageBlocked = result.warning != null;
      saveStatus = result.warning ?? '草稿已恢复';
    } catch (_) {
      _storageBlocked = true;
      saveStatus = '存储不可用；当前仅保存在内存';
    } finally {
      _syncing = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  void _save() {
    if (_syncing || _loading) return;
    _syncing = true;
    final id = session.boundDraftId;
    if (id != null && route == StudioDesktopRoute.workbench) {
      drafts.saveProject(id, session.toProjectJson());
    }
    _syncing = false;
    if (widget.storage == null || _storageBlocked) return;
    final json = CreationDraftsCodec.encode(drafts.drafts);
    _writes = _writes.then((_) async {
      try {
        await widget.storage!.write(json);
        if (mounted) setState(() => saveStatus = '草稿已保存');
      } catch (_) {
        if (mounted) setState(() => saveStatus = '保存失败；编辑仍在内存');
      }
    });
  }


  /// Minimal product write entry: write cubeText into nleDocument.effects.
  /// Visual controls are left for art-direction review; tests call this API.
  void applyWorkbenchSequenceFileLut(String cubeText) {
    session.professional.applySequenceFileLut(cubeText);
    setState(() {});
  }

  void applyWorkbenchSequenceFileLutPreset(String presetId) {
    final lut = switch (presetId) {
      'identity' => color.CubeLut3D.identity(),
      'warm_vintage_fade' => color.CubeLut3D.warmVintageFade(),
      _ => color.CubeLut3D.tealOrangeCinematic(),
    };
    applyWorkbenchSequenceFileLut(lut.toCubeString());
  }

  void removeWorkbenchSequenceFileLut([String? effectId]) {
    session.professional.removeSequenceFileLut(effectId);
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _ownedDrafts = widget.drafts == null;
    _ownedSession = widget.session == null;
    drafts = widget.drafts ?? CreationDraftsController();
    session = widget.session ?? DesktopWorkbenchSession();
    if (widget.programCompositor != null) {
      session.professional.programCompositor = widget.programCompositor;
    }
    if (widget.programAudioEvaluator != null) {
      session.professional.programAudioEvaluator = widget.programAudioEvaluator;
    }
    if (widget.programAudioScratchDirectory != null) {
      session.professional.programAudioScratchDirectory =
          widget.programAudioScratchDirectory;
    }
    // Always sample the workbench timeline for monitor/export freeze — never
    // keep a separate StudioWorkspace.current / openDemo as the compose doc.
    doc.ProjectDocument workbenchDoc() => session.professional.nleDocument;
    session.professional.workbenchProgramDocument = workbenchDoc;
    session.professional.liveProgramDocument = workbenchDoc;
    widget.onComposeLiveDocumentBound?.call(workbenchDoc);
    widget.onPreviewAssetUriResolverBound?.call((assetId) {
      final rawId =
          assetId.startsWith('asset-') ? assetId.substring(6) : assetId;
      for (final entry in session.media) {
        if (entry.id == assetId ||
            entry.id == rawId ||
            entry.source.assetId == assetId ||
            entry.source.assetId == rawId) {
          return entry.source.uri;
        }
      }
      return null;
    });
    if (widget.proxyTranscoder != null) {
      session.proxyTranscoder = widget.proxyTranscoder!;
    }
    widget.onWorkbenchSessionBound?.call(session);
    final proxyOut = widget.renderOutputDirectory;
    if (proxyOut != null &&
        proxyOut.isNotEmpty &&
        session.demoProxyOutputDir.isEmpty) {
      session.demoProxyOutputDir = proxyOut;
    }
    if (widget.preRenderExecutor != null) {
      session.preRenderExecutor = widget.preRenderExecutor!;
    }
    controllers = ShellPanelControllers(
      packTransferDelegate: widget.packTransferDelegate,
    );
    prefabLoader = widget.prefabLoader ?? PrefabAssetLoader();
    prefabRegistry = widget.prefabRegistry;
    route = widget.initialRoute;
    drafts.addListener(_onChange);
    session.addListener(_onChange);
    if (widget.storage != null) {
      _loading = true;
      unawaited(_load());
    }
  }

  void _onChange() {
    if (_syncing) return;
    _save();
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
    _save();
    drafts.close();
    session.closeSettings();
    session.cheatsheetOpen = false;
    setState(() => route = StudioDesktopRoute.hub);
  }

  void openWorkbench(CreationDraft draft) {
    _save();
    _syncing = true;
    drafts.open(draft.id);
    session.bindDraft(
      draftId: draft.id,
      prefabId: draft.prefabId,
      prefabLabel: draft.prefabLabel,
    );
    if (draft.project.isNotEmpty &&
        !session.restoreProjectJson(draft.project)) {
      saveStatus = '工程快照损坏；已回退内存工程';
    }
    _syncing = false;
    setState(() => route = StudioDesktopRoute.workbench);
  }

  void useTemplate(PrefabAsset asset) {
    final draft = drafts.create(
      kind: CreationDraftKind.template,
      title: asset.label,
      prefabId: asset.type == 'playCover' ? asset.id : null,
      prefabLabel: asset.label,
    );
    openWorkbench(draft);
    if (asset.type != 'playCover') {
      session.applyPrefab(
        assetId: asset.id,
        label: asset.label,
        type: asset.type,
      );
    }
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
    final action = professionalKeyAction(
      session.professional,
      event,
      profile.interactionPlatform,
      textFieldFocused: isTextEditingFocus(),
    );
    if (action != null) {
      if (action == 'openRenderQueue') {
        showProfessionalQueue(context, session.professional);
        return KeyEventResult.handled;
      }
      final shortcut = professionalShortcut(action);
      if (shortcut != null) {
        session.handleShortcut(shortcut);
      } else {
        session.professionalStatus('快捷键 $action 尚未接入执行器');
      }
      return KeyEventResult.handled;
    }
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

  void onPointerSignal(
    PointerSignalEvent event,
    StudioPlatformUxProfile profile,
  ) {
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
          Widget bin() => MediaBinPanel(
            session: session,
            probe: widget.mediaProbe,
            generator: widget.proxyGenerator,
            exists: widget.mediaExists,
            onInsert: () =>
                setState(() => route = StudioDesktopRoute.workbench),
          );
          final toolbar = MediaProxyToolbar(
            session: session,
            onOpen: () {
              if (drafts.openDraft == null) {
                handleHubAction(StudioFeatureEntry.newVideoProject);
              }
              showDialog<void>(
                context: context,
                builder: (context) => Dialog(
                  child: SizedBox(width: 600, height: 500, child: bin()),
                ),
              );
            },
          );
          final body = route == StudioDesktopRoute.workbench
              ? DesktopWorkbenchShell(
                  session: session,
                  drafts: drafts,
                  profile: profile,
                  controllers: controllers,
                  onBackToHub: openHub,
                  onOpenSettings: openSettings,
                  widthOverride: width,
                  mediaSources: {
                    ...widget.mediaSources,
                    ...session.mediaSources,
                  },
                  mediaBin: bin(),
                  mediaToolbar: toolbar,
                  filmstripCache: widget.filmstripCache,
                  professionalPcmLoader: widget.professionalPcmLoader,
                  renderExecutor: widget.renderExecutor,
                  asrTranscriber: widget.asrTranscriber,
                  visionTracker: widget.visionTracker,
                  portraitMatter: widget.portraitMatter,
                  voiceEnhancer: widget.voiceEnhancer,
                  sceneCutDetector: widget.sceneCutDetector,
                  captionTranslator: widget.captionTranslator,
                  renderOutputDirectory: widget.renderOutputDirectory,
                  renderPayloadExists: widget.renderPayloadExists,
                  waveformCache: widget.waveformCache,
                  prefabLoader: prefabLoader,
                  prefabRegistry: prefabRegistry,
                  programCompositor: widget.programCompositor,
                  programAudioEvaluator: widget.programAudioEvaluator,
                  programAudioScratchDirectory:
                      widget.programAudioScratchDirectory,
                )
              : CreationHubScreen(
                  mediaToolbar: toolbar,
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
                    professional: session.professional,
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
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          children: [
                            Text(
                              saveStatus,
                              key: const Key('draft-save-status'),
                            ),
                            Expanded(child: stack),
                          ],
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
