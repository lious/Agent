import 'dart:typed_data';
export 'resource_preservation.dart';
import 'resource_preservation.dart';

import 'package:studio_store/proxy_resources.dart';

import 'frame_proxy.dart';
export 'frame_proxy.dart' show TimelinePreviewFrame;
import 'preview_cache.dart';
export 'preview_cache.dart';
export 's1_native_cpu_frame_source.dart';
export 'caption_shaper_coverage.dart';
import 'caption_shaper_coverage.dart';
import 's1_native_cpu_frame_source.dart';
export 'product_shell_program_audio_evaluator.dart';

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

export 'package:studio_store/blob_store.dart' show LocalFileGrant;
export 'package:studio_media/studio_media.dart' show NativeMedia;

part 'edit_gesture.dart';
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

  ProjectDocument get current => _repository.read(_activeProjectId)!;
  bool get canUndo =>
      _repository.commandHistory(_activeProjectId).undoCommandId != null;
  bool get canRedo =>
      _repository.commandHistory(_activeProjectId).redoUndoCommandId != null;
  ProjectDocument rename(String title, {required BigInt expectedRevision}) {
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
    stopTimelinePlayback();
    _requireMetadata();
    if (_writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    final id = _uuid.v7();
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

  final _frameProxies = <String, FrameProxy>{};
  NativeMedia? _proxyBuilder;
  bool _proxyBusy = false;
  int _proxyEpoch = 0;
  int get previewProxyBytes =>
      _frameProxies.values.fold(0, (n, p) => n + p.bytes);
  int get previewProxyCount => _frameProxies.length;
  String _proxyKey(Map<String, dynamic> asset) => contentHash({
    'ns': _repository.namespace.toJson(),
    'blob': asset['originalBlobHash'],
    'version': asset['version'],
    'pipeline': FrameProxy.pipeline,
    'proxyRefs': asset['proxyRefs'],
    'streams': asset['streams'],
  });
  void cancelPreviewProxyBuild() {
    _proxyEpoch++;
    _proxyBuilder?.cancel();
  }

  void clearPreviewProxies() {
    stopTimelinePlayback();
    cancelPreviewProxyBuild();
    for (final proxy in _frameProxies.values) {
      proxy.dispose();
    }
    _frameProxies.clear();
    sourcePreviewCache.clear();
  }

  Map<String, dynamic> _previewProof(Map asset, Map proxy) => {
    'kind': 'studio-preview-proof',
    'version': 1,
    'sourceHash': asset['originalBlobHash'],
    'rgbaHash': proxy['blobHash'],
    'mapHash': proxy['ptsMapBlobHash'],
    'pipelineHash': previewProxyPipelineHash,
  };
  Future<void> _qualifyPreview(
    Map asset,
    Map proxy,
    Map facts,
    File source, {
    required bool ownsLease,
  }) async {
    final record = _previewProof(asset, proxy);
    if (_blobs!.hasPreviewProof(record)) return;
    Future<void> qualify() async {
      if (_blobs!.hasPreviewProof(record)) return;
      final stage = _blobs!.newProxyStage(),
          engine = NativeMedia.open(_media!.libraryPath, _repository.namespace);
      try {
        final actual = await engine.buildPreviewProxyAsync(source, stage);
        if (_closed) throw const StudioException('WORKSPACE_CLOSED');
        if (contentHash(actual) != contentHash(facts) ||
            await hashLocalFile(stage) != proxy['blobHash']) {
          throw const StudioException('PROXY_DERIVATION_MISMATCH');
        }
        await _blobs!.resolve(asset['originalBlobHash']);
        _blobs!.markPreviewProof(record);
      } finally {
        engine.close();
        if (stage.existsSync()) stage.deleteSync();
      }
    }

    if (ownsLease) {
      await _blobs!.withNamespaceDiskReservation(
        64 * 1024 * 1024 + 8192,
        qualify,
      );
    } else {
      await _blobs!.withMaintenanceLease(
        () => _blobs!.withNamespaceDiskReservation(
          64 * 1024 * 1024 + 8192,
          qualify,
        ),
      );
    }
  }

  Future<FrameProxy> _loadStoredProxy(
    Map<String, dynamic> asset,
    Map blobs, {
    bool ownsLease = false,
  }) async {
    final refs = asset['proxyRefs'] as List;
    if (refs.length != 1) {
      throw const StudioException('TIMELINE_PROXY_REQUIRED');
    }
    final ref = refs.single;
    validatePreviewProxyMetadata(asset, ref, blobs);
    final key = contentHash({
          'mapping': _proxyKey(asset),
          'raw': blobs[ref['blobHash']],
          'map': blobs[ref['ptsMapBlobHash']],
          'source': blobs[asset['originalBlobHash']],
        }),
        cached = _frameProxies[key];
    if (cached != null) return cached;
    final original = await _blobs!.resolve(asset['originalBlobHash']);
    final actual = await _media!.probeAsync(original);
    final video = (actual['streams'] as List).singleWhere(
      (v) => v['type'] == 'video',
    );
    final expected = Map<String, dynamic>.from(
      (asset['streams'] as List).singleWhere((v) => v['type'] == 'video'),
    );
    final observed = streamDocument(
      Map<String, dynamic>.from(video),
      assetId: asset['id'],
    );
    expected.remove('id');
    observed.remove('id');
    if (contentHash(expected) != contentHash(observed)) {
      throw const StudioException('PROXY_SOURCE_FACTS_MISMATCH');
    }
    final map = await _blobs!.resolve(
      ref['ptsMapBlobHash'],
      maxBytes: 1024 * 1024,
    );
    if (await map.length() > 1024 * 1024) {
      throw const StudioException('PROXY_MAP_INVALID');
    }
    final file = await _blobs!.resolve(
      ref['blobHash'],
      maxBytes: 64 * 1024 * 1024,
    );
    if (await map.length() !=
            int.parse(blobs[ref['ptsMapBlobHash']]['bytes']) ||
        await file.length() != int.parse(blobs[ref['blobHash']]['bytes']) ||
        await original.length() !=
            int.parse(blobs[asset['originalBlobHash']]['bytes'])) {
      throw const StudioException('BLOB_SIZE_MISMATCH');
    }
    final facts = validateProxyResourceBytes(
      asset,
      ref,
      await map.readAsBytes(),
      await file.readAsBytes(),
    );
    await _qualifyPreview(asset, ref, facts, original, ownsLease: ownsLease);
    final proxy = await FrameProxy.admit(file.parent, facts, dataFile: file);
    if (proxy.blobHash != ref['blobHash']) {
      proxy.dispose();
      throw const StudioException('PROXY_BLOB_HASH_MISMATCH');
    }
    if (_closed) {
      proxy.dispose();
      throw const StudioException('WORKSPACE_CLOSED');
    }
    if (previewProxyBytes + proxy.bytes > 64 * 1024 * 1024) {
      proxy.dispose();
      throw const StudioException('PROXY_CACHE_QUOTA');
    }
    _frameProxies[key] = proxy;
    return proxy;
  }

  /// Explicit logical discard only. Historical pins and every file stay intact.
  /// Corrupt immutable CAS collisions remain fail-closed on a later rebuild.
  ProjectDocument discardTimelinePreviewProxies({
    required String assetId,
    required BigInt expectedRevision,
    required bool confirmed,
  }) {
    if (!confirmed) {
      throw const StudioException('PROXY_DISCARD_CONFIRMATION_REQUIRED');
    }
    if (_proxyBusy) throw const StudioException('PROXY_BUILD_BUSY');
    final result = _commitImportedEdit(
      DiscardPreviewProxies(assetId),
      expectedRevision: expectedRevision,
    );
    clearPreviewProxies();
    return result;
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

  int _previewDiskPeak(ProjectDocument snapshot) =>
      192 * 1024 * 1024 +
      (snapshot.toJson()['assets'] as List).length * (1024 * 1024 + 8192);

  /// Regenerate from verified originals, then repair only exact existing hashes.
  /// No recipe conversion, metadata revision, original write or cross-project heal.
  Future<Map<String, dynamic>> repairTimelinePreviewProxies({
    required String assetId,
    required BigInt expectedRevision,
    required bool confirmed,
  }) async {
    _requireMedia();
    if (!confirmed) {
      throw const StudioException('PROXY_REPAIR_CONFIRMATION_REQUIRED');
    }
    if (_proxyBusy) throw const StudioException('PROXY_BUILD_BUSY');
    final snapshot = current, writer = _writer;
    if (writer == null) throw const StudioException('PROJECT_NOT_OPEN');
    if (snapshot.revision != expectedRevision) {
      throw const StudioException('REVISION_CONFLICT');
    }
    requireLocalEditingWritable(snapshot);
    final matches = (snapshot.toJson()['assets'] as List).where(
      (a) => a['id'] == assetId,
    );
    if (matches.length != 1 ||
        (matches.single['proxyRefs'] as List).length != 1) {
      throw const StudioException('TIMELINE_PROXY_REQUIRED');
    }
    final asset = Map<String, dynamic>.from(matches.single),
        ref = asset['proxyRefs'][0];
    final blobs = {for (final b in snapshot.toJson()['blobs']) b['hash']: b};
    validatePreviewProxyMetadata(asset, ref, blobs);
    clearPreviewProxies();
    final epoch = ++_proxyEpoch;
    final builder = NativeMedia.open(_media!.libraryPath, snapshot.namespace);
    _proxyBusy = true;
    _proxyBuilder = builder;
    void check() {
      if (_closed ||
          epoch != _proxyEpoch ||
          current.hash != snapshot.hash ||
          !identical(_writer, writer)) {
        throw const StudioException('CANCELED');
      }
    }

    try {
      return await _blobs!.withMaintenanceLease(
        () => _blobs!.withNamespaceDiskReservation(
          _previewDiskPeak(snapshot),
          () async {
            check();
            _blobs!.requireExclusiveRepairDatabase(_databasePath);
            final source = await _blobs!.resolve(asset['originalBlobHash']);
            final actual = await _media!.probeAsync(source);
            final expected = Map<String, dynamic>.from(
              (asset['streams'] as List).singleWhere(
                (v) => v['type'] == 'video',
              ),
            )..remove('id');
            final observed = streamDocument(
              Map<String, dynamic>.from(
                (actual['streams'] as List).singleWhere(
                  (v) => v['type'] == 'video',
                ),
              ),
              assetId: assetId,
            )..remove('id');
            if (contentHash(expected) != contentHash(observed)) {
              throw const StudioException('PROXY_SOURCE_FACTS_MISMATCH');
            }
            check();
            final raw = _blobs!.newProxyStage(),
                map = File('${_blobs!.directory.path}/.restore-${_uuid.v7()}');
            FrameProxy? proxy;
            try {
              final facts = await builder.buildPreviewProxyAsync(source, raw);
              check();
              proxy = await FrameProxy.admit(raw.parent, facts, dataFile: raw);
              final bytes = utf8.encode(
                jsonEncode({
                  'protocol': 'studio.preview-pts',
                  'version': 1,
                  'sourceHash': asset['originalBlobHash'],
                  'pipelineHash': previewProxyPipelineHash,
                  'rgbaHash': proxy.blobHash,
                  'facts': facts,
                  'frameHashes': proxy.frameHashes,
                }),
              );
              if (proxy.blobHash != ref['blobHash'] ||
                  rawBytesHash(bytes) != ref['ptsMapBlobHash']) {
                throw const StudioException('PROXY_REPAIR_DERIVATION_MISMATCH');
              }
              if (raw.lengthSync() !=
                      int.parse(blobs[ref['blobHash']]['bytes']) ||
                  bytes.length !=
                      int.parse(blobs[ref['ptsMapBlobHash']]['bytes'])) {
                throw const StudioException('BLOB_SIZE_MISMATCH');
              }
              validateProxyResourceBytes(
                asset,
                ref,
                bytes,
                await raw.readAsBytes(),
              );
              map.createSync(exclusive: true);
              map.writeAsBytesSync(bytes, flush: true);
              await _blobs!.resolve(asset['originalBlobHash']);
              check();
              final result = _repository.withExclusivePreviewRepair(
                writer: writer,
                expectedRevision: expectedRevision,
                expectedSnapshot: snapshot.hash,
                sourceHash: asset['originalBlobHash'],
                roles: {
                  ref['blobHash']: 'proxy',
                  ref['ptsMapBlobHash']: 'ptsMap',
                },
                publish: () => _blobs!.repairPreviewStagesSync(
                  {ref['blobHash']: raw, ref['ptsMapBlobHash']: map},
                  {
                    'projectId': snapshot.projectId,
                    'revision': expectedRevision.toString(),
                    'snapshotHash': snapshot.hash,
                    'sourceHash': asset['originalBlobHash'],
                    'pipelineHash': previewProxyPipelineHash,
                    'writerFence': writer.epoch,
                  },
                  databasePath: _databasePath,
                ),
              );
              _blobs!.markPreviewProof(_previewProof(asset, ref));
              return result;
            } finally {
              proxy?.dispose();
              if (raw.existsSync()) raw.deleteSync();
              if (map.existsSync()) map.deleteSync();
            }
          },
        ),
      );
    } catch (_) {
      if (_closed || epoch != _proxyEpoch) {
        throw const StudioException('CANCELED');
      }
      rethrow;
    } finally {
      builder.close();
      if (identical(_proxyBuilder, builder)) _proxyBuilder = null;
      _proxyBusy = false;
    }
  }

  /// Publish immutable CAS bytes under namespace maintenance ownership, then
  /// atomically attach valid SchemaProxy + map resources with revision/writer CAS.
  Future<Map<String, dynamic>> buildTimelinePreviewProxies() async {
    _requireMedia();
    if (_proxyBusy) throw const StudioException('PROXY_BUILD_BUSY');
    final snapshot = current;
    _requireTransformAdapter(snapshot);
    _requireKeyframeAdapters(snapshot);
    requireLocalEditingWritable(snapshot);
    stopTimelinePlayback();
    for (final reader in _frameProxies.values) {
      reader.dispose();
    }
    _frameProxies.clear();
    final builder = NativeMedia.open(_media!.libraryPath, snapshot.namespace);
    _proxyBusy = true;
    final epoch = ++_proxyEpoch;
    _proxyBuilder = builder;
    void check() {
      if (_closed || epoch != _proxyEpoch || current.hash != snapshot.hash) {
        throw const StudioException('CANCELED');
      }
    }

    try {
      return await _blobs!.withMaintenanceLease(
        () => _blobs!.withNamespaceDiskReservation(
          _previewDiskPeak(snapshot),
          () async {
            final orphans = _blobs!.collectProxyOrphans();
            final resources = <Map<String, dynamic>>[];
            var pendingBytes = 0;
            for (final raw in snapshot.toJson()['assets']) {
              check();
              final asset = Map<String, dynamic>.from(raw as Map);
              if ((asset['proxyRefs'] as List).isNotEmpty) {
                await _loadStoredProxy(asset, {
                  for (final b in snapshot.toJson()['blobs']) b['hash']: b,
                }, ownsLease: true);
                check();
                continue;
              }
              final source = await _blobs!.resolve(asset['originalBlobHash']);
              check();
              final stage = _blobs!.newProxyStage();
              FrameProxy? staged;
              try {
                final facts = await builder.buildPreviewProxyAsync(
                  source,
                  stage,
                );
                check();
                staged = await FrameProxy.admit(
                  stage.parent,
                  facts,
                  dataFile: stage,
                );
                check();
                pendingBytes += staged.bytes;
                if (previewProxyBytes + pendingBytes > 64 * 1024 * 1024) {
                  throw const StudioException('PROXY_CACHE_QUOTA');
                }
                final original = await _blobs!.importDerivedStage(
                  stage,
                  staged.blobHash,
                );
                check();
                final manifest = {
                  'protocol': 'studio.preview-pts',
                  'version': 1,
                  'sourceHash': asset['originalBlobHash'],
                  'pipelineHash': previewProxyPipelineHash,
                  'rgbaHash': original.hash,
                  'facts': facts,
                  'frameHashes': staged.frameHashes,
                };
                final mapBytes = utf8.encode(jsonEncode(manifest)),
                    mapHash = rawBytesHash(utf8.encode(jsonEncode(manifest)));
                await _blobs!.putVerifiedBytes(mapHash, mapBytes);
                check();
                final stream = (asset['streams'] as List).singleWhere(
                  (v) => v['type'] == 'video',
                );
                final proxy = {
                  'blobHash': original.hash,
                  'pipelineHash': previewProxyPipelineHash,
                  'sourceVersion': asset['version'],
                  'ptsMapBlobHash': mapHash,
                  'width': staged.width,
                  'height': staged.height,
                  'frameRate': stream['nominalFrameRate'],
                  'colorPolicy': previewProxyColorPolicy,
                };
                await _blobs!.resolve(asset['originalBlobHash']);
                check();
                _blobs!.markPreviewProof(_previewProof(asset, proxy));
                validateProxyResourceBytes(
                  asset,
                  proxy,
                  mapBytes,
                  await original.file.readAsBytes(),
                );
                check();
                Map<String, dynamic> record(
                  String hash,
                  int bytes,
                  String role,
                  String extension,
                ) => {
                  'hash': hash,
                  'bytes': bytes.toString(),
                  'mime': 'application/octet-stream',
                  'packagePath': 'proxies/${hash.substring(7)}.$extension',
                  'role': role,
                };
                resources.add({
                  'assetId': asset['id'],
                  'sourceHash': asset['originalBlobHash'],
                  'proxy': proxy,
                  'blobs': [
                    record(original.hash, original.bytes, 'proxy', 'rgba'),
                    record(mapHash, mapBytes.length, 'ptsMap', 'pts.json'),
                  ],
                });
              } finally {
                staged?.dispose();
                if (stage.existsSync()) stage.deleteSync();
              }
            }
            check();
            if (resources.isNotEmpty) {
              _commitImportedEdit(
                AttachPreviewProxies(resources),
                expectedRevision: snapshot.revision,
              );
            }
            for (final reader in _frameProxies.values) {
              reader.dispose();
            }
            _frameProxies.clear();
            for (final a in current.toJson()['assets']) {
              await _loadStoredProxy(Map<String, dynamic>.from(a), {
                for (final b in current.toJson()['blobs']) b['hash']: b,
              }, ownsLease: true);
            }
            return {
              'pipeline': FrameProxy.pipeline,
              'proxies': previewProxyCount,
              'bytes': previewProxyBytes,
              'persistent': true,
              'built': resources.length,
              'reused':
                  (snapshot.toJson()['assets'] as List).length -
                  resources.length,
              'orphanFiles': orphans['files'],
            };
          },
        ),
      );
    } catch (_) {
      if (_closed || epoch != _proxyEpoch) {
        throw const StudioException('CANCELED');
      }
      rethrow;
    } finally {
      builder.close();
      if (identical(_proxyBuilder, builder)) _proxyBuilder = null;
      _proxyBusy = false;
    }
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
        snapshotHash: hash!,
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
        );
    final point = graph.sampleFrame(time);
    SourcePreviewFrame pixels;
    var index = -1;
    if (point.isGap) {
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
    } else if (point.opacityQ16 != 65536 ||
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
        // Playback may use a sampling copy in _playbackSnapshot.
        assetDocument: _playbackSnapshot,
      );
      pixels = _fitPreviewFrameToSequenceCanvas(pixels, _playbackSnapshot!);
    } else {
      final asset = _playbackAssets[point.assetId]!;
      // Keep proxyIndex when a stored proxy exists (seek/rebind tests).
      // Missing proxy must not block original-media picture.
      final refs = asset['proxyRefs'];
      if (refs is List && refs.length == 1) {
        final proxy = await _loadStoredProxy(asset, _playbackBlobs);
        index = proxy.indexAt(point.sourceTime);
      }
      pixels = await previewAssetSource(
        point.assetId!,
        point.sourceTime,
        assetDocument: _playbackSnapshot,
      );
      pixels = _fitPreviewFrameToSequenceCanvas(pixels, _playbackSnapshot!);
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
    ProjectDocument? assetDocument,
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
          (lumaWipe == null && (mixQ16 < 0 || mixQ16 > 65536))) {
        throw const StudioException('DISSOLVE_POINT_INVALID');
      }
      if (lumaWipe != null &&
          (lumaWipe.softness < lumaWipeSoftnessMin ||
              lumaWipe.softness > lumaWipeSoftnessMax ||
              lumaWipe.progress < Q.of(0) ||
              lumaWipe.progress > Q.of(1))) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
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
      'preview': 'source-rgba128-1',
      'opacity-linear709-v1-q16': ?opacityQ16,
      'static-transform2d-linear709-v1': ?transform2d,
      'static-raster-linear709-v1': ?rasterEffects,
      if (secondary != null && lumaWipe == null)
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
      final frame = SourcePreviewFrame(
        await _previewMedia!.previewAsync(
          file,
          time,
          opacityQ16: opacityQ16,
          transform2d: transform2d,
          rasterEffects: rasterEffects,
          secondary: rightRecipe,
          mixQ16: lumaWipe == null ? mixQ16 : 0,
          lumaWipe: lumaWipe?.toRecipe(),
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
    final sampled = await admitWorkbenchMediaForPictureSampling(current);
    // Foundation still preview is a user-visible timeline preview. Like the S1
    // compositor program frame, a video source of a different size is fitted
    // onto the sequence canvas (proportional fit + opaque-black pad).
    // adoptPreservedResources keeps its own TimelineVideoGraph refusal.
    final frame = await _previewTimelineDocument(
      sampled,
      time,
      trackLiveProject: true,
      assetDocument: sampled,
      allowSourceCanvasMismatch: true,
    );
    return _fitPreviewFrameToSequenceCanvas(frame, sampled);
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
      admitPictureSamplingDocument: admitWorkbenchMediaForPictureSampling,
    );
    final compositor = S1ProgramCompositor(
      canvasWidth: width,
      canvasHeight: height,
      nativeFrameSource: source,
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
    ProjectDocument document,
  ) {
    final canvas = document.toJson()['sequences'][0]['canvas'] as Map;
    final canvasW = canvas['width'] as int, canvasH = canvas['height'] as int;
    if (frame.width == canvasW && frame.height == canvasH) return frame;
    final fitted = fitProgramRgbaIntoOutput(
      sourceWidth: frame.width,
      sourceHeight: frame.height,
      sourceRgba: Uint8List.fromList(frame.rgba),
      outputWidth: canvasW,
      outputHeight: canvasH,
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
  Future<SourcePreviewFrame> previewTimelineDocumentAt(
    ProjectDocument document,
    Q time,
  ) async {
    _requireMedia();
    final sampled = await admitWorkbenchMediaForPictureSampling(document);
    final trackLive = document.hash == current.hash;
    return _previewTimelineDocument(
      sampled,
      time,
      trackLiveProject: trackLive,
      assetDocument: sampled,
      // Bound as S1NativeCpuFrameSource.previewDocumentAt (program-frame
      // sampling): video sources of a different size are fitted onto the
      // program canvas by the compositor after decode.
      allowSourceCanvasMismatch: true,
    );
  }

  Future<SourcePreviewFrame> _previewTimelineDocument(
    ProjectDocument document,
    Q time, {
    required bool trackLiveProject,
    ProjectDocument? assetDocument,
    bool allowSourceCanvasMismatch = false,
  }) async {
    _requireMedia();
    _requireTransformAdapter(document);
    final liveAtStart = current;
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
    );
    final point = graph.sampleFrame(time);
    if (point.isGap) {
      final rgba = List<int>.filled(
        graph.previewWidth * graph.previewHeight * 4,
        0,
      );
      for (var i = 3; i < rgba.length; i += 4) {
        rgba[i] = 255;
      }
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
    final result = await previewAssetSource(
      point.assetId!,
      point.sourceTime,
      assetDocument: assetDocument ?? document,
      opacityQ16: point.opacityQ16 == 65536 ? null : point.opacityQ16,
      transform2d: point.transform2d,
      rasterEffects: point.rasterEffects,
      secondary: point.secondary,
      mixQ16: point.mixQ16,
      lumaWipe: point.lumaWipe,
    );
    if (trackLiveProject && current.hash != liveAtStart.hash) {
      throw const StudioException('PREVIEW_PROJECT_CHANGED');
    }
    return result;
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
    if ((document.toJson()['transitions'] as List).isNotEmpty &&
        _media?.capabilities['linearDissolveV1'] != true) {
      throw const StudioException('DISSOLVE_ADAPTER_UNAVAILABLE');
    }
    if (hasLumaWipeEffects(document.toJson()) &&
        _media?.capabilities['lumaWipeCpuV1'] != true) {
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
            final facts = validateProxyResourceBytes(
              asset,
              proxy,
              resources[proxy['ptsMapBlobHash']]!,
              resources[proxy['blobHash']]!,
            );
            await _qualifyPreview(asset, proxy, facts, file, ownsLease: true);
            check();
          }
        }
        // Admission tests the actual enabled node against qualified originals;
        // a matching schema/capability flag alone is not render qualification.
        final definition = source.toJson();
        final qualifiedNodes = <String>{};
        for (final track in definition['sequences'][0]['tracks']) {
          if (track['kind'] != 'video') continue;
          for (final clip in track['items']) {
            if (clip['source'] == null || clip['enabled'] == false) continue;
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
          if (t['enabled'] != true) continue;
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
        final facts = validateProxyResourceBytes(
          a,
          p,
          await mf.readAsBytes(),
          await rf.readAsBytes(),
        );
        await _qualifyPreview(
          a,
          p,
          facts,
          await _blobs!.resolve(a['originalBlobHash']),
          ownsLease: true,
        );
      }
    }
    if (_closed) throw const StudioException('WORKSPACE_CLOSED');
    flushCheckpoint();
    _autosave?.dispose();
    _repository.create(fork);
    _repository.selectProject(fork.projectId);
    _cancelActiveGesture();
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
  Map<String, Map<String, dynamic>> _playbackAssets = const {};
  Map<String, dynamic> _playbackBlobs = const {};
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
    _playbackAssets = const {};
    _playbackBlobs = const {};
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
    final contributions = collectProgramAudioContributions(
      sequence: Map<String, dynamic>.from(sequence as Map),
      includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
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
    _playbackBlobs = {for (final b in d['blobs']) b['hash'] as String: b};
    _playbackAssets = {
      for (final a in d['assets'])
        a['id'] as String: Map<String, dynamic>.from(a as Map),
    };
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
        final track = contribution.track;
        final clip = contribution.clip;
        final timeMap = clip['timeMap'] as Map;
        if (timeMap['kind'] != 'linear') {
          throw const StudioException('RETIME_RENDER_NOT_IMPLEMENTED');
        }
        if (Q.fromJson(timeMap['rate']) <= Q.of(0)) {
          throw const StudioException('TIME_MAP_MISMATCH');
        }
        final asset = (d['assets'] as List).singleWhere(
          (a) => a['id'] == clip['source']['id'],
        );
        final file = await _blobs!.resolve(asset['originalBlobHash'] as String);
        check();
        final fact = await media.probeAsync(file);
        check();
        final start = sampleIndex(
              Q.fromJson(clip['timelineRange']['start']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            end = sampleIndex(
              Q.fromJson(clip['timelineRange']['start']) +
                  Q.fromJson(clip['timelineRange']['duration']),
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
            'decodeSampleCount': sampleIndex(
              Q.fromJson(clip['sourceRange']['duration']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'startSample': sampleIndex(
              origin + Q.fromJson(clip['sourceRange']['start']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'busId': (track['busId'] as String?) ?? sequence['masterBusId'],
            ...officialClipGainForAudioSegment(
              d,
              Map<String, dynamic>.from(clip),
            ),
          });
          continue;
        }
        final expected = Map<String, dynamic>.from(
          (asset['streams'] as List).singleWhere(
            (st) => st['id'] == clip['source']['streamId'],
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
          'decodeSampleCount': sampleIndex(
            Q.fromJson(clip['sourceRange']['duration']),
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'startSample': sampleIndex(
            origin + Q.fromJson(clip['sourceRange']['start']),
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'busId': track['busId'],
          ...officialClipGainForAudioSegment(
            d,
            Map<String, dynamic>.from(clip),
          ),
        });
      }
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
          _playbackAssets = const {};
          _playbackBlobs = const {};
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
        contentHash(s['backgroundRGBA']) != contentHash([0, 0, 0, 1])) {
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
    // (rate=1 keeps native actual-yuv420-before-encoder path).
    var hasConstantLinearNonUnitRate = false;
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
    // Pre-scan constant linear rate≠1 (same rule as the clip loop) so the
    // graph knows whether the native renderAsync branch can be taken.
    var prescanNonUnitRate = false;
    // Pre-scan video source size ≠ sequence canvas: native renderAsync keeps
    // source pixels; encodeS1 + S1 fit yields the program canvas. Non-empty
    // captureFrames without remap must take encodeS1 when sizes differ so
    // captures are fitted program frames (not TIMELINE_SCALING_UNSUPPORTED).
    var prescanSourceCanvasMismatch = false;
    final assetsById = {
      for (final a in d['assets'] as List)
        if (a is Map) a['id'] as String: a,
    };
    for (final track in s['tracks'] as List) {
      if (track is! Map || track['muted'] == true) continue;
      for (final clip in (track['items'] as List? ?? const [])) {
        if (clip is! Map || clip['source'] == null || clip['enabled'] == false) {
          continue;
        }
        final tm = clip['timeMap'];
        if (tm is Map && tm['kind'] == 'linear') {
          if (Q.fromJson(tm['rate']) != Q.of(1)) prescanNonUnitRate = true;
        }
        if (track['kind'] != 'video') continue;
        final source = clip['source'];
        if (source is! Map) continue;
        final asset = assetsById[source['id']];
        if (asset is! Map) continue;
        if (asset['kind'] == 'image') continue;
        final streams = asset['streams'];
        if (streams is! List) continue;
        final streamId = source['streamId'];
        Map? stream;
        for (final raw in streams) {
          if (raw is Map && raw['id'] == streamId) {
            stream = raw;
            break;
          }
        }
        if (stream == null) continue;
        if (stream['width'] != canvasW || stream['height'] != canvasH) {
          prescanSourceCanvasMismatch = true;
        }
      }
    }
    final exportUsesNativeRender =
        captureFrames.isNotEmpty &&
        !multiVideoTracks &&
        !prescanNonUnitRate &&
        !prescanSourceCanvasMismatch &&
        !postCompose.needsRemap;
    // Design 3.11 item 5: TimelineVideoGraph still refuses caption-bearing
    // docs. Strip captions only for this sampling/segment graph; encodeS1
    // redraws the same project captions via coverageForCaption.
    final hasProjectCaptions =
        (d['captions'] as List?)?.isNotEmpty ?? false;
    final TimelineVideoGraph? videoGraph = multiVideoTracks
        ? null
        : TimelineVideoGraph(
            sampled,
            allowSourceCanvasMismatch: !exportUsesNativeRender,
            ignoreCaptionsForSampling: hasProjectCaptions,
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
    final programAudioContributions = collectProgramAudioContributions(
      sequence: Map<String, dynamic>.from(s as Map),
      includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
    );
    final renderAudio = programAudioContributions.isNotEmpty;
    final embeddedClipIds = {
      for (final c in programAudioContributions)
        if (c.embeddedFromVideo) c.clipId,
    };
    final persistentAudioClipIds = {
      for (final c in programAudioContributions)
        if (!c.embeddedFromVideo) c.clipId,
    };
    final assets = {for (final a in d['assets'] as List) a['id']: a};
    final segments = <Map<String, dynamic>>[];
    final segmentsByClip = <String, Map<String, dynamic>>{};
    final audioSegments = <Map<String, dynamic>>[];
    final probed = <String, Map<String, dynamic>>{};
    for (final track in s['tracks']) {
      if (track['muted'] == true) continue;
      for (final clip in track['items']) {
        if (clip['source'] == null || clip['enabled'] == false) continue;
        final timeMap = clip['timeMap'] as Map;
        if (timeMap['kind'] != 'linear') {
          throw const StudioException('RETIME_RENDER_NOT_IMPLEMENTED');
        }
        final clipRate = Q.fromJson(timeMap['rate']);
        if (clipRate <= Q.of(0)) {
          throw const StudioException('TIME_MAP_MISMATCH');
        }
        if (clipRate != Q.of(1)) {
          hasConstantLinearNonUnitRate = true;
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
          if (multiVideoTracks) {
            // encodeS1 compositor stack samples stills; no encoder segment.
            continue;
          }
          final file = await _blobs!.resolve(a['originalBlobHash'] as String);
          checkCanceled();
          final fact = probed[a['originalBlobHash']] ??=
              await _media!.probeAsync(file);
          checkCanceled();
          final index = fact['videoIndex'] as int? ?? 0;
          if (index < 0) {
            throw const StudioException('VIDEO_STREAM_REQUIRED');
          }
          final segment = videoGraph!.encoderSegment(
            clip['id'] as String,
            originalPath: file.absolute.path,
            streamIndex: index,
            frameRate: fps,
          );
          segments.add(segment);
          segmentsByClip[clip['id'] as String] = segment;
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
        if (track['kind'] == 'audio' &&
            persistentAudioClipIds.contains(clip['id'])) {
          if (raw['type'] != 'audio') {
            throw const StudioException('AUDIO_STREAM_REQUIRED');
          }
          final start = sampleIndex(
                Q.fromJson(clip['timelineRange']['start']),
                48000,
                Rounding.tiesToEven,
              ).toInt(),
              end = sampleIndex(
                Q.fromJson(clip['timelineRange']['start']) +
                    Q.fromJson(clip['timelineRange']['duration']),
                48000,
                Rounding.tiesToEven,
              ).toInt();
          final origin =
              Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
              Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
          audioSegments.add({
            'path': file.absolute.path,
            'streamIndex': index,
            'destStart': start,
            'sampleCount': end - start,
            'decodeSampleCount': sampleIndex(
              Q.fromJson(clip['sourceRange']['duration']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'startSample': sampleIndex(
              origin + Q.fromJson(clip['sourceRange']['start']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'busId': track['busId'],
            ...officialClipGainForAudioSegment(
              d,
              Map<String, dynamic>.from(clip as Map),
            ),
          });
          continue;
        }
        if (embeddedClipIds.contains(clip['id'])) {
          final audios = (fact['streams'] as List)
              .where((v) => v['type'] == 'audio')
              .toList();
          if (audios.length > 1) {
            throw const StudioException('AUDIO_STREAM_SELECTION_REQUIRED');
          }
          final start = sampleIndex(
            Q.fromJson(clip['timelineRange']['start']),
            48000,
            Rounding.tiesToEven,
          ).toInt();
          final end = sampleIndex(
            Q.fromJson(clip['timelineRange']['start']) +
                Q.fromJson(clip['timelineRange']['duration']),
            48000,
            Rounding.tiesToEven,
          ).toInt();
          final origin = Q(
            BigInt.parse(raw['startPTS'] as String) *
                BigInt.from(raw['timeBase']['n'] as int),
            BigInt.from(raw['timeBase']['d'] as int),
          );
          audioSegments.add({
            'path': file.absolute.path,
            'streamIndex': audios.isEmpty ? null : audios.single['index'],
            'destStart': start,
            'sampleCount': end - start,
            'decodeSampleCount': sampleIndex(
              Q.fromJson(clip['sourceRange']['duration']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'startSample': sampleIndex(
              origin + Q.fromJson(clip['sourceRange']['start']),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'busId': (track['busId'] as String?) ?? s['masterBusId'],
            // Embedded video audio: officialClipGain is usually unity unless
            // the clip carries a gain effect; still go through the same helper.
            ...officialClipGainForAudioSegment(
              d,
              Map<String, dynamic>.from(clip as Map),
            ),
          });
        }
        if (!multiVideoTracks) {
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
      // Native renderAsync always encodes once to MP4 (captureFrames ≤ 4) and
      // cannot hand off a full uncompressed program-frame sequence. Empty
      // captureFrames → encodeS1 (size/fps on uncompressed frames). Non-empty
      // captureFrames + needsRemap → also encodeS1, pulling requested frames
      // from the uncompressed sequence (no second video encode). Multi-track
      // (any captureFrames) → encodeS1 stack; native remux cannot stack tracks.
      // Constant linear rate≠1 + non-empty captureFrames (no remap) → encodeS1
      // because native target_ticks does not multiply clip rate. Source size ≠
      // canvas + non-empty captureFrames (no remap) → encodeS1 so captures are
      // fitted program-canvas RGBA. rate=1 single-track matching size without
      // remap keeps native actual-yuv420-before-encoder (existing opacity tests).
      // Design 3.11 item 5: non-empty captions must take encodeS1 so the same
      // program compositor draws glyphs; native remux cannot burn captions.
      final simpleS1UncompressedEncode =
          captureFrames.isEmpty ||
          postCompose.needsRemap ||
          multiVideoTracks ||
          hasConstantLinearNonUnitRate ||
          prescanSourceCanvasMismatch ||
          hasProjectCaptions;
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
            admitPictureSamplingDocument: admitWorkbenchMediaForPictureSampling,
          ).call,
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
            captionEntries: captionEntriesFromProjectJson(d),
            captionFonts: [
              for (final f in (d['captionFonts'] as List? ?? const []))
                f.toString(),
            ],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
            fixedProjectJson: Map<String, dynamic>.from(d),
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
      cancelPreviewProxyBuild();
      for (final proxy in _frameProxies.values) {
        proxy.dispose();
      }
      _frameProxies.clear();
      cancelSourcePreview();
      _previewMedia?.close();
      _previewMedia = null;
      sourcePreviewCache.clear();
      _media?.close();
      _repository.close();
    }
  }
}
