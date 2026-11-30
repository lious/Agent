import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'license.dart';
import 'manifest.dart';
import 'store.dart';
import 'official_pins.dart';
import 'transport.dart';

final class ModelInstallRecord {
  ModelInstallRecord({
    required this.packId,
    required this.version,
    required this.digestSha256,
    required this.state,
    this.licenseStatus = 'missing',
    List<String> warnings = const [],
    this.grantRef,
    this.artifactPath,
  }) : warnings = List<String>.unmodifiable(warnings);

  final String packId, version, digestSha256, state, licenseStatus;
  final List<String> warnings;
  final String? grantRef;
  final String? artifactPath;
  bool get installed => state == 'installed';
}

/// Shared generic s10 model-management module: download and update use
/// one staging / sliced-resume / verify / installed pipeline. Feature
/// code reuses this module and must not invent a per-feature downloader.
/// DEV installs use a trusted-signature map, which is not a production
/// publisher root. Official production packs verify a pinned upstream
/// digest plus recorded license evidence. This is not a real inference
/// runtime.
final class ModelPackInstaller {
  ModelPackInstaller({
    required this.store,
    required this.transport,
    required this.trustedSignatures,
    this.officialPins = const {},
    this.chunkSize = 65536,
    this.blockManualEdit = false,
  }) {
    if (chunkSize <= 0) {
      throw const StudioException('INVALID_ID', 'chunkSize');
    }
  }

  final ModelPackStore store;
  final ModelPackTransport transport;
  final Map<String, String> trustedSignatures;
  final Map<String, OfficialModelPackPin> officialPins;
  final int chunkSize;

  /// If true, [assertManualEditAllowed] refuses. Default is false:
  /// a missing model must not block manual editing (ADR 0237).
  final bool blockManualEdit;

  bool get paidCloudAutoPromoted => false;

  List<String> recoveryOptions() =>
      List<String>.unmodifiable(localRecoveryOptions);

  bool isInstalled(String packId) => store.hasInstalled(packId);

  String? installedVersion(String packId) => store.installedVersion(packId);

  /// Filesystem path of an installed payload, or null if missing.
  String? installedPath(String packId, {String? version}) =>
      store.installedPath(packId, version: version);

  /// Pack ids from [required] that are not yet installed, in declaration
  /// order. Incomplete staging or an isolated failed pack is missing.
  List<String> missingPackIds(Iterable<String> required) => [
    for (final id in required)
      if (!isInstalled(id)) id,
  ];

  void requireInstalled(String packId) => requireInstalledAll([packId]);

  void requireInstalledAll(Iterable<String> required) {
    final missing = missingPackIds(required);
    if (missing.isNotEmpty) {
      throw StudioException(modelNotInstalled, missing.join(','));
    }
  }

  /// Manual editing stays available while a model is missing.
  void assertManualEditAllowed() {
    if (blockManualEdit) {
      throw const StudioException(modelMissingBlocksManualEdit, 'manualEdit');
    }
  }

  /// s8u: missing models offer local retry/change-params/supplement,
  /// never an automatic paid cloud job.
  void refusePaidCloudAutoPromote() {
    throw const StudioException(paidCloudAutoPromoteForbidden, 'cloud');
  }

  /// Removes an installed pack or one of its versions. Does not invent a
  /// second downloader. A missing install is [modelNotInstalled].
  void uninstall(String packId, {String? version}) {
    requireId(packId);
    if (version != null) requireId(version);
    if (version == null) {
      if (!isInstalled(packId) && store.installedVersions(packId).isEmpty) {
        throw StudioException(modelNotInstalled, packId);
      }
      store.uninstall(packId);
      return;
    }
    if (!store.installedVersions(packId).contains(version)) {
      throw StudioException(modelNotInstalled, packId);
    }
    store.uninstall(packId, version: version);
  }

  Future<ModelInstallRecord> downloadAndInstall({
    required Uri payloadUrl,
    required ModelInstallManifest manifest,
  }) async {
    final previous = store.installedVersion(manifest.packId);
    final previousBytes = previous == null
        ? null
        : store.installedBytes(manifest.packId, version: previous);

    try {
      _checkSignature(manifest, payloadUrl);
      refuseUntrustedModelPackFormat(manifest);
      final bytes = await _downloadToStaging(payloadUrl, manifest);
      _verify(manifest, bytes);
      final license = assessModelPackLicense(manifest.licenseEvidence);
      final pin = officialPins[manifest.packId];
      final filename =
          pin != null &&
              pin.version == manifest.version &&
              pin.digestSha256 == manifest.digestSha256
          ? pin.filename
          : null;
      store.install(manifest.packId, manifest.version, bytes, {
        'packId': manifest.packId,
        'version': manifest.version,
        'digestSha256': manifest.digestSha256,
        'signatureSha256': manifest.signatureSha256,
        'sizeBytes': manifest.sizeBytes,
        'licenseStatus': license.status,
        'warnings': license.warnings,
        'grantRef': license.grantRef,
        'verifyKind': manifest.verifyKind.name,
        'filename': ?filename,
        'payloadUrl': payloadUrl.toString(),
      });
      return ModelInstallRecord(
        packId: manifest.packId,
        version: manifest.version,
        digestSha256: manifest.digestSha256,
        state: 'installed',
        licenseStatus: license.status,
        warnings: license.warnings,
        grantRef: license.grantRef,
        artifactPath: store.installedPath(
          manifest.packId,
          version: manifest.version,
        ),
      );
    } on StudioException catch (error) {
      // Transfer interruptions leave staging + progress so a later
      // call can resume from the last complete chunk. Verify and disk
      // failures isolate the bad pack and keep any previous version.
      if (error.code != modelPackTransferInterrupted) {
        store.isolateStaging(manifest.packId, manifest.version, error.code);
        if (previous != null &&
            previousBytes != null &&
            !store.hasInstalled(manifest.packId)) {
          store.install(manifest.packId, previous, previousBytes, {
            'packId': manifest.packId,
            'version': previous,
          });
        }
      }
      rethrow;
    }
  }

  /// Same generic pipeline as [downloadAndInstall] for a new version of
  /// an already-installed pack. The previous version stays current until
  /// the new payload verifies. A pack that is not yet installed is
  /// [modelNotInstalled], not a silent first install.
  Future<ModelInstallRecord> update({
    required Uri payloadUrl,
    required ModelInstallManifest manifest,
  }) async {
    if (!isInstalled(manifest.packId)) {
      throw StudioException(modelNotInstalled, manifest.packId);
    }
    return downloadAndInstall(payloadUrl: payloadUrl, manifest: manifest);
  }

  void _checkSignature(ModelInstallManifest manifest, Uri payloadUrl) {
    if (manifest.verifyKind == ModelPackVerifyKind.upstreamDigest) {
      final pin = officialPins[manifest.packId];
      if (pin == null ||
          pin.version != manifest.version ||
          pin.digestSha256 != manifest.digestSha256 ||
          pin.sizeBytes != manifest.sizeBytes ||
          pin.payloadUrl != payloadUrl) {
        throw const StudioException(modelPackBadSignature, 'upstreamPin');
      }
      return;
    }
    final trusted = trustedSignatures[manifest.packId];
    if (trusted == null || trusted != manifest.signatureSha256) {
      throw StudioException(modelPackBadSignature, 'signature');
    }
  }

  void _verify(ModelInstallManifest manifest, List<int> bytes) {
    if (bytes.length != manifest.sizeBytes ||
        sha256Hex(bytes) != manifest.digestSha256) {
      throw StudioException(modelPackBadSignature, 'digest');
    }
  }

  Future<List<int>> _downloadToStaging(
    Uri payloadUrl,
    ModelInstallManifest manifest,
  ) async {
    final packId = manifest.packId;
    final version = manifest.version;
    var offset = store.stagingLength(packId, version);
    final progress = store.readProgress(packId, version);
    if (progress != null) {
      if (progress['digestSha256'] != manifest.digestSha256 ||
          progress['signatureSha256'] != (manifest.signatureSha256 ?? '') ||
          progress['sizeBytes'] != manifest.sizeBytes ||
          progress['verifyKind'] != manifest.verifyKind.name) {
        store.isolateStaging(packId, version, 'staleProgress');
        offset = 0;
      }
    }
    if (store.availableBytes < manifest.sizeBytes - offset) {
      throw StudioException(modelPackDiskInsufficient, packId);
    }
    while (offset < manifest.sizeBytes) {
      if (store.availableBytes < manifest.sizeBytes - offset) {
        throw StudioException(modelPackDiskInsufficient, packId);
      }
      final end = offset + chunkSize - 1;
      final slice = await transport.fetch(
        payloadUrl,
        start: offset,
        endInclusive: end >= manifest.sizeBytes ? manifest.sizeBytes - 1 : end,
      );
      if (slice.start != offset) {
        throw const StudioException(modelPackTransferInterrupted, 'range');
      }
      store.appendStaging(packId, version, slice.bytes);
      offset += slice.bytes.length;
      store.writeProgress(packId, version, {
        'offset': offset,
        'sizeBytes': manifest.sizeBytes,
        'digestSha256': manifest.digestSha256,
        'signatureSha256': manifest.signatureSha256 ?? '',
        'verifyKind': manifest.verifyKind.name,
      });
    }
    final bytes = store.stagingBytes(packId, version);
    if (bytes == null) {
      throw StudioException(modelPackBadSignature, 'staging');
    }
    return bytes;
  }
}

/// Ready-state query used by a model-dependent feature. Implemented by
/// the pointer lifecycle in the same generic module.
abstract class ModelReadyGate {
  List<String> notReadyPackIds(Iterable<String> required);
  void requireReadyAll(Iterable<String> required);
}

/// Model-dependent feature entrypoint. The concrete feature may be used
/// only when every required pack is installed, and, if ready is required,
/// only when every ready-required pack is in ready. This is not a real
/// inference runtime and has no private downloader or loader.
final class ModelDependentFeature {
  ModelDependentFeature(
    this.installer, {
    required List<String> requiredPackIds,
    this.lifecycle,
    List<String>? requiredReadyPackIds,
  }) : requiredPackIds = List<String>.unmodifiable(requiredPackIds),
       requiredReadyPackIds = List<String>.unmodifiable(
         requiredReadyPackIds ?? const <String>[],
       ) {
    if (this.requiredPackIds.isEmpty) {
      throw const StudioException('INVALID_ID', 'requiredPackIds');
    }
    for (final id in this.requiredPackIds) {
      requireId(id);
    }
    for (final id in this.requiredReadyPackIds) {
      requireId(id);
    }
    if (this.requiredReadyPackIds.isNotEmpty && lifecycle == null) {
      throw const StudioException('INVALID_ID', 'lifecycle');
    }
  }

  final ModelPackInstaller installer;
  final ModelReadyGate? lifecycle;
  final List<String> requiredPackIds;
  final List<String> requiredReadyPackIds;

  List<String> get missingPackIds => installer.missingPackIds(requiredPackIds);

  List<String> get notReadyPackIds {
    final gate = lifecycle;
    if (gate == null) return const [];
    return gate.notReadyPackIds(requiredReadyPackIds);
  }

  /// Refuses with [modelNotInstalled] or a ready-gate error naming the
  /// missing requirement, in declaration order. Does not run a partial
  /// set or substitute another installed or ready pack.
  void use() {
    installer.requireInstalledAll(requiredPackIds);
    if (requiredReadyPackIds.isNotEmpty) {
      lifecycle!.requireReadyAll(requiredReadyPackIds);
    }
  }

  bool get manualEditAllowed {
    installer.assertManualEditAllowed();
    return true;
  }

  List<String> get recoveryOptions => installer.recoveryOptions();

  bool get paidCloudAutoPromoted => installer.paidCloudAutoPromoted;
}

/// Treat a missing shared module as no pack installed.
void requireInstalledPack(ModelPackInstaller? installer, String packId) {
  requireInstalledPacks(installer, [packId]);
}

void requireInstalledPacks(
  ModelPackInstaller? installer,
  Iterable<String> packIds,
) {
  if (installer == null) {
    throw StudioException(modelNotInstalled, packIds.join(','));
  }
  installer.requireInstalledAll(packIds);
}

/// Treat a missing ready gate as no pack ready.
void requireReadyPack(ModelReadyGate? lifecycle, String packId) {
  requireReadyPacks(lifecycle, [packId]);
}

void requireReadyPacks(ModelReadyGate? lifecycle, Iterable<String> packIds) {
  if (lifecycle == null) {
    throw StudioException(modelPackNotReady, packIds.join(','));
  }
  lifecycle.requireReadyAll(packIds);
}
