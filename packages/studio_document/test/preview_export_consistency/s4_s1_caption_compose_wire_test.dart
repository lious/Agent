import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// Task 10 S4 Step 3: wire drawCaptionsOntoProgramFrame into S1 compose.
/// Refusal points (honest, not silent drop):
/// - TimelineVideoGraph still throws CAPTION_RENDER_POLICY_NOT_IMPLEMENTED
///   when the ProjectDocument still carries captions (video-sample path must
///   use a caption-stripped copy; compositor draws captions after).
/// - S1ProgramCompositor without coverageForCaption still throws
///   S1_CAPTIONS_UNSUPPORTED.
/// - StudioWorkspace.exportVideo still throws CAPTION_RENDER_POLICY_NOT_IMPLEMENTED
///   (frozen caption burn-in refuse) until product policy admits fonts/styles.
void main() {
  ProgramFramePixels nativeBlack(ProgramCompositorInput input) {
    const w = 64;
    const h = 36;
    final rgba = Uint8List(w * h * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i + 3] = 255;
    }
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId: 'native-${input.deliveryFrameIndex}',
      ),
      width: w,
      height: h,
      rgba: rgba,
    );
  }

  NormalizedTimelineSnapshot snapWithCaption() => NormalizedTimelineSnapshot(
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
              'canvas': {'width': 64, 'height': 36},
            },
          ],
        },
      );

  test(
    'S1 without coverageForCaption still refuses captions (honest, no silent drop)',
    () {
      final c = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: nativeBlack,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      expect(
        () => c.admitS1(snapWithCaption()),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S1_CAPTIONS_UNSUPPORTED',
          ),
        ),
      );
    },
  );

  test(
    'S1 with coverageForCaption draws captions onto native program frame',
    () async {
      final c = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: nativeBlack,
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) {
          expect(canvas.widthPx, 64);
          expect(canvas.heightPx, 36);
          return CaptionGlyphCoverage(
            coverage: Uint8List.fromList(List.filled(16, 255)),
            width: 4,
            height: 4,
            originX: 30,
            originY: 16,
            fillR: 255,
            fillG: 0,
            fillB: 0,
          );
        },
        sequenceFps: FrameRate(30, 1),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final pixels = await c.composePixels(
        ProgramCompositorInput(
          snapshot: snapWithCaption(),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(pixels.frame.effectEvaluationId, contains('caption'));
      final i = (16 * 64 + 30) * 4;
      expect(pixels.rgba[i], 255);
      expect(pixels.rgba[i + 1], 0);
      expect(pixels.rgba[i + 2], 0);
    },
  );

  test(
    'projectDocumentWithoutCaptionsForVideoGraph strips only captions for TimelineVideoGraph',
    () {
      // Minimal shape the strip helper must preserve besides clearing captions.
      final raw = <String, dynamic>{
        'schemaVersion': 1,
        'captions': [
          {
            'id': 'cap1',
            'text': 'keep-me-in-compositor',
            'timelineRange': {
              'start': {'n': '0', 'd': 1},
              'duration': {'n': '1', 'd': 1},
            },
          },
        ],
        'assets': <dynamic>[],
        'sequences': <dynamic>[],
      };
      // Helper under test — must not be a silent product drop: caller must
      // still draw captions via drawCaptionsOntoProgramFrame.
      final stripped = projectDocumentJsonWithoutCaptionsForVideoGraph(raw);
      expect(stripped['captions'], isEmpty);
      expect(raw['captions'], isNotEmpty); // original untouched
    },
  );
}
