import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';

import 'creation_drafts_web_storage.dart';
import 'web_render_host.dart';
import 'export_media_snapshot_web.dart';
import 'web_media_byte_store.dart';
import 'wasm_program_compositor.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'web_media_probe.dart';
import 'package:studio_web_media/studio_web_media.dart';

import 'package:studio_editor_ui/project_inspector.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/subscription_paywall.dart';
import 'package:studio_editor_ui/cloud_jobs_quota_panel.dart';
import 'package:studio_editor_ui/release_compliance_panel.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/hdr_color_capability_panel.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/qa_erase_workbench_panel.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_stream_bridge.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'browser_store.dart';
import 'browser_command_port.dart';

import 'package:studio_assets/studio_signed_skill_import_web.dart';

import 'skill_import_panel.dart';
import 'skill_source_web.dart';
import 'peer_panel.dart';
import 'web_sidecars.dart';
import 'web_audio_diagnostics_live_bridge.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'import_fixture_composition.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ns = Namespace('studio', 'local', 'web');
  BrowserProjectStore? store;
  try {
    store = await BrowserProjectStore.open('studio-web-shell-v1', ns);
    await store.openProject(
      ProjectDocument.empty(
        namespace: ns,
        projectId: 'web-shell-pairing',
        title: 'Web pairing',
      ),
    );
  } catch (_) {
    store = null;
  }
  final collabSidecar = WebCollabLedgerStore(
    getItem: (key) => web.window.localStorage.getItem(key),
    setItem: (key, value) => web.window.localStorage.setItem(key, value),
  );
  final playSidecar = WebPlaySessionStore(
    getItem: (key) => web.window.localStorage.getItem(key),
    setItem: (key, value) => web.window.localStorage.setItem(key, value),
  );
  final collabNs = ns.key;

  Future<CollabSessionBinding> bindFactory(CreationDraft draft) async {
    final active = store;
    if (active == null) {
      throw StateError('BrowserProjectStore unavailable');
    }
    final doc = await active.openProject(
      ProjectDocument.empty(
        namespace: ns,
        projectId: draft.id,
        title: draft.title,
      ),
    );
    final commands = BrowserProjectCommandPort(active, draft.id, doc);
    final existing = await collabSidecar.read(collabNs, draft.id);
    final ledger = CollabLedger(
      namespace: collabNs,
      projectId: draft.id,
      onFlush: (snapshot) => collabSidecar.write(snapshot),
    );
    if (existing != null) {
      ledger.restore(existing);
    }
    return CollabSessionBinding(
      port: ProjectCommandCollabPort(commands),
      ledger: ledger,
      ledgerPersisted: true,
    );
  }

  // Same native studio_media.cpp wasm host (MEMFS). Honest null if missing.
  final wasmReady = await ensureStudioMediaWasmHostReady();
  String? Function(String assetId)? resolveAssetUri;
  doc.S1ProgramCompositor? programCompositor;
  if (wasmReady) {
    registerWasmEncodeS1Override(
      resolveAssetUri: (assetId) => resolveAssetUri?.call(assetId),
    );
  }
  final computeTelemetryBridge = ComputeSessionShellTelemetryStreamBridge(
    hostKind: ComputeShellHostKind.webShell,
  );
  IndexedDbWebMediaByteStore? webMediaByteStore;
  try {
    webMediaByteStore = await IndexedDbWebMediaByteStore.open();
  } catch (_) {
    webMediaByteStore = null;
  }
  final audioLiveBridge = WebAudioDiagnosticsLiveBridge();
  runApp(
    StudioDesktopShellApp(
      pairingIsWeb: true,
      audioDiagnostics: audioLiveBridge.bundleListenable.value,
      audioDiagnosticsListenable: audioLiveBridge.bundleListenable,
      onResetAudioLiveCapture: audioLiveBridge.resetLiveCapture,
      captionDeliveryDiagnosticsResolver:
          CaptionDeliveryDiagnosticsBuilder.resolveForSession,
      computeTelemetry: computeTelemetryBridge.latestTelemetry,
      computeTelemetryEvents: computeTelemetryBridge.events,
      nativePeerPanel: store == null
          ? null
          : WebPeerPanel(
              store: store,
              projectId: 'web-shell-pairing',
            ),
      bindCollabSession: store == null ? null : bindFactory,
      collabPersisted: store != null,
      loadPlaySession: playSidecar.read,
      savePlaySession: playSidecar.write,
      storageLabel: '自动保存：浏览器 localStorage（非云同步）',
      storage: WebCreationDraftsStorage(
        getItem: (key) => web.window.localStorage.getItem(key),
        setItem: (key, value) => web.window.localStorage.setItem(key, value),
      ),
      renderQueueStorage: WebLocalStorageRenderQueuePort(
        getItem: (key) => web.window.localStorage.getItem(key),
        setItem: (key, value) => web.window.localStorage.setItem(key, value),
      ),
      workspaceLayoutStorage: WebLocalStorageWorkspaceLayoutStoragePort(
        getItem: (key) => web.window.localStorage.getItem(key),
        setItem: (key, value) => web.window.localStorage.setItem(key, value),
      ),
      renderExecutor: createStudioWebRenderExecutor(),
      // Virtual root for S1 wasm sm_export stash keys (no dart:io paths).
      renderOutputDirectory: 'web-export:/studio-renders',
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const UnavailableLocalVisionTracker(),
      portraitMatter: const UnavailableLocalPortraitMatter(),
      voiceEnhancer: const UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
      sceneCutDetector: const UnavailableLocalSceneCutDetector(),
      captionTranslator: const UnavailableLocalCaptionTranslator(),
      mediaProbe: webMediaProbe,
      collectMedia: webMediaByteStore == null
          ? null
          : (
              entry, {
              required String projectRoot,
              bool Function()? isCancelled,
            }) async {
              if (isCancelled?.call() == true) {
                throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
              }
              final bytes = webExportByteSnapshotStore.mediaBytes(
                entry.source.uri,
              );
              if (bytes != null && bytes.isNotEmpty) {
                final norm = entry.source.uri.replaceAll(r'\', '/');
                final slash = norm.lastIndexOf('/');
                final name = slash >= 0 ? norm.substring(slash + 1) : norm;
                final dot = name.lastIndexOf('.');
                var ext = '';
                if (dot > 0 && dot < name.length - 1) {
                  final candidate = name.substring(dot).toLowerCase();
                  if (RegExp(r'^\.[a-z0-9]{1,12}$').hasMatch(candidate)) {
                    ext = candidate;
                  }
                }
                final rel = 'originals/${entry.source.sourceHash}$ext';
                await webMediaByteStore!.putAssetBytes(
                  draftId: projectRoot,
                  relativePath: rel,
                  contentHash: entry.source.sourceHash,
                  bytes: bytes,
                );
                if (isCancelled?.call() == true) {
                  throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
                }
              }
              return entry;
            },
      webMediaByteStore: webMediaByteStore,
      recoveryStore: webMediaByteStore ?? const UnavailableWebRecoveryStore(),
      programCompositor: programCompositor,
      onPreviewAssetUriResolverBound: (resolver) {
        resolveAssetUri = resolver;
      },
      // Design 3.11 item 6: Web enqueue must snapshot media + font bytes into
      // job-owned blob URLs. Missing bytes honest-fail (no live-URI fallback).
      onWorkbenchSessionBound: (session) {
        session.agentOriginalMediaByteReader = webMediaByteStore == null
            ? null
            : ({
                required String draftId,
                required String mediaBinId,
                required String sourceHash,
                required String uri,
              }) async {
                final norm = uri.replaceAll(r'\', '/');
                final slash = norm.lastIndexOf('/');
                final name = slash >= 0 ? norm.substring(slash + 1) : norm;
                final dot = name.lastIndexOf('.');
                var ext = '';
                if (dot > 0 && dot < name.length - 1) {
                  final candidate = name.substring(dot).toLowerCase();
                  if (RegExp(r'^\.[a-z0-9]{1,12}$').hasMatch(candidate)) {
                    ext = candidate;
                  }
                }
                final scope = session.projectRoot ?? draftId;
                final primary = await webMediaByteStore!.getAssetBytes(
                  draftId: scope,
                  relativePath: 'originals/$sourceHash$ext',
                  contentHash: sourceHash,
                );
                if (primary != null && primary.isNotEmpty) return primary;
                if (ext.isNotEmpty) {
                  return webMediaByteStore!.getAssetBytes(
                    draftId: scope,
                    relativePath: 'originals/$sourceHash',
                    contentHash: sourceHash,
                  );
                }
                return null;
              };
        session.professional.requireExportMediaSnapshot = true;
        session.professional.requireExportFontSnapshot = true;
        session.professional.exportMediaSnapshotCopier =
            webExportByteSnapshotStore.snapshotMedia;
        session.professional.exportFontSnapshotCopier =
            webExportByteSnapshotStore.snapshotFonts;
        // Import path: mediaProbe=webMediaProbe registers bytes before putMedia.
        // Seeded/restored bins: register any media-bin URI not yet in the store
        // (fetch when possible). Still-missing bytes honest-fail at enqueue.
        void ensureSeededMediaRegistered() {
          final uris = session.originalMediaBinUriByAssetId.values;
          // ignore: discarded_futures
          registerWebExportMediaUris(uris);
        }
        ensureSeededMediaRegistered();
        session.addListener(ensureSeededMediaRegistered);

        // Inject wasm program compositor when host is ready (same C++ compose).
        if (wasmReady && WasmStudioMedia.isHostInstalled) {
          final live = session.professional.workbenchProgramDocument ??
              session.professional.liveProgramDocument;
          if (live == null) {
            return;
          }
          final seq = live().toJson()['sequences'][0] as Map;
          final canvas = seq['canvas'] as Map;
          final created = tryCreateWasmProgramCompositor(
            canvasWidth: canvas['width'] as int,
            canvasHeight: canvas['height'] as int,
            liveDocument: live,
            resolveAssetUri: (assetId) {
              final rawId = assetId.startsWith('asset-')
                  ? assetId.substring(6)
                  : assetId;
              for (final entry in session.media) {
                if (entry.id == assetId ||
                    entry.id == rawId ||
                    entry.source.assetId == assetId ||
                    entry.source.assetId == rawId) {
                  return entry.source.uri;
                }
              }
              return session.originalMediaBinUriByAssetId[assetId] ??
                  session.originalMediaBinUriByAssetId[rawId];
            },
          );
          if (created != null) {
            session.professional.programCompositor = created;
            // Browser/debug hook only — not a product acceptance signal.
            try {
              globalContext['__studioWebWasmCompositorBound'] = true.toJS;
            } catch (_) {}
          }
        }
      },
    ),
  );
}

class WebStudioApp extends StatefulWidget {
  const WebStudioApp({super.key}) : importFixture = null;
  const WebStudioApp.testImport({super.key, required this.importFixture});
  final AppImportFixtureConfiguration? importFixture;
  @override
  State<WebStudioApp> createState() => _WebStudioState();
}

class _WebStudioState extends State<WebStudioApp> {
  final _skillProfile = AppProfile(
    appId: 'studio',
    region: 'local',
    features: {'project.metadata'},
  );
  late final _skillPolicy = BuildTimeSignaturePolicy.disabled(
    _skillProfile,
    Namespace('studio', 'local', 'web'),
  );
  AppImportFixtureConfiguration? _fixture;
  BuildTimeSignaturePolicy? _fixturePolicy;
  final _importLifetime = ImportCompositionLifetime();
  AppProfile? _fixtureProfile;
  int? _fixtureNow;
  bool? _fixtureConfidence, _fixtureRollback;
  Set<String> _fixtureInstalled = {}, _fixtureSession = {}, _fixtureBranch = {};
  String _fixtureTransition = 'none';
  int _fixtureRepositoryStarted = 0, _fixtureRepositoryCompleted = 0;
  int _fixtureRepositoryFailed = 0, _fixtureObserverFaults = 0;

  void _recordFixtureRepository(String phase) {
    try {
      web.document.documentElement?.setAttribute(
        'data-signed-import-fixture-repository',
        jsonEncode({
          'phase': phase,
          'started': _fixtureRepositoryStarted,
          'completed': _fixtureRepositoryCompleted,
          'failed': _fixtureRepositoryFailed,
          'observerFaults': _fixtureObserverFaults,
        }),
      );
    } catch (_) {
      // Observation failure must not alter the actual factory result/failure.
      ++_fixtureObserverFaults;
    }
  }

  Future<FilmSkillRepository> _observeRealFixtureRepository(
    ImportAppSnapshot Function() currentApp,
    ImportUserActionPort actions,
  ) async {
    ++_fixtureRepositoryStarted;
    _recordFixtureRepository('started');
    try {
      final repository = await createWebSignedSkillRepository(
        currentApp,
        actions,
      );
      ++_fixtureRepositoryCompleted;
      _recordFixtureRepository('completed');
      return repository;
    } catch (_) {
      ++_fixtureRepositoryFailed;
      _recordFixtureRepository('failed');
      rethrow;
    }
  }

  BrowserProjectStore? _store;
  ProjectDocument? _project;
  final _title = TextEditingController(),
      _text = TextEditingController(),
      _subtitle = TextEditingController();
  String? _error;
  int _command = 0;
  int _fixtureRebuilds = 0;
  bool _fixturePanelMounted = true;
  String _fixtureLifecycle = 'none';
  late final EditorModelCatalogController _modelCatalog;
  late final EditorAiActionController _aiActions;
  late final EditorModelPackTransferController _packTransfer;
  EditorAiWritebackController? _writeback;
  EditorCollabEditController? _collab;
  EditorSubscriptionController? _subscription;
  EditorCloudGatewayController? _cloud;
  EditorComplianceController? _compliance;
  EditorLoudnessMeterController? _loudness;
  EditorLocaleA11yController? _localeA11y;
  EditorHdrColorController? _hdrColor;
  EditorPreview3DController? _preview3d;
  EditorHwCodecController? _hwCodec;
  EditorQaLoopController? _qaLoop;
  EditorEraseSessionController? _eraseSession;
  BrowserProjectCommandPort? _commands;
  @override
  void initState() {
    super.initState();
    _modelCatalog = EditorModelCatalogController();
    _aiActions = EditorAiActionController(
      catalog: _modelCatalog,
      runner: const LocalRuntimeUnavailableRunner(),
    );
    _packTransfer = EditorModelPackTransferController(
      catalog: _modelCatalog,
      delegate: const WebModelPackTransferUnavailableDelegate(),
    );
    _fixture = widget.importFixture;
    unawaited(_open());
  }

  @override
  void didUpdateWidget(covariant WebStudioApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_fixture, widget.importFixture)) {
      _importLifetime.invalidateBeforePublication();
      _fixture = widget.importFixture;
      _fixturePolicy = null;
    }
  }

  void _applyFixtureTransition(AppImportFixtureTransition transition) {
    final fixture = _fixture;
    if (fixture == null || !fixture.transitions.contains(transition)) return;
    for (final change in transition.steps) {
      final oldTime = _fixtureNow ?? fixture.nowSeconds;
      final retire =
          change.profileForOwner != null ||
          change.policyForOwner != null ||
          change.projectId != null ||
          change.installed != null ||
          change.session != null ||
          change.branch != null ||
          (change.nowSeconds != null && change.nowSeconds! < oldTime) ||
          change.clockConfident == false ||
          change.clockRollback == true;
      if (retire) _importLifetime.invalidateBeforePublication();
      // All candidate values are published only AFTER synchronous retirement.
      if (change.profileForOwner != null) {
        _fixtureProfile = change.profileForOwner!(
          _fixtureProfile ?? _skillProfile,
        );
      }
      if (change.projectId != null) {
        _project = ProjectDocument.fromJson({
          ..._project!.toJson(),
          'projectId': change.projectId,
        });
      }
      if (change.policyForOwner != null) {
        _fixturePolicy = change.policyForOwner!(
          _fixtureProfile ?? _skillProfile,
          _project!.namespace,
        );
      }
      _fixtureInstalled = change.installed ?? _fixtureInstalled;
      _fixtureSession = change.session ?? _fixtureSession;
      _fixtureBranch = change.branch ?? _fixtureBranch;
      _fixtureNow = change.nowSeconds ?? _fixtureNow;
      _fixtureConfidence = change.clockConfident ?? _fixtureConfidence;
      _fixtureRollback = change.clockRollback ?? _fixtureRollback;
    }
    setState(() => _fixtureTransition = transition.label);
  }

  void _injectFixtureLifecycle(AppLifecycleState state) {
    if (!(_fixture?.lifecycleTestControls ?? false)) return;
    setState(() => _fixtureLifecycle = state.name);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(state);
    Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      WidgetsBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
      setState(() => _fixtureLifecycle = '${state.name} -> resumed');
    });
  }

  Future<void> _open() async {
    try {
      final ns = Namespace('studio', 'local', 'web');
      final store = await BrowserProjectStore.open('studio-web-dev-v1', ns);
      final project = await store.openProject(
        ProjectDocument.empty(
          namespace: ns,
          projectId: 'demo-project',
          title: 'Web project',
        ),
      );
      if (!mounted) {
        store.close();
        return;
      }
      final commands = BrowserProjectCommandPort(
        store,
        project.projectId,
        project,
      );
      final writeback = EditorAiWritebackController(port: commands);
      if (!mounted) {
        writeback.dispose();
        store.close();
        return;
      }
      setState(() {
        _store = store;
        _project = project;
        _title.text = project.title;
        _commands = commands;
        _writeback = writeback;
        _collab?.removeListener(_onCollab);
        _collab?.dispose();
        final collab = EditorCollabEditController(
          port: ProjectCommandCollabPort(commands),
          deviceId: 'web-browser',
          deviceLabel: 'Web browser',
        );
        collab.acquireLease();
        collab.addListener(_onCollab);
        _collab = collab;
        _subscription?.removeListener(_onSubscription);
        _subscription?.dispose();
        final subscription = EditorSubscriptionController();
        subscription.addListener(_onSubscription);
        _subscription = subscription;
        _cloud?.removeListener(_onCloud);
        _cloud?.dispose();
        final cloud = EditorCloudGatewayController(
          billing: subscription.service,
        );
        cloud.addListener(_onCloud);
        _cloud = cloud;
        _compliance?.removeListener(_onCompliance);
        _compliance?.dispose();
        final compliance = EditorComplianceController();
        compliance.addListener(_onCompliance);
        _compliance = compliance;
        _loudness?.removeListener(_onLoudness);
        _loudness?.dispose();
        final loudness = EditorLoudnessMeterController();
        loudness.addListener(_onLoudness);
        _loudness = loudness;
        _localeA11y?.removeListener(_onLocaleA11y);
        _localeA11y?.dispose();
        final localeA11y = EditorLocaleA11yController();
        localeA11y.addListener(_onLocaleA11y);
        _localeA11y = localeA11y;
        _hdrColor?.removeListener(_onHdrColor);
        _hdrColor?.dispose();
        final hdrColor = EditorHdrColorController();
        hdrColor.addListener(_onHdrColor);
        _hdrColor = hdrColor;
        _preview3d?.removeListener(_onPreview3d);
        _preview3d?.dispose();
        final preview3d = EditorPreview3DController();
        preview3d.addListener(_onPreview3d);
        _preview3d = preview3d;
        _hwCodec?.removeListener(_onHwCodec);
        _hwCodec?.dispose();
        final hwCodec = EditorHwCodecController(
          probe: const WebHwCodecProbeDelegate(),
        );
        hwCodec.addListener(_onHwCodec);
        _hwCodec = hwCodec;
        _qaLoop?.removeListener(_onQaLoop);
        _qaLoop?.dispose();
        final qaLoop = EditorQaLoopController();
        qaLoop.addListener(_onQaLoop);
        _qaLoop = qaLoop;
        _eraseSession?.removeListener(_onEraseSession);
        _eraseSession?.dispose();
        final eraseSession = EditorEraseSessionController();
        eraseSession.addListener(_onEraseSession);
        _eraseSession = eraseSession;
      });
      writeback.addListener(_onWriteback);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _onWriteback() {
    final document = _writeback?.project;
    if (!mounted || document == null) return;
    setState(() {
      _project = document;
      _title.text = document.title;
    });
  }

  void _onCollab() {
    final document = _collab?.project;
    if (!mounted || document == null) return;
    setState(() {
      _project = document;
      _title.text = document.title;
    });
  }

  void _onSubscription() {
    if (mounted) setState(() {});
  }

  void _onCloud() {
    if (mounted) setState(() {});
  }

  void _onCompliance() {
    if (mounted) setState(() {});
  }

  void _onLoudness() {
    if (mounted) setState(() {});
  }

  void _onLocaleA11y() {
    if (mounted) setState(() {});
  }

  void _onHdrColor() {
    if (mounted) setState(() {});
  }

  void _onPreview3d() {
    if (mounted) setState(() {});
  }

  void _onHwCodec() {
    if (mounted) setState(() {});
  }

  void _onQaLoop() {
    if (mounted) setState(() {});
  }

  void _onEraseSession() {
    if (mounted) setState(() {});
  }

  Future<void> _edit(EditOperation operation) async {
    try {
      final p = await _store!.edit(
        _project!.projectId,
        operation,
        commandId:
            'browser-${DateTime.now().microsecondsSinceEpoch}-${++_command}',
        expectedRevision: _project!.revision,
      );
      if (mounted) {
        await _commands?.syncFrom(p);
        setState(() {
          _project = p;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  List<CaptionCue> get _cues => (_project!.toJson()['captions'] as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList();
  void _decode() {
    try {
      final imported = CaptionFormats.decode(_subtitle.text, CaptionFormat.srt);
      if (imported.warnings.isNotEmpty) {
        throw StudioException(
          'IMPORT_LOSS_CONFIRMATION_REQUIRED',
          imported.warnings.join(','),
        );
      }
      unawaited(_edit(SetCaptions(imported.captions)));
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  void _download() {
    final blob = web.Blob(
      [_project!.canonicalJson.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final url = web.URL.createObjectURL(blob);
    final a = web.HTMLAnchorElement()
      ..href = url
      ..download = 'studio-project-metadata.json';
    a.click();
    Timer(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
  }

  @override
  void dispose() {
    _writeback?.removeListener(_onWriteback);
    _writeback?.dispose();
    _collab?.removeListener(_onCollab);
    _collab?.dispose();
    _subscription?.removeListener(_onSubscription);
    _subscription?.dispose();
    _cloud?.removeListener(_onCloud);
    _cloud?.dispose();
    _compliance?.removeListener(_onCompliance);
    _compliance?.dispose();
    _loudness?.removeListener(_onLoudness);
    _loudness?.dispose();
    _localeA11y?.removeListener(_onLocaleA11y);
    _localeA11y?.dispose();
    _hdrColor?.removeListener(_onHdrColor);
    _hdrColor?.dispose();
    _preview3d?.removeListener(_onPreview3d);
    _preview3d?.dispose();
    _hwCodec?.removeListener(_onHwCodec);
    _hwCodec?.dispose();
    _qaLoop?.removeListener(_onQaLoop);
    _qaLoop?.dispose();
    _eraseSession?.removeListener(_onEraseSession);
    _eraseSession?.dispose();
    _aiActions.dispose();
    _packTransfer.dispose();
    _modelCatalog.dispose();
    _importLifetime.invalidateBeforePublication();
    _store?.close();
    _title.dispose();
    _text.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme:
        _localeA11y?.themeOr(EditingBayTokens.themeData()) ??
        EditingBayTokens.themeData(),
    builder: (context, child) {
      final localeA11y = _localeA11y;
      if (localeA11y == null) return child ?? const SizedBox.shrink();
      return localeA11y.wrap(context, child ?? const SizedBox.shrink());
    },
    home: Scaffold(
      appBar: AppBar(
        title: const Text('Studio Web · editable local-first preview'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ListView(
          children: [
            const Text(
              'Browser IndexedDB metadata/caption editing only. No media renderer, model or paid service. Peer networking requires separate explicit WebRTC pairing below. Browser storage can be evicted: export JSON; this is not a complete portable media archive.',
            ),
            const ProjectInspectorPanel(),
            ModelPackManagerPanel(
              controller: _modelCatalog,
              transfer: _packTransfer,
            ),
            AiWorkbenchActionPanel(
              controller: _aiActions,
              writeback: _writeback,
            ),
            if (_collab != null) CollabEditPanel(controller: _collab!),
            if (_subscription != null)
              SubscriptionPaywallPanel(controller: _subscription!),
            if (_cloud != null) CloudJobsQuotaPanel(controller: _cloud!),
            if (_compliance != null)
              ReleaseCompliancePanel(controller: _compliance!),
            if (_loudness != null)
              AudioLoudnessLimiterPanel(controller: _loudness!),
            if (_localeA11y != null)
              LocaleAccessibilityPanel(controller: _localeA11y!),
            if (_hdrColor != null)
              HdrColorCapabilityPanel(controller: _hdrColor!),
            if (_preview3d != null) Preview3DPanel(controller: _preview3d!),
            if (_hwCodec != null)
              HwCodecDiagnosticsPanel(controller: _hwCodec!),
            if (_qaLoop != null && _eraseSession != null)
              QaAndEraseWorkbenchPanel(qa: _qaLoop!, erase: _eraseSession!),
            if (_fixture != null) ...[
              Text('Fixture App rebuild: $_fixtureRebuilds'),
              TextButton(
                onPressed: () => setState(() => ++_fixtureRebuilds),
                child: const Text('Rebuild fixture App'),
              ),
            ],
            if (_fixture?.transitions.isNotEmpty ?? false) ...[
              Text('Fixture transition: $_fixtureTransition'),
              Text(
                'Fixture owner facts: profileChanged=${_fixtureProfile != null}; '
                'epoch=${_fixturePolicy?.value['policyEpoch']}; '
                'keys=${(_fixturePolicy?.value['trustedSigners'] as List?)?.length}; '
                'installed=${_fixtureInstalled.toList()}; '
                'session=${_fixtureSession.toList()}; branch=${_fixtureBranch.toList()}; '
                'owner=${_project?.projectId}; namespace=${_project?.namespace.toJson()}; '
                'now=${_fixtureNow ?? _fixture!.nowSeconds}; '
                'confidence=${_fixtureConfidence ?? _fixture!.clockConfident}; '
                'rollback=${_fixtureRollback ?? _fixture!.clockRollback}',
              ),
              Wrap(
                children: [
                  for (final transition in _fixture!.transitions)
                    TextButton(
                      onPressed: () => _applyFixtureTransition(transition),
                      child: Text(
                        'Apply fixture transition ${transition.label}',
                      ),
                    ),
                ],
              ),
            ],
            if (_fixture?.readerControlsForTest != null)
              Wrap(
                children: [
                  for (final boundary in AppImportFixtureReaderBoundary.values)
                    TextButton(
                      onPressed: () {
                        _fixture!.readerControlsForTest!.arm(boundary);
                        setState(() {});
                      },
                      child: Text('Arm fixture reader ${boundary.name}'),
                    ),
                  TextButton(
                    onPressed: () {
                      _fixture!.readerControlsForTest!.release();
                      setState(() {});
                    },
                    child: const Text('Release fixture reader'),
                  ),
                ],
              ),
            if (_fixture?.lifecycleTestControls ?? false) ...[
              Text('Fixture lifecycle: $_fixtureLifecycle'),
              for (final state in [
                AppLifecycleState.inactive,
                AppLifecycleState.hidden,
                AppLifecycleState.paused,
                AppLifecycleState.detached,
              ])
                TextButton(
                  onPressed: () => _injectFixtureLifecycle(state),
                  child: Text('Inject fixture lifecycle ${state.name}'),
                ),
              TextButton(
                onPressed: () {
                  _importLifetime.invalidateBeforePublication();
                  setState(() => _fixturePanelMounted = false);
                },
                child: const Text('Unmount fixture import panel'),
              ),
            ],
            if (const bool.fromEnvironment('STUDIO_SIGNED_IMPORT_PREVIEW') &&
                _project != null &&
                _fixturePanelMounted)
              SkillImportPanel(
                ownerIdentity: _project!.projectId,
                ownerLifetime: _importLifetime,
                currentApp: () => ImportAppSnapshot(
                  profile: _fixtureProfile ?? _skillProfile,
                  namespace: _project!.namespace.toJson(),
                  policy: _fixture == null
                      ? _skillPolicy
                      : (_fixturePolicy ??= _fixture!.policyForOwner(
                          _skillProfile,
                          _project!.namespace,
                        )),
                  nowSeconds:
                      _fixtureNow ??
                      _fixture?.nowSeconds ??
                      DateTime.now().millisecondsSinceEpoch ~/ 1000,
                  clockConfident:
                      _fixtureConfidence ?? _fixture?.clockConfident ?? false,
                  clockRollback:
                      _fixtureRollback ?? _fixture?.clockRollback ?? false,
                  installedAllowlist: _fixtureInstalled,
                  sessionGrant: _fixtureSession,
                  branchScope: _fixtureBranch,
                ),
                createRepository: (_fixture?.observeRepositoryForTest ?? false)
                    ? _observeRealFixtureRepository
                    : createWebSignedSkillRepository,
                chooseSource: (capture, guard, selected) =>
                    _fixture?.chooseSourceForTest?.call(
                      capture,
                      guard,
                      selected,
                    ) ??
                    chooseWebSkillSource(
                      capture,
                      currentAppStillValid: guard,
                      onSelected: selected,
                    ),
              ),
            if (_project == null)
              const Text('Opening local browser project…')
            else ...[
              Text(
                'Revision ${_project!.revision}',
                key: const Key('revision'),
              ),
              TextField(
                key: const Key('title'),
                controller: _title,
                decoration: const InputDecoration(labelText: 'Project title'),
              ),
              FilledButton(
                key: const Key('rename'),
                onPressed: () => unawaited(_edit(RenameProject(_title.text))),
                child: const Text('Commit title to IndexedDB'),
              ),
              TextField(
                key: const Key('caption-text'),
                controller: _text,
                decoration: const InputDecoration(
                  labelText: 'New one-second cue text',
                ),
              ),
              FilledButton(
                key: const Key('add-caption'),
                onPressed: () => unawaited(
                  _edit(
                    SetCaptions(
                      CaptionStore([
                        ..._cues,
                        CaptionCue(
                          'cue-${DateTime.now().microsecondsSinceEpoch}',
                          TimeRange(
                            _cues.isEmpty ? Q.of(0) : _cues.last.range.end,
                            Q.of(1),
                          ),
                          _text.text,
                          manualFields: {'text', 'timing'},
                        ),
                      ]),
                    ),
                  ),
                ),
                child: const Text('Add caption'),
              ),
              for (final cue in _cues) Text(cue.text),
              TextField(
                key: const Key('subtitle'),
                controller: _subtitle,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'SRT text (explicit replace current cue set)',
                ),
              ),
              OutlinedButton(
                key: const Key('import-srt'),
                onPressed: _decode,
                child: const Text('Replace captions from SRT'),
              ),
              OutlinedButton(
                key: const Key('export-vtt'),
                onPressed: () {
                  try {
                    setState(
                      () => _subtitle.text = CaptionFormats.encode(
                        CaptionStore(_cues),
                        CaptionFormat.vtt,
                      ),
                    );
                  } catch (e) {
                    setState(() => _error = '$e');
                  }
                },
                child: const Text('Show WebVTT'),
              ),
              WebPeerPanel(store: _store!, projectId: _project!.projectId),
              OutlinedButton(
                onPressed: _download,
                child: const Text('Download project JSON metadata'),
              ),
            ],
            if (_error != null) Text(_error!, key: const Key('error')),
          ],
        ),
      ),
    ),
  );
}
