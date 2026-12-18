import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../dissolve_fixture.dart';
import '../support/capture_export_program_pcm.dart';

/// G8 dip-to-color transition compositor (plan 2026-12-18 §5.2).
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

  // §5.2 #1, #2, #3 — black / white / custom RGB × p={0,0.25,0.5,0.75,1}:
  // monitor vs encodeS1 0-diff; qp0 0/0/0; exact midpoint Y/U/V & endpoints.
  test('dipToColor black/white/custom: monitor vs encodeS1 0-diff; qp0 0/0/0; exact midpoint & endpoints',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-rgb-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'dip-rgb');
    addTearDown(w.close);
    await _installPair(
      w,
      root,
      lib,
      leftLavfi: 'smptebars=s=128x72:r=30:d=3',
      rightLavfi: 'testsrc2=s=128x72:r=30:d=3',
    );
    expect(w.media!.capabilities['dipToColorTransitionCpuV1'], isTrue);

    // Baseline without transition at p=0 (frame 24) and p=1 (frame 36).
    final baseExport = await w.exportVideo(
      File('${root.path}/base.mp4'),
      captureFrames: const [24, 36],
    );
    final basePre = (baseExport['preEncoderSamples'] as List).cast<Map>();
    final baseLeft24 = _yuvFromCapture(
      basePre.singleWhere((m) => m['frame'] == 24),
    );
    final baseRight36 = _yuvFromCapture(
      basePre.singleWhere((m) => m['frame'] == 36),
    );

    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    const frames = [24, 27, 30, 33, 36]; // p = 0, 0.25, 0.5, 0.75, 1.0
    final cases = <String, List<int>>{
      'black': dipToColorBlackRgb,
      'white': dipToColorWhiteRgb,
      'custom': const [32, 128, 224],
    };

    for (final entry in cases.entries) {
      w.setDipToColorTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: entry.value,
        expectedRevision: w.current.revision,
      );
      final exportedA = await w.exportVideo(
        File('${root.path}/dip-${entry.key}-a.mp4'),
        captureFrames: const [24, 27, 30],
      );
      final exportedB = await w.exportVideo(
        File('${root.path}/dip-${entry.key}-b.mp4'),
        captureFrames: const [33, 36],
      );
      final samples = <Map>[
        ...(exportedA['preEncoderSamples'] as List).cast<Map>(),
        ...(exportedB['preEncoderSamples'] as List).cast<Map>(),
      ];
      expect(samples.length, frames.length);

      for (final f in frames) {
        final cap = samples.singleWhere((m) => m['frame'] == f);
        final yuv = _yuvFromCapture(cap);
        final encodeDisplay = w.media!.previewProgramYuv420(
          yuv,
          maxLongEdge: 0,
        );
        final monitorDisplay = await _monitorDisplay(
          w,
          w.current.toJson(),
          deliveryFrameIndex: f,
        );
        expect(
          encodeDisplay.rgba,
          orderedEquals(monitorDisplay.rgba),
          reason: '${entry.key} frame=$f monitor vs encodeS1 0-diff',
        );
        await _verifyQp0RoundTrip(root, '${entry.key}-f$f', cap);

        if (f == 24) {
          expect(yuv.y, orderedEquals(baseLeft24.y), reason: '${entry.key} p=0 Y');
          expect(yuv.u, orderedEquals(baseLeft24.u), reason: '${entry.key} p=0 U');
          expect(yuv.v, orderedEquals(baseLeft24.v), reason: '${entry.key} p=0 V');
        }
        if (f == 36) {
          expect(yuv.y, orderedEquals(baseRight36.y), reason: '${entry.key} p=1 Y');
          expect(yuv.u, orderedEquals(baseRight36.u), reason: '${entry.key} p=1 U');
          expect(yuv.v, orderedEquals(baseRight36.v), reason: '${entry.key} p=1 V');
        }
        if (f == 30 && entry.key == 'black') {
          expect(yuv.y.every((v) => v == 16), isTrue, reason: 'black mid Y=16');
          expect(yuv.u.every((v) => v == 128), isTrue, reason: 'black mid U=128');
          expect(yuv.v.every((v) => v == 128), isTrue, reason: 'black mid V=128');
        }
        if (f == 30 && entry.key == 'white') {
          expect(yuv.y.every((v) => v == 235), isTrue, reason: 'white mid Y=235');
          expect(yuv.u.every((v) => v == 128), isTrue, reason: 'white mid U=128');
          expect(yuv.v.every((v) => v == 128), isTrue, reason: 'white mid V=128');
        }
      }
    }
  });

  // §5.2 #3 — phase isolation: p=0.25 unaffected by right clip; p=0.75 unaffected by left clip.
  test('dipToColor phase isolation: p=0.25 ignores right clip; p=0.75 ignores left clip',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-iso-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<Map<int, Uint8List>> runPair(
      String id,
      String leftColor,
      String rightColor,
    ) async {
      final dir = Directory('${root.path}/$id')..createSync();
      final w = _open(dir, lib, id);
      addTearDown(w.close);
      await _installPair(
        w,
        dir,
        lib,
        leftLavfi: 'color=c=$leftColor:s=128x72:r=30:d=3',
        rightLavfi: 'color=c=$rightColor:s=128x72:r=30:d=3',
        tag: id,
      );
      final clips =
          w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      w.setDipToColorTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: const [32, 128, 224],
        expectedRevision: w.current.revision,
      );
      final out = await w.exportVideo(
        File('${dir.path}/out.mp4'),
        captureFrames: const [27, 33],
      );
      final caps = (out['preEncoderSamples'] as List).cast<Map>();
      return {
        for (final f in [27, 33])
          f: w.media!
              .previewProgramYuv420(
                _yuvFromCapture(caps.singleWhere((m) => m['frame'] == f)),
                maxLongEdge: 0,
              )
              .rgba,
      };
    }

    final redBlue = await runPair('rb', 'red', 'blue');
    final redGreen = await runPair('rg', 'red', 'green');
    final yellowBlue = await runPair('yb', 'yellow', 'blue');

    // Frame 27 (p=0.25): same left (red), different right (blue vs green) -> identical.
    expect(redBlue[27], orderedEquals(redGreen[27]!));
    // Frame 27 (p=0.25): different left (red vs yellow) -> distinct.
    expect(_bytesEqual(redBlue[27]!, yellowBlue[27]!), isFalse);

    // Frame 33 (p=0.75): same right (blue), different left (red vs yellow) -> identical.
    expect(redBlue[33], orderedEquals(yellowBlue[33]!));
    // Frame 33 (p=0.75): different right (blue vs green) -> distinct.
    expect(_bytesEqual(redBlue[33]!, redGreen[33]!), isFalse);
  });

  // §5.2 #4 — anti-impersonation: midpoint frame pairwise distinct across
  // dipToColor(black) / dipToColor(white) / dissolve / push / slide / wipe.
  test('midpoint anti-impersonation: dipToColor(black/white) != dissolve/push/slide/wipe',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-anti-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<Uint8List> midRgba(
      String tag,
      void Function(StudioWorkspace w, String l, String r) apply,
    ) async {
      final dir = Directory('${root.path}/$tag')..createSync();
      final w = _open(dir, lib, tag);
      addTearDown(w.close);
      await _installPair(
        w,
        dir,
        lib,
        leftLavfi: 'smptebars=s=128x72:r=30:d=3',
        rightLavfi: 'testsrc2=s=128x72:r=30:d=3',
        tag: tag,
      );
      final clips =
          w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      apply(w, clips[0]['id'] as String, clips[1]['id'] as String);
      final out = await w.exportVideo(
        File('${dir.path}/$tag.mp4'),
        captureFrames: const [30],
      );
      final cap = (out['preEncoderSamples'] as List).single as Map;
      return w.media!
          .previewProgramYuv420(_yuvFromCapture(cap), maxLongEdge: 0)
          .rgba;
    }

    final mids = <String, Uint8List>{
      'dipBlack': await midRgba(
        'dip-black',
        (w, l, r) => w.setDipToColorTransition(
          l,
          r,
          Q.of(1, 5),
          Q.of(1, 5),
          colorRgb: dipToColorBlackRgb,
          expectedRevision: w.current.revision,
        ),
      ),
      'dipWhite': await midRgba(
        'dip-white',
        (w, l, r) => w.setDipToColorTransition(
          l,
          r,
          Q.of(1, 5),
          Q.of(1, 5),
          colorRgb: dipToColorWhiteRgb,
          expectedRevision: w.current.revision,
        ),
      ),
      'dissolve': await midRgba(
        'dissolve',
        (w, l, r) => w.edit(
          SetDissolve(l, r, Q.of(1, 5), Q.of(1, 5)),
          expectedRevision: w.current.revision,
        ),
      ),
      'push': await midRgba(
        'push',
        (w, l, r) => w.setPushTransition(
          l,
          r,
          Q.of(1, 5),
          Q.of(1, 5),
          expectedRevision: w.current.revision,
        ),
      ),
      'slide': await midRgba(
        'slide',
        (w, l, r) => w.setSlideTransition(
          l,
          r,
          Q.of(1, 5),
          Q.of(1, 5),
          expectedRevision: w.current.revision,
        ),
      ),
      'wipe': await midRgba(
        'wipe',
        (w, l, r) => w.setWipeTransition(
          l,
          r,
          Q.of(1, 5),
          Q.of(1, 5),
          expectedRevision: w.current.revision,
        ),
      ),
    };

    final names = mids.keys.toList();
    for (var i = 0; i < names.length; i++) {
      for (var j = i + 1; j < names.length; j++) {
        expect(
          _bytesEqual(mids[names[i]]!, mids[names[j]]!),
          isFalse,
          reason: '${names[i]} mid must differ from ${names[j]} mid',
        );
      }
    }
  });

  // §5.2 #5 — dipToColor + File LUT: LUT applies after dipToColor; 0-diff.
  test('dipToColor + file LUT: LUT applies after dipToColor; monitor vs encodeS1 0-diff',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-lut-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'dip-lut');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setDipToColorTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      colorRgb: dipToColorBlackRgb,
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
    final yuv = _yuvFromCapture(pre);
    // Inverted black midpoint must be bright (Y near 235, not 16).
    expect(yuv.y.first, greaterThan(220));
    final encodeDisplay = w.media!.previewProgramYuv420(yuv, maxLongEdge: 0);
    final monitorDisplay = await _monitorDisplay(
      w,
      w.current.toJson(),
      deliveryFrameIndex: 30,
    );
    expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
  });

  // §5.2 #6 — dipToColor + S4 captions: captions drawn after dipToColor; 0-diff;
  // missing font still refuses S1_CAPTIONS_UNSUPPORTED.
  test('dipToColor + captions: drawn after dipToColor; font 0-diff; no font S1_CAPTIONS_UNSUPPORTED',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-cap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'dip-cap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setDipToColorTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      colorRgb: dipToColorBlackRgb,
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetCaptions(CaptionStore([
        CaptionCue('cap1', TimeRange(Q.of(1), Q.of(1, 5)), 'DIP'),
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
    final yuv = _yuvFromCapture(pre);
    // Captions are drawn AFTER dipToColor(black), so bright caption pixels must exist!
    expect(
      yuv.y.any((v) => v > 100),
      isTrue,
      reason: 'S4 caption must remain visible on top of black dip midpoint',
    );
    final encodeDisplay = w.media!.previewProgramYuv420(yuv, maxLongEdge: 0);
    final monitorDisplay = await _monitorDisplay(
      w,
      w.current.toJson(),
      deliveryFrameIndex: 30,
      coverageForCaption: coverage,
    );
    expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
  });

  // §5.2 #7 — dipToColor + size remap (shrink, enlarge, letterbox): qp0 0/0/0.
  test('dipToColor + size remap: shrink/enlarge/letterbox postRemapPreEncoderSamples + qp0 0/0/0',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-remap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'dip-remap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setDipToColorTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      colorRgb: const [32, 128, 224],
      expectedRevision: w.current.revision,
    );

    final shrink = await w.exportVideo(
      File('${root.path}/shrink.mp4'),
      captureFrames: const [30],
      outputSelection: ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 64,
        customHeight: 36,
      ),
    );
    expect(shrink['postComposeRemap'], isTrue);
    final postShrink =
        (shrink['postRemapPreEncoderSamples'] as List).single as Map;
    expect(postShrink['width'], 64);
    expect(postShrink['height'], 36);
    await _verifyQp0RoundTrip(root, 'shrink', postShrink);

    final enlarge = await w.exportVideo(
      File('${root.path}/enlarge.mp4'),
      captureFrames: const [30],
      outputSelection: ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 192,
        customHeight: 108,
      ),
    );
    expect(enlarge['postComposeRemap'], isTrue);
    final postEnlarge =
        (enlarge['postRemapPreEncoderSamples'] as List).single as Map;
    expect(postEnlarge['width'], 192);
    expect(postEnlarge['height'], 108);
    await _verifyQp0RoundTrip(root, 'enlarge', postEnlarge);

    final letter = await w.exportVideo(
      File('${root.path}/letter.mp4'),
      captureFrames: const [30],
      outputSelection: ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 64,
        customHeight: 48,
      ),
    );
    final lp = (letter['postRemapPreEncoderSamples'] as List).single as Map;
    expect(lp['width'], 64);
    expect(lp['height'], 48);
    final ly = List<int>.from(lp['y'] as List);
    for (var x = 0; x < 64; x++) {
      expect(ly[x], 16, reason: 'letterbox pad Y top x=$x');
    }
    await _verifyQp0RoundTrip(root, 'letter', lp);
  });

  // §5.2 #8 — multi-track: dipToColor on one video track; stack 0-diff.
  test('dipToColor on one video track: multi-track stack monitor vs encodeS1 0-diff',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-multi-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'dip-multi');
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

    w.setDipToColorTransition(
      pairIds[0],
      pairIds[1],
      Q.of(1, 5),
      Q.of(1, 5),
      colorRgb: dipToColorWhiteRgb,
      expectedRevision: w.current.revision,
    );

    final exported = await w.exportVideo(
      File('${root.path}/multi.mp4'),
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

  // §5.2 #9 — illegal colorRgb + transitions.kind=dipToColor refusal.
  test('illegal colorRgb + transitions kind:dipToColor refuse', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-refuse-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'dip-refuse');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    expect(
      () => w.setDipToColorTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: const [0, 300, 0],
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
          {'kind': 'dipToColor'},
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

  // §5.2 #10 — program audio PCM bit-exact invariance with vs without dipToColor.
  test('dipToColor program audio PCM identical with vs without dipToColor',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('dip-pcm-');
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
    wa.setDipToColorTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      colorRgb: dipToColorBlackRgb,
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
      reason: 'dipToColor must not alter program audio PCM (with vs without)',
    );
  });
}
