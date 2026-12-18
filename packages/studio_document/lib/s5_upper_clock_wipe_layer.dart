import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'clock_wipe_transition.dart';
import 'timeline_graph.dart';

/// PEC G23: True iff [point] is a clockWipe transition sample
/// (has a secondary leg and carries a [ClockWipeTransitionSample]).
bool isClockWipeTransitionPoint(TimelineVideoPoint point) =>
    point.secondary != null && point.clockWipe != null;

/// PEC G23: clockWipe progress as double.
double clockWipeSampleProgressAsDouble(ClockWipeTransitionSample clock) =>
    clock.progress.n.toDouble() / clock.progress.d.toDouble();

/// PEC G23 §2.3: hard-edged 12-o'clock polar-sector clock wipe of two
/// straight-encoded RGB + 8-bit geometric coverage alpha buffers.
///
/// - p == 0: byte-exact copy of [left] (RGB and coverage).
/// - p == 1: right leg with coverage multiplied by clamp(rightOpacityQ16)/65536
///   (byte-exact copy of [right] when right opacity is 1); pixels whose
///   resulting coverage is 0 have RGB cleared.
/// - 0 < p < 1: each pixel selects one leg via [clockWipeSelectsIncoming]
///   (same rule as native render_clock_wipe_frame, including theta == sweep
///   ownership -> outgoing A). The selected leg is copied byte for byte; the
///   incoming leg coverage is attenuated by the right clip opacity; coverage 0
///   clears RGB.
///
/// [direction] is validated with [requireValidClockWipeDirection]; fail-closed
/// on invalid size / buffer length / progress / direction.
Uint8List composeClockWipeCoverageLayer({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required double progress,
  required Object? direction,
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
  final validDirection = requireValidClockWipeDirection(direction);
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
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final incoming = clockWipeSelectsIncoming(
        x,
        y,
        width,
        height,
        progress,
        validDirection,
      );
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
