import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:test/test.dart';

NormalizedTimelineSnapshot _s1Snapshot({bool withCaption = false}) {
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: const {'c1': 'rev-a'},
    captionEntries: withCaption
        ? const [
            {
              'id': 'cap1',
              'timelineRange': {
                'start': {'n': '0', 'd': 1},
                'duration': {'n': '1', 'd': 1},
              },
            },
          ]
        : const [],
    captionFonts: const [],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
  );
}

ProgramFramePixels _nativeStub(ProgramCompositorInput input) {
  final w = 160;
  final h = 90;
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: input.deliveryFrameIndex,
      effectEvaluationId: 'stub-native-${input.deliveryFrameIndex}',
    ),
    width: w,
    height: h,
    rgba: Uint8List(w * h * 4),
  );
}

void main() {
  test('S1ProgramCompositor refuses captions in S1', () {
    final c = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 4,
      nativeFrameSource: _nativeStub,
    );
    expect(
      () => c.compose(
        ProgramCompositorInput(
          snapshot: _s1Snapshot(withCaption: true),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S1_CAPTIONS_UNSUPPORTED',
        ),
      ),
    );
  });

  test('S1 outlets share one compose evaluation; display scale is post-compose only',
      () async {
    final c = S1ProgramCompositor(
      canvasWidth: 160,
      canvasHeight: 90,
      nativeFrameSource: _nativeStub,
    );
    final input = ProgramCompositorInput(
      snapshot: _s1Snapshot(),
      deliveryFrameIndex: 5,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    );
    final pixels = await c.composePixels(input);
    final realtime = RealtimePlaybackOutlet(c);
    final offline = OfflineRenderOutlet(c);
    final preview = realtime.present(input);
    final render = offline.encode(
      ProgramCompositorInput(
        snapshot: _s1Snapshot(),
        deliveryFrameIndex: 5,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(preview.frame.deliveryFrameIndex, 5);
    expect(render.frame.deliveryFrameIndex, 5);
    expect(preview.audio.effectEvaluationId, preview.frame.effectEvaluationId);
    expect(render.audio.effectEvaluationId, render.frame.effectEvaluationId);

    final display = scaleProgramFrameProportionally(pixels, maxLongEdge: 128);
    expect(display.frame.effectEvaluationId, pixels.frame.effectEvaluationId);
    expect(display.width, 128);
    expect(display.height, 72);
    expect(pixels.width, 160);
  });
}
