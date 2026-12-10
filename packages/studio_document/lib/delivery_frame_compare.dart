import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'program_frame_pixels.dart';

/// Compare two program-frame buffers at the same delivery frame index.
///
/// Used by Task 13. A match here is not product preview/export consistency —
/// callers must still prove both sides came from the same compositor export.
bool sameDeliveryFramePixels({
  required ProgramFramePixels preview,
  required ProgramFramePixels exportSample,
}) {
  if (preview.frame.deliveryFrameIndex !=
      exportSample.frame.deliveryFrameIndex) {
    throw const StudioException('TASK13_DELIVERY_FRAME_INDEX_MISMATCH');
  }
  if (preview.width != exportSample.width ||
      preview.height != exportSample.height) {
    return false;
  }
  final a = preview.rgba;
  final b = exportSample.rgba;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Byte-identical RGBA equality helper for tests.
bool rgbaBytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
