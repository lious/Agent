import 'dart:io';

import 'filesystem_store.dart';
import 'http_transport.dart';
import 'installer.dart';
import 'official_pins.dart';

/// Default sliced size for official HTTP installs. Tests may use a
/// smaller [chunkSize].
const officialInstallChunkSize = 8 << 20;

/// Installs a pinned official pack through the shared generic module.
/// The pack root must live outside the git work tree. This is not a
/// real inference runtime and does not mint a Studio grant or signature.
Future<ModelInstallRecord> installOfficialPack({
  required OfficialModelPackPin pin,
  Directory? packRoot,
  int chunkSize = officialInstallChunkSize,
  int? availableBytesOverride,
  HttpClient? client,
  HttpRangeModelPackTransport? transport,
}) async {
  final root = packRoot ?? Directory(defaultStudioModelPackRoot);
  final store = FilesystemModelPackStore(
    root,
    availableBytesOverride: availableBytesOverride,
  );
  final ownedTransport =
      transport ?? HttpRangeModelPackTransport(client: client);
  try {
    final installer = ModelPackInstaller(
      store: store,
      transport: ownedTransport,
      trustedSignatures: const {},
      officialPins: officialStudioPackPins,
      chunkSize: chunkSize,
    );
    if (pin.isSnapshot) {
      return await installer.downloadAndInstallSnapshot(pin);
    }
    return await installer.downloadAndInstall(
      payloadUrl: pin.payloadUrl,
      manifest: pin.toManifest(),
    );
  } finally {
    if (transport == null) {
      ownedTransport.close();
    }
  }
}
