import 'dart:typed_data';
export 'resource_preservation.dart';
import 'resource_preservation.dart';

import 'package:studio_store/proxy_resources.dart';

import 'frame_proxy.dart';
export 'frame_proxy.dart' show TimelinePreviewFrame;
import 'preview_cache.dart';
export 'preview_cache.dart';
export 's1_native_cpu_frame_source.dart';
import 'clip_retime_source_override.dart';
export 'clip_retime_source_override.dart';
export 'caption_shaper_coverage.dart';
import 'caption_shaper_coverage.dart';
export 'explicit_source_caption_crop_preview.dart';
import 'explicit_source_caption_crop_preview.dart';
import 's1_native_cpu_frame_source.dart';
import 's5_mask_png_decoder.dart';
import 's5_still_rgba_png_decoder.dart';
export 'product_shell_program_audio_evaluator.dart';
export 'src/audio/i023_pulse_underrun_phase_classifier.dart';
export 'src/audio/i023_pulse_multi_run_soak_evaluator.dart';

import 'package:studio_peer_io/compute_session.dart';
export 'package:studio_peer_io/compute_session.dart';

import 'dart:convert';
import 'dart:async';

import 'autosave_scheduler.dart';
import 'save_coordinator.dart';
export 'autosave_scheduler.dart';
export 'save_coordinator.dart' show SaveHandle, SaveReceipt;

import 'dart:io';

import 'export_post_compose_io.dart';

import 'package:studio_store/blob_store.dart';
import 'package:studio_store/atomic_file.dart';
import 'package:studio_store/project_archive.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_store/studio_store.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:uuid/uuid.dart';
export 'package:studio_contracts/studio_contracts.dart';
export 'package:studio_document/studio_document.dart';
export 'package:studio_harness/studio_harness.dart';

export 'ports.dart';
export 'workspace_timeline_edit_port.dart';

export 'package:studio_store/blob_store.dart' show LocalFileGrant;
export 'package:studio_media/studio_media.dart' show NativeMedia;

part 'edit_gesture.dart';
part 'edit_session.dart';
part 'clipboard_workspace.dart';

final class CaptionSidecarWrite {
  CaptionSidecarWrite(this.revision, this.export);
  final BigInt revision;
  final CaptionExport export;
  Set<String> get warnings => export.warnings;
}

/// Composition root for both hosts. No media, model, payment or upload port is
/// implicitly installed. All mutating calls use the same repository coordinator.
final class StudioWorkspace {
  StudioWorkspace.open({
    required this.profile,
    required String databasePath,
    required String tenantId,
    required String workspaceId,
    String? mediaLibraryPath,
    String? mediaRootPath,
    bool allowUnqualifiedSqliteForDevelopment = false,
  }) : _databasePath = File(databasePath).absolute.uri
           .normalizePath()
           .toFilePath(),
       _repository = DocumentRepository.open(
         databasePath,
         profile.namespace(tenantId, workspaceId),
         allowUnqualifiedSqliteForDevelopment:
             allowUnqualifiedSqliteForDevelopment,
       ) {
    try {
      if ((mediaLibraryPath == null) != (mediaRootPath == null)) {
        throw const StudioException('MEDIA_CONFIGURATION_INCOMPLETE');
      }
      if (mediaLibraryPath != null && mediaRootPath != null) {
        _blobs = BlobStore(Directory(mediaRootPath), _repository.namespace);
        _blobs!.noteDatabaseUsage(_databasePath);
        _media = NativeMedia.open(mediaLibraryPath, _repository.namespace);
        _saves = SaveCoordinator(_repository, _blobs!);
      }
    } catch (_) {
      _repository.close();
      rethrow;
    }
  }
  final AppProfile profile;
  final String _databasePath;
  final Set<String> _selectedInputs = {};
  final DocumentRepository _repository;
  final _uuid = const Uuid();

  /// Production editing entity IDs, shared with persistent-store allocation.
  String newEntityId() => _uuid.v7();
  WriterToken? _writer;
  EditGesture? _editGesture;
  EditSession? _editSession;
  ClipboardPayload? _clipboard;
  BlobStore? _blobs;
  NativeMedia? _media;
  AutosaveScheduler? _autosave;
  SaveCoordinator? _saves;

  /// Side-channel local media paths for picture sampling when the sampled
  /// project asset has no CAS blob (workbench NLE adapter: status missing,
  /// originalBlobHash null). Not persisted, and never written into
  /// asset.externalLocator (schema Id cannot hold a filesystem path).
  String? Function(String assetId)? previewAssetUriResolver;
  String _activeProjectId = 'demo-project';
  int _exportCancelEpoch = 0;
  bool _closed = false;
  final _persistenceEvents = StreamController<void>.broadcast(sync: true);
  Stream<void> get persistenceEvents => _persistenceEvents.stream;
  Object? get checkpointError => _autosave?.lastError;
  void _notifyPersistence() {
    if (!_closed) _persistenceEvents.add(null);
  }

  void _captureCheckpoint() {
    _repository.captureCheckpoint(_writer!);
    _notifyPersistence();
  }

  void _durableCommit() {
    _autosave?.onDurableCommit();
    _notifyPersistence();
  }

  NativeMedia? get media => _media;

  /// Resolve a content-addressed blob (e.g. engineering fontRefs.hash) from CAS.
  /// Throws [StudioException] MISSING_MEDIA / BLOB_HASH_MISMATCH when absent.
  Future<File> resolveBlob(String hash) async {
    if (_blobs == null) {
      throw const StudioException('MEDIA_CONFIGURATION_INCOMPLETE');
    }
    return _blobs!.resolve(hash);
  }

  /// Place verified bytes into the workspace CAS (restore / font admission).
  Future<void> putVerifiedBlob(String hash, List<int> bytes) async {
    if (_blobs == null) {
      throw const StudioException('MEDIA_CONFIGURATION_INCOMPLETE');
    }
    await _blobs!.putVerifiedBytes(hash, bytes);
  }

  List<int>? receivedPeerBlob(String hash) {
    _requireMetadata();
    return _repository.receivedPeerBlob(hash);
  }

  String get peerStorageScope => _repository.namespace.key;
  // flutter_secure_storage_linux mutates an app-wide aggregate item. All
  // namespace identities must share this OS-user-root lock, not lock per key.
  String get peerIdentityLockPath =>
      '${Directory.systemTemp.path}/studio-peer-identity-store-${contentHash({'userRoot': Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? Directory.systemTemp.path}).substring(7)}.lock';
  ComputeSessionCoordinator createMetadataComputeSession(String sessionId) {
    _requireMetadata();
    return ComputeSessionCoordinator(
      _repository,
      _activeProjectId,
      id: sessionId,
    );
  }

  List<Map<String, dynamic>> recoverableMetadataSessions(
    String ownerFingerprint,
  ) {
    _requireMetadata();
    return _repository.metadataSessions(_activeProjectId, ownerFingerprint);
  }

  ComputeSessionCoordinator recoverMetadataSession(
    String sessionId,
    String planHash,
    String ownerFingerprint,
  ) {
    _requireMetadata();
    return ComputeSessionCoordinator.recover(
      _repository,
      _activeProjectId,
      sessionId: sessionId,
      planHash: planHash,
      ownerFingerprint: ownerFingerprint,
    );
  }

  String get projectId => _activeProjectId;
  void _requireMetadata() {
    if (!profile.features.contains('project.metadata')) {
      throw const StudioException('CAPABILITY_UNAVAILABLE');
    }
  }

  ProjectDocument openDemo() {
    _cancelActiveGesture();
    _cancelActiveEditSession();
    _clipboard = null;
    clearPreviewProxies();
    _requireMetadata();
    _activeProjectId = _repository.selectedProjectId ?? 'demo-project';
    var project = _repository.read(_activeProjectId);
    if (project == null) {
      project = ProjectDocument.empty(
        namespace: _repository.namespace,
        projectId: 'demo-project',
        title: 'Untitled',
      );
      _repository.create(project);
    }
    _repository.selectProject(project.projectId);
    _writer = _repository.acquireWriter(
      project.projectId,
      _uuid.v7(),
      expectedEpoch: _repository.writerEpoch(project.projectId),
    );
    _autosave?.dispose();
    _autosave = AutosaveScheduler(
      checkpoint: _captureCheckpoint,
      onError: (_) => _notifyPersistence(),
    );
    _repository.captureCheckpoint(_writer!);
    return project;
  }

  /// Open or create the SQLite project that corresponds to a creation-hub draft.
  /// [projectId] is the draft id so collab edits the same project the user opened,
  /// not a side empty MemoryProjectCommandPort and not an unrelated demo-project.
  ProjectDocument openOrCreateProject({
    required String projectId,
    required String title,
  }) {
    _cancelActiveGesture();
    _cancelActiveEditSession();
    _clipboard = null;
    clearPreviewProxies();
    _requireMetadata();
    requireId(projectId);
    var project = _repository.read(projectId);
    if (project == null) {
      project = ProjectDocument.empty(
        namespace: _repository.namespace,
        projectId: projectId,
        title: title,
      );
      _repository.create(project);
    }
    _activeProjectId = project.projectId;
    _repository.selectProject(project.projectId);
    _writer = _repository.acquireWriter(
      project.projectId,
      _uuid.v7(),
      expectedEpoch: _repository.writerEpoch(project.projectId),
    );
    _autosave?.dispose();
    _autosave = AutosaveScheduler(
      checkpoint: _captureCheckpoint,
      onError: (_) => _notifyPersistence(),
    );
    _repository.captureCheckpoint(_writer!);
    return current;
  }

  ProjectDocument get current => _repository.read(_activeProjectId)!;
  bool get canUndo =>
      _repository.commandHistory(_activeProjectId).undoCommandId != null;
  bool get canRedo =>
      _repository.commandHistory(_activeProjectId).redoUndoCommandId != null;
  ProjectDocument rename(String title, {required BigInt expectedRevision}) {
    if (_editSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    stopTimelinePlayback();
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final id = _uuid.v7();
    _repository.rename(
      writer: _writer!,
      commandId: id,
      receiptKey: id,
      expectedRevision: expectedRevision,
      title: title,
    );
    final result = current;
    if (result.revision != expectedRevision) _durableCommit();
    return result;
  }

  ProjectDocument undo({required BigInt expectedRevision}) {
    if (_editSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    stopTimelinePlayback();
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final target = _repository.commandHistory(_activeProjectId).undoCommandId;
    if (target == null) throw const StudioException('NOTHING_TO_UNDO');
    final id = _uuid.v7();
    _repository.undoCommand(
      writer: _writer!,
      commandId: id,
      receiptKey: id,
      expectedRevision: expectedRevision,
      targetCommandId: target,
    );
    final result = current;
    if (result.revision != expectedRevision) _durableCommit();
    return result;
  }

  List<Map<String, String>> get commandLog {
    _requireMetadata();
    return _repository.listCommands(_activeProjectId);
  }

  ProjectDocument invertCommand(
    String targetCommandId, {
    required BigInt expectedRevision,
  }) {
    if (_editSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    stopTimelinePlayback();
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    requireId(targetCommandId);
    final id = _uuid.v7();
    _repository.invertCommand(
      writer: _writer!,
      commandId: id,
      receiptKey: id,
      expectedRevision: expectedRevision,
      targetCommandId: targetCommandId,
    );
    final result = current;
    if (result.revision != expectedRevision) _durableCommit();
    return result;
  }

  ProjectDocument redo({required BigInt expectedRevision}) {
    if (_editSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    stopTimelinePlayback();
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final target = _repository
        .commandHistory(_activeProjectId)
        .redoUndoCommandId;
    if (target == null) throw const StudioException('NOTHING_TO_REDO');
    final id = _uuid.v7();
    _repository.redoCommand(
      writer: _writer!,
      commandId: id,
      receiptKey: id,
      expectedRevision: expectedRevision,
      undoCommandId: target,
    );
    final result = current;
    if (result.revision != expectedRevision) _durableCommit();
    return result;
  }

  void _requireMedia() {
    _requireMetadata();
    if (_media == null || _blobs == null) {
      throw const StudioException('MEDIA_ADAPTER_NOT_INSTALLED');
    }
    if (!profile.features.contains('media.local')) {
      throw const StudioException('CAPABILITY_UNAVAILABLE');
    }
  }

  ProjectDocument edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) {
    if (operation is AppendVideoAsset ||
        operation is AttachPreviewProxies ||
        operation is DiscardPreviewProxies) {
      throw const StudioException('CONTROLLED_IMPORT_REQUIRED');
    }
    return _commitImportedEdit(operation, expectedRevision: expectedRevision);
  }

  ProjectDocument _commitImportedEdit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) {
    if (_editSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    stopTimelinePlayback();
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final id = _uuid.v7();
    final before = current;
    if (operation is CommitNestedWriteback) {
      if (_blobs == null) {
        throw const StudioException('RESOURCE_BYTES_MISSING', 'snapshot');
      }
      final bytes = utf8.encode(before.canonicalJson);
      _blobs!.putVerifiedBytesSync(rawBytesHash(bytes), bytes);
    }
    _repository.edit(
      writer: _writer!,
      commandId: id,
      receiptKey: id,
      expectedRevision: expectedRevision,
      operation: operation,
    );
    final result = current;
    if (result.revision != expectedRevision) _durableCommit();
    return result;
  }

  Future<ProjectDocument> importVideo(
    LocalFileGrant grant, {
    required BigInt expectedRevision,
    bool acknowledgeVideoOnly = false,
    bool matchEmptySequence = true,
  }) async {
    _requireMedia();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final projectId = _activeProjectId, writer = _writer;
    return _blobs!.withMaintenanceLease(() async {
      if (_closed ||
          _activeProjectId != projectId ||
          !identical(_writer, writer)) {
        throw const StudioException('PROJECT_CHANGED');
      }
      _selectedInputs.add(grant.file.resolveSymbolicLinksSync());
      final blob = await _blobs!.importFile(grant);
      if (_closed ||
          _activeProjectId != projectId ||
          !identical(_writer, writer)) {
        throw const StudioException('PROJECT_CHANGED');
      }
      return _appendImportedVideo(
        blob,
        name: grant.file.uri.pathSegments.last,
        expectedRevision: expectedRevision,
        acknowledgeVideoOnly: acknowledgeVideoOnly,
        matchEmptySequence: matchEmptySequence,
      );
    });
  }

  Future<ProjectDocument> adoptPeerVideo(
    String rawHash, {
    required String commandId,
    required BigInt expectedRevision,
    bool acknowledgeVideoOnly = false,
    bool matchEmptySequence = true,
  }) async {
    _requireMedia();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final projectId = _activeProjectId, writer = _writer;
    final inputHash = contentHash({
      'rawHash': rawHash,
      'expectedRevision': expectedRevision.toString(),
      'acknowledgeVideoOnly': acknowledgeVideoOnly,
      'matchEmptySequence': matchEmptySequence,
    });
    return _blobs!.withMaintenanceLease(() async {
      if (_closed ||
          _activeProjectId != projectId ||
          !identical(_writer, writer)) {
        throw const StudioException('PROJECT_CHANGED');
      }
      if (_repository.peerAdoptionAlreadyApplied(
        _writer!,
        commandId,
        inputHash,
      )) {
        return current;
      }
      final bytes = _repository.receivedPeerBlob(rawHash);
      if (bytes == null) throw const StudioException('PEER_BLOB_NOT_RECEIVED');
      final hash = 'sha256:$rawHash';
      await _blobs!.putVerifiedBytes(hash, bytes);
      final file = await _blobs!.resolve(hash);
      if (_activeProjectId != projectId ||
          _closed ||
          !identical(_writer, writer)) {
        throw const StudioException('PROJECT_CHANGED');
      }
      return _appendImportedVideo(
        ImportedBlob(hash, bytes.length, file),
        name: 'Peer-${rawHash.substring(0, 12)}.mp4',
        expectedRevision: expectedRevision,
        acknowledgeVideoOnly: acknowledgeVideoOnly,
        matchEmptySequence: matchEmptySequence,
        adoptionId: commandId,
        adoptionInputHash: inputHash,
      );
    });
  }

  Future<ProjectDocument> _appendImportedVideo(
    ImportedBlob blob, {
    required String name,
    required BigInt expectedRevision,
    required bool acknowledgeVideoOnly,
    required bool matchEmptySequence,
    String? adoptionId,
    String? adoptionInputHash,
  }) async {
    final projectId = _activeProjectId, writer = _writer;
    final probe = await _media!.probeAsync(blob.file);
    if (_activeProjectId != projectId ||
        _closed ||
        !identical(_writer, writer)) {
      throw const StudioException('PROJECT_CHANGED');
    }
    final rawStreams = probe['streams'] as List;
    if (rawStreams.any((v) => v['type'] == 'audio') && !acknowledgeVideoOnly) {
      throw const StudioException('AUDIO_IMPORT_REQUIRES_VIDEO_ONLY_ACK');
    }
    final assetId = _uuid.v7(), rightsId = _uuid.v7();
    final streams = rawStreams
        .map((v) => streamDocument(v as Map<String, dynamic>, assetId: assetId))
        .toList();
    final asset = {
      'id': assetId,
      'version': '1',
      'name': name,
      'kind': 'video',
      'originalBlobHash': blob.hash,
      'externalLocator': null,
      'streams': streams,
      'proxyRefs': [],
      'rightsId': rightsId,
      'contentFingerprint': blob.hash,
      'status': 'ready',
    };
    final rights = {
      'id': rightsId,
      'kind': 'license',
      'assetIds': [assetId],
      'holder': 'unknown',
      'statement': 'No license evidence supplied; allow_with_warning. No rights verification claimed.',
      'evidenceBlobHash': null,
      'providerTermsRef': null,
      'allowedUses': [],
      'territories': [],
      'expiresAt': null,
      'consentId': null,
      'verified': false,
    };
    final operation = AppendVideoAsset(
      asset: asset,
      blob: blob.toJson(),
      rights: rights,
      clipId: _uuid.v7(),
      matchEmptySequence: matchEmptySequence,
    );
    if (adoptionId == null) {
      return _commitImportedEdit(operation, expectedRevision: expectedRevision);
    }
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final changed = _repository.commitPeerAdoption(
      writer: _writer!,
      id: adoptionId,
      inputHash: adoptionInputHash!,
      expectedRevision: expectedRevision,
      operation: operation,
    );
    if (changed) _durableCommit();
    return current;
  }

  void clearPreviewProxies() {
    stopTimelinePlayback();
    sourcePreviewCache.clear();
  }

  Map<String, dynamic> namespaceStorageInventory() {
    _requireMedia();
    return _blobs!.namespaceInventory();
  }

  Future<Map<String, dynamic>> configureNamespaceDiskBudget(
    String? bytes, {
    required bool confirmed,
  }) {
    _requireMedia();
    return _blobs!.configureNamespaceBudget(
      bytes,
      databasePath: _databasePath,
      confirmed: confirmed,
    );
  }

  List<Map<String, dynamic>> checkpointRetentionAuditHistory() {
    _requireMedia();
    return _repository.checkpointPruneAuditHistory(_activeProjectId);
  }

  WriterToken _retentionWriter() {
    _requireMedia();
    final writer = _writer;
    if (writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    return writer;
  }

  Future<Map<String, dynamic>> reviewCheckpointRetention() async {
    final writer = _retentionWriter(), revision = current.revision;
    return _blobs!.withMaintenanceLease(() async {
      _blobs!.requireExclusiveRepairDatabase(_databasePath);
      return _repository.reviewCheckpointPruning(writer, revision);
    });
  }

  Future<void> configureCheckpointRetention(
    int? keepLatest, {
    required bool confirmed,
  }) async {
    final writer = _retentionWriter(), revision = current.revision;
    await _blobs!.withMaintenanceLease(() async {
      _repository.configureCheckpointRetention(
        writer,
        revision,
        keepLatest,
        confirmed: confirmed,
        validateStorageAuthority: () =>
            _blobs!.requireExclusiveRepairDatabase(_databasePath),
      );
    });
  }

  Future<String> nameCurrentCheckpoint(
    String name, {
    required BigInt expectedRevision,
  }) async {
    final writer = _retentionWriter();
    return _blobs!.withMaintenanceLease(
      () async =>
          _repository.nameCurrentCheckpoint(writer, expectedRevision, name),
    );
  }

  Future<Map<String, dynamic>> applyCheckpointRetention({
    required String reviewHash,
    required BigInt expectedRevision,
    required bool confirmed,
  }) async {
    final writer = _retentionWriter();
    return _blobs!.withMaintenanceLease(
      () async => _repository.applyCheckpointPruning(
        writer,
        expectedRevision,
        reviewHash: reviewHash,
        confirmed: confirmed,
        validateStorageAuthority: () =>
            _blobs!.requireExclusiveRepairDatabase(_databasePath),
      ),
    );
  }

  /// The sole timeline progress source is the current AudioSink confirmed sample.
  /// A timer may REQUEST rendering; it never manufactures media time.
  bool _timelineFrameBusy = false;
  Future<TimelinePreviewFrame?> renderTimelineFromAudioClock() async {
    if (_closed) throw const StudioException('WORKSPACE_CLOSED');
    if (_timelineFrameBusy) throw const StudioException('TIMELINE_RENDER_BUSY');
    _timelineFrameBusy = true;
    final generation = _playbackGeneration;
    try {
      return await _renderTimelineFromAudioClock();
    } catch (_) {
      if (_closed || generation != _playbackGeneration) {
        throw const StudioException('TIMELINE_FRAME_STALE');
      }
      rethrow;
    } finally {
      _timelineFrameBusy = false;
    }
  }

  Future<TimelinePreviewFrame?> _renderTimelineFromAudioClock() async {
    _requireMedia();
    final hash = _playbackHash,
        clock = timelinePlayback,
        generation = _playbackGeneration;
    if (clock['clockValid'] != true ||
        !{'playing', 'paused', 'finished'}.contains(clock['state'])) {
      return null;
    }
    if (hash == null ||
        clock['snapshotHash'] != hash ||
        !_repository.headMatches(_activeProjectId, hash)) {
      throw const StudioException('PLAYBACK_REVISION_CHANGED');
    }
    _requireTransformAdapter(_playbackSnapshot!);
    // Foundation audio-clock picture is user-visible timeline playback.
    // Allow source≠canvas here (same as previewTimelineAt / S1 compositor);
    // adoptPreservedResources keeps the default refusal.
    final sample = clock['presentedSample'] as int,
        epoch = clock['epoch'] as int;
    final snap = _playbackSnapshot!;
    final seq = snap.toJson()['sequences'][0] as Map;
    final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
    final duration = Q.fromJson(
      Map<String, dynamic>.from(seq['duration'] as Map),
    );
    var time = Q.of(sample, 48000);
    if (time >= duration && time - duration <= Q.of(1, 48000)) {
      time = time - Q.of(1, 48000);
    }
    // Multi-video-track: stack via S1 on the same delivery grid as the
    // compositor (frameIndex from presentedSample/48000). Do not invent a
    // second clock. Single-track keeps TimelineVideoGraph below.
    final videoTracks = videoTracksSortedByOrder(
      Map<String, dynamic>.from(snap.toJson()),
    );
    if (videoTracks.length > 1) {
      final frameCount =
          fps.frameIndex(duration, Rounding.tiesToEven).toInt();
      // Design 3.5: playhead p in [frameTime(k), frameTime(k+1)) → delivery k
      // via frameIndex(p, Rounding.floor). tiesToEven would advance in the
      // second half of the interval. Frame count of duration stays tiesToEven.
      var deliveryFrameIndex =
          fps.frameIndex(time, Rounding.floor).toInt();
      if (frameCount > 0 && deliveryFrameIndex >= frameCount) {
        deliveryFrameIndex = frameCount - 1;
      }
      if (deliveryFrameIndex < 0) deliveryFrameIndex = 0;
      final pixels = await _composeS1StackedProgramFrame(
        snap,
        deliveryFrameIndex,
      );
      final stacked = TimelinePreviewFrame(
        pixels: pixels,
        snapshotHash: hash,
        playbackGeneration: generation,
        clockEpoch: epoch,
        clockSample: sample,
        clipId: '',
        assetId: null,
        proxyIndex: -1,
        gap: false,
      );
      if (!isTimelineFrameCurrent(stacked)) {
        throw const StudioException('TIMELINE_FRAME_STALE');
      }
      return stacked;
    }
    final graph = _playbackGraph ??= TimelineVideoGraph(
          snap,
          allowSourceCanvasMismatch: true,
          snapshotBytes: _loadSnapshotBytesFor(snap),
          allowOffscreenGroupOpacity: true,
        );
    final layers = graph.sampleLayersAt(time);
    final point = layers.isEmpty
        ? TimelineVideoPoint('gap', null, null, Q.of(0))
        : layers.last;
    SourcePreviewFrame pixels;
    var index = -1;
    if (layers.isEmpty) {
      final rgba = List<int>.filled(
        graph.previewWidth * graph.previewHeight * 4,
        0,
      );
      for (var i = 3; i < rgba.length; i += 4) {
        rgba[i] = 255;
      }
      pixels = SourcePreviewFrame({
        'width': graph.previewWidth,
        'height': graph.previewHeight,
        'rgba': rgba,
        'pts': '0',
        'startPts': '0',
        'timeBase': Q.of(1).toJson(),
        'packetsRead': 0,
      });
    } else if (layers.length > 1 || layers.first.isBackground) {
      pixels = await _composeNestedVideoLayers(
        document: _playbackSnapshot!,
        assetDocument: _playbackSnapshot!,
        layers: layers,
        time: time,
        width: graph.previewWidth,
        height: graph.previewHeight,
        layerCoverage: false,
        allowSourceCanvasMismatch: true,
        allowTransparentStillMaskTransform: true,
        isIsolatedTransitionLeg: false,
      );
    } else {
      final layerDoc = point.sourceDocumentJson != null
          ? ProjectDocument.fromJson(point.sourceDocumentJson!)
          : null;
      final effectiveAssetDoc = layerDoc ?? _playbackSnapshot;
      if (point.opacityQ16 != 65536 ||
          point.transform2d != null ||
          point.rasterEffects != null ||
          point.secondary != null) {
        pixels = await previewAssetSource(
          point.assetId!,
          point.sourceTime,
          opacityQ16: point.opacityQ16,
          transform2d: point.transform2d,
          rasterEffects: point.rasterEffects,
          secondary: point.secondary,
          mixQ16: point.mixQ16,
          lumaWipe: point.lumaWipe,
          push: point.push,
          slide: point.slide,
          wipe: point.wipe,
          dipToColor: point.dipToColor,
          irisWipe: point.irisWipe,
          clockWipe: point.clockWipe,
          zoom: point.zoom,
          // Playback may use a sampling copy in _playbackSnapshot.
          assetDocument: effectiveAssetDoc,
        );
        pixels = _fitPreviewFrameToSequenceCanvas(pixels, _playbackSnapshot!);
      } else {
        pixels = await previewAssetSource(
          point.assetId!,
          point.sourceTime,
          assetDocument: effectiveAssetDoc,
        );
        pixels = _fitPreviewFrameToSequenceCanvas(pixels, _playbackSnapshot!);
      }
    }
    final result = TimelinePreviewFrame(
      pixels: pixels,
      snapshotHash: hash,
      playbackGeneration: generation,
      clockEpoch: epoch,
      clockSample: sample,
      clipId: point.clipId,
      assetId: point.assetId,
      proxyIndex: index,
      gap: point.isGap,
    );
    if (!isTimelineFrameCurrent(result)) {
      throw const StudioException('TIMELINE_FRAME_STALE');
    }
    return result;
  }

  bool isTimelineFrameCurrent(TimelinePreviewFrame frame) {
    if (_closed ||
        frame.playbackGeneration != _playbackGeneration ||
        !_repository.headMatches(_activeProjectId, frame.snapshotHash)) {
      return false;
    }
    final clock = timelinePlayback;
    if (clock['snapshotHash'] != frame.snapshotHash ||
        clock['epoch'] != frame.clockEpoch ||
        clock['clockValid'] != true ||
        !{'playing', 'paused', 'finished'}.contains(clock['state'])) {
      return false;
    }
    final delta = (clock['presentedSample'] as int) - frame.clockSample;
    return delta >= 0 &&
        delta <= 960; //20ms processing freshness, NOT physical AV proof.
  }

  final sourcePreviewCache = SourcePreviewCache();
  NativeMedia? _previewMedia;
  int _previewEpoch = 0;
  Future<void> _previewTail = Future.value();
  void cancelSourcePreview() {
    ++_previewEpoch;
    _previewMedia?.cancel();
  }

  Future<SourcePreviewFrame> previewAssetSource(
    String assetId,
    Q time, {
    int? opacityQ16,
    Map<String, double>? transform2d,
    Map<String, Map<String, double>>? rasterEffects,
    TimelineVideoPoint? secondary,
    int mixQ16 = 0,
    LumaWipeSample? lumaWipe,
    PushTransitionSample? push,
    SlideTransitionSample? slide,
    WipeTransitionSample? wipe,
    DipToColorTransitionSample? dipToColor,
    IrisWipeTransitionSample? irisWipe,
    ClockWipeTransitionSample? clockWipe,
    ZoomTransitionSample? zoom,
    ProjectDocument? assetDocument,
    bool layerCoverage = false,
  }) async {
    _requireMedia();
    if (time < Q.of(0)) throw const StudioException('PREVIEW_TIME_INVALID');
    if (transform2d != null) {
      // Capture caller-owned mutable data before any await/cache-key creation.
      transform2d = Map.unmodifiable(transform2d);
      validateTransform2d(Map<String, dynamic>.from(transform2d));
    }
    if (rasterEffects != null) {
      rasterEffects = captureRasterEffects(rasterEffects);
    }
    final project = current, epoch = ++_previewEpoch;
    _previewMedia?.cancel();
    final assetLookup = assetDocument ?? project;
    final asset = (assetLookup.toJson()['assets'] as List).singleWhere(
      (a) => a['id'] == assetId,
      orElse: () => throw const StudioException('ASSET_NOT_FOUND'),
    );
    final hash = asset['originalBlobHash'] as String;
    Map<String, dynamic>? otherAsset;
    Map<String, double>? otherTransform;
    Map<String, Map<String, double>>? otherRaster;
    if (secondary != null) {
      if (secondary.rasterEffects != null) {
        otherRaster = captureRasterEffects(secondary.rasterEffects!);
      }
      if (secondary.isGap ||
          secondary.sourceTime < Q.of(0) ||
          (lumaWipe == null &&
              push == null &&
              slide == null &&
              wipe == null &&
              dipToColor == null &&
              irisWipe == null &&
              clockWipe == null &&
              zoom == null &&
              (mixQ16 < 0 || mixQ16 > 65536))) {
        throw const StudioException('DISSOLVE_POINT_INVALID');
      }
      final transitionCount = [
        if (lumaWipe != null) 1,
        if (push != null) 1,
        if (slide != null) 1,
        if (wipe != null) 1,
        if (dipToColor != null) 1,
        if (irisWipe != null) 1,
        if (clockWipe != null) 1,
        if (zoom != null) 1,
      ].length;
      if (transitionCount > 1) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (lumaWipe != null &&
          (lumaWipe.softness < lumaWipeSoftnessMin ||
              lumaWipe.softness > lumaWipeSoftnessMax ||
              lumaWipe.progress < Q.of(0) ||
              lumaWipe.progress > Q.of(1))) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (push != null &&
          (!pushTransitionDirections.contains(push.direction) ||
              push.progress < Q.of(0) ||
              push.progress > Q.of(1))) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (slide != null &&
          (!slideTransitionDirections.contains(slide.direction) ||
              slide.progress < Q.of(0) ||
              slide.progress > Q.of(1))) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (wipe != null &&
          (!wipeTransitionDirections.contains(wipe.direction) ||
              wipe.progress < Q.of(0) ||
              wipe.progress > Q.of(1))) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (dipToColor != null) {
        requireValidDipToColorRgb(dipToColor.colorRgb);
        if (dipToColor.progress < Q.of(0) || dipToColor.progress > Q.of(1)) {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
      }
      if (irisWipe != null) {
        requireValidIrisWipeMode(irisWipe.mode);
        if (irisWipe.progress < Q.of(0) || irisWipe.progress > Q.of(1)) {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
      }
      if (clockWipe != null) {
        requireValidClockWipeDirection(clockWipe.direction);
        if (clockWipe.progress < Q.of(0) || clockWipe.progress > Q.of(1)) {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
      }
      if (zoom != null) {
        requireValidZoomMode(zoom.mode);
        if (zoom.progress < Q.of(0) || zoom.progress > Q.of(1)) {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
      }
      otherAsset = Map<String, dynamic>.from(
        (assetLookup.toJson()['assets'] as List).singleWhere(
          (a) => a['id'] == secondary.assetId,
          orElse: () => throw const StudioException('ASSET_NOT_FOUND'),
        ) as Map,
      );
      if (otherAsset['version'] != secondary.sourceVersion) {
        throw const StudioException('SOURCE_VERSION_MISSING');
      }
      if (secondary.transform2d != null) {
        otherTransform = Map.unmodifiable(secondary.transform2d!);
        validateTransform2d(Map<String, dynamic>.from(otherTransform));
      }
    }

    final key = contentHash({
      'ns': project.namespace.toJson(),
      'blob': hash,
      'time': time.toJson(),
      'preview': layerCoverage ? 'layer-coverage-rgba-v1' : 'source-rgba128-1',
      'opacity-linear709-v1-q16': layerCoverage ? null : opacityQ16,
      'static-transform2d-linear709-v1': ?transform2d,
      'static-raster-linear709-v1': ?rasterEffects,
      if (secondary != null &&
          lumaWipe == null &&
          push == null &&
          slide == null &&
          wipe == null &&
          dipToColor == null &&
          irisWipe == null &&
          clockWipe == null &&
          zoom == null)
        'dissolve-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          'mixQ16': mixQ16,
        },
      if (secondary != null && lumaWipe != null)
        'luma-wipe-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...lumaWipe.toRecipe(),
        },
      if (secondary != null && push != null)
        'push-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...push.toRecipe(),
        },
      if (secondary != null && slide != null)
        'slide-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...slide.toRecipe(),
        },
      if (secondary != null && wipe != null)
        'wipe-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...wipe.toRecipe(),
        },
      if (secondary != null && dipToColor != null)
        'dip-to-color-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...dipToColor.toRecipe(),
        },
      if (secondary != null && irisWipe != null)
        'iris-wipe-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...irisWipe.toRecipe(),
        },
      if (secondary != null && clockWipe != null)
        'clock-wipe-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...clockWipe.toRecipe(),
        },
      if (secondary != null && zoom != null)
        'zoom-transition-cpu-v1': {
          'blob': otherAsset!['originalBlobHash'],
          'time': secondary.sourceTime.toJson(),
          'opacityQ16': secondary.opacityQ16,
          'transform2d': otherTransform,
          'rasterEffects': otherRaster,
          ...zoom.toRecipe(),
        },
    });
    final cached = sourcePreviewCache.get(key);
    if (cached != null) return cached;
    final prior = _previewTail, done = Completer<void>();
    _previewTail = done.future;
    await prior;
    try {
      if (epoch != _previewEpoch || _closed) {
        throw const StudioException('PREVIEW_SUPERSEDED');
      }
      _previewMedia ??= NativeMedia.open(
        _media!.libraryPath,
        _repository.namespace,
      );
      final file = await _blobs!.resolve(hash);
      if (epoch != _previewEpoch || _closed) {
        throw const StudioException('PREVIEW_SUPERSEDED');
      }
      if (current.hash != project.hash) {
        throw const StudioException('PREVIEW_PROJECT_CHANGED');
      }
      Map<String, dynamic>? rightRecipe;
      if (secondary != null) {
        final otherFile = await _blobs!.resolve(
          otherAsset!['originalBlobHash'] as String,
        );
        if (epoch != _previewEpoch || _closed || current.hash != project.hash) {
          throw const StudioException('PREVIEW_SUPERSEDED');
        }
        rightRecipe = {
          'path': otherFile.absolute.path,
          'time': secondary.sourceTime.toJson(),
          'indexed': true,
          'opacityQ16': secondary.opacityQ16,
          'transform2d': ?otherTransform,
          'rasterEffects': ?otherRaster,
        };
      }
      final resolvedMixQ16 = (lumaWipe == null &&
              push == null &&
              slide == null &&
              wipe == null &&
              dipToColor == null &&
              irisWipe == null &&
              clockWipe == null &&
              zoom == null)
          ? mixQ16
          : 0;
      final frame = SourcePreviewFrame(
        layerCoverage
            ? await _previewMedia!.previewLayerCoverageAsync(
                file,
                time,
                transform2d: transform2d,
                rasterEffects: rasterEffects,
                secondary: rightRecipe,
                mixQ16: resolvedMixQ16,
                lumaWipe: lumaWipe?.toRecipe(),
                push: push?.toRecipe(),
                slide: slide?.toRecipe(),
                wipe: wipe?.toRecipe(),
                dipToColor: dipToColor?.toRecipe(),
                irisWipe: irisWipe?.toRecipe(),
                clockWipe: clockWipe?.toRecipe(),
                zoom: zoom?.toRecipe(),
              )
            : await _previewMedia!.previewAsync(
                file,
                time,
                opacityQ16: opacityQ16,
                transform2d: transform2d,
                rasterEffects: rasterEffects,
                secondary: rightRecipe,
                mixQ16: resolvedMixQ16,
                lumaWipe: lumaWipe?.toRecipe(),
                push: push?.toRecipe(),
                slide: slide?.toRecipe(),
                wipe: wipe?.toRecipe(),
                dipToColor: dipToColor?.toRecipe(),
                irisWipe: irisWipe?.toRecipe(),
                clockWipe: clockWipe?.toRecipe(),
                zoom: zoom?.toRecipe(),
              ),
      );
      if (epoch != _previewEpoch || _closed) {
        throw const StudioException('PREVIEW_SUPERSEDED');
      }
      if (current.hash != project.hash) {
        throw const StudioException('PREVIEW_PROJECT_CHANGED');
      }
      sourcePreviewCache.put(key, frame);
      return frame;
    } catch (_) {
      if (epoch != _previewEpoch || _closed) {
        throw const StudioException('PREVIEW_SUPERSEDED');
      }
      rethrow;
    } finally {
      done.complete();
    }
  }

  /// Explicit still timeline preview uses the SAME full-size native CPU node and
  /// YUV420 buffer conversion as final export, then downsamples for display.
  Future<SourcePreviewFrame> previewTimelineAt(Q time) async {
    // Keep the original public async/capability-first contract even before open.
    _requireMedia();
    // Capture live project BEFORE admit (first await). Capturing inside
    // _previewTimelineDocument after admit lets an edit during admit make
    // liveAtStart==current while sampled is still the pre-edit document —
    // silently returning a frame instead of PREVIEW_PROJECT_CHANGED.
    final liveAtStart = current;
    final sampled = await admitWorkbenchMediaForPictureSampling(liveAtStart);
    // Foundation still preview is a user-visible timeline preview. Like the S1
    // compositor program frame, a video source of a different size is fitted
    // onto the sequence canvas (proportional fit + opaque-black pad).
    // adoptPreservedResources keeps its own TimelineVideoGraph refusal.
    final frame = await _previewTimelineDocument(
      sampled,
      time,
      trackLiveProject: true,
      liveProjectAtStart: liveAtStart,
      assetDocument: sampled,
      allowSourceCanvasMismatch: true,
    );
    if (current.hash != liveAtStart.hash) {
      throw const StudioException('PREVIEW_PROJECT_CHANGED');
    }
    // Design 3.11 item 9: LUT once on the program frame.
    // Multi-track still preview already went through S1ProgramCompositor
    // (_composeS1StackedProgramFrame → _applyFileLutsIfAny). Single-track
    // still preview samples via TimelineVideoGraph only — apply LUT here.
    // Never apply inside _previewTimelineDocument: encodeS1 / monitor bind
    // that path as S1NativeCpuFrameSource.previewDocumentAt and compose
    // applies LUT after sampling.
    // Fit onto the sequence canvas first (same order as S1NativeCpuFrameSource
    // then S1ProgramCompositor._applyFileLutsIfAny).
    final fitted = _fitPreviewFrameToSequenceCanvas(frame, sampled);
    final tracks = videoTracksSortedByOrder(
      Map<String, dynamic>.from(sampled.toJson()),
    );
    if (tracks.length > 1) return fitted;
    return _applyTimelineFileLutsToPreviewFrame(fitted, sampled);
  }


  /// Multi-video-track Foundation picture: same S1 stack as product monitor /
  /// encodeS1 (source-over, transparent pad). Delivery frame uses the sequence
  /// frame grid — callers pass [deliveryFrameIndex] from fps.frameIndex(time).
  /// Does not loosen TimelineVideoGraph / adoptPreservedResources multi-track
  /// refusal; those keep admitS5ProgramScope.
  Future<SourcePreviewFrame> _composeS1StackedProgramFrame(
    ProjectDocument document,
    int deliveryFrameIndex,
  ) async {
    final seq = document.toJson()['sequences'][0] as Map;
    final canvas = seq['canvas'] as Map;
    final width = canvas['width'] as int;
    final height = canvas['height'] as int;
    final source = S1NativeCpuFrameSource(
      liveDocument: () => document,
      previewDocumentAt: (doc, time) => _previewTimelineDocument(
        doc,
        time,
        trackLiveProject: false,
        assetDocument: doc,
        allowSourceCanvasMismatch: true,
      ),
      previewLayerDocumentAt: (doc, time) => _previewTimelineDocument(
        doc,
        time,
        trackLiveProject: false,
        assetDocument: doc,
        allowSourceCanvasMismatch: true,
        layerCoverage: true,
      ),
      previewIsolatedTransitionLegAt: (doc, time) => _previewTimelineDocument(
        doc,
        time,
        trackLiveProject: false,
        assetDocument: doc,
        allowSourceCanvasMismatch: true,
        layerCoverage: true,
        allowTransparentStillMaskTransform:
            _isolatedLegIsDissolveOnly(document.toJson(), doc, time),
        isIsolatedTransitionLeg: true,
      ),
      composeVideoTrackStack: _media!.composeVideoTrackStackAsync,
      admitPictureSamplingDocument: admitWorkbenchMediaForPictureSampling,
      snapshotBytes: _loadSnapshotBytesFor(document),
    );
    final compositor = S1ProgramCompositor(
      canvasWidth: width,
      canvasHeight: height,
      nativeFrameSource: source.call,
      rgbaToYuv420: _media!.convertProgramRgbaToYuv420,
      yuv420ToDisplayRgba: _media!.previewProgramYuv420,
    );
    final pixels = await compositor.composePixels(
      ProgramCompositorInput(
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
          fixedProjectJson: Map<String, dynamic>.from(document.toJson()),
        ),
        deliveryFrameIndex: deliveryFrameIndex,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    return SourcePreviewFrame({
      'width': pixels.width,
      'height': pixels.height,
      'rgba': pixels.rgba,
      'pts': '0',
      'startPts': '0',
      'timeBase': Q.of(1).toJson(),
      'packetsRead': 0,
    });
  }

  SourcePreviewFrame _fitPreviewFrameToSequenceCanvas(
    SourcePreviewFrame frame,
    ProjectDocument document, {
    int padAlpha = 255,
  }) {
    final canvas = document.toJson()['sequences'][0]['canvas'] as Map;
    final canvasW = canvas['width'] as int, canvasH = canvas['height'] as int;
    if (frame.width == canvasW && frame.height == canvasH) return frame;
    final fitted = fitProgramRgbaIntoOutput(
      sourceWidth: frame.width,
      sourceHeight: frame.height,
      sourceRgba: Uint8List.fromList(frame.rgba),
      outputWidth: canvasW,
      outputHeight: canvasH,
      padAlpha: padAlpha,
    );
    return SourcePreviewFrame({
      'width': fitted.width,
      'height': fitted.height,
      'rgba': fitted.rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// Sampling-only copy: if a workbench asset is missing its CAS blob and
  /// [previewAssetUriResolver] can open a local file, import that file into
  /// BlobStore and mark the copy ready. Does not persist the project, does
  /// not write externalLocator, and does not relax fontRefs admission.
  Future<ProjectDocument> admitWorkbenchMediaForPictureSampling(
    ProjectDocument document, [
    Map<String, String>? mediaBinUriByAssetId,
  ]) async {
    final resolver = previewAssetUriResolver;
    if (_blobs == null) return document;
    if (mediaBinUriByAssetId == null && resolver == null) return document;
    final json = document.toJson();
    final assets = json['assets'];
    if (assets is! List) return document;
    final blobs = (json['blobs'] as List?) ?? <dynamic>[];
    json['blobs'] = blobs;
    var changed = false;
    for (final raw in assets) {
      if (raw is! Map) continue;
      final asset = raw;
      final id = asset['id'];
      if (id is! String) continue;
      final status = asset['status'];
      final blobHash = asset['originalBlobHash'];
      final needsMedia =
          status != 'ready' || blobHash is! String || blobHash.isEmpty;
      if (!needsMedia) continue;
      // Export passes the enqueue-time media-bin URI map. Do not fall back to
      // the live resolver for that task. Monitor passes null and uses live.
      final String? located;
      if (mediaBinUriByAssetId != null) {
        final rawId = id.startsWith('asset-') ? id.substring(6) : id;
        located = mediaBinUriByAssetId[id] ?? mediaBinUriByAssetId[rawId];
      } else {
        located = resolver?.call(id);
      }
      if (located == null || located.isEmpty) continue;
      final path = located.startsWith('file://')
          ? Uri.parse(located).toFilePath()
          : located;
      final file = File(path);
      if (!file.existsSync()) continue;
      final imported = await _blobs!.importFile(
        LocalFileGrant.fromUserSelection(file),
      );
      final meta = imported.toJson(mime: 'application/octet-stream');
      final hash = meta['hash'] as String;
      final already = blobs.any((b) => b is Map && b['hash'] == hash);
      if (!already) blobs.add(meta);
      asset['originalBlobHash'] = hash;
      asset['contentFingerprint'] = hash;
      asset['status'] = 'ready';
      asset['externalLocator'] = null;
      await _refreshWorkbenchPlaceholderStreams(asset, file);
      changed = true;
    }
    if (!changed) return document;
    return ProjectDocument.fromJson(json);
  }

  /// Workbench NLE adapter placeholder streams (`$assetId-video` /
  /// `$assetId-audio`, codec unknown, null size/color). On the sampling copy
  /// only, fill their facts from the probed local file and remember which
  /// probed stream each placeholder stands for. Stream ids are kept so clip
  /// `source.streamId` references stay valid. Nothing is persisted.
  final Map<String, int> _samplingStreamIndexByStreamId = {};

  /// PEC G26: decoded clip mask PNGs by blob content hash.
  final Map<String, MaskGrayImage> _clipMaskCache = {};

  /// PEC G27: decoded subset still PNGs by blob content hash. A null value
  /// means the blob is outside the G27 subset (keep the native frame).
  final Map<String, StillRgbaImage?> _stillAlphaCache = {};

  /// PEC G28: the most recent frame produced by the joint still-alpha x clip
  /// mask step; [_applyClipMaskIfAny] skips it so the mask is not applied twice.
  SourcePreviewFrame? _g28HandledFrame;

  /// PEC G27: replace the native frame of an admitted still image (8-bit
  /// non-interlaced RGBA / gray+alpha PNG, even size, some alpha < 255, no
  /// transform2d / crop / colorBasic / transition / G26 mask) with the Dart
  /// decoded straight RGBA so the still's own alpha survives. Out-of-subset
  /// stills keep the native frame unchanged; corrupt in-subset PNGs fail
  /// closed with UNSUPPORTED_EDIT_TECHNIQUE.
  Future<SourcePreviewFrame> _applyStillAlphaIfAny(
    ProjectDocument document,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required bool layerCoverage,
    bool isIsolatedTransitionLeg = false,
  }) async {
    final assetId = point.assetId;
    if (assetId == null) return frame;
    final json = document.toJson();
    // PEC G34: stillImageAlphaEffectsEligible calls clipMaskSpec, which
    // refuses a mask combined with non-identity same-clip effects. Outside
    // transition windows, let that combination reach _applyClipMaskIfAny,
    // which applies G34 for video / opaque stills and keeps transparent
    // stills refused. Other clipMaskSpec refusals still propagate.
    var g33Eligible = false;
    try {
      g33Eligible = stillImageAlphaEffectsEligible(
        project: json,
        clipId: point.clipId,
        assetId: assetId,
        transform2d: point.transform2d,
        rasterEffects: point.rasterEffects,
        inTransitionWindow: point.secondary != null,
      );
    } on StudioException catch (e) {
      // PEC G36 / G49: non-identity mask transform or transform keyframes
      // outside transitions is handled later by _applyClipMaskIfAny.
      final g36 = e.code == 'UNSUPPORTED_EDIT_TECHNIQUE' &&
          point.secondary == null &&
          (_clipMaskTransformAdmitted(json, point.clipId) ||
              _clipMaskTransformKeyframesAdmitted(
                json,
                assetDocument,
                point.clipId,
                isIsolatedTransitionLeg: isIsolatedTransitionLeg,
              ) ||
              _clipMaskTransformKeyframesWithEffectsAdmitted(
                json,
                assetDocument,
                point.clipId,
                isIsolatedTransitionLeg: isIsolatedTransitionLeg,
              ));
      if (!g36) {
        if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE' ||
            point.secondary != null ||
            !clipMaskSameClipEffectsActive(json, point.clipId)) {
          rethrow;
        }
        try {
          // PEC G48: transition legs with static mask + animated same-clip
          // effect keyframes are admitted (per-frame isolated leg baking).
          clipMaskWithSameClipEffectsSpec(json, point.clipId);
        } on StudioException catch (specErr) {
          if (specErr.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
          // PEC G38: non-identity mask transform + non-identity static
          // effects; let the frame reach _applyClipMaskIfAny, which applies
          // G38 for video / opaque stills and refuses transparent stills.
          if (!_clipMaskTransformEffectsAdmitted(
            json,
            assetDocument,
            point.clipId,
          )) {
            throw e;
          }
        }
      }
    }
    if (g33Eligible) {
      return _applyStillAlphaEffectsIfAny(
        assetDocument,
        point,
        frame,
        assetId,
        layerCoverage: layerCoverage,
      );
    }
    var g27Eligible = false;
    try {
      g27Eligible = stillImageAlphaEligible(
        project: json,
        clipId: point.clipId,
        assetId: assetId,
        transform2d: point.transform2d,
        rasterEffects: point.rasterEffects,
        inTransitionWindow: point.secondary != null,
      );
    } on StudioException catch (e) {
      // PEC G36 / G46 / G49 / G50: see above.
      if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE' ||
          point.secondary != null ||
          (!_clipMaskTransformAdmitted(json, point.clipId) &&
              !_clipMaskTransformKeyframesAdmitted(
                json,
                assetDocument,
                point.clipId,
                isIsolatedTransitionLeg: isIsolatedTransitionLeg,
              ) &&
              !_clipMaskTransformKeyframesWithEffectsAdmitted(
                json,
                assetDocument,
                point.clipId,
                isIsolatedTransitionLeg: isIsolatedTransitionLeg,
              ) &&
              !_clipMaskTransformEffectsAdmitted(
                json,
                assetDocument,
                point.clipId,
              ) &&
              !_clipMaskEffectsAdmittedOutsideTransitions(
                json,
                assetDocument,
                point.clipId,
              ))) {
        rethrow;
      }
    }
    if (!g27Eligible) {
      return _applyStillAlphaMaskIfAny(
        json,
        assetDocument,
        point,
        frame,
        assetId,
        layerCoverage: layerCoverage,
        isIsolatedTransitionLeg: isIsolatedTransitionLeg,
      );
    }
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    final hash = asset?['originalBlobHash'];
    if (hash is! String) return frame;
    StillRgbaImage? img;
    if (_stillAlphaCache.containsKey(hash)) {
      img = _stillAlphaCache[hash];
    } else {
      final file = await resolveBlob(hash);
      img = decodeStillAlphaPng(await file.readAsBytes());
      _stillAlphaCache[hash] = img;
    }
    if (img == null || !img.hasTransparency) return frame;
    if (img.width != frame.width || img.height != frame.height) return frame;
    final rgba = layerCoverage
        ? composeStillAlphaCoverageLayer(
            rgba: img.rgba,
            width: img.width,
            height: img.height,
          )
        : composeStillAlphaBlackComposite(
            rgba: img.rgba,
            width: img.width,
            height: img.height,
            opacityQ16: point.opacityQ16,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G33: transparent still (G27/G29/G31 header subset, even size, some
  /// alpha < 255) with non-identity crop / colorBasic / transform2d (no
  /// transition, no G26 mask). Resamples the Dart-decoded straight RGBA in
  /// BT.709 scene-linear light with source alpha in the interpolation weight.
  Future<SourcePreviewFrame> _applyStillAlphaEffectsIfAny(
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame,
    String assetId, {
    required bool layerCoverage,
  }) async {
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    final hash = asset?['originalBlobHash'];
    if (hash is! String) return frame;
    StillRgbaImage? img;
    if (_stillAlphaCache.containsKey(hash)) {
      img = _stillAlphaCache[hash];
    } else {
      final file = await resolveBlob(hash);
      img = decodeStillAlphaPng(await file.readAsBytes());
      _stillAlphaCache[hash] = img;
    }
    if (img == null || !img.hasTransparency) return frame;
    if (img.width != frame.width || img.height != frame.height) return frame;
    final coverage = resampleStillAlphaWithEffects(
      rgba: img.rgba,
      width: img.width,
      height: img.height,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
    );
    final rgba = layerCoverage
        ? coverage
        : composeStillAlphaBlackComposite(
            rgba: coverage,
            width: img.width,
            height: img.height,
            opacityQ16: point.opacityQ16,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G28: transparent still (G27 header subset, even size, some alpha
  /// < 255, no transform2d / crop / colorBasic / transition) that carries an
  /// admitted G26 clip mask. Replaces the native frame with the Dart-decoded
  /// straight RGBA and multiplies the still alpha by the mask coverage in the
  /// same step. Out-of-subset stills keep the native frame (G26 then applies
  /// the mask unchanged); corrupt in-subset PNGs fail closed.
  Future<SourcePreviewFrame> _applyStillAlphaMaskIfAny(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame,
    String assetId, {
    required bool layerCoverage,
    bool isIsolatedTransitionLeg = false,
  }) async {
    var g28Eligible = false;
    try {
      g28Eligible = stillImageAlphaMaskEligible(
        project: json,
        clipId: point.clipId,
        assetId: assetId,
        transform2d: point.transform2d,
        rasterEffects: point.rasterEffects,
        inTransitionWindow: point.secondary != null,
      );
    } on StudioException catch (e) {
      // PEC G36 / G46 / G49 / G50: a non-identity mask transform, transform
      // keyframes, or G34/G46/G50 mask+effects clip is not a G28 mask; return
      // the frame unchanged so _applyClipMaskIfAny applies (or refuses) it.
      if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE' ||
          point.secondary != null ||
          (!_clipMaskTransformAdmitted(json, point.clipId) &&
              !_clipMaskTransformKeyframesAdmitted(
                json,
                assetDocument,
                point.clipId,
                isIsolatedTransitionLeg: isIsolatedTransitionLeg,
              ) &&
              !_clipMaskTransformKeyframesWithEffectsAdmitted(
                json,
                assetDocument,
                point.clipId,
                isIsolatedTransitionLeg: isIsolatedTransitionLeg,
              ) &&
              !_clipMaskTransformEffectsAdmitted(
                json,
                assetDocument,
                point.clipId,
              ) &&
              !_clipMaskEffectsAdmittedOutsideTransitions(
                json,
                assetDocument,
                point.clipId,
              ))) {
        rethrow;
      }
      return frame;
    }
    if (!g28Eligible) {
      return frame;
    }
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    final hash = asset?['originalBlobHash'];
    if (hash is! String) return frame;
    StillRgbaImage? img;
    if (_stillAlphaCache.containsKey(hash)) {
      img = _stillAlphaCache[hash];
    } else {
      final file = await resolveBlob(hash);
      img = decodeStillAlphaPng(await file.readAsBytes());
      _stillAlphaCache[hash] = img;
    }
    if (img == null || !img.hasTransparency) return frame;
    if (img.width != frame.width || img.height != frame.height) return frame;
    final spec = clipMaskSpec(json, point.clipId);
    if (spec == null) return frame;
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final rgba = layerCoverage
        ? composeStillAlphaMaskCoverageLayer(
            rgba: img.rgba,
            width: img.width,
            height: img.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            invert: spec.invert,
          )
        : composeStillAlphaMaskBlackComposite(
            rgba: img.rgba,
            width: img.width,
            height: img.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            opacityQ16: point.opacityQ16,
            invert: spec.invert,
          );
    final replaced = SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
    _g28HandledFrame = replaced;
    return replaced;
  }

  /// PEC G26: apply the sampled clip's admitted mask (if any) to a frame
  /// produced by the shared preview/export sampling path.
  Future<SourcePreviewFrame> _applyClipMaskIfAny(
    ProjectDocument document,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required bool layerCoverage,
    Q? time,
    Q? localTimeOverride,
    ProjectDocument? assetDocument,
    bool allowSourceCanvasMismatch = false,
    bool allowTransparentStill = false,
    bool isIsolatedTransitionLeg = false,
  }) async {
    final handled = _g28HandledFrame;
    if (handled != null && identical(handled, frame)) {
      _g28HandledFrame = null;
      return frame;
    }
    final json = document.toJson();
    // PEC G30 §3.2: inside a transition window check BOTH legs' masks.
    if (point.secondary != null) {
      // PEC G37: a leg may carry a G26 mask or a G34 mask + non-identity
      // static same-clip effect; the latter is rendered by the isolated leg
      // through the shared G34 path.
      final leftState = _transitionLegMaskState(json, point.clipId);
      final rightState =
          _transitionLegMaskState(json, point.secondary!.clipId);
      if (leftState == _TransitionLegMaskState.none &&
          rightState == _TransitionLegMaskState.none) {
        // PEC G44: on a dissolve window (single-track or multi-track base
        // track — upper-track dissolves are already split into isolated legs
        // by S1NativeCpuFrameSource), if at least one leg is a decodable
        // transparent still (G27 / G29 / G31), route through
        // _composeMaskedDissolveLegs so the isolated legs preserve still
        // alpha. Opaque stills, pure video, non-dissolve transitions, and
        // undeterminable/corrupt stills keep the existing path unchanged.
        final g44Route = isCrossDissolvePoint(point) &&
            time != null &&
            (await _isDecodableTransparentStillTransitionLeg(
                  assetDocument ?? document,
                  point.assetId,
                ) ||
                await _isDecodableTransparentStillTransitionLeg(
                  assetDocument ?? document,
                  point.secondary!.assetId,
                ));
        if (!g44Route) {
          return frame;
        }
      }
      if (leftState == _TransitionLegMaskState.g34Effects ||
          rightState == _TransitionLegMaskState.g34Effects ||
          leftState == _TransitionLegMaskState.g38TransformEffects ||
          rightState == _TransitionLegMaskState.g38TransformEffects) {
        // G37 v1 excludes transparent / undeterminable stills, which the
        // isolated leg would otherwise render through G35.
        // PEC G43: a g34Effects leg (identity-transform static mask +
        // non-identity static same-clip effects) on a single-track dissolve
        // may be a decodable transparent still; it is rendered by the
        // isolated leg through the shared G35 path. Only stills whose
        // opacity cannot be determined stay refused. Non-dissolve legs keep
        // the G37 guard (still legs fail later with HANDLE_UNAVAILABLE).
        final g43AllowTransparentStill = isCrossDissolvePoint(point);
        if (leftState == _TransitionLegMaskState.g34Effects) {
          if (g43AllowTransparentStill) {
            await _refuseUndeterminableStillTransitionLeg(
              assetDocument ?? document,
              point.assetId,
            );
          } else {
            await _refuseNonOpaqueStillTransitionLeg(
              assetDocument ?? document,
              point.assetId,
            );
          }
        } else if (leftState == _TransitionLegMaskState.g38TransformEffects) {
          if (g43AllowTransparentStill) {
            await _refuseUndeterminableStillTransitionLeg(
              assetDocument ?? document,
              point.assetId,
            );
          } else {
            await _refuseNonOpaqueStillTransitionLeg(
              assetDocument ?? document,
              point.assetId,
            );
          }
        }
        if (rightState == _TransitionLegMaskState.g34Effects) {
          if (g43AllowTransparentStill) {
            await _refuseUndeterminableStillTransitionLeg(
              assetDocument ?? document,
              point.secondary!.assetId,
            );
          } else {
            await _refuseNonOpaqueStillTransitionLeg(
              assetDocument ?? document,
              point.secondary!.assetId,
            );
          }
        } else if (rightState == _TransitionLegMaskState.g38TransformEffects) {
          if (g43AllowTransparentStill) {
            await _refuseUndeterminableStillTransitionLeg(
              assetDocument ?? document,
              point.secondary!.assetId,
            );
          } else {
            await _refuseNonOpaqueStillTransitionLeg(
              assetDocument ?? document,
              point.secondary!.assetId,
            );
          }
        }
      }
      if (time == null) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (isCrossDissolvePoint(point)) {
        return _composeMaskedDissolveLegs(
          document,
          point,
          frame,
          time: time,
          assetDocument: assetDocument ?? document,
          allowSourceCanvasMismatch: allowSourceCanvasMismatch,
          layerCoverage: layerCoverage,
        );
      }
      return _composeMaskedNonDissolveLegs(
        document,
        point,
        frame,
        time: time,
        assetDocument: assetDocument ?? document,
        allowSourceCanvasMismatch: allowSourceCanvasMismatch,
        layerCoverage: layerCoverage,
      );
    }
    // PEC G50: clip mask with own transform keyframes (hold / linear) +
    // active static or G13-animated same-clip crop / transform2d / colorBasic,
    // non-transition legs, video or opaque still. Must precede G49 because
    // clipMaskTransformKeyframesSpec refuses active same-clip effects.
    ClipMaskKeyframesSpec? g50Spec;
    try {
      g50Spec = clipMaskTransformKeyframesWithEffectsSpec(json, point.clipId);
    } on StudioException catch (e) {
      if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
    }
    if (g50Spec != null) {
      return _applyKeyframedClipMaskWithEffectsIfAny(
        json,
        assetDocument ?? document,
        point,
        frame,
        g50Spec,
        time: time,
        localTimeOverride: localTimeOverride,
        layerCoverage: layerCoverage,
        isIsolatedTransitionLeg: isIsolatedTransitionLeg,
      );
    }
    // PEC G49: clip mask with own transform keyframes (hold / linear),
    // non-transition legs, video or opaque still, identity/absent same-clip
    // effects.
    final g49Spec = clipMaskTransformKeyframesSpec(json, point.clipId);
    if (g49Spec != null) {
      return _applyKeyframedClipMaskIfAny(
        json,
        assetDocument ?? document,
        point,
        frame,
        g49Spec,
        time: time,
        localTimeOverride: localTimeOverride,
        layerCoverage: layerCoverage,
        isIsolatedTransitionLeg: isIsolatedTransitionLeg,
      );
    }
    // PEC G36: mask with non-identity invertible static transform, same-clip
    // effects identity/absent, outside transition windows.
    ClipMaskTransformSpec? g36Spec;
    try {
      g36Spec = clipMaskTransformSpec(json, point.clipId);
    } on StudioException catch (e) {
      if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
      // PEC G38: non-identity mask transform + non-identity static same-clip
      // effects outside transition windows.
      ClipMaskTransformEffectsSpec? g38Spec;
      try {
        g38Spec = clipMaskTransformWithSameClipEffectsSpec(json, point.clipId);
      } on StudioException {
        throw e;
      }
      if (g38Spec != null &&
          clipMaskSameClipEffectsActive(json, point.clipId)) {
        return _applyTransformedClipMaskWithEffectsIfAny(
          json,
          assetDocument ?? document,
          point,
          frame,
          g38Spec,
          layerCoverage: layerCoverage,
          allowTransparentStill: allowTransparentStill,
        );
      }
      rethrow;
    }
    if (g36Spec != null) {
      return _applyTransformedClipMaskIfAny(
        json,
        assetDocument ?? document,
        point,
        frame,
        g36Spec,
        layerCoverage: layerCoverage,
        allowTransparentStill: allowTransparentStill,
      );
    }
    // PEC G34: mask + non-identity static same-clip crop / transform2d /
    // colorBasic outside transition windows.
    if (clipMaskSameClipEffectsActive(json, point.clipId)) {
      return _applyClipMaskWithEffectsIfAny(
        json,
        assetDocument ?? document,
        point,
        frame,
        layerCoverage: layerCoverage,
      );
    }
    final spec = clipMaskSpec(json, point.clipId);
    if (spec == null) return frame;
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final rgba = layerCoverage
        ? applyClipMaskToCoverageLayer(
            rgba: frame.rgba,
            width: frame.width,
            height: frame.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            invert: spec.invert,
          )
        : applyClipMaskToBlackComposite(
            rgba: frame.rgba,
            width: frame.width,
            height: frame.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            invert: spec.invert,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G37: classify a transition leg's mask.
  ///
  /// - no mask / disabled mask -> none; admitted G26 mask -> g26;
  /// - clipMaskSpec refuses with UNSUPPORTED_EDIT_TECHNIQUE and the leg is an
  ///   admitted G34 mask + non-identity static same-clip effect -> g34Effects;
  /// - any other refusal is rethrown unchanged.
  _TransitionLegMaskState _transitionLegMaskState(
    Map<String, dynamic> json,
    String clipId,
  ) {
    ClipMaskSpec? spec;
    try {
      spec = clipMaskSpec(json, clipId);
    } on StudioException catch (e) {
      if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
      var admittedEffects = false;
      try {
        final effectsSpec = clipMaskWithSameClipEffectsSpec(json, clipId);
        // PEC G48: admit animated same-clip effect keyframes on transition legs.
        admittedEffects =
            effectsSpec != null &&
            clipMaskSameClipEffectsActive(json, clipId);
      } on StudioException {
        admittedEffects = false;
      }
      if (admittedEffects) return _TransitionLegMaskState.g34Effects;
      // PEC G39: fall back to G36 non-identity invertible static mask.transform
      // (same-clip effects identity / absent). The isolated leg runs through
      // _applyTransformedClipMaskIfAny, which enforces opaque-still and
      // mask-size-match fail-closed guards.
      try {
        if (clipMaskTransformSpec(json, clipId) != null) {
          return _TransitionLegMaskState.g36Transform;
        }
      } on StudioException catch (g36Error) {
        if (g36Error.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
      }
      // PEC G41: fall back to G38 non-identity invertible static mask.transform
      // + non-identity static same-clip crop / transform2d / colorBasic. The
      // isolated leg runs through _applyTransformedClipMaskWithEffectsIfAny,
      // which refuses transparent / undeterminable stills and mask-size
      // mismatch; the transparent-still guard above is kept as for G37.
      try {
        // PEC G48: admit animated same-clip effect keyframes on a non-identity
        // mask.transform transition leg (per-frame isolated leg baking).
        if (clipMaskTransformWithSameClipEffectsSpec(json, clipId) != null &&
            clipMaskSameClipEffectsActive(json, clipId)) {
          return _TransitionLegMaskState.g38TransformEffects;
        }
      } on StudioException catch (g38Error) {
        if (g38Error.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
      }
      // PEC G52: a leg carrying admitted G49 / G50 mask transform keyframes is
      // classified by its baked static form (the isolated leg builder bakes the
      // keyframes into a static parameters.transform). Same-clip effects active
      // -> g34Effects; otherwise non-identity static transform -> g36Transform;
      // identity -> g26.
      ClipMaskKeyframesSpec? kfSpec;
      try {
        kfSpec = clipMaskTransformKeyframesSpec(json, clipId);
      } on StudioException catch (g49Error) {
        if (g49Error.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
      }
      var kfEffectsActive = false;
      if (kfSpec == null) {
        try {
          kfSpec = clipMaskTransformKeyframesWithEffectsSpec(json, clipId);
          kfEffectsActive = kfSpec != null;
        } on StudioException catch (g50Error) {
          if (g50Error.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow;
        }
      }
      if (kfSpec != null) {
        if (kfEffectsActive) return _TransitionLegMaskState.g34Effects;
        return isIdentityMaskTransform(kfSpec.baseTransform)
            ? _TransitionLegMaskState.g26
            : _TransitionLegMaskState.g36Transform;
      }
      rethrow;
    }
    return spec == null
        ? _TransitionLegMaskState.none
        : _TransitionLegMaskState.g26;
  }

  /// PEC G37 v1: a g34Effects transition leg must be video or an opaque
  /// still. Transparent stills and stills whose opacity cannot be determined
  /// are refused with UNSUPPORTED_EDIT_TECHNIQUE (same judgement as G34).
  Future<void> _refuseNonOpaqueStillTransitionLeg(
    ProjectDocument assetDocument,
    String? assetId,
  ) async {
    if (assetId == null) return;
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    if (asset == null || asset['kind'] != 'image') return;
    final hash = asset['originalBlobHash'];
    if (hash is! String) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final bytes = await (await resolveBlob(hash)).readAsBytes();
    final img = decodeStillAlphaPng(bytes);
    final opaque = img != null ? !img.hasTransparency : _isOpaqueNoTrnsPng(bytes);
    if (!opaque) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }

  /// PEC G43: a g34Effects dissolve leg may be video, an opaque still or a
  /// decodable transparent still (decodeStillAlphaPng non-null). Image
  /// assets whose opacity cannot be determined (decodeStillAlphaPng null and
  /// not an opaque no-tRNS PNG) or whose originalBlobHash is missing are
  /// refused with UNSUPPORTED_EDIT_TECHNIQUE.
  Future<void> _refuseUndeterminableStillTransitionLeg(
    ProjectDocument assetDocument,
    String? assetId,
  ) async {
    if (assetId == null) return;
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    if (asset == null || asset['kind'] != 'image') return;
    final hash = asset['originalBlobHash'];
    if (hash is! String) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final bytes = await (await resolveBlob(hash)).readAsBytes();
    if (decodeStillAlphaPng(bytes) == null && !_isOpaqueNoTrnsPng(bytes)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
  }

  /// PEC G44: true when [assetId] is an image asset in [assetDocument] whose
  /// blob is a decodable transparent PNG (G27 / G29 / G31 subset:
  /// decodeStillAlphaPng non-null and hasTransparency == true). Non-image
  /// assets, opaque stills, and undeterminable/corrupt stills return false so
  /// they stay on the existing native path with their original error codes.
  Future<bool> _isDecodableTransparentStillTransitionLeg(
    ProjectDocument assetDocument,
    String? assetId,
  ) async {
    if (assetId == null) return false;
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    if (asset == null || asset['kind'] != 'image') return false;
    final hash = asset['originalBlobHash'];
    if (hash is! String) return false;
    final bytes = await (await resolveBlob(hash)).readAsBytes();
    final img = decodeStillAlphaPng(bytes);
    return img != null && img.hasTransparency;
  }

  /// PEC G36: true when [clipId] carries an admitted non-identity-transform
  /// mask; refusals and other error codes count as not admitted here (they
  /// are raised by the normal path).
  bool _clipMaskTransformAdmitted(Map<String, dynamic> json, String clipId) {
    try {
      return clipMaskTransformSpec(json, clipId) != null;
    } on StudioException {
      return false;
    }
  }


  /// PEC G50: true when [clipId] carries an admitted transform-keyframed mask
  /// together with active static or G13-animated same-clip crop / transform2d
  /// / colorBasic effects on a non-transition leg (never an isolated
  /// transition leg).
  bool _clipMaskTransformKeyframesWithEffectsAdmitted(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    String clipId, {
    required bool isIsolatedTransitionLeg,
  }) {
    if (isIsolatedTransitionLeg) return false;
    // PEC G52: out-of-window frames of a transition leg are sampled as an
    // ordinary single clip (no range extension), so they are admitted here.
    try {
      return clipMaskTransformKeyframesWithEffectsSpec(json, clipId) != null;
    } on StudioException {
      return false;
    }
  }

  /// PEC G50: apply a transform-keyframed clip mask together with active
  /// static or G13-animated same-clip crop / transform2d / colorBasic at the
  /// quantized delivery frame time, reusing the G38/G47 source-coordinate
  /// resampling path (and passing maskTransform: null on identity frames to
  /// reuse the G34 per-pixel path). Transition legs (both in-window and
  /// out-of-window, including isolated legs) and transparent / undeterminable
  /// stills fail closed with UNSUPPORTED_EDIT_TECHNIQUE.
  Future<SourcePreviewFrame> _applyKeyframedClipMaskWithEffectsIfAny(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame,
    ClipMaskKeyframesSpec spec, {
    required Q? time,
    Q? localTimeOverride,
    required bool layerCoverage,
    required bool isIsolatedTransitionLeg,
  }) async {
    // PEC G52: non-isolated out-of-window frames of a transition leg reuse
    // the non-transition pixel path; isolated legs stay refused.
    if (isIsolatedTransitionLeg || point.secondary != null || time == null) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final assetJson = assetDocument.toJson();
    final assetId = point.assetId;
    if (assetId == null) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    Map? asset;
    for (final a in assetJson['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    StillRgbaImage? transparentStill;
    if (asset != null && asset['kind'] == 'image') {
      final hash = asset['originalBlobHash'];
      if (hash is! String) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final bytes = await (await resolveBlob(hash)).readAsBytes();
      final img = decodeStillAlphaPng(bytes);
      final opaque = img != null
          ? !img.hasTransparency
          : _isOpaqueNoTrnsPng(bytes);
      if (!opaque) {
        // PEC G51: decodable transparent still whose decoded size equals the
        // frame size is admitted on non-transition legs (handled below with the
        // G40 / G42 still-alpha pixel paths). Undeterminable stills and
        // decoded-size != frame-size transparent stills stay fail-closed.
        if (img != null &&
            img.hasTransparency &&
            img.width == frame.width &&
            img.height == frame.height) {
          transparentStill = img;
        } else {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
      }
    }
    Map? clip;
    Map? seq;
    for (final s in json['sequences'] as List) {
      if (s is! Map) continue;
      for (final t in s['tracks'] as List) {
        if (t is! Map) continue;
        for (final c in t['items'] as List) {
          if (c is Map && c['id'] == point.clipId) {
            clip = c;
            seq = s;
            break;
          }
        }
        if (clip != null) break;
      }
      if (clip != null) break;
    }
    if (clip == null || seq == null) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (transparentStill != null) {
      // PEC G53: a transparent still whose decoded size differs from the
      // canvas stays fail-closed even when the mask size differs from the
      // still frame size (previously refused by the mask-size check).
      final canvas = seq['canvas'];
      if (canvas is Map &&
          (transparentStill.width != canvas['width'] ||
              transparentStill.height != canvas['height'])) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    final fr = seq['frameRate'] as Map;
    final fps = FrameRate(fr['n'] as int, fr['d'] as int);
    final deliveryTime = fps.quantize(time, Rounding.floor);
    final clipStart = Q.fromJson(clip['timelineRange']['start']);
    final transform = clipMaskTransformAt(
      spec,
      localTimeOverride ?? (deliveryTime - clipStart),
    );
    final det = transform[0] * transform[3] - transform[1] * transform[2];
    if (!det.isFinite || det.abs() <= 1e-12) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    if (transparentStill != null) {
      // PEC G51 (G50 subset): Dart-decoded straight RGBA (native drops still
      // alpha), evaluated mask transform passed directly (identity included;
      // G42 delegates identity to G35). No YUV420 round trip, as G42.
      final coverage = resampleStillAlphaTransformedMaskWithEffects(
        rgba: transparentStill.rgba,
        width: transparentStill.width,
        height: transparentStill.height,
        maskGray: mask.gray,
        maskWidth: mask.width,
        maskHeight: mask.height,
        maskTransform: transform,
        invert: spec.invert,
        transform2d: point.transform2d,
        rasterEffects: point.rasterEffects,
      );
      final stillRgba = layerCoverage
          ? coverage
          : composeStillAlphaBlackComposite(
              rgba: coverage,
              width: transparentStill.width,
              height: transparentStill.height,
              opacityQ16: point.opacityQ16,
            );
      return SourcePreviewFrame({
        'width': frame.width,
        'height': frame.height,
        'rgba': stillRgba,
        'pts': frame.pts.toString(),
        'startPts': frame.startPts.toString(),
        'timeBase': frame.timeBase.toJson(),
        'packetsRead': frame.packetsRead,
      });
    }
    final source = await previewAssetSource(
      assetId,
      resolveClipRetimeSourceTime(point.clipId, point.sourceTime),
      assetDocument: assetDocument,
      layerCoverage: true,
    );
    if (source.width != frame.width || source.height != frame.height) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final rgba = resampleMaskedSourceWithEffects(
      sourceRgba: source.rgba,
      maskGray: mask.gray,
      maskWidth: mask.width,
      maskHeight: mask.height,
      invert: spec.invert,
      width: frame.width,
      height: frame.height,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
      opacityQ16: point.opacityQ16,
      layerCoverage: layerCoverage,
      maskTransform: isIdentityMaskTransform(transform) ? null : transform,
    );
    var out = rgba;
    // Same black-composite RGBA -> YUV420P -> RGBA round trip as G34 / G38.
    final media = _media;
    if (!layerCoverage && media != null) {
      final yuv = media.convertProgramRgbaToYuv420(
        ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'pec-g50-mask-keyframes-effects',
          ),
          width: frame.width,
          height: frame.height,
          rgba: rgba,
        ),
      );
      out = Uint8List.fromList(media.previewProgramYuv420(yuv).rgba);
    }
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': out,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G49: true when [clipId] carries an admitted transform-keyframed mask
  /// on a non-transition leg (never an isolated transition leg).
  bool _clipMaskTransformKeyframesAdmitted(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    String clipId, {
    required bool isIsolatedTransitionLeg,
  }) {
    if (isIsolatedTransitionLeg) return false;
    // PEC G52: out-of-window transition-leg frames are admitted (see G50).
    try {
      return clipMaskTransformKeyframesSpec(json, clipId) != null;
    } on StudioException {
      return false;
    }
  }

  /// PEC G49: apply a transform-keyframed clip mask at the quantized delivery
  /// frame time, reusing the G26 pixel path when the evaluated transform is
  /// identity and the G36 pixel path otherwise. Transition legs (both in-window
  /// and out-of-window, including isolated legs) and transparent /
  /// undeterminable stills fail closed with UNSUPPORTED_EDIT_TECHNIQUE.
  Future<SourcePreviewFrame> _applyKeyframedClipMaskIfAny(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame,
    ClipMaskKeyframesSpec spec, {
    required Q? time,
    Q? localTimeOverride,
    required bool layerCoverage,
    required bool isIsolatedTransitionLeg,
  }) async {
    // PEC G52: non-isolated out-of-window frames of a transition leg reuse
    // the non-transition pixel path; isolated legs stay refused.
    if (isIsolatedTransitionLeg || time == null) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final assetJson = assetDocument.toJson();
    final assetId = point.assetId;
    StillRgbaImage? transparentStill;
    if (assetId != null) {
      Map? asset;
      for (final a in assetJson['assets'] as List) {
        if (a is Map && a['id'] == assetId) {
          asset = a;
          break;
        }
      }
      if (asset != null && asset['kind'] == 'image') {
        final hash = asset['originalBlobHash'];
        if (hash is! String) {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
        final bytes = await (await resolveBlob(hash)).readAsBytes();
        final img = decodeStillAlphaPng(bytes);
        final opaque = img != null
            ? !img.hasTransparency
            : _isOpaqueNoTrnsPng(bytes);
        if (!opaque) {
          // PEC G51: decodable transparent still whose decoded size equals the
          // frame size is admitted on non-transition legs (handled below with the
          // G40 / G42 still-alpha pixel paths). Undeterminable stills and
          // decoded-size != frame-size transparent stills stay fail-closed.
          if (img != null &&
              img.hasTransparency &&
              img.width == frame.width &&
              img.height == frame.height) {
            transparentStill = img;
          } else {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
        }
      }
    }
    Map? clip;
    Map? seq;
    for (final s in json['sequences'] as List) {
      if (s is! Map) continue;
      for (final t in s['tracks'] as List) {
        if (t is! Map) continue;
        for (final c in t['items'] as List) {
          if (c is Map && c['id'] == point.clipId) {
            clip = c;
            seq = s;
            break;
          }
        }
        if (clip != null) break;
      }
      if (clip != null) break;
    }
    if (clip == null || seq == null) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (transparentStill != null) {
      // PEC G53: a transparent still whose decoded size differs from the
      // canvas stays fail-closed even when the mask size differs from the
      // still frame size (previously refused by the mask-size check).
      final canvas = seq['canvas'];
      if (canvas is Map &&
          (transparentStill.width != canvas['width'] ||
              transparentStill.height != canvas['height'])) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    final fr = seq['frameRate'] as Map;
    final fps = FrameRate(fr['n'] as int, fr['d'] as int);
    final deliveryTime = fps.quantize(time, Rounding.floor);
    final clipStart = Q.fromJson(clip['timelineRange']['start']);
    final transform = clipMaskTransformAt(
      spec,
      localTimeOverride ?? (deliveryTime - clipStart),
    );
    final det = transform[0] * transform[3] - transform[1] * transform[2];
    if (!det.isFinite || det.abs() <= 1e-12) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    if (transparentStill != null) {
      // PEC G51 (G49 subset): Dart-decoded straight RGBA (native drops still
      // alpha), evaluated mask transform passed directly (identity included;
      // G40 delegates identity to G28). No YUV420 round trip, as G40.
      final stillRgba = layerCoverage
          ? composeStillAlphaTransformedMaskCoverageLayer(
              rgba: transparentStill.rgba,
              width: transparentStill.width,
              height: transparentStill.height,
              maskGray: mask.gray,
              maskWidth: mask.width,
              maskHeight: mask.height,
              transform: transform,
              invert: spec.invert,
            )
          : composeStillAlphaTransformedMaskBlackComposite(
              rgba: transparentStill.rgba,
              width: transparentStill.width,
              height: transparentStill.height,
              maskGray: mask.gray,
              maskWidth: mask.width,
              maskHeight: mask.height,
              transform: transform,
              opacityQ16: point.opacityQ16,
              invert: spec.invert,
            );
      return SourcePreviewFrame({
        'width': frame.width,
        'height': frame.height,
        'rgba': stillRgba,
        'pts': frame.pts.toString(),
        'startPts': frame.startPts.toString(),
        'timeBase': frame.timeBase.toJson(),
        'packetsRead': frame.packetsRead,
      });
    }
    final Uint8List rgba;
    if (isIdentityMaskTransform(transform)) {
      rgba = layerCoverage
          ? applyClipMaskToCoverageLayer(
              rgba: frame.rgba,
              width: frame.width,
              height: frame.height,
              maskGray: mask.gray,
              maskWidth: mask.width,
              maskHeight: mask.height,
              invert: spec.invert,
            )
          : applyClipMaskToBlackComposite(
              rgba: frame.rgba,
              width: frame.width,
              height: frame.height,
              maskGray: mask.gray,
              maskWidth: mask.width,
              maskHeight: mask.height,
              invert: spec.invert,
            );
    } else {
      rgba = layerCoverage
          ? applyTransformedClipMaskToCoverageLayer(
              rgba: frame.rgba,
              width: frame.width,
              height: frame.height,
              maskGray: mask.gray,
              maskWidth: mask.width,
              maskHeight: mask.height,
              transform: transform,
              invert: spec.invert,
            )
          : applyTransformedClipMaskToBlackComposite(
              rgba: frame.rgba,
              width: frame.width,
              height: frame.height,
              maskGray: mask.gray,
              maskWidth: mask.width,
              maskHeight: mask.height,
              transform: transform,
              invert: spec.invert,
            );
    }
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G38: true when [clipId] carries an admitted non-identity-transform
  /// mask together with non-identity static same-clip effects; refusals and
  /// other error codes count as not admitted here.
  /// PEC G46: true when [clipId] carries an admitted static identity mask +
  /// same-clip effects (static or animated), and if animated is not a leg of
  /// any transition in the outer full project document [assetDocument].
  bool _clipMaskEffectsAdmittedOutsideTransitions(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    String clipId,
  ) {
    if (!clipMaskSameClipEffectsActive(json, clipId)) return false;
    try {
      final spec = clipMaskWithSameClipEffectsSpec(json, clipId);
      // PEC G48: transition legs with static mask + animated same-clip effects
      // are admitted (per-frame isolated leg baking).
      return spec != null;
    } on StudioException {
      return false;
    }
  }

  /// PEC G47: when the same-clip effects are animated, the clip must not be a
  /// leg of any transition in the outer full project document [assetDocument].
  bool _clipMaskTransformEffectsAdmitted(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    String clipId,
  ) {
    try {
      // PEC G48: transition legs with non-identity static mask.transform +
      // animated same-clip effects are admitted (per-frame isolated leg baking).
      return clipMaskTransformWithSameClipEffectsSpec(json, clipId) != null &&
          clipMaskSameClipEffectsActive(json, clipId);
    } on StudioException {
      return false;
    }
  }

  /// PEC G38: non-identity invertible static mask transform [spec] combined
  /// with non-identity static same-clip crop / transform2d / colorBasic on a
  /// video or opaque still, outside transition windows. Samples the pre-effect
  /// source frame (coverage mode, no effects), evaluates the transformed mask
  /// coverage in source coordinates (G36 inverse-mapped bilinear) and
  /// resamples with the G34 math. Transparent or undeterminable stills (G35)
  /// stay refused with UNSUPPORTED_EDIT_TECHNIQUE.
  Future<SourcePreviewFrame> _applyTransformedClipMaskWithEffectsIfAny(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame,
    ClipMaskTransformEffectsSpec spec, {
    required bool layerCoverage,
    bool allowTransparentStill = false,
  }) async {
    final assetId = point.assetId;
    if (assetId == null) return frame;
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    if (asset == null) return frame;
    if (asset['kind'] == 'image') {
      final hash = asset['originalBlobHash'];
      if (hash is! String) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final bytes = await (await resolveBlob(hash)).readAsBytes();
      final img = decodeStillAlphaPng(bytes);
      final opaque = img != null
          ? !img.hasTransparency
          : _isOpaqueNoTrnsPng(bytes);
      if (!opaque) {
        // PEC G42: transparent still (G27/G29/G31 decode subset) +
        // non-identity invertible static mask.transform + same-clip
        // non-identity static effects, only outside isolated transition legs
        // ([allowTransparentStill]) and only when the clip is not a leg of
        // any transition in the project.
        if (allowTransparentStill &&
            img != null &&
            img.hasTransparency &&
            img.width == frame.width &&
            img.height == frame.height &&
            _clipAllowsTransparentStillMaskTransform(json, point.clipId)) {
          return _applyStillAlphaTransformedMaskWithEffectsIfAny(
            spec,
            img,
            point,
            frame,
            layerCoverage: layerCoverage,
          );
        }
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final source = await previewAssetSource(
      assetId,
      resolveClipRetimeSourceTime(point.clipId, point.sourceTime),
      assetDocument: assetDocument,
      layerCoverage: true,
    );
    if (source.width != frame.width || source.height != frame.height) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final rgba = resampleMaskedSourceWithEffects(
      sourceRgba: source.rgba,
      maskGray: mask.gray,
      maskWidth: mask.width,
      maskHeight: mask.height,
      invert: spec.invert,
      width: frame.width,
      height: frame.height,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
      opacityQ16: point.opacityQ16,
      layerCoverage: layerCoverage,
      maskTransform: spec.transform,
    );
    var out = rgba;
    // Same black-composite RGBA -> YUV420P -> RGBA round trip as G34.
    final media = _media;
    if (!layerCoverage && media != null) {
      final yuv = media.convertProgramRgbaToYuv420(
        ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'pec-g38-mask-transform-effects',
          ),
          width: frame.width,
          height: frame.height,
          rgba: rgba,
        ),
      );
      out = Uint8List.fromList(media.previewProgramYuv420(yuv).rgba);
    }
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': out,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G42: transparent still + non-identity invertible static
  /// mask.transform + same-clip non-identity static effects (outside
  /// transition windows). Uses Dart-decoded straight RGBA (native drops still
  /// alpha) and resamples with [resampleStillAlphaTransformedMaskWithEffects].
  Future<SourcePreviewFrame> _applyStillAlphaTransformedMaskWithEffectsIfAny(
    ClipMaskTransformEffectsSpec spec,
    StillRgbaImage img,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required bool layerCoverage,
  }) async {
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final coverage = resampleStillAlphaTransformedMaskWithEffects(
      rgba: img.rgba,
      width: img.width,
      height: img.height,
      maskGray: mask.gray,
      maskWidth: mask.width,
      maskHeight: mask.height,
      maskTransform: spec.transform,
      invert: spec.invert,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
    );
    final rgba = layerCoverage
        ? coverage
        : composeStillAlphaBlackComposite(
            rgba: coverage,
            width: img.width,
            height: img.height,
            opacityQ16: point.opacityQ16,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G40: true when [clipId] is the left or right leg of any transition
  /// stored in the project document.
  bool _clipIsTransitionLeg(Map<String, dynamic> json, String clipId) {
    final transitions = json['transitions'];
    if (transitions is! List) return false;
    for (final t in transitions) {
      if (t is Map &&
          (t['leftClipId'] == clipId || t['rightClipId'] == clipId)) {
        return true;
      }
    }
    return false;
  }

  /// PEC G45: true when [clipId] participates in any non-dissolve transition
  /// (either a non-'dissolve' entry in transitions or any of the 8 effect-based
  /// non-dissolve transition types).
  bool _clipIsNonDissolveTransitionLeg(
    Map<String, dynamic> json,
    String clipId,
  ) {
    final transitions = json['transitions'];
    if (transitions is List) {
      for (final t in transitions) {
        if (t is Map &&
            t['kind'] != 'dissolve' &&
            (t['leftClipId'] == clipId || t['rightClipId'] == clipId)) {
          return true;
        }
      }
    }
    for (final list in [
      lumaWipeEffects(json),
      pushTransitionEffects(json),
      slideTransitionEffects(json),
      wipeTransitionEffects(json),
      dipToColorTransitionEffects(json),
      irisWipeTransitionEffects(json),
      clockWipeTransitionEffects(json),
      zoomTransitionEffects(json),
    ]) {
      for (final e in list) {
        final p = e['parameters'];
        if (p is Map &&
            (p['leftClipId'] == clipId || p['rightClipId'] == clipId)) {
          return true;
        }
      }
    }
    return false;
  }

  /// PEC G45: true when [clipId] is a leg of a 'dissolve' transition and not
  /// a leg of any non-dissolve transition.
  bool _clipIsDissolveOnlyTransitionLeg(
    Map<String, dynamic> json,
    String clipId,
  ) {
    if (_clipIsNonDissolveTransitionLeg(json, clipId)) return false;
    final transitions = json['transitions'];
    if (transitions is! List) return false;
    for (final t in transitions) {
      if (t is Map &&
          t['kind'] == 'dissolve' &&
          (t['leftClipId'] == clipId || t['rightClipId'] == clipId)) {
        return true;
      }
    }
    return false;
  }

  /// PEC G45: admits non-transition clips and dissolve-only transition legs
  /// for transparent still + non-identity mask.transform; keeps non-dissolve
  /// transition legs refused.
  bool _clipAllowsTransparentStillMaskTransform(
    Map<String, dynamic> json,
    String clipId,
  ) {
    if (_clipIsNonDissolveTransitionLeg(json, clipId)) return false;
    return !_clipIsTransitionLeg(json, clipId) ||
        _clipIsDissolveOnlyTransitionLeg(json, clipId);
  }

  /// PEC G45: determines from the outer project JSON whether the active clip
  /// in [isolatedLegDoc] at [time] belongs strictly to a dissolve transition.
  bool _isolatedLegIsDissolveOnly(
    Map<String, dynamic> outerJson,
    ProjectDocument isolatedLegDoc,
    Q time,
  ) {
    final seqs = isolatedLegDoc.toJson()['sequences'];
    if (seqs is! List || seqs.isEmpty) return false;
    final tracks = (seqs.first as Map)['tracks'];
    if (tracks is! List) return false;
    final videoTracks = tracks
        .whereType<Map>()
        .where((t) => t['kind'] == 'video')
        .toList();
    if (videoTracks.length != 1) return false;
    final items = videoTracks.single['items'];
    if (items is! List) return false;
    for (final item in items.whereType<Map>()) {
      if (item['source'] == null) continue;
      final range = item['timelineRange'];
      if (range is! Map) continue;
      final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      if (time >= start && time < start + dur) {
        final id = item['id'];
        return id is String && _clipIsDissolveOnlyTransitionLeg(outerJson, id);
      }
    }
    return false;
  }

  /// PEC G40: transparent still + non-identity mask transform. Uses the
  /// Dart-decoded straight RGBA (native drops still alpha) and applies the
  /// transformed mask coverage in the same step.
  Future<SourcePreviewFrame> _applyStillAlphaTransformedMask(
    ClipMaskTransformSpec spec,
    StillRgbaImage img,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required bool layerCoverage,
  }) async {
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final rgba = layerCoverage
        ? composeStillAlphaTransformedMaskCoverageLayer(
            rgba: img.rgba,
            width: img.width,
            height: img.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            transform: spec.transform,
            invert: spec.invert,
          )
        : composeStillAlphaTransformedMaskBlackComposite(
            rgba: img.rgba,
            width: img.width,
            height: img.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            transform: spec.transform,
            opacityQ16: point.opacityQ16,
            invert: spec.invert,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G36: apply [spec] (non-identity mask transform) by inverse-mapped
  /// bilinear sampling in source coordinates. Video and opaque stills only;
  /// transparent or undeterminable stills and mask size mismatch stay
  /// refused with UNSUPPORTED_EDIT_TECHNIQUE.
  Future<SourcePreviewFrame> _applyTransformedClipMaskIfAny(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame,
    ClipMaskTransformSpec spec, {
    required bool layerCoverage,
    bool allowTransparentStill = false,
  }) async {
    final assetId = point.assetId;
    if (assetId != null) {
      Map? asset;
      for (final a in assetDocument.toJson()['assets'] as List) {
        if (a is Map && a['id'] == assetId) {
          asset = a;
          break;
        }
      }
      if (asset != null && asset['kind'] == 'image') {
        final hash = asset['originalBlobHash'];
        if (hash is! String) {
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
        final bytes = await (await resolveBlob(hash)).readAsBytes();
        final img = decodeStillAlphaPng(bytes);
        final opaque = img != null
            ? !img.hasTransparency
            : _isOpaqueNoTrnsPng(bytes);
        if (!opaque) {
          // PEC G40: transparent still (G27/G29/G31 decode subset) +
          // non-identity mask transform, only outside isolated transition
          // legs ([allowTransparentStill]) and only when the clip is not a
          // leg of any transition in the project.
          if (allowTransparentStill &&
              img != null &&
              img.hasTransparency &&
              img.width == frame.width &&
              img.height == frame.height &&
              _clipAllowsTransparentStillMaskTransform(json, point.clipId)) {
            return _applyStillAlphaTransformedMask(
              spec,
              img,
              point,
              frame,
              layerCoverage: layerCoverage,
            );
          }
          throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
        }
      }
    }
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final rgba = layerCoverage
        ? applyTransformedClipMaskToCoverageLayer(
            rgba: frame.rgba,
            width: frame.width,
            height: frame.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            transform: spec.transform,
            invert: spec.invert,
          )
        : applyTransformedClipMaskToBlackComposite(
            rgba: frame.rgba,
            width: frame.width,
            height: frame.height,
            maskGray: mask.gray,
            maskWidth: mask.width,
            maskHeight: mask.height,
            transform: spec.transform,
            invert: spec.invert,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G34: admitted G26 mask on a video or opaque still whose same-clip
  /// crop / transform2d / colorBasic is non-identity and static. Samples the
  /// pre-effect source frame (coverage mode, no effects), applies the mask in
  /// source coordinates and resamples with the native render_opacity_frame
  /// math. Transparent or undeterminable stills stay refused.
  Future<SourcePreviewFrame> _applyClipMaskWithEffectsIfAny(
    Map<String, dynamic> json,
    ProjectDocument assetDocument,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required bool layerCoverage,
  }) async {
    final spec = clipMaskWithSameClipEffectsSpec(json, point.clipId);
    if (spec == null) return frame;
    final assetId = point.assetId;
    if (assetId == null) return frame;
    Map? asset;
    for (final a in assetDocument.toJson()['assets'] as List) {
      if (a is Map && a['id'] == assetId) {
        asset = a;
        break;
      }
    }
    if (asset == null) return frame;
    if (asset['kind'] == 'image') {
      final hash = asset['originalBlobHash'];
      if (hash is! String) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final bytes = await (await resolveBlob(hash)).readAsBytes();
      final img = decodeStillAlphaPng(bytes);
      final opaque = img != null
          ? !img.hasTransparency
          : _isOpaqueNoTrnsPng(bytes);
      if (!opaque) {
        // PEC G35: transparent still (G27/G29/G31 decode subset, some
        // alpha < 255) + mask + non-identity static effects.
        if (img != null && img.hasTransparency) {
          return _applyStillAlphaMaskWithEffectsIfAny(
            spec,
            img,
            point,
            frame,
            layerCoverage: layerCoverage,
          );
        }
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final source = await previewAssetSource(
      assetId,
      resolveClipRetimeSourceTime(point.clipId, point.sourceTime),
      assetDocument: assetDocument,
      layerCoverage: true,
    );
    if (source.width != frame.width || source.height != frame.height) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final rgba = resampleMaskedSourceWithEffects(
      sourceRgba: source.rgba,
      maskGray: mask.gray,
      maskWidth: mask.width,
      maskHeight: mask.height,
      invert: spec.invert,
      width: frame.width,
      height: frame.height,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
      opacityQ16: point.opacityQ16,
      layerCoverage: layerCoverage,
    );
    var out = rgba;
    // PEC G34: in single-track black-composite mode native render_opacity_frame
    // writes YUV420P (studio_media.cpp:639-641) and preview_pixels converts it
    // back to RGBA. Apply the same RGBA -> YUV420P -> RGBA round trip so the
    // masked result matches the no-mask native output. Coverage mode returns
    // straight RGBA natively, so no round trip there.
    final media = _media;
    if (!layerCoverage && media != null) {
      final yuv = media.convertProgramRgbaToYuv420(
        ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'pec-g34-clip-mask-effects',
          ),
          width: frame.width,
          height: frame.height,
          rgba: rgba,
        ),
      );
      out = Uint8List.fromList(media.previewProgramYuv420(yuv).rgba);
    }
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': out,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G35: transparent still (decoded straight RGBA [img], some alpha
  /// < 255) with an admitted G26 mask [spec] and non-identity static
  /// same-clip crop / transform2d / colorBasic. Multiplies the still alpha by
  /// the mask coverage in source coordinates and resamples with the G33
  /// premultiplied math; coverage mode returns straight RGB + coverage, black
  /// mode composites over black with opacity applied once (G27).
  Future<SourcePreviewFrame> _applyStillAlphaMaskWithEffectsIfAny(
    ClipMaskSpec spec,
    StillRgbaImage img,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required bool layerCoverage,
  }) async {
    if (img.width != frame.width || img.height != frame.height) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    var mask = _clipMaskCache[spec.blobHash];
    if (mask == null) {
      final file = await resolveBlob(spec.blobHash);
      mask = decodeMaskGrayPng(await file.readAsBytes());
      _clipMaskCache[spec.blobHash] = mask;
    }
    final coverage = resampleStillAlphaMaskWithEffects(
      rgba: img.rgba,
      width: img.width,
      height: img.height,
      maskGray: mask.gray,
      maskWidth: mask.width,
      maskHeight: mask.height,
      invert: spec.invert,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
    );
    final rgba = layerCoverage
        ? coverage
        : composeStillAlphaBlackComposite(
            rgba: coverage,
            width: img.width,
            height: img.height,
            opacityQ16: point.opacityQ16,
          );
    return SourcePreviewFrame({
      'width': frame.width,
      'height': frame.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  /// PEC G34: true for a PNG with colour type 0 or 2 and no tRNS chunk (the
  /// native opaque still path). Other formats are not determinable.
  static bool _isOpaqueNoTrnsPng(List<int> bytes) {
    const sig = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
    if (bytes.length < 33) return false;
    for (var i = 0; i < 8; i++) {
      if (bytes[i] != sig[i]) return false;
    }
    if (bytes[12] != 0x49 ||
        bytes[13] != 0x48 ||
        bytes[14] != 0x44 ||
        bytes[15] != 0x52) {
      return false;
    }
    final colorType = bytes[25];
    if (colorType != 0 && colorType != 2) return false;
    var o = 8;
    while (o + 12 <= bytes.length) {
      final len = (bytes[o] << 24) |
          (bytes[o + 1] << 16) |
          (bytes[o + 2] << 8) |
          bytes[o + 3];
      if (len < 0 || o + 12 + len > bytes.length) return false;
      final t = o + 4;
      final type = String.fromCharCodes(bytes.sublist(t, t + 4));
      if (type == 'tRNS') return false;
      if (type == 'IEND') return true;
      o += 12 + len;
    }
    return false;
  }

  /// PEC G30 §3.3: dissolve window with an admitted G26 mask on either leg.
  /// Samples each leg in isolation (single clip, no transition, so G26 mask
  /// and still alpha are applied once per leg by the shared path), then blends
  /// in scene-linear BT.709: black-composite via
  /// [composeClipMaskDissolveBlackComposite], coverage via
  /// [composeDissolveCoverageLayer]. Preview and export share this path.
  Future<SourcePreviewFrame> _composeMaskedDissolveLegs(
    ProjectDocument document,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required Q time,
    required ProjectDocument assetDocument,
    required bool allowSourceCanvasMismatch,
    required bool layerCoverage,
  }) async {
    final json = document.toJson();
    final rightPoint = point.secondary!;
    final left = await _sampleIsolatedTransitionLeg(
      json,
      point,
      time: time,
      assetDocument: assetDocument,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      layerCoverage: layerCoverage,
      allowTransparentStillMaskTransform: true,
    );
    final right = await _sampleIsolatedTransitionLeg(
      json,
      rightPoint,
      time: time,
      assetDocument: assetDocument,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      layerCoverage: layerCoverage,
      allowTransparentStillMaskTransform: true,
    );
    if (left.width != right.width || left.height != right.height) {
      throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
    }
    final Uint8List rgba;
    if (layerCoverage) {
      rgba = composeDissolveCoverageLayer(
        width: left.width,
        height: left.height,
        left: left.rgba,
        right: right.rgba,
        mixQ16: point.mixQ16,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else {
      // Native render_dissolve_frame applies the right leg opacity in linear
      // light before blending and fixes the left leg opacity at 65536
      // (studio_media.cpp:1964). Isolated legs are rendered at opacity 1.0.
      var rightRgba = right.rgba;
      final oR = rightPoint.opacityQ16;
      if (oR != 65536) {
        final o = oR.clamp(0, 65536) / 65536.0;
        rightRgba = Uint8List.fromList(rightRgba);
        for (var i = 0; i < rightRgba.length; i += 4) {
          for (var ch = 0; ch < 3; ch++) {
            rightRgba[i + ch] = encodeBt709(decodeBt709(rightRgba[i + ch]) * o);
          }
        }
      }
      rgba = composeClipMaskDissolveBlackComposite(
        width: left.width,
        height: left.height,
        left: left.rgba,
        right: rightRgba,
        mixQ16: point.mixQ16,
      );
    }
    return SourcePreviewFrame({
      'width': left.width,
      'height': left.height,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  Future<SourcePreviewFrame> _sampleIsolatedTransitionLeg(
    Map<String, dynamic> projectJson,
    TimelineVideoPoint leg, {
    required Q time,
    required ProjectDocument assetDocument,
    required bool allowSourceCanvasMismatch,
    required bool layerCoverage,
    bool allowTransparentStillMaskTransform = false,
  }) {
    final legDoc = ProjectDocument.fromJson(
      projectJsonWithIsolatedTransitionLeg(projectJson, leg: leg, time: time),
    );
    return _previewTimelineDocument(
      legDoc,
      time,
      trackLiveProject: false,
      assetDocument: assetDocument,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      layerCoverage: layerCoverage,
      allowTransparentStillMaskTransform: allowTransparentStillMaskTransform,
      isIsolatedTransitionLeg: true,
    );
  }

  /// PEC G32 §3.3: non-dissolve transition window (wipe / push / slide /
  /// dipToColor / irisWipe / clockWipe / lumaWipe / zoom) with an admitted
  /// G26 mask on either leg. Both legs are sampled in isolation with
  /// layerCoverage: true so G26 mask is applied once per leg, dispatched to
  /// the shared G18-G25 coverage compositor, and composited over black via
  /// [composeCoverageLayerOverBlack] when the caller requested black-composite.
  Future<SourcePreviewFrame> _composeMaskedNonDissolveLegs(
    ProjectDocument document,
    TimelineVideoPoint point,
    SourcePreviewFrame frame, {
    required Q time,
    required ProjectDocument assetDocument,
    required bool allowSourceCanvasMismatch,
    required bool layerCoverage,
  }) async {
    final json = document.toJson();
    final rightPoint = point.secondary!;
    final left = await _sampleIsolatedTransitionLeg(
      json,
      point,
      time: time,
      assetDocument: assetDocument,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      layerCoverage: true,
    );
    final right = await _sampleIsolatedTransitionLeg(
      json,
      rightPoint,
      time: time,
      assetDocument: assetDocument,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      layerCoverage: true,
    );
    if (left.width != right.width || left.height != right.height) {
      throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
    }
    final w = left.width;
    final h = left.height;
    // In single-track black-composite mode (layerCoverage == false), native
    // transition renderers apply point.opacityQ16 to the left leg only
    // (studio_media.cpp:1794), whereas coverage mode leaves left-leg opacity
    // at 65536 for the caller (studio_media.cpp:1956). Isolated legs are
    // sampled at opacity 1.0, so attenuate left coverage once here when
    // !layerCoverage && point.opacityQ16 != 65536.
    var leftRgba = left.rgba;
    if (!layerCoverage && point.opacityQ16 != 65536) {
      final oL = point.opacityQ16.clamp(0, 65536) / 65536.0;
      leftRgba = Uint8List.fromList(leftRgba);
      for (var i = 0; i < leftRgba.length; i += 4) {
        final c = (leftRgba[i + 3] * oL).round().clamp(0, 255);
        leftRgba[i + 3] = c;
        if (c == 0) {
          leftRgba[i] = 0;
          leftRgba[i + 1] = 0;
          leftRgba[i + 2] = 0;
        }
      }
    }
    final Uint8List coverage;
    if (point.wipe != null) {
      final wipe = point.wipe!;
      coverage = composeWipeCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: wipeSampleProgressAsDouble(wipe),
        direction: wipe.direction,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.push != null) {
      final push = point.push!;
      coverage = composePushCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: pushSampleProgressAsDouble(push),
        direction: push.direction,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.slide != null) {
      final slide = point.slide!;
      coverage = composeSlideCoverageLayer(
        width: w,
        height: h,
        outgoing: leftRgba,
        incoming: right.rgba,
        progress: slideSampleProgressAsDouble(slide),
        direction: slide.direction,
        incomingOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.dipToColor != null) {
      final dip = point.dipToColor!;
      coverage = composeDipToColorCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: dipToColorSampleProgressAsDouble(dip),
        colorRgb: dip.colorRgb,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.irisWipe != null) {
      final iris = point.irisWipe!;
      coverage = composeIrisWipeCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: irisWipeSampleProgressAsDouble(iris),
        mode: iris.mode,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.clockWipe != null) {
      final clock = point.clockWipe!;
      coverage = composeClockWipeCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: clockWipeSampleProgressAsDouble(clock),
        direction: clock.direction,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.lumaWipe != null) {
      final luma = point.lumaWipe!;
      coverage = composeLumaWipeCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: lumaWipeSampleProgressAsDouble(luma),
        softness: luma.softness,
        invert: luma.invert,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else if (point.zoom != null) {
      final zoom = point.zoom!;
      coverage = composeZoomCoverageLayer(
        width: w,
        height: h,
        left: leftRgba,
        right: right.rgba,
        progress: zoomSampleProgressAsDouble(zoom),
        mode: zoom.mode,
        rightOpacityQ16: rightPoint.opacityQ16,
      );
    } else {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    final rgba = layerCoverage
        ? coverage
        : composeCoverageLayerOverBlack(
            rgba: coverage,
            width: w,
            height: h,
          );
    return SourcePreviewFrame({
      'width': w,
      'height': h,
      'rgba': rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  Future<void> _refreshWorkbenchPlaceholderStreams(
    Map asset,
    File file,
  ) async {
    final media = _media;
    final streams = asset['streams'];
    if (media == null || streams is! List) return;
    Map<String, dynamic>? fact;
    for (final raw in streams) {
      if (raw is! Map) continue;
      final placeholder =
          raw['codec'] == 'unknown' ||
          (raw['type'] == 'video' &&
              (raw['color'] == null || raw['width'] == null));
      if (!placeholder) continue;
      fact ??= await media.probeAsync(file);
      final probed = (fact['streams'] as List).cast<Map>();
      final sameType = probed.where((p) => p['type'] == raw['type']).toList();
      if (sameType.length != 1) continue;
      final observed = streamDocument(
        Map<String, dynamic>.from(sameType.single),
        assetId: asset['id'] as String,
      );
      final id = raw['id'];
      raw
        ..clear()
        ..addAll(observed)
        ..['id'] = id;
      _samplingStreamIndexByStreamId[id as String] =
          sameType.single['index'] as int;
    }
  }

  /// Probed stream for a document stream. Document streams written by the SDK
  /// use `$assetId:stream-<index>` ids and keep the positional lookup. Only
  /// workbench placeholders refreshed on a sampling copy use the recorded
  /// probed index.
  Map<String, dynamic> _probedStreamFor(
    Map asset,
    Map stream,
    Map<String, dynamic> fact,
  ) {
    final recorded = _samplingStreamIndexByStreamId[stream['id']];
    final probed = (fact['streams'] as List).cast<Map>();
    if (recorded != null) {
      return Map<String, dynamic>.from(
        probed.singleWhere((p) => p['index'] == recorded),
      );
    }
    final position = (asset['streams'] as List).indexWhere(
      (v) => v['id'] == stream['id'],
    );
    return probed[position] as Map<String, dynamic>;
  }

  /// Preview a specific [ProjectDocument] (live or export-fixed clone content).
  ///
  /// When [document] is not the live project, live edits do not abort the
  /// preview with [PREVIEW_PROJECT_CHANGED] — required for export-task frames
  /// that must stay fixed after export start.

  /// Design 3.11 item 9: same Dart file-LUT evaluation as [S1ProgramCompositor]
  /// (before captions). Used only by [previewTimelineAt] for single-track
  /// still preview. Must not run inside [_previewTimelineDocument] — that
  /// path feeds S1NativeCpuFrameSource and would double-apply with compose.
  SourcePreviewFrame _applyTimelineFileLutsToPreviewFrame(
    SourcePreviewFrame frame,
    ProjectDocument document,
  ) {
    final applied = applyFileLutsFromProjectJson(
      ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'foundation-still-preview',
        ),
        width: frame.width,
        height: frame.height,
        rgba: Uint8List.fromList(frame.rgba),
      ),
      project: Map<String, dynamic>.from(document.toJson()),
    );
    if (identical(applied.rgba, frame.rgba) ||
        applied.rgba.length != frame.rgba.length) {
      // No LUT / length guard — rebuild frame map when pixels changed.
    }
    final same = applied.rgba.length == frame.rgba.length;
    var changed = !same;
    if (same) {
      for (var i = 0; i < applied.rgba.length; i++) {
        if (applied.rgba[i] != frame.rgba[i]) {
          changed = true;
          break;
        }
      }
    }
    if (!changed) return frame;
    return SourcePreviewFrame({
      'width': applied.width,
      'height': applied.height,
      'rgba': applied.rgba,
      'pts': frame.pts.toString(),
      'startPts': frame.startPts.toString(),
      'timeBase': frame.timeBase.toJson(),
      'packetsRead': frame.packetsRead,
    });
  }

  Future<SourcePreviewFrame> previewTimelineDocumentAt(
    ProjectDocument document,
    Q time,
  ) async {
    _requireMedia();
    // trackLive / liveAtStart before first await — same race as previewTimelineAt.
    final liveAtStart = current;
    final trackLive = document.hash == liveAtStart.hash;
    final sampled = await admitWorkbenchMediaForPictureSampling(document);
    return _previewTimelineDocument(
      sampled,
      time,
      trackLiveProject: trackLive,
      liveProjectAtStart: liveAtStart,
      assetDocument: sampled,
      // Bound as S1NativeCpuFrameSource.previewDocumentAt (program-frame
      // sampling): video sources of a different size are fitted onto the
      // program canvas by the compositor after decode.
      allowSourceCanvasMismatch: true,
    );
  }

  /// PEC G12: sample a single-track copy as straight BT.709 RGB + geometric
  /// coverage alpha C for multi-video track stacking.
  Future<SourcePreviewFrame> previewTimelineLayerDocumentAt(
    ProjectDocument document,
    Q time,
  ) async {
    _requireMedia();
    final liveAtStart = current;
    final trackLive = document.hash == liveAtStart.hash;
    final sampled = await admitWorkbenchMediaForPictureSampling(document);
    return _previewTimelineDocument(
      sampled,
      time,
      trackLiveProject: trackLive,
      liveProjectAtStart: liveAtStart,
      assetDocument: sampled,
      allowSourceCanvasMismatch: true,
      layerCoverage: true,
    );
  }

  Future<SourcePreviewFrame> _previewTimelineDocument(
    ProjectDocument document,
    Q time, {
    required bool trackLiveProject,
    /// Captured by the public entry **before** any await. When null, falls back
    /// to [current] (only safe for callers that have not awaited yet).
    ProjectDocument? liveProjectAtStart,
    ProjectDocument? assetDocument,
    bool allowSourceCanvasMismatch = false,
    bool layerCoverage = false,
    /// PEC G40: false for isolated transition legs (transparent still +
    /// non-identity mask transform stays refused there).
    bool allowTransparentStillMaskTransform = true,
    /// PEC G49: true when sampling an isolated transition leg whose document
    /// has stripped track transitions; keeps G49 refused on transition legs.
    bool isIsolatedTransitionLeg = false,
  }) async {
    _requireMedia();
    _requireTransformAdapter(document);
    final liveAtStart = liveProjectAtStart ?? current;
    // Multi-video-track: Foundation still / document preview uses the same S1
    // stack as ProgramCompositorMonitor / encodeS1. TimelineVideoGraph keeps
    // its single-track admitS5ProgramScope refusal for adoption and other
    // callers. Single-track docs (including S1 stack's per-track copies) keep
    // the TimelineVideoGraph path below.
    final videoTracks = videoTracksSortedByOrder(
      Map<String, dynamic>.from(document.toJson()),
    );
    if (videoTracks.length > 1) {
      final seq = document.toJson()['sequences'][0] as Map;
      final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
      final duration = Q.fromJson(
        Map<String, dynamic>.from(seq['duration'] as Map),
      );
      final frameCount =
          fps.frameIndex(duration, Rounding.tiesToEven).toInt();
      // Design 3.5: playhead → delivery frame uses floor (same as
      // TimelineVideoGraph.sampleFrame). Duration frameCount stays tiesToEven.
      var deliveryFrameIndex =
          fps.frameIndex(time, Rounding.floor).toInt();
      if (frameCount > 0 && deliveryFrameIndex >= frameCount) {
        deliveryFrameIndex = frameCount - 1;
      }
      if (deliveryFrameIndex < 0) deliveryFrameIndex = 0;
      final stacked = await _composeS1StackedProgramFrame(
        document,
        deliveryFrameIndex,
      );
      if (trackLiveProject && current.hash != liveAtStart.hash) {
        throw const StudioException('PREVIEW_PROJECT_CHANGED');
      }
      return stacked;
    }
    final previewJson = Map<String, dynamic>.from(document.toJson());
    final previewHadCaptions =
        (previewJson['captions'] as List?)?.isNotEmpty ?? false;
    // Picture sampling only: captions are redrawn by S1ProgramCompositor /
    // coverageForCaption. Keep TimelineVideoGraph's default refuse for direct
    // construction and admit; do not refuse program-frame decode here.
    final graph = TimelineVideoGraph(
      document,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      ignoreCaptionsForSampling: previewHadCaptions,
      snapshotBytes: _loadSnapshotBytesFor(document),
      allowOffscreenGroupOpacity: true,
    );
    final layers = graph.sampleLayersAt(time);
    if (layers.isEmpty) {
      final rgba = List<int>.filled(
        graph.previewWidth * graph.previewHeight * 4,
        0,
      );
      for (var i = 3; i < rgba.length; i += 4) {
        rgba[i] = 255;
      }
      if (trackLiveProject && current.hash != liveAtStart.hash) {
        throw const StudioException('PREVIEW_PROJECT_CHANGED');
      }
      // Undecorated sample — program LUT belongs to S1ProgramCompositor /
      // previewTimelineAt outlet, not this shared sampling path.
      return SourcePreviewFrame({
        'width': graph.previewWidth,
        'height': graph.previewHeight,
        'rgba': rgba,
        'pts': '0',
        'startPts': '0',
        'timeBase': Q.of(1).toJson(),
        'packetsRead': 0,
      });
    }
    if (layers.length > 1 || layers.first.isBackground) {
      final composed = await _composeNestedVideoLayers(
        document: document,
        assetDocument: assetDocument ?? document,
        layers: layers,
        time: time,
        width: graph.previewWidth,
        height: graph.previewHeight,
        layerCoverage: layerCoverage,
        allowSourceCanvasMismatch: allowSourceCanvasMismatch,
        allowTransparentStillMaskTransform: allowTransparentStillMaskTransform,
        isIsolatedTransitionLeg: isIsolatedTransitionLeg,
      );
      if (trackLiveProject && current.hash != liveAtStart.hash) {
        throw const StudioException('PREVIEW_PROJECT_CHANGED');
      }
      return composed;
    }
    final point = layers.single;
    final layerDoc = point.sourceDocumentJson != null
        ? ProjectDocument.fromJson(point.sourceDocumentJson!)
        : null;
    final effectiveDoc = layerDoc ?? document;
    final effectiveAssetDoc = layerDoc ?? (assetDocument ?? document);
    final result = await previewAssetSource(
      point.assetId!,
      resolveClipRetimeSourceTime(point.clipId, point.sourceTime),
      assetDocument: effectiveAssetDoc,
      opacityQ16: point.opacityQ16 == 65536 ? null : point.opacityQ16,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
      secondary: point.secondary,
      mixQ16: point.mixQ16,
      lumaWipe: point.lumaWipe,
      push: point.push,
      slide: point.slide,
      wipe: point.wipe,
      dipToColor: point.dipToColor,
      irisWipe: point.irisWipe,
      clockWipe: point.clockWipe,
      zoom: point.zoom,
      layerCoverage: layerCoverage,
    );
    final stillAlpha = await _applyStillAlphaIfAny(
      effectiveDoc,
      effectiveAssetDoc,
      point,
      result,
      layerCoverage: layerCoverage,
      isIsolatedTransitionLeg: isIsolatedTransitionLeg,
    );
    final masked = await _applyClipMaskIfAny(
      effectiveDoc,
      point,
      stillAlpha,
      layerCoverage: layerCoverage,
      time: time,
      localTimeOverride: point.leafLocalTime,
      assetDocument: effectiveAssetDoc,
      allowSourceCanvasMismatch: allowSourceCanvasMismatch,
      allowTransparentStill: allowTransparentStillMaskTransform,
      isIsolatedTransitionLeg: isIsolatedTransitionLeg,
    );
    if (trackLiveProject && current.hash != liveAtStart.hash) {
      throw const StudioException('PREVIEW_PROJECT_CHANGED');
    }
    return masked;
  }

  Map<String, List<int>>? _loadSnapshotBytesFor(ProjectDocument doc) {
    if (_blobs == null) return null;
    final retained = doc.toJson()['retainedSources'];
    if (retained is! List || retained.isEmpty) return null;
    return loadDeclaredSnapshotBytes(_blobs!, doc);
  }

  static Map<String, dynamic>? _findAssetInDocumentJson(
    Map<String, dynamic> docJson,
    String assetId,
  ) {
    for (final raw in (docJson['assets'] as List? ?? const [])) {
      if (raw is Map && raw['id'] == assetId) {
        return Map<String, dynamic>.from(raw);
      }
    }
    return null;
  }

  Future<SourcePreviewFrame> _composeNestedVideoLayers({
    required ProjectDocument document,
    required ProjectDocument assetDocument,
    required List<TimelineVideoPoint> layers,
    required Q time,
    required int width,
    required int height,
    required bool layerCoverage,
    required bool allowSourceCanvasMismatch,
    required bool allowTransparentStillMaskTransform,
    required bool isIsolatedTransitionLeg,
  }) async {
    final snapshotDocCache = Map<Map<String, dynamic>, ProjectDocument>.identity();
    final renderedLayers = <NestedRenderedRgbaLayer>[];
    for (final layer in layers) {
      if (layer.isBackground) {
        final bg8 =
            parseOpaqueSequenceBackgroundRgba(layer.backgroundRGBA) ??
            const [0, 0, 0, 255];
        var bgRgba = opaqueProgramBackgroundRgba(width, height, bg8);
        if (layer.transform2d != null) {
          bgRgba = resampleStillAlphaWithEffects(
            rgba: bgRgba,
            width: width,
            height: height,
            transform2d: layer.transform2d,
          );
        }
        if (layer.opacityQ16 < 65536) {
          final op = layer.opacityQ16;
          for (var i = 3; i < bgRgba.length; i += 4) {
            bgRgba[i] = ((bgRgba[i] * op) + 32768) >> 16;
          }
        }
        renderedLayers.add(
          NestedRenderedRgbaLayer(
            rgba: bgRgba,
            groupStack: layer.groupStack,
          ),
        );
        continue;
      }
      final snapJson = layer.sourceDocumentJson;
      final layerDoc = snapJson != null
          ? (snapshotDocCache[snapJson] ??= ProjectDocument.fromJson(snapJson))
          : null;
      final effectiveDoc = layerDoc ?? document;
      final effectiveAssetDoc = layerDoc ?? assetDocument;
      final decoded = await previewAssetSource(
        layer.assetId!,
        layer.sourceTime,
        assetDocument: effectiveAssetDoc,
        opacityQ16: layer.opacityQ16 == 65536 ? null : layer.opacityQ16,
        transform2d: layer.transform2d,
        rasterEffects: layer.rasterEffects,
        layerCoverage: true,
      );
      final stillAlpha = await _applyStillAlphaIfAny(
        effectiveDoc,
        effectiveAssetDoc,
        layer,
        decoded,
        layerCoverage: true,
        isIsolatedTransitionLeg: isIsolatedTransitionLeg,
      );
      final masked = await _applyClipMaskIfAny(
        effectiveDoc,
        layer,
        stillAlpha,
        layerCoverage: true,
        time: time,
        localTimeOverride: layer.leafLocalTime,
        assetDocument: effectiveAssetDoc,
        allowSourceCanvasMismatch: allowSourceCanvasMismatch,
        allowTransparentStill: allowTransparentStillMaskTransform,
        isIsolatedTransitionLeg: isIsolatedTransitionLeg,
      );
      final fitted = _fitPreviewFrameToSequenceCanvas(
        masked,
        document,
        padAlpha: 0,
      );
      renderedLayers.add(
        NestedRenderedRgbaLayer(
          rgba: Uint8List.fromList(fitted.rgba),
          groupStack: layer.groupStack,
        ),
      );
    }
    final canvas = composeNestedRgbaLayerStack(
      width: width,
      height: height,
      layers: renderedLayers,
      layerCoverage: layerCoverage,
    );
    return SourcePreviewFrame({
      'width': width,
      'height': height,
      'rgba': canvas,
      'pts': '0',
      'startPts': '0',
      'timeBase': Q.of(1).toJson(),
      'packetsRead': 0,
    });
  }

  ProjectDocument setDissolve(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['linearDissolveV1'] != true) {
      throw const StudioException('DISSOLVE_ADAPTER_UNAVAILABLE');
    }
    return edit(
      SetDissolve(leftClipId, rightClipId, before, after),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeDissolve(
    String transitionId, {
    required BigInt expectedRevision,
  }) => edit(RemoveDissolve(transitionId), expectedRevision: expectedRevision);

  ProjectDocument setLumaWipe(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    required double softness,
    bool invert = false,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['lumaWipeCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetLumaWipe(
        leftClipId,
        rightClipId,
        before,
        after,
        softness: softness,
        invert: invert,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeLumaWipe(
    String effectId, {
    required BigInt expectedRevision,
  }) => edit(RemoveLumaWipe(effectId), expectedRevision: expectedRevision);

  ProjectDocument setPushTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    String direction = pushTransitionDefaultDirection,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['pushTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetPushTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        direction: direction,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removePushTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) =>
      edit(RemovePushTransition(effectId), expectedRevision: expectedRevision);

  ProjectDocument setSlideTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    String direction = slideTransitionDefaultDirection,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['slideTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetSlideTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        direction: direction,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeSlideTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) =>
      edit(RemoveSlideTransition(effectId), expectedRevision: expectedRevision);

  ProjectDocument setWipeTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    String direction = wipeTransitionDefaultDirection,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['wipeTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetWipeTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        direction: direction,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeWipeTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) =>
      edit(RemoveWipeTransition(effectId), expectedRevision: expectedRevision);

  ProjectDocument setDipToColorTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    List<int> colorRgb = dipToColorDefaultRgb,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['dipToColorTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetDipToColorTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        colorRgb: colorRgb,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeDipToColorTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveDipToColorTransition(effectId),
    expectedRevision: expectedRevision,
  );

  ProjectDocument setIrisWipeTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    String mode = irisWipeTransitionDefaultMode,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['irisWipeTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetIrisWipeTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        mode: mode,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeIrisWipeTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveIrisWipeTransition(effectId),
    expectedRevision: expectedRevision,
  );

  ProjectDocument setClockWipeTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    String direction = clockWipeTransitionDefaultDirection,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['clockWipeTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetClockWipeTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        direction: direction,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeClockWipeTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveClockWipeTransition(effectId),
    expectedRevision: expectedRevision,
  );

  ProjectDocument setZoomTransition(
    String leftClipId,
    String rightClipId,
    Q before,
    Q after, {
    String mode = zoomTransitionDefaultMode,
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['zoomTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    return edit(
      SetZoomTransition(
        leftClipId,
        rightClipId,
        before,
        after,
        mode: mode,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeZoomTransition(
    String effectId, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveZoomTransition(effectId),
    expectedRevision: expectedRevision,
  );

  /// G3: clip-owned speed curve (plan 2026-12-17). Pure Dart — no native
  /// capability gate. Syncs linear average-rate contract on the clip.
  ProjectDocument setSpeedCurve(
    String clipId,
    List<SpeedCurvePoint> points, {
    required BigInt expectedRevision,
  }) =>
      edit(SetSpeedCurve(clipId, points), expectedRevision: expectedRevision);

  ProjectDocument removeSpeedCurve(
    String effectId, {
    required BigInt expectedRevision,
  }) =>
      edit(RemoveSpeedCurve(effectId), expectedRevision: expectedRevision);

  ProjectDocument setFileLut(
    String cubeText, {
    required BigInt expectedRevision,
  }) => edit(SetFileLut(cubeText), expectedRevision: expectedRevision);

  ProjectDocument removeFileLut({
    String? effectId,
    required BigInt expectedRevision,
  }) =>
      edit(RemoveFileLut(effectId), expectedRevision: expectedRevision);


  ProjectDocument setClipTransform(
    String clipId,
    Map<String, double> parameters, {
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media?.capabilities['staticTransform2dV1'] != true) {
      throw const StudioException('TRANSFORM_ADAPTER_UNAVAILABLE');
    }
    return edit(
      SetClipTransform(clipId, parameters),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument setTransformKeyframe(
    String clipId,
    Q localTime,
    String param,
    double value, {
    String interpolation = 'linear',
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['linearTransform2dKeyframesV1'] != true) {
      throw const StudioException('TRANSFORM_ANIMATION_NOT_IMPLEMENTED');
    }
    return edit(
      SetTransformKeyframe(
        clipId,
        localTime,
        param,
        value,
        interpolation: interpolation,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeTransformKeyframe(
    String clipId,
    Q localTime,
    String param, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveTransformKeyframe(clipId, localTime, param),
    expectedRevision: expectedRevision,
  );

  ProjectDocument setClipCrop(
    String clipId,
    Map<String, double> parameters, {
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['staticRasterV1'] != true) {
      throw const StudioException('RASTER_ADAPTER_UNAVAILABLE');
    }
    return edit(
      SetClipCrop(clipId, parameters),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument setClipColorBasic(
    String clipId,
    Map<String, double> parameters, {
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['staticRasterV1'] != true) {
      throw const StudioException('RASTER_ADAPTER_UNAVAILABLE');
    }
    return edit(
      SetClipColorBasic(clipId, parameters),
      expectedRevision: expectedRevision,
    );
  }

  void _requireKeyframeAdapters(ProjectDocument document) {
    final effects = document.toJson()['effects'] as List;
    if (effects.any(
          (e) => e['type'] == 'opacity' && (e['keyframes'] as List).isNotEmpty,
        ) &&
        _media!.capabilities['linearOpacityKeyframesV1'] != true) {
      throw const StudioException('OPACITY_KEYFRAMES_ADAPTER_UNAVAILABLE');
    }
    if (effects.any(
          (e) =>
              e['type'] == 'transform2d' && (e['keyframes'] as List).isNotEmpty,
        ) &&
        _media?.capabilities['linearTransform2dKeyframesV1'] != true) {
      throw const StudioException('TRANSFORM_ANIMATION_NOT_IMPLEMENTED');
    }
  }

  void _requireTransformAdapter(ProjectDocument document) {
    if ((document.toJson()['effects'] as List).any(
          (e) => e['type'] == 'crop' || e['type'] == 'colorBasic',
        ) &&
        _media?.capabilities['staticRasterV1'] != true) {
      throw const StudioException('RASTER_ADAPTER_UNAVAILABLE');
    }
    if ((document.toJson()['transitions'] as List).any(
          (t) => t['kind'] == 'dissolve',
        ) &&
        _media?.capabilities['linearDissolveV1'] != true) {
      throw const StudioException('DISSOLVE_ADAPTER_UNAVAILABLE');
    }
    if (hasLumaWipeEffects(document.toJson()) &&
        _media?.capabilities['lumaWipeCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasPushTransitionEffects(document.toJson()) &&
        _media?.capabilities['pushTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasSlideTransitionEffects(document.toJson()) &&
        _media?.capabilities['slideTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasWipeTransitionEffects(document.toJson()) &&
        _media?.capabilities['wipeTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasDipToColorTransitionEffects(document.toJson()) &&
        _media?.capabilities['dipToColorTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasIrisWipeTransitionEffects(document.toJson()) &&
        _media?.capabilities['irisWipeTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasClockWipeTransitionEffects(document.toJson()) &&
        _media?.capabilities['clockWipeTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (hasZoomTransitionEffects(document.toJson()) &&
        _media?.capabilities['zoomTransitionCpuV1'] != true) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }

    if ((document.toJson()['effects'] as List).any(
          (e) => e['type'] == 'transform2d',
        ) &&
        _media?.capabilities['staticTransform2dV1'] != true) {
      throw const StudioException('TRANSFORM_ADAPTER_UNAVAILABLE');
    }
  }

  ProjectDocument setOpacityKeyframe(
    String clipId,
    Q localTime,
    double value, {
    String interpolation = 'linear',
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['linearOpacityKeyframesV1'] != true) {
      throw const StudioException('OPACITY_KEYFRAMES_ADAPTER_UNAVAILABLE');
    }
    return edit(
      SetOpacityKeyframe(
        clipId,
        localTime,
        value,
        interpolation: interpolation,
      ),
      expectedRevision: expectedRevision,
    );
  }

  ProjectDocument removeOpacityKeyframe(
    String clipId,
    Q localTime, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveOpacityKeyframe(clipId, localTime),
    expectedRevision: expectedRevision,
  );

  ProjectDocument setClipOpacity(
    String clipId,
    double value, {
    required BigInt expectedRevision,
  }) {
    _requireMedia();
    if (_media!.capabilities['linearOpacityV1'] != true) {
      throw const StudioException('OPACITY_ADAPTER_UNAVAILABLE');
    }
    return edit(
      SetClipOpacity(clipId, value),
      expectedRevision: expectedRevision,
    );
  }

  Future<Map<String, int>> collectLocalGarbage() async {
    _requireMedia();
    return _blobs!.withMaintenanceLease(() async {
      final cas = _repository.withRetainedBlobPins(
        (pins) => _blobs!.collectUnreferenced(pins),
      );
      final proxyOrphans = _blobs!.collectProxyOrphans();
      final inbox = _repository.collectPeerInbox(
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
      return {
        'casFiles': cas['files']!,
        'casBytes': cas['bytes']!,
        'proxyOrphans': proxyOrphans['files']!,
        ...inbox,
      };
    });
  }

  void _protectOutput(File destination) {
    AtomicFilePublisher().stagingFor(
      destination,
    ); // validate local parent/target
    final path = destination.absolute.uri.normalizePath().toFilePath();
    final cas = _blobs?.directory.absolute.path;
    if (path == _databasePath ||
        path.startsWith('$_databasePath-') ||
        (cas != null &&
            (path == cas ||
                path.startsWith('$cas${Platform.pathSeparator}'))) ||
        _selectedInputs.contains(path)) {
      throw const StudioException('PROTECTED_SOURCE_OUTPUT');
    }
  }

  Future<CaptionImport> importCaptions(
    LocalFileGrant source,
    CaptionFormat format, {
    required BigInt expectedRevision,
    AssFontLayoutPolicy? fontPolicy,
  }) async {
    _requireMetadata();
    final selectedProject = _activeProjectId;
    _selectedInputs.add(source.file.resolveSymbolicLinksSync());
    if (await source.file.length() > 16 * 1024 * 1024) {
      throw const StudioException('SUBTITLE_RESOURCE_LIMIT');
    }
    final imported = CaptionFormats.decode(
      await source.file.readAsString(),
      format,
      fontPolicy: fontPolicy,
    );
    if (_closed || selectedProject != _activeProjectId) {
      throw const StudioException('PROJECT_CHANGED');
    }
    final old = (current.toJson()['captions'] as List).map(
      (c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>),
    );
    final values = [
      ...old,
      for (final c in imported.captions.cues)
        CaptionCue(
          _uuid.v7(),
          c.range,
          c.text,
          language: c.language,
          manualFields: {'text', 'timing'},
        ),
    ];
    edit(SetCaptions(CaptionStore(values)), expectedRevision: expectedRevision);
    return imported;
  }

  BigInt exportCaptions(
    File target,
    CaptionFormat format, {
    AssFontLayoutPolicy? fontPolicy,
  }) => writeCaptionSidecar(target, format, fontPolicy: fontPolicy).revision;

  CaptionSidecarWrite writeCaptionSidecar(
    File target,
    CaptionFormat format, {
    AssFontLayoutPolicy? fontPolicy,
  }) {
    _requireMetadata();
    _protectOutput(target);
    final snapshot = current;
    _requireTransformAdapter(snapshot);
    _requireKeyframeAdapters(snapshot);
    requireLocalEditingWritable(snapshot);
    final cues = (snapshot.toJson()['captions'] as List)
        .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
        .toList();
    final exported = CaptionFormats.export(
      CaptionStore(cues),
      format,
      fontPolicy: fontPolicy,
    );
    AtomicFilePublisher().write(target, utf8.encode(exported.text));
    return CaptionSidecarWrite(snapshot.revision, exported);
  }

  /// Atomically writes an animated ASS sidecar using `exportAnimatedAss`
  /// (`studio.caption_motion.v2`). Static [writeCaptionSidecar] stays
  /// unchanged, and the written sidecar is never wired into MP4/preview burn-in.
  CaptionSidecarWrite writeAnimatedAssSidecar(
    File target, {
    required AssFontLayoutPolicy? fontPolicy,
  }) {
    _requireMetadata();
    _protectOutput(target);
    final snapshot = current;
    _requireTransformAdapter(snapshot);
    _requireKeyframeAdapters(snapshot);
    requireLocalEditingWritable(snapshot);
    final exported = exportAnimatedAss(snapshot, fontPolicy: fontPolicy);
    AtomicFilePublisher().write(target, utf8.encode(exported.text));
    return CaptionSidecarWrite(snapshot.revision, exported);
  }

  /// Read-only confirmation summary for an explicit source-interval crop of one
  /// source-anchored caption. Never writes the project document or history.
  ExplicitSourceCaptionCropPreview previewExplicitSourceCaptionCrop({
    required String captionId,
    required Q removeStart,
    required Q removeDuration,
  }) {
    _requireMetadata();
    return buildExplicitSourceCaptionCropPreview(
      current,
      captionId: captionId,
      removeStart: removeStart,
      removeDuration: removeDuration,
    );
  }

  /// Explicit source-interval crop of one source-anchored caption.
  ///
  /// Codeless refusals (`notConfirmed`, `notSourceAnchored`,
  /// `noSourceIntersection`) return the unchanged document without inserting a
  /// command into repository history; coded refusals throw [StudioException].
  /// Read-only lookup of `studio.captionMotion.v2` for [captionId].
  CaptionMotionSpec? captionMotionFor(String captionId) =>
      readProjectCaptionMotion(current.toJson()).byCaptionId[captionId];

  /// Sets or clears `studio.captionMotion.v2` for [captionId] in repository
  /// command history (snapshot undo/redo).
  ProjectDocument setCaptionMotion({
    required String captionId,
    CaptionMotionSpec? spec,
    required BigInt expectedRevision,
  }) => edit(
    SetCaptionMotion(captionId: captionId, spec: spec),
    expectedRevision: expectedRevision,
  );

  ProjectDocument explicitSourceCaptionCrop({
    required String captionId,
    required Q removeStart,
    required Q removeDuration,
    required bool confirmed,
    required BigInt expectedRevision,
  }) => edit(
    ExplicitSourceCaptionCrop(
      captionId: captionId,
      removeStart: removeStart,
      removeDuration: removeDuration,
      confirmed: confirmed,
    ),
    expectedRevision: expectedRevision,
  );

  /// Official `studio.markers.sidecar` import. Restores every official field
  /// or refuses the whole file; never appends a partial list or rewrites
  /// clipLocal markers as absolute.
  Future<MarkerSidecarImport> importMarkers(
    LocalFileGrant source, {
    required BigInt expectedRevision,
  }) async {
    _requireMetadata();
    final selectedProject = _activeProjectId;
    _selectedInputs.add(source.file.resolveSymbolicLinksSync());
    if (await source.file.length() > 16 * 1024 * 1024) {
      throw const StudioException('DOCUMENT_LIMIT');
    }
    final imported = MarkerSidecar.tryImport(
      await source.file.readAsBytes(),
      current.toJson(),
    );
    if (_closed || selectedProject != _activeProjectId) {
      throw const StudioException('PROJECT_CHANGED');
    }
    final store = imported.requireOk;
    edit(SetMarkers(store), expectedRevision: expectedRevision);
    return imported;
  }

  /// Official `studio.markers.sidecar` export of every project marker.
  /// Marker labels are not burned into preview or MP4.
  BigInt exportMarkers(File target) {
    _requireMetadata();
    _protectOutput(target);
    final snapshot = current;
    requireLocalEditingWritable(snapshot);
    AtomicFilePublisher().write(
      target,
      MarkerSidecar.exportBytes(snapshot.toJson()),
    );
    return snapshot.revision;
  }

  PersistenceView persistence({File? target}) => _repository.persistenceView(
    _activeProjectId,
    targetPath: target?.absolute.uri.normalizePath().toFilePath(),
  );
  void flushCheckpoint() => _autosave?.flush();
  BigInt saveManaged() {
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    flushCheckpoint();
    final revision = _repository.saveManaged(_writer!);
    _notifyPersistence();
    return revision;
  }

  SaveHandle requestArchiveSave(File destination) {
    _requireMedia();
    _protectOutput(destination);
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    _saves ??= SaveCoordinator(_repository, _blobs!);
    return _saves!.request(_writer!, current, destination);
  }

  Future<BigInt> saveArchive(File destination) async =>
      (await requestArchiveSave(destination).result).snapshot.revision;
  List<Map<String, dynamic>> get pendingSaves =>
      _repository.pendingSaveOperations(_activeProjectId);
  Future<SaveReceipt> reconcileSave(String id, LocalFileGrant target) {
    _requireMedia();
    _protectOutput(target.file);
    _saves ??= SaveCoordinator(_repository, _blobs!);
    return _saves!.reconcile(_writer!, id, target);
  }

  Future<void> closeAsync() async {
    flushCheckpoint();
    await _saves?.drain();
    close();
  }

  NativeMedia? _resourceImportEngine;
  int _resourceImportEpoch = 0;
  void cancelResourceImport() {
    _resourceImportEpoch++;
    _resourceImportEngine?.cancel();
  }

  Map<String, dynamic>? get currentImportMap =>
      _repository.importMap(current.projectId);

  /// Explicitly creates a NEW writable fork only for the already implemented
  /// timeline renderer profile. Never drops unsupported/opaque records.
  Future<ProjectDocument> adoptPreservedResources(
    ResourcePreservationSession session, {
    required String expectedCollectionReviewHash,
    required String expectedActiveHash,
    required bool confirmed,
  }) async {
    _requireMedia();
    if (!confirmed) {
      throw const StudioException('RESOURCE_COLLECTION_CONFIRMATION_REQUIRED');
    }
    final writer = _writer;
    if (writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    if (_resourceImportEngine != null) {
      throw const StudioException('RESOURCE_IMPORT_BUSY');
    }
    if (current.hash != expectedActiveHash) {
      throw const StudioException('REVISION_CONFLICT');
    }
    final resources = session.writableCollection(expectedCollectionReviewHash);
    final source = session.project;
    _requireTransformAdapter(source);
    final graph = TimelineVideoGraph(source);
    _requireKeyframeAdapters(source);
    if ((source.toJson()['effects'] as List).isNotEmpty &&
        _media!.capabilities['linearOpacityV1'] != true) {
      throw const StudioException('OPACITY_ADAPTER_UNAVAILABLE');
    }
    if (graph.duration > Q.of(120)) {
      throw const StudioException('RESOURCE_IMPORT_DURATION_LIMIT');
    }
    final epoch = _resourceImportEpoch;
    final engine = NativeMedia.open(_media!.libraryPath, _repository.namespace);
    _resourceImportEngine = engine;
    void check() {
      if (_closed || epoch != _resourceImportEpoch) {
        throw const StudioException('CANCELED');
      }
      if (!identical(_writer, writer) || current.hash != expectedActiveHash) {
        throw const StudioException('REVISION_CONFLICT');
      }
    }

    try {
      return await _blobs!.withMaintenanceLease(() async {
        check();
        for (final entry in resources.entries) {
          await _blobs!.putVerifiedBytes(entry.key, entry.value);
          check();
        }
        for (final asset in source.toJson()['assets']) {
          final file = await _blobs!.resolve(asset['originalBlobHash']);
          final facts = await engine.probeAsync(file);
          check();
          final raw = facts['streams'] as List,
              declared = asset['streams'] as List;
          if (raw.length != declared.length) {
            throw const StudioException('SOURCE_STREAM_CHANGED');
          }
          for (var i = 0; i < raw.length; i++) {
            final observed = streamDocument(
              Map<String, dynamic>.from(raw[i]),
              assetId: asset['id'],
            )..remove('id');
            final expected = Map<String, dynamic>.from(declared[i])
              ..remove('id');
            if (contentHash(observed) != contentHash(expected)) {
              throw const StudioException('SOURCE_STREAM_CHANGED');
            }
            if (raw[i]['type'] == 'video') {
              if (observed['variableFrameRate'] != false) {
                throw const StudioException('VFR_RENDER_NOT_VALIDATED');
              }
              await engine.previewAsync(file, Q.of(0));
            } else {
              final stage = _blobs!.newProxyStage();
              try {
                await _blobs!.withNamespaceDiskReservation(8192, () async {
                  final st = raw[i];
                  final origin =
                      Q(BigInt.parse(st['startPTS']), BigInt.one) *
                      Q.of(st['timeBase']['n'], st['timeBase']['d']);
                  await engine.decodeAudioAsync({
                    'path': file.absolute.path,
                    'outputPath': stage.path,
                    'streamIndex': st['index'],
                    'startSample': sampleIndex(
                      origin,
                      48000,
                      Rounding.tiesToEven,
                    ).toInt(),
                    'sampleCount': 1024,
                  });
                });
              } finally {
                if (stage.existsSync()) stage.deleteSync();
              }
            }
            check();
          }
          for (final proxy in asset['proxyRefs']) {
            validateProxyResourceBytes(
              asset,
              proxy,
              resources[proxy['ptsMapBlobHash']]!,
              resources[proxy['blobHash']]!,
            );
            check();
          }
        }
        // Admission tests the actual enabled node against qualified originals;
        // a matching schema/capability flag alone is not render qualification.
        final definition = source.toJson();
        final adoptSnapshotBytes = _loadSnapshotBytesFor(source);
        final qualifiedNodes = <String>{};
        for (final track in definition['sequences'][0]['tracks']) {
          if (track['kind'] != 'video') continue;
          for (final clip in track['items']) {
            if (clip['source'] == null || clip['enabled'] == false) continue;
            if ((clip['source'] as Map)['kind'] == 'sequence') {
              final nestLeaves = resolveNestedExportAssetRefs(
                definition,
                onlyNestClipId: clip['id'] as String,
                snapshotBytes: adoptSnapshotBytes,
              );
              for (final leaf in nestLeaves) {
                if (!leaf.isVideo || !leaf.hasEffects) continue;
                final assetSourceDoc = leaf.sourceDocumentJson ?? definition;
                final asset = (assetSourceDoc['assets'] as List).singleWhere(
                  (a) => a['id'] == leaf.assetId,
                );
                if (!qualifiedNodes.add(
                  contentHash({
                    'asset': asset['id'],
                    'opacity': leaf.opacityQ16,
                    'transform': leaf.transform2d,
                    'raster': leaf.rasterEffects,
                  }),
                )) {
                  continue;
                }
                if (qualifiedNodes.length > 64) {
                  throw const StudioException(
                    'RESOURCE_EFFECT_QUALIFICATION_LIMIT',
                  );
                }
                final original = await _blobs!.resolve(
                  asset['originalBlobHash'],
                );
                check();
                await engine.previewAsync(
                  original,
                  leaf.sourceStart,
                  opacityQ16: leaf.opacityQ16,
                  transform2d: leaf.transform2d,
                  rasterEffects: leaf.rasterEffects,
                );
                check();
              }
              continue;
            }
            final opacity = clipOpacityQ16(
              definition,
              Map<String, dynamic>.from(clip as Map),
            );
            final transform = clipTransform2d(definition, clip);
            final raster = clipRasterEffects(definition, clip);
            if (opacity == 65536 && transform == null && raster == null) {
              continue;
            }
            final asset = (definition['assets'] as List).singleWhere(
              (a) => a['id'] == clip['source']['id'],
            );
            if (!qualifiedNodes.add(
              contentHash({
                'asset': asset['id'],
                'opacity': opacity,
                'transform': transform,
                'raster': raster,
              }),
            )) {
              continue;
            }
            if (qualifiedNodes.length > 64) {
              throw const StudioException(
                'RESOURCE_EFFECT_QUALIFICATION_LIMIT',
              );
            }
            final original = await _blobs!.resolve(asset['originalBlobHash']);
            check();
            await engine.previewAsync(
              original,
              Q.fromJson(clip['sourceRange']['start']),
              opacityQ16: opacity,
              transform2d: transform,
              rasterEffects: raster,
            );
            check();
          }
        }
        // A capability bit or two individually decoded sources cannot qualify
        // their joint colour/format/dimension consumer. Probe an actual window.
        for (final t in definition['transitions']) {
          if (t['enabled'] != true || t['kind'] != 'dissolve') continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          qualifiedNodes.add('dissolve:${t['id']}');
          final midpoint =
              Q.fromJson(t['cut']) +
              (Q.fromJson(t['after']) - Q.fromJson(t['before'])) / Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            mixQ16: point.mixQ16,
          );
          check();
        }
        for (final e in lumaWipeEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['lumaWipeCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('lumaWipe:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              lumaParamTime(p, 'cut') +
              (lumaParamTime(p, 'after') - lumaParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.lumaWipe == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            lumaWipe: point.lumaWipe!.toRecipe(),
          );
          check();
        }
        for (final e in pushTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['pushTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('pushTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              pushParamTime(p, 'cut') +
              (pushParamTime(p, 'after') - pushParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.push == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            push: point.push!.toRecipe(),
          );
          check();
        }
        for (final e in slideTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['slideTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('slideTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              slideParamTime(p, 'cut') +
              (slideParamTime(p, 'after') - slideParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.slide == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            slide: point.slide!.toRecipe(),
          );
          check();
        }
        for (final e in wipeTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['wipeTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('wipeTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              wipeParamTime(p, 'cut') +
              (wipeParamTime(p, 'after') - wipeParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.wipe == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            wipe: point.wipe!.toRecipe(),
          );
          check();
        }
        for (final e in dipToColorTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['dipToColorTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('dipToColorTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              dipToColorParamTime(p, 'cut') +
              (dipToColorParamTime(p, 'after') -
                      dipToColorParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.dipToColor == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            dipToColor: point.dipToColor!.toRecipe(),
          );
          check();
        }
        for (final e in irisWipeTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['irisWipeTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('irisWipeTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              irisWipeParamTime(p, 'cut') +
              (irisWipeParamTime(p, 'after') -
                      irisWipeParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.irisWipe == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            irisWipe: point.irisWipe!.toRecipe(),
          );
          check();
        }
        for (final e in clockWipeTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['clockWipeTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('clockWipeTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              clockWipeParamTime(p, 'cut') +
              (clockWipeParamTime(p, 'after') -
                      clockWipeParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.clockWipe == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            clockWipe: point.clockWipe!.toRecipe(),
          );
          check();
        }
        for (final e in zoomTransitionEffects(definition)) {
          if (e['enabled'] != true) continue;
          if (qualifiedNodes.length >= 64) {
            throw const StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
          }
          if (_media!.capabilities['zoomTransitionCpuV1'] != true) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          qualifiedNodes.add('zoomTransition:${e['id']}');
          final p = e['parameters'] as Map;
          final midpoint =
              zoomParamTime(p, 'cut') +
              (zoomParamTime(p, 'after') - zoomParamTime(p, 'before')) /
                  Q.of(2);
          final point = graph.sampleFrame(midpoint), right = point.secondary!;
          if (point.zoom == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final primaryAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == point.assetId,
              ),
              otherAsset = (definition['assets'] as List).singleWhere(
                (v) => v['id'] == right.assetId,
              );
          final primary = await _blobs!.resolve(
            primaryAsset['originalBlobHash'],
          );
          check();
          final other = await _blobs!.resolve(otherAsset['originalBlobHash']);
          check();
          await engine.previewAsync(
            primary,
            point.sourceTime,
            opacityQ16: point.opacityQ16,
            transform2d: point.transform2d,
            rasterEffects: point.rasterEffects,
            secondary: {
              'path': other.absolute.path,
              'time': right.sourceTime.toJson(),
              'indexed': true,
              'opacityQ16': right.opacityQ16,
              if (right.transform2d != null) 'transform2d': right.transform2d,
              if (right.rasterEffects != null)
                'rasterEffects': right.rasterEffects,
            },
            zoom: point.zoom!.toRecipe(),
          );
          check();
        }
        for (final hash in resources.keys) {
          await _blobs!.resolve(hash);
          check();
        }
        check();
        // No awaits between final authority check and the repository transaction.
        flushCheckpoint();
        final imported = _repository.createResourceFork(
          source: source,
          activeWriter: writer,
          expectedActiveHash: expectedActiveHash,
          newId: _uuid.v7,
        );
        _autosave?.dispose();
        clearPreviewProxies();
        _cancelActiveGesture();
    _cancelActiveEditSession();
        _clipboard = null;
        _activeProjectId = imported.project.projectId;
        _writer = imported.writer;
        _autosave = AutosaveScheduler(
          checkpoint: _captureCheckpoint,
          onError: (_) => _notifyPersistence(),
        );
        return current;
      });
    } finally {
      engine.close();
      _resourceImportEngine = null;
    }
  }

  Future<ProjectDocument> restoreArchive(LocalFileGrant source) async {
    _requireMedia();
    return _blobs!.withMaintenanceLease(() => _restoreArchiveLocked(source));
  }

  Future<ProjectDocument> _restoreArchiveLocked(LocalFileGrant source) async {
    clearPreviewProxies();
    _requireMedia();
    final verified = ProjectArchive().open(source.file);
    final fork = forkLocalProject(
      verified.project,
      _repository.namespace,
      newId: _uuid.v7,
    );
    for (final e in verified.originals.entries) {
      await _blobs!.putVerifiedBytes(e.key, e.value);
    }
    for (final a in fork.toJson()['assets']) {
      for (final p in a['proxyRefs']) {
        final mf = await _blobs!.resolve(
              p['ptsMapBlobHash'],
              maxBytes: 1024 * 1024,
            ),
            rf = await _blobs!.resolve(
              p['blobHash'],
              maxBytes: 64 * 1024 * 1024,
            );
        validateProxyResourceBytes(
          a,
          p,
          await mf.readAsBytes(),
          await rf.readAsBytes(),
        );
      }
    }
    if (_closed) throw const StudioException('WORKSPACE_CLOSED');
    flushCheckpoint();
    _autosave?.dispose();
    _repository.create(fork);
    _repository.selectProject(fork.projectId);
    _cancelActiveGesture();
    _cancelActiveEditSession();
    _clipboard = null;
    _activeProjectId = fork.projectId;
    _writer = _repository.acquireWriter(
      fork.projectId,
      _uuid.v7(),
      expectedEpoch: 0,
    );
    _autosave = AutosaveScheduler(
      checkpoint: _captureCheckpoint,
      onError: (_) => _notifyPersistence(),
    );
    _repository.captureCheckpoint(_writer!);
    return current;
  }

  void cancelExport() {
    _exportCancelEpoch++;
    _media?.cancel();
  }

  NativeMedia? _playbackMedia;
  Directory? _playbackDirectory;
  int _playbackGeneration = 0;
  String? _playbackHash;
  ProjectDocument? _playbackSnapshot;
  TimelineVideoGraph? _playbackGraph;
  Map<String, dynamic> get timelinePlayback {
    final result =
        _playbackMedia?.playback({'op': 'status'}) ?? {'state': 'stopped'};
    return {
      ...result,
      'snapshotHash': _playbackHash,
      'playbackGeneration': _playbackGeneration,
    };
  }

  void stopTimelinePlayback() {
    _playbackGeneration++;
    _playbackMedia?.cancel();
    _playbackMedia?.close();
    _playbackMedia = null;
    final dir = _playbackDirectory;
    _playbackDirectory = null;
    _playbackHash = null;
    _playbackSnapshot = null;
    _playbackGraph = null;
    if (dir != null && dir.existsSync()) dir.deleteSync(recursive: true);
  }

  /// Backgrounding never auto-resumes or lets an in-flight preparation start audio.
  void pauseTimelinePlaybackForLifecycle() {
    if (_playbackMedia == null) return;
    final state = timelinePlayback['state'];
    if (state == 'stopped') {
      stopTimelinePlayback(); // PCM is still being prepared, not opened yet.
    } else if ({'playing', 'transition', 'connecting'}.contains(state)) {
      controlTimelinePlayback('pause');
    }
  }

  Map<String, dynamic> controlTimelinePlayback(
    String op, {
    int? sample,
    String? sink,
  }) {
    if (!{'pause', 'resume', 'seek', 'rebind'}.contains(op)) {
      throw const StudioException('PLAYBACK_COMMAND_UNKNOWN');
    }
    final media = _playbackMedia;
    if (media == null) throw const StudioException('PLAYBACK_NOT_OPEN');
    if (current.hash != _playbackHash) {
      stopTimelinePlayback();
      throw const StudioException('PLAYBACK_REVISION_CHANGED');
    }
    return media.playback({'op': op, 'sample': ?sample, 'sink': ?sink});
  }

  /// Bounded pre-rendered audio timeline audition, NOT a video RenderGraph.
  ///
  /// [includeEmbeddedAudioInProgramAudio] must match the flag passed to
  /// [exportVideo] so embedded video audio cannot appear only on export.
  Future<Map<String, dynamic>> playTimeline({
    String? sink,
    bool includeEmbeddedAudioInProgramAudio = false,
    ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(
      enabled: false,
    ),
  }) async {
    _requireMedia();
    if (_media!.capabilities['pulseServicePlaybackV1'] != true) {
      throw const StudioException('AUDIO_SINK_ADAPTER_UNAVAILABLE');
    }
    stopTimelinePlayback();
    final generation = _playbackGeneration,
        snapshot = current;
    // Sampling-only copy for workbench media without a CAS blob. [snapshot]
    // stays the stored identity: _playbackHash and the revision checks below
    // compare against it, never against the copy.
    final sampled = await admitWorkbenchMediaForPictureSampling(snapshot);
    final d = sampled.toJson(), sequence = sampled.toJson()['sequences'][0];
    requireLocalEditingWritable(sampled);
    final playSnapshotBytes = _loadSnapshotBytesFor(sampled);
    final contributions = resolveNestedProgramAudioContributions(
      d,
      includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
      snapshotBytes: playSnapshotBytes,
      allowGainAutomation: true,
    );
    if (contributions.isEmpty) {
      throw StudioException(
        includeEmbeddedAudioInProgramAudio
            ? 'EMBEDDED_AUDIO_REQUIRED'
            : 'PERSISTENT_AUDIO_REQUIRED',
      );
    }
    final media = NativeMedia.open(_media!.libraryPath, snapshot.namespace);
    _playbackMedia = media;
    _playbackHash = snapshot.hash;
    _playbackSnapshot = sampled;
    Directory? owned;
    // The preparation owns its directory until all native/isolate calls finish.
    // Stop/close cancels the handle, but must never delete a file under an isolate.
    var adopted = false;
    void check() {
      if (_closed ||
          generation != _playbackGeneration ||
          current.hash != snapshot.hash) {
        throw const StudioException('CANCELED');
      }
    }

    try {
      final dir = await Directory.systemTemp.createTemp('studio-audition-');
      owned = dir;
      check();
      final segments = <Map<String, dynamic>>[];
      for (final contribution in contributions) {
        if (contribution.effectiveRate <= Q.of(0)) {
          throw const StudioException('TIME_MAP_MISMATCH');
        }
        final assetSourceDoc = contribution.sourceDocumentJson ?? d;
        final asset = (assetSourceDoc['assets'] as List).singleWhere(
          (a) => a['id'] == contribution.leafAssetId,
        );
        final file = await _blobs!.resolve(asset['originalBlobHash'] as String);
        check();
        final fact = await media.probeAsync(file);
        check();
        final start = sampleIndex(
              contribution.rootStart,
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            end = sampleIndex(
              contribution.rootStart + contribution.rootDuration,
              48000,
              Rounding.tiesToEven,
            ).toInt();
        final decodeSampleCount = sampleIndex(
          contribution.leafSourceDuration,
          48000,
          Rounding.tiesToEven,
        ).toInt();
        if (contribution.embeddedFromVideo) {
          final audios = (fact['streams'] as List)
              .where((st) => st['type'] == 'audio')
              .toList();
          if (audios.length > 1) {
            throw const StudioException('AUDIO_STREAM_SELECTION_REQUIRED');
          }
          if (audios.isEmpty) {
            throw const StudioException('EMBEDDED_AUDIO_REQUIRED');
          }
          final raw = audios.single as Map;
          final origin =
              Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
              Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
          segments.add({
            'path': file.absolute.path,
            'streamIndex': raw['index'],
            'destStart': start,
            'sampleCount': end - start,
            'decodeSampleCount': decodeSampleCount,
            'startSample': sampleIndex(
              origin + contribution.leafSourceStart,
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'trackId': contribution.rootTrackId,
            'busId': contribution.busId,
            ...nestedAudioSegmentFields(d, contribution),
          });
          continue;
        }
        final expected = Map<String, dynamic>.from(
          (asset['streams'] as List).singleWhere(
            (st) => st['id'] == contribution.leafStreamId,
          ) as Map,
        );
        // SDK streams use `$assetId:stream-N`. Workbench placeholders keep
        // `$assetId-audio` / `$assetId-video` after sampling refresh.
        final raw = _probedStreamFor(
          Map<String, dynamic>.from(asset as Map),
          expected,
          fact,
        );
        final actual = streamDocument(
          Map<String, dynamic>.from(raw),
          assetId: asset['id'] as String,
        )..remove('id');
        final expectedFacts = Map<String, dynamic>.from(expected)..remove('id');
        if (contentHash(actual) != contentHash(expectedFacts)) {
          throw const StudioException('SOURCE_STREAM_CHANGED');
        }
        final origin =
            Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
            Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
        segments.add({
          'path': file.absolute.path,
          'streamIndex': raw['index'],
          'destStart': start,
          'sampleCount': end - start,
          'decodeSampleCount': decodeSampleCount,
          'startSample': sampleIndex(
            origin + contribution.leafSourceStart,
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'trackId': contribution.rootTrackId,
          'busId': contribution.busId,
          ...nestedAudioSegmentFields(d, contribution),
        });
      }
      applyAudioEqualPowerToProgramAudioSegments(
        document: d,
        contributions: contributions,
        segments: segments,
        programSampleCount: audioEqualPowerProgramSampleCount(
          sequence['duration'],
        ),
      );
      final pcm = await media.prepareAudioAsync({
        'directory': dir.path,
        'sampleCount': sampleIndex(
          Q.fromJson(sequence['duration']),
          48000,
          Rounding.tiesToEven,
        ).toInt(),
        'segments': segments,
        'buses': d['audioBuses'],
        'masterId': sequence['masterBusId'],
        // Same ProgramLimiterChoice as export; default enabled:false.
        'limiterChoice': {'enabled': limiterChoice.enabled},
      });
      check();
      media.playback({
        'op': 'open',
        'path': pcm['path'],
        'sampleCount': pcm['sampleCount'],
        'sink': ?sink,
      });
      check();
      _playbackDirectory = dir;
      adopted = true;
      return timelinePlayback;
    } catch (_) {
      // A canceled owner can close while an isolate is attaching/probing. Do not
      // leak a stale-handle error as a new current-project media failure.
      if (_closed || generation != _playbackGeneration) {
        throw const StudioException('CANCELED');
      }
      rethrow;
    } finally {
      if (!adopted) {
        media.close();
        if (identical(_playbackMedia, media)) {
          _playbackMedia = null;
          _playbackHash = null;
          _playbackSnapshot = null;
          _playbackGraph = null;
        }
        if (owned != null && owned.existsSync()) {
          owned.deleteSync(recursive: true);
        }
      }
    }
  }

  bool _exportBusy = false;
  ProjectDocument setMasterAudio({
    double gainDb = 0,
    double pan = 0,
    bool muted = false,
    bool solo = false,
    required BigInt expectedRevision,
  }) => edit(
    SetMasterAudio(gainDb: gainDb, pan: pan, muted: muted, solo: solo),
    expectedRevision: expectedRevision,
  );
  ProjectDocument setAudioBusRoutes({
    required List<Map<String, dynamic>> buses,
    required String masterId,
    Map<String, String> trackBusIds = const {},
    required BigInt expectedRevision,
  }) => edit(
    SetAudioBusRoutes(
      buses: buses,
      masterId: masterId,
      trackBusIds: trackBusIds,
    ),
    expectedRevision: expectedRevision,
  );
  ProjectDocument setClipGain(
    String clipId,
    double gainDb, {
    required BigInt expectedRevision,
  }) => edit(SetClipGain(clipId, gainDb), expectedRevision: expectedRevision);
  ProjectDocument setGainKeyframe(
    String clipId,
    Q localTime,
    double gainDb, {
    String interpolation = 'linear',
    required BigInt expectedRevision,
  }) => edit(
    SetGainKeyframe(clipId, localTime, gainDb, interpolation: interpolation),
    expectedRevision: expectedRevision,
  );
  ProjectDocument removeGainKeyframe(
    String clipId,
    Q localTime, {
    required BigInt expectedRevision,
  }) => edit(
    RemoveGainKeyframe(clipId, localTime),
    expectedRevision: expectedRevision,
  );
  Future<Map<String, dynamic>> exportVideo(
    File destination, {
    bool includeEmbeddedAudio = false,
    bool? includeEmbeddedAudioInProgramAudio,
    ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(
      enabled: false,
    ),
    List<int> captureFrames = const [],
    ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  }) async {
    _requireMedia();
    if (captureFrames.length > 4) throw const StudioException('CAPTURE_LIMIT');
    // Never backfill the program-audio flag from the export checkbox.
    final programFlag = resolveExportProgramEmbeddedAudioFlag(
      exportIncludeEmbeddedAudio: includeEmbeddedAudio,
      includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
    );
    final generation = _exportCancelEpoch;
    if (_exportBusy) throw const StudioException('EXPORT_BUSY');
    _exportBusy = true;
    try {
      // Snapshot limiter choice at export start for this call.
      final fixedLimiterChoice = limiterChoice;
      return await _exportVideo(
        destination,
        includeEmbeddedAudio: programFlag,
        limiterChoice: fixedLimiterChoice,
        captureFrames: List<int>.of(captureFrames),
        outputSelection: outputSelection,
      );
    } catch (_) {
      if (_closed || generation != _exportCancelEpoch) {
        throw const StudioException('CANCELED');
      }
      rethrow;
    } finally {
      _exportBusy = false;
    }
  }

  Future<Map<String, dynamic>> _exportVideo(
    File destination, {
    required bool includeEmbeddedAudio,
    required ProgramLimiterChoice limiterChoice,
    required List<int> captureFrames,
    required ExportOutputSelection outputSelection,
  }) async {
    _requireMedia();
    _protectOutput(destination);
    final snapshot = current;
    _requireTransformAdapter(snapshot);
    _requireKeyframeAdapters(snapshot);
    // Sampling-only copy for workbench media without a CAS blob. [snapshot]
    // stays the stored identity for the returned snapshotHash / revision.
    final sampled = await admitWorkbenchMediaForPictureSampling(snapshot);
    requireLocalEditingWritable(sampled);
    // Design 3.11 item 5: non-empty captions are drawn by the same program
    // compositor (encodeS1 + coverageForCaption). Do not refuse with
    // CAPTION_RENDER_POLICY_NOT_IMPLEMENTED.
    // S2: colorBasic/crop/opacity/dissolve/luma admitted; file LUT and other
    // transition kinds refuse honestly (not silent drop).
    admitS2ProgramEffectsFromProjectJson(sampled.toJson());
    final epoch = _exportCancelEpoch;
    void checkCanceled() {
      if (_closed || epoch != _exportCancelEpoch) {
        throw const StudioException('CANCELED');
      }
    }

    final d = sampled.toJson(), s = sampled.toJson()['sequences'][0];
    final fps = FrameRate(
      s['frameRate']['n'] as int,
      s['frameRate']['d'] as int,
    );
    if (Q.fromJson(s['canvas']['pixelAspect']) != Q.of(1) ||
        s['workingColor'] != 'linear-rec709' ||
        s['outputColor'] != 'rec709' ||
        parseOpaqueSequenceBackgroundRgba(s['backgroundRGBA']) == null) {
      // PEC G15: opaque [r, g, b, 1] admitted; transparent / invalid refused.
      throw const StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
    }
    if (captureFrames.length > 4 ||
        captureFrames.toSet().length != captureFrames.length) {
      throw const StudioException('CAPTURE_LIMIT');
    }
    final videoTrackCount = (s['tracks'] as List)
        .where((t) => t is Map && t['kind'] == 'video')
        .length;
    final multiVideoTracks = videoTrackCount > 1;
    // Multi-track: skip TimelineVideoGraph (single-track encoder API) and
    // route through encodeS1 + S1NativeCpuFrameSource stack — including
    // non-empty captureFrames without needsRemap (encodeS1 hands captures
    // from uncompressed program frames; native remux cannot stack tracks).
    // Constant linear rate≠1: native renderAsync target_ticks ignores clip
    // rate, so non-empty captureFrames without remap also take encodeS1
    // (design: captureFrames always from encodeS1 program-rgba).
    // Built after the clip loop: the encoder segments built here feed only
    // the native renderAsync branch. The S1 compositor branch samples program
    // frames itself (with allowSourceCanvasMismatch) and fits a differently
    // sized video source onto the program canvas.
    final count = fps
        .frameIndex(Q.fromJson(s['duration']), Rounding.tiesToEven)
        .toInt();
    if (count <= 0) throw const StudioException('EMPTY_SEQUENCE');
    final canvasW = s['canvas']['width'] as int;
    final canvasH = s['canvas']['height'] as int;
    final sequenceFps = ExportRational(fps.n, fps.d);
    final postCompose = resolveExportPostCompose(
      canvasWidth: canvasW,
      canvasHeight: canvasH,
      sequenceFps: sequenceFps,
      sequenceFrameCount: count,
      selection: outputSelection,
    );
    // Design §2: both outlets use the same program compositor. Never take the
    // native renderAsync capture path for delivery-frame samples — those were
    // actual-yuv420-before-encoder, not compositor program frames.
    const exportUsesNativeRender = false;
    // Design 3.11 item 5: TimelineVideoGraph still refuses caption-bearing
    // docs. Strip captions only for this sampling/segment graph; encodeS1
    // redraws the same project captions via coverageForCaption.
    final hasProjectCaptions =
        (d['captions'] as List?)?.isNotEmpty ?? false;
    final exportSnapshotBytes = _loadSnapshotBytesFor(sampled);
    final TimelineVideoGraph? videoGraph = multiVideoTracks
        ? null
        : TimelineVideoGraph(
            sampled,
            allowSourceCanvasMismatch: !exportUsesNativeRender,
            ignoreCaptionsForSampling: hasProjectCaptions,
            snapshotBytes: exportSnapshotBytes,
            allowOffscreenGroupOpacity: true,
          );


    if (((d['effects'] as List).isNotEmpty || captureFrames.isNotEmpty) &&
        _media!.capabilities['linearOpacityV1'] != true) {
      throw const StudioException('OPACITY_ADAPTER_UNAVAILABLE');
    }
    final expectedLevel = h264LevelIdcForFrameSize(
      postCompose.outputWidth,
      postCompose.outputHeight,
    );
    if (expectedLevel == null) {
      throw const StudioException('ENCODER_LEVEL_LIMIT');
    }
    // Bound the TOTAL before allocating any per-clip keyframe schedules.
    // Native already enforces this same delivery-frame resource limit.
    if (count > 120000) throw const StudioException('RENDER_FRAME_LIMIT');
    if (captureFrames.any((n) => n < 0 || n >= count)) {
      throw const StudioException('CAPTURE_RANGE');
    }
    final programAudioContributions = resolveNestedProgramAudioContributions(
      d,
      includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
      snapshotBytes: exportSnapshotBytes,
      allowGainAutomation: true,
    );
    final renderAudio = programAudioContributions.isNotEmpty;
    final assets = {for (final a in d['assets'] as List) a['id']: a};
    final segments = <Map<String, dynamic>>[];
    final segmentsByClip = <String, Map<String, dynamic>>{};
    final audioSegments = <Map<String, dynamic>>[];
    final probed = <String, Map<String, dynamic>>{};
    for (final contribution in programAudioContributions) {
      if (contribution.effectiveRate <= Q.of(0)) {
        throw const StudioException('TIME_MAP_MISMATCH');
      }
      final a = contribution.sourceDocumentJson != null
          ? _findAssetInDocumentJson(
              contribution.sourceDocumentJson!,
              contribution.leafAssetId,
            )
          : assets[contribution.leafAssetId];
      if (a == null) {
        throw const StudioException('ASSET_MISSING');
      }
      final file = await _blobs!.resolve(a['originalBlobHash'] as String);
      checkCanceled();
      final fact = probed[a['originalBlobHash']] ??= await _media!.probeAsync(
        file,
      );
      checkCanceled();
      final start = sampleIndex(
            contribution.rootStart,
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          end = sampleIndex(
            contribution.rootStart + contribution.rootDuration,
            48000,
            Rounding.tiesToEven,
          ).toInt();
      final decodeSampleCount = sampleIndex(
        contribution.leafSourceDuration,
        48000,
        Rounding.tiesToEven,
      ).toInt();
      if (contribution.embeddedFromVideo) {
        final audios = (fact['streams'] as List)
            .where((v) => v['type'] == 'audio')
            .toList();
        if (audios.length > 1) {
          throw const StudioException('AUDIO_STREAM_SELECTION_REQUIRED');
        }
        final videoStream = (a['streams'] as List).singleWhere(
          (v) => v['id'] == contribution.leafStreamId,
        );
        final rawVideo = _probedStreamFor(a, videoStream, fact);
        final origin = Q(
          BigInt.parse(rawVideo['startPTS'] as String) *
              BigInt.from(rawVideo['timeBase']['n'] as int),
          BigInt.from(rawVideo['timeBase']['d'] as int),
        );
        audioSegments.add({
          'path': file.absolute.path,
          'streamIndex': audios.isEmpty ? null : audios.single['index'],
          'destStart': start,
          'sampleCount': end - start,
          'decodeSampleCount': decodeSampleCount,
          'startSample': sampleIndex(
            origin + contribution.leafSourceStart,
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'trackId': contribution.rootTrackId,
          'busId': contribution.busId,
          ...nestedAudioSegmentFields(d, contribution),
        });
      } else {
        final stream = (a['streams'] as List).singleWhere(
          (v) => v['id'] == contribution.leafStreamId,
        );
        final raw = _probedStreamFor(a, stream, fact);
        if (raw['type'] != 'audio') {
          throw const StudioException('AUDIO_STREAM_REQUIRED');
        }
        final origin =
            Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
            Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
        audioSegments.add({
          'path': file.absolute.path,
          'streamIndex': raw['index'] as int,
          'destStart': start,
          'sampleCount': end - start,
          'decodeSampleCount': decodeSampleCount,
          'startSample': sampleIndex(
            origin + contribution.leafSourceStart,
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'trackId': contribution.rootTrackId,
          'busId': contribution.busId,
          ...nestedAudioSegmentFields(d, contribution),
        });
      }
    }
    applyAudioEqualPowerToProgramAudioSegments(
      document: d,
      contributions: programAudioContributions,
      segments: audioSegments,
      programSampleCount: audioEqualPowerProgramSampleCount(s['duration']),
    );
    for (final track in s['tracks']) {
      if (track['muted'] == true) continue;
      for (final clip in track['items']) {
        if (clip['source'] == null || clip['enabled'] == false) continue;
        if ((clip['source'] as Map)['kind'] == 'sequence') {
          final nestLeaves = resolveNestedExportAssetRefs(
            d,
            onlyNestClipId: clip['id'] as String,
            snapshotBytes: exportSnapshotBytes,
            allowGainAutomation: true,
          );
          for (final leaf in nestLeaves) {
            final a = leaf.sourceDocumentJson != null
                ? _findAssetInDocumentJson(
                    leaf.sourceDocumentJson!,
                    leaf.assetId,
                  )
                : assets[leaf.assetId];
            if (a == null) {
              throw const StudioException('REF_NOT_FOUND');
            }
            if (exportAssetIsStillImage(a as Map)) {
              if (!leaf.isVideo) {
                throw const StudioException('IMAGE_VIDEO_TRACK_REQUIRED');
              }
              continue;
            }
            final stream = (a['streams'] as List).singleWhere(
              (v) => v['id'] == leaf.streamId,
            );
            if (leaf.isVideo && stream['variableFrameRate'] != false) {
              throw const StudioException('VFR_RENDER_NOT_VALIDATED');
            }
            final color = stream['color'];
            if (leaf.isVideo &&
                (color == null ||
                    color['primaries'] != 'bt709' ||
                    color['transfer'] != 'bt709' ||
                    color['matrix'] != 'bt709' ||
                    color['range'] != 'limited' ||
                    color['bitDepth'] != 8 ||
                    color['alpha'] != 'none')) {
              throw const StudioException('COLOR_POLICY_REQUIRED');
            }
            final file = await _blobs!.resolve(a['originalBlobHash'] as String);
            checkCanceled();
            final fact = probed[a['originalBlobHash']] ??= await _media!
                .probeAsync(file);
            checkCanceled();
            final raw = _probedStreamFor(a, stream, fact);
            final actual = streamDocument(raw, assetId: 'verification')
              ..remove('id');
            final expected = Map<String, dynamic>.from(stream as Map)
              ..remove('id');
            if (contentHash(actual) != contentHash(expected)) {
              throw const StudioException('SOURCE_STREAM_CHANGED');
            }
          }
          continue;
        }
        final retime = RetimeMap.fromClipTimeMap(
          Map<String, dynamic>.from(clip as Map),
        );
        final clipRate = retime.rate;
        if (clipRate <= Q.of(0)) {
          throw const StudioException('TIME_MAP_MISMATCH');
        }
        final a = assets[clip['source']['id']];
        // Image Asset clips: streamId=null, empty streams. Do not singleWhere
        // on streams — that threw and blocked S1 still export.
        if (exportAssetIsStillImage(a as Map)) {
          admitImageAssetExportSource(
            Map<String, dynamic>.from(a),
            Map<String, dynamic>.from(clip['source'] as Map),
          );
          if (track['kind'] != 'video') {
            throw const StudioException('IMAGE_VIDEO_TRACK_REQUIRED');
          }
          // encodeS1 compositor samples stills via preview; native probe of
          // PNG/JPEG fails STREAM_TIMESTAMP_METADATA_UNAVAILABLE. No segment.
          continue;
        }
        final stream = (a['streams'] as List).singleWhere(
          (v) => v['id'] == clip['source']['streamId'],
        );
        if (track['kind'] == 'video' && stream['variableFrameRate'] != false) {
          throw const StudioException('VFR_RENDER_NOT_VALIDATED');
        }
        final color = stream['color'];
        if (track['kind'] == 'video' &&
            (color == null ||
                color['primaries'] != 'bt709' ||
                color['transfer'] != 'bt709' ||
                color['matrix'] != 'bt709' ||
                color['range'] != 'limited' ||
                color['bitDepth'] != 8 ||
                color['alpha'] != 'none')) {
          throw const StudioException('COLOR_POLICY_REQUIRED');
        }
        final file = await _blobs!.resolve(a['originalBlobHash'] as String);
        checkCanceled();
        final fact = probed[a['originalBlobHash']] ??= await _media!.probeAsync(
          file,
        );
        checkCanceled();
        final raw = _probedStreamFor(a, stream, fact);
        final actual = streamDocument(raw, assetId: 'verification')
          ..remove('id');
        final expected = Map<String, dynamic>.from(stream as Map)..remove('id');
        if (contentHash(actual) != contentHash(expected)) {
          throw const StudioException('SOURCE_STREAM_CHANGED');
        }
        final index = raw['index'] as int;
        if (track['kind'] == 'audio') {
          continue;
        }
        // G13: segments is only consumed by the disabled native render
        // branch (simpleS1UncompressedEncode is always true; product export
        // encodes per delivery frame through encodeS1). Skip building the
        // whole-segment recipe for clips with animated crop / colorBasic so
        // encoderSegment's RASTER_ANIMATION_NOT_IMPLEMENTED refusal does not
        // block the frame-by-frame encodeS1 export.
        if (!multiVideoTracks &&
            !clipHasAnimatedRaster(
              d,
              clip,
            )) {
          final segment = videoGraph!.encoderSegment(
            clip['id'] as String,
            originalPath: file.absolute.path,
            streamIndex: index,
            frameRate: fps,
          );
          segments.add(segment);
          segmentsByClip[clip['id'] as String] = segment;
        }
      }
    }
    final publisher = AtomicFilePublisher(),
        stage = AtomicFilePublisher().stagingFor(destination);
    Directory? audioDirectory;
    Map<String, dynamic>? audioPcm;
    try {
      checkCanceled();
      if (renderAudio) {
        if (includeEmbeddedAudio &&
            !audioSegments.any((v) => v['streamIndex'] != null)) {
          throw const StudioException('EMBEDDED_AUDIO_REQUIRED');
        }
        audioDirectory = await Directory.systemTemp.createTemp(
          'studio-offline-audio-',
        );
        checkCanceled();
        audioPcm = await _media!.prepareAudioAsync({
          'directory': audioDirectory.path,
          'sampleCount': sampleIndex(
            Q.fromJson(s['duration']),
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'segments': audioSegments,
          'buses': d['audioBuses'],
          'masterId': s['masterBusId'],
          // Fixed at export start via exportVideo argument snapshot.
          'limiterChoice': {'enabled': limiterChoice.enabled},
        });
        if (epoch != _exportCancelEpoch || _closed) {
          throw const StudioException('CANCELED');
        }
      }
      // Design §2 / Task 13: every export encodes the same compositor program
      // frame sequence (encodeS1). captureFrames pull final YUV420 program
      // frames (program-yuv420-before-first-encode); RGBA stage is diagnostic
      // only. Never native actual-yuv420-before-encoder. Size remap must start
      // from that YUV420 (or refuse); fps remap selects delivery frames before
      // the first encode.
      const simpleS1UncompressedEncode = true;
      late final Map<String, dynamic> result;
      var videoReencodedAfterCompose = false;
      var exportFile = stage;
      if (simpleS1UncompressedEncode) {
        // Design 3.11 item 5 / S4: same compositor draws project captions.
        // Prefer engineering fontRefs→CAS by content hash; STUDIO_CAPTION_FONT
        // is demo-only fallback and must not impersonate project fontRefs.
        // Missing font → AssFontLayoutPolicy / ASS_LAYOUT_MAY_CHANGE; unresolved
        // with failed fallback fails honestly.
        CaptionCoverageForCaption? encodeCoverage =
            await coverageForCaptionFromProjectFontRefs(
              projectJson: d,
              resolveBlob: resolveBlob,
            );
        final fontRefs = d['fontRefs'];
        final hasProjectFontRefs = fontRefs is List && fontRefs.isNotEmpty;
        // Design 3.11 item 5: never let demo font impersonate project fontRefs.
        // Demo fallback only when the project has no fontRefs at all.
        if (encodeCoverage == null && !hasProjectFontRefs) {
          final exportCaptionFont = Platform.environment['STUDIO_CAPTION_FONT'];
          if (exportCaptionFont != null &&
              exportCaptionFont.isNotEmpty &&
              File(exportCaptionFont).existsSync()) {
            // Design 3.5/3.11: missing glyphs use licensed substitute faces
            // (AssFontLayoutPolicy / ASS_LAYOUT_MAY_CHANGE). Demo path may list
            // extra faces in STUDIO_CAPTION_FALLBACK_FONTS (path separators :
            // or ;). Substitute failure still surfaces as honest draw refuse.
            final fallbackFonts =
                <({List<int> bytes, String fontRef, String? fontHash})>[];
            final rawFallbacks =
                Platform.environment['STUDIO_CAPTION_FALLBACK_FONTS'];
            if (rawFallbacks != null && rawFallbacks.isNotEmpty) {
              var i = 0;
              for (final part in rawFallbacks.split(RegExp(r'[:;]'))) {
                final path = part.trim();
                if (path.isEmpty) continue;
                final file = File(path);
                if (!file.existsSync()) continue;
                fallbackFonts.add((
                  bytes: file.readAsBytesSync(),
                  fontRef: 'font:demo-fallback-$i',
                  fontHash: null,
                ));
                i += 1;
              }
            }
            encodeCoverage = coverageForCaptionFromFontBytes(
              fontBytes: File(exportCaptionFont).readAsBytesSync(),
              fontRef: 'font:demo-latin',
              fallbackFonts: fallbackFonts,
            );
          }
        }
        final compositor = S1ProgramCompositor(
          canvasWidth: canvasW,
          canvasHeight: canvasH,
          coverageForCaption: encodeCoverage,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => sampled,
            previewDocumentAt: previewTimelineDocumentAt,
            previewLayerDocumentAt: previewTimelineLayerDocumentAt,
            previewIsolatedTransitionLegAt: (doc, time) async {
              _requireMedia();
              final liveAtStart = current;
              final trackLive = doc.hash == liveAtStart.hash;
              final sampledLeg =
                  await admitWorkbenchMediaForPictureSampling(doc);
              return _previewTimelineDocument(
                sampledLeg,
                time,
                trackLiveProject: trackLive,
                liveProjectAtStart: liveAtStart,
                assetDocument: sampledLeg,
                allowSourceCanvasMismatch: true,
                layerCoverage: true,
                allowTransparentStillMaskTransform: _isolatedLegIsDissolveOnly(
                  sampled.toJson(),
                  sampledLeg,
                  time,
                ),
                isIsolatedTransitionLeg: true,
              );
            },
            composeVideoTrackStack: _media!.composeVideoTrackStackAsync,
            admitPictureSamplingDocument: admitWorkbenchMediaForPictureSampling,
            snapshotBytes: exportSnapshotBytes,
          ).call,
          rgbaToYuv420: _media!.convertProgramRgbaToYuv420,
          yuv420ToDisplayRgba: _media!.previewProgramYuv420,
        );
        // Foundation playTimeline and exportVideo share prepareAudio / mix48k.
        // Mux that same PCM when present so remap+audio is not a second video
        // encode. [renderAudio] means contributions exist for that shared
        // Foundation path — it is NOT "product-shell Pulse monitor already
        // plays". Product shell must gate with
        // previewCanPlayProgramAudioFromEvaluator (workbench controller).
        final foundationPreviewSharesProgramAudio = renderAudio;
        final programAudioPlan = planProductShellProgramAudio(
          includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
          limiterChoice: limiterChoice,
          previewCanPlayProgramAudio: foundationPreviewSharesProgramAudio,
        );
        result = await encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: captionEntriesFromProjectJson(
              d,
              visibleOnly: true,
            ),
            captionFonts: [
              for (final f in (d['captionFonts'] as List? ?? const []))
                f.toString(),
            ],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
            fixedProjectJson: Map<String, dynamic>.from(d),
            captionMotionByCaptionId: captionMotionByCaptionIdFromProjectJson(d),
            captionStylesByCaptionId: captionStylesByCaptionIdFromProjectJson(d),
            captionWordsByCaptionId: captionWordsByCaptionIdFromProjectJson(d),
          ),
          frameCount: count,
          outputPath: stage.absolute.path,
          fpsNum: fps.n,
          fpsDen: fps.d,
          limiterChoice: limiterChoice,
          outputSelection: outputSelection,
          programAudioPlan: programAudioPlan,
          programAudioPcmPath: audioPcm == null
              ? null
              : audioPcm['path'] as String,
          programAudioSampleCount: audioPcm == null
              ? null
              : audioPcm['sampleCount'] as int,
          captureFrames: captureFrames,
        );
        if (epoch != _exportCancelEpoch || _closed) {
          throw const StudioException('CANCELED');
        }
        videoReencodedAfterCompose = false;
        // ignore: dead_code
      } else {
        result = await _media!.renderAsync({
          'outputPath': stage.absolute.path,
          if (captureFrames.isNotEmpty) 'captureFrames': captureFrames,
          'width': s['canvas']['width'],
          'height': s['canvas']['height'],
          'fps': s['frameRate'],
          'frameCount': count,
          'segments': (d['transitions'] as List).isEmpty && !hasLumaWipeEffects(d)
              ? segments
              : videoGraph!.compileDissolves(segmentsByClip),
          if (audioPcm != null)
            'audio': {
              'path': audioPcm['path'],
              'sampleCount': audioPcm['sampleCount'],
            },
        });
        if (epoch != _exportCancelEpoch || _closed) {
          throw const StudioException('CANCELED');
        }
        if (postCompose.needsRemap) {
          // Still a second video encode: native already wrote canvas/sequence MP4.
          videoReencodedAfterCompose = true;
          final remuxed = File('${stage.path}.post.mp4');
          if (await remuxed.exists()) await remuxed.delete();
          await remuxExportPostCompose(
            sourcePath: stage.absolute.path,
            outputPath: remuxed.absolute.path,
            plan: postCompose,
          );
          checkCanceled();
          await stage.delete();
          await remuxed.rename(stage.path);
          exportFile = stage;
        }
      }
      final outAudioHz = outputSelection.resolveAudioSampleRateHz();
      var outAudioSamples = audioPcm == null
          ? 0
          : audioPcm['sampleCount'] as int;
      // encodeS1 already applies the file sample rate on the uncompressed
      // program PCM before its first AAC encode (exportAudioSampleRateHz).
      // Do not aresample + AAC-encode that file again.
      final alreadyAppliedHz = result['exportAudioSampleRateHz'];
      final encodeAlreadyAppliedFileRate =
          alreadyAppliedHz is int && alreadyAppliedHz == outAudioHz;
      if (renderAudio && outAudioHz != 48000 && encodeAlreadyAppliedFileRate) {
        // File is already at the requested rate. Verification still compares
        // stream duration with the duration-keeping output sample count.
        outAudioSamples = outputAudioSampleCountKeepingDuration(
          programSampleCount: audioPcm!['sampleCount'] as int,
          fromHz: 48000,
          toHz: outAudioHz,
        );
      }
      if (renderAudio && outAudioHz != 48000 && !encodeAlreadyAppliedFileRate) {
        // Program sound was evaluated at 48 kHz; file rate is post-compose.
        outAudioSamples = outputAudioSampleCountKeepingDuration(
          programSampleCount: audioPcm!['sampleCount'] as int,
          fromHz: 48000,
          toHz: outAudioHz,
        );
        final resampled = File('${stage.path}.ar.mp4');
        if (await resampled.exists()) await resampled.delete();
        await remuxExportAudioSampleRate(
          sourcePath: stage.absolute.path,
          outputPath: resampled.absolute.path,
          sampleRateHz: outAudioHz,
          expectedSampleCount: outAudioSamples,
        );
        checkCanceled();
        await stage.delete();
        await resampled.rename(stage.path);
        exportFile = stage;
      }
      final verified = await _media!.probeAsync(exportFile);
      checkCanceled();
      final video = (verified['streams'] as List).singleWhere(
        (v) => v['type'] == 'video',
      );
      final sd = streamDocument(
        video as Map<String, dynamic>,
        assetId: 'export',
      );
      final probedFps = video['fps'] as Map?;
      final fpsMatches =
          probedFps != null &&
          probedFps['n'] is int &&
          probedFps['d'] is int &&
          (probedFps['n'] as int) * postCompose.outputFps.d ==
              postCompose.outputFps.n * (probedFps['d'] as int);
      if (sd['codec'] != 'h264' ||
          video['profile'] != 'Main' ||
          video['level'] != expectedLevel ||
          video['pixelFormat'] != 'yuv420p' ||
          video['width'] != postCompose.outputWidth ||
          video['height'] != postCompose.outputHeight ||
          !fpsMatches ||
          Q.fromJson(sd['duration']) != Q.fromJson(s['duration'])) {
        throw StudioException(
          'EXPORT_VERIFICATION_FAILED',
          'codec=${sd['codec']} profile=${video['profile']} level=${video['level']} '
          'expectedLevel=$expectedLevel pix=${video['pixelFormat']} '
          'size=${video['width']}x${video['height']} vs ${postCompose.outputWidth}x${postCompose.outputHeight} '
          'fpsMatches=$fpsMatches probedFps=$probedFps outFps=${postCompose.outputFps.n}/${postCompose.outputFps.d} '
          'dur=${sd['duration']} vs ${s['duration']}',
        );
      }
      if (renderAudio) {
        final audios = (verified['streams'] as List)
            .where((v) => v['type'] == 'audio')
            .toList();
        if (audios.length != 1) {
          throw const StudioException('AUDIO_EXPORT_VERIFICATION_FAILED');
        }
        final a = audios.single as Map<String, dynamic>,
            tb = Q.of(a['timeBase']['n'] as int, a['timeBase']['d'] as int);
        final duration =
            Q(BigInt.parse(a['durationTicks'] as String), BigInt.one) *
            Q.of(
              a['durationTimeBase']['n'] as int,
              a['durationTimeBase']['d'] as int,
            );
        if (a['codec'] != 'aac' ||
            a['sampleRate'] != outAudioHz ||
            a['channels'] != 2 ||
            BigInt.parse(a['startPTS'] as String) != BigInt.zero) {
          throw const StudioException('AUDIO_EXPORT_VERIFICATION_FAILED');
        }
        if (duration != Q.of(outAudioSamples, outAudioHz)) {
          throw const StudioException('AUDIO_EXPORT_VERIFICATION_FAILED');
        }
        if (tb <= Q.of(0)) {
          throw const StudioException('AUDIO_EXPORT_VERIFICATION_FAILED');
        }
        if (outAudioHz == 48000) {
          final decoded = await _media!.decodeAudioAsync({
            'path': stage.path,
            'outputPath': '${audioDirectory!.path}/verified.f32',
            'streamIndex': a['index'],
            'startSample': 0,
            'sampleCount': audioPcm!['sampleCount'],
          });
          if (decoded['writtenSamples'] != audioPcm['sampleCount'] ||
              decoded['firstDecodedSample'] != 0) {
            throw const StudioException('AUDIO_EXPORT_VERIFICATION_FAILED');
          }
        }
      }
      final hash = await hashLocalFile(stage);
      if (epoch != _exportCancelEpoch || _closed) {
        throw const StudioException('CANCELED');
      }
      publisher.publish(stage, destination);
      return {
        ...result,
        'snapshotHash': snapshot.hash,
        'revision': snapshot.revision.toString(),
        'outputHash': hash,
        'audio': renderAudio ? 'aac' : 'video-only',
        if (audioPcm != null) 'audioSamples': audioPcm['sampleCount'],
        'postComposeRemap': postCompose.needsRemap,
        'videoReencodedAfterCompose': videoReencodedAfterCompose,
        'audioSampleRateAppliedInEncodeS1': encodeAlreadyAppliedFileRate,
        'warnings': [
          ...?audioPcm?['warnings'] as List?,
          if (includeEmbeddedAudio)
            'EMBEDDED_AUDIO_EXPORT_OPTION_NOT_AUDIOCLIP_LINK',
          (d['rightsRecords'] as List).any((r) => r['verified'] != true)
              ? 'LICENSE_EVIDENCE_MISSING'
              : null,
        ].whereType<String>().toList(),
      };
    } finally {
      if (stage.existsSync()) stage.deleteSync();
      if (audioDirectory != null && audioDirectory.existsSync()) {
        audioDirectory.deleteSync(recursive: true);
      }
    }
  }

  void close() {
    _cancelActiveGesture();
    _cancelActiveEditSession();
    _clipboard = null;
    cancelResourceImport();
    stopTimelinePlayback();
    if (!_closed) {
      if (_saves?.pending == true) {
        throw const StudioException('SAVE_IN_PROGRESS');
      }
      try {
        flushCheckpoint();
      } on StudioException catch (error) {
        // Already-durable edits stay in SQLite. A superseded writer must not
        // overwrite the new owner's checkpoint, nor leak resources on shutdown.
        if (error.code != 'WRITER_FENCED') rethrow;
      }
      _autosave?.dispose();
      cancelExport();
      _closed = true;
      unawaited(_persistenceEvents.close());
      cancelSourcePreview();
      _previewMedia?.close();
      _previewMedia = null;
      sourcePreviewCache.clear();
      _media?.close();
      _repository.close();
    }
  }
}


/// PEC G37 / G39: transition leg mask classification.
enum _TransitionLegMaskState { none, g26, g34Effects, g36Transform, g38TransformEffects }
