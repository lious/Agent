import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// PEC G18: True iff [point] is a directional wipe transition sample
/// (has a secondary leg and carries a [WipeTransitionSample]).
bool isWipeTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.wipe != null;

/// PEC G18 §4.1: wipe progress as double.
double wipeSampleProgressAsDouble(WipeTransitionSample wipe) =>
    wipe.progress.n.toDouble() / wipe.progress.d.toDouble();

/// PEC G18 §2.3 step 3: hard-edge per-pixel selection identical to native
/// render_wipe_frame (studio_media.cpp). Callers handle boundary == 0 and
/// boundary == extent before calling.
bool wipeUsesIncomingPixel({
  required int x,
  required int y,
  required int width,
  required int height,
  required int boundary,
  required String direction,
}) {
  switch (direction) {
    case 'left':
      return x < boundary;
    case 'right':
      return x >= width - boundary;
    case 'up':
      return y < boundary;
    case 'down':
      return y >= height - boundary;
  }
  throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
}

/// PEC G18 §2.3: hard-edge directional wipe of two straight-encoded RGB +
/// 8-bit geometric coverage alpha buffers. Each output pixel is copied byte
/// for byte from the selected leg; the incoming leg coverage is attenuated by
/// the right clip opacity. Fail-closed on invalid size / progress / direction.
Uint8List composeWipeCoverageLayer({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required double progress,
  required String direction,
  required int rightOpacityQ16,
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final expectedBytes = width * height * 4;
  if (left.length != expectedBytes || right.length != expectedBytes) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (!progress.isFinite || progress < 0 || progress > 1) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (!wipeTransitionDirections.contains(direction)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final horizontal = direction == 'left' || direction == 'right';
  final extent = horizontal ? width : height;
  // Throws UNSUPPORTED_EDIT_TECHNIQUE for extent < 2 or odd extent.
  final boundary = wipeEvenBoundary(p: progress, extent: extent);
  final oR = rightOpacityQ16.clamp(0, 65536) / 65536.0;
  final out = Uint8List(expectedBytes);

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final bool incoming;
      if (boundary == 0) {
        incoming = false;
      } else if (boundary == extent) {
        incoming = true;
      } else {
        incoming = wipeUsesIncomingPixel(
          x: x,
          y: y,
          width: width,
          height: height,
          boundary: boundary,
          direction: direction,
        );
      }
      final i = (y * width + x) * 4;
      if (!incoming) {
        final c = left[i + 3];
        out[i + 3] = c;
        if (c == 0) {
          out[i] = 0;
          out[i + 1] = 0;
          out[i + 2] = 0;
        } else {
          out[i] = left[i];
          out[i + 1] = left[i + 1];
          out[i + 2] = left[i + 2];
        }
      } else {
        final c = (right[i + 3] * oR).round().clamp(0, 255);
        out[i + 3] = c;
        if (c == 0) {
          out[i] = 0;
          out[i + 1] = 0;
          out[i + 2] = 0;
        } else {
          out[i] = right[i];
          out[i + 1] = right[i + 1];
          out[i + 2] = right[i + 2];
        }
      }
    }
  }
  return out;
}
