import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  group('deliveryFrameIndexForOutputFrame', () {
    test('same rate maps 1:1', () {
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 7,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(30, 1),
        ),
        7,
      );
    });

    test('higher output fps copies delivery frames (30 -> 60)', () {
      // t=k/60; n = floor(k * 30/60) = floor(k/2)
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 0,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(60, 1),
        ),
        0,
      );
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 1,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(60, 1),
        ),
        0,
      );
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 2,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(60, 1),
        ),
        1,
      );
    });

    test('lower output fps drops delivery frames (30 -> 15)', () {
      // n = floor(k * 30/15) = floor(2k)
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 0,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(15, 1),
        ),
        0,
      );
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 1,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(15, 1),
        ),
        2,
      );
      expect(
        deliveryFrameIndexForOutputFrame(
          outputFrame: 2,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(15, 1),
        ),
        4,
      );
    });

    test('keeps NTSC sequence rational (30000/1001)', () {
      final n = deliveryFrameIndexForOutputFrame(
        outputFrame: 1001,
        sequenceFps: const ExportRational(30000, 1001),
        outputFps: const ExportRational(30, 1),
      );
      // t = 1001/30; n = floor(t * 30000/1001) = floor(1001/30 * 30000/1001) = floor(1000) = 1000
      expect(n, 1000);
    });
  });

  group('outputFrameCountKeepingDuration', () {
    test('same duration in output ticks for integer rates', () {
      // 2s at 30fps = 60 delivery frames -> 2s at 60fps = 120
      expect(
        outputFrameCountKeepingDuration(
          sequenceFrameCount: 60,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(60, 1),
        ),
        120,
      );
      expect(
        outputFrameCountKeepingDuration(
          sequenceFrameCount: 60,
          sequenceFps: const ExportRational(30, 1),
          outputFps: const ExportRational(15, 1),
        ),
        30,
      );
    });
  });

  group('fitProgramRgbaIntoOutput', () {
    Uint8List solid(int w, int h, int r, int g, int b, int a) {
      final out = Uint8List(w * h * 4);
      for (var i = 0; i < out.length; i += 4) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = a;
      }
      return out;
    }

    test('same aspect lower res is proportional shrink, no pad', () {
      final src = solid(4, 2, 255, 0, 0, 255);
      final out = fitProgramRgbaIntoOutput(
        sourceWidth: 4,
        sourceHeight: 2,
        sourceRgba: src,
        outputWidth: 2,
        outputHeight: 1,
      );
      expect(out.width, 2);
      expect(out.height, 1);
      expect(out.rgba[0], 255);
      expect(out.rgba[3], 255);
    });

    test('different aspect centers content on opaque black', () {
      // 2x2 white into 4x2 -> scale to 2x2, pad 1px left and right black
      final src = solid(2, 2, 255, 255, 255, 255);
      final out = fitProgramRgbaIntoOutput(
        sourceWidth: 2,
        sourceHeight: 2,
        sourceRgba: src,
        outputWidth: 4,
        outputHeight: 2,
      );
      expect(out.width, 4);
      expect(out.height, 2);
      // left pad black
      expect(
        [out.rgba[0], out.rgba[1], out.rgba[2], out.rgba[3]],
        [0, 0, 0, 255],
      );
      // content column 1 white
      expect(out.rgba[(0 * 4 + 1) * 4], 255);
      // right pad black
      expect(out.rgba[(0 * 4 + 3) * 4], 0);
      expect(out.rgba[(0 * 4 + 3) * 4 + 3], 255);
    });

    test('padAlpha 0 yields transparent letterbox pads (multi-track stack)', () {
      final src = solid(2, 2, 255, 255, 255, 255);
      final out = fitProgramRgbaIntoOutput(
        sourceWidth: 2,
        sourceHeight: 2,
        sourceRgba: src,
        outputWidth: 4,
        outputHeight: 2,
        padAlpha: 0,
      );
      // left pad transparent black
      expect(
        [out.rgba[0], out.rgba[1], out.rgba[2], out.rgba[3]],
        [0, 0, 0, 0],
      );
      // content still opaque white
      expect(out.rgba[(0 * 4 + 1) * 4], 255);
      expect(out.rgba[(0 * 4 + 1) * 4 + 3], 255);
      // default pad remains opaque for final canvas callers
      final opaque = fitProgramRgbaIntoOutput(
        sourceWidth: 2,
        sourceHeight: 2,
        sourceRgba: src,
        outputWidth: 4,
        outputHeight: 2,
      );
      expect(opaque.rgba[3], 255);
    });
  });

  group('resolveExportPostCompose', () {
    test('null selection keeps canvas and sequence fps', () {
      final r = resolveExportPostCompose(
        canvasWidth: 1920,
        canvasHeight: 1080,
        sequenceFps: const ExportRational(30, 1),
        sequenceFrameCount: 90,
        selection: const ExportOutputSelection.raw(),
      );
      expect(r.outputWidth, 1920);
      expect(r.outputHeight, 1080);
      expect(r.outputFps, const ExportRational(30, 1));
      expect(r.outputFrameCount, 90);
      expect(r.needsSizeRemap, isFalse);
      expect(r.needsFrameRateRemap, isFalse);
    });

    test('720p landscape from 1080p canvas remaps size only', () {
      final r = resolveExportPostCompose(
        canvasWidth: 1920,
        canvasHeight: 1080,
        sequenceFps: const ExportRational(30, 1),
        sequenceFrameCount: 90,
        selection: ExportOutputSelection(
          resolution: ExportResolutionOption.p720,
        ),
      );
      expect((r.outputWidth, r.outputHeight), (1280, 720));
      expect(r.needsSizeRemap, isTrue);
      expect(r.needsFrameRateRemap, isFalse);
      expect(r.outputFrameCount, 90);
    });

    test(
      'portrait 1080p from 16:9 canvas remaps size with different aspect',
      () {
        final r = resolveExportPostCompose(
          canvasWidth: 1920,
          canvasHeight: 1080,
          sequenceFps: const ExportRational(25, 1),
          sequenceFrameCount: 50,
          selection: ExportOutputSelection(
            resolution: ExportResolutionOption.p1080,
            portrait: true,
            frameRate: ExportFrameRateOption.fps50,
          ),
        );
        expect((r.outputWidth, r.outputHeight), (1080, 1920));
        expect(r.outputFps, const ExportRational(50, 1));
        expect(r.needsSizeRemap, isTrue);
        expect(r.needsFrameRateRemap, isTrue);
        expect(r.outputFrameCount, 100);
      },
    );
  });

  group('h264LevelIdcForFrameSize', () {
    test(
      '1080p stays level 4.0 (40); 4K needs 5.1 (51); 2K needs 5.0 (50)',
      () {
        expect(h264LevelIdcForFrameSize(1920, 1080), 40);
        expect(h264LevelIdcForFrameSize(2560, 1440), 50);
        expect(h264LevelIdcForFrameSize(3840, 2160), 51);
      },
    );

    test('schema 8192x8192 is beyond H.264 MaxFS and returns null', () {
      expect(h264LevelIdcForFrameSize(8192, 8192), isNull);
    });
  });

  group('outputAudioSampleCountKeepingDuration', () {
    test('1s at 48 kHz becomes 44100 at 44.1 kHz', () {
      expect(
        outputAudioSampleCountKeepingDuration(
          programSampleCount: 48000,
          fromHz: 48000,
          toHz: 44100,
        ),
        44100,
      );
    });
  });
}
