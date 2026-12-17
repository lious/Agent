import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:test/test.dart';

/// Plan 2026-12-17 size-remap enlarge/letterbox M1–M8 (Linux).
/// Preview/export remain inconsistent; results are Linux-only.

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

Future<Uint8List> _referenceRemap({
  required Uint8List planar,
  required int inW,
  required int inH,
  required int outW,
  required int outH,
  required Directory root,
}) async {
  final rawIn = File('${root.path}/ref-in.yuv')..writeAsBytesSync(planar);
  final rawOut = File('${root.path}/ref-out.yuv');
  final vf =
      "scale=w='trunc(min($outW/iw\\,$outH/ih)*iw/2)*2':"
      "h='trunc(min($outW/iw\\,$outH/ih)*ih/2)*2':"
      'flags=bilinear:in_color_matrix=bt709:out_color_matrix=bt709,'
      "pad=$outW:$outH:x='trunc((ow-iw)/4)*2':y='trunc((oh-ih)/4)*2':"
      'color=black';
  final scale = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
    '-s', '${inW}x$inH', '-framerate', '30/1',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-i', rawIn.path,
    '-frames:v', '1',
    '-vf', vf,
    '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
    '-y', rawOut.path,
  ]);
  expect(scale.exitCode, 0, reason: '${scale.stderr}');
  return rawOut.readAsBytesSync();
}

({Uint8List y, Uint8List u, Uint8List v}) _planes(Uint8List planar, int w, int h) {
  final ySize = w * h;
  final cSize = (w ~/ 2) * (h ~/ 2);
  return (
    y: planar.sublist(0, ySize),
    u: planar.sublist(ySize, ySize + cSize),
    v: planar.sublist(ySize + cSize, ySize + cSize + cSize),
  );
}

int _maxAbs(Uint8List a, Uint8List b) {
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

Future<Map<String, dynamic>> _encode({
  required int canvasW,
  required int canvasH,
  required int outW,
  required int outH,
  required String outPath,
  ExportPreset preset = ExportPreset.h264,
  List<Map<String, dynamic>> captionEntries = const [],
  CaptionGlyphCoverage? Function({
    required String captionId,
    required String text,
    required CaptionCanvas canvas,
    required CaptionMotionFrame motion,
  })? coverageForCaption,
}) {
  final compositor = S1ProgramCompositor(
    canvasWidth: canvasW,
    canvasHeight: canvasH,
    nativeFrameSource: (input) => _solid(
      index: input.deliveryFrameIndex,
      width: canvasW,
      height: canvasH,
      r: 255,
      g: 255,
      b: 255,
    ),
    rgbaToYuv420: _fakeConvert,
    coverageForCaption: coverageForCaption,
    sequenceFps: FrameRate(30, 1),
  );
  return encodeS1ProgramFrameSequence(
    compositor: compositor,
    snapshot: NormalizedTimelineSnapshot(
      mediaVersionsByClipId: const {'c1': 'v1'},
      captionEntries: captionEntries,
      captionFonts: const [],
      clipGainsByClipId: const {},
      includeEmbeddedAudioInProgramAudio: false,
    ),
    frameCount: 1,
    outputPath: outPath,
    fpsNum: 30,
    fpsDen: 1,
    preset: preset,
    captureFrames: const [0],
    outputSelection: ExportOutputSelection(
      resolution: ExportResolutionOption.custom,
      customWidth: outW,
      customHeight: outH,
    ),
  );
}

void _assertPadBlack(Uint8List y, Uint8List u, Uint8List v, int w, int h, {
  required bool letterbox,
}) {
  // Content is centered after even-fit scale. Assert edge pad samples.
  if (letterbox) {
    // top row should be pad
    for (var x = 0; x < w; x++) {
      expect(y[x], 16, reason: 'pad Y top x=$x');
    }
    for (var i = 0; i < (w ~/ 2); i++) {
      expect(u[i], 128, reason: 'pad U top');
      expect(v[i], 128, reason: 'pad V top');
    }
  } else {
    // pillarbox: left column
    for (var row = 0; row < h; row++) {
      expect(y[row * w], 16, reason: 'pad Y left row=$row');
    }
    for (var row = 0; row < h ~/ 2; row++) {
      expect(u[row * (w ~/ 2)], 128, reason: 'pad U left');
      expect(v[row * (w ~/ 2)], 128, reason: 'pad V left');
    }
  }
}

void main() {
  test('M1 same-aspect shrink: postRemap matches reference 0-diff', () async {
    final root = Directory.systemTemp.createTempSync('m1-shrink-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final result = await _encode(
      canvasW: 64, canvasH: 36, outW: 32, outH: 18,
      outPath: '${root.path}/m1.mp4',
    );
    expect(result['yuv420SizeRemap'], 'same-aspect-proportional-shrink');
    expect(result['width'], 32);
    expect(result['height'], 18);
    final post = (result['postRemapPreEncoderSamples'] as List).single as Map;
    expect(post['stage'], 'program-yuv420-post-remap-before-first-encode');
    expect(post['width'], 32);
    expect(post['height'], 18);
    final pre = (result['preEncoderSamples'] as List).single as Map;
    expect(pre['width'], 64);
    expect(pre['height'], 36);
    final prePlanar = Uint8List.fromList([
      ...List<int>.from(pre['y'] as List),
      ...List<int>.from(pre['u'] as List),
      ...List<int>.from(pre['v'] as List),
    ]);
    final ref = await _referenceRemap(
      planar: prePlanar, inW: 64, inH: 36, outW: 32, outH: 18, root: root,
    );
    final got = Uint8List.fromList([
      ...List<int>.from(post['y'] as List),
      ...List<int>.from(post['u'] as List),
      ...List<int>.from(post['v'] as List),
    ]);
    expect(got, orderedEquals(ref));
  });

  test('M2 same-aspect enlarge: postRemap 0-diff + lossless decode 0-diff', () async {
    final root = Directory.systemTemp.createTempSync('m2-enlarge-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final out = '${root.path}/m2.mp4';
    final result = await _encode(
      canvasW: 32, canvasH: 18, outW: 64, outH: 36, outPath: out,
    );
    expect(result['yuv420SizeRemap'], 'same-aspect-proportional-enlarge');
    final post = (result['postRemapPreEncoderSamples'] as List).single as Map;
    final pre = (result['preEncoderSamples'] as List).single as Map;
    final prePlanar = Uint8List.fromList([
      ...List<int>.from(pre['y'] as List),
      ...List<int>.from(pre['u'] as List),
      ...List<int>.from(pre['v'] as List),
    ]);
    final ref = await _referenceRemap(
      planar: prePlanar, inW: 32, inH: 18, outW: 64, outH: 36, root: root,
    );
    final got = Uint8List.fromList([
      ...List<int>.from(post['y'] as List),
      ...List<int>.from(post['u'] as List),
      ...List<int>.from(post['v'] as List),
    ]);
    expect(got, orderedEquals(ref));

    // Lossless re-encode of remapped plane (qp=0) decode must match reference.
    final lossless = File('${root.path}/m2-qp0.mp4');
    final enc = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-s', '64x36', '-r', '30',
      '-color_primaries', 'bt709', '-color_trc', 'bt709',
      '-colorspace', 'bt709', '-color_range', 'tv',
      '-i', File('${root.path}/ref-out.yuv').path,
      '-frames:v', '1',
      '-c:v', 'libx264', '-qp', '0', '-pix_fmt', 'yuv420p',
      '-y', lossless.path,
    ]);
    expect(enc.exitCode, 0, reason: '${enc.stderr}');
    final decYuv = File('${root.path}/m2-dec.yuv');
    final dec = await Process.run('ffmpeg', [
      '-v', 'error', '-i', lossless.path, '-frames:v', '1',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-y', decYuv.path,
    ]);
    expect(dec.exitCode, 0, reason: '${dec.stderr}');
    expect(decYuv.readAsBytesSync(), orderedEquals(ref));
  });

  test('M3 letterbox: pad Y=16/U=128/V=128 + postRemap 0-diff', () async {
    final root = Directory.systemTemp.createTempSync('m3-letterbox-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final result = await _encode(
      canvasW: 32, canvasH: 18, outW: 10, outH: 18,
      outPath: '${root.path}/m3.mp4',
    );
    expect(result['yuv420SizeRemap'], 'different-aspect-fit-black-pad');
    final post = (result['postRemapPreEncoderSamples'] as List).single as Map;
    final y = Uint8List.fromList(List<int>.from(post['y'] as List));
    final u = Uint8List.fromList(List<int>.from(post['u'] as List));
    final v = Uint8List.fromList(List<int>.from(post['v'] as List));
    _assertPadBlack(y, u, v, 10, 18, letterbox: true);
    final pre = (result['preEncoderSamples'] as List).single as Map;
    final prePlanar = Uint8List.fromList([
      ...List<int>.from(pre['y'] as List),
      ...List<int>.from(pre['u'] as List),
      ...List<int>.from(pre['v'] as List),
    ]);
    final ref = await _referenceRemap(
      planar: prePlanar, inW: 32, inH: 18, outW: 10, outH: 18, root: root,
    );
    final got = Uint8List.fromList([...y, ...u, ...v]);
    expect(got, orderedEquals(ref));
  });

  test('M4 pillarbox: pad Y=16/U=128/V=128 + postRemap 0-diff', () async {
    final root = Directory.systemTemp.createTempSync('m4-pillar-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final result = await _encode(
      canvasW: 18, canvasH: 32, outW: 32, outH: 18,
      outPath: '${root.path}/m4.mp4',
    );
    expect(result['yuv420SizeRemap'], 'different-aspect-fit-black-pad');
    final post = (result['postRemapPreEncoderSamples'] as List).single as Map;
    final y = Uint8List.fromList(List<int>.from(post['y'] as List));
    final u = Uint8List.fromList(List<int>.from(post['u'] as List));
    final v = Uint8List.fromList(List<int>.from(post['v'] as List));
    _assertPadBlack(y, u, v, 32, 18, letterbox: false);
    final pre = (result['preEncoderSamples'] as List).single as Map;
    final prePlanar = Uint8List.fromList([
      ...List<int>.from(pre['y'] as List),
      ...List<int>.from(pre['u'] as List),
      ...List<int>.from(pre['v'] as List),
    ]);
    final ref = await _referenceRemap(
      planar: prePlanar, inW: 18, inH: 32, outW: 32, outH: 18, root: root,
    );
    expect(Uint8List.fromList([...y, ...u, ...v]), orderedEquals(ref));
  });

  test('M5 odd output refuses PROGRAM_FRAME_ODD_DIMENSION', () async {
    final root = Directory.systemTemp.createTempSync('m5-odd-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    await expectLater(
      _encode(
        canvasW: 32, canvasH: 18, outW: 15, outH: 18,
        outPath: '${root.path}/m5.mp4',
      ),
      throwsA(isA<StudioException>().having(
        (e) => e.code, 'code', 'PROGRAM_FRAME_ODD_DIMENSION',
      )),
    );
    expect(File('${root.path}/m5.mp4').existsSync(), isFalse);
  });

  test('M6 enlarge with captions: content differs, pad stays 16/128/128', () async {
    final root = Directory.systemTemp.createTempSync('m6-cap-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    // Font premise: coverageForCaption provided (equivalent to fontRefs /
    // STUDIO_CAPTION_FONT path). Without it, product refuses
    // S1_CAPTIONS_UNSUPPORTED — covered separately below.
    CaptionGlyphCoverage? coverage({
      required String captionId,
      required String text,
      required CaptionCanvas canvas,
      required CaptionMotionFrame motion,
    }) {
      // 2x2 white glyph near center of content (not in pad after remap).
      return CaptionGlyphCoverage(
        coverage: Uint8List.fromList([255, 255, 255, 255]),
        width: 2,
        height: 2,
        originX: 14,
        originY: 8,
        fillR: 255,
        fillG: 0,
        fillB: 0,
      );
    }

    final withCap = await _encode(
      canvasW: 32, canvasH: 18, outW: 64, outH: 36,
      outPath: '${root.path}/m6-cap.mp4',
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
      coverageForCaption: coverage,
    );
    final noCap = await _encode(
      canvasW: 32, canvasH: 18, outW: 64, outH: 36,
      outPath: '${root.path}/m6-nocap.mp4',
    );
    final a = (withCap['postRemapPreEncoderSamples'] as List).single as Map;
    final b = (noCap['postRemapPreEncoderSamples'] as List).single as Map;
    final ay = Uint8List.fromList(List<int>.from(a['y'] as List));
    final by = Uint8List.fromList(List<int>.from(b['y'] as List));
    expect(_maxAbs(ay, by), greaterThan(0),
        reason: 'content region must differ with/without caption');
    // Pad corners still limited black on enlarge (no pad for same-aspect enlarge).
    // Use letterbox case for pad assertion:
    final letter = await _encode(
      canvasW: 32, canvasH: 18, outW: 10, outH: 18,
      outPath: '${root.path}/m6-letter.mp4',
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
      coverageForCaption: coverage,
    );
    final lp = (letter['postRemapPreEncoderSamples'] as List).single as Map;
    _assertPadBlack(
      Uint8List.fromList(List<int>.from(lp['y'] as List)),
      Uint8List.fromList(List<int>.from(lp['u'] as List)),
      Uint8List.fromList(List<int>.from(lp['v'] as List)),
      10,
      18,
      letterbox: true,
    );
  });

  test('M6 without font/coverage still refuses S1_CAPTIONS_UNSUPPORTED', () async {
    final root = Directory.systemTemp.createTempSync('m6-nofont-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    await expectLater(
      _encode(
        canvasW: 32, canvasH: 18, outW: 64, outH: 36,
        outPath: '${root.path}/m6-nofont.mp4',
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
        // no coverageForCaption → honest refuse
      ),
      throwsA(isA<StudioException>().having(
        (e) => e.code, 'code', 'S1_CAPTIONS_UNSUPPORTED',
      )),
    );
  });

  test('M7 CRF23 decode deltas recorded only (not allowed quantization)', () async {
    final root = Directory.systemTemp.createTempSync('m7-crf-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final out = '${root.path}/m7.mp4';
    final result = await _encode(
      canvasW: 32, canvasH: 18, outW: 64, outH: 36, outPath: out,
    );
    final post = (result['postRemapPreEncoderSamples'] as List).single as Map;
    final refY = Uint8List.fromList(List<int>.from(post['y'] as List));
    final refU = Uint8List.fromList(List<int>.from(post['u'] as List));
    final refV = Uint8List.fromList(List<int>.from(post['v'] as List));
    final dec = File('${root.path}/m7-dec.yuv');
    final run = await Process.run('ffmpeg', [
      '-v', 'error', '-i', out, '-frames:v', '1',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-y', dec.path,
    ]);
    expect(run.exitCode, 0, reason: '${run.stderr}');
    final planes = _planes(dec.readAsBytesSync(), 64, 36);
    final dy = _maxAbs(planes.y, refY);
    final du = _maxAbs(planes.u, refU);
    final dv = _maxAbs(planes.v, refV);
    // Record only — do not assert against a pass threshold.
    print('M7 CRF23(default libx264) maxAbsDelta Y/U/V = $dy/$du/$dv '
        '(recorded only; not allowed quantization)');
    expect(dy + du + dv, greaterThanOrEqualTo(0));
  });

  test('M8 ProRes remains inconsistent (record format + deltas)', () async {
    final root = Directory.systemTemp.createTempSync('m8-prores-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final out = '${root.path}/m8.mov';
    final result = await _encode(
      canvasW: 32, canvasH: 18, outW: 10, outH: 18,
      outPath: out,
      preset: ExportPreset.prores,
    );
    expect(result['yuv420SizeRemap'], 'different-aspect-fit-black-pad');
    final probe = await Process.run('ffprobe', [
      '-v', 'error', '-select_streams', 'v:0',
      '-show_entries', 'stream=pix_fmt,codec_name',
      '-of', 'default=nw=1', out,
    ]);
    expect(probe.exitCode, 0, reason: '${probe.stderr}');
    final text = probe.stdout as String;
    print('M8 ProRes probe (continue booked inconsistent): $text');
    expect(text.contains('prores') || text.contains('yuv422'), isTrue);
  });
}
