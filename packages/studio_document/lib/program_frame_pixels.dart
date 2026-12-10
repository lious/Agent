import 'dart:typed_data';

import 'program_compositor_contract.dart';

/// Full-canvas program-frame pixels after a single compositor evaluation.
///
/// Display may proportionally downscale this buffer; export encodes this
/// buffer (or the same evaluation's sequence). Scaling must not re-evaluate
/// effects or invent a new [ProgramFrame.effectEvaluationId].
final class ProgramFramePixels {
  ProgramFramePixels({
    required this.frame,
    required this.width,
    required this.height,
    required Uint8List rgba,
  }) : rgba = Uint8List.fromList(rgba) {
    if (width < 1 || height < 1) {
      throw ArgumentError('ProgramFramePixels size must be positive');
    }
    if (this.rgba.length != width * height * 4) {
      throw ArgumentError('ProgramFramePixels rgba length must be width*height*4');
    }
  }

  final ProgramFrame frame;
  final int width;
  final int height;
  final Uint8List rgba;
}

/// Proportionally shrink an already-composed program frame for monitor display.
///
/// Does not change [ProgramFrame.effectEvaluationId]. When the long edge is
/// already ≤ [maxLongEdge], returns the same dimensions (copy of pixels).
ProgramFramePixels scaleProgramFrameProportionally(
  ProgramFramePixels full, {
  required int maxLongEdge,
}) {
  if (maxLongEdge < 1) {
    throw ArgumentError('maxLongEdge must be positive');
  }
  final longest = full.width > full.height ? full.width : full.height;
  if (longest <= maxLongEdge) {
    return ProgramFramePixels(
      frame: full.frame,
      width: full.width,
      height: full.height,
      rgba: full.rgba,
    );
  }
  final outW = (full.width * maxLongEdge ~/ longest).clamp(1, maxLongEdge);
  final outH = (full.height * maxLongEdge ~/ longest).clamp(1, maxLongEdge);
  final out = Uint8List(outW * outH * 4);
  for (var y = 0; y < outH; y++) {
    final srcY = y * full.height ~/ outH;
    for (var x = 0; x < outW; x++) {
      final srcX = x * full.width ~/ outW;
      final si = (srcY * full.width + srcX) * 4;
      final di = (y * outW + x) * 4;
      out[di] = full.rgba[si];
      out[di + 1] = full.rgba[si + 1];
      out[di + 2] = full.rgba[si + 2];
      out[di + 3] = full.rgba[si + 3];
    }
  }
  return ProgramFramePixels(
    frame: full.frame,
    width: outW,
    height: outH,
    rgba: out,
  );
}
