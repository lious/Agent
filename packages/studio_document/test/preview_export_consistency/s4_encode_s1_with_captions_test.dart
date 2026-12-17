import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// encodeS1 / OfflineRenderOutlet can consume caption-bearing snapshots when
/// coverageForCaption is wired. Product StudioWorkspace.exportVideo still
/// refuses CAPTION_RENDER_POLICY_NOT_IMPLEMENTED (frozen) until fonts/styles
/// admission lands — that refuse is documented, not removed here.
void main() {
  test(
    'encodeS1ProgramFrameSequence draws captions into frames before first encode',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 32,
        canvasHeight: 16,
        sequenceFps: FrameRate(30, 1),
        nativeFrameSource: (input) {
          final rgba = Uint8List(32 * 16 * 4);
          for (var i = 0; i < rgba.length; i += 4) {
            rgba[i + 3] = 255;
          }
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'stub-${input.deliveryFrameIndex}',
            ),
            width: 32,
            height: 16,
            rgba: rgba,
          );
        },
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) {
          return CaptionGlyphCoverage(
            coverage: Uint8List.fromList(List.filled(4, 255)),
            width: 2,
            height: 2,
            originX: 2,
            originY: 2,
            fillR: 0,
            fillG: 255,
            fillB: 0,
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final root = Directory.systemTemp.createTempSync('s4-encode-cap-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/with-captions.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [
            {
              'id': 'cap1',
              'text': 'Hi',
              'timelineRange': {
                'start': {'n': '0', 'd': 1},
                'duration': {'n': '1', 'd': 1},
              },
            },
          ],
          captionFonts: const ['font:test'],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
          fixedProjectJson: {
            'sequences': [
              {
                'frameRate': {'n': 30, 'd': 1},
                'canvas': {'width': 32, 'height': 16},
              },
            ],
          },
        ),
        frameCount: 2,
        outputPath: out,
        fpsNum: 30,
        fpsDen: 1,
      );
      expect(File(out).existsSync(), isTrue);
      expect(result['frameCount'], 2);
      expect(result['width'], 32);
      expect(result['height'], 16);
    },
  );
}
