import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 's5_video_track_stack.dart';
import 'timeline_graph.dart';
import 'zoom_transition.dart';

/// PEC G25: True iff [point] is a zoom transition sample
/// (has a secondary leg and carries a [ZoomTransitionSample]).
bool isZoomTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.zoom != null;

/// PEC G25: Zoom transition progress as double.
double zoomSampleProgressAsDouble(ZoomTransitionSample zoom) =>
    zoom.progress.n.toDouble() / zoom.progress.d.toDouble();

/// PEC G25 §2.3: Bilinear resampling of premultiplied linear BT.709 RGB and
/// geometric coverage [0, 1] from a straight-encoded RGBA8 buffer [rgba].
///
/// Outside-source neighbors contribute P = (0, 0, 0) and coverage = 0.
/// Same out-of-bounds early exit, floor, and 4-neighbor weights as
/// [zoomTransitionSampleLinearBilinear] and native render_zoom_frame.
({double r, double g, double b, double coverage})
    samplePremultipliedCoverageBilinear(
  Uint8List rgba,
  int width,
  int height,
  double u,
  double v,
) {
  var pr = 0.0;
  var pg = 0.0;
  var pb = 0.0;
  var k = 0.0;
  if (u > -1.0 && v > -1.0 && u < width && v < height) {
    final ix = u.floor();
    final iy = v.floor();
    final fx = u - ix;
    final fy = v - iy;
    for (var j = 0; j < 2; j++) {
      final py = iy + j;
      if (py < 0 || py >= height) continue;
      final wy = j == 1 ? fy : 1.0 - fy;
      final rowOff = py * width;
      for (var i = 0; i < 2; i++) {
        final px = ix + i;
        if (px < 0 || px >= width) continue;
        final w = (i == 1 ? fx : 1.0 - fx) * wy;
        final off = (rowOff + px) * 4;
        final c = rgba[off + 3] / 255.0;
        if (c > 0.0) {
          final wc = w * c;
          pr += wc * decodeBt709(rgba[off]);
          pg += wc * decodeBt709(rgba[off + 1]);
          pb += wc * decodeBt709(rgba[off + 2]);
          k += wc;
        }
      }
    }
  }
  return (r: pr, g: pg, b: pb, coverage: k);
}

/// PEC G25 §2.4: Pure-Dart coverage-preserving zoom transition compositor for
/// non-bottom visible video tracks.
///
/// - p == 0: byte-exact copy of [left] (RGB and coverage), no scaling.
/// - p == 1: right leg with coverage multiplied by clamp(rightOpacityQ16)/65536
///   (byte-exact copy of [right] when right opacity is 1); pixels whose
///   resulting coverage is 0 have RGB cleared.
/// - 0 < p < 1: premultiplied linear RGB + coverage bilinear resampling using
///   [zoomTransitionScales] and [zoomTransitionSampleCoords] (outside-source
///   neighbors P = 0, K = 0), right opacity applied to incoming side only,
///   then linear blend by global [progress].
///
/// Fail-closed on invalid size / buffer length / progress / mode.
Uint8List composeZoomCoverageLayer({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required double progress,
  required String mode,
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
  requireValidZoomMode(mode);

  final oR = rightOpacityQ16.clamp(0, 65536) / 65536.0;

  if (progress == 0.0) {
    return Uint8List.fromList(left);
  }
  if (progress == 1.0) {
    final out = Uint8List.fromList(right);
    if (oR < 1.0) {
      for (var i = 0; i < expectedBytes; i += 4) {
        final c = (right[i + 3] * oR).round().clamp(0, 255);
        out[i + 3] = c;
        if (c == 0) {
          out[i] = 0;
          out[i + 1] = 0;
          out[i + 2] = 0;
        }
      }
    }
    return out;
  }

  final scales = zoomTransitionScales(progress, mode);
  final invP = 1.0 - progress;
  final out = Uint8List(expectedBytes);

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final off = (y * width + x) * 4;
      final coordA = zoomTransitionSampleCoords(x, y, width, height, scales.scaleA);
      final coordB = zoomTransitionSampleCoords(x, y, width, height, scales.scaleB);
      final a = samplePremultipliedCoverageBilinear(left, width, height, coordA.u, coordA.v);
      final b = samplePremultipliedCoverageBilinear(right, width, height, coordB.u, coordB.v);

      final kb = b.coverage * oR;
      final cOut = invP * a.coverage + progress * kb;
      if (cOut <= 0.0) {
        continue;
      }
      final outC = (cOut * 255.0).round().clamp(0, 255);
      if (outC == 0) {
        continue;
      }
      final mr = invP * a.r + progress * (b.r * oR);
      final mg = invP * a.g + progress * (b.g * oR);
      final mb = invP * a.b + progress * (b.b * oR);
      out[off] = encodeBt709((mr / cOut).clamp(0.0, 1.0));
      out[off + 1] = encodeBt709((mg / cOut).clamp(0.0, 1.0));
      out[off + 2] = encodeBt709((mb / cOut).clamp(0.0, 1.0));
      out[off + 3] = outC;
    }
  }
  return out;
}
