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


/// Measured RGBA difference at one delivery frame (Task 13).
///
/// Records encoder quantization / decode gap. Not a pass/fail product gate —
/// callers must report the numbers and must not claim preview/export consistency.
final class DeliveryFramePixelDiff {
  const DeliveryFramePixelDiff({
    required this.deliveryFrameIndex,
    required this.width,
    required this.height,
    required this.byteCount,
    required this.maxChannelDelta,
    required this.differingPixelCount,
    required this.maxChannelDeltaR,
    required this.maxChannelDeltaG,
    required this.maxChannelDeltaB,
    required this.maxChannelDeltaA,
    required this.differingPixelCountR,
    required this.differingPixelCountG,
    required this.differingPixelCountB,
    required this.differingPixelCountA,
  });

  final int deliveryFrameIndex;
  final int width;
  final int height;
  final int byteCount;
  final int maxChannelDelta;
  final int differingPixelCount;
  final int maxChannelDeltaR;
  final int maxChannelDeltaG;
  final int maxChannelDeltaB;
  final int maxChannelDeltaA;
  final int differingPixelCountR;
  final int differingPixelCountG;
  final int differingPixelCountB;
  final int differingPixelCountA;

  bool get identical => maxChannelDelta == 0 && differingPixelCount == 0;

  Map<String, Object?> toJson() => {
        'deliveryFrameIndex': deliveryFrameIndex,
        'width': width,
        'height': height,
        'byteCount': byteCount,
        'maxChannelDelta': maxChannelDelta,
        'differingPixelCount': differingPixelCount,
        'maxChannelDeltaR': maxChannelDeltaR,
        'maxChannelDeltaG': maxChannelDeltaG,
        'maxChannelDeltaB': maxChannelDeltaB,
        'maxChannelDeltaA': maxChannelDeltaA,
        'differingPixelCountR': differingPixelCountR,
        'differingPixelCountG': differingPixelCountG,
        'differingPixelCountB': differingPixelCountB,
        'differingPixelCountA': differingPixelCountA,
        'identical': identical,
      };
}

/// Compare preview program-frame RGBA to an export/decode sample and record
/// measured channel deltas. Size mismatch throws; index mismatch throws.
DeliveryFramePixelDiff measureDeliveryFramePixelDiff({
  required ProgramFramePixels preview,
  required ProgramFramePixels exportSample,
}) {
  if (preview.frame.deliveryFrameIndex !=
      exportSample.frame.deliveryFrameIndex) {
    throw const StudioException('TASK13_DELIVERY_FRAME_INDEX_MISMATCH');
  }
  if (preview.width != exportSample.width ||
      preview.height != exportSample.height ||
      preview.rgba.length != exportSample.rgba.length) {
    throw const StudioException('TASK13_DELIVERY_FRAME_SIZE_MISMATCH');
  }
  final a = preview.rgba;
  final b = exportSample.rgba;
  var maxDelta = 0;
  var differingPixels = 0;
  var maxR = 0, maxG = 0, maxB = 0, maxA = 0;
  var diffR = 0, diffG = 0, diffB = 0, diffA = 0;
  for (var i = 0; i < a.length; i += 4) {
    final dr = (a[i] - b[i]).abs();
    final dg = (a[i + 1] - b[i + 1]).abs();
    final db = (a[i + 2] - b[i + 2]).abs();
    final da = (a[i + 3] - b[i + 3]).abs();
    if (dr > maxR) maxR = dr;
    if (dg > maxG) maxG = dg;
    if (db > maxB) maxB = db;
    if (da > maxA) maxA = da;
    if (dr != 0) diffR++;
    if (dg != 0) diffG++;
    if (db != 0) diffB++;
    if (da != 0) diffA++;
    final pixelMax = [dr, dg, db, da].reduce((x, y) => x > y ? x : y);
    if (pixelMax > maxDelta) maxDelta = pixelMax;
    if (dr != 0 || dg != 0 || db != 0 || da != 0) differingPixels++;
  }
  return DeliveryFramePixelDiff(
    deliveryFrameIndex: preview.frame.deliveryFrameIndex,
    width: preview.width,
    height: preview.height,
    byteCount: a.length,
    maxChannelDelta: maxDelta,
    differingPixelCount: differingPixels,
    maxChannelDeltaR: maxR,
    maxChannelDeltaG: maxG,
    maxChannelDeltaB: maxB,
    maxChannelDeltaA: maxA,
    differingPixelCountR: diffR,
    differingPixelCountG: diffG,
    differingPixelCountB: diffB,
    differingPixelCountA: diffA,
  );
}
