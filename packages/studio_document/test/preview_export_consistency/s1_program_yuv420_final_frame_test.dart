import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// Task 1 (revised plan): final program frame is SDR YUV420 BT.709 limited
/// after file LUT and captions. Odd width/height refuse before convert.
/// Plane lengths use w/2 and h/2 (not ceil). Not a claim of preview/export match.
void main() {
  ProgramFramePixels solidRgba({
    required int index,
    required int width,
    required int height,
    required int r,
    required int g,
    required int b,
  }) {
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      final o = i * 4;
      rgba[o] = r;
      rgba[o + 1] = g;
      rgba[o + 2] = b;
      rgba[o + 3] = 255;
    }
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: index,
        effectEvaluationId: 'eval-$index',
      ),
      width: width,
      height: height,
      rgba: rgba,
    );
  }

  /// Deterministic stand-in: packs RGBA averages into Y and fixed chroma.
  /// Production uses native SWS_CS_ITU709; tests inject this for plumbing.
  ProgramYuv420Pixels fakeConvert(ProgramFramePixels rgba) {
    final w = rgba.width;
    final h = rgba.height;
    if ((w & 1) != 0 || (h & 1) != 0) {
      throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
    }
    final y = Uint8List(w * h);
    final u = Uint8List((w ~/ 2) * (h ~/ 2));
    final v = Uint8List((w ~/ 2) * (h ~/ 2));
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      y[i] = ((rgba.rgba[o] + rgba.rgba[o + 1] + rgba.rgba[o + 2]) ~/ 3)
          .clamp(16, 235);
    }
    u.fillRange(0, u.length, 128);
    v.fillRange(0, v.length, 128);
    return ProgramYuv420Pixels(
      frame: rgba.frame,
      width: w,
      height: h,
      y: y,
      u: u,
      v: v,
    );
  }

  test(
    'composeProgramYuv420 returns YUV420 at canvas size with w/2 h/2 planes',
    () async {
      const w = 32;
      const h = 18;
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (input) => solidRgba(
          index: input.deliveryFrameIndex,
          width: w,
          height: h,
          r: 200,
          g: 40,
          b: 80,
        ),
        rgbaToYuv420: fakeConvert,
      );
      final yuv = await compositor.composeProgramYuv420(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: {'c1': 'v1'},
            captionEntries: [],
            captionFonts: [],
            clipGainsByClipId: {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(yuv.width, w);
      expect(yuv.height, h);
      expect(yuv.y.length, w * h);
      expect(yuv.u.length, (w ~/ 2) * (h ~/ 2));
      expect(yuv.v.length, (w ~/ 2) * (h ~/ 2));
      expect(yuv.frame.deliveryFrameIndex, 0);
    },
  );

  test(
    'composeProgramYuv420 converts after file LUT and captions',
    () async {
      const w = 8;
      const h = 4;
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

      ProgramFramePixels? convertedInput;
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
        rgbaToYuv420: (rgba) {
          convertedInput = rgba;
          return fakeConvert(rgba);
        },
      );

      final input = ProgramCompositorInput(
        snapshot: snapshot,
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );
      final rgbaAfter = await compositor.composePixels(input);
      final yuv = await compositor.composeProgramYuv420(input);

      expect(convertedInput, isNotNull);
      expect(convertedInput!.rgba, equals(rgbaAfter.rgba));
      expect(yuv.y, equals(fakeConvert(rgbaAfter).y));
      expect(yuv.u, equals(fakeConvert(rgbaAfter).u));
      expect(yuv.v, equals(fakeConvert(rgbaAfter).v));
      // LUT turned red → green; caption painted white at (0,0).
      expect(rgbaAfter.rgba[0], 255);
      expect(rgbaAfter.rgba[1], 255);
      expect(rgbaAfter.rgba[2], 255);
      expect(rgbaAfter.rgba[4], 0); // green from LUT
      expect(rgbaAfter.rgba[5], 255);
      expect(rgbaAfter.rgba[6], 0);
    },
  );

  test(
    'composeProgramYuv420 refuses odd width with PROGRAM_FRAME_ODD_DIMENSION',
    () async {
      const w = 33;
      const h = 18;
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (input) => solidRgba(
          index: input.deliveryFrameIndex,
          width: w,
          height: h,
          r: 10,
          g: 20,
          b: 30,
        ),
        rgbaToYuv420: fakeConvert,
      );
      expect(
        () => compositor.composeProgramYuv420(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: {'c1': 'v1'},
              captionEntries: [],
              captionFonts: [],
              clipGainsByClipId: {},
              includeEmbeddedAudioInProgramAudio: false,
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'PROGRAM_FRAME_ODD_DIMENSION',
          ),
        ),
      );
    },
  );

  test(
    'composeProgramYuv420 refuses odd height with PROGRAM_FRAME_ODD_DIMENSION',
    () async {
      const w = 32;
      const h = 19;
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (input) => solidRgba(
          index: input.deliveryFrameIndex,
          width: w,
          height: h,
          r: 10,
          g: 20,
          b: 30,
        ),
        rgbaToYuv420: fakeConvert,
      );
      expect(
        () => compositor.composeProgramYuv420(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: {'c1': 'v1'},
              captionEntries: [],
              captionFonts: [],
              clipGainsByClipId: {},
              includeEmbeddedAudioInProgramAudio: false,
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'PROGRAM_FRAME_ODD_DIMENSION',
          ),
        ),
      );
    },
  );

  test(
    'composeProgramYuv420 refuses when rgbaToYuv420 is missing',
    () async {
      const w = 32;
      const h = 18;
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (input) => solidRgba(
          index: input.deliveryFrameIndex,
          width: w,
          height: h,
          r: 10,
          g: 20,
          b: 30,
        ),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      expect(
        () => compositor.composeProgramYuv420(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: {'c1': 'v1'},
              captionEntries: [],
              captionFonts: [],
              clipGainsByClipId: {},
              includeEmbeddedAudioInProgramAudio: false,
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE',
          ),
        ),
      );
    },
  );
}
