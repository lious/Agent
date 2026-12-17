import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_offline_program_frame_export.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

ProgramFramePixels _frameForIndex({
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

void main() {
  test(
    'encodeS1 applies size/fps on uncompressed program frames before first encode',
    () async {
      // 64x36 → 32x18 is true same-aspect (16:9) even shrink; fps 60→30.
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: (input) {
          // Distinct color per delivery frame so fps remap can be spotted.
          final i = input.deliveryFrameIndex;
          return _frameForIndex(
            index: i,
            width: 64,
            height: 36,
            r: (40 + i * 40).clamp(0, 255),
            g: 20,
            b: 200,
          );
        },
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
      );
      final root = Directory.systemTemp.createTempSync('s1-post-compose-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/mapped.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'rev-a'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 4, // sequence delivery frames at 60fps
        outputPath: out,
        fpsNum: 60,
        fpsDen: 1,
        outputSelection: ExportOutputSelection(
          resolution: ExportResolutionOption.custom,
          customWidth: 32,
          customHeight: 18,
          frameRate: ExportFrameRateOption.fps30,
        ),
      );

      expect(File(out).existsSync(), isTrue);
      // Comparison size is remapped 32x18, not canvas 64x36.
      expect(result['width'], 32);
      expect(result['height'], 18);
      expect(result['frameCount'], 2); // 4 @60 → 2 @30
      expect(result['fps'], {'n': 30, 'd': 1});
      expect(
        result['encoderNote'],
        contains('before first encode'),
      );
      expect(result['postComposeRemap'], isTrue);
      expect(result['videoReencodedAfterCompose'], isNot(isTrue));
      expect(result['yuv420SizeRemap'], 'same-aspect-proportional-shrink');

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height,r_frame_rate,nb_frames',
        '-of',
        'default=nw=1',
        out,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final text = probe.stdout as String;
      expect(text, contains('width=32'));
      expect(text, contains('height=18'));
      expect(text, contains('r_frame_rate=30/1'));
    },
  );

  test(
    'encodeS1 different aspect pads near-black without second video encode '
    '(compare at output 10x18; letterbox separately booked)',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 32,
        canvasHeight: 18,
        nativeFrameSource: (input) {
          return _frameForIndex(
            index: input.deliveryFrameIndex,
            width: 32,
            height: 18,
            r: 255,
            g: 255,
            b: 255,
          );
        },
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
      );
      final root = Directory.systemTemp.createTempSync('s1-pad-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/portrait.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'rev-a'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 1,
        outputPath: out,
        fpsNum: 30,
        fpsDen: 1,
        outputSelection: ExportOutputSelection(
          resolution: ExportResolutionOption.custom,
          customWidth: 10,
          customHeight: 18,
        ),
      );
      expect(result['width'], 10);
      expect(result['height'], 18);
      expect(result['postComposeRemap'], isTrue);
      expect(result['videoReencodedAfterCompose'], isNot(isTrue));
      expect(result['yuv420SizeRemap'], 'different-aspect-fit-black-pad');

      final raw = '${root.path}/frame.rgba';
      final dec = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        out,
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-y',
        raw,
      ]);
      expect(dec.exitCode, 0, reason: '${dec.stderr}');
      final bytes = File(raw).readAsBytesSync();
      expect(bytes.length, 10 * 18 * 4);
      // top-left pad: near-black after YUV420 fit; H.264 may bleed a few codes.
      expect(bytes[0], lessThan(16));
      expect(bytes[1], lessThan(16));
      expect(bytes[2], lessThan(16));
      expect(bytes[3], 255);
      final cx = 5, cy = 9;
      final ci = (cy * 10 + cx) * 4;
      expect(bytes[ci], greaterThan(200));
      expect(bytes[ci + 1], greaterThan(200));
      expect(bytes[ci + 2], greaterThan(200));
      expect(bytes[ci + 3], 255);
    },
  );

  test(
    'encodeS1 odd output width refuses PROGRAM_FRAME_ODD_DIMENSION (Q3)',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 32,
        canvasHeight: 18,
        nativeFrameSource: (input) {
          return _frameForIndex(
            index: input.deliveryFrameIndex,
            width: 32,
            height: 18,
            r: 255,
            g: 255,
            b: 255,
          );
        },
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
      );
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor,
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {'c1': 'rev-a'},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          frameCount: 1,
          outputPath: '/tmp/unused-yuv420-odd-output.mp4',
          fpsNum: 30,
          fpsDen: 1,
          outputSelection: ExportOutputSelection(
            resolution: ExportResolutionOption.custom,
            customWidth: 15,
            customHeight: 18,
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
}


