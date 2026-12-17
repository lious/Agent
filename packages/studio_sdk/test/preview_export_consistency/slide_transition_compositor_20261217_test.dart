import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

import '../dissolve_fixture.dart';

/// G6 slide transition compositor (plan 2026-12-17). Linux only.
/// Preview/export remain inconsistent overall.

ProgramYuv420Pixels _yuvFromCapture(Map cap) => ProgramYuv420Pixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'encode-s1-pre-encoder',
      ),
      width: cap['width'] as int,
      height: cap['height'] as int,
      y: Uint8List.fromList(List<int>.from(cap['y'] as List)),
      u: Uint8List.fromList(List<int>.from(cap['u'] as List)),
      v: Uint8List.fromList(List<int>.from(cap['v'] as List)),
    );

Future<ProgramFramePixels> _monitorDisplay(
  StudioWorkspace w,
  Map<String, dynamic> d, {
  required int deliveryFrameIndex,
  CaptionCoverageForCaption? coverageForCaption,
}) async {
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    coverageForCaption: coverageForCaption,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => w.current,
      previewDocumentAt: w.previewTimelineDocumentAt,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
    rgbaToYuv420: media.convertProgramRgbaToYuv420,
    yuv420ToDisplayRgba: media.previewProgramYuv420,
    sequenceFps: FrameRate(seq['frameRate']['n'], seq['frameRate']['d']),
  );
  final yuv = await compositor.composeProgramYuv420(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      ),
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return media.previewProgramYuv420(yuv, maxLongEdge: 0);
}

CaptionCoverageForCaption? _coverageFromEnvFont() {
  final path = Platform.environment['STUDIO_CAPTION_FONT'];
  if (path == null || path.isEmpty || !File(path).existsSync()) return null;
  return coverageForCaptionFromFontBytes(
    fontBytes: File(path).readAsBytesSync(),
    fontRef: 'font:demo-latin',
  );
}

int _maxAbs(List<int> a, List<int> b) {
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/$id-db',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/$id-media',
    );

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];

  test('slide four directions: monitor vs encodeS1 0-diff; qp0 0/0/0; even cover',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
    }
    final root = Directory.systemTemp.createTempSync('slide-dirs-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    for (final direction in const ['left', 'right', 'up', 'down']) {
      final dir = Directory('${root.path}/$direction')..createSync();
      final w = _open(dir, lib, 'slide-$direction');
      addTearDown(w.close);
      await installDissolveFixture(w, dir);
      expect(w.media!.capabilities['slideTransitionCpuV1'], isTrue);

      final clips =
          w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      w.setSlideTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        direction: direction,
        expectedRevision: w.current.revision,
      );
      expect(slideTransitionEffects(w.current.toJson()), hasLength(1));
      expect(w.current.toJson()['transitions'], isEmpty);

      final graph = TimelineVideoGraph(w.current);
      final mid = graph.sample(Q.of(1));
      expect(mid.slide?.direction, direction);
      expect(mid.push, isNull);
      expect(mid.lumaWipe, isNull);

      final frames = const [24, 30, 35];
      final exported = await w.exportVideo(
        File('${dir.path}/out.mp4'),
        captureFrames: frames,
      );
      final samples = exported['preEncoderSamples'] as List;
      expect(samples, hasLength(frames.length));

      for (var i = 0; i < frames.length; i++) {
        final pre = samples[i] as Map;
        final encodeDisplay = w.media!.previewProgramYuv420(
          _yuvFromCapture(pre),
          maxLongEdge: 0,
        );
        final monitorDisplay = await _monitorDisplay(
          w,
          w.current.toJson(),
          deliveryFrameIndex: frames[i],
        );
        expect(
          encodeDisplay.rgba,
          orderedEquals(monitorDisplay.rgba),
          reason: '$direction frame=${frames[i]}',
        );
      }

      final pre = samples[1] as Map;
      final ww = pre['width'] as int;
      final hh = pre['height'] as int;
      final y = List<int>.from(pre['y'] as List);
      final u = List<int>.from(pre['u'] as List);
      final v = List<int>.from(pre['v'] as List);
      final planar = Uint8List(y.length + u.length + v.length)
        ..setAll(0, y)
        ..setAll(y.length, u)
        ..setAll(y.length + u.length, v);
      final raw = File('${dir.path}/pre.yuv')..writeAsBytesSync(planar);
      final qp0 = '${dir.path}/qp0.mp4';
      final enc = await Process.run('ffmpeg', [
        '-v', 'error',
        '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
        '-s', '${ww}x$hh', '-framerate', '30/1',
        '-i', raw.path,
        '-frames:v', '1',
        '-c:v', 'libx264', '-qp', '0', '-pix_fmt', 'yuv420p',
        '-y', qp0,
      ]);
      expect(enc.exitCode, 0, reason: '${enc.stderr}');
      final dec = File('${dir.path}/dec.yuv');
      final dr = await Process.run('ffmpeg', [
        '-v', 'error',
        '-i', qp0,
        '-frames:v', '1',
        '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
        '-y', dec.path,
      ]);
      expect(dr.exitCode, 0, reason: '${dr.stderr}');
      final dplanar = dec.readAsBytesSync();
      final ySize = ww * hh;
      final cSize = (ww ~/ 2) * (hh ~/ 2);
      expect(_maxAbs(dplanar.sublist(0, ySize), y), 0);
      expect(_maxAbs(dplanar.sublist(ySize, ySize + cSize), u), 0);
      expect(_maxAbs(dplanar.sublist(ySize + cSize, ySize + 2 * cSize), v), 0);

      final extent = (direction == 'left' || direction == 'right') ? ww : hh;
      final s = slideEvenDisplacement(p: 0.5, extent: extent);
      expect(s.isEven, isTrue);
      print('G6 slide $direction mid cover=$s qp0=0/0/0 monitor0diff=ok');
    }
  });

  test('slide mid frame != push mid frame (anti-regression)', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('slide-vs-push-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final ws = _open(Directory('${root.path}/s')..createSync(), lib, 's');
    final wp = _open(Directory('${root.path}/p')..createSync(), lib, 'p');
    addTearDown(ws.close);
    addTearDown(wp.close);
    await installDissolveFixture(ws, Directory('${root.path}/s'));
    await installDissolveFixture(wp, Directory('${root.path}/p'));
    final cs =
        ws.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final cp =
        wp.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    ws.setSlideTransition(
      cs[0]['id'] as String,
      cs[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'left',
      expectedRevision: ws.current.revision,
    );
    wp.setPushTransition(
      cp[0]['id'] as String,
      cp[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'left',
      expectedRevision: wp.current.revision,
    );
    final es = await ws.exportVideo(
      File('${root.path}/slide.mp4'),
      captureFrames: const [30],
    );
    final ep = await wp.exportVideo(
      File('${root.path}/push.mp4'),
      captureFrames: const [30],
    );
    final ys = List<int>.from((es['preEncoderSamples'] as List).single['y'] as List);
    final yp = List<int>.from((ep['preEncoderSamples'] as List).single['y'] as List);
    expect(ys, isNot(orderedEquals(yp)),
        reason: 'slide mid must differ from push mid');
  });

  test('slide + captions: font 0-diff; no font S1_CAPTIONS_UNSUPPORTED',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('slide-cap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'slide-cap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setSlideTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetCaptions(CaptionStore([
        CaptionCue('cap1', TimeRange(Q.of(1), Q.of(1, 5)), 'SLIDE'),
      ])),
      expectedRevision: w.current.revision,
    );

    final coverage = _coverageFromEnvFont();
    if (coverage == null) {
      await expectLater(
        () => w.exportVideo(File('${root.path}/refuse.mp4')),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S1_CAPTIONS_UNSUPPORTED',
          ),
        ),
      );
      return;
    }

    final exported = await w.exportVideo(
      File('${root.path}/cap.mp4'),
      captureFrames: const [30],
    );
    final pre = (exported['preEncoderSamples'] as List).single as Map;
    final encodeDisplay = w.media!.previewProgramYuv420(
      _yuvFromCapture(pre),
      maxLongEdge: 0,
    );
    final monitorDisplay = await _monitorDisplay(
      w,
      w.current.toJson(),
      deliveryFrameIndex: 30,
      coverageForCaption: coverage,
    );
    expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
  });

  test('illegal direction + transitions kind:slide refuse', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('slide-refuse-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'slide-refuse');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    expect(
      () => w.setSlideTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'diagonal',
        expectedRevision: w.current.revision,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        ),
      ),
    );
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': const [],
        'transitions': [
          {'kind': 'slide'},
        ],
      }),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S2_TRANSITION_KIND_UNSUPPORTED',
        ),
      ),
    );
  });

  test('slide + file LUT: monitor vs encodeS1 0-diff', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('slide-lut-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'slide-lut');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setSlideTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      expectedRevision: w.current.revision,
    );
    const invertCube = '''
TITLE "invert-rgb"
LUT_3D_SIZE 2
1.0 1.0 1.0
0.0 1.0 1.0
1.0 0.0 1.0
0.0 0.0 1.0
1.0 1.0 0.0
0.0 1.0 0.0
1.0 0.0 0.0
0.0 0.0 0.0
''';
    w.setFileLut(invertCube, expectedRevision: w.current.revision);
    final exported = await w.exportVideo(
      File('${root.path}/lut.mp4'),
      captureFrames: const [30],
    );
    final pre = (exported['preEncoderSamples'] as List).single as Map;
    final encodeDisplay = w.media!.previewProgramYuv420(
      _yuvFromCapture(pre),
      maxLongEdge: 0,
    );
    final monitorDisplay = await _monitorDisplay(
      w,
      w.current.toJson(),
      deliveryFrameIndex: 30,
    );
    expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
  });

  test('slide does not alter A/V stream layout vs same project without slide', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('slide-audio-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final wa = _open(Directory('${root.path}/a')..createSync(), lib, 'a');
    final wb = _open(Directory('${root.path}/b')..createSync(), lib, 'b');
    addTearDown(wa.close);
    addTearDown(wb.close);
    await installDissolveFixture(wa, Directory('${root.path}/a'));
    await installDissolveFixture(wb, Directory('${root.path}/b'));
    final clips =
        wa.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    wa.setSlideTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      expectedRevision: wa.current.revision,
    );
    final outA = File('${root.path}/with.mp4');
    final outB = File('${root.path}/without.mp4');
    await wa.exportVideo(outA);
    await wb.exportVideo(outB);
    Future<String> probe(String path) async {
      final r = await Process.run('ffprobe', [
        '-v', 'error',
        '-show_entries', 'stream=codec_type',
        '-of', 'csv=p=0',
        path,
      ]);
      return (r.stdout as String).trim();
    }
    expect(await probe(outA.path), await probe(outB.path));
  });
}
