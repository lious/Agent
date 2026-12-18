import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// PEC G20: True iff [point] is a directional slide transition sample
/// (has a secondary leg and carries a [SlideTransitionSample]).
bool isSlideTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.slide != null;

/// PEC G20 §2.2: slide progress as double.
double slideSampleProgressAsDouble(SlideTransitionSample slide) =>
    slide.progress.n.toDouble() / slide.progress.d.toDouble();

/// PEC G20 §2.3: per-pixel coverage region and incoming source coordinate
/// matching native render_slide_frame (studio_media.cpp:863-907).
///
/// [s] is the non-negative even displacement (never negated for right/down).
/// Returns null when the pixel is outside the incoming coverage region
/// (stationary outgoing leg stays untouched). Returns incoming source
/// coordinates (sx, sy) when covered. Throws UNSUPPORTED_EDIT_TECHNIQUE
/// fail-closed on unknown direction or out-of-bounds incoming coordinates.
({int sx, int sy})? slideSourceForPixel({
  required int x,
  required int y,
  required int width,
  required int height,
  required int s,
  required String direction,
}) {
  bool covered;
  var sx = x;
  var sy = y;
  switch (direction) {
    case 'left':
      covered = x < s;
      sx = x + width - s;
    case 'right':
      covered = x >= width - s;
      sx = x - width + s;
    case 'up':
      covered = y < s;
      sy = y + height - s;
    case 'down':
      covered = y >= height - s;
      sy = y - height + s;
    default:
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (!covered) return null;
  if (sx < 0 || sx >= width || sy < 0 || sy >= height) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  return (sx: sx, sy: sy);
}

/// PEC G20 §2.3: directional slide of two straight-encoded BT.709 RGB + 8-bit
/// geometric coverage alpha buffers.
///
/// Outgoing stays stationary at (x, y). Inside the incoming coverage region
/// (width/height = even displacement s), the shifted incoming pixel is
/// composited over outgoing in linear light using effective incoming coverage
/// aI = (C_I / 255) * clamp(incomingOpacityQ16, 0, 65536) / 65536.
/// Fail-closed on invalid size, buffer mismatch, progress, or direction.
Uint8List composeSlideCoverageLayer({
  required int width,
  required int height,
  required Uint8List outgoing,
  required Uint8List incoming,
  required double progress,
  required String direction,
  required int incomingOpacityQ16,
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final expectedBytes = width * height * 4;
  if (outgoing.length != expectedBytes || incoming.length != expectedBytes) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (!progress.isFinite || progress < 0 || progress > 1) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  if (!slideTransitionDirections.contains(direction)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final horizontal = direction == 'left' || direction == 'right';
  final extent = horizontal ? width : height;
  // Throws UNSUPPORTED_EDIT_TECHNIQUE for extent < 2 or odd extent.
  final s = slideEvenDisplacement(p: progress, extent: extent);
  final oI = incomingOpacityQ16.clamp(0, 65536) / 65536.0;
  final out = Uint8List(expectedBytes);

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final src = slideSourceForPixel(
        x: x,
        y: y,
        width: width,
        height: height,
        s: s,
        direction: direction,
      );
      if (src == null) {
        final cO = outgoing[i + 3];
        out[i + 3] = cO;
        if (cO == 0) {
          out[i] = 0;
          out[i + 1] = 0;
          out[i + 2] = 0;
        } else {
          out[i] = outgoing[i];
          out[i + 1] = outgoing[i + 1];
          out[i + 2] = outgoing[i + 2];
        }
        continue;
      }

      final j = (src.sy * width + src.sx) * 4;
      final aI = (incoming[j + 3] / 255.0) * oI;
      final cO = outgoing[i + 3] / 255.0;
      final cOut = aI + cO * (1.0 - aI);
      if (cOut <= 0.0) {
        out[i] = 0;
        out[i + 1] = 0;
        out[i + 2] = 0;
        out[i + 3] = 0;
      } else if (aI >= 1.0) {
        out[i] = incoming[j];
        out[i + 1] = incoming[j + 1];
        out[i + 2] = incoming[j + 2];
        out[i + 3] = 255;
      } else if (aI <= 0.0) {
        out[i] = outgoing[i];
        out[i + 1] = outgoing[i + 1];
        out[i + 2] = outgoing[i + 2];
        out[i + 3] = outgoing[i + 3];
      } else {
        final invAI = 1.0 - aI;
        final wO = cO * invAI;
        for (var ch = 0; ch < 3; ch++) {
          final outLin =
              (decodeBt709(incoming[j + ch]) * aI +
                  decodeBt709(outgoing[i + ch]) * wO) /
              cOut;
          out[i + ch] = encodeBt709(outLin);
        }
        out[i + 3] = (cOut * 255.0).round().clamp(0, 255);
      }
    }
  }
  return out;
}
