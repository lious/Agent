import 'manifest.dart';
import 'installer.dart';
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
}
