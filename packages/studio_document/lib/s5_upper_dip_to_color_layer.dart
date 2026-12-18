import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'dip_to_color_transition.dart';
import 's5_video_track_stack.dart';
import 'timeline_graph.dart';

/// PEC G21: True iff [point] is a dipToColor transition sample
/// (has a secondary leg and carries a [DipToColorTransitionSample]).
bool isDipToColorTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.dipToColor != null;

/// PEC G21: dipToColor progress as double.
double dipToColorSampleProgressAsDouble(DipToColorTransitionSample dip) =>
    dip.progress.n.toDouble() / dip.progress.d.toDouble();

/// PEC G21 §2.3: two-phase dip-to-color of straight-encoded BT.709 RGB + 8-bit
/// geometric coverage alpha buffers (Option A, premultiplied linear light).
///
/// - p == 0: byte-exact copy of [left].
/// - p == 1: right leg with coverage multiplied by clamp(rightOpacityQ16)/65536
///   (byte-exact copy of [right] when right opacity is 1), RGB unchanged.
/// - p == 0.5: every pixel byte-exact (colorRgb, 255).
/// - 0 < p < 0.5: phase 1, u = 2p, X = left, aX = C_L / 255.
/// - 0.5 < p < 1: phase 2, uColor = 2(1 - p) = 1 - 2(p - 0.5), X = right,
///   aX = (C_R / 255) * clamp(rightOpacityQ16) / 65536.
/// - cOut = (1 - u) * aX + u; outLin = ((1 - u) * aX * D(X) + u * D(color)) / cOut.
Uint8List composeDipToColorCoverageLayer({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required double progress,
  required List<int> colorRgb,
  required int rightOpacityQ16,
}) {
  if (width < 1 || height < 1) {
    throw const StudioException('FRAME_SIZE_LIMIT');
  }
  final expectedBytes = width * height * 4;
  if (left.length != expectedBytes || right.length != expectedBytes) {
    throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
  }
  if (!progress.isFinite || progress < 0.0 || progress > 1.0) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
  final color = requireValidDipToColorRgb(colorRgb);
  final oR = rightOpacityQ16.clamp(0, 65536) / 65536.0;

  if (progress == 0.0) {
    return Uint8List.fromList(left);
  }
  if (progress == 1.0) {
    final out = Uint8List.fromList(right);
    if (oR < 1.0) {
      for (var i = 0; i < expectedBytes; i += 4) {
        out[i + 3] = (right[i + 3] * oR).round().clamp(0, 255);
      }
    }
    return out;
  }
  final out = Uint8List(expectedBytes);
  if (progress == 0.5) {
    for (var i = 0; i < expectedBytes; i += 4) {
      out[i] = color[0];
      out[i + 1] = color[1];
      out[i + 2] = color[2];
      out[i + 3] = 255;
    }
    return out;
  }

  final phase1 = progress < 0.5;
  // Color weight: phase 1 uColor = 2p (0 -> 1); phase 2 uColor = 2(1 - p)
  // (1 -> 0, since the right-clip weight 2(p - 0.5) grows 0 -> 1).
  final u = phase1 ? progress * 2.0 : 2.0 * (1.0 - progress);
  final x = phase1 ? left : right;
  final k = [decodeBt709(color[0]), decodeBt709(color[1]), decodeBt709(color[2])];
  for (var i = 0; i < expectedBytes; i += 4) {
    final aX = phase1 ? x[i + 3] / 255.0 : (x[i + 3] / 255.0) * oR;
    final cOut = (1.0 - u) * aX + u;
    if (cOut <= 0.0) {
      out[i] = 0;
      out[i + 1] = 0;
      out[i + 2] = 0;
      out[i + 3] = 0;
      continue;
    }
    final wX = (1.0 - u) * aX;
    for (var ch = 0; ch < 3; ch++) {
      out[i + ch] = encodeBt709((wX * decodeBt709(x[i + ch]) + u * k[ch]) / cOut);
    }
    out[i + 3] = (cOut * 255.0).round().clamp(0, 255);
  }
  return out;
}
