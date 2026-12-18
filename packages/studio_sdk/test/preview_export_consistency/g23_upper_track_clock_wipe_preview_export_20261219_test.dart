import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G23: Upper-track clockWipe (studio.fx/clockWipeTransition) with
/// geometric coverage preserved, hard-edged 12-o'clock polar sector per-pixel
/// leg selection identical to clockWipeSelectsIncoming,
/// preview == real encodeS1 export.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _rgbaAt(Uint8List rgba, int width, int x, int y) {
  final off = (y * width + x) * 4;
  return [rgba[off], rgba[off + 1], rgba[off + 2], rgba[off + 3]];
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

Future<File> _colorClip(
  Directory root,
  String name,
  String color, {
  int width = 128,
  int height = 72,
  int durationSeconds = 1,
  bool withTone = false,
  bool oddYuv444 = false,
}) async {
  // libx264/yuv420p requires even dimensions; odd-sized sources use H.264 yuv444p.
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${width}x$height:r=30:d=$durationSeconds',
    if (withTone) ...['-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=$durationSeconds'],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', oddYuv444 ? 'yuv444p' : 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ];
  final r = await Process.run('ffmpeg', args);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

List<Map> _videoTracks(StudioWorkspace w) =>
    ((w.current.toJson()['sequences'] as List).first['tracks'] as List)
        .cast<Map>()
        .where((t) => t['kind'] == 'video')
        .toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

List<String> _trackClipIds(Map track) => [
  for (final i in (track['items'] as List).cast<Map>())
    if (i['source'] != null) i['id'] as String,
];

({String bottomClipId, String upperLeftId, String upperRightId, String upperTrackId, String bottomTrackId, String seqId})
_setupTwoTrackUpper(
  StudioWorkspace w, {
  String? clockDirection,
  bool bottomGapFirstHalf = false,
}) {
  final seqId = (w.current.toJson()['sequences'] as List).first['id'] as String;
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final origClips = _trackClipIds(v0);
  final c0Id = origClips[0];
  final c1Orig = origClips[1];
  final c2Orig = origClips[2];

  w.edit(TrimClip(c1Orig, 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
  w.edit(TrimClip(c2Orig, 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
  w.edit(TrimClip(c2Orig, 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);

  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);

  final p1 = buildClipboard(w.current, [c1Orig]);
  final p2 = buildClipboard(w.current, [c2Orig]);
  w.edit(DeleteClip(c2Orig, ripple: true), expectedRevision: w.current.revision);
  w.edit(DeleteClip(c1Orig, ripple: true), expectedRevision: w.current.revision);

  w.edit(PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
  final upperLeftId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(PasteClips(p2, at: Q(BigInt.one, BigInt.two), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
  final upperRightId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != upperLeftId);

  if (bottomGapFirstHalf) {
    w.edit(TrimClip(c0Id, 'in', Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
  }

  if (clockDirection != null) {
    w.edit(
      SetClockWipeTransition(
        upperLeftId,
        upperRightId,
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
        direction: clockDirection,
      ),
      expectedRevision: w.current.revision,
    );
  }

  return (
    bottomClipId: c0Id,
    upperLeftId: upperLeftId,
    upperRightId: upperRightId,
    upperTrackId: v1Id,
    bottomTrackId: v0Id,
    seqId: seqId,
  );
}

Future<Uint8List> _preview(StudioWorkspace w, int frame) async {
  final d = w.current.toJson();
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final doc = w.current;
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => doc,
      previewDocumentAt: w.previewTimelineDocumentAt,
      previewLayerDocumentAt: w.previewTimelineLayerDocumentAt,
      composeVideoTrackStack: media.composeVideoTrackStackAsync,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
    rgbaToYuv420: media.convertProgramRgbaToYuv420,
    yuv420ToDisplayRgba: media.previewProgramYuv420,
    sequenceFps: FrameRate(seq['frameRate']['n'], seq['frameRate']['d']),
  );
  final rgba = await compositor.composePixels(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      ),
      deliveryFrameIndex: frame,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return Uint8List.fromList(rgba.rgba);
}

Future<Map<int, Uint8List>> _exportCaptures(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames, {
  bool includeAudio = false,
}) async {
  final receipt = await w.exportVideo(
    File('${root.path}/$name.mp4'),
    captureFrames: frames,
    includeEmbeddedAudio: includeAudio,
    includeEmbeddedAudioInProgramAudio: includeAudio,
  );
  final caps = receipt['preEncoderRgbaDiagnostic'] as List;
  expect(caps.length, frames.length);
  return {
    for (final c in caps.cast<Map>())
      c['frame'] as int: Uint8List.fromList((c['rgba'] as List).cast<int>()),
  };
}

Future<StudioWorkspace> _imported(Directory root, String lib, String id, List<File> files) async {
  final w = _open(root, lib, id);
  w.openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  return w;
}

Future<StudioWorkspace> _singleTrackClock(
  Directory root,
  String lib,
  String id,
  File left,
  File right,
  String direction,
) async {
  final w = await _imported(root, lib, id, [left, right]);
  final sClips = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(sClips[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
  final rightPayload = buildClipboard(w.current, [sClips[1]]);
  w.edit(DeleteClip(sClips[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(rightPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
  final c = _trackClipIds(_videoTracks(w).first);
  w.edit(
    SetClockWipeTransition(
      c[0],
      c[1],
      Q(BigInt.one, BigInt.from(6)),
      Q(BigInt.one, BigInt.from(6)),
      direction: direction,
    ),
    expectedRevision: w.current.revision,
  );
  return w;
}

void _pip(StudioWorkspace w, String a, String b, double s) {
  for (final cid in [a, b]) {
    w.edit(SetClipTransform(cid, {...identityTransform2d, 'scaleX': s, 'scaleY': s}),
        expectedRevision: w.current.revision);
  }
}

bool _isRed(List<int> p) => p[0] > 180 && p[1] < 40 && p[2] < 40;
bool _isBlue(List<int> p) => p[2] > 150 && p[0] < 60 && p[1] < 60;
bool _isGreen(List<int> p) => p[1] > 80 && p[0] < 60 && p[2] < 60;
bool _isYellow(List<int> p) => p[0] > 180 && p[1] > 180 && p[2] < 60;

/// Progress of the upper clockWipe window at delivery frame [f] (30 fps,
/// cut 0.5 s, before = after = 1/6 s).
double _prog(int f) => ((f / 30.0 - (0.5 - 1.0 / 6.0)) / (1.0 / 3.0)).clamp(0.0, 1.0);

/// Expected selected leg at program pixel (x, y) per the pure-Dart reference.
bool _incoming(int x, int y, int f, String dir, {int w = 128, int h = 72}) =>
    clockWipeSelectsIncoming(x, y, w, h, _prog(f), dir);

/// True iff [clockWipeSelectsIncoming] changes within the 2 px neighbourhood of (x, y).
bool _nearEdge(int x, int y, int f, String dir, {int w = 128, int h = 72}) {
  final ref = _incoming(x, y, f, dir, w: w, h: h);
  for (var dy = -2; dy <= 2; dy++) {
    for (var dx = -2; dx <= 2; dx++) {
      final xx = x + dx, yy = y + dy;
      if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
      if (_incoming(xx, yy, f, dir, w: w, h: h) != ref) return true;
    }
  }
  return false;
}

/// Interior pixels (outside 2 px chroma band) selecting [incoming] leg, sampled on a grid.
List<List<int>> _sidePixels(int f, String dir, bool incoming, {int w = 128, int h = 72}) => [
  for (var y = 2; y < h; y += 4)
    for (var x = 2; x < w; x += 4)
      if (!_nearEdge(x, y, f, dir, w: w, h: h) && _incoming(x, y, f, dir, w: w, h: h) == incoming) [x, y],
];

int _maxDelta(Uint8List a, Uint8List b) {
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

final _unsupported = throwsA(
  isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
);

final _sixth = Q(BigInt.one, BigInt.from(6));

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File blue, File green})> media(String tag, {bool tone = false}) async {
    final root = Directory.systemTemp.createTempSync('g23-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
    );
  }

  group('PEC G23 upper-track clockWipe preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper PiP clockWipe clockwise & counterClockwise, early/mid/late: preview == export; selected side matches clockWipeSelectsIncoming; outside PiP shows bottom red', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      const frames = [12, 15, 18];
      for (final dir in ['clockwise', 'counterClockwise']) {
        final w = await _imported(m.root, lib, 'g23-s1-$dir', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, clockDirection: dir);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        final exp = await _exportCaptures(w, m.root, 's1-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
          var checkedIn = 0, checkedOut = 0, outsidePip = 0;
          for (var y = 2; y < 72; y += 2) {
            for (var x = 2; x < 128; x += 2) {
              final insidePip = x >= 36 && x < 92 && y >= 22 && y < 50;
              final outside = x < 28 || x >= 100 || y < 14 || y >= 58;
              final px = _rgbaAt(pre, 128, x, y);
              if (insidePip && !_nearEdge(x, y, f, dir)) {
                final inc = _incoming(x, y, f, dir);
                if (inc) {
                  expect(_isGreen(px), isTrue, reason: '$dir f=$f ($x,$y) inside PiP selected right -> green, got $px');
                  checkedIn++;
                } else {
                  expect(_isBlue(px), isTrue, reason: '$dir f=$f ($x,$y) inside PiP selected left -> blue, got $px');
                  checkedOut++;
                }
              } else if (outside) {
                expect(_isRed(px), isTrue, reason: '$dir f=$f ($x,$y) outside PiP shows bottom red, got $px');
                outsidePip++;
              }
            }
          }
          print('G23 S1 $dir frame $f p=${_prog(f).toStringAsFixed(3)} insidePipRight=$checkedIn insidePipLeft=$checkedOut outsidePipRed=$outsidePip corner=${_rgbaAt(pre, 128, 4, 4)}');
          expect(outsidePip, greaterThan(0));
          expect(checkedIn, greaterThan(0), reason: '$dir f=$f must exercise right-selected PiP pixels');
          expect(checkedOut, greaterThan(0), reason: '$dir f=$f must exercise left-selected PiP pixels');
        }
      }
    });

    test('S2: upper full-frame opacity 1, clockwise & counterClockwise, early/mid/late: preview == export; vs single-track clockWipe per §2.6; odd source 127x71', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const frames = [12, 15, 18];
      for (final dir in ['clockwise', 'counterClockwise']) {
        final w = await _imported(m.root, lib, 'g23-s2-$dir', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, clockDirection: dir);
        final ws = await _singleTrackClock(m.root, lib, 'g23-s2-single-$dir', m.blue, m.green, dir);
        addTearDown(ws.close);
        final exp = await _exportCaptures(w, m.root, 's2-$dir-out', frames);
        var worst = 0;
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
          final single = await _preview(ws, f);
          final d = _maxDelta(pre, single);
          if (d > worst) worst = d;

          var mismatch = 0, mismatchOutsideBand = 0, bandMaxDelta = 0, interiorMaxDelta = 0;
          for (var y = 0; y < 72; y++) {
            for (var x = 0; x < 128; x++) {
              final a = _rgbaAt(pre, 128, x, y), b = _rgbaAt(single, 128, x, y);
              final aRight = a[1] > a[2], bRight = b[1] > b[2];
              final band = _nearEdge(x, y, f, dir);
              var dcMax = 0;
              for (var c = 0; c < 3; c++) {
                final dc = (a[c] - b[c]).abs();
                if (dc > dcMax) dcMax = dc;
              }
              if (band) {
                if (dcMax > bandMaxDelta) bandMaxDelta = dcMax;
              } else {
                if (dcMax > interiorMaxDelta) interiorMaxDelta = dcMax;
                expect(aRight, _incoming(x, y, f, dir),
                    reason: '$dir f=$f ($x,$y) upper side vs clockWipeSelectsIncoming, got $a');
              }
              if (aRight != bRight) {
                mismatch++;
                if (!band) mismatchOutsideBand++;
              }
            }
          }
          print('G23 S2 $dir frame $f p=${_prog(f).toStringAsFixed(3)} maxDelta=$d interiorMaxDelta=$interiorMaxDelta edgeBandMaxDelta=$bandMaxDelta sideMismatchPixels=$mismatch sideMismatchOutsideEdgeBand=$mismatchOutsideBand');
          expect(mismatchOutsideBand, 0, reason: '$dir f=$f sector edge offset must be 0 px outside 2 px chroma band');
          expect(interiorMaxDelta, lessThanOrEqualTo(3), reason: '$dir f=$f interior upper vs single-track delta');
        }
        print('G23 S2 $dir full-frame upper clockWipe max channel delta vs single-track clockWipe: $worst');
      }

      // Odd source size 127x71 fitted into 128x72 program canvas.
      final oddBlue = await _colorClip(m.root, 'blue-odd', 'blue', width: 127, height: 71, oddYuv444: true);
      final oddGreen = await _colorClip(m.root, 'green-odd', 'green', width: 127, height: 71, oddYuv444: true);
      for (final dir in ['clockwise', 'counterClockwise']) {
        final w = await _imported(m.root, lib, 'g23-s2-odd-$dir', [m.red, oddBlue, oddGreen]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, clockDirection: dir);
        final exp = await _exportCaptures(w, m.root, 's2-odd-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'odd $dir frame $f preview != export');
        }
        print('G23 S2 odd-source $dir f15 rightHalf=${_rgbaAt(exp[15]!, 128, 96, 36)} leftHalf=${_rgbaAt(exp[15]!, 128, 32, 36)}');
      }
    });

    test('S3: side isolation: pixels selecting left unchanged when right clip changes; pixels selecting right unchanged when left clip changes; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final magenta = await _colorClip(m.root, 'magenta', 'magenta');

      Future<Uint8List> run(String id, File left, File right, int frame, String dir) async {
        final w = await _imported(m.root, lib, id, [m.red, left, right]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, clockDirection: dir);
        final pre = await _preview(w, frame);
        final exp = (await _exportCaptures(w, m.root, '$id-out', [frame]))[frame]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: '$id preview != export');
        return pre;
      }

      bool near(List<int> a, List<int> b) => [0, 1, 2].every((c) => (a[c] - b[c]).abs() <= 3);

      for (final dir in ['clockwise', 'counterClockwise']) {
        for (final f in [12, 15, 18]) {
          final base = await run('g23-s3-base-$dir-$f', m.blue, m.green, f, dir);
          final altRight = await run('g23-s3-altright-$dir-$f', m.blue, yellow, f, dir);
          final altLeft = await run('g23-s3-altleft-$dir-$f', magenta, m.green, f, dir);
          final leftSide = _sidePixels(f, dir, false);
          final rightSide = _sidePixels(f, dir, true);
          for (final xy in leftSide) {
            expect(near(_rgbaAt(base, 128, xy[0], xy[1]), _rgbaAt(altRight, 128, xy[0], xy[1])), isTrue,
                reason: '$dir f=$f left-selected $xy changed with right clip');
          }
          for (final xy in rightSide) {
            expect(near(_rgbaAt(base, 128, xy[0], xy[1]), _rgbaAt(altLeft, 128, xy[0], xy[1])), isTrue,
                reason: '$dir f=$f right-selected $xy changed with left clip');
          }
          expect(leftSide, isNotEmpty);
          expect(rightSide, isNotEmpty);
          expect(_bytesEqual(base, altLeft), isFalse, reason: '$dir f=$f changing left clip must change left-selected pixels');
          expect(_bytesEqual(base, altRight), isFalse, reason: '$dir f=$f changing right clip must change right-selected pixels');
          print('G23 S3 $dir frame $f leftSideSamples=${leftSide.length} rightSideSamples=${rightSide.length}');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 4)));

    test('S4: upper PiP clockWipe + G15 non-black opaque background: outside PiP shows lower track / background; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      for (final dir in ['clockwise', 'counterClockwise']) {
        final w = await _imported(m.root, lib, 'g23-s4-$dir', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, clockDirection: dir, bottomGapFirstHalf: true);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.8, 1.0]), expectedRevision: w.current.revision);
        const frames = [11, 14, 16, 18];
        final exp = await _exportCaptures(w, m.root, 's4-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
        }
        final early = _rgbaAt(exp[11]!, 128, 4, 4);
        final late = _rgbaAt(exp[18]!, 128, 4, 4);
        print('G23 S4 $dir corner f11=$early f14=${_rgbaAt(exp[14]!, 128, 4, 4)} f16=${_rgbaAt(exp[16]!, 128, 4, 4)} f18=$late');
        expect(early[2], greaterThan(early[0]), reason: '$dir early corner shows bluish background $early');
        expect(_isRed(late), isTrue, reason: '$dir late corner shows bottom red $late');
      }
    });

    test('S5: upper left opacity 0.5 and right opacity 0.5: preview == export; record §2.5 differences vs single-track reference', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      for (final dir in ['clockwise', 'counterClockwise']) {
        final w = await _imported(m.root, lib, 'g23-s5-$dir', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, clockDirection: dir);
        w.edit(SetClipOpacity(built.upperLeftId, 0.5), expectedRevision: w.current.revision);
        w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

        final ws = await _singleTrackClock(m.root, lib, 'g23-s5-single-$dir', m.blue, m.green, dir);
        addTearDown(ws.close);
        final sc = _trackClipIds(_videoTracks(ws).first);
        ws.edit(SetClipOpacity(sc[0], 0.5), expectedRevision: ws.current.revision);
        ws.edit(SetClipOpacity(sc[1], 0.5), expectedRevision: ws.current.revision);

        const frames = [12, 15, 18];
        final exp = await _exportCaptures(w, m.root, 's5-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
          final single = await _preview(ws, f);
          final lp = _sidePixels(f, dir, false), rp = _sidePixels(f, dir, true);
          final lxy = lp.isEmpty ? null : lp.first, rxy = rp.isEmpty ? null : rp.first;
          print('G23 S5 $dir frame $f leftPx=$lxy upper=${lxy == null ? '-' : _rgbaAt(pre, 128, lxy[0], lxy[1])} single=${lxy == null ? '-' : _rgbaAt(single, 128, lxy[0], lxy[1])} '
              'rightPx=$rxy upper=${rxy == null ? '-' : _rgbaAt(pre, 128, rxy[0], rxy[1])} single=${rxy == null ? '-' : _rgbaAt(single, 128, rxy[0], rxy[1])} maxDelta=${_maxDelta(pre, single)}');
          if (lxy != null) {
            final u = _rgbaAt(pre, 128, lxy[0], lxy[1]);
            final s = _rgbaAt(single, 128, lxy[0], lxy[1]);
            expect(u[0], greaterThan(s[0] + 20), reason: '$dir f=$f left-selected pixel: bottom red bleeds through $u vs single $s');
          }
        }
      }
    });

    test('S6: three-track stacking order preserved; G17 dissolve, G18 wipe, G19 push, G20 slide, G21 dipToColor, G22 irisWipe zero regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final w = await _imported(m.root, lib, 'g23-s6', [m.red, m.blue, m.green, yellow]);
      addTearDown(w.close);
      final origClips = _trackClipIds(_videoTracks(w).first);
      final yellowPayload = buildClipboard(w.current, [origClips[3]]);
      w.edit(DeleteClip(origClips[3], ripple: true), expectedRevision: w.current.revision);

      final built = _setupTwoTrackUpper(w, clockDirection: 'clockwise');
      _pip(w, built.upperLeftId, built.upperRightId, 0.6);

      final v2 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v2Id = const Uuid().v7();
      v2['id'] = v2Id;
      v2['items'] = <dynamic>[];
      v2['order'] = 2;
      v2['name'] = 'Video 3';
      w.edit(AddTrack(v2), expectedRevision: w.current.revision);
      w.edit(PasteClips(yellowPayload, at: Q.of(0), targetTrackMap: {built.bottomTrackId: v2Id}),
          expectedRevision: w.current.revision);
      final topClipId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v2Id)).single;
      w.edit(SetClipTransform(topClipId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
          expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's6-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);
      final center = _rgbaAt(pre, 128, 64, 36);
      expect(_isYellow(center), isTrue, reason: 'top yellow stays above clockWipe $center');
      // clockwise p=0.5: right half inside middle PiP (e.g. (90, 36)) -> green; left half (e.g. (38, 36)) -> blue.
      final midRight = _rgbaAt(pre, 128, 90, 36);
      final midLeft = _rgbaAt(pre, 128, 38, 36);
      print('G23 S6 center=$center midRight=$midRight midLeft=$midLeft corner=${_rgbaAt(pre, 128, 4, 4)}');
      expect(_isGreen(midRight), isTrue, reason: 'clockwise p=0.5 right half inside middle PiP -> green $midRight');
      expect(_isBlue(midLeft), isTrue, reason: 'clockwise p=0.5 left half inside middle PiP -> blue $midLeft');
      expect(_isRed(_rgbaAt(pre, 128, 4, 4)), isTrue, reason: 'corner outside middle PiP shows bottom red');

      for (final kind in ['dissolve', 'wipe', 'push', 'slide', 'dip', 'iris']) {
        final wr = await _imported(m.root, lib, 'g23-s6-$kind', [m.red, m.blue, m.green]);
        addTearDown(wr.close);
        final br = _setupTwoTrackUpper(wr);
        final EditOperation op = switch (kind) {
          'dissolve' => SetDissolve(br.upperLeftId, br.upperRightId, _sixth, _sixth),
          'wipe' => SetWipeTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          'push' => SetPushTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          'slide' => SetSlideTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          'dip' => SetDipToColorTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, colorRgb: const [255, 255, 255]),
          _ => SetIrisWipeTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, mode: 'open'),
        };
        wr.edit(op, expectedRevision: wr.current.revision);
        final pr = await _preview(wr, 15);
        final ex = (await _exportCaptures(wr, m.root, 's6-$kind-out', [15]))[15]!;
        expect(_bytesEqual(pr, ex), isTrue, reason: '$kind regression preview != export');
      }
    });

    test('S7: upper zoom still fails closed; upper lumaWipe refusal recorded honestly; upper clockWipe admitted with preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final w = await _imported(m.root, lib, 'g23-s7-zoom', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpper(w);
      w.edit(SetZoomTransition(built.upperLeftId, built.upperRightId, _sixth, _sixth, mode: 'zoomIn'),
          expectedRevision: w.current.revision);
      await expectLater(() => _preview(w, 15), _unsupported);
      await expectLater(() => _exportCaptures(w, m.root, 's7-zoom-out', [15]), _unsupported);

      // Upper lumaWipe: probe and record the exact observed refusal code honestly.
      final wl = await _imported(m.root, lib, 'g23-s7-luma', [m.red, m.blue, m.green]);
      addTearDown(wl.close);
      final bl = _setupTwoTrackUpper(wl);
      try {
        wl.edit(SetLumaWipe(bl.upperLeftId, bl.upperRightId, _sixth, _sixth, softness: 0.1),
            expectedRevision: wl.current.revision);
        for (final probe in <Future<void> Function()>[
          () async { await _preview(wl, 15); },
          () async { await _exportCaptures(wl, m.root, 's7-luma-out', [15]); },
        ]) {
          try {
            await probe();
            fail('upper lumaWipe must not render');
          } on StudioException catch (e) {
            print('G23 S7 upper lumaWipe refused with code ${e.code} path=${e.path}');
          }
        }
      } on StudioException catch (e) {
        print('G23 S7 upper lumaWipe not constructible via SetLumaWipe: ${e.code} path=${e.path}');
      }

      for (final dir in ['clockwise', 'counterClockwise']) {
        final wc = await _imported(m.root, lib, 'g23-s7-clock-$dir', [m.red, m.blue, m.green]);
        addTearDown(wc.close);
        _setupTwoTrackUpper(wc, clockDirection: dir);
        final pc = await _preview(wc, 15);
        final ec = (await _exportCaptures(wc, m.root, 's7-clock-$dir-out', [15]))[15]!;
        expect(_bytesEqual(pc, ec), isTrue, reason: '$dir upper clockWipe preview == export');
      }
    });

    test('S8: bottom-track clockWipe + upper PiP zero regression; program audio PCM unchanged with upper-track clockWipe', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);

      final blueTone = await _colorClip(m.root, 'blue-tone', 'blue', withTone: true);
      final w = await _imported(m.root, lib, 'g23-s8', [blueTone, m.green, m.red]);
      addTearDown(w.close);
      final v0 = _videoTracks(w).first;
      final v0Id = v0['id'] as String;
      final orig = _trackClipIds(v0);
      final redPayload = buildClipboard(w.current, [orig[2]]);
      w.edit(DeleteClip(orig[2], ripple: true), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
      final greenPayload = buildClipboard(w.current, [orig[1]]);
      w.edit(DeleteClip(orig[1], ripple: false), expectedRevision: w.current.revision);
      w.edit(PasteClips(greenPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
      final bClips = _trackClipIds(_videoTracks(w).first);
      w.edit(SetClockWipeTransition(bClips[0], bClips[1], _sixth, _sixth, direction: 'clockwise'),
          expectedRevision: w.current.revision);

      final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v1Id = const Uuid().v7();
      v1['id'] = v1Id;
      v1['items'] = <dynamic>[];
      v1['order'] = 1;
      v1['name'] = 'Video 2';
      w.edit(AddTrack(v1), expectedRevision: w.current.revision);
      w.edit(PasteClips(redPayload, at: Q.of(0), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
      final topRedId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
      w.edit(SetClipTransform(topRedId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}), expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's8-bottom-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);
      expect(_isRed(_rgbaAt(pre, 128, 64, 36)), isTrue, reason: 'upper red PiP center');
      // Bottom clockwise clockWipe at p=0.5: left half is outgoing blue, right half is incoming green.
      expect(_isBlue(_rgbaAt(pre, 128, 10, 36)), isTrue, reason: 'bottom blue on left half');
      expect(_isGreen(_rgbaAt(pre, 128, 118, 36)), isTrue, reason: 'bottom green on right half');

      final wa = await _imported(m.root, lib, 'g23-s8-audio', [m.red, m.blue, m.green]);
      addTearDown(wa.close);
      final ba = _setupTwoTrackUpper(wa);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wa, m.root, 's8-no-clock', [15], includeAudio: true);
      });
      wa.edit(SetClockWipeTransition(ba.upperLeftId, ba.upperRightId, _sixth, _sixth, direction: 'counterClockwise'),
          expectedRevision: wa.current.revision);
      final pcmWith = await captureExportProgramPcm(() async {
        await _exportCaptures(wa, m.root, 's8-with-clock', [15], includeAudio: true);
      });
      expect(pcmWith.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue);
    });
  });
}
