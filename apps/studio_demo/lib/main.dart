import 'dart:io';

import 'package:studio_media_cache/studio_media_cache_io.dart';

import 'skill_import_host.dart';
import 'creation_drafts_file_storage.dart';
import 'linux_hw_codec_probe_delegate.dart';

import 'package:flutter/widgets.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/collab_peer_sync_bridge.dart';
import 'package:studio_peer_io/collab_peer_sync_bridge.dart' as peer_sync;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_peer_ui/studio_peer_ui.dart';
import 'package:studio_peer_io/sidecar_store.dart';

void main(List<String> args) {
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
  final workspace = StudioWorkspace.open(
    profile: AppProfile(
      appId: 'studio_demo',
      region: 'local',
      features: {'project.metadata', 'media.local'},
    ),
    mediaLibraryPath: Platform.environment['STUDIO_MEDIA_LIBRARY'],
    mediaRootPath: Platform.environment.containsKey('STUDIO_MEDIA_LIBRARY')
        ? '$root/media'
        : null,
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

  runApp(
    bool.fromEnvironment('STUDIO_SIGNED_IMPORT_PREVIEW')
        ? SkillImportHost(workspace: workspace)
        : StudioDesktopShellApp(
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
            mediaProbe: FfmpegMediaProbe().inspect,
            mediaExists: (uri) => File(uri).exists(),
            proxyGenerator: FfmpegProxyGenerator(
              cacheDirectory: '$root/media-cache/proxies',
            ),
            filmstripCache: FfmpegFilmstripExtractor(
              cacheDirectory: '$root/media-cache/frames',
            ),
            waveformCache: FfmpegWaveformPeakExtractor(
              cacheDirectory: '$root/media-cache/peaks',
            ),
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
            proxyTranscoder: FfmpegProxyTranscoder(),
            preRenderExecutor: FfmpegPreRenderExecutor(),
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
