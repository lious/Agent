import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:test/test.dart';

NormalizedTimelineSnapshot _s1Snapshot() {
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: const {'c1': 'rev-a'},
    captionEntries: const [],
    captionFonts: const [],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
  );
}

void main() {
  test('S1ProgramCompositor without native frame source refuses solid-color fake',
      () async {
    final c = S1ProgramCompositor(canvasWidth: 8, canvasHeight: 4);
    await expectLater(
      c.composePixels(
        ProgramCompositorInput(
          snapshot: _s1Snapshot(),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S1_NATIVE_COMPOSE_UNAVAILABLE',
        ),
      ),
      reason:
          'Must not invent solid program frames. Pixels require native CPU '
          'compose of real timeline media (studio_media.cpp / TimelineVideoGraph).',
    );
  });

  test('S1ProgramCompositor composePixels uses injected native frame source', () async {
    final injected = ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 3,
        effectEvaluationId: 'native-eval-3',
      ),
      width: 4,
      height: 2,
      rgba: Uint8List.fromList(List<int>.filled(4 * 2 * 4, 7)),
    );
    final c = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 2,
      nativeFrameSource: (_) => injected,
    );
    final pixels = await c.composePixels(
      ProgramCompositorInput(
        snapshot: _s1Snapshot(),
        deliveryFrameIndex: 3,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(pixels.frame.effectEvaluationId, 'native-eval-3');
    expect(pixels.rgba, injected.rgba);
  });
}
