import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../dissolve_fixture.dart';
import '../multi_move_fixture.dart';
import '../support/capture_export_program_pcm.dart';

/// G7 hard-edged directional wipe transition compositor (plan 2026-12-17 §6).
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

/// Two adjacent spatially-varying clips (smptebars -> testsrc2, cut at t=1s)
/// so identity sampling vs translated push/slide is distinguishable.
Future<void> _installPatternPair(
  StudioWorkspace w,
  Directory root,
  String lib,
) async {
  final leftFile = await _lavfiClip(
    root,
    'left-bars',
    'smptebars=s=128x72:r=30:d=3',
  );
  final rightFile = await _lavfiClip(
    root,
    'right-testsrc2',
    'testsrc2=s=128x72:r=30:d=3',
  );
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
  final file = File('${root.path}/pattern-pair.json')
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

/// Two adjacent AV clips (cut at t=1s) with embedded stereo — §6 #10.
Future<void> _installAvWipePair(StudioWorkspace w, Directory root) async {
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
    mediaLibraryPath: multiMoveMediaLibraryPath(),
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

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];

  // §6 #1, #2, #3 — 4 directions monitor vs encodeS1 0-diff + qp0 0/0/0 + even boundary.
  test('wipe four directions: monitor vs encodeS1 0-diff; qp0 0/0/0; even boundary',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
    }
    final root = Directory.systemTemp.createTempSync('wipe-dirs-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    for (final direction in const ['left', 'right', 'up', 'down']) {
      final dir = Directory('${root.path}/$direction')..createSync();
      final w = _open(dir, lib, 'wipe-$direction');
      addTearDown(w.close);
      await installDissolveFixture(w, dir);
      expect(w.media!.capabilities['wipeTransitionCpuV1'], isTrue);

      final clips =
          w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      w.setWipeTransition(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        direction: direction,
        expectedRevision: w.current.revision,
      );
      expect(wipeTransitionEffects(w.current.toJson()), hasLength(1));
      expect(w.current.toJson()['transitions'], isEmpty);

      final graph = TimelineVideoGraph(w.current);
      final mid = graph.sample(Q.of(1));
      expect(mid.wipe?.direction, direction);
      expect(mid.slide, isNull);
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
      final b = wipeEvenBoundary(p: 0.5, extent: extent);
      expect(b.isEven, isTrue);
    }
  });

  // §6 #3 & #4 — identity sampling (zero shift) + anti-regression:
  // wipe mid != push mid AND wipe mid != slide mid!
  test('wipe mid != push mid AND wipe mid != slide mid; identity coordinates',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-vs-push-slide-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final ww = _open(Directory('${root.path}/w')..createSync(), lib, 'w');
    final wp = _open(Directory('${root.path}/p')..createSync(), lib, 'p');
    final ws = _open(Directory('${root.path}/s')..createSync(), lib, 's');
    addTearDown(ww.close);
    addTearDown(wp.close);
    addTearDown(ws.close);
    await _installPatternPair(ww, Directory('${root.path}/w'), lib);
    await _installPatternPair(wp, Directory('${root.path}/p'), lib);
    await _installPatternPair(ws, Directory('${root.path}/s'), lib);

    // Capture no-wipe baseline at frame 24 (p=0, left clip) and frame 36 (right clip).
    final baseExport = await ww.exportVideo(
      File('${root.path}/base.mp4'),
      captureFrames: const [24, 30, 36],
    );
    final base24 = (baseExport['preEncoderSamples'] as List)[0] as Map;
    final base30 = (baseExport['preEncoderSamples'] as List)[1] as Map;
    final base36 = (baseExport['preEncoderSamples'] as List)[2] as Map;

    final cw =
        ww.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final cp =
        wp.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    final cs =
        ws.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;

    ww.setWipeTransition(
      cw[0]['id'] as String,
      cw[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'left',
      expectedRevision: ww.current.revision,
    );
    wp.setPushTransition(
      cp[0]['id'] as String,
      cp[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'left',
      expectedRevision: wp.current.revision,
    );
    ws.setSlideTransition(
      cs[0]['id'] as String,
      cs[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      direction: 'left',
      expectedRevision: ws.current.revision,
    );

    final ew = await ww.exportVideo(
      File('${root.path}/wipe.mp4'),
      captureFrames: const [24, 30, 36],
    );
    final ep = await wp.exportVideo(
      File('${root.path}/push.mp4'),
      captureFrames: const [30],
    );
    final es = await ws.exportVideo(
      File('${root.path}/slide.mp4'),
      captureFrames: const [30],
    );

    final wipe24 = (ew['preEncoderSamples'] as List)[0] as Map;
    final wipe30 = (ew['preEncoderSamples'] as List)[1] as Map;
    final wipe36 = (ew['preEncoderSamples'] as List)[2] as Map;

    // p=0 equals no-transition left clip; after window equals right clip.
    expect(
      List<int>.from(wipe24['y'] as List),
      orderedEquals(List<int>.from(base24['y'] as List)),
      reason: 'p=0 must match no-wipe left clip',
    );
    expect(
      List<int>.from(wipe36['y'] as List),
      orderedEquals(List<int>.from(base36['y'] as List)),
      reason: 'post-window must match right clip',
    );

    final yw = List<int>.from(wipe30['y'] as List);
    final yp = List<int>.from(
      (ep['preEncoderSamples'] as List).single['y'] as List,
    );
    final ys = List<int>.from(
      (es['preEncoderSamples'] as List).single['y'] as List,
    );

    // Anti-regression §6 #4: wipe mid != push mid AND wipe mid != slide mid.
    expect(
      yw,
      isNot(orderedEquals(yp)),
      reason: 'wipe mid must differ from push mid',
    );
    expect(
      yw,
      isNot(orderedEquals(ys)),
      reason: 'wipe mid must differ from slide mid',
    );

    // Identity-coordinate check on incoming side (x < 64): at frame 30 (cut=1s),
    // base30 is the right clip starting at t=1s. Every pixel in x in [0, 62]
    // of wipe30 must match base30 at the exact same (x, y) (zero translation).
    final base30Y = List<int>.from(base30['y'] as List);
    var maxWipeDiff = 0;
    var maxSlideDiff = 0;
    for (var row = 0; row < 72; row += 4) {
      for (var col = 0; col < 60; col += 4) {
        final dw = (yw[row * 128 + col] - base30Y[row * 128 + col]).abs();
        final ds = (ys[row * 128 + col] - base30Y[row * 128 + col]).abs();
        if (dw > maxWipeDiff) maxWipeDiff = dw;
        if (ds > maxSlideDiff) maxSlideDiff = ds;
      }
    }
    expect(
      maxWipeDiff,
      lessThanOrEqualTo(6),
      reason: 'wipe incoming side must use identity coordinates (only YUV420p<->RGB roundtrip)',
    );
    expect(
      maxSlideDiff,
      greaterThan(50),
      reason: 'slide incoming side is translated and must diverge strongly from identity right clip',
    );
  });

  // §6 #6 — wipe + S4 captions.
  test('wipe + captions: font 0-diff; no font S1_CAPTIONS_UNSUPPORTED',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-cap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'wipe-cap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setWipeTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetCaptions(CaptionStore([
        CaptionCue('cap1', TimeRange(Q.of(1), Q.of(1, 5)), 'WIPE'),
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

  // §6 #9 — illegal direction + transitions.kind=wipe refusal.
  test('illegal direction + transitions kind:wipe refuse', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-refuse-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'wipe-refuse');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    expect(
      () => w.setWipeTransition(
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
          {'kind': 'wipe'},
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

  // §6 #5 — wipe + file LUT: monitor vs encodeS1 0-diff.
  test('wipe + file LUT: monitor vs encodeS1 0-diff', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-lut-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'wipe-lut');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setWipeTransition(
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

  // §6 #7 — wipe + size remap: postRemapPreEncoderSamples + qp0 0/0/0.
  test('wipe + size remap: postRemapPreEncoderSamples + qp0 0/0/0', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-remap-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'wipe-remap');
    addTearDown(w.close);
    await installDissolveFixture(w, root);
    final clips =
        w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    w.setWipeTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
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
    expect(shrink['videoReencodedAfterCompose'], isFalse);
    final post = (shrink['postRemapPreEncoderSamples'] as List).single as Map;
    expect(post['stage'], 'program-yuv420-post-remap-before-first-encode');
    expect(post['width'], 64);
    expect(post['height'], 36);
    final pre = (shrink['preEncoderSamples'] as List).single as Map;
    expect(pre['width'], 128);
    expect(pre['height'], 72);

    final y = List<int>.from(post['y'] as List);
    final u = List<int>.from(post['u'] as List);
    final v = List<int>.from(post['v'] as List);
    final planar = Uint8List(y.length + u.length + v.length)
      ..setAll(0, y)
      ..setAll(y.length, u)
      ..setAll(y.length + u.length, v);
    final raw = File('${root.path}/post.yuv')..writeAsBytesSync(planar);
    final qp0 = '${root.path}/post-qp0.mp4';
    final enc = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
      '-s', '64x36', '-framerate', '30/1',
      '-i', raw.path,
      '-frames:v', '1',
      '-c:v', 'libx264', '-qp', '0', '-pix_fmt', 'yuv420p',
      '-y', qp0,
    ]);
    expect(enc.exitCode, 0, reason: '${enc.stderr}');
    final dec = File('${root.path}/post-dec.yuv');
    final dr = await Process.run('ffmpeg', [
      '-v', 'error',
      '-i', qp0,
      '-frames:v', '1',
      '-f', 'rawvideo', '-pix_fmt', 'yuv420p',
      '-y', dec.path,
    ]);
    expect(dr.exitCode, 0, reason: '${dr.stderr}');
    final dplanar = dec.readAsBytesSync();
    expect(_maxAbs(dplanar.sublist(0, 64 * 36), y), 0);
    expect(_maxAbs(dplanar.sublist(64 * 36, 64 * 36 + 32 * 18), u), 0);
    expect(
      _maxAbs(dplanar.sublist(64 * 36 + 32 * 18, 64 * 36 + 2 * 32 * 18), v),
      0,
    );

    final letter = await w.exportVideo(
      File('${root.path}/letter.mp4'),
      captureFrames: const [30],
      outputSelection: ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 64,
        customHeight: 48,
      ),
    );
    expect(letter['postComposeRemap'], isTrue);
    final lp = (letter['postRemapPreEncoderSamples'] as List).single as Map;
    expect(lp['width'], 64);
    expect(lp['height'], 48);
    final ly = List<int>.from(lp['y'] as List);
    for (var x = 0; x < 64; x++) {
      expect(ly[x], 16, reason: 'letterbox pad Y top x=$x');
    }
  });

  // §6 #8 — multi-track: wipe on one track; stack monitor vs encodeS1 0-diff.
  test('wipe on one video track: multi-track stack monitor vs encodeS1 0-diff',
      () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-multi-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final w = _open(root, lib, 'wipe-multi');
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
        _videoTemplate(
          w.current,
          id: track2Id,
          order: _nextOrder(w.current),
        ),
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
    final overlayItems = (w.current.toJson()['sequences'][0]['tracks']
            .cast<Map>()
            .firstWhere((t) => t['id'] == track2Id)['items'] as List)
        .cast<Map>();
    expect(overlayItems, isNotEmpty);

    w.setWipeTransition(
      pairIds[0],
      pairIds[1],
      Q.of(1, 5),
      Q.of(1, 5),
      expectedRevision: w.current.revision,
    );

    final videoTracks = (w.current.toJson()['sequences'][0]['tracks'] as List)
        .where((t) => t['kind'] == 'video')
        .toList();
    expect(videoTracks.length, 2);
    expect(wipeTransitionEffects(w.current.toJson()), hasLength(1));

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

  // §6 #10 — real program-audio PCM with vs without wipe must match.
  test('wipe program audio PCM identical with vs without wipe', () async {
    if (lib == null || !File(lib).existsSync()) {
      fail('set STUDIO_MEDIA_LIBRARY');
    }
    final root = Directory.systemTemp.createTempSync('wipe-pcm-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final wa = _open(Directory('${root.path}/a')..createSync(), lib, 'a');
    final wb = _open(Directory('${root.path}/b')..createSync(), lib, 'b');
    addTearDown(wa.close);
    addTearDown(wb.close);
    await _installAvWipePair(wa, Directory('${root.path}/a'));
    await _installAvWipePair(wb, Directory('${root.path}/b'));
    final clips =
        wa.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
    wa.setWipeTransition(
      clips[0]['id'] as String,
      clips[1]['id'] as String,
      Q.of(1, 5),
      Q.of(1, 5),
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
      reason: 'wipe must not alter program audio PCM (with vs without)',
    );
  });
}
