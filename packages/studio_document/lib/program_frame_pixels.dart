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

/// Final program-frame pixels after LUT and captions: SDR YUV420 BT.709 limited.
///
/// Plane lengths are `width*height`, `(width/2)*(height/2)`, `(width/2)*(height/2)`.
/// Width and height must be even; odd sizes refuse with PROGRAM_FRAME_ODD_DIMENSION
/// before conversion (revised plan 2026-12-11; new code name).
final class ProgramYuv420Pixels {
  ProgramYuv420Pixels({
    required this.frame,
    required this.width,
    required this.height,
    required Uint8List y,
    required Uint8List u,
    required Uint8List v,
  })  : y = Uint8List.fromList(y),
        u = Uint8List.fromList(u),
        v = Uint8List.fromList(v) {
    if (width < 2 || height < 2) {
      throw ArgumentError('ProgramYuv420Pixels size must be at least 2x2');
    }
    if ((width & 1) != 0 || (height & 1) != 0) {
      throw ArgumentError('ProgramYuv420Pixels width and height must be even');
    }
    final chroma = (width ~/ 2) * (height ~/ 2);
    if (this.y.length != width * height) {
      throw ArgumentError('ProgramYuv420Pixels y length must be width*height');
    }
    if (this.u.length != chroma || this.v.length != chroma) {
      throw ArgumentError(
        'ProgramYuv420Pixels u/v length must be (width/2)*(height/2)',
      );
    }
  }

  final ProgramFrame frame;
  final int width;
  final int height;
  final Uint8List y;
  final Uint8List u;
  final Uint8List v;

  /// Contiguous YUV420p for ffmpeg rawvideo (`Y` then `U` then `V`).
  Uint8List get planarBytes {
    final out = Uint8List(y.length + u.length + v.length);
    out.setRange(0, y.length, y);
    out.setRange(y.length, y.length + u.length, u);
    out.setRange(y.length + u.length, out.length, v);
    return out;
  }
}

/// Converts post-LUT/caption RGBA into the final program-frame YUV420.
/// Production wires native `SWS_CS_ITU709` full→limited; null ⇒ honest refuse.
typedef ProgramRgbaToYuv420 = ProgramYuv420Pixels Function(
  ProgramFramePixels rgba,
);

/// Final program YUV420 → display RGBA via native preview_pixels.
/// Production wires [NativeMedia.previewProgramYuv420] with maxLongEdge=0.
typedef ProgramYuv420ToDisplayRgba = ProgramFramePixels Function(
  ProgramYuv420Pixels yuv, {
  int maxLongEdge,
});

