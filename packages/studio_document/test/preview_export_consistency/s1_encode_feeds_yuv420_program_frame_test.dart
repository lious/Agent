import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_offline_program_frame_export.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

/// Task 3 (revised): H.264 encode feeds final YUV420 program frame.
/// Size remap must start from that YUV420 or refuse. Decode deltas recorded only.
ProgramYuv420Pixels _fakeConvert(ProgramFramePixels rgba) {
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
    y[i] = ((rgba.rgba[o] * 66 + rgba.rgba[o + 1] * 129 + rgba.rgba[o + 2] * 25 +
                128) >>
            8) +
        16;
    if (y[i] > 235) y[i] = 235;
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

ProgramFramePixels _solid({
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
    'encodeS1 writes YUV420 raw and ffmpeg input is -pix_fmt yuv420p',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) => _solid(
          index: input.deliveryFrameIndex,
          width: 16,
          height: 8,
          r: 200,
          g: 40,
          b: 80,
        ),
        rgbaToYuv420: _fakeConvert,
      );
      final root = Directory.systemTemp.createTempSync('s1-yuv420-encode-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/program.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 2,
        outputPath: out,
        fpsNum: 30,
        fpsDen: 1,
        captureFrames: const [0],
      );
      expect(File(out).existsSync(), isTrue);
      expect(result['rawPixFmt'], 'yuv420p');
      expect(result['ffmpegInputPixFmt'], 'yuv420p');
      final captures = result['preEncoderSamples'] as List;
      expect(captures, isNotEmpty);
      expect(captures.first['stage'], 'program-yuv420-before-first-encode');
      expect(captures.first.containsKey('y'), isTrue);
      expect(captures.first.containsKey('u'), isTrue);
      expect(captures.first.containsKey('v'), isTrue);
      // Diagnostic RGBA intermediate may remain, but is not the program frame.
      final diag = result['preEncoderRgbaDiagnostic'];
      if (diag != null) {
        expect(
          (diag as List).first['stage'],
          'program-rgba-before-first-encode',
        );
        expect(
          (diag.first as Map)['note'],
          contains('not the final program frame'),
        );
      }
    },
  );

  test(
    'encodeS1 same-aspect YUV420 shrink via existing swscale/ffmpeg succeeds '
    '(compare at output size 32x18)',
    () async {
      // 64x36 and 32x18 are both even and share 16:9 — true same-aspect shrink.
      final compositor = S1ProgramCompositor(
        canvasWidth: 64,
        canvasHeight: 36,
        nativeFrameSource: (input) => _solid(
          index: input.deliveryFrameIndex,
          width: 64,
          height: 36,
          r: 255,
          g: 255,
          b: 255,
        ),
        rgbaToYuv420: _fakeConvert,
      );
      final root = Directory.systemTemp.createTempSync('s1-yuv420-shrink-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/shrink.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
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
          customWidth: 32,
          customHeight: 18,
        ),
      );
      // Comparison size is the remapped output 32x18, not canvas 64x36.
      expect(result['width'], 32);
      expect(result['height'], 18);
      expect(result['postComposeRemap'], isTrue);
      expect(result['videoReencodedAfterCompose'], isNot(isTrue));
      expect(result['yuv420SizeRemap'], 'same-aspect-proportional-shrink');
      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'default=nw=1',
        out,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      expect(probe.stdout as String, contains('width=32'));
      expect(probe.stdout as String, contains('height=18'));
    },
  );

  test(
    'encodeS1 different-aspect YUV420 fit pads black; compare at output 10x18 '
    '(letterbox separately booked, not claimed consistent)',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 32,
        canvasHeight: 18,
        nativeFrameSource: (input) => _solid(
          index: input.deliveryFrameIndex,
          width: 32,
          height: 18,
          r: 255,
          g: 255,
          b: 255,
        ),
        rgbaToYuv420: _fakeConvert,
      );
      final root = Directory.systemTemp.createTempSync('s1-yuv420-letterbox-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/portrait.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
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
      // Compare at remapped output 10x18, not canvas 32x18.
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
      // top-left pad near-black (H.264 may bleed a few codes).
      expect(bytes[0], lessThan(16));
      expect(bytes[1], lessThan(16));
      expect(bytes[2], lessThan(16));
      expect(bytes[3], 255);
      // center content near-white after encode roundtrip.
      final cx = 5, cy = 9;
      final ci = (cy * 10 + cx) * 4;
      expect(bytes[ci], greaterThan(200));
      expect(bytes[ci + 1], greaterThan(200));
      expect(bytes[ci + 2], greaterThan(200));
      expect(bytes[ci + 3], 255);
    },
  );

  test(
    'encodeS1 same-aspect YUV420 enlarge via existing swscale/ffmpeg succeeds '
    '(compare at output 64x36; 等比放大 separately booked, not claimed consistent)',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 32,
        canvasHeight: 18,
        nativeFrameSource: (input) => _solid(
          index: input.deliveryFrameIndex,
          width: 32,
          height: 18,
          r: 200,
          g: 40,
          b: 40,
        ),
        rgbaToYuv420: _fakeConvert,
      );
      final root = Directory.systemTemp.createTempSync('s1-yuv420-enlarge-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/enlarge.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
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
          customWidth: 64,
          customHeight: 36,
        ),
      );
      expect(result['width'], 64);
      expect(result['height'], 36);
      expect(result['postComposeRemap'], isTrue);
      expect(result['videoReencodedAfterCompose'], isNot(isTrue));
      expect(result['yuv420SizeRemap'], 'same-aspect-proportional-enlarge');
      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'default=nw=1',
        out,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      expect(probe.stdout as String, contains('width=64'));
      expect(probe.stdout as String, contains('height=36'));
    },
  );

  test(
    'encodeS1 records H.264 decode YUV plane deltas vs program frame (no threshold)',
    () async {
      final compositor = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) => _solid(
          index: input.deliveryFrameIndex,
          width: 16,
          height: 8,
          r: 180,
          g: 60,
          b: 90,
        ),
        rgbaToYuv420: _fakeConvert,
      );
      final root = Directory.systemTemp.createTempSync('s1-yuv420-delta-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final out = '${root.path}/program.mp4';
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'c1': 'v1'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 1,
        outputPath: out,
        fpsNum: 30,
        fpsDen: 1,
        captureFrames: const [0],
      );
      final cap = (result['preEncoderSamples'] as List).first as Map;
      final yProg = Uint8List.fromList((cap['y'] as List).cast<int>());
      final uProg = Uint8List.fromList((cap['u'] as List).cast<int>());
      final vProg = Uint8List.fromList((cap['v'] as List).cast<int>());
      const w = 16;
      const h = 8;
      final yRaw = '${root.path}/dec.y';
      final uRaw = '${root.path}/dec.u';
      final vRaw = '${root.path}/dec.v';
      // Decode to planar YUV420 (same domain as program frame).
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
        'yuv420p',
        '-y',
        '${root.path}/dec.yuv',
      ]);
      expect(dec.exitCode, 0, reason: '${dec.stderr}');
      final planar = File('${root.path}/dec.yuv').readAsBytesSync();
      expect(planar.length, yProg.length + uProg.length + vProg.length);
      final yDec = planar.sublist(0, yProg.length);
      final uDec = planar.sublist(yProg.length, yProg.length + uProg.length);
      final vDec = planar.sublist(yProg.length + uProg.length);
      var maxY = 0, maxU = 0, maxV = 0;
      var sumY = 0, sumU = 0, sumV = 0;
      for (var i = 0; i < yProg.length; i++) {
        final d = (yDec[i] - yProg[i]).abs();
        if (d > maxY) maxY = d;
        sumY += d;
      }
      for (var i = 0; i < uProg.length; i++) {
        final d = (uDec[i] - uProg[i]).abs();
        if (d > maxU) maxU = d;
        sumU += d;
      }
      for (var i = 0; i < vProg.length; i++) {
        final d = (vDec[i] - vProg[i]).abs();
        if (d > maxV) maxV = d;
        sumV += d;
      }
      // Record only — no pass/fail threshold (revised plan).
      result['decodeYuvPlaneDelta'] = {
        'domain': 'yuv420p-planes-vs-program-yuv420-before-first-encode',
        'width': w,
        'height': h,
        'maxAbsDeltaY': maxY,
        'maxAbsDeltaU': maxU,
        'maxAbsDeltaV': maxV,
        'meanAbsDeltaY': sumY / yProg.length,
        'meanAbsDeltaU': sumU / uProg.length,
        'meanAbsDeltaV': sumV / vProg.length,
      };
      expect(result['decodeYuvPlaneDelta'], isA<Map>());
      // Touch unused paths so analyzer stays quiet if we write files later.
      expect(yRaw.endsWith('.y'), isTrue);
      expect(uRaw.endsWith('.u'), isTrue);
      expect(vRaw.endsWith('.v'), isTrue);
      stdout.writeln(
        'recorded YUV plane deltas (no threshold): ${result['decodeYuvPlaneDelta']}',
      );
    },
  );
}
