import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../dissolve_fixture.dart';
import '../support/capture_export_program_pcm.dart';

/// G10 clock / radial wipe transition compositor (plan 2026-12-18 §5.2).
/// Linux only. Preview/export remain inconsistent overall.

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

void _expectRed(ProgramFramePixels px, int x, int y, String label) {
  final c = _rgbaAt(px, x, y);
  expect(c[0], greaterThan(180), reason: '$label at ($x,$y) must be A (red), got $c');
  expect(c[2], lessThan(60), reason: '$label at ($x,$y) must not be B (blue), got $c');
}

void _expectBlue(ProgramFramePixels px, int x, int y, String label) {
  final c = _rgbaAt(px, x, y);
  expect(c[2], greaterThan(180), reason: '$label at ($x,$y) must be B (blue), got $c');
  expect(c[0], lessThan(60), reason: '$label at ($x,$y) must not be A (red), got $c');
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

  // §5.2 #1, #2, #3, #4, #5 — clockwise & counterClockwise p=0.25/0.50/0.75
  // quadrant anti-impersonation matrix, horizontal mirror symmetry,
  // monitor vs encodeS1 0-diff, endpoint 0-drift, qp0 0/0/0.
  test('clockWipe clockwise & counterClockwise: monitor vs encodeS1 0-diff; p=0.25/0.50/0.75 quadrant matrix; horizontal mirror; endpoints 0-drift',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('clock-core-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'clock-core');
    addTearDown(w.close);
    await _installPair(
      w,
      root,
      lib,
      leftLavfi: 'color=c=red:s=128x72:r=30:d=3',
      rightLavfi: 'color=c=blue:s=128x72:r=30:d=3',
      tag: 'rb',
    );
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final leftId = clips[0]['id'] as String;
    final rightId = clips[1]['id'] as String;

    // Baseline solo A (frame 24 = t=0.8s = p=0.0) & solo B (frame 36 = t=1.2s = p=1.0).
    final soloExport = await w.exportVideo(
      File('${root.path}/solo.mp4'),
      captureFrames: const [24, 36],
    );
    final soloSamples = (soloExport['preEncoderSamples'] as List).cast<Map>();
    final soloA = _yuvFromCapture(soloSamples[0]);
    final soloB = _yuvFromCapture(soloSamples[1]);

    // Quadrant interior sample points on 128x72 canvas:
    const q1 = (96, 18); // top-right (dx>0, dy<0)
    const q2 = (96, 54); // bottom-right (dx>0, dy>0)
    const q3 = (32, 54); // bottom-left (dx<0, dy>0)
    const q4 = (32, 18); // top-left (dx<0, dy<0)

    // 1) direction = 'clockwise'
    w.setClockWipeTransition(
      leftId,
      rightId,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'clockwise',
      expectedRevision: w.current.revision,
    );
    final cwExport = await w.exportVideo(
      File('${root.path}/cw.mp4'),
      captureFrames: const [24, 27, 30, 33],
    );
    final cwEndExport = await w.exportVideo(
      File('${root.path}/cw-end.mp4'),
      captureFrames: const [36],
    );
    final cwSamples = (cwExport['preEncoderSamples'] as List).cast<Map>();
    expect(cwSamples, hasLength(4));
    final cwEndSample = (cwEndExport['preEncoderSamples'] as List).single as Map;

    // Endpoint 0-drift: frame 24 (p=0.0) == solo A; frame 36 (p=1.0) == solo B.
    final cwP0 = _yuvFromCapture(cwSamples[0]);
    final cwP1 = _yuvFromCapture(cwEndSample);
    expect(_bytesEqual(cwP0.y, soloA.y), isTrue);
    expect(_bytesEqual(cwP0.u, soloA.u), isTrue);
    expect(_bytesEqual(cwP0.v, soloA.v), isTrue);
    expect(_bytesEqual(cwP1.y, soloB.y), isTrue);
    expect(_bytesEqual(cwP1.u, soloB.u), isTrue);
    expect(_bytesEqual(cwP1.v, soloB.v), isTrue);

    // Check p = 0.25 (f27), 0.50 (f30), 0.75 (f33) monitor vs encodeS1 0-diff + qp0 + quadrants
    final cwYuv25 = _yuvFromCapture(cwSamples[1]);
    final cwYuv50 = _yuvFromCapture(cwSamples[2]);
    final cwYuv75 = _yuvFromCapture(cwSamples[3]);
    await _verifyQp0RoundTrip(root, 'cw-25', cwSamples[1]);
    await _verifyQp0RoundTrip(root, 'cw-50', cwSamples[2]);
    await _verifyQp0RoundTrip(root, 'cw-75', cwSamples[3]);

    final cwEnc25 = w.media!.previewProgramYuv420(cwYuv25, maxLongEdge: 0);
    final cwMon25 = await _monitorDisplay(w, w.current.toJson(), deliveryFrameIndex: 27);
    expect(cwEnc25.rgba, orderedEquals(cwMon25.rgba));
    // CW p=0.25: ONLY Q1 = B (blue); Q2, Q3, Q4 = A (red)
    _expectBlue(cwEnc25, q1.$1, q1.$2, 'cw p=0.25 Q1');
    _expectRed(cwEnc25, q2.$1, q2.$2, 'cw p=0.25 Q2');
    _expectRed(cwEnc25, q3.$1, q3.$2, 'cw p=0.25 Q3');
    _expectRed(cwEnc25, q4.$1, q4.$2, 'cw p=0.25 Q4');

    final cwEnc50 = w.media!.previewProgramYuv420(cwYuv50, maxLongEdge: 0);
    final cwMon50 = await _monitorDisplay(w, w.current.toJson(), deliveryFrameIndex: 30);
    expect(cwEnc50.rgba, orderedEquals(cwMon50.rgba));
    // CW p=0.50: Q1+Q2 = B (blue); Q3+Q4 = A (red)
    _expectBlue(cwEnc50, q1.$1, q1.$2, 'cw p=0.50 Q1');
    _expectBlue(cwEnc50, q2.$1, q2.$2, 'cw p=0.50 Q2');
    _expectRed(cwEnc50, q3.$1, q3.$2, 'cw p=0.50 Q3');
    _expectRed(cwEnc50, q4.$1, q4.$2, 'cw p=0.50 Q4');

    final cwEnc75 = w.media!.previewProgramYuv420(cwYuv75, maxLongEdge: 0);
    final cwMon75 = await _monitorDisplay(w, w.current.toJson(), deliveryFrameIndex: 33);
    expect(cwEnc75.rgba, orderedEquals(cwMon75.rgba));
    // CW p=0.75: Q1+Q2+Q3 = B (blue); ONLY Q4 = A (red)
    _expectBlue(cwEnc75, q1.$1, q1.$2, 'cw p=0.75 Q1');
    _expectBlue(cwEnc75, q2.$1, q2.$2, 'cw p=0.75 Q2');
    _expectBlue(cwEnc75, q3.$1, q3.$2, 'cw p=0.75 Q3');
    _expectRed(cwEnc75, q4.$1, q4.$2, 'cw p=0.75 Q4');

    // 2) direction = 'counterClockwise'
    w.setClockWipeTransition(
      leftId,
      rightId,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'counterClockwise',
      expectedRevision: w.current.revision,
    );
    final ccwExport = await w.exportVideo(
      File('${root.path}/ccw.mp4'),
      captureFrames: const [24, 27, 30, 33],
    );
    final ccwEndExport = await w.exportVideo(
      File('${root.path}/ccw-end.mp4'),
      captureFrames: const [36],
    );
    final ccwSamples = (ccwExport['preEncoderSamples'] as List).cast<Map>();
    expect(ccwSamples, hasLength(4));
    final ccwEndSample = (ccwEndExport['preEncoderSamples'] as List).single as Map;

    final ccwP0 = _yuvFromCapture(ccwSamples[0]);
    final ccwP1 = _yuvFromCapture(ccwEndSample);
    expect(_bytesEqual(ccwP0.y, soloA.y), isTrue);
    expect(_bytesEqual(ccwP1.y, soloB.y), isTrue);

    final ccwYuv25 = _yuvFromCapture(ccwSamples[1]);
    final ccwYuv50 = _yuvFromCapture(ccwSamples[2]);
    final ccwYuv75 = _yuvFromCapture(ccwSamples[3]);

    final ccwEnc25 = w.media!.previewProgramYuv420(ccwYuv25, maxLongEdge: 0);
    final ccwMon25 = await _monitorDisplay(w, w.current.toJson(), deliveryFrameIndex: 27);
    expect(ccwEnc25.rgba, orderedEquals(ccwMon25.rgba));
    // CCW p=0.25: ONLY Q4 = B (blue); Q1, Q2, Q3 = A (red)
    _expectRed(ccwEnc25, q1.$1, q1.$2, 'ccw p=0.25 Q1');
    _expectRed(ccwEnc25, q2.$1, q2.$2, 'ccw p=0.25 Q2');
    _expectRed(ccwEnc25, q3.$1, q3.$2, 'ccw p=0.25 Q3');
    _expectBlue(ccwEnc25, q4.$1, q4.$2, 'ccw p=0.25 Q4');

    final ccwEnc50 = w.media!.previewProgramYuv420(ccwYuv50, maxLongEdge: 0);
    final ccwMon50 = await _monitorDisplay(w, w.current.toJson(), deliveryFrameIndex: 30);
    expect(ccwEnc50.rgba, orderedEquals(ccwMon50.rgba));
    // CCW p=0.50: Q4+Q3 = B (blue); Q1+Q2 = A (red)
    _expectRed(ccwEnc50, q1.$1, q1.$2, 'ccw p=0.50 Q1');
    _expectRed(ccwEnc50, q2.$1, q2.$2, 'ccw p=0.50 Q2');
    _expectBlue(ccwEnc50, q3.$1, q3.$2, 'ccw p=0.50 Q3');
    _expectBlue(ccwEnc50, q4.$1, q4.$2, 'ccw p=0.50 Q4');

    final ccwEnc75 = w.media!.previewProgramYuv420(ccwYuv75, maxLongEdge: 0);
    final ccwMon75 = await _monitorDisplay(w, w.current.toJson(), deliveryFrameIndex: 33);
    expect(ccwEnc75.rgba, orderedEquals(ccwMon75.rgba));
    // CCW p=0.75: Q4+Q3+Q2 = B (blue); ONLY Q1 = A (red)
    _expectRed(ccwEnc75, q1.$1, q1.$2, 'ccw p=0.75 Q1');
    _expectBlue(ccwEnc75, q2.$1, q2.$2, 'ccw p=0.75 Q2');
    _expectBlue(ccwEnc75, q3.$1, q3.$2, 'ccw p=0.75 Q3');
    _expectBlue(ccwEnc75, q4.$1, q4.$2, 'ccw p=0.75 Q4');

    // Horizontal mirror symmetry between CW and CCW on Y plane at p=0.25/0.50/0.75
    final W = cwYuv25.width;
    final H = cwYuv25.height;
    final redY = soloA.y[0];
    final blueY = soloB.y[0];
    expect((redY - blueY).abs(), greaterThan(20));
    final midY = (redY + blueY) / 2.0;
    for (final (cwYuv, ccwYuv, label) in [
      (cwYuv25, ccwYuv25, 'p=0.25'),
      (cwYuv50, ccwYuv50, 'p=0.50'),
      (cwYuv75, ccwYuv75, 'p=0.75'),
    ]) {
      for (var y = 0; y < H; y++) {
        for (var x = 0; x < W; x++) {
          final vCw = cwYuv.y[y * W + x];
          final vCcwMirror = ccwYuv.y[y * W + (W - 1 - x)];
          expect(
            vCcwMirror > midY,
            vCw > midY,
            reason: 'Horizontal mirror mask mismatch at $label ($x,$y)',
          );
          expect((vCcwMirror - vCw).abs(), lessThanOrEqualTo(1));
        }
      }
    }
  });

  // §5.2 #6 — multi-track source-over with clockWipe on bottom track.
  test('clockWipe on one video track: multi-track stack monitor vs encodeS1 0-diff',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('clock-multi-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'clock-multi');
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

    w.setClockWipeTransition(
      pairIds[0],
      pairIds[1],
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'clockwise',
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

  // §5.2 #7 & #10 — clockWipe -> File LUT -> S4 captions ordering; 0-diff;
  // missing font still refuses S1_CAPTIONS_UNSUPPORTED.
  test('clockWipe + File LUT + S4 captions: LUT before captions; monitor vs encodeS1 0-diff; no font S1_CAPTIONS_UNSUPPORTED',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('clock-lut-cap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'clock-lut-cap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setClockWipeTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'clockwise',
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
        CaptionCue('cap1', TimeRange(Q.of(1), Q.of(1, 5)), 'CLOCK'),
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

  // §5.2 #8 — program audio PCM bit-exact invariance with vs without clockWipe.
  test('clockWipe program audio PCM identical with vs without clockWipe',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('clock-pcm-');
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
    wa.setClockWipeTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'clockwise',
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
      reason: 'clockWipe must not alter program audio PCM (with vs without)',
    );
  });

  // §5.2 #9 — illegal direction & transitions[].kind='clockWipe' refusal.
  test('illegal direction and transitions[].kind=clockWipe refuse honestly', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('clock-refuse-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'clock-refuse');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    expect(
      () => w.setClockWipeTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'cw',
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
    for (final kind in ['clockWipe', 'radialWipe', 'clock']) {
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
  });

  // §5.2 #9 — 8-way mutual exclusion BOTH_REFUSE on preview & export.
  test('8-way mutual exclusion with dissolve/lumaWipe/push/slide/wipe/dipToColor/irisWipe/speedCurve refuses UNSUPPORTED_EDIT_TECHNIQUE',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('clock-mutex-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'clock-mutex');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final leftId = clips[0]['id'] as String;
    final rightId = clips[1]['id'] as String;
    w.setClockWipeTransition(
      leftId,
      rightId,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'clockwise',
      expectedRevision: w.current.revision,
    );
    Matcher throwsUnsupported() => throwsA(
      isA<StudioException>().having(
        (e) => e.code,
        'code',
        'UNSUPPORTED_EDIT_TECHNIQUE',
      ),
    );
    expect(
      () => w.edit(
        SetDissolve(leftId, rightId, Q.of(1, 5), Q.of(1, 5)),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.edit(
        SetLumaWipe(leftId, rightId, Q.of(1, 5), Q.of(1, 5), softness: 0.1),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.setPushTransition(
        leftId,
        rightId,
        Q.of(1, 5),
        Q.of(1, 5),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.setSlideTransition(
        leftId,
        rightId,
        Q.of(1, 5),
        Q.of(1, 5),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.setWipeTransition(
        leftId,
        rightId,
        Q.of(1, 5),
        Q.of(1, 5),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.setDipToColorTransition(
        leftId,
        rightId,
        Q.of(1, 5),
        Q.of(1, 5),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.setIrisWipeTransition(
        leftId,
        rightId,
        Q.of(1, 5),
        Q.of(1, 5),
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
    expect(
      () => w.setSpeedCurve(
        leftId,
        [SpeedCurvePoint(Q.of(0), Q.of(1)), SpeedCurvePoint(Q.of(1), Q.of(1))],
        expectedRevision: w.current.revision,
      ),
      throwsUnsupported(),
    );
  });
}
