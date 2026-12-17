import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

/// Task 1 native entry: RGBA full → YUV420 BT.709 limited, no scale.
/// Display via preview_pixels max_long_edge=0. Linux only; not six-platform.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

void main() {
  test('native RGBA→YUV420 plane sizes use w/2 h/2; odd refuses', () {
    final lib = _mediaLibrary();
    if (lib == null) {
      fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
    }
    final media = NativeMedia.open(
      lib!,
      Namespace('studio', 'local', 's1-prog-yuv420'),
    );
    addTearDown(media.close);
    expect(media.capabilities['programYuv420ConvertV1'], isTrue);

    const w = 32;
    const h = 18;
    final rgba = Uint8List(w * h * 4);
    for (var i = 0; i < w * h; i++) {
      final o = i * 4;
      rgba[o] = 200;
      rgba[o + 1] = 40;
      rgba[o + 2] = 80;
      rgba[o + 3] = 255;
    }
    final pixels = ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'native-convert',
      ),
      width: w,
      height: h,
      rgba: rgba,
    );
    final yuv = media.convertProgramRgbaToYuv420(pixels);
    expect(yuv.width, w);
    expect(yuv.height, h);
    expect(yuv.y.length, w * h);
    expect(yuv.u.length, (w ~/ 2) * (h ~/ 2));
    expect(yuv.v.length, (w ~/ 2) * (h ~/ 2));

    final odd = ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'odd',
      ),
      width: 33,
      height: 18,
      rgba: Uint8List(33 * 18 * 4),
    );
    expect(
      () => media.convertProgramRgbaToYuv420(odd),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'PROGRAM_FRAME_ODD_DIMENSION',
        ),
      ),
    );
  });

  test(
    'display convert uses preview_pixels max_long_edge=0 (no 128 shrink)',
    () {
      final lib = _mediaLibrary();
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 's1-prog-yuv420-disp'),
      );
      addTearDown(media.close);

      const w = 160;
      const h = 90;
      final rgba = Uint8List(w * h * 4);
      for (var i = 0; i < rgba.length; i += 4) {
        rgba[i] = 32;
        rgba[i + 1] = 64;
        rgba[i + 2] = 128;
        rgba[i + 3] = 255;
      }
      final yuv = media.convertProgramRgbaToYuv420(
        ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'disp',
          ),
          width: w,
          height: h,
          rgba: rgba,
        ),
      );
      final display = media.previewProgramYuv420(yuv, maxLongEdge: 0);
      expect(display.width, w);
      expect(display.height, h);
      expect(display.rgba.length, w * h * 4);
    },
  );

  test(
    'compositor with native converter returns same planes as converting post-LUT RGBA',
    () async {
      final lib = _mediaLibrary();
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 's1-prog-yuv420-comp'),
      );
      addTearDown(media.close);

      const w = 8;
      const h = 4;
      final red = Uint8List(w * h * 4);
      for (var i = 0; i < red.length; i += 4) {
        red[i] = 255;
        red[i + 1] = 0;
        red[i + 2] = 0;
        red[i + 3] = 255;
      }
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (_) => ProgramFramePixels(
          frame: const ProgramFrame(
            deliveryFrameIndex: 0,
            effectEvaluationId: 'red',
          ),
          width: w,
          height: h,
          rgba: red,
        ),
        rgbaToYuv420: media.convertProgramRgbaToYuv420,
      );
      final input = ProgramCompositorInput(
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );
      final rgba = await compositor.composePixels(input);
      final yuv = await compositor.composeProgramYuv420(input);
      final direct = media.convertProgramRgbaToYuv420(rgba);
      expect(yuv.y, equals(direct.y));
      expect(yuv.u, equals(direct.u));
      expect(yuv.v, equals(direct.v));
    },
  );
}
