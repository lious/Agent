import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'luma_wipe.dart';
import 's5_video_track_stack.dart';
import 'timeline_graph.dart';

/// PEC G24: True iff [point] is a lumaWipe transition sample
/// (has a secondary leg and carries a [LumaWipeSample]).
bool isLumaWipeTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.lumaWipe != null;

/// PEC G24: lumaWipe progress as double.
double lumaWipeSampleProgressAsDouble(LumaWipeSample luma) =>
    luma.progress.n.toDouble() / luma.progress.d.toDouble();

/// PEC G24 §2.4: Pure-Dart linear-light lumaWipe blend of two straight-encoded
/// BT.709 RGB + 8-bit geometric coverage alpha buffers.
///
/// - p == 0: byte-exact copy of [left] (RGB and coverage).
/// - p == 1: right leg with coverage multiplied by clamp(rightOpacityQ16)/65536
///   (byte-exact copy of [right] when right opacity is 1); pixels whose
///   resulting coverage is 0 have RGB cleared.
/// - 0 < p < 1: per-pixel weight [lumaWipeWeight] computed on incoming
///   black-backed linear RGB (including incoming coverage and right opacity),
///   then premultiplied coverage blending identical in structure to G17
///   composeDissolveCoverageLayer with per-pixel weight w.
///
/// Fail-closed on invalid size / buffer length / progress / softness.
Uint8List composeLumaWipeCoverageLayer({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required double progress,
  required double softness,
  required bool invert,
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
  if (!softness.isFinite ||
      softness < lumaWipeSoftnessMin ||
      softness > lumaWipeSoftnessMax) {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
  }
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

  final out = Uint8List(expectedBytes);
  for (var i = 0; i < expectedBytes; i += 4) {
    final cL = left[i + 3] / 255.0;
    final cR = right[i + 3] / 255.0;
    final effR = cR * oR;
    final rLin = decodeBt709(right[i]) * effR;
    final gLin = decodeBt709(right[i + 1]) * effR;
    final bLin = decodeBt709(right[i + 2]) * effR;
    final w = lumaWipeWeight(
      p: progress,
      red: rLin,
      green: gLin,
      blue: bLin,
      softness: softness,
      invert: invert,
    );
    final invW = 1.0 - w;
    final cOut = invW * cL + w * effR;
    if (cOut <= 0.0) {
      out[i] = 0;
      out[i + 1] = 0;
      out[i + 2] = 0;
      out[i + 3] = 0;
      continue;
    }
    final lR = decodeBt709(left[i]) * cL;
    final lG = decodeBt709(left[i + 1]) * cL;
    final lB = decodeBt709(left[i + 2]) * cL;
    out[i] = encodeBt709((invW * lR + w * rLin) / cOut);
    out[i + 1] = encodeBt709((invW * lG + w * gLin) / cOut);
    out[i + 2] = encodeBt709((invW * lB + w * bLin) / cOut);
    out[i + 3] = (cOut * 255.0).round().clamp(0, 255);
  }
  return out;
}
