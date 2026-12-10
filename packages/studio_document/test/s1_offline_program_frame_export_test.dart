import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'dart:typed_data';

import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_offline_program_frame_export.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:test/test.dart';

void main() {
  test('encodeS1ProgramFrameSequence encodes OfflineRenderOutlet composePixels frames',
      () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) {
        final rgba = Uint8List(16 * 8 * 4);
        for (var i = 0; i < 16 * 8; i++) {
          final o = i * 4;
          rgba[o] = 200;
          rgba[o + 1] = 20;
          rgba[o + 2] = 20;
          rgba[o + 3] = 255;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'stub-${input.deliveryFrameIndex}',
          ),
          width: 16,
          height: 8,
          rgba: rgba,
        );
      },
    );
    final root = Directory.systemTemp.createTempSync('s1-offline-encode-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final out = '${root.path}/program.mp4';
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'rev-a'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 3,
      outputPath: out,
      fpsNum: 30,
      fpsDen: 1,
    );
    expect(File(out).existsSync(), isTrue);
    expect(result['frameCount'], 3);
    expect(result['width'], 16);
    expect(result['height'], 8);
    expect(
      result['encoderNote'],
      contains('OfflineRenderOutlet'),
    );
  });

  test('encodeS1ProgramFrameSequence refuses without native frame source', () async {
    final compositor = S1ProgramCompositor(canvasWidth: 8, canvasHeight: 4);
    await expectLater(
      encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 1,
        outputPath: '/tmp/unused-s1.mp4',
        fpsNum: 30,
        fpsDen: 1,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S1_NATIVE_COMPOSE_UNAVAILABLE',
        ),
      ),
    );
  });
}
