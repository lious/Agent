import 'package:studio_contracts/studio_contracts.dart';

/// Declared memory account for a model pointer. Peak RAM is the sum of
/// weights, KV, temporary buffers, and the media panel. [fileSizeBytes]
/// is recorded only for contrast and must not be used as peak RAM.
final class ModelMemoryAccount {
  ModelMemoryAccount({
    required this.weightsBytes,
    required this.kvBytes,
    required this.tempBufferBytes,
    required this.mediaPanelBytes,
    required this.fileSizeBytes,
  }) {
    for (final entry in {
      'weightsBytes': weightsBytes,
      'kvBytes': kvBytes,
      'tempBufferBytes': tempBufferBytes,
      'mediaPanelBytes': mediaPanelBytes,
      'fileSizeBytes': fileSizeBytes,
    }.entries) {
      if (entry.value < 0) {
        throw StudioException('INVALID_ID', entry.key);
      }
    }
  }

  final int weightsBytes;
  final int kvBytes;
  final int tempBufferBytes;
  final int mediaPanelBytes;
  final int fileSizeBytes;

  /// Official peak RAM: four budget components, never file size.
  int get peakRamBytes =>
      weightsBytes + kvBytes + tempBufferBytes + mediaPanelBytes;
}
