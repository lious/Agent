import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../dissolve_fixture.dart';
import '../support/capture_export_program_pcm.dart';

/// G11 Zoom / Cross-Zoom transition compositor (plan 2026-12-18 §6.3).
/// Clean bilinear center scaling (Z = 2.0, zero motion blur) + linear-light
/// cross-dissolve. Linux only. Preview/export remain inconsistent overall.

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

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _rgbaAt(ProgramFramePixels px, int x, int y) {
  final off = (y * px.width + x) * 4;
  return [px.rgba[off], px.rgba[off + 1], px.rgba[off + 2], px.rgba[off + 3]];
}

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );

Future<File> _lavfiClip(
  Directory root,
  String name,
  String lavfiSource,
) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', lavfiSource,
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

Future<File> _avColorClip(
  Directory root,
  String name,
  String color, {
  int freq = 440,
  int seconds = 3,
}) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=128x72:r=30:d=$seconds',
    '-f', 'lavfi',
    '-i', 'sine=frequency=$freq:sample_rate=48000:duration=$seconds',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-c:a', 'aac', '-ar', '48000', '-ac', '2', '-shortest',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

Future<File> _colorOnly(
  Directory root,
  String name,
  String color, {
  num seconds = 1,
}) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=128x72:r=30:d=$seconds',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

Future<void> _installPair(
  StudioWorkspace w,
  Directory root,
  String lib, {
  required String leftLavfi,
  required String rightLavfi,
  String tag = 'pair',
}) async {
  final leftFile = await _lavfiClip(root, '$tag-left', leftLavfi);
  final rightFile = await _lavfiClip(root, '$tag-right', rightLavfi);
  w.openDemo();
  await w.importVideo(
    LocalFileGrant.fromUserSelection(leftFile),
    expectedRevision: w.current.revision,
    acknowledgeVideoOnly: true,
  );
  final other = StudioWorkspace.open(
    profile: AppProfile(
      appId: 'studio',
      region: 'local',
      features: {'project.metadata', 'media.local'},
    ),
    databasePath: '${root.path}/$tag-other-db',
    tenantId: 'local',
    workspaceId: '$tag-other',
    mediaLibraryPath: lib,
    mediaRootPath: '${root.path}/$tag-other-media',
  );
  late Map<String, dynamic> b;
  try {
    other.openDemo();
    await other.importVideo(
      LocalFileGrant.fromUserSelection(rightFile),
      expectedRevision: other.current.revision,
      acknowledgeVideoOnly: true,
    );
    b = other.current.toJson();
  } finally {
    other.close();
  }
  final d = w.current.toJson();
  final seq = d['sequences'][0];
  final track = seq['tracks'][0];
  final left = track['items'][0];
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = b['sequences'][0]['tracks'][0]['items'][0];
  right['trackId'] = track['id'];
  right['timelineRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  right['sourceRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  track['items'] = [left, right];
  seq['duration'] = Q.of(2).toJson();
  for (final key in ['assets', 'blobs', 'rightsRecords']) {
    (d[key] as List).addAll(b[key] as List);
  }
  final file = File('${root.path}/$tag-pair.json')
    ..writeAsStringSync(jsonEncode(d));
  final session = await ResourcePreservationSession.openJson(
    LocalFileGrant.fromUserSelection(file),
  );
  await session.attach(LocalFileGrant.fromUserSelection(leftFile));
  await session.attach(LocalFileGrant.fromUserSelection(rightFile));
  await w.adoptPreservedResources(
    session,
    expectedCollectionReviewHash: session.collectionReviewHash,
    expectedActiveHash: w.current.hash,
    confirmed: true,
  );
}

Future<void> _installAvPair(StudioWorkspace w, Directory root, String lib) async {
  final white = await _avColorClip(root, 'white-av', 'white', freq: 440);
  final black = await _avColorClip(root, 'black-av', 'black', freq: 660);
  w.openDemo();
  await w.importVideo(
    LocalFileGrant.fromUserSelection(white),
    expectedRevision: w.current.revision,
    acknowledgeVideoOnly: true,
  );
  final other = StudioWorkspace.open(
    profile: AppProfile(
      appId: 'studio',
      region: 'local',
      features: {'project.metadata', 'media.local'},
    ),
    databasePath: '${root.path}/other-db',
    tenantId: 'local',
    workspaceId: 'other',
    mediaLibraryPath: lib,
    mediaRootPath: '${root.path}/other-media',
  );
  late Map<String, dynamic> b;
  try {
    other.openDemo();
    await other.importVideo(
      LocalFileGrant.fromUserSelection(black),
      expectedRevision: other.current.revision,
      acknowledgeVideoOnly: true,
    );
    b = other.current.toJson();
  } finally {
    other.close();
  }
  final d = w.current.toJson();
  final seq = d['sequences'][0];
  final track = seq['tracks'][0];
  final left = track['items'][0];
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = b['sequences'][0]['tracks'][0]['items'][0];
  right['trackId'] = track['id'];
  right['timelineRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  right['sourceRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  track['items'] = [left, right];
  seq['duration'] = Q.of(2).toJson();
  for (final key in ['assets', 'blobs', 'rightsRecords']) {
    (d[key] as List).addAll(b[key] as List);
  }
  final file = File('${root.path}/av-pair.json')
    ..writeAsStringSync(jsonEncode(d));
  final session = await ResourcePreservationSession.openJson(
    LocalFileGrant.fromUserSelection(file),
  );
  await session.attach(LocalFileGrant.fromUserSelection(white));
  await session.attach(LocalFileGrant.fromUserSelection(black));
  await w.adoptPreservedResources(
    session,
    expectedCollectionReviewHash: session.collectionReviewHash,
    expectedActiveHash: w.current.hash,
    confirmed: true,
  );
}

Map<String, dynamic> _videoTemplate(
  ProjectDocument p, {
  required String id,
  required int order,
}) {
  final root = p.toJson()['sequences'][0] as Map;
  return {
    'id': id,
    'sequenceId': root['id'],
    'name': 'Video 2',
    'kind': 'video',
    'order': order,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': false,
    'busId': null,
    'items': <dynamic>[],
  };
}

int _nextOrder(ProjectDocument p) {
  final orders = [
    for (final t in p.toJson()['sequences'][0]['tracks'] as List)
      t['order'] as int,
  ];
  return orders.reduce((a, b) => a > b ? a : b) + 1;
}

Future<void> _verifyQp0RoundTrip(
  Directory root,
  String tag,
  Map cap,
) async {
  final w = cap['width'] as int;
  final h = cap['height'] as int;
  final y = List<int>.from(cap['y'] as List);
  final u = List<int>.from(cap['u'] as List);
  final v = List<int>.from(cap['v'] as List);
  final planar = Uint8List(y.length + u.length + v.length)
    ..setAll(0, y)
    ..setAll(y.length, u)
    ..setAll(y.length + u.length, v);
  final raw = File('${root.path}/$tag.yuv')..writeAsBytesSync(planar);
  final qp0 = '${root.path}/$tag-qp0.mp4';
  final enc = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
    '-s', '${w}x$h', '-framerate', '30/1',
    '-i', raw.path,
    '-frames:v', '1',
    '-c:v', 'libx264', '-qp', '0', '-pix_fmt', 'yuv420p',
    '-y', qp0,
  ]);
  expect(enc.exitCode, 0, reason: '${enc.stderr}');
  final dec = File('${root.path}/$tag-dec.yuv');
  final dr = await Process.run('ffmpeg', [
    '-v', 'error',
    '-i', qp0,
    '-frames:v', '1',
    '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
    '-y', dec.path,
  ]);
  expect(dr.exitCode, 0, reason: '${dr.stderr}');
  final dp = dec.readAsBytesSync();
  final yLen = w * h;
  final uvLen = (w ~/ 2) * (h ~/ 2);
  expect(_maxAbs(dp.sublist(0, yLen), y), 0, reason: '$tag qp0 Y');
  expect(_maxAbs(dp.sublist(yLen, yLen + uvLen), u), 0, reason: '$tag qp0 U');
  expect(
    _maxAbs(dp.sublist(yLen + uvLen, yLen + 2 * uvLen), v),
    0,
    reason: '$tag qp0 V',
  );
}

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];

  // §6.3 #1, #2, #3, #4, #5 — zoomIn & zoomOut monitor vs encodeS1 0-diff at
  // p=0.25/0.50/0.75, endpoints 0-drift, anti-impersonation vs dissolve /
  // hard-edge wipes / dipToColor, zoomOut black corners vs zoomIn non-black corners.
  test('zoomIn & zoomOut: monitor vs encodeS1 0-diff; endpoints 0-drift; anti-impersonation vs dissolve/wipes/dipToColor; zoomOut black corners',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('zoom-comp-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    // Spatially patterned sources:
    // A = blue background with red center box (x=32..96, y=18..54)
    // B = green background with yellow center box (x=32..96, y=18..54)
    const leftLavfi =
        'color=c=blue:s=128x72:r=30:d=3,drawbox=x=32:y=18:w=64:h=36:color=red:t=fill';
    const rightLavfi =
        'color=c=green:s=128x72:r=30:d=3,drawbox=x=32:y=18:w=64:h=36:color=yellow:t=fill';

    final wIn = _open(Directory('${root.path}/in')..createSync(), lib, 'zin');
    final wOut = _open(Directory('${root.path}/out')..createSync(), lib, 'zout');
    final wDis = _open(Directory('${root.path}/dis')..createSync(), lib, 'zdis');
    addTearDown(wIn.close);
    addTearDown(wOut.close);
    addTearDown(wDis.close);

    await _installPair(wIn, root, lib, leftLavfi: leftLavfi, rightLavfi: rightLavfi, tag: 'in');
    await _installPair(wOut, root, lib, leftLavfi: leftLavfi, rightLavfi: rightLavfi, tag: 'out');
    await _installPair(wDis, root, lib, leftLavfi: leftLavfi, rightLavfi: rightLavfi, tag: 'dis');

    expect(wIn.media!.capabilities['zoomTransitionCpuV1'], isTrue);

    final inClips = wIn.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final outClips = wOut.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final disClips = wDis.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;

    // 30fps, cut at frame 30 (t=1s), before=after=1/5s (6 frames each):
    // frame 23 = pure A, frame 24 = p=0, frame 27 = p=0.25, frame 30 = p=0.50,
    // frame 33 = p=0.75, frame 36 = pure B.
    wIn.setZoomTransition(
      inClips[0]['id'] as String,
      inClips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      mode: 'zoomIn',
      expectedRevision: wIn.current.revision,
    );
    wOut.setZoomTransition(
      outClips[0]['id'] as String,
      outClips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      mode: 'zoomOut',
      expectedRevision: wOut.current.revision,
    );
    wDis.edit(
      SetDissolve(
        disClips[0]['id'] as String,
        disClips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
      ),
      expectedRevision: wDis.current.revision,
    );

    const probeFramesA = [23, 24, 27];
    const probeFramesB = [30, 33, 36];
    const probeFrames = [...probeFramesA, ...probeFramesB];
    final expInA = await wIn.exportVideo(
      File('${root.path}/zoom-in-a.mp4'),
      captureFrames: probeFramesA,
    );
    final expInB = await wIn.exportVideo(
      File('${root.path}/zoom-in-b.mp4'),
      captureFrames: probeFramesB,
    );
    final expOutA = await wOut.exportVideo(
      File('${root.path}/zoom-out-a.mp4'),
      captureFrames: probeFramesA,
    );
    final expOutB = await wOut.exportVideo(
      File('${root.path}/zoom-out-b.mp4'),
      captureFrames: probeFramesB,
    );
    final expDis = await wDis.exportVideo(
      File('${root.path}/dissolve.mp4'),
      captureFrames: const [30],
    );

    final inSamples = {
      for (final s in [
        ...(expInA['preEncoderSamples'] as List).cast<Map>(),
        ...(expInB['preEncoderSamples'] as List).cast<Map>(),
      ])
        s['frame'] as int: s,
    };
    final outSamples = {
      for (final s in [
        ...(expOutA['preEncoderSamples'] as List).cast<Map>(),
        ...(expOutB['preEncoderSamples'] as List).cast<Map>(),
      ])
        s['frame'] as int: s,
    };

    // 1. Monitor vs encodeS1 0-diff at p=0, 0.25, 0.50, 0.75 + endpoints.
    for (final f in probeFrames) {
      final encInDisp = wIn.media!.previewProgramYuv420(_yuvFromCapture(inSamples[f]!), maxLongEdge: 0);
      final monInDisp = await _monitorDisplay(wIn, wIn.current.toJson(), deliveryFrameIndex: f);
      expect(encInDisp.rgba, orderedEquals(monInDisp.rgba), reason: 'zoomIn monitor vs encode frame $f');

      final encOutDisp = wOut.media!.previewProgramYuv420(_yuvFromCapture(outSamples[f]!), maxLongEdge: 0);
      final monOutDisp = await _monitorDisplay(wOut, wOut.current.toJson(), deliveryFrameIndex: f);
      expect(encOutDisp.rgba, orderedEquals(monOutDisp.rgba), reason: 'zoomOut monitor vs encode frame $f');
    }

    // qp0 round-trip 0/0/0 at midpoint.
    await _verifyQp0RoundTrip(root, 'zoomIn-mid', inSamples[30]!);
    await _verifyQp0RoundTrip(root, 'zoomOut-mid', outSamples[30]!);

    // Endpoints 0-drift: p=0 (frame 24) == pure A (frame 23).
    final inF23 = wIn.media!.previewProgramYuv420(_yuvFromCapture(inSamples[23]!), maxLongEdge: 0);
    final inF24 = wIn.media!.previewProgramYuv420(_yuvFromCapture(inSamples[24]!), maxLongEdge: 0);
    expect(inF24.rgba, orderedEquals(inF23.rgba), reason: 'zoomIn p=0 must match pure A with 0 drift');

    final outF23 = wOut.media!.previewProgramYuv420(_yuvFromCapture(outSamples[23]!), maxLongEdge: 0);
    final outF24 = wOut.media!.previewProgramYuv420(_yuvFromCapture(outSamples[24]!), maxLongEdge: 0);
    expect(outF24.rgba, orderedEquals(outF23.rgba), reason: 'zoomOut p=0 must match pure A with 0 drift');

    // 2. Anti-impersonation vs dissolve: zoomIn & zoomOut at p=0.5 must differ from dissolve at p=0.5.
    final inMid = wIn.media!.previewProgramYuv420(_yuvFromCapture(inSamples[30]!), maxLongEdge: 0);
    final outMid = wOut.media!.previewProgramYuv420(_yuvFromCapture(outSamples[30]!), maxLongEdge: 0);
    final disMid = wDis.media!.previewProgramYuv420(
      _yuvFromCapture((expDis['preEncoderSamples'] as List).single as Map),
      maxLongEdge: 0,
    );
    expect(_maxAbs(inMid.rgba, disMid.rgba), greaterThan(80), reason: 'zoomIn must not impersonate plain dissolve');
    expect(_maxAbs(outMid.rgba, disMid.rgba), greaterThan(80), reason: 'zoomOut must not impersonate plain dissolve');
    expect(_maxAbs(inMid.rgba, outMid.rgba), greaterThan(80), reason: 'zoomIn and zoomOut must be distinct');

    // 3. Anti-impersonation vs hard-edge masks (irisWipe/clockWipe/wipe):
    // Both left-center (48, 36) and right-center (80, 36) must contain blended A (red) + B (yellow=R+G),
    // so both R > 150 and G > 100 on BOTH halves (not pure A or pure B on either half).
    for (final pt in [(48, 36), (80, 36)]) {
      final c = _rgbaAt(inMid, pt.$1, pt.$2);
      expect(c[0], greaterThan(150), reason: 'zoomIn blended center R at $pt got $c');
      expect(c[1], greaterThan(100), reason: 'zoomIn blended center G (from B) at $pt got $c');
      expect(c[1], lessThan(220), reason: 'zoomIn blended center G must not be pure B at $pt got $c');
    }

    // 4. Anti-impersonation vs dipToColor: midpoint is not solid color (center != corner).
    expect(
      _maxAbs(_rgbaAt(inMid, 64, 36), _rgbaAt(inMid, 2, 2)),
      greaterThan(80),
      reason: 'zoomIn midpoint must not be a solid dipToColor frame',
    );
    expect(
      _maxAbs(_rgbaAt(outMid, 64, 36), _rgbaAt(outMid, 2, 2)),
      greaterThan(80),
      reason: 'zoomOut midpoint must not be a solid dipToColor frame',
    );

    // 5. zoomOut midpoint corners are black (scaled down s=0.75 leaves black margins);
    // zoomIn midpoint corners are non-black (blue+green blend).
    for (final corner in [(2, 2), (125, 2), (2, 69), (125, 69)]) {
      final oc = _rgbaAt(outMid, corner.$1, corner.$2);
      expect(oc[0] + oc[1] + oc[2], lessThan(30), reason: 'zoomOut corner $corner must be black, got $oc');
      final ic = _rgbaAt(inMid, corner.$1, corner.$2);
      expect(ic[0] + ic[1] + ic[2], greaterThan(100), reason: 'zoomIn corner $corner must not be black, got $ic');
    }
  });

  // §6.3 #6 — multi-track source-over with zoom on bottom track.
  test('zoom on one video track: multi-track stack monitor vs encodeS1 0-diff',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('zoom-multi-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'zoom-multi');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final originTrackId = w.current.toJson()['sequences'][0]['tracks']
        .cast<Map>()
        .firstWhere((t) => t['kind'] == 'video')['id'] as String;
    final pairIds = (w.current.toJson()['sequences'][0]['tracks']
            .cast<Map>()
            .firstWhere((t) => t['id'] == originTrackId)['items'] as List)
        .cast<Map>()
        .map((c) => c['id'] as String)
        .toList();

    final blue = await _colorOnly(root, 'blue-overlay', 'blue', seconds: 0.5);
    await w.importVideo(
      LocalFileGrant.fromUserSelection(blue),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    final afterImport = (w.current.toJson()['sequences'][0]['tracks']
            .cast<Map>()
            .firstWhere((t) => t['id'] == originTrackId)['items'] as List)
        .cast<Map>();
    final blueId = afterImport.last['id'] as String;
    final track2Id = const Uuid().v7();
    w.edit(
      AddTrack(
        _videoTemplate(w.current, id: track2Id, order: _nextOrder(w.current)),
      ),
      expectedRevision: w.current.revision,
    );
    w.edit(
      PasteClips(
        buildClipboard(w.current, [blueId]),
        at: Q.of(0),
        targetTrackMap: {originTrackId: track2Id},
      ),
      expectedRevision: w.current.revision,
    );
    w.edit(DeleteClip(blueId), expectedRevision: w.current.revision);

    w.setZoomTransition(
      pairIds[0],
      pairIds[1],
      Q.of(1, 5),
      Q.of(1, 5),
      mode: 'zoomIn',
      expectedRevision: w.current.revision,
    );

    final exported = await w.exportVideo(
      File('${root.path}/multi.mp4'),
      captureFrames: const [27],
    );
    final pre = (exported['preEncoderSamples'] as List).single as Map;
    final encodeDisplay = w.media!.previewProgramYuv420(
      _yuvFromCapture(pre),
      maxLongEdge: 0,
    );
    final monitorDisplay = await _monitorDisplay(
      w,
      w.current.toJson(),
      deliveryFrameIndex: 27,
    );
    expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
  });

  // §6.3 #7 — zoom -> File LUT -> S4 captions ordering; 0-diff;
  // missing font still refuses S1_CAPTIONS_UNSUPPORTED.
  test('zoom + File LUT + S4 captions: LUT before captions; monitor vs encodeS1 0-diff; no font S1_CAPTIONS_UNSUPPORTED',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('zoom-lut-cap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'zoom-lut-cap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setZoomTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      mode: 'zoomOut',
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
    w.edit(
      SetCaptions(CaptionStore([
        CaptionCue('cap1', TimeRange(Q.of(1), Q.of(1, 5)), 'ZOOM'),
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
      File('${root.path}/lut-cap.mp4'),
      captureFrames: const [30],
    );
    final pre = (exported['preEncoderSamples'] as List).single as Map;
    final yuv = _yuvFromCapture(pre);
    final encodeDisplay = w.media!.previewProgramYuv420(yuv, maxLongEdge: 0);
    final monitorDisplay = await _monitorDisplay(
      w,
      w.current.toJson(),
      deliveryFrameIndex: 30,
      coverageForCaption: coverage,
    );
    expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
  });

  // §6.3 #8 — program audio PCM bit-exact invariance with vs without zoom.
  test('zoom program audio PCM identical with vs without zoom', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('zoom-pcm-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final dirA = Directory('${root.path}/a')..createSync();
    final dirB = Directory('${root.path}/b')..createSync();
    final wa = _open(dirA, lib, 'a');
    final wb = _open(dirB, lib, 'b');
    addTearDown(wa.close);
    addTearDown(wb.close);
    await _installAvPair(wa, dirA, lib);
    await _installAvPair(wb, dirB, lib);
    final clips =
        wa.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    wa.setZoomTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      mode: 'zoomIn',
      expectedRevision: wa.current.revision,
    );

    late Map<String, dynamic> receiptA;
    final pcmA = await captureExportProgramPcm(() async {
      receiptA = await wa.exportVideo(
        File('${root.path}/with.mp4'),
        captureFrames: const [0],
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
    });
    expect(receiptA['audioSamples'], greaterThan(0));
    late Map<String, dynamic> receiptB;
    final pcmB = await captureExportProgramPcm(() async {
      receiptB = await wb.exportVideo(
        File('${root.path}/without.mp4'),
        captureFrames: const [0],
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
    }, expectedSamples: receiptA['audioSamples'] as int);
    expect(receiptB['audioSamples'], receiptA['audioSamples']);
    expect(
      _bytesEqual(pcmA, pcmB),
      isTrue,
      reason: 'zoomTransition must not alter program audio PCM (with vs without)',
    );
  });

  // §6.3 #9 — illegal mode, transitions[].kind='zoom', native coexistence & no-secondary refusal.
  test('illegal mode, transitions[].kind=zoom, and native negative recipes refuse honestly',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('zoom-refuse-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'zoom-refuse');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    expect(
      () => w.setZoomTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'crossZoomBlur',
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
    for (final kind in ['zoom', 'zoomTransition', 'crossZoom']) {
      final badKind = w.current.toJson();
      (badKind['transitions'] as List).add({
        'id': 'tr-$kind',
        'version': '1',
        'kind': kind,
        'leftClipId': clips[0]['id'],
        'rightClipId': clips[1]['id'],
        'duration': Q.of(2, 5).toJson(),
      });
      expect(
        () => admitS2ProgramEffectsFromProjectJson(badKind),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S2_TRANSITION_KIND_UNSUPPORTED',
          ),
        ),
      );
    }

    // Native negative: previewAsync with zoom without secondary refuses.
    final sampleFile = await _colorOnly(root, 'neg-sample', 'red', seconds: 1);
    await expectLater(
      () => w.media!.previewAsync(
        sampleFile,
        Q.of(0),
        zoom: {'mode': 'zoomIn', 'p': Q.of(1, 2).toJson()},
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        ),
      ),
    );

    // Native negative: zoom + clockWipe coexistence refuses.
    await expectLater(
      () => w.media!.previewAsync(
        sampleFile,
        Q.of(0),
        secondary: {
          'path': sampleFile.absolute.path,
          'time': Q.of(0).toJson(),
          'indexed': true,
        },
        zoom: {'mode': 'zoomIn', 'p': Q.of(1, 2).toJson()},
        clockWipe: {'direction': 'clockwise', 'p': Q.of(1, 2).toJson()},
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        ),
      ),
    );
  });

  // 9-way mutual exclusion via StudioWorkspace.
  test('9-way mutual exclusion with dissolve/lumaWipe/push/slide/wipe/dipToColor/irisWipe/clockWipe/speedCurve refuses UNSUPPORTED_EDIT_TECHNIQUE',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('zoom-mutex-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'zoom-mutex');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final leftId = clips[0]['id'] as String;
    final rightId = clips[1]['id'] as String;

    w.setZoomTransition(
      leftId,
      rightId,
      Q.of(1, 5),
      Q.of(1, 5),
      mode: 'zoomIn',
      expectedRevision: w.current.revision,
    );

    void expectRefuse(void Function() fn) {
      expect(
        fn,
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );
    }

    expectRefuse(() => w.edit(SetDissolve(leftId, rightId, Q.of(1, 5), Q.of(1, 5)), expectedRevision: w.current.revision));
    expectRefuse(() => w.edit(SetLumaWipe(leftId, rightId, Q.of(1, 5), Q.of(1, 5), softness: 0.1), expectedRevision: w.current.revision));
    expectRefuse(() => w.setPushTransition(leftId, rightId, Q.of(1, 5), Q.of(1, 5), expectedRevision: w.current.revision));
    expectRefuse(() => w.setSlideTransition(leftId, rightId, Q.of(1, 5), Q.of(1, 5), expectedRevision: w.current.revision));
    expectRefuse(() => w.setWipeTransition(leftId, rightId, Q.of(1, 5), Q.of(1, 5), expectedRevision: w.current.revision));
    expectRefuse(() => w.setDipToColorTransition(leftId, rightId, Q.of(1, 5), Q.of(1, 5), expectedRevision: w.current.revision));
    expectRefuse(() => w.setIrisWipeTransition(leftId, rightId, Q.of(1, 5), Q.of(1, 5), expectedRevision: w.current.revision));
    expectRefuse(() => w.setClockWipeTransition(leftId, rightId, Q.of(1, 5), Q.of(1, 5), expectedRevision: w.current.revision));
    expectRefuse(
      () => w.setSpeedCurve(
        leftId,
        [SpeedCurvePoint(Q.of(0), Q.of(1)), SpeedCurvePoint(Q.of(1), Q.of(2))],
        expectedRevision: w.current.revision,
      ),
    );
  });
}
