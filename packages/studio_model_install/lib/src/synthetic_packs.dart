import 'manifest.dart';
import 'installer.dart';
import 'lifecycle.dart';
import 'memory.dart';
import 'store.dart';
import 'transport.dart';

/// DEV synthetic fixture installer used by official interface tests.
/// This is not a production weight download and not a publisher root.
final class SyntheticModelPacks {
  static const trustedSignature =
      '1111111111111111111111111111111111111111111111111111111111111111';

  static List<int> payloadFor(String packId) =>
      List<int>.unmodifiable(List<int>.generate(16, (i) => i + packId.length));

  static Uri urlFor(String packId) =>
      Uri.parse('http://127.0.0.1/synthetic/${Uri.encodeComponent(packId)}');

  static Future<ModelPackInstaller> install(Iterable<String> packIds) async {
    final ids = packIds.toList();
    final payloads = {for (final id in ids) urlFor(id): payloadFor(id)};
    final installer = ModelPackInstaller(
      store: MemoryModelPackStore(),
      transport: RoutedModelPackTransport(payloads),
      trustedSignatures: {for (final id in ids) id: trustedSignature},
      chunkSize: 4,
    );
    for (final id in ids) {
      final bytes = payloadFor(id);
      await installer.downloadAndInstall(
        payloadUrl: urlFor(id),
        manifest: ModelInstallManifest(
          packId: id,
          version: '1.0.0',
          digestSha256: sha256Hex(bytes),
          signatureSha256: trustedSignature,
          sizeBytes: bytes.length,
        ),
      );
    }
    return installer;
  }

  /// Installs the fixtures and marks each pack ready. This is not a
  /// real weight mapping and not a production inference runtime.
  static Future<SyntheticReadyPacks> installAndReady(
    Iterable<String> packIds, {
    int memoryBudgetBytes = 1048576,
  }) async {
    final installer = await install(packIds);
    final lifecycle = ModelPackLifecycle(
      installer: installer,
      memoryBudgetBytes: memoryBudgetBytes,
    );
    for (final id in packIds) {
      lifecycle.load(
        id,
        ModelMemoryAccount(
          weightsBytes: 16,
          kvBytes: 0,
          tempBufferBytes: 0,
          mediaPanelBytes: 0,
          fileSizeBytes: 16,
        ),
      );
      lifecycle.markReady(id);
    }
    return SyntheticReadyPacks(installer, lifecycle);
  }
}

/// DEV fixture that is installed and marked ready.
final class SyntheticReadyPacks {
  const SyntheticReadyPacks(this.installer, this.lifecycle);

  final ModelPackInstaller installer;
  final ModelPackLifecycle lifecycle;
}
