import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// Design 3.11 item 9: timeline file LUT enters the same program compositor
/// before caption draw. Not ffmpeg lut3d. Not live-filter sidebar preview.
void main() {
  // 2×2×2 cube that maps every lattice point to pure green.
  const greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
''';

  test('admitS2ProgramEffects admits fileLut / lut3d into compositor set', () {
    expect(
      () => admitS2ProgramEffects(
        effectTypes: const ['fileLut', 'lut3d', 'colorBasic'],
        transitionKinds: const [],
        hasLumaWipe: false,
      ),
      returnsNormally,
    );
  });

  test(
    'S1 compose applies file LUT to video pixels before drawing captions',
    () async {
      const w = 8;
      const h = 4;
      final red = Uint8List(w * h * 4);
      for (var i = 0; i < red.length; i += 4) {
        red[i] = 255;
        red[i + 1] = 0;
        red[i + 2] = 0;
        red[i + 3] = 255;
      }

      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'v1'},
        captionEntries: const [
          {
            'id': 'cap1',
            'text': 'X',
            'timelineRange': {
              'start': {'n': '0', 'd': 1},
              'duration': {'n': '1', 'd': 1},
            },
          },
        ],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: {
          'effects': [
            {
              'type': 'fileLut',
              'enabled': true,
              'parameters': {'cubeText': greenCube},
            },
          ],
          'sequences': [
            {
              'frameRate': {'num': 30, 'den': 1},
            },
          ],
        },
        captionSequenceFps: FrameRate(30, 1),
      );

      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (_) => ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'native-red',
          ),
          width: w,
          height: h,
          rgba: red,
        ),
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) {
          // 1×1 opaque white glyph at (0,0).
          return CaptionGlyphCoverage(
            coverage: Uint8List.fromList([255]),
            width: 1,
            height: 1,
            originX: 0,
            originY: 0,
            fillR: 255,
            fillG: 255,
            fillB: 255,
          );
        },
        sequenceFps: FrameRate(30, 1),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      final out = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      // Pixel (1,0) was red → must be green after LUT (no caption there).
      final i = (0 * w + 1) * 4;
      expect(out.rgba[i], 0, reason: 'R after all-green LUT');
      expect(out.rgba[i + 1], 255, reason: 'G after all-green LUT');
      expect(out.rgba[i + 2], 0, reason: 'B after all-green LUT');

      // Caption pixel (0,0) drawn after LUT → white, not green.
      expect(out.rgba[0], 255, reason: 'caption R not LUT-tinted');
      expect(out.rgba[1], 255, reason: 'caption G not LUT-tinted');
      expect(out.rgba[2], 255, reason: 'caption B not LUT-tinted');
    },
  );

  test(
    'file LUT without cube bytes refuses honestly (not ffmpeg lut3d fallback)',
    () async {
      final rgba = Uint8List(4 * 4 * 4);
      for (var i = 0; i < rgba.length; i += 4) {
        rgba[i + 3] = 255;
      }
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: {
          'effects': [
            {
              'type': 'lut3d',
              'enabled': true,
              'parameters': {'path': '/missing/look.cube'},
            },
          ],
        },
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 4,
        canvasHeight: 4,
        nativeFrameSource: (_) => ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'n',
          ),
          width: 4,
          height: 4,
          rgba: rgba,
        ),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      await expectLater(
        compositor.composePixels(
          ProgramCompositorInput(
            snapshot: snapshot,
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S2_LUT_CUBE_UNAVAILABLE',
          ),
        ),
      );
    },
  );

  test(
    'monitor-style programEffects without fixedProjectJson still apply file LUT',
    () async {
      const w = 4;
      const h = 4;
      final red = Uint8List(w * h * 4);
      for (var i = 0; i < red.length; i += 4) {
        red[i] = 255;
        red[i + 3] = 255;
      }
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        programEffects: [
          {
            'type': 'fileLut',
            'enabled': true,
            'parameters': {'cubeText': greenCube},
          },
        ],
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (_) => ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'm',
          ),
          width: w,
          height: h,
          rgba: red,
        ),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final out = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(out.rgba[0], 0);
      expect(out.rgba[1], 255);
      expect(out.rgba[2], 0);
    },
  );
}
