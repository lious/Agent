import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Product write entry for file LUT (plan 2026-12-17). Linux only.
/// Does not rewrite SQLite snapshots; uses StudioWorkspace.setFileLut.

const _invertCube = '''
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

const _greenCube = '''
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

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

StudioWorkspace _open(Directory root, String lib) => StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'file-lut-write',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );

Future<void> _importDemo(StudioWorkspace w, Directory root) async {
  w.openDemo();
  final input = Platform.environment['STUDIO_TEST_VIDEO'];
  if (input != null && File(input).existsSync()) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(File(input)),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    return;
  }
  final clip = File('${root.path}/clip.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'lavfi',
    '-i', 'color=c=red:s=128x72:r=30:d=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an',
    clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  await w.importVideo(
    LocalFileGrant.fromUserSelection(clip),
    expectedRevision: w.current.revision,
    acknowledgeVideoOnly: true,
  );
}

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

/// encodeS1 final YUV420 -> display RGBA via native preview_pixels
/// (max_long_edge=0), the same conversion the product monitor uses.
ProgramFramePixels _displayOfCapturedYuv(NativeMedia media, Map cap) =>
    media.previewProgramYuv420(_yuvFromCapture(cap), maxLongEdge: 0);

CaptionCoverageForCaption? _coverageFromEnvFont() {
  final path = Platform.environment['STUDIO_CAPTION_FONT'];
  if (path == null || path.isEmpty || !File(path).existsSync()) return null;
  return coverageForCaptionFromFontBytes(
    fontBytes: File(path).readAsBytesSync(),
    fontRef: 'font:demo-latin',
  );
}

/// Monitor-equivalent display frame: S1ProgramCompositor final program
/// YUV420 (after file LUT and captions) -> preview_pixels(max_long_edge=0).
Future<ProgramFramePixels> _monitorDisplay(
  StudioWorkspace w,
  Map<String, dynamic> d, {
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
  );
  final yuv = await compositor.composeProgramYuv420(ProgramCompositorInput(
    snapshot: NormalizedTimelineSnapshot(
      mediaVersionsByClipId: const {},
      captionEntries: captionEntriesFromProjectJson(d),
      captionFonts: const [],
      clipGainsByClipId: const {},
      includeEmbeddedAudioInProgramAudio: false,
      fixedProjectJson: Map<String, dynamic>.from(d),
    ),
    deliveryFrameIndex: 0,
    limiterChoice: const ProgramLimiterChoice(enabled: false),
  ));
  return media.previewProgramYuv420(yuv, maxLongEdge: 0);
}

void _addCaption(StudioWorkspace w) {
  w.edit(
    SetCaptions(CaptionStore([
      CaptionCue('cap1', TimeRange(Q.of(0), Q.of(1)), 'WWWWWW'),
    ])),
    expectedRevision: w.current.revision,
  );
}

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];

  test('setFileLut via SDK writes effects; undo/redo; replace; lock rules', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
    }
    final root = Directory.systemTemp.createTempSync('sdk-file-lut-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final w = _open(root, lib);
    addTearDown(w.close);
    await _importDemo(w, root);

    w.setFileLut(_greenCube, expectedRevision: w.current.revision);
    var effects = w.current.toJson()['effects'] as List;
    var lut = effects.where((e) => isS2FileLutEffectType('${e['type']}')).toList();
    expect(lut, hasLength(1));
    expect(lut.single['parameters']['cubeText'], _greenCube);

    w.setFileLut(_invertCube, expectedRevision: w.current.revision);
    lut = (w.current.toJson()['effects'] as List)
        .where((e) => isS2FileLutEffectType('${e['type']}'))
        .toList();
    expect(lut, hasLength(1));
    expect(lut.single['parameters']['cubeText'], _invertCube);

    w.undo(expectedRevision: w.current.revision);
    lut = (w.current.toJson()['effects'] as List)
        .where((e) => isS2FileLutEffectType('${e['type']}'))
        .toList();
    expect(lut.single['parameters']['cubeText'], _greenCube);

    w.redo(expectedRevision: w.current.revision);
    lut = (w.current.toJson()['effects'] as List)
        .where((e) => isS2FileLutEffectType('${e['type']}'))
        .toList();
    expect(lut.single['parameters']['cubeText'], _invertCube);

    final eid = lut.single['id'] as String;
    w.removeFileLut(effectId: eid, expectedRevision: w.current.revision);
    expect(
      (w.current.toJson()['effects'] as List)
          .where((e) => isS2FileLutEffectType('${e['type']}')),
      isEmpty,
    );

    expect(
      () => w.setFileLut('LUT_1D_SIZE 2\n0 0 0\n',
          expectedRevision: w.current.revision),
      _code('S2_LUT_CUBE_INVALID'),
    );
  });

  test('video track lock FIELD_LOCKED; audio lock still allows setFileLut', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
    }
    final root = Directory.systemTemp.createTempSync('sdk-file-lut-lock-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final w = _open(root, lib);
    addTearDown(w.close);
    await _importDemo(w, root);

    final d = w.current.toJson();
    final seq = d['sequences'][0] as Map;
    final tracks = (seq['tracks'] as List).cast<Map>();
    final video = tracks.firstWhere((t) => t['kind'] == 'video');
    // No try/catch: a SetTrackState failure must fail the test, never
    // silently pass. The lock assertions below always execute.
    w.edit(
      SetTrackState(video['id'] as String, locked: true),
      expectedRevision: w.current.revision,
    );
    expect(
      ((w.current.toJson()['sequences'][0]['tracks'] as List)
              .cast<Map>()
              .firstWhere((t) => t['id'] == video['id']))['locked'],
      isTrue,
      reason: 'video track must actually be locked before the refusal check',
    );
    expect(
      () => w.setFileLut(_greenCube, expectedRevision: w.current.revision),
      _code('FIELD_LOCKED'),
    );
    w.edit(
      SetTrackState(video['id'] as String, locked: false),
      expectedRevision: w.current.revision,
    );
    // The demo project has no audio track; add one so the audio-lock
    // assertion always runs instead of being skipped.
    final seqNow = w.current.toJson()['sequences'][0] as Map;
    var nextOrder = 0;
    for (final t in (seqNow['tracks'] as List)) {
      final o = (t as Map)['order'] as int;
      if (o >= nextOrder) nextOrder = o + 1;
    }
    w.edit(
      AddTrack({
        'id': 'track-audio-file-lut',
        'sequenceId': seqNow['id'],
        'name': 'Audio file LUT lock',
        'kind': 'audio',
        'order': nextOrder,
        'locked': false,
        'muted': false,
        'solo': false,
        'syncLock': true,
        'targeted': false,
        'busId': seqNow['masterBusId'],
        'items': <Map<String, dynamic>>[],
      }),
      expectedRevision: w.current.revision,
    );
    final audio = (w.current.toJson()['sequences'][0]['tracks'] as List)
        .cast<Map>()
        .singleWhere((t) => t['kind'] == 'audio');
    w.edit(
      SetTrackState(audio['id'] as String, locked: true),
      expectedRevision: w.current.revision,
    );
    expect(
      ((w.current.toJson()['sequences'][0]['tracks'] as List)
              .cast<Map>()
              .firstWhere((t) => t['id'] == audio['id']))['locked'],
      isTrue,
    );
    w.setFileLut(_greenCube, expectedRevision: w.current.revision);
    expect(
      (w.current.toJson()['effects'] as List)
          .where((e) => isS2FileLutEffectType('${e['type']}')),
      hasLength(1),
      reason: 'locked audio track must not block setFileLut',
    );
  });

  test('product setFileLut: monitor vs encodeS1 preEncoder via preview_pixels 0-diff',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
    }
    final root = Directory.systemTemp.createTempSync('sdk-file-lut-pec-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });
    final w = _open(root, lib);
    addTearDown(w.close);
    await _importDemo(w, root);
    w.setFileLut(_invertCube, expectedRevision: w.current.revision);

    final preview = await w.previewTimelineAt(Q.of(0));
    final exported = await w.exportVideo(
      File('${root.path}/lut.mp4'),
      captureFrames: const [0],
    );
    final yuvCap = (exported['preEncoderSamples'] as List).single as Map;
    expect(yuvCap['stage'], 'program-yuv420-before-first-encode');
    expect(List<int>.from(yuvCap['y'] as List), isNotEmpty);

    // Real monitor vs encodeS1 comparison through the same native
    // preview_pixels (max_long_edge=0) display conversion the product
    // monitor uses (ProgramCompositorMonitor: composeProgramYuv420 ->
    // preview_pixels). previewTimelineAt returns the single-track program
    // RGBA after the file LUT, before RGBA->YUV420; it is put through the
    // same RGBA->YUV420 -> preview_pixels display conversion.
    final media = w.media!;
    final exportDisplay = _displayOfCapturedYuv(media, yuvCap);
    final previewYuv = media.convertProgramRgbaToYuv420(ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'preview-timeline-at',
      ),
      width: preview.width,
      height: preview.height,
      rgba: Uint8List.fromList(preview.rgba),
    ));
    final previewDisplay =
        media.previewProgramYuv420(previewYuv, maxLongEdge: 0);
    expect(previewDisplay.width, exportDisplay.width);
    expect(previewDisplay.height, exportDisplay.height);
    expect(
      previewDisplay.rgba,
      orderedEquals(exportDisplay.rgba),
      reason: 'previewTimelineAt display pixels must equal encodeS1 '
          'preEncoder display pixels (preview_pixels, max_long_edge=0)',
    );
    // Product monitor path equivalent (compositor final YUV420 -> display).
    final monitorDisplay = await _monitorDisplay(w, w.current.toJson());
    expect(
      monitorDisplay.rgba,
      orderedEquals(exportDisplay.rgba),
      reason: 'monitor display pixels must equal encodeS1 preEncoder '
          'display pixels (preview_pixels, max_long_edge=0)',
    );

    // Lossless: re-feed preEncoder YUV through qp0 and compare (record CRF).
    final y = Uint8List.fromList(List<int>.from(yuvCap['y'] as List));
    final u = Uint8List.fromList(List<int>.from(yuvCap['u'] as List));
    final v = Uint8List.fromList(List<int>.from(yuvCap['v'] as List));
    final w0 = yuvCap['width'] as int;
    final h0 = yuvCap['height'] as int;
    final planar = Uint8List.fromList([...y, ...u, ...v]);
    final raw = File('${root.path}/pre.yuv')..writeAsBytesSync(planar);
    final qp0 = File('${root.path}/qp0.mp4');
    final enc = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
      '-s', '${w0}x$h0', '-r', '30',
      '-color_primaries', 'bt709', '-color_trc', 'bt709',
      '-colorspace', 'bt709', '-color_range', 'tv',
      '-i', raw.path, '-frames:v', '1',
      '-c:v', 'libx264', '-qp', '0', '-pix_fmt', 'yuv420p',
      '-y', qp0.path,
    ]);
    expect(enc.exitCode, 0, reason: '${enc.stderr}');
    final dec = File('${root.path}/qp0.yuv');
    final d = await Process.run('ffmpeg', [
      '-v', 'error', '-i', qp0.path, '-frames:v', '1',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-y', dec.path,
    ]);
    expect(d.exitCode, 0, reason: '${d.stderr}');
    expect(dec.readAsBytesSync(), orderedEquals(planar));

    // Product default encode decode deltas — record only.
    final prodDec = File('${root.path}/prod.yuv');
    final pd = await Process.run('ffmpeg', [
      '-v', 'error', '-i', '${root.path}/lut.mp4', '-frames:v', '1',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-y', prodDec.path,
    ]);
    expect(pd.exitCode, 0, reason: '${pd.stderr}');
    final got = prodDec.readAsBytesSync();
    var maxY = 0, maxU = 0, maxV = 0;
    final ySize = w0 * h0;
    final cSize = (w0 ~/ 2) * (h0 ~/ 2);
    for (var i = 0; i < ySize; i++) {
      final dy = (got[i] - planar[i]).abs();
      if (dy > maxY) maxY = dy;
    }
    for (var i = 0; i < cSize; i++) {
      final du = (got[ySize + i] - planar[ySize + i]).abs();
      final dv = (got[ySize + cSize + i] - planar[ySize + cSize + i]).abs();
      if (du > maxU) maxU = du;
      if (dv > maxV) maxV = dv;
    }
    print('file-LUT product CRF23(default) maxAbsDelta Y/U/V='
        '$maxY/$maxU/$maxV (recorded only)');
  });

  test(
      'product setFileLut + project captions: LUT runs before captions; '
      'monitor vs encodeS1 display 0-diff', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
    }
    final root = Directory.systemTemp.createTempSync('sdk-file-lut-cap-');
    addTearDown(() { try { root.deleteSync(recursive: true); } catch (_) {} });

    // Without STUDIO_CAPTION_FONT (and no project fontRefs) the product must
    // keep honestly refusing captions: S1_CAPTIONS_UNSUPPORTED.
    final coverage = _coverageFromEnvFont();
    if (coverage == null) {
      final w = _open(root, lib);
      addTearDown(w.close);
      await _importDemo(w, root);
      w.setFileLut(_greenCube, expectedRevision: w.current.revision);
      _addCaption(w);
      await expectLater(
        w.exportVideo(
          File('${root.path}/nofont.mp4'),
          captureFrames: const [0],
        ),
        _code('S1_CAPTIONS_UNSUPPORTED'),
      );
      return;
    }

    Future<Map> run({
      required bool lut,
      required bool captions,
      required String name,
    }) async {
      final sub = Directory('${root.path}/${name}')..createSync();
      final w = _open(sub, lib);
      try {
        await _importDemo(w, sub);
        if (lut) {
          w.setFileLut(_greenCube, expectedRevision: w.current.revision);
        }
        if (captions) _addCaption(w);
        final exported = await w.exportVideo(
          File('${sub.path}/out.mp4'),
          captureFrames: const [0],
        );
        final yuvCap =
            (exported['preEncoderSamples'] as List).single as Map;
        final diag =
            (exported['preEncoderRgbaDiagnostic'] as List).single as Map;
        final exportDisplay = _displayOfCapturedYuv(w.media!, yuvCap);
        final monitorDisplay = await _monitorDisplay(
          w,
          w.current.toJson(),
          coverageForCaption: coverage,
        );
        return {
          'diag': List<int>.from(diag['rgba'] as List),
          'exportDisplay': List<int>.from(exportDisplay.rgba),
          'monitorDisplay': List<int>.from(monitorDisplay.rgba),
        };
      } finally {
        w.close();
      }
    }

    final lutCap =
        await run(lut: true, captions: true, name: 'lut-cap');
    final lutNoCap =
        await run(lut: true, captions: false, name: 'lut-nocap');
    final noLutCap =
        await run(lut: false, captions: true, name: 'nolut-cap');
    final noLutNoCap =
        await run(lut: false, captions: false, name: 'nolut-nocap');

    // Monitor vs encodeS1 final frame, both via preview_pixels: 0 diff.
    expect(
      lutCap['monitorDisplay'],
      orderedEquals(lutCap['exportDisplay'] as List<int>),
      reason: 'LUT + captions: monitor display must equal encodeS1 display',
    );

    final a = lutCap['diag'] as List<int>;
    final b = lutNoCap['diag'] as List<int>;
    final c = noLutCap['diag'] as List<int>;
    final e = noLutNoCap['diag'] as List<int>;
    expect(a.length, b.length);
    expect(a.length, c.length);
    expect(a.length, e.length);

    bool same(List<int> x, List<int> y, int i) =>
        x[i] == y[i] && x[i + 1] == y[i + 1] && x[i + 2] == y[i + 2];

    // Caption pixels: changed by drawing captions on the LUT frame.
    final captionPx = <int>[];
    for (var i = 0; i < a.length; i += 4) {
      if (!same(a, b, i)) captionPx.add(i);
    }
    expect(captionPx, isNotEmpty, reason: 'captions must be drawn');

    // Background pixels: untouched by captions both with and without LUT.
    var background = 0;
    var backgroundChangedByLut = 0;
    for (var i = 0; i < a.length; i += 4) {
      if (!same(a, b, i) || !same(c, e, i)) continue;
      background++;
      if (!same(b, e, i)) backgroundChangedByLut++;
      // all-green LUT: background becomes pure green.
      expect([b[i], b[i + 1], b[i + 2]], [0, 255, 0]);
    }
    expect(background, greaterThan(0));
    expect(
      backgroundChangedByLut,
      greaterThan(0),
      reason: 'background picture must be rewritten by the LUT',
    );

    // LUT before captions: caption pixels keep the colour they have without
    // any LUT (not rewritten by the all-green LUT).
    var captionSameAsNoLut = 0;
    for (final i in captionPx) {
      if (same(a, c, i)) captionSameAsNoLut++;
    }
    expect(
      captionSameAsNoLut,
      captionPx.length,
      reason: 'caption pixels must not be rewritten by the file LUT',
    );
    final fullGlyph = captionPx
        .where((i) => a[i] == 255 && a[i + 1] == 255 && a[i + 2] == 255)
        .length;
    expect(fullGlyph, greaterThan(0),
        reason: 'white caption fill must survive the green LUT');
    print('file-LUT + captions: captionPx=${captionPx.length} '
        'whiteFill=${fullGlyph} background=${background} '
        'backgroundChangedByLut=${backgroundChangedByLut}');
  });
}
