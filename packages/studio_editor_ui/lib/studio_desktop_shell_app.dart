/// Product entry: creation hub ↔ four-zone workbench. Web-safe, no dart:io.
/// This does not rewrite FoundationApp or WebStudioApp constructors.
library;

import 'package:studio_editor_ui/workbench_shell_speedcurve_ai_preview_4panels_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:flutter/foundation.dart';

import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'os_clipboard.dart';
import 'professional_workbench_controller.dart';
import 'professional_nle_adapter.dart';
import 'professional_keymaps.dart';
import 'media_bin_panel.dart';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;

import 'dart:async';

import 'dart:convert';
import 'creation_drafts_storage.dart';
import 'draft_json_encoder.dart';
import 'draft_save_scheduler.dart';
import 'draft_save_status_pill.dart';
import 'offline_media_relink_panel.dart';
import 'cross_device_project_handoff_panel.dart';
import 'streaming_archive_panel.dart';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/agent_harness.dart';
import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'package:studio_editor_ui/local_ai_task_persistence.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_destination_wiring.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/collab_peer_sync_bridge.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart'
    show WorkspaceLayoutController, WorkspaceLayoutStoragePort;
import 'package:studio_editor_ui/web_responsive_status_banner.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';
import 'package:studio_voice/voice_clone_surface.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_voice/voice_consent.dart';

export 'settings_capability_center.dart';

enum StudioDesktopRoute {
  hub,
  workbench,
  agent,
  sceneWorkflow,
  castPlay,
  murderPlay,
  characters,
  preview3dTool,
  playPresentation,
}

class StudioDesktopShellApp extends StatefulWidget {
  const StudioDesktopShellApp({
    super.key,
    this.kindOverride,
    this.interactionOverride,
    this.profileOverride,
    this.drafts,
    this.session,
    this.themeController,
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
    this.collectMedia,
    this.recoveryStore,
    this.webMediaByteStore,
    this.proxyGenerator,
    this.mediaExists,
    this.projectRootForDraft,
    this.listDirectoryFiles,
    this.archivePort,
    this.defaultArchivePath,
    this.defaultUnpackDirectory,
    this.onArchiveUnpacked,
    this.adoptUnpackedArchive,
    this.onRequestAppendVideoAsset,
    this.onRequestAttachPreviewProxies,
    this.saveClock,
    this.findAssetByHash,
    this.proxyTranscoder,
    this.preRenderExecutor,
    this.osClipboardAdapter,
    this.packTransferDelegate,
    this.nativePeerPanel,
    this.pairingIsWeb = false,
    this.loadPlaySession,
    this.savePlaySession,
    this.projectPort,
    this.bindCollabSession,
    this.collabPersisted = false,
    this.peerSyncBridge,
    this.programCompositor,
    this.programAudioEvaluator,
    this.programAudioScratchDirectory,
    this.liveProgramDocument,
    this.onComposeLiveDocumentBound,
    this.onPreviewAssetUriResolverBound,
    this.onWorkbenchSessionBound,
    this.voiceCloneSurface,
    this.fileLutCubeTextPicker,
    this.interchangeFileSaver,
    this.interchangeFileOpener,
    this.renderQueueStorage,
    this.workspaceLayoutStorage,
    this.workspaceLayouts,
    this.computeSchedule,
    this.touchTrimPreviewController,
    this.onCommitTouchTrim,
    this.computeCoordinator,
    this.computeScheduleTrigger,
    this.computeLiveEvents,
    this.audioDiagnostics,
    this.audioDiagnosticsListenable,
    this.onResetAudioLiveCapture,
    this.captionDeliveryDiagnostics,
    this.captionDeliveryDiagnosticsResolver,
    this.crossDeviceDiagnostics,
    this.crossDeviceLiveBundleListenable,
    this.onResetCrossDeviceLiveTelemetry,
    this.computeTelemetry,
    this.computeTelemetryEvents,
    this.saveDebounceIdle = const Duration(seconds: 1),
    this.saveDebounceMax = const Duration(seconds: 10),
    this.useBackgroundJsonEncode = true,
  });

  final StudioPlatformUxKind? kindOverride;
  final DesktopInteractionPlatform? interactionOverride;
  final StudioPlatformUxProfile? profileOverride;
  final CreationDraftsController? drafts;
  final DesktopWorkbenchSession? session;
  final EditingBayThemeController? themeController;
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
  final MediaCollector? collectMedia;
  final AutosaveRecoveryStorePort? recoveryStore;
  final WebMediaByteStoragePort? webMediaByteStore;
  final ProxyGeneratorPort? proxyGenerator;
  final Future<bool> Function(String)? mediaExists;
  final String Function(String draftId)? projectRootForDraft;

  /// Host directory lister used by the media bin 批量同目录重链.
  final DirectoryFileLister? listDirectoryFiles;

  /// Host real streaming archive service used by the media bin archive panel.
  final WorkbenchArchivePort? archivePort;
  final String? defaultArchivePath;
  final String? defaultUnpackDirectory;
  final void Function(WorkbenchArchiveUiOutcome outcome)? onArchiveUnpacked;
  final UnpackedArchiveAdopter? adoptUnpackedArchive;
  final AppendVideoAssetCallback? onRequestAppendVideoAsset;
  final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;

  /// Clock for the last-saved time shown in the save status strip.
  final DateTime Function()? saveClock;
  final String? Function(String sourceHash, String directory)? findAssetByHash;
  final Duration saveDebounceIdle;
  final Duration saveDebounceMax;
  final bool useBackgroundJsonEncode;
  final ProxyTranscoderPort? proxyTranscoder;
  final PreRenderExecutorPort? preRenderExecutor;
  final StudioOsClipboardAdapter? osClipboardAdapter;
  final ModelPackTransferDelegate? packTransferDelegate;
  /// Native builds inject existing PeerPanel; Web leaves null and sets pairingIsWeb.
  final Widget? nativePeerPanel;
  final bool pairingIsWeb;
  final PlaySessionLoad? loadPlaySession;
  final PlaySessionSave? savePlaySession;
  /// Initial workspace/browser project port. When null, hub may use a test
  /// MemoryProjectCommandPort fixture only until [bindCollabSession] runs.
  final ProjectCommandPort? projectPort;
  /// Required for production shells: bind collab to the durable project for
  /// the open draft (WorkspaceProjectCommandPort / BrowserProjectCommandPort).
  final CollabSessionBinder? bindCollabSession;
  final bool collabPersisted;
  final CollabPeerSyncBridge? peerSyncBridge;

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
  final VoiceCloneSurface? voiceCloneSurface;
  final FileLutCubeTextPicker? fileLutCubeTextPicker;
  final InterchangeFileSaver? interchangeFileSaver;
  final InterchangeFileOpener? interchangeFileOpener;
  final RenderQueueStoragePort? renderQueueStorage;
  final WorkspaceLayoutStoragePort? workspaceLayoutStorage;
  final WorkspaceLayoutController? workspaceLayouts;
  final ComputeSessionScheduleSnapshot? computeSchedule;
  final TouchTrimPreviewController? touchTrimPreviewController;
  final ValueChanged<doc.EditOperation>? onCommitTouchTrim;
  final peer_compute.ComputeSessionCoordinator? computeCoordinator;
  final Listenable? computeScheduleTrigger;
  final AudioDiagnosticsBundleData? audioDiagnostics;
  final ValueListenable<AudioDiagnosticsBundleData?>?
      audioDiagnosticsListenable;
  final VoidCallback? onResetAudioLiveCapture;
  final CaptionDeliveryDiagnosticsData? captionDeliveryDiagnostics;
  final CaptionDeliveryDiagnosticsResolver? captionDeliveryDiagnosticsResolver;
  final CrossDeviceDiagnosticsData? crossDeviceDiagnostics;
  final ValueListenable<CrossDeviceDispatchLiveBundle?>?
      crossDeviceLiveBundleListenable;
  final VoidCallback? onResetCrossDeviceLiveTelemetry;
  final ComputeSessionTelemetryInputs? computeTelemetry;
  final Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents;
  final Stream<Map<String, Object?>>? computeLiveEvents;

  @override
  State<StudioDesktopShellApp> createState() => StudioDesktopShellAppState();
}

class StudioDesktopShellAppState extends State<StudioDesktopShellApp>
    with WidgetsBindingObserver {
  late final CreationDraftsController drafts;
  late final DesktopWorkbenchSession session;
  late final VoiceCloneSurface voiceCloneSurface;
  late final AgentHarness agentHarness;
  int _agentPlanSeq = 0;
  late final ShellPanelControllers controllers;
  peer_compute.ComputeSessionCoordinator get computeCoordinator =>
      controllers.computeCoordinator;
  void refreshComputeSchedule({String? customFallbackReason}) =>
      controllers.refreshComputeSchedule(
        customFallbackReason: customFallbackReason,
      );
  PlayPresentationController? playHost;
  late final PrefabAssetLoader prefabLoader;
  PrefabRegistry? prefabRegistry;
  late final bool _ownedDrafts;
  late final bool _ownedSession;
  late final bool _ownedTouchTrimController;
  TimelineTouchGestureCoordinator? _ownedTouchGestureCoordinator;
  late final TouchTrimPreviewController touchTrimPreviewController;
  late StudioDesktopRoute route;
  StudioFeatureEntry? hubEntry;
  final _router = const DesktopKeyRouter();
  final _pointer = const DesktopPointerRouter();
  final _focus = FocusNode();
  bool _syncing = false;
  bool _loading = false;
  bool _storageBlocked = false;
  M67ShellSaveStatusKind _saveStatusKind = M67ShellSaveStatusKind.unsaved;
  String? _saveStatusCustomNotice;

  StudioUiLocale get _activeLocale =>
      mounted ? m67LocaleOf(context) : StudioUiLocale.zhHans;

  String get saveStatus => m67ShellSaveStatus(
        _activeLocale,
        _saveStatusKind,
        customNotice: _saveStatusCustomNotice,
      );

  void _setSaveStatusKind(M67ShellSaveStatusKind kind, {String? notice}) {
    _saveStatusKind = kind;
    _saveStatusCustomNotice = notice;
  }
  DraftSavePillState savePillState = DraftSavePillState.idle;
  DateTime? lastSavedAt;
  final Map<String, Map<String, dynamic>> legacyDraftBackups = <String, Map<String, dynamic>>{};
  late final DraftSaveScheduler _saveScheduler;

  Future<void> _load() async {
    try {
      final raw = await widget.storage!.read();
      if (!mounted) return;
      final result = CreationDraftsCodec.decode(raw);
      _syncing = true;
      if (raw != null && result.warning == null) drafts.restore(result.drafts);
      _storageBlocked = result.warning != null;
      if (result.warning != null) {
        _setSaveStatusKind(M67ShellSaveStatusKind.customNotice, notice: result.warning);
      } else {
        _setSaveStatusKind(M67ShellSaveStatusKind.restored);
      }
    } catch (_) {
      _storageBlocked = true;
      _setSaveStatusKind(M67ShellSaveStatusKind.memoryOnly);
    } finally {
      _syncing = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  DraftSaveSnapshot? _buildCommittedSaveSnapshot() {
    if (_syncing || _loading) return null;
    if (session.hasUncommittedEditSession ||
        touchTrimPreviewController.snapshot.isPreviewing) {
      return null;
    }
    _syncing = true;
    final id = session.boundDraftId;
    Map<String, dynamic>? committedJson;
    try {
      if (id != null && route == StudioDesktopRoute.workbench) {
        committedJson = session.toCommittedProjectJson();
        drafts.saveProject(id, committedJson);
        final root = session.projectRoot;
        if (root != null && root.isNotEmpty) {
          unawaited(session.professional.migrateRenderQueueToSavedProject(root));
        }
      }
    } finally {
      _syncing = false;
    }

    final envelope = <String, dynamic>{
      'schema': 1,
      'drafts': [
        for (final d in drafts.drafts)
          {
            'id': d.id,
            'title': d.title,
            'kind': d.kind.name,
            'updatedAt': d.updatedAt.toUtc().toIso8601String(),
            'prefabId': d.prefabId,
            'prefabLabel': d.prefabLabel,
            'project': d.project,
          },
      ],
    };
    final fingerprintDrafts = [
      for (final d in drafts.drafts)
        {
          'id': d.id,
          'title': d.title,
          'kind': d.kind.name,
          'prefabId': d.prefabId,
          'prefabLabel': d.prefabLabel,
          'project': computeCommittedProjectFingerprint(d.project),
        },
    ];
    return DraftSaveSnapshot(
      fingerprint: jsonEncode(fingerprintDrafts),
      payload: envelope,
      committedDraftId: id,
      committedDraftProjectJson: committedJson,
      draftCount: drafts.drafts.length,
    );
  }

  /// Explicitly flushes any pending debounced draft save immediately.
  Future<void> flushSave() => _saveScheduler.flush();

  DraftSaveScheduler get saveScheduler => _saveScheduler;

  void _save() {
    if (_syncing || _loading) return;
    _saveScheduler.markChanged();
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
    _ownedTouchTrimController = widget.touchTrimPreviewController == null;
    if (_ownedTouchTrimController) {
      final gesture = TimelineTouchGestureCoordinator();
      _ownedTouchGestureCoordinator = gesture;
      touchTrimPreviewController = TouchTrimPreviewController(
        gestureCoordinator: gesture,
      );
    } else {
      touchTrimPreviewController = widget.touchTrimPreviewController!;
    }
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
    if (widget.osClipboardAdapter != null) {
      session.osClipboardAdapter = widget.osClipboardAdapter!;
    }
    session.professional.renderQueueStorage = widget.renderQueueStorage;
    session.professional.isWebHost = widget.pairingIsWeb;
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
    agentHarness = createWorkbenchAgentHarness(
      port: widget.projectPort != null
          ? CommandPortTimelineEditPort(
              widget.projectPort!,
              isPanelSessionActive: () => session.hasActivePanelSession,
            )
          : WorkbenchTimelineEditPort(session),
      viewStateProvider: () => TimelineViewState(
        playhead: Q(BigInt.from(session.playheadUs), BigInt.from(1000000)),
        selectedClipIds: [for (final c in session.selected) c.id],
      ),
    );
    voiceCloneSurface =
        widget.voiceCloneSurface ??
        VoiceCloneSurface(
          ledger: VoiceConsentLedger(),
          voiceProfileId: 'profile-local-user',
          subjectPersonId: 'subject-local-user',
          consentId: 'consent-local-user',
          runtimeAvailable: false,
          v015Passed: false,
        );
    controllers = ShellPanelControllers(
      packTransferDelegate: widget.packTransferDelegate,
      workbenchSession: session,
      nativePeerPanel: widget.nativePeerPanel,
      pairingIsWeb: widget.pairingIsWeb,
      computeSchedule: widget.computeSchedule,
      computeCoordinator: widget.computeCoordinator,
      computeScheduleTrigger: widget.computeScheduleTrigger,
      computeLiveEvents: widget.computeLiveEvents,
      projectPort: widget.projectPort,
      collabPersisted: widget.collabPersisted,
      voiceConsentLedger: voiceCloneSurface.ledger,
      voiceProfileId: voiceCloneSurface.voiceProfileId,
      audioDiagnostics: widget.audioDiagnostics,
      audioDiagnosticsListenable: widget.audioDiagnosticsListenable,
      onResetAudioLiveCapture: widget.onResetAudioLiveCapture,
      captionDeliveryDiagnostics: widget.captionDeliveryDiagnostics,
      captionDeliveryDiagnosticsResolver:
          widget.captionDeliveryDiagnosticsResolver,
      crossDeviceDiagnostics: widget.crossDeviceDiagnostics,
      crossDeviceLiveBundleListenable: widget.crossDeviceLiveBundleListenable,
      onResetCrossDeviceLiveTelemetry: widget.onResetCrossDeviceLiveTelemetry,
      computeTelemetry: widget.computeTelemetry,
      computeTelemetryEvents: widget.computeTelemetryEvents,
      handoffMediaProbe: widget.mediaProbe,
      handoffListDirectoryFiles: widget.listDirectoryFiles,
      handoffArchivePort: widget.archivePort,
      handoffDefaultArchivePath: widget.defaultArchivePath,
      handoffDefaultUnpackDirectory: widget.defaultUnpackDirectory,
      onHandoffArchiveUnpacked: widget.onArchiveUnpacked,
      handoffAdoptUnpackedArchive: widget.adoptUnpackedArchive,
    );
    session.mediaCollector = widget.collectMedia;
    session.webLogicalRelativePaths = widget.pairingIsWeb;
    prefabLoader = widget.prefabLoader ?? PrefabAssetLoader();
    prefabRegistry = widget.prefabRegistry;
    route = widget.initialRoute;
    _saveScheduler = DraftSaveScheduler(
      idle: widget.saveDebounceIdle,
      maximum: widget.saveDebounceMax,
      snapshotDocument: _buildCommittedSaveSnapshot,
      encodePayload: (payload) async {
        final map = payload as Map<String, dynamic>;
        if (widget.useBackgroundJsonEncode) {
          return encodeDraftsJsonAsync(map);
        }
        return jsonEncode(map);
      },
      writeEncoded: (json) async {
        if (widget.storage == null || _storageBlocked) {
          throw DraftStorageUnavailableException(
            m67ShellSaveStatus(_activeLocale, M67ShellSaveStatusKind.memoryOnly),
          );
        }
        await widget.storage!.write(json);
      },
      onWriteSucceeded: (snap, _) async {
        final draftId = snap.committedDraftId;
        final committed = snap.committedDraftProjectJson;
        if (draftId != null &&
            committed != null &&
            session.boundDraftId == draftId) {
          session.recordAutosaveSnapshot(projectJson: committed);
          final recStore = widget.recoveryStore;
          if (recStore != null) {
            try {
              await recStore.saveRecords(
                draftId: draftId,
                projectRoot: session.projectRoot,
                records: session.autosaveRecords,
              );
            } catch (_) {
              // Do not fail the already-persisted draft write if recovery sidecar fails.
            }
          }
        }
      },
      onStatusChanged: (status, _) {
        if (!mounted) return;
        final nextKind = switch (status) {
          DraftSaveStatus.idle => _saveStatusKind,
          DraftSaveStatus.dirty => M67ShellSaveStatusKind.dirty,
          DraftSaveStatus.saving => M67ShellSaveStatusKind.saving,
          DraftSaveStatus.saved => M67ShellSaveStatusKind.saved,
          DraftSaveStatus.memoryOnly => M67ShellSaveStatusKind.memoryOnly,
          DraftSaveStatus.error => M67ShellSaveStatusKind.saveErrorInMemory,
        };
        final pill = draftSavePillStateFor(status);
        if (status == DraftSaveStatus.saved) {
          lastSavedAt = (widget.saveClock ?? DateTime.now)();
        }
        if (nextKind != _saveStatusKind || pill != savePillState) {
          setState(() {
            _setSaveStatusKind(nextKind);
            if (status != DraftSaveStatus.idle) savePillState = pill;
          });
        }
      },
    );
    drafts.addListener(_onChange);
    session.addListener(_onChange);
    WidgetsBinding.instance.addObserver(this);
    final bridge = widget.peerSyncBridge;
    if (bridge != null) {
      bridge.onRemoteProposal = (proposal) {
        controllers.collab.enqueueRemote(proposal);
      };
      bridge.requestGapCatchUp = () => controllers.collab.pullCatchUpGaps();
      bridge.onConfirmedSyncSeq = (seq) =>
          controllers.collab.noteConfirmedSyncSeq(seq);
      bridge.addListener(_onPeerSyncBridge);
    }
    if (widget.storage != null) {
      _loading = true;
      unawaited(_load());
    }
  }

  void _onPeerSyncBridge() {
    final bridge = widget.peerSyncBridge;
    if (bridge == null) return;
    final hooks = bridge.hooks;
    if (hooks.isLive) {
      controllers.collab.attachPeerSync(
        submit: hooks.submit,
        catchUp: hooks.catchUp,
        fetchById: hooks.fetchById,
        fetchPlayById: hooks.fetchPlayById,
        onPlayEnvelope: widget.peerSyncBridge?.deliverPlayEnvelope,
        pushSubscribed: hooks.pushSubscribed,
      );
    } else {
      controllers.collab.attachPeerSync();
    }
    // Play page may have opened before pairing; attach or fall back now.
    _syncOpenPlayDeliveryFromBridge();
    if (mounted) setState(() {});
  }

  /// Rebind play peer delivery when pairing becomes live or is cleared while
  /// the presentation page is already open.
  void _syncOpenPlayDeliveryFromBridge() {
    final host = playHost;
    final bridge = widget.peerSyncBridge;
    if (host == null || bridge == null) return;
    if (route != StudioDesktopRoute.playPresentation) return;

    // Real mapping only: peer offer deviceId must already exist on the play
    // session. Pairing alone does not invent person/device/grant scopes.
    bridge.scopesForPlayDeviceId = (deviceId) =>
        host.session.scopesForRegisteredDevice(deviceId);

    String? blocked;
    if (widget.pairingIsWeb) {
      blocked = m67ShellWebPeerDeliveryBlocked(_activeLocale);
    } else if (bridge.playDeliveryBlockedReason != null) {
      blocked = bridge.playDeliveryBlockedReason;
    }
    final send = bridge.playSend;
    final hooks = PlayPeerDeliveryHooks(
      sendPlayDeliver: blocked == null ? send : null,
      blockedReason: blocked ??
          (send == null
              ? m67ShellUnpairedLocalSession(_activeLocale)
              : null),
    );
    host.attachPeerDelivery(hooks);
    if (hooks.canDeliver && host.deliveryHost != null) {
      bridge.setPlayDeliverHandler((fingerprint, body) async {
        final delivery = playHost?.deliveryHost;
        if (delivery == null) return null;
        return Map<String, dynamic>.from(
          delivery.handle(Map<String, Object?>.from(body)),
        );
      });
    } else {
      bridge.setPlayDeliverHandler(null);
    }
    // Open presentation can ingest catch-up play envelopes even when send is
    // not attached. This does not claim cross-device send.
    bridge.setPlayEnvelopeListener((envelope) {
      playHost?.ingestPushedEnvelope(envelope);
    });
  }

  void _onChange() {
    if (_syncing) return;
    _save();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(flushSave());
      unawaited(LocalAiTaskPersistenceRegistry.peek(session)?.flush() ?? Future<void>.value());
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    // Foreground return: one catch-up, not a polling loop.
    final catchUp = widget.peerSyncBridge?.requestGapCatchUp;
    if (catchUp == null) return;
    if (controllers.collab.catchUpFromPeer == null) return;
    unawaited(catchUp());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveScheduler.dispose();
    drafts.removeListener(_onChange);
    session.removeListener(_onChange);
    if (_ownedDrafts) drafts.dispose();
    final aiPersist = LocalAiTaskPersistenceRegistry.peek(session);
    if (aiPersist != null) {
      unawaited(aiPersist.detach());
    } else {
      LocalAiBackgroundTaskRegistry.release(session);
    }
    if (_ownedSession) session.dispose();
    if (_ownedTouchTrimController) {
      touchTrimPreviewController.dispose();
      _ownedTouchGestureCoordinator?.dispose();
    }
    playHost?.dispose();
    widget.peerSyncBridge?.removeListener(_onPeerSyncBridge);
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
    if (route == StudioDesktopRoute.workbench &&
        session.hasActivePanelSession) {
      session.professional.requestLeavePanelSession(
        destinationLabel: m67ShellDestinationHome(_activeLocale),
        onLeave: _performOpenHub,
      );
      return;
    }
    _performOpenHub();
  }

  void _performOpenHub() {
    _saveScheduler.markChanged();
    unawaited(_saveScheduler.flush());
    drafts.close();
    session.clearClipboard();
    session.closeSettings();
    session.cheatsheetOpen = false;
    if (touchTrimPreviewController.snapshot.isPreviewing) {
      touchTrimPreviewController.cancelTrimPreview();
    }
playHost = null;
    widget.peerSyncBridge?.setPlayDeliverHandler(null);
    widget.peerSyncBridge?.setPlayEnvelopeListener(null);
    widget.peerSyncBridge?.scopesForPlayDeviceId = null;
    setState(() {
      route = StudioDesktopRoute.hub;
      hubEntry = null;
    });
  }

  Future<void> openWorkbench(CreationDraft draft) async {
    if (route == StudioDesktopRoute.workbench &&
        session.hasActivePanelSession) {
      session.professional.requestLeavePanelSession(
        destinationLabel: m67ShellDestinationSwitchProject(_activeLocale),
        onLeave: () => unawaited(_performOpenWorkbench(draft)),
      );
      return;
    }
    await _performOpenWorkbench(draft);
  }

  Future<void> _performOpenWorkbench(CreationDraft draft) async {
    if (route == StudioDesktopRoute.workbench &&
        session.boundDraftId != null &&
        session.boundDraftId != draft.id) {
      if (_saveScheduler.isDirty || _saveScheduler.isSaving) {
        await _saveScheduler.flush();
      }
      if (widget.storage != null &&
          (_saveScheduler.lastFlushFailed || _storageBlocked)) {
        if (mounted) {
          setState(() {
            _setSaveStatusKind(M67ShellSaveStatusKind.saveFailedStayOnDraft);
            savePillState = DraftSavePillState.error;
          });
        }
        return;
      }
      final aiFlushed = await LocalAiTaskPersistenceRegistry.of(
        session,
      ).flushBeforeDraftSwitch();
      if (!aiFlushed) {
        if (mounted) {
          setState(() {
            _setSaveStatusKind(M67ShellSaveStatusKind.taskSaveFailedStayOnDraft);
            savePillState = DraftSavePillState.error;
          });
        }
        return;
      }
    }
    _syncing = true;
    final previousDraftId = session.boundDraftId;
    drafts.open(draft.id);
    session.bindDraft(
      draftId: draft.id,
      prefabId: draft.prefabId,
      prefabLabel: draft.prefabLabel,
    );
    session.webLogicalRelativePaths = widget.pairingIsWeb;
    session.mediaCollector = widget.collectMedia;
    final upcomingRoot = widget.projectRootForDraft != null
        ? widget.projectRootForDraft!(draft.id)
        : null;
    if (previousDraftId == draft.id && session.projectRoot != upcomingRoot) {
      session.professional.resetRenderQueueForProjectSwitch();
      session.professional.setUnsavedQueueMigrationBlocked(false);
    }
    session.projectRoot = upcomingRoot;
    final recStore = widget.recoveryStore;
    if (recStore != null) {
      final targetId = draft.id;
      final targetRoot = session.projectRoot;
      unawaited(
        recStore.loadRecords(draftId: targetId, projectRoot: targetRoot).then((res) {
          if (!mounted || session.boundDraftId != targetId) return;
          session.restoreAutosaveRecords(
            res.records,
            unavailable: res.unavailable,
            unavailableReason: res.unavailableReason,
          );
          if (mounted) setState(() {});
        }),
      );
    }
    unawaited(
      session.professional.restoreRenderQueue(
        draftId: draft.id,
        projectRoot: session.projectRoot,
      ),
    );
    var projectRestoredOk = true;
    if (draft.project.isNotEmpty) {
      if (!session.restoreProjectJson(
        draft.project,
        findByHash: widget.findAssetByHash,
      )) {
        projectRestoredOk = false;
        _setSaveStatusKind(M67ShellSaveStatusKind.snapshotCorruptFallback);
      } else if (session.lastMigrationReport?.hadLegacyAbsolutePaths == true &&
          !legacyDraftBackups.containsKey(draft.id)) {
        legacyDraftBackups[draft.id] = Map<String, dynamic>.from(draft.project);
      }
    }
    _syncing = false;
    if (projectRestoredOk) {
      unawaited(
        LocalAiBackgroundTaskRegistry.of(
          session,
        ).openDraftForPersistence(draft.id),
      );
    } else {
      LocalAiTaskPersistenceRegistry.of(
        session,
      ).markProjectRestoreFailed(draft.id);
    }
    if (widget.pairingIsWeb && widget.webMediaByteStore != null) {
      final targetId = draft.id;
      // Group A #4: the restore runs as a background task; only apply its
      // notice while the same draft and project generation are still open,
      // and never let a non-cancel failure surface as an unhandled error.
      final startGeneration = session.projectGeneration;
      unawaited(
        session
            .restoreWebMediaBytes(widget.webMediaByteStore!, draftId: targetId)
            .then(
              (report) {
                if (!mounted ||
                    session.boundDraftId != targetId ||
                    session.projectGeneration != startGeneration) {
                  return;
                }
                if (report.notice != null) {
                  setState(() => _setSaveStatusKind(M67ShellSaveStatusKind.customNotice, notice: report.notice!));
                }
              },
              onError: (Object _, StackTrace _) {},
            ),
      );
    }
    setState(() => route = StudioDesktopRoute.workbench);
    _saveScheduler.setBaselineFingerprint(
      _buildCommittedSaveSnapshot()?.fingerprint,
    );
    if (widget.mediaExists != null &&
        (session.media.isNotEmpty || session.captionSidecars.isNotEmpty)) {
      // Group A #4: run offline detection in the background so a paused
      // scheduler or slow disk never blocks collaboration rebind. The
      // detection future completes normally on cancellation; other failures
      // stay recorded in the task center and are swallowed here so they do
      // not surface as unhandled async errors or clobber the save status.
      unawaited(
        session
            .detectOfflineMedia(widget.mediaExists!)
            .then((_) {}, onError: (Object _, StackTrace _) {}),
      );
    }
    await _rebindCollabToOpenDraft(draft);
    if (mounted) setState(() {});
  }

  Future<void> _rebindCollabToOpenDraft(CreationDraft draft) async {
    final bind = widget.bindCollabSession;
    if (bind == null) {
      // Honest refusal: do not mint a MemoryProjectCommandPort and call it done.
      controllers.collab.syncPathLabel =
          m67ShellCollabBindingMissing(_activeLocale);
      controllers.collabPersisted = false;
      controllers.usesMemoryCollabPort = controllers.usesMemoryCollabPort;
      return;
    }
    final binding = await bind(draft);
    controllers.rebindCollab(
      binding.port,
      persisted: binding.ledgerPersisted,
    );
    if (binding.ledger != null) {
      controllers.collab.attachLedger(binding.ledger!);
      widget.peerSyncBridge?.bindLedger(binding.ledger);
    } else {
      widget.peerSyncBridge?.bindLedger(null);
    }
    final hooks = widget.peerSyncBridge?.hooks;
    if (hooks != null && hooks.isLive) {
      controllers.collab.attachPeerSync(
        submit: hooks.submit,
        catchUp: hooks.catchUp,
        fetchById: hooks.fetchById,
        fetchPlayById: hooks.fetchPlayById,
        onPlayEnvelope: widget.peerSyncBridge?.deliverPlayEnvelope,
        pushSubscribed: hooks.pushSubscribed,
      );
    } else {
      // Honest: ledger only until pairing attaches the peer bridge.
      controllers.collab.attachPeerSync();
    }
  }

  void useTemplate(PrefabAsset asset) {
    final draft = drafts.create(
      kind: CreationDraftKind.template,
      title: asset.label,
      prefabId: asset.type == 'playCover' ? asset.id : null,
      prefabLabel: asset.label,
    );
    unawaited(openWorkbench(draft));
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
      setState(() {
        route = StudioDesktopRoute.hub;
        hubEntry = entry;
      });
      return;
    }
    if (entry == StudioFeatureEntry.drafts) {
      drafts.setSection(CreationHubSection.drafts);
      setState(() {
        route = StudioDesktopRoute.hub;
        hubEntry = entry;
      });
      return;
    }

    if (entry == StudioFeatureEntry.crewPlay ||
        entry == StudioFeatureEntry.mysteryPlay) {
      unawaited(
        openPlayPresentation(
          entry == StudioFeatureEntry.crewPlay
              ? PlayPresentationKind.crew
              : PlayPresentationKind.mystery,
        ),
      );
      return;
    }

    final destination = shellDestinationFor(entry);
    hubEntry = entry;

    switch (destination) {
      case StudioShellDestination.hub:
        setState(() => route = StudioDesktopRoute.hub);
        return;
      case StudioShellDestination.agent:
        setState(() => route = StudioDesktopRoute.agent);
        return;
      case StudioShellDestination.castPlay:
        setState(() => route = StudioDesktopRoute.castPlay);
        return;
      case StudioShellDestination.murderPlay:
        setState(() => route = StudioDesktopRoute.murderPlay);
        return;
      case StudioShellDestination.characters:
        setState(() => route = StudioDesktopRoute.characters);
        return;
      case StudioShellDestination.preview3dTool:
        setState(() => route = StudioDesktopRoute.preview3dTool);
        return;
      case StudioShellDestination.sceneWorkflow:
        {
          final kind = draftKindForScene(entry);
          drafts.create(kind: kind);
          setState(() => route = StudioDesktopRoute.sceneWorkflow);
          return;
        }
      case StudioShellDestination.workbench:
        {
          final kind = draftKindForScene(entry);
          final draft = drafts.create(kind: kind);
          final target = hubShortcutTargets[entry];
          if (target != null) session.openDrawer(target);
          if (entry == StudioFeatureEntry.imageEditErase ||
              entry == StudioFeatureEntry.toolErase) {
            session.openDrawer(StudioFeatureEntry.qaErase);
          }
          unawaited(openWorkbench(draft));
          return;
        }
    }
  }

  Future<void> openPlayPresentation(PlayPresentationKind kind) async {
    _save();
    drafts.close();
    session.clearClipboard();
    session.closeSettings();
    final host = PlayPresentationController(
      kind: kind,
      loadPersisted: widget.loadPlaySession,
      savePersisted: widget.savePlaySession,
      // Start honest local-only; _syncOpenPlayDeliveryFromBridge attaches send
      // if pairing is already live, and again when pairing changes later.
      peerDelivery: PlayPeerDeliveryHooks(
        blockedReason: m67ShellUnpairedLocalSession(_activeLocale),
      ),
    );
    playHost = host;
    setState(() => route = StudioDesktopRoute.playPresentation);
    _syncOpenPlayDeliveryFromBridge();
    await host.restoreOrInitialize();
    if (mounted) setState(() {});
  }

  void openSettings([StudioFeatureEntry? entry]) {
    session.openSettings(entry);
    setState(() {});
  }

  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    final width =
        MediaQuery.maybeOf(context)?.size.width ?? widget.initialWidth ?? 1280;
    final profile = profileFor(width);
    final resolution = resolveProfessionalKey(
      session.professional,
      event,
      profile.interactionPlatform,
      textFieldFocused: isTextEditingFocus(),
    );
    if (resolution.outcome == ProfessionalKeyOutcome.conflict) {
      session.professionalStatus(
        m67ShellShortcutConflict(_activeLocale, resolution.label, resolution.actions.join(' / ')),
      );
      return KeyEventResult.handled;
    }
    if (resolution.outcome == ProfessionalKeyOutcome.suppressed) {
      return KeyEventResult.handled;
    }
    final action = resolution.actionId;
    if (action != null) {
      if (action == 'openRenderQueue') {
        session.openExportRail(includeDeliveryHost: true);
        setState(() {});
        return KeyEventResult.handled;
      }
      final shortcut = professionalShortcut(action);
      if (_isWorkbenchEditingShortcut(shortcut) &&
          route != StudioDesktopRoute.workbench) {
        return KeyEventResult.ignored;
      }
      if (shortcut != null) {
        session.handleShortcut(shortcut);
      } else {
        session.professionalStatus(m67ShellShortcutUnwired(_activeLocale, action));
      }
      return KeyEventResult.handled;
    }
    final id = _router.resolveKeyEvent(
      event,
      platform: profile.interactionPlatform,
      textFieldFocused: isTextEditingFocus(),
    );
    if (id == null) return KeyEventResult.ignored;
    if (_isWorkbenchEditingShortcut(id) &&
        (route != StudioDesktopRoute.workbench ||
            professionalKeymapTakesOver(session.professional.data))) {
      return KeyEventResult.ignored;
    }
    if (id == DesktopShortcutId.newDraft) {
      handleHubAction(StudioFeatureEntry.newVideoProject);
      return KeyEventResult.handled;
    }
    session.handleShortcut(id);
    return KeyEventResult.handled;
  }

  bool _isWorkbenchEditingShortcut(DesktopShortcutId? id) =>
      id == DesktopShortcutId.copy ||
      id == DesktopShortcutId.paste ||
      id == DesktopShortcutId.gotoPrevMarker ||
      id == DesktopShortcutId.gotoNextMarker;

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

  void _handleCommitTouchTrim(doc.EditOperation op) {
    final custom = widget.onCommitTouchTrim;
    if (custom != null) {
      custom(op);
    } else {
      session.professional.applyTouchTrimOperation(op);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final activeThemeController =
        widget.themeController ?? WorkbenchThemeStore.shared;
    return WorkbenchThemeHost(
      controller: activeThemeController,
      child: AnimatedBuilder(
        animation: activeThemeController,
        builder: (context, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: activeThemeController.themeData,
      home: LayoutBuilder(
        builder: (context, constraints) {
          final width = widget.initialWidth ?? constraints.maxWidth;
          final profile = profileFor(width);
          Widget bin() => MediaBinPanel(
            session: session,
            probe: widget.mediaProbe,
            collectMedia: widget.collectMedia,
            generator: widget.proxyGenerator,
            exists: widget.mediaExists,
            listDirectoryFiles: widget.listDirectoryFiles,
            archivePort: widget.archivePort,
            defaultArchivePath: widget.defaultArchivePath,
            defaultUnpackDirectory: widget.defaultUnpackDirectory,
            onArchiveUnpacked: widget.onArchiveUnpacked,
            onRequestAppendVideoAsset: widget.onRequestAppendVideoAsset,
            onRequestAttachPreviewProxies:
                widget.onRequestAttachPreviewProxies,
            onInsert: () =>
                setState(() => route = StudioDesktopRoute.workbench),
          );
          final toolbar = MediaProxyToolbar(
            session: session,
            onOpen: () {
              // 页内聚焦左栏素材箱；无草稿时先到草稿箱，不静默新建、不开弹窗。
              if (drafts.openDraft == null) {
                drafts.setSection(CreationHubSection.drafts);
                setState(() {
                  route = StudioDesktopRoute.hub;
                  hubEntry = StudioFeatureEntry.drafts;
                });
                return;
              }
              if (route != StudioDesktopRoute.workbench) {
                openWorkbench(drafts.openDraft!);
              }
              session.focusMediaBin();
              setState(() {});
            },
          );
          final compact = profile.showBottomNavigation;
          Widget hubScreen() => CreationHubScreen(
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
                  // Navigate to pairing / collab entry; do not pretend already paired.
                  openSettings(StudioFeatureEntry.devicePairing);
                },
              );
          final Widget body;
          switch (route) {
            case StudioDesktopRoute.playPresentation:
              body = playHost == null
                  ? hubScreen()
                  : PlayPresentationHostPage(
                      controller: playHost!,
                      onBack: openHub,
                      pairedPeerDeviceId:
                          widget.peerSyncBridge?.pairedPeerDeviceId,
                      onPairedPeerRegistered: () {
                        _syncOpenPlayDeliveryFromBridge();
                        if (mounted) setState(() {});
                      },
                    );
            case StudioDesktopRoute.workbench:
              body = DesktopWorkbenchShell(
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
                fileLutCubeTextPicker: widget.fileLutCubeTextPicker,
                interchangeFileSaver: widget.interchangeFileSaver,
                interchangeFileOpener: widget.interchangeFileOpener,
                touchTrimPreviewController: touchTrimPreviewController,
                onCommitTouchTrim: _handleCommitTouchTrim,
                workspaceLayoutStorage: widget.workspaceLayoutStorage,
                workspaceLayouts: widget.workspaceLayouts,
              );
            case StudioDesktopRoute.agent:
              body = AgentConversationPage(
                harness: agentHarness,
                hostContextProvider: () => AgentWorkbenchHostContext(
                  draftId: session.boundDraftId,
                  usesWorkbenchPort: widget.projectPort == null,
                  clipboard: session.clipboard,
                  nestedState: buildAgentNestedHostState(session),
                  projectGeneration: session.projectGeneration,
                  mediaBinEntries: session.media,
                  originalMediaByteReader: session.agentOriginalMediaByteReader,
                  isWebOrigin: widget.pairingIsWeb,
                  hasActivePanelSession: session.hasActivePanelSession,
                ),
                planBuilder: (prompt, _) => buildAgentTimelinePlanFromIntent(
                  prompt: prompt,
                  document: agentHarness.timelineRouter!.port.current,
                  sequence: ++_agentPlanSeq,
                  playhead: Q(
                    BigInt.from(session.playheadUs),
                    BigInt.from(1000000),
                  ),
                  selectedClipIds: [for (final c in session.selected) c.id],
                  hostContext: AgentWorkbenchHostContext(
                    draftId: session.boundDraftId,
                    usesWorkbenchPort: widget.projectPort == null,
                    clipboard: session.clipboard,
                    nestedState: buildAgentNestedHostState(session),
                    projectGeneration: session.projectGeneration,
                    mediaBinEntries: session.media,
                    originalMediaByteReader: session.agentOriginalMediaByteReader,
                    isWebOrigin: widget.pairingIsWeb,
                    hasActivePanelSession: session.hasActivePanelSession,
                  ),
                ),
                onBack: openHub,
                compact: compact,
                onOpenWorkbench: () {
                  final draft = drafts.openDraft ??
                      drafts.create(kind: CreationDraftKind.video);
                  openWorkbench(draft);
                },
              );
            case StudioDesktopRoute.sceneWorkflow:
              body = SceneWorkflowPage(
                entry: hubEntry ?? StudioFeatureEntry.sceneMarketing,
                draft: drafts.openDraft ??
                    drafts.create(kind: CreationDraftKind.marketing),
                onBack: openHub,
                compact: compact,
                onOpenWorkbench: () {
                  final draft = drafts.openDraft;
                  if (draft != null) openWorkbench(draft);
                },
              );
            case StudioDesktopRoute.castPlay:
              body = PlayPresentationPage(
                entry: StudioFeatureEntry.castCrew,
                onBack: openHub,
                compact: compact,
              );
            case StudioDesktopRoute.murderPlay:
              body = PlayPresentationPage(
                entry: StudioFeatureEntry.murderMystery,
                onBack: openHub,
                compact: compact,
              );
            case StudioDesktopRoute.characters:
              body = CharactersPage(
                onBack: openHub,
                compact: compact,
                voiceRuntimeAvailable: false,
                voiceQualityMet: false,
                voiceCloneSurface: voiceCloneSurface,
              );
            case StudioDesktopRoute.preview3dTool:
              body = Preview3dToolPage(
                onBack: openHub,
                compact: compact,
              );
            case StudioDesktopRoute.hub:
              body = hubScreen();
          }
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
                      ? WorkbenchStateView.loading(
                          title: m67ShellLoadingTitle(m67LocaleOf(context)),
                          showSkeleton: true,
                        )
                      : Column(
                          children: [
                            DraftSaveStatusPill(
                              state: savePillState == DraftSavePillState.idle
                                  ? draftSavePillStateForText(saveStatus)
                                  : savePillState,
                              detail: m67ShellSaveStatus(
                                m67LocaleOf(context),
                                _saveStatusKind,
                                customNotice: _saveStatusCustomNotice,
                              ),
                              lastSavedAt: lastSavedAt,
                              portabilityNotice:
                                  route == StudioDesktopRoute.workbench
                                      ? (!widget.pairingIsWeb &&
                                              (session.projectRoot == null ||
                                                  session.projectRoot!.isEmpty)
                                          ? m67ShellDraftNotPortable(
                                              m67LocaleOf(context),
                                            )
                                          : (session.hasUncollectedExternalMedia
                                              ? m67ShellUncollectedMedia(
                                                  m67LocaleOf(context),
                                                )
                                              : null))
                                      : null,
                              onRetry: () => unawaited(flushSave()),
                            ),
                            Directionality(
                              key: const Key('m67_desktop_shell_app_technical_ltr'),
                              textDirection: TextDirection.ltr,
                              child: const SizedBox.shrink(),
                            ),
                            if (profile.showWebBrowserDraftBanner)
                              WebResponsiveStatusBanner(
                                profile: profile,
                                viewportWidth: width,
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
        },
      ),
    );
  }
}
