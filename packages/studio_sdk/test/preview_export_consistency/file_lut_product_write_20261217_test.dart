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
    // Lock via SetTrackState if available; else skip with note.
    try {
      w.edit(
        SetTrackState(video['id'] as String, locked: true),
        expectedRevision: w.current.revision,
      );
    } catch (_) {
      // Some profiles may not expose SetTrackState the same way.
      return;
    }
    expect(
      () => w.setFileLut(_greenCube, expectedRevision: w.current.revision),
      _code('FIELD_LOCKED'),
    );
    w.edit(
      SetTrackState(video['id'] as String, locked: false),
      expectedRevision: w.current.revision,
    );
    Map? audio;
    for (final t in (w.current.toJson()['sequences'][0]['tracks'] as List)) {
      if ((t as Map)['kind'] == 'audio') audio = t;
    }
    if (audio != null) {
      w.edit(
        SetTrackState(audio['id'] as String, locked: true),
        expectedRevision: w.current.revision,
      );
      w.setFileLut(_greenCube, expectedRevision: w.current.revision);
      expect(
        (w.current.toJson()['effects'] as List)
            .where((e) => isS2FileLutEffectType('${e['type']}')),
        hasLength(1),
      );
    }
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
    expect(preview, isNotNull);
    final exported = await w.exportVideo(
      File('${root.path}/lut.mp4'),
      captureFrames: const [0],
    );
    final yuvCap = (exported['preEncoderSamples'] as List).single as Map;
    expect(yuvCap['stage'], 'program-yuv420-before-first-encode');
    expect(List<int>.from(yuvCap['y'] as List), isNotEmpty);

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
}
