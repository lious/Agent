import 'dart:io';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

import 'skill_import_host.dart';
import 'creation_drafts_file_storage.dart';
import 'workspace_layouts_file_storage.dart';
import 'linux_hw_codec_probe_delegate.dart';
import 'linux_local_ai_background_executor.dart';
import 'linux_local_ai_task_storage.dart';
import 'package:studio_editor_ui/local_ai_task_persistence.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'demo_caption_font.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_store/atomic_draft_storage.dart';
import 'native_workbench_archive_port.dart';
import 'program_audio_scratch_cleanup.dart';

import 'package:flutter/widgets.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/caption_shaper_coverage.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'linux_audio_diagnostics_live_bridge.dart';
import 'cross_device_dispatch_live_bridge.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_factory.dart';
import 'package:studio_peer_ui/compute_session_shell_telemetry_stream_bridge.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/collab_peer_sync_bridge.dart';
import 'package:studio_peer_io/collab_peer_sync_bridge.dart' as peer_sync;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_peer_ui/studio_peer_ui.dart';
import 'package:studio_peer_io/sidecar_store.dart';

/// Copies each local (`file://` or absolute path) media-bin file into
/// `$dataRoot/export-media-snapshots/<unique>/`. Returns asset id → snapshot
/// `file://` URI. Assets that are not local files, are missing, or fail to
/// copy are omitted so the controller pins their enqueue-time original URI.
Map<String, String> snapshotExportMediaFiles({
  required String dataRoot,
  required Map<String, String> uriByAssetId,
}) {
  final out = <String, String>{};
  if (uriByAssetId.isEmpty) return out;
  Directory? dir;
  var index = 0;
  for (final entry in uriByAssetId.entries) {
    final uri = entry.value;
    if (uri.isEmpty) continue;
    String path;
    if (uri.startsWith('file://')) {
      try {
        path = Uri.parse(uri).toFilePath();
      } catch (_) {
        continue;
      }
    } else if (uri.startsWith('/')) {
      path = uri;
    } else {
      // Non-local scheme (http, blob, ...): no local bytes to snapshot.
      continue;
    }
    try {
      final source = File(path);
      if (!source.existsSync()) continue;
      if (dir == null) {
        final parent = Directory('$dataRoot/export-media-snapshots')
          ..createSync(recursive: true);
        // createTempSync gives a unique directory per enqueue call.
        dir = parent.createTempSync('job-');
      }
      final base = source.uri.pathSegments.isEmpty
          ? 'media'
          : source.uri.pathSegments.last;
      final safeAsset = entry.key.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final target = source.copySync('${dir.path}/${index++}-$safeAsset-$base');
      out[entry.key] = target.uri.toString();
    } catch (_) {
      // Keep the enqueue-time original URI for this asset.
    }
  }
  return out;
}

String? resolveStudioMediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  // The Dec 8 peer library predates the program-frame 128-cap removal
  // (65a98b75), so the demo must not fall back to it. Use this checkout's
  // rebuilt library; if it is missing, report no library instead.
  for (final candidate in _worktreeMediaLibraryCandidates()) {
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}

List<String> _worktreeMediaLibraryCandidates() {
  final out = <String>[];
  for (final start in [
    Directory.current.path,
    File(Platform.resolvedExecutable).parent.path,
  ]) {
    var dir = Directory(start);
    for (var i = 0; i < 8; i++) {
      out.add('${dir.path}/native/studio_media/build/libstudio_media.so');
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
  }
  return out;
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // ADR 0370 guardrail: retain Linux desktop HW codec probe surface.
  assert(() {
    const LinuxHwCodecProbeDelegate();
    return true;
  }());
  final root =
      Platform.environment['STUDIO_DEMO_DATA_DIR'] ??
      '${Directory.systemTemp.path}/studio-foundation-demo';
  Directory(root).createSync(recursive: true);
  final programAudioScratchDirectory = '$root/program-audio';
  cleanupStaleProgramAudioScratchDirectory(programAudioScratchDirectory);
  final mediaLibrary = resolveStudioMediaLibrary();
  final workspace = StudioWorkspace.open(
    profile: AppProfile(
      appId: 'studio_demo',
      region: 'local',
      features: {'project.metadata', 'media.local'},
    ),
    mediaLibraryPath: mediaLibrary,
    mediaRootPath: mediaLibrary != null ? '$root/media' : null,
    databasePath: '$root/studio_demo.sqlite',
    tenantId: 'local',
    workspaceId: 'default',
  );
  final workspacePort = WorkspaceProjectCommandPort(workspace);
  final ledgerStore = CollabLedgerFileStore(Directory('$root/collab_sidecars'));
  final collabNamespace = workspace.peerStorageScope;
  final peerSyncBridge = CollabPeerSyncBridge();

  Future<CollabSessionBinding> bindCollabSession(CreationDraft draft) async {
    // draft.id ↔ SQLite projectId. Opening a draft switches the workspace
    // active project away from the bootstrap demo-project so collab edits the
    // same project the user opened — not a side MemoryProjectCommandPort.
    workspace.openOrCreateProject(projectId: draft.id, title: draft.title);
    final port = ProjectCommandCollabPort(WorkspaceProjectCommandPort(workspace));
    final existing = await ledgerStore.read(collabNamespace, draft.id);
    final ledger = CollabLedger(
      namespace: collabNamespace,
      projectId: draft.id,
      onFlush: (snapshot) => ledgerStore.write(snapshot),
    );
    if (existing != null) {
      ledger.restore(existing);
    }
    peerSyncBridge.bindLedger(ledger);
    return CollabSessionBinding(
      port: port,
      ledger: ledger,
      ledgerPersisted: true,
    );
  }

  workspace.openDemo();

  // Product Linux desktop: inject S1 native CPU frame source when .so loads.
  // Web cannot load libstudio_media.so — leave compositor null (honest).
  // Honest gap: native preview_pixels still caps RGBA long edge at 128.
  // liveDocument starts unbound; shell rebinds to workbench nleDocument.
  ProjectDocument Function() composeLiveDocument = () {
    throw const StudioException('S1_WORKBENCH_DOCUMENT_UNBOUND');
  };
  S1ProgramCompositor? programCompositor;
  DesktopWorkbenchSession? boundSession;
  ProductShellProgramAudioEvaluator? programAudioEvaluator;
  if (workspace.media != null) {
    final seq = workspace.current.toJson()['sequences'][0] as Map;
    final canvas = seq['canvas'] as Map;
    // S4: inject studio_text_shaper coverage so caption-bearing program frames
    // draw glyphs in-compositor (not Flutter overlay / libass).
    // Product admission: engineering fontRefs.hash → BlobStore.resolve.
    // Demo STUDIO_CAPTION_FONT / latin fixture is fallback only — not product
    // font admission.
    CaptionCoverageForCaption? coverageForCaption =
        await coverageForCaptionFromProjectFontRefs(
          projectJson: workspace.current.toJson(),
          resolveBlob: workspace.resolveBlob,
        );
    if (coverageForCaption == null) {
      final captionFontBytes = resolveDemoCaptionFontBytes();
      coverageForCaption = captionFontBytes == null
          ? null
          : coverageForCaptionFromFontBytes(
              fontBytes: captionFontBytes,
              fontRef: 'font:demo-latin',
            );
    }
    final media = workspace.media!;
    programCompositor = S1ProgramCompositor(
      canvasWidth: canvas['width'] as int,
      canvasHeight: canvas['height'] as int,
      coverageForCaption: coverageForCaption,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => composeLiveDocument(),
        previewDocumentAt: workspace.previewTimelineDocumentAt,
        admitPictureSamplingDocument:
            workspace.admitWorkbenchMediaForPictureSampling,
      ),
      // Final program frame YUV420 + monitor display via native preview_pixels.
      rgbaToYuv420: media.convertProgramRgbaToYuv420,
      yuv420ToDisplayRgba: media.previewProgramYuv420,
    );
    // Same NativeMedia prepareAudio/mix48k + Pulse path as Foundation.
    // Workbench clips need MediaCacheSource URIs (externalLocator patch).
    programAudioEvaluator = NativeProductShellProgramAudioEvaluator(
      media: media,
      // Prefer content-addressed blobs when the fixed project has
      // originalBlobHash (same preference as picture admit). Without this,
      // prepare falls through to externalLocator and can diverge from the
      // blob picture path after an in-place source overwrite.
      resolveBlobFile: workspace.resolveBlob,
    );
  }

  final audioDiagnosticsBridge = LinuxAudioDiagnosticsLiveBridge();
  final computeTelemetryBridge = ComputeSessionShellTelemetryStreamBridge(
    hostKind: ComputeShellHostKind.desktopDemo,
  );
  final crossDeviceLiveBridge = CrossDeviceDispatchLiveBridge(
    sessionId: workspace.current.projectId,
  )..attachTelemetryStream(
      computeTelemetryBridge.events,
      peersProvider: () => const [],
    );

  final nativeMediaProbe = FfmpegMediaProbe();
  final nativeProxyGenerator = FfmpegProxyGenerator(
    cacheDirectory: '$root/media-cache/proxies',
  );
  final nativeProxyTranscoder = FfmpegProxyTranscoder();
  final nativePreRenderExecutor = FfmpegPreRenderExecutor();
  final nativeMediaPorts = createNativeSchedulerManagedMediaPorts(
    dataRoot: root,
  );

  runApp(
    bool.fromEnvironment('STUDIO_SIGNED_IMPORT_PREVIEW')
        ? SkillImportHost(workspace: workspace)
        : WorkbenchRelinkHostScope(
            scanner: scanLocalDirectoryRecursively,
            cancellableScanner: scanLocalDirectoryRecursivelyCancellable,
            pickDirectory: Platform.isLinux ? pickLocalRelinkDirectory : null,
            child: StudioDesktopShellApp(
            audioDiagnostics: audioDiagnosticsBridge.fallbackStaticBundle,
            audioDiagnosticsListenable:
                audioDiagnosticsBridge.diagnosticsListenable,
            onResetAudioLiveCapture: audioDiagnosticsBridge.resetLiveCapture,
            captionDeliveryDiagnosticsResolver:
                CaptionDeliveryDiagnosticsBuilder.resolveForSession,
            computeTelemetry: computeTelemetryBridge.latestTelemetry,
            computeTelemetryEvents: computeTelemetryBridge.events,
            crossDeviceLiveBundleListenable:
                crossDeviceLiveBridge.bundleListenable,
            onResetCrossDeviceLiveTelemetry:
                crossDeviceLiveBridge.resetLiveTelemetry,
            nativePeerPanel: PeerPanel(
              storageScope: workspace.peerStorageScope,
              lockPath: workspace.peerIdentityLockPath,
              createSession: workspace.createMetadataComputeSession,
              listRecovery: workspace.recoverableMetadataSessions,
              recoverSession: workspace.recoverMetadataSession,
              collabLedger: () => peerSyncBridge.ledger,
              onCollabSyncReady: (peer_sync.CollabPeerSyncHooks hooks) {
                peerSyncBridge.setHooks(
                  CollabPeerSyncHooks(
                    submit: hooks.submit,
                    catchUp: hooks.catchUp,
                    fetchById: hooks.fetchById,
                    fetchPlayById: hooks.fetchPlayById,
                    pushSubscribed: hooks.pushSubscribed,
                  ),
                );
              },
              onCollabSyncCleared: peerSyncBridge.clearHooks,
              onCollabPushProposal: peerSyncBridge.deliverRemote,
              onPlaySendReady: peerSyncBridge.setPlaySend,
              onPlaySendCleared: () =>
                  peerSyncBridge.setPlaySend(null, clearPairedDevice: true),
              onPairedPeerDeviceId: peerSyncBridge.setPairedPeerDeviceId,
              playDeliverHandler: () => peerSyncBridge.playDeliverHandler,
              onPlayEnvelope: peerSyncBridge.deliverPlayEnvelope,
              resolvePlayScopes: (fp, deviceId) =>
                  peerSyncBridge.scopesForPlayDeviceId?.call(deviceId),
              onCatchUpRequested: () async {
                await peerSyncBridge.requestGapCatchUp?.call();
              },
              onConfirmedSyncSeq: (seq) {
                peerSyncBridge.onConfirmedSyncSeq?.call(seq);
              },
            ),
            projectPort: workspacePort,
            bindCollabSession: bindCollabSession,
            peerSyncBridge: peerSyncBridge,
            loadPlaySession: (sessionId) {
              final store = PlaySessionFileStore(Directory('$root/play_sessions'));
              return store.read(sessionId);
            },
            savePlaySession: (sessionId, document) {
              final store = PlaySessionFileStore(Directory('$root/play_sessions'));
              return store.write(sessionId, document);
            },
            mediaProbe: nativeMediaProbe.inspect,
            collectMedia: (
              entry, {
              required String projectRoot,
              bool Function()? isCancelled,
            }) => ProjectSandboxMediaStore(projectRoot: projectRoot)
                .importMediaEntry(entry, isCancelled: isCancelled),
            recoveryStore: _NativeAutosaveRecoveryStoreAdapter(),
            listDirectoryFiles: listLocalDirectoryFiles,
            archivePort: NativeWorkbenchArchivePort(
              defaultProjectRoot: '$root/projects',
              activeProjectRootProvider: () => boundSession?.projectRoot,
            ),
            defaultArchivePath: '$root/archives/studio_project_bundle.zip',
            defaultUnpackDirectory: '$root/archives/unpacked',
            adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory,
            mediaExists: (uri) => File(uri).exists(),
            projectRootForDraft: (draftId) => '$root/projects/$draftId',
            renderQueueStorage: _FileRenderQueueStoragePort(
              unsavedQueuesDir: '$root/unsaved-queues',
            ),
            workspaceLayoutStorage: FileWorkspaceLayoutStoragePort(
              resolveWorkspaceLayoutsFilePath(fallbackRoot: root),
            ),
            interchangeFileSaver: ({
              required String suggestedFileName,
              required String content,
            }) async {
              final dir = Directory('$root/interchange');
              await dir.create(recursive: true);
              final safeName = suggestedFileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
              final file = File('${dir.path}/$safeName');
              await file.writeAsString(content);
              return file.path;
            },
            interchangeFileOpener: ({
              required List<String> allowedExtensions,
            }) async {
              final dir = Directory('$root/interchange');
              if (!await dir.exists()) return null;
              final candidates = <File>[];
              await for (final entity in dir.list()) {
                if (entity is File) {
                  final lower = entity.path.toLowerCase();
                  if (allowedExtensions.isEmpty ||
                      allowedExtensions.any((ext) => lower.endsWith('.${ext.toLowerCase()}'))) {
                    candidates.add(entity);
                  }
                }
              }
              if (candidates.isEmpty) return null;
              candidates.sort((a, b) => b.path.compareTo(a.path));
              return candidates.first.readAsString();
            },
            proxyGenerator: ProjectSandboxProxyGenerator(
              inner: nativeProxyGenerator,
              projectRootProvider: () => boundSession?.projectRoot,
            ),
            filmstripCache: nativeMediaPorts.filmstripPort,
            waveformCache: nativeMediaPorts.waveformPort,
            renderExecutor: FfmpegRenderExecutor(
              outputDirectory: '$root/media-cache/renders',
            ),
            asrTranscriber: LocalWhisperAsrTranscriber(
              defaultModelDir: '/workspace/models/whisper',
            ),
            visionTracker: LocalProcessVisionTracker(
              defaultModelDir: '/workspace/models/vision',
            ),
            portraitMatter: LocalProcessPortraitMatter(
              defaultModelDir: '/workspace/models/matting',
            ),
            voiceEnhancer: LocalProcessVoiceEnhancer(
              defaultModelDir: '/workspace/models/audio',
            ),
            proxyTranscoder: nativeProxyTranscoder,
            preRenderExecutor: nativePreRenderExecutor,
            sceneCutDetector: LocalProcessSceneCutDetector(),
            captionTranslator: LocalProcessCaptionTranslator(),
            renderOutputDirectory: '$root/media-cache/renders',
            renderPayloadExists: (path) async {
              final file = File(path);
              return await file.exists() && await file.length() > 0;
            },
            storage: FileCreationDraftsStorage(
              '${Platform.environment['STUDIO_DRAFTS_DIR'] ?? Platform.environment['XDG_DATA_HOME'] ?? '${Platform.environment['HOME'] ?? root}/.local/share'}/studio/drafts.json',
            ),
            programCompositor: programCompositor,
            programAudioEvaluator: programAudioEvaluator,
            programAudioScratchDirectory: programAudioScratchDirectory,
            // Do not pass StudioWorkspace.current — shell binds workbench.
            onPreviewAssetUriResolverBound: (resolver) {
              workspace.previewAssetUriResolver = resolver;
            },
            onWorkbenchSessionBound: (session) {
              boundSession = session;
              LocalAiBackgroundExecutorRegistry.register(
                session,
                LinuxLocalAiBackgroundExecutor(),
              );
              LocalAiTaskStorageRegistry.register(
                session,
                LinuxLocalAiTaskStorage(
                  directory: Directory('$root/local-ai-tasks'),
                ),
              );
              session.agentOriginalMediaByteReader = ({
                required String draftId,
                required String mediaBinId,
                required String sourceHash,
                required String uri,
              }) async {
                if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sourceHash)) {
                  return null;
                }
                final pr = session.projectRoot;
                if (pr != null && pr.isNotEmpty) {
                  final origDir = Directory('$pr/originals');
                  if (await origDir.exists()) {
                    await for (final entity in origDir.list(followLinks: false)) {
                      if (entity is! File) continue;
                      final base = entity.uri.pathSegments.isEmpty
                          ? ''
                          : entity.uri.pathSegments.last;
                      if (base == sourceHash || base.startsWith('$sourceHash.')) {
                        final bytes = Uint8List.fromList(await entity.readAsBytes());
                        if (bytes.isNotEmpty && agentAudioBytesSha256Hex(bytes) == sourceHash) {
                          return bytes;
                        }
                      }
                    }
                  }
                }
                final localPath = uri.startsWith('file://')
                    ? Uri.tryParse(uri)?.toFilePath()
                    : uri;
                if (localPath != null && localPath.isNotEmpty) {
                  final f = File(localPath);
                  if (await f.exists()) {
                    final bytes = Uint8List.fromList(await f.readAsBytes());
                    if (bytes.isNotEmpty && agentAudioBytesSha256Hex(bytes) == sourceHash) {
                      return bytes;
                    }
                  }
                }
                return null;
              };
              session.captionBurnExecutionWired =
                  programCompositor?.coverageForCaption != null;
              // R4 §3.1, §3.3 & §4: route timeline filmstrip/waveform cache
              // misses through the shared workbench scheduler (single permit,
              // no nested scheduler in FfmpegWaveformPeakExtractor) and
              // register real native BackgroundTaskRunners for all 6 kinds.
              nativeMediaPorts.filmstripPort.bindCoordinator(
                session.professional.backgroundCoordinator,
                ensureSignals: session.ensureBackgroundSchedulerReady,
              );
              nativeMediaPorts.waveformPort.bindCoordinator(
                session.professional.backgroundCoordinator,
                ensureSignals: session.ensureBackgroundSchedulerReady,
              );
              registerNativeBackgroundRunners(
                session: session,
                dataRoot: root,
                mediaProbe: nativeMediaProbe,
                filmstripExtractor: nativeMediaPorts.filmstripExtractor,
                waveformExtractor: nativeMediaPorts.waveformExtractor,
                proxyGenerator: nativeProxyGenerator,
                proxyTranscoder: nativeProxyTranscoder,
                preRenderExecutor: nativePreRenderExecutor,
              );
              // Design 3.9 item 2 (row 241): copy local media-bin files into a
              // job-owned snapshot directory at enqueue, so an in-place
              // overwrite of the source file does not change this export.
              session.professional.exportMediaSnapshotCopier = (uriByAssetId) =>
                  snapshotExportMediaFiles(
                    dataRoot: root,
                    uriByAssetId: uriByAssetId,
                  );
              session.demoProxyDimensionProbe = (path) async {
                final filePath = path.startsWith('file://')
                    ? Uri.parse(path).toFilePath()
                    : path;
                final result = await Process.run('ffprobe', [
                  '-v',
                  'error',
                  '-select_streams',
                  'v:0',
                  '-show_entries',
                  'stream=width,height',
                  '-of',
                  'csv=p=0',
                  filePath,
                ]);
                if (result.exitCode != 0) return null;
                final parts = '${result.stdout}'.trim().split(',');
                if (parts.length < 2) return null;
                final width = int.tryParse(parts[0].trim());
                final height = int.tryParse(parts[1].trim());
                if (width == null || height == null) return null;
                return (width: width, height: height);
              };
            },
            onComposeLiveDocumentBound: (getter) {
              composeLiveDocument = getter;
              // Rebind caption coverage from workbench project fontRefs.
              // Startup resolved workspace.current (demo); that is not the
              // workbench engineering project the monitor samples.
              () async {
                final c = programCompositor;
                if (c == null) return;
                try {
                  final fromRefs = await coverageForCaptionFromProjectFontRefs(
                    projectJson: getter().toJson(),
                    resolveBlob: workspace.resolveBlob,
                  );
                  if (fromRefs != null) {
                    c.coverageForCaption = fromRefs;
                    boundSession?.captionBurnExecutionWired = true;
                    return;
                  }
                } catch (_) {
                  // Keep prior coverage (demo fallback) rather than clearing.
                }
              }();
            },
          ),
    ),
  );
  if (args.contains('--smoke-test')) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      stdout.writeln(
        'STUDIO_SMOKE_OK ${workspace.profile.appId} revision=${workspace.current.revision}',
      );
      workspace.close();
      exit(0);
    });
  }
}

final class _FileRenderQueueStoragePort implements RenderQueueStoragePort {
  _FileRenderQueueStoragePort({required this.unsavedQueuesDir});

  final String unsavedQueuesDir;

  String _safeDraftId(String draftId) =>
      draftId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  File _savedFile(String projectRoot) => File('$projectRoot/render_queue.json');

  File _unsavedFile(String draftId) =>
      File('$unsavedQueuesDir/${_safeDraftId(draftId)}.json');

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) {
    if (projectRoot != null && projectRoot.isNotEmpty) {
      return RenderQueueStorageMode.savedProjectFile;
    }
    return RenderQueueStorageMode.unsavedLocalTemp;
  }

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    if (projectRoot != null && projectRoot.isNotEmpty) {
      final saved = _savedFile(projectRoot);
      if (await saved.exists()) {
        return saved.readAsString();
      }
      if (savedProjectOnly) return null;
    }
    if (savedProjectOnly) return null;
    final temp = _unsavedFile(draftId);
    if (await temp.exists()) {
      return temp.readAsString();
    }
    return null;
  }

  @override
  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  }) async {
    final target = (projectRoot != null && projectRoot.isNotEmpty)
        ? _savedFile(projectRoot)
        : _unsavedFile(draftId);
    await target.parent.create(recursive: true);
    await target.writeAsString(jsonText);
  }

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) async {
    if (projectRoot.isEmpty) return false;
    final temp = _unsavedFile(draftId);
    if (!await temp.exists()) return false;
    final content = await temp.readAsString();
    final saved = _savedFile(projectRoot);
    await saved.parent.create(recursive: true);
    await saved.writeAsString(content);
    await temp.delete();
    return true;
  }
}

final class _NativeAutosaveRecoveryStoreAdapter
    implements AutosaveRecoveryStorePort {
  _NativeAutosaveRecoveryStoreAdapter() : _store = NativeAutosaveRecoveryFileStore();

  final NativeAutosaveRecoveryFileStore _store;

  @override
  Future<void> saveRecords({
    required String draftId,
    String? projectRoot,
    required List<WorkbenchAutosaveRecord> records,
  }) async {
    if (projectRoot == null || projectRoot.trim().isEmpty) return;
    await _store.saveRawRecords(
      draftId: draftId,
      projectRoot: projectRoot,
      records: [for (final r in records) r.toJson()],
    );
  }

  @override
  Future<AutosaveRecoveryLoadResult> loadRecords({
    required String draftId,
    String? projectRoot,
  }) async {
    if (projectRoot == null || projectRoot.trim().isEmpty) {
      return const AutosaveRecoveryLoadResult(records: []);
    }
    final raw = await _store.loadRawRecords(
      draftId: draftId,
      projectRoot: projectRoot,
    );
    return AutosaveRecoveryLoadResult(
      records: [for (final m in raw) WorkbenchAutosaveRecord.fromJson(m)],
    );
  }
}

final class _SchedulerManagedFilmstripRunner implements BackgroundTaskRunner {
  _SchedulerManagedFilmstripRunner({
    required this.session,
    required this.extractor,
  });

  final DesktopWorkbenchSession session;
  final FfmpegFilmstripExtractor extractor;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final source = _resolveSource(session, context.job);
    if (source == null) {
      throw const MediaCacheException('MEDIA_OFFLINE');
    }
    context.cancellationToken.addListener(
      () => extractor.cancelFilmstrip(context.job.jobId),
    );
    context.reportIndeterminateProgress(stage: 'extracting_filmstrip');
    final frameCount =
        int.tryParse(context.job.metadata['frameCount'] ?? '') ?? 6;
    await extractor.read(
      FilmstripRequest(
        source,
        frameCount: frameCount.clamp(1, 64),
        requestId: context.job.jobId,
      ),
    );
    context.reportProgress(1.0, stage: 'completed');
    return BackgroundTaskRunResult(outputFingerprint: context.job.fingerprint);
  }
}

final class _SchedulerManagedWaveformRunner implements BackgroundTaskRunner {
  _SchedulerManagedWaveformRunner({
    required this.session,
    required this.extractor,
  });

  final DesktopWorkbenchSession session;
  final FfmpegWaveformPeakExtractor extractor;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final source = _resolveSource(session, context.job);
    if (source == null) {
      throw const MediaCacheException('MEDIA_OFFLINE');
    }
    context.cancellationToken.addListener(
      () => extractor.cancelSource(source.sourceHash),
    );
    context.reportIndeterminateProgress(stage: 'extracting_waveform');
    await extractor.read(source);
    context.reportProgress(1.0, stage: 'completed');
    return BackgroundTaskRunResult(outputFingerprint: context.job.fingerprint);
  }
}

MediaCacheSource? _resolveSource(
  DesktopWorkbenchSession session,
  BackgroundMediaJob job,
) {
  final sources = session.mediaSources;
  final sourceId = job.metadata['sourceId'] ?? job.metadata['assetId'];
  if (sourceId != null && sources.containsKey(sourceId)) {
    return sources[sourceId];
  }
  final hash = job.metadata['sourceHash'];
  if (hash != null) {
    for (final s in sources.values) {
      if (s.sourceHash == hash) return s;
    }
  }
  return null;
}


/// Creates the native timeline filmstrip & waveform cache ports wired with
/// `managedByScheduler: true` (and without injecting a nested shared scheduler
/// into [FfmpegWaveformPeakExtractor]) so cache hits return immediately and
/// misses route through the shared workbench scheduler with a single permit.
({
  FfmpegFilmstripExtractor filmstripExtractor,
  FfmpegWaveformPeakExtractor waveformExtractor,
  SchedulerManagedFilmstripCachePort filmstripPort,
  SchedulerManagedWaveformCachePort waveformPort,
}) createNativeSchedulerManagedMediaPorts({required String dataRoot}) {
  final filmstripExtractor = FfmpegFilmstripExtractor(
    cacheDirectory: '$dataRoot/media-cache/frames',
    managedByScheduler: true,
  );
  final waveformExtractor = FfmpegWaveformPeakExtractor(
    cacheDirectory: '$dataRoot/media-cache/peaks',
    managedByScheduler: true,
  );
  return (
    filmstripExtractor: filmstripExtractor,
    waveformExtractor: waveformExtractor,
    filmstripPort: SchedulerManagedFilmstripCachePort(
      extractor: filmstripExtractor,
    ),
    waveformPort: SchedulerManagedWaveformCachePort(
      extractor: waveformExtractor,
    ),
  );
}

/// Registers real native [BackgroundTaskRunner] implementations for all 6
/// native background task kinds required by R4 §3.1 & §4:
/// `sourceProbe`, `filmstrip`, `waveform`, `highResProxy`, `smartPreRender`,
/// and `captionDelivery` (archive is registered via StreamingArchivePanel).
void registerNativeBackgroundRunners({
  required DesktopWorkbenchSession session,
  required String dataRoot,
  FfmpegMediaProbe? mediaProbe,
  FfmpegFilmstripExtractor? filmstripExtractor,
  FfmpegWaveformPeakExtractor? waveformExtractor,
  FfmpegProxyGenerator? proxyGenerator,
  FfmpegProxyTranscoder? proxyTranscoder,
  FfmpegPreRenderExecutor? preRenderExecutor,
  FfmpegEffectChainProcessor? effectChainProcessor,
}) {
  final probe = mediaProbe ?? FfmpegMediaProbe();
  final frames =
      filmstripExtractor ??
      FfmpegFilmstripExtractor(
        cacheDirectory: '$dataRoot/media-cache/frames',
        managedByScheduler: true,
      );
  final peaks =
      waveformExtractor ??
      FfmpegWaveformPeakExtractor(
        cacheDirectory: '$dataRoot/media-cache/peaks',
        managedByScheduler: true,
      );
  final proxyGen =
      proxyGenerator ??
      FfmpegProxyGenerator(cacheDirectory: '$dataRoot/media-cache/proxies');
  final proxyTx = proxyTranscoder ?? FfmpegProxyTranscoder();
  final preRender = preRenderExecutor ?? FfmpegPreRenderExecutor();
  final effectChain =
      effectChainProcessor ??
      FfmpegEffectChainProcessor(
        outputDirectory: '$dataRoot/media-cache/effect-chains',
      );
  session.professional.setEffectChainProcessor(effectChain);

  session.professional.registerProductionRunners(
    sourceProbeRunner: _SchedulerManagedSourceProbeRunner(mediaProbe: probe),
    filmstripRunner: _SchedulerManagedFilmstripRunner(
      session: session,
      extractor: frames,
    ),
    waveformRunner: _SchedulerManagedWaveformRunner(
      session: session,
      extractor: peaks,
    ),
    highResProxyRunner: _SchedulerManagedHighResProxyRunner(
      session: session,
      proxyTranscoder: proxyTx,
      proxyGenerator: proxyGen,
      proxyOutputDir: '$dataRoot/media-cache/proxies',
    ),
    smartPreRenderRunner: _SchedulerManagedSmartPreRenderRunner(
      session: session,
      preRenderExecutor: preRender,
      preRenderOutputDir: '$dataRoot/media-cache/prerenders',
    ),
    captionDeliveryRunner: _SchedulerManagedCaptionDeliveryRunner(
      session: session,
    ),
  );
}

final class _SchedulerManagedSourceProbeRunner implements BackgroundTaskRunner {
  _SchedulerManagedSourceProbeRunner({required this.mediaProbe});

  final FfmpegMediaProbe mediaProbe;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final path = context.job.metadata['path'];
    if (path == null || path.isEmpty) {
      throw const MediaCacheException('MEDIA_OFFLINE');
    }
    context.reportIndeterminateProgress(stage: 'probing_media');
    final entry = await mediaProbe.inspect(path);
    context.reportProgress(1.0, stage: 'completed');
    return BackgroundTaskRunResult(
      outputFingerprint: context.job.fingerprint,
      metadata: {
        'assetId': entry.id,
        'sourceHash': entry.source.sourceHash,
      },
    );
  }
}

final class _SchedulerManagedHighResProxyRunner
    implements BackgroundTaskRunner {
  _SchedulerManagedHighResProxyRunner({
    required this.session,
    required this.proxyTranscoder,
    required this.proxyGenerator,
    required this.proxyOutputDir,
  });

  final DesktopWorkbenchSession session;
  final FfmpegProxyTranscoder proxyTranscoder;
  final FfmpegProxyGenerator proxyGenerator;
  final String proxyOutputDir;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final assetId = context.job.metadata['assetId'];
    final modeName = context.job.metadata['mode'];
    if (assetId != null && modeName != null) {
      final matches = session.media.where((e) => e.id == assetId);
      if (matches.isEmpty) {
        throw const MediaCacheException('MEDIA_OFFLINE');
      }
      final mode = ProxyMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ProxyMode.half,
      );
      context.reportIndeterminateProgress(stage: 'generating_proxy');
      final startRoot = session.projectRoot?.trim();
      var artifact = await proxyGenerator.generate(matches.first, mode);
      if (startRoot != null &&
          startRoot.isNotEmpty &&
          session.projectRoot?.trim() == startRoot) {
        artifact = await ProjectSandboxMediaStore(projectRoot: startRoot)
            .importProxyArtifact(
              artifact,
              isCancelled: () => context.cancellationToken.isCanceled,
            );
      }
      context.reportProgress(1.0, stage: 'completed');
      return BackgroundTaskRunResult(
        outputFingerprint: context.job.fingerprint,
        metadata: {'outputPath': artifact.uri},
      );
    }

    final sourcePath =
        context.job.metadata['sourcePath'] ?? session.demoProxySourcePath;
    if (sourcePath == null || sourcePath.isEmpty) {
      throw const MediaCacheException('MEDIA_OFFLINE');
    }
    final width =
        int.tryParse(context.job.metadata['outputWidth'] ?? '') ??
        session.demoProxySourceWidth;
    final height =
        int.tryParse(context.job.metadata['outputHeight'] ?? '') ??
        session.demoProxySourceHeight;
    final plan =
        session.lastHighResProxyPlan ??
        const HighResProxyPolicy().plan(
          sourceHash:
              context.job.metadata['sourceHash'] ??
              '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          width: width,
          height: height,
          preferredTier: HighResProxyTier.proxy720p,
        );
    if (plan == null) {
      return BackgroundTaskRunResult(outputFingerprint: context.job.fingerprint);
    }
    final outPath =
        context.job.metadata['outputPath'] ??
        '$proxyOutputDir/proxy_${plan.cacheKey}.mp4';
    context.reportIndeterminateProgress(stage: 'transcoding_proxy');
    final result = await proxyTranscoder.transcode(
      sourcePath: sourcePath,
      outputPath: outPath,
      plan: plan,
      onProgress: (p) => context.reportProgress(p, stage: 'transcoding_proxy'),
      shouldCancel: () => context.cancellationToken.isCanceled,
    );
    if (!result.cancelled) {
      context.reportProgress(1.0, stage: 'completed');
    }
    return BackgroundTaskRunResult(
      outputFingerprint: context.job.fingerprint,
      metadata: {'outputPath': result.outputPath},
    );
  }
}

final class _SchedulerManagedSmartPreRenderRunner
    implements BackgroundTaskRunner {
  _SchedulerManagedSmartPreRenderRunner({
    required this.session,
    required this.preRenderExecutor,
    required this.preRenderOutputDir,
  });

  final DesktopWorkbenchSession session;
  final FfmpegPreRenderExecutor preRenderExecutor;
  final String preRenderOutputDir;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final segId = context.job.metadata['segmentId'];
    final sourcePath =
        context.job.metadata['sourcePath'] ?? session.demoPreRenderSourcePath;
    if (sourcePath == null || sourcePath.isEmpty || segId == null) {
      throw const MediaCacheException('MEDIA_OFFLINE');
    }
    final matches = session.preRenderSegments.where((s) => s.id == segId);
    if (matches.isEmpty) {
      throw const MediaCacheException('MEDIA_OFFLINE');
    }
    final seg = matches.first;
    final outPath =
        context.job.metadata['outputPath'] ??
        '$preRenderOutputDir/prerender_${seg.id}.mp4';
    context.reportIndeterminateProgress(stage: 'prerendering_segment');
    final result = await preRenderExecutor.renderSegment(
      sourcePath: sourcePath,
      segment: seg,
      outputPath: outPath,
      onProgress: (p) =>
          context.reportProgress(p, stage: 'prerendering_segment'),
      shouldCancel: () => context.cancellationToken.isCanceled,
    );
    if (!result.cancelled) {
      context.reportProgress(1.0, stage: 'completed');
    }
    return BackgroundTaskRunResult(
      outputFingerprint: context.job.fingerprint,
      metadata: {'outputPath': result.outputPath},
    );
  }
}

final class _SchedulerManagedCaptionDeliveryRunner
    implements BackgroundTaskRunner {
  _SchedulerManagedCaptionDeliveryRunner({required this.session});

  final DesktopWorkbenchSession session;

  @override
  bool get supportsCooperativePause => false;

  @override
  Future<BackgroundTaskRunResult> run(BackgroundTaskContext context) async {
    final format = context.job.metadata['format'] ?? 'srt';
    context.reportProgress(0.5, stage: 'building_caption_bundle');
    // Sidecar delivery only; captionBurnExecutionWired remains false.
    // Execute directly without re-enqueuing a nested captionDelivery job.
    session.professional.executeScheduledSubtitleBundleExport(format);
    context.reportProgress(1.0, stage: 'completed');
    return BackgroundTaskRunResult(
      outputFingerprint: context.job.fingerprint,
      metadata: {'format': format},
    );
  }
}
