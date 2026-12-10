import 'package:studio_contracts/studio_contracts.dart';

import 'program_compositor_contract.dart';
import 'program_frame_pixels.dart';

/// Sync native-CPU program-frame source for S1.
///
/// Production wiring must supply pixels from the native CPU compose path
/// (`native/studio_media` + `TimelineVideoGraph` sampling of real media).
/// Test doubles may inject known buffers for outlet/monitor wiring only —
/// that is not a claim that product preview/export are consistent.
typedef S1NativeProgramFrameSource = ProgramFramePixels Function(
  ProgramCompositorInput input,
);

/// S1 program compositor: single video track, rate=1, no captions.
///
/// Unsupported combinations refuse with [StudioException]. Program-frame
/// pixels require [nativeFrameSource] (native CPU compose of real timeline
/// media). Without it, [composePixels] refuses — it does **not** invent
/// solid-color frames and call them program frames.
final class S1ProgramCompositor implements ProgramCompositor {
  S1ProgramCompositor({
    this.canvasWidth = 1920,
    this.canvasHeight = 1080,
    this.nativeFrameSource,
  });

  final int canvasWidth;
  final int canvasHeight;

  /// Injected native (or test-double) frame source. Null ⇒ honest refuse.
  final S1NativeProgramFrameSource? nativeFrameSource;


  /// Refuse S1-out-of-scope snapshot shapes before compose.
  void admitS1(NormalizedTimelineSnapshot snapshot) {
    if (snapshot.captionEntries.isNotEmpty) {
      throw const StudioException('S1_CAPTIONS_UNSUPPORTED');
    }
  }

  ProgramFramePixels composePixels(ProgramCompositorInput input) {
    admitS1(input.snapshot);
    final source = nativeFrameSource;
    if (source == null) {
      throw const StudioException('S1_NATIVE_COMPOSE_UNAVAILABLE');
    }
    final pixels = source(input);
    if (pixels.frame.deliveryFrameIndex != input.deliveryFrameIndex) {
      throw const StudioException('S1_NATIVE_FRAME_INDEX_MISMATCH');
    }
    return pixels;
  }

  @override
  ProgramCompositorOutput compose(ProgramCompositorInput input) {
    admitS1(input.snapshot);
    final source = nativeFrameSource;
    if (source == null) {
      // Metadata/outlet path still needs an evaluation id without inventing
      // pixels. Refuse the same way as composePixels so callers cannot treat
      // a no-source compose as a successful program frame.
      throw const StudioException('S1_NATIVE_COMPOSE_UNAVAILABLE');
    }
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
