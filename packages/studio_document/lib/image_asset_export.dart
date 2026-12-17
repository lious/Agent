import 'package:studio_contracts/studio_contracts.dart';

/// Whether an Asset map is a still image Asset clip source for export.
bool exportAssetIsStillImage(Map asset) => asset['kind'] == 'image';

/// Admit image Asset export source: streamId must be null (I-008 / s4).
void admitImageAssetExportSource(Map asset, Map clipSource) {
  if (!exportAssetIsStillImage(asset)) {
    throw const StudioException('STILL_IMAGE_KIND_REQUIRED');
  }
  if (clipSource['streamId'] != null) {
    throw const StudioException('SOURCE_STREAM_MISMATCH');
  }
}
