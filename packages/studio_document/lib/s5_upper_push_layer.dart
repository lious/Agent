import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// PEC G19: True iff [point] is a directional push transition sample
/// (has a secondary leg and carries a [PushTransitionSample]).
bool isPushTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.push != null;

/// PEC G19 §2.2: push progress as double.
double pushSampleProgressAsDouble(PushTransitionSample push) =>
    push.progress.n.toDouble() / push.progress.d.toDouble();

/// PEC G19 §2.3: per-pixel source selection identical to native
/// render_push_frame (studio_media.cpp:790-826). [s] is the signed even
/// displacement (negated for right/down). Returns null iff neither leg's
/// source coordinate lies inside the canvas.
({bool fromRight, int sx, int sy})? pushSourceForPixel({
  required int x,
  required int y,
  required int width,
  required int height,
  required int s,
  required String direction,
}) {
  switch (direction) {
    case 'left':
    case 'right':
      final sx = x + s;
      final ox = direction == 'left' ? x + s - width : x + s + width;
      if (sx >= 0 && sx < width) return (fromRight: false, sx: sx, sy: y);
      if (ox >= 0 && ox < width) return (fromRight: true, sx: ox, sy: y);
      return null;
    case 'up':
    case 'down':
      final sy = y + s;
      final oy = direction == 'up' ? y + s - height : y + s + height;
      if (sy >= 0 && sy < height) return (fromRight: false, sx: x, sy: sy);
      if (oy >= 0 && oy < height) return (fromRight: true, sx: x, sy: oy);
      return null;
  }
  throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
}

/// PEC G19 §2.3: directional push of two straight-encoded RGB + 8-bit
/// geometric coverage alpha buffers. Each output pixel copies RGB and coverage
/// from the source position moved to it by the same even displacement as
/// single-track push; coverage taken from the right leg is attenuated by the
/// right clip opacity. Fail-closed on invalid size / progress / direction.
Uint8List composePushCoverageLayer({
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
  if (!pushTransitionDirections.contains(direction)) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final horizontal = direction == 'left' || direction == 'right';
  final extent = horizontal ? width : height;
  // Throws UNSUPPORTED_EDIT_TECHNIQUE for extent < 2 or odd extent.
  var s = pushEvenDisplacement(p: progress, extent: extent);
  if (direction == 'right' || direction == 'down') s = -s;
  final oR = rightOpacityQ16.clamp(0, 65536) / 65536.0;
  final out = Uint8List(expectedBytes);

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final src = pushSourceForPixel(
        x: x,
        y: y,
        width: width,
        height: height,
        s: s,
        direction: direction,
      );
      if (src == null) {
        // §2.3 step 7: never silently fill black with C = 255.
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final i = (y * width + x) * 4;
      final j = (src.sy * width + src.sx) * 4;
      if (!src.fromRight) {
        final c = left[j + 3];
        out[i + 3] = c;
        if (c == 0) {
          out[i] = 0;
          out[i + 1] = 0;
          out[i + 2] = 0;
        } else {
          out[i] = left[j];
          out[i + 1] = left[j + 1];
          out[i + 2] = left[j + 2];
        }
      } else {
        final c = (right[j + 3] * oR).round().clamp(0, 255);
        out[i + 3] = c;
        if (c == 0) {
          out[i] = 0;
          out[i + 1] = 0;
          out[i + 2] = 0;
        } else {
          out[i] = right[j];
          out[i + 1] = right[j + 1];
          out[i + 2] = right[j + 2];
        }
      }
    }
  }
  return out;
}
