import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_frame_pixels.dart';

/// Test double: RGBA → YUV420 plane sizes (not a color-accurate convert).
ProgramYuv420Pixels fakeProgramRgbaToYuv420(ProgramFramePixels rgba) {
  final w = rgba.width;
  final h = rgba.height;
  if ((w & 1) != 0 || (h & 1) != 0) {
    throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
  }
  // Keep a copy of source RGBA in Y plane prefix when it fits, else fill.
  // Display fake reconstructs a solid from first Y byte for size/id tests.
  final y = Uint8List(w * h);
  final n = rgba.rgba.length < y.length ? rgba.rgba.length : y.length;
  for (var i = 0; i < n; i++) {
    y[i] = rgba.rgba[i];
  }
  final chroma = (w ~/ 2) * (h ~/ 2);
  return ProgramYuv420Pixels(
    frame: rgba.frame,
    width: w,
    height: h,
    y: y,
    u: Uint8List(chroma)..fillRange(0, chroma, 128),
    v: Uint8List(chroma)..fillRange(0, chroma, 128),
  );
}

/// Test double: YUV420 → display RGBA at full size (maxLongEdge ignored as 0).
ProgramFramePixels fakeProgramYuv420ToDisplay(
  ProgramYuv420Pixels yuv, {
  int maxLongEdge = 0,
}) {
  final out = Uint8List(yuv.width * yuv.height * 4);
  final n = yuv.y.length < out.length ? yuv.y.length : out.length;
  for (var i = 0; i < n; i++) {
    out[i] = yuv.y[i];
  }
  for (var i = n; i < out.length; i += 4) {
    out[i] = 0;
    if (i + 1 < out.length) out[i + 1] = 0;
    if (i + 2 < out.length) out[i + 2] = 0;
    if (i + 3 < out.length) out[i + 3] = 255;
  }
  return ProgramFramePixels(
    frame: yuv.frame,
    width: yuv.width,
    height: yuv.height,
    rgba: out,
  );
}
