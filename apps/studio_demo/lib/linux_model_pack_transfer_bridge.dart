/// Desktop-only official pack transfer bridge over the shared
/// studio_model_install store / staging / uninstall pipeline.
/// This library imports dart:io and must never be imported by
/// apps/studio_web. Tests must use Directory.systemTemp.createTempSync
/// and must never delete /workspace/studio-model-packs.
library;

import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_model_install/studio_model_install.dart';

final class LinuxModelPackTransferBridge
    implements ModelPackTransferDelegate {
  LinuxModelPackTransferBridge({
    Directory? packRoot,
    ModelPackStore? store,
    ModelPackTransport? transport,
    Map<String, OfficialModelPackPin>? officialPins,
    this.chunkSize = officialInstallChunkSize,
    int? availableBytesOverride,
  }) : packRoot = packRoot ?? Directory(defaultStudioModelPackRoot),
       officialPins = officialPins ?? officialStudioPackPins,
       store =
           store ??
           FilesystemModelPackStore(
             packRoot ?? Directory(defaultStudioModelPackRoot),
             availableBytesOverride: availableBytesOverride,
           ),
       transport = transport ?? HttpRangeModelPackTransport(),
       _ownsTransport = transport == null {
    if (chunkSize <= 0) {
      throw const StudioException('INVALID_ID', 'chunkSize');
    }
  }

  final Directory packRoot;
  final ModelPackStore store;
  final ModelPackTransport transport;
  final Map<String, OfficialModelPackPin> officialPins;
  final int chunkSize;
  final bool _ownsTransport;
  String? _stopReason;

  void close() {
    if (_ownsTransport && transport is HttpRangeModelPackTransport) {
      (transport as HttpRangeModelPackTransport).close();
    }
  }

  OfficialModelPackPin? _pin(String packId) => officialPins[packId];

  @override
  Future<int> probeAvailableDiskBytes() async => store.availableBytes;

  @override
  int totalBytes(String packId) => _pin(packId)?.sizeBytes ?? 0;

  @override
  int stagedBytes(String packId) {
    final pin = _pin(packId);
    if (pin == null) return 0;
    if (store.hasInstalled(packId) &&
        store.installedVersion(packId) == pin.version) {
      return pin.sizeBytes;
    }
    if (pin.isSnapshot) {
      var sum = 0;
      for (final artifact in pin.artifacts) {
        sum += store.stagingLength(
          pin.packId,
          pin.version,
          relativePath: artifact.relativePath,
        );
      }
      return sum;
    }
    return store.stagingLength(pin.packId, pin.version);
  }

  @override
  Future<void> installOrResume({
    required String packId,
    required void Function(ModelPackTransferProgress progress) onProgress,
    required Future<void> cancelled,
    required Future<void> paused,
  }) async {
    if (packId == officialV017StableAudioOpenSmallRepo.repoId ||
        packId == v017CatalogId) {
      throw const StudioException(gatedTokenRequired, 'v017-ungated');
    }
    final pin = _pin(packId);
    if (pin == null) {
      throw StudioException('INVALID_ID', packId);
    }
    _stopReason = null;
    void report(ModelPackTransferPhase phase) {
      onProgress(
        ModelPackTransferProgress(
          packId: packId,
          phase: phase,
          downloadedBytes: stagedBytes(packId),
          totalBytes: pin.sizeBytes,
          resumedFromBytes: stagedBytes(packId),
        ),
      );
    }

    cancelled.then((_) => _stopReason ??= 'cancel');
    paused.then((_) => _stopReason ??= 'pause');
    report(ModelPackTransferPhase.downloading);
    final resumedFrom = stagedBytes(packId);
    final reporting = _CancellableProgressTransport(
      inner: transport,
      shouldStop: () => _stopReason,
      onSlice: (_) {
        onProgress(
          ModelPackTransferProgress(
            packId: packId,
            phase: ModelPackTransferPhase.downloading,
            downloadedBytes: stagedBytes(packId),
            totalBytes: pin.sizeBytes,
            resumedFromBytes: resumedFrom,
          ),
        );
      },
    );
    final installer = ModelPackInstaller(
      store: store,
      transport: reporting,
      trustedSignatures: const {},
      officialPins: officialPins,
      chunkSize: chunkSize,
    );
    try {
      if (pin.isSnapshot) {
        await installer.downloadAndInstallSnapshot(pin);
      } else {
        await installer.downloadAndInstall(
          payloadUrl: pin.payloadUrl,
          manifest: pin.toManifest(),
        );
      }
      onProgress(
        ModelPackTransferProgress(
          packId: packId,
          phase: ModelPackTransferPhase.verifying,
          downloadedBytes: pin.sizeBytes,
          totalBytes: pin.sizeBytes,
          resumedFromBytes: resumedFrom,
        ),
      );
    } on StudioException catch (error) {
      if (error.code == modelPackTransferInterrupted && _stopReason != null) {
        onProgress(
          ModelPackTransferProgress(
            packId: packId,
            phase: ModelPackTransferPhase.paused,
            downloadedBytes: stagedBytes(packId),
            totalBytes: pin.sizeBytes,
            resumedFromBytes: resumedFrom,
            message: 'Staging remains resumable.',
          ),
        );
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> cancelTransfer(String packId) async {
    _stopReason ??= 'cancel';
  }

  @override
  Future<int> uninstallPack(String packId) async {
    final pin = _pin(packId);
    final reclaimed = _installedBytes(packId, pin);
    final installer = ModelPackInstaller(
      store: store,
      transport: transport,
      trustedSignatures: const {},
      officialPins: officialPins,
      chunkSize: chunkSize,
    );
    installer.uninstall(packId);
    return reclaimed;
  }

  int _installedBytes(String packId, OfficialModelPackPin? pin) {
    if (store is FilesystemModelPackStore) {
      final dir = Directory(
        '${(store as FilesystemModelPackStore).root.path}/$packId',
      );
      final size = _directoryBytes(dir);
      if (size > 0) return size;
    }
    final bytes = store.installedBytes(packId);
    if (bytes != null && bytes.isNotEmpty) return bytes.length;
    return pin?.sizeBytes ?? 0;
  }

  int _directoryBytes(Directory dir) {
    if (!dir.existsSync()) return 0;
    var total = 0;
    for (final entity in dir.listSync(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += entity.lengthSync();
      }
    }
    return total;
  }
}

final class _CancellableProgressTransport implements ModelPackTransport {
  _CancellableProgressTransport({
    required this.inner,
    required this.shouldStop,
    required this.onSlice,
  });

  final ModelPackTransport inner;
  final String? Function() shouldStop;
  final void Function(TransportSlice slice) onSlice;

  @override
  Future<TransportSlice> fetch(
    Uri url, {
    required int start,
    required int endInclusive,
  }) async {
    final reason = shouldStop();
    if (reason != null) {
      throw StudioException(modelPackTransferInterrupted, reason);
    }
    final slice = await inner.fetch(
      url,
      start: start,
      endInclusive: endInclusive,
    );
    onSlice(slice);
    final after = shouldStop();
    if (after != null) {
      throw StudioException(modelPackTransferInterrupted, after);
    }
    return slice;
  }
}
