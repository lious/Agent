import 'dart:io';
import 'dart:typed_data';

import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_offline_program_frame_export.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:test/test.dart';

/// Export must take its diagnostic RGBA and the final YUV420 program frame of
/// each delivery frame from ONE composition. The native source here changes
/// colour on every call, so a second composePixels per frame would make the
/// converted YUV420 differ from the diagnostic RGBA. Test double conversion
/// only; not a claim that preview and export are consistent.
void main() {
  test(
    'encodeS1 diagnostic RGBA and final YUV420 share one composition per frame',
    () async {
      const w = 16;
      const h = 8;
      var calls = 0;
      final compositor = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: (input) {
          calls++;
          final v = (calls * 37) & 0xff;
          final rgba = Uint8List(w * h * 4);
          for (var i = 0; i < w * h; i++) {
            rgba[i * 4] = v;
            rgba[i * 4 + 1] = (v + 11) & 0xff;
            rgba[i * 4 + 2] = (v + 23) & 0xff;
            rgba[i * 4 + 3] = 255;
          }
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'call-$calls',
            ),
            width: w,
            height: h,
            rgba: rgba,
          );
        },
        // Identity-ish plumbing convert: Y holds the R channel.
        rgbaToYuv420: (rgba) {
          final y = Uint8List(w * h);
          for (var i = 0; i < w * h; i++) {
            y[i] = rgba.rgba[i * 4];
          }
          final chroma = (w ~/ 2) * (h ~/ 2);
          return ProgramYuv420Pixels(
            frame: rgba.frame,
            width: w,
            height: h,
            y: y,
            u: Uint8List(chroma)..fillRange(0, chroma, 128),
            v: Uint8List(chroma)..fillRange(0, chroma, 128),
          );
        },
      );
      final root = Directory.systemTemp.createTempSync('s1-single-compose-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      const frames = 3;
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: frames,
        outputPath: '${root.path}/program.mp4',
        fpsNum: 30,
        fpsDen: 1,
        captureFrames: const [0, 1, 2],
      );
      expect(
        calls,
        frames,
        reason: 'each delivery frame must be composed once',
      );
      final yuv = result['preEncoderSamples'] as List;
      final diag = result['preEncoderRgbaDiagnostic'] as List;
      expect(yuv.length, frames);
      expect(diag.length, frames);
      for (var n = 0; n < frames; n++) {
        final ys = yuv[n] as Map;
        final ds = diag[n] as Map;
        expect(ys['stage'], 'program-yuv420-before-first-encode');
        final rgba = List<int>.from(ds['rgba'] as List);
        final y = List<int>.from(ys['y'] as List);
        for (var i = 0; i < w * h; i++) {
          expect(
            y[i],
            rgba[i * 4],
            reason:
                'frame $n: final YUV420 must derive from the diagnostic '
                'RGBA of the same composition',
          );
        }
      }
    },
  );
}
