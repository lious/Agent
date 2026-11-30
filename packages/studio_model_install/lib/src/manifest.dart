import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

final _sha = RegExp(r'^[a-f0-9]{64}$');

void requireSha256Hex(String value, [String path = 'digest']) {
  if (!_sha.hasMatch(value)) throw StudioException('INVALID_ID', path);
}

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// Closed signed install manifest. This is not a production publisher root.
final class ModelInstallManifest {
  ModelInstallManifest({
    required this.packId,
    required this.version,
    required this.digestSha256,
    required this.signatureSha256,
    required this.sizeBytes,
  }) {
    requireId(packId);
    requireId(version);
    requireSha256Hex(digestSha256, 'digestSha256');
    requireSha256Hex(signatureSha256, 'signatureSha256');
    if (sizeBytes <= 0) {
      throw const StudioException('INVALID_ID', 'sizeBytes');
    }
  }

  final String packId, version, digestSha256, signatureSha256;
  final int sizeBytes;
}
