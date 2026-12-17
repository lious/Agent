import 'dart:typed_data';

import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:test/test.dart';

ProgramFramePixels _solid({
  required int width,
  required int height,
  required int deliveryFrameIndex,
  required String evaluationId,
  int r = 10,
  int g = 20,
  int b = 30,
  int a = 255,
}) {
  final rgba = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    rgba[o] = r;
    rgba[o + 1] = g;
    rgba[o + 2] = b;
    rgba[o + 3] = a;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: deliveryFrameIndex,
      effectEvaluationId: evaluationId,
    ),
    width: width,
    height: height,
    rgba: rgba,
  );
}

void main() {
  test('ProgramFramePixels carries full-canvas pixels with the compose evaluation id',
      () {
    final pixels = _solid(
      width: 4,
      height: 2,
      deliveryFrameIndex: 3,
      evaluationId: 'eval-3',
    );
    expect(pixels.frame.deliveryFrameIndex, 3);
    expect(pixels.frame.effectEvaluationId, 'eval-3');
    expect(pixels.width, 4);
    expect(pixels.height, 2);
    expect(pixels.rgba.length, 4 * 2 * 4);
  });

  test('scaleProgramFrameProportionally downscales after compose and keeps evaluation id',
      () {
    final full = _solid(
      width: 200,
      height: 100,
      deliveryFrameIndex: 7,
      evaluationId: 'eval-compose-7',
      r: 200,
      g: 0,
      b: 0,
    );
    final scaled = scaleProgramFrameProportionally(full, maxLongEdge: 128);
    expect(scaled.frame.effectEvaluationId, 'eval-compose-7');
    expect(scaled.frame.deliveryFrameIndex, 7);
    expect(scaled.width, 128);
    expect(scaled.height, 64);
    // Nearest-neighbour solid stays red; scale must not invent a new evaluation.
    expect(scaled.rgba[0], 200);
    expect(scaled.rgba[1], 0);
    expect(scaled.rgba[2], 0);
  });

  test('scaleProgramFrameProportionally leaves already-small frames unchanged in size',
      () {
    final full = _solid(
      width: 64,
      height: 48,
      deliveryFrameIndex: 0,
      evaluationId: 'eval-0',
    );
    final scaled = scaleProgramFrameProportionally(full, maxLongEdge: 128);
    expect(scaled.width, 64);
    expect(scaled.height, 48);
    expect(scaled.frame.effectEvaluationId, 'eval-0');
  });

  test('realtime display may scale; offline encode keeps full program frame from compose',
      () {
    final compositor = _SolidS1Compositor(width: 160, height: 90);
    final input = ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'rev-a'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      deliveryFrameIndex: 2,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    );
    final composed = compositor.composePixels(input);
    final realtime = RealtimePlaybackOutlet(compositor);
    final offline = OfflineRenderOutlet(compositor);
    final presented = realtime.present(input);
    final encoded = offline.encode(input);

    // Outlets only forward compose; each call evaluates once (no second path).
    expect(presented.audio.effectEvaluationId, presented.frame.effectEvaluationId);
    expect(encoded.audio.effectEvaluationId, encoded.frame.effectEvaluationId);
    expect(presented.frame.deliveryFrameIndex, 2);
    expect(encoded.frame.deliveryFrameIndex, 2);

    final display = scaleProgramFrameProportionally(composed, maxLongEdge: 128);
    expect(display.frame.effectEvaluationId, composed.frame.effectEvaluationId);
    expect(display.width, 128);
    expect(display.height, 72);
    expect(composed.width, 160);
    expect(composed.height, 90);
  });
}

/// Test S1 compositor: solid program pixels, one evaluation id per compose.
final class _SolidS1Compositor implements ProgramCompositor {
  _SolidS1Compositor({required this.width, required this.height});
  final int width;
  final int height;
  int _n = 0;

  ProgramFramePixels composePixels(ProgramCompositorInput input) {
    _n += 1;
    final id = 'eval-$_n-frame-${input.deliveryFrameIndex}';
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      final o = i * 4;
      rgba[o] = input.deliveryFrameIndex & 0xff;
      rgba[o + 1] = 40;
      rgba[o + 2] = 80;
      rgba[o + 3] = 255;
    }
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId: id,
      ),
      width: width,
      height: height,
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
        includesEmbeddedAudio: input.snapshot.includeEmbeddedAudioInProgramAudio,
        appliedLimiter: input.limiterChoice.enabled,
      ),
    );
  }
}
