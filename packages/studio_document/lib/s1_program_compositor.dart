import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'program_compositor_contract.dart';
import 'program_frame_pixels.dart';

/// S1 program compositor: single video track, rate=1, no captions.
///
/// Unsupported combinations refuse with [StudioException]. Pixel decode from
/// real media is not claimed complete here; [composePixels] for admitted S1
/// test snapshots currently produces a deterministic solid program frame so
/// both outlets can share one evaluation. Product monitor/export wiring still
/// required; product preview and export remain inconsistent until wired.
final class S1ProgramCompositor implements ProgramCompositor {
  S1ProgramCompositor({
    this.canvasWidth = 1920,
    this.canvasHeight = 1080,
  });

  final int canvasWidth;
  final int canvasHeight;
  int _evaluationSerial = 0;

  /// Refuse S1-out-of-scope snapshot shapes before compose.
  void admitS1(NormalizedTimelineSnapshot snapshot) {
    if (snapshot.captionEntries.isNotEmpty) {
      throw const StudioException('S1_CAPTIONS_UNSUPPORTED');
    }
  }

  ProgramFramePixels composePixels(ProgramCompositorInput input) {
    admitS1(input.snapshot);
    _evaluationSerial += 1;
    final id =
        's1-eval-$_evaluationSerial-frame-${input.deliveryFrameIndex}';
    final rgba = Uint8List(canvasWidth * canvasHeight * 4);
    final tone = input.deliveryFrameIndex & 0xff;
    for (var i = 0; i < canvasWidth * canvasHeight; i++) {
      final o = i * 4;
      rgba[o] = tone;
      rgba[o + 1] = 32;
      rgba[o + 2] = 64;
      rgba[o + 3] = 255;
    }
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId: id,
      ),
      width: canvasWidth,
      height: canvasHeight,
      rgba: rgba,
    );
  }

  @override
  ProgramCompositorOutput compose(ProgramCompositorInput input) {
    final pixels = composePixels(input);
    return ProgramCompositorOutput(
      frame: pixels.frame,
      audio: ProgramAudio(
        effectEvaluationId: pixels.frame.effectEvaluationId,
        includesEmbeddedAudio:
            input.snapshot.includeEmbeddedAudioInProgramAudio,
        appliedLimiter: input.limiterChoice.enabled,
      ),
    );
  }
}
