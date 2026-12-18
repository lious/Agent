import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G20: Upper-track directional slide (studio.fx/slideTransition) with
/// geometric coverage preserved in pure-Dart linear-light stack,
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
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${width}x$height:r=30:d=$durationSeconds',
    if (withTone) ...['-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=$durationSeconds'],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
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
_setupTwoTrackUpperSlide(
  StudioWorkspace w, {
  String? direction,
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

  if (direction != null) {
    w.edit(
      SetSlideTransition(
        upperLeftId,
        upperRightId,
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
        direction: direction,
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

Future<StudioWorkspace> _singleTrackSlide(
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
    SetSlideTransition(c[0], c[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6)), direction: direction),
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
bool _isBlue(List<int> p) => p[2] > 180 && p[0] < 40 && p[1] < 40;
bool _isGreen(List<int> p) => p[1] > 90 && p[0] < 40 && p[2] < 40;

String _leg(List<int> p) {
  if (_isBlue(p)) return 'blue';
  if (_isGreen(p)) return 'green';
  return 'other:$p';
}

final _unsupported = throwsA(
  isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
);

/// Patterned clip reused from G19 S2b: vertical bands at x in [16,32) and
/// [80,96), horizontal bands at y in [8,16) and [52,60).
Future<File> _patternClip(Directory root, String name, String base, String bandA, String bandB) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$base:s=128x72:r=30:d=1',
    '-vf',
    'drawbox=x=16:y=0:w=16:h=72:color=$bandA:t=fill,'
        'drawbox=x=80:y=0:w=16:h=72:color=$bandB:t=fill,'
        'drawbox=x=0:y=8:w=128:h=8:color=$bandA:t=fill,'
        'drawbox=x=0:y=52:w=128:h=8:color=$bandB:t=fill,'
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv', '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

int _rhe(double x) {
  final fl = x.floor();
  final fr = x - fl;
  if (fr < 0.5) return fl;
  if (fr > 0.5) return fl + 1;
  return fl.isEven ? fl : fl + 1;
}

int _disp(double p, int extent) => 2 * _rhe(p * extent / 2);

String _patClass(List<int> p) {
  final r = p[0] > 150, g = p[1] > 150, b = p[2] > 150;
  if (r && g && b) return 'W';
  if (r && b) return 'M';
  if (r && g) return 'Y';
  if (b) return 'B';
  if (p[1] > 60) return 'G';
  return 'K';
}

String _srcLeft(int x, int y) {
  if (y >= 8 && y < 16) return 'W';
  if (y >= 52 && y < 60) return 'K';
  if (x >= 16 && x < 32) return 'W';
  if (x >= 80 && x < 96) return 'K';
  return 'B';
}

String _srcRight(int x, int y) {
  if (y >= 8 && y < 16) return 'M';
  if (y >= 52 && y < 60) return 'Y';
  if (x >= 16 && x < 32) return 'M';
  if (x >= 80 && x < 96) return 'Y';
  return 'G';
}

/// Exact analytical expectation from native render_slide_frame source rules.
String _expectedSlidePattern(int x, int y, double p, String d) {
  const w = 128, h = 72;
  final horiz = d == 'left' || d == 'right';
  final s = _disp(p, horiz ? w : h);
  switch (d) {
    case 'left':
      if (x < s) return _srcRight(x + w - s, y);
      return _srcLeft(x, y);
    case 'right':
      if (x >= w - s) return _srcRight(x - w + s, y);
      return _srcLeft(x, y);
    case 'up':
      if (y < s) return _srcRight(x, y + h - s);
      return _srcLeft(x, y);
    case 'down':
      if (y >= h - s) return _srcRight(x, y - h + s);
      return _srcLeft(x, y);
  }
  throw StateError('unknown direction $d');
}

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File blue, File green})> media(String tag, {bool tone = false}) async {
    final root = Directory.systemTemp.createTempSync('g20-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
    );
  }

  group('PEC G20 upper-track directional slide preview == real encodeS1 export (S1-S8 + S2b)', () {
    test('S1: upper PiP (sx=sy=0.5) blue->green slide left reveals bottom red outside PiP & keeps stationary outgoing where incoming PiP is uncovered, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await _imported(m.root, lib, 'g20-s1', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpperSlide(w, direction: 'left');
      _pip(w, built.upperLeftId, built.upperRightId, 0.5);

      const frames = [12, 15, 18];
      final exp = await _exportCaptures(w, m.root, 's1-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        expect(_isRed(_rgbaAt(pre, 128, 4, 4)), isTrue, reason: 'frame $f corner shows bottom red');
      }
      final mid = exp[15]!;
      // PiP 0.5 lives in x in [32,96), y in [18,54).
      // Slide left at midpoint s=64: covered x in [0,64) samples incoming sx = x + 64.
      // Incoming PiP (sx in [32,96)) lands at x in [0,32) => green!
      // At x in [32,64): incoming sx in [96,128) has C_I=0, so stationary outgoing blue PiP shows!
      // At x in [64,96): uncovered by slide, stationary outgoing blue PiP shows!
      // At x in [96,128): uncovered by slide & outside outgoing PiP => bottom red shows!
      expect(_isGreen(_rgbaAt(mid, 128, 16, 36)), isTrue, reason: 'incoming green PiP slid to left ${_rgbaAt(mid, 128, 16, 36)}');
      expect(_isBlue(_rgbaAt(mid, 128, 48, 36)), isTrue, reason: 'stationary outgoing blue under uncovered incoming padding ${_rgbaAt(mid, 128, 48, 36)}');
      expect(_isBlue(_rgbaAt(mid, 128, 80, 36)), isTrue, reason: 'stationary outgoing blue outside slide region ${_rgbaAt(mid, 128, 80, 36)}');
      expect(_isRed(_rgbaAt(mid, 128, 112, 36)), isTrue, reason: 'outside both PiPs shows bottom red ${_rgbaAt(mid, 128, 112, 36)}');
    });

    test('S2: solid clips, four directions x early/mid/late: preview == export, coverage region & even displacement identical to single-track slide', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const frames = [12, 15, 18];
      var worstHorizDelta = 0;
      var worstVertDelta = 0;
      for (final dir in ['left', 'right', 'up', 'down']) {
        final w = await _imported(m.root, lib, 'g20-s2-$dir', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        _setupTwoTrackUpperSlide(w, direction: dir);
        final ws = await _singleTrackSlide(m.root, lib, 'g20-s2-single-$dir', m.blue, m.green, dir);
        addTearDown(ws.close);

        final exp = await _exportCaptures(w, m.root, 's2-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
          final single = await _preview(ws, f);
          var legMismatch = 0;
          for (var y = 0; y < 72; y++) {
            for (var x = 0; x < 128; x++) {
              if (_leg(_rgbaAt(pre, 128, x, y)) != _leg(_rgbaAt(single, 128, x, y))) legMismatch++;
            }
          }
          expect(legMismatch, 0, reason: '$dir frame $f leg selection differs from single-track slide');

          final horizontal = dir == 'left' || dir == 'right';
          var maxDelta = 0;
          for (var i = 0; i < pre.length; i++) {
            final dd = (pre[i] - single[i]).abs();
            if (dd > maxDelta) maxDelta = dd;
          }
          if (horizontal && maxDelta > worstHorizDelta) worstHorizDelta = maxDelta;
          if (!horizontal && maxDelta > worstVertDelta) worstVertDelta = maxDelta;
          expect(maxDelta, lessThanOrEqualTo(horizontal ? 2 : 40),
              reason: '$dir frame $f colour delta vs single-track slide = $maxDelta');

          final n = horizontal ? 128 : 72;
          List<String> legsOf(Uint8List img) => [
            for (var i = 0; i < n; i++)
              horizontal ? _leg(_rgbaAt(img, 128, i, 36)) : _leg(_rgbaAt(img, 128, 64, i)),
          ];
          final legs = legsOf(pre);
          expect(legs, legsOf(single), reason: '$dir frame $f legs');
          final boundary = legs.indexWhere((c) => c != legs.first);
          expect(boundary, greaterThan(0), reason: '$dir frame $f has split');
          expect(boundary.isEven, isTrue, reason: '$dir frame $f boundary $boundary must be even');
        }
      }
      // Record observed colour deltas in test output for R2 log.
      print('G20 S2 solid colour delta vs single-track slide: horiz=$worstHorizDelta, vert=$worstVertDelta');
    });

    test('S2b: patterned clips, four directions x early/mid/late: zero class mismatch & 0 px band-edge shift across upper slide, single-track slide, and analytical expectation', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g20-s2b-');
      addTearDown(() => root.deleteSync(recursive: true));
      final red = await _colorClip(root, 'red', 'red');
      final patL = await _patternClip(root, 'pat-l', 'blue', 'white', 'black');
      final patR = await _patternClip(root, 'pat-r', 'green', 'magenta', 'yellow');

      const frames = [12, 15, 18];
      const progressByFrame = {12: 0.2, 15: 0.5, 18: 0.8};
      for (final dir in ['left', 'right', 'up', 'down']) {
        final w = await _imported(root, lib, 'g20-s2b-$dir', [red, patL, patR]);
        addTearDown(w.close);
        _setupTwoTrackUpperSlide(w, direction: dir);
        final ws = await _singleTrackSlide(root, lib, 'g20-s2b-single-$dir', patL, patR, dir);
        addTearDown(ws.close);

        final exp = await _exportCaptures(w, root, 's2b-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
          final single = await _preview(ws, f);
          final p = progressByFrame[f]!;
          var upperVsExp = 0, singleVsExp = 0, upperVsSingle = 0;
          for (var y = 0; y < 72; y++) {
            for (var x = 0; x < 128; x++) {
              final cu = _patClass(_rgbaAt(pre, 128, x, y));
              final cs = _patClass(_rgbaAt(single, 128, x, y));
              final ce = _expectedSlidePattern(x, y, p, dir);
              if (cu != ce) upperVsExp++;
              if (cs != ce) singleVsExp++;
              if (cu != cs) upperVsSingle++;
            }
          }
          expect(upperVsExp, 0, reason: '$dir frame $f upper slide vs analytical expectation');
          expect(singleVsExp, 0, reason: '$dir frame $f single-track slide vs analytical expectation');
          expect(upperVsSingle, 0, reason: '$dir frame $f upper slide vs single-track slide');

          // Band-edge positions along every row and column must have 0 px shift.
          List<int> rowEdges(String Function(int) cls, int len) => [
            for (var i = 1; i < len; i++)
              if (cls(i) != cls(i - 1)) i,
          ];
          for (var y = 0; y < 72; y++) {
            final uE = rowEdges((x) => _patClass(_rgbaAt(pre, 128, x, y)), 128);
            final eE = rowEdges((x) => _expectedSlidePattern(x, y, p, dir), 128);
            expect(uE, equals(eE), reason: '$dir frame $f row $y band edges');
          }
          for (var x = 0; x < 128; x++) {
            final uE = rowEdges((y) => _patClass(_rgbaAt(pre, 128, x, y)), 72);
            final eE = rowEdges((y) => _expectedSlidePattern(x, y, p, dir), 72);
            expect(uE, equals(eE), reason: '$dir frame $f col $x band edges');
          }
        }
      }
    });

    test('S3: full-frame upper slide matches single-track slide coverage region and differs from same-parameter push midpoint', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final wSlide = await _imported(m.root, lib, 'g20-s3-slide', [m.red, m.blue, m.green]);
      addTearDown(wSlide.close);
      _setupTwoTrackUpperSlide(wSlide, direction: 'left');

      final wPush = await _imported(m.root, lib, 'g20-s3-push', [m.red, m.blue, m.green]);
      addTearDown(wPush.close);
      final bp = _setupTwoTrackUpperSlide(wPush);
      wPush.edit(
        SetPushTransition(bp.upperLeftId, bp.upperRightId, Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6)), direction: 'left'),
        expectedRevision: wPush.current.revision,
      );

      final ws = await _singleTrackSlide(m.root, lib, 'g20-s3-single', m.blue, m.green, 'left');
      addTearDown(ws.close);

      final pre = await _preview(wSlide, 15);
      final exp = (await _exportCaptures(wSlide, m.root, 's3-slide-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);

      final single = await _preview(ws, 15);
      for (var x = 0; x < 128; x++) {
        expect(_leg(_rgbaAt(pre, 128, x, 36)), equals(_leg(_rgbaAt(single, 128, x, 36))));
      }
      // Slide left: incoming green on left (x < 64), outgoing blue on right (x >= 64).
      // Push left: outgoing blue on left (x < 64), incoming green on right (x >= 64).
      final pushMid = await _preview(wPush, 15);
      expect(_bytesEqual(pre, pushMid), isFalse);
      expect(_isGreen(_rgbaAt(pre, 128, 16, 36)), isTrue);
      expect(_isBlue(_rgbaAt(pushMid, 128, 16, 36)), isTrue);
    });

    test('S4: upper PiP slide + G15 non-black opaque sequence background reveals bottom clip & background in gap', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final w = await _imported(m.root, lib, 'g20-s4', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpperSlide(w, direction: 'left', bottomGapFirstHalf: true);
      _pip(w, built.upperLeftId, built.upperRightId, 0.5);
      w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.8, 1.0]), expectedRevision: w.current.revision);

      const frames = [12, 16];
      final exp = await _exportCaptures(w, m.root, 's4-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
      }
      // Frame 12 (0.4s < 0.5s): bottom track is gap => corner shows cyan background!
      final bgCorner = _rgbaAt(exp[12]!, 128, 4, 4);
      expect(bgCorner[0], inInclusiveRange(35, 70), reason: 'G15 bg R $bgCorner');
      expect(bgCorner[1], inInclusiveRange(135, 175), reason: 'G15 bg G $bgCorner');
      expect(bgCorner[2], inInclusiveRange(185, 225), reason: 'G15 bg B $bgCorner');
      // Frame 16 (0.533s >= 0.5s): bottom red clip present => corner shows red!
      expect(_isRed(_rgbaAt(exp[16]!, 128, 4, 4)), isTrue);
    });

    test('S5: incoming opacity 0.5 blends semi-transparently over stationary outgoing in covered region, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final w = await _imported(m.root, lib, 'g20-s5', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpperSlide(w, direction: 'left');
      w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's5-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);

      // Covered left side (x=16): incoming green at 0.5 over stationary outgoing blue => both G and B significant.
      final cov = _rgbaAt(pre, 128, 16, 36);
      expect(cov[0], lessThan(30), reason: 'covered R $cov');
      expect(cov[1], greaterThan(60), reason: 'covered G from semi-transparent incoming $cov');
      expect(cov[2], greaterThan(120), reason: 'covered B from stationary outgoing beneath $cov');
      // Uncovered right side (x=100): stationary outgoing blue unchanged.
      expect(_isBlue(_rgbaAt(pre, 128, 100, 36)), isTrue);

      // Single-track reference with incoming opacity 0.5 fades incoming toward black (B ~ 0),
      // documenting the §2.3 honest semantic difference when outgoing is visible beneath.
      final ws = await _singleTrackSlide(m.root, lib, 'g20-s5-single', m.blue, m.green, 'left');
      addTearDown(ws.close);
      final sClips = _trackClipIds(_videoTracks(ws).first);
      ws.edit(SetClipOpacity(sClips[1], 0.5), expectedRevision: ws.current.revision);
      final single = await _preview(ws, 15);
      final singleCov = _rgbaAt(single, 128, 16, 36);
      expect(singleCov[2], lessThan(30), reason: 'single-track fades toward black $singleCov');
      expect(cov[2] - singleCov[2], greaterThan(100));
    });

    test('S6: three-track stacking order preserved; G17 dissolve, G18 wipe, G19 push zero regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final w = await _imported(m.root, lib, 'g20-s6', [m.red, m.blue, m.green, yellow]);
      addTearDown(w.close);
      final origClips = _trackClipIds(_videoTracks(w).first);
      final yellowPayload = buildClipboard(w.current, [origClips[3]]);
      w.edit(DeleteClip(origClips[3], ripple: true), expectedRevision: w.current.revision);

      final built = _setupTwoTrackUpperSlide(w, direction: 'left');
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
      expect(center[0] > 180 && center[1] > 180 && center[2] < 60, isTrue, reason: 'top yellow $center');
      // Middle 0.6x PiP: x in [25, 103). Slide left s=64: incoming green lands at x in [0, 39), outgoing blue at [25, 103).
      expect(_isGreen(_rgbaAt(pre, 128, 20, 36)), isTrue, reason: 'middle incoming green ${_rgbaAt(pre, 128, 20, 36)}');
      expect(_isBlue(_rgbaAt(pre, 128, 92, 36)), isTrue, reason: 'middle outgoing blue ${_rgbaAt(pre, 128, 92, 36)}');
      expect(_isRed(_rgbaAt(pre, 128, 4, 4)), isTrue, reason: 'bottom red corner');

      // G17 dissolve, G18 wipe, G19 push zero regression
      final sixth = Q(BigInt.one, BigInt.from(6));
      for (final kind in ['dissolve', 'wipe', 'push']) {
        final wr = await _imported(m.root, lib, 'g20-s6-$kind', [m.red, m.blue, m.green]);
        addTearDown(wr.close);
        final br = _setupTwoTrackUpperSlide(wr);
        final EditOperation op = switch (kind) {
          'dissolve' => SetDissolve(br.upperLeftId, br.upperRightId, sixth, sixth),
          'wipe' => SetWipeTransition(br.upperLeftId, br.upperRightId, sixth, sixth, direction: 'left'),
          _ => SetPushTransition(br.upperLeftId, br.upperRightId, sixth, sixth, direction: 'left'),
        };
        wr.edit(op, expectedRevision: wr.current.revision);
        final pr = await _preview(wr, 15);
        final ex = (await _exportCaptures(wr, m.root, 's6-$kind-out', [15]))[15]!;
        expect(_bytesEqual(pr, ex), isTrue, reason: '$kind regression preview != export');
      }
    });

    test('S7: upper zoom (and dipToColor) still fail closed on preview & export with S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final sixth = Q(BigInt.one, BigInt.from(6));
      for (final kind in ['zoom', 'dipToColor']) {
        final w = await _imported(m.root, lib, 'g20-s7-$kind', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpperSlide(w);
        final EditOperation op = switch (kind) {
          'zoom' => SetZoomTransition(built.upperLeftId, built.upperRightId, sixth, sixth, mode: 'zoomIn'),
          _ => SetDipToColorTransition(built.upperLeftId, built.upperRightId, sixth, sixth, colorRgb: const [0, 0, 0]),
        };
        w.edit(op, expectedRevision: w.current.revision);
        await expectLater(() => _preview(w, 15), _unsupported);
        await expectLater(() => _exportCaptures(w, m.root, 's7-$kind-out', [15]), _unsupported);
      }
    });

    test('S8: bottom-track slide + upper PiP zero regression; program audio PCM unchanged with upper-track slide', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);
      final sixth = Q(BigInt.one, BigInt.from(6));

      // Bottom blue->green slide, upper red 0.5x PiP.
      final blueTone = await _colorClip(m.root, 'blue-tone', 'blue', withTone: true);
      final w = await _imported(m.root, lib, 'g20-s8', [blueTone, m.green, m.red]);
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
      w.edit(SetSlideTransition(bClips[0], bClips[1], sixth, sixth, direction: 'left'), expectedRevision: w.current.revision);

      final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v1Id = const Uuid().v7();
      v1['id'] = v1Id;
      v1['items'] = <dynamic>[];
      v1['order'] = 1;
      v1['name'] = 'Video 2';
      w.edit(AddTrack(v1), expectedRevision: w.current.revision);
      w.edit(PasteClips(redPayload, at: Q.of(0), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
      final topRedId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
      w.edit(SetClipTransform(topRedId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}), expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's8-bottom-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);
      expect(_isRed(_rgbaAt(pre, 128, 64, 36)), isTrue);
      expect(_isGreen(_rgbaAt(pre, 128, 4, 36)), isTrue);
      expect(_isBlue(_rgbaAt(pre, 128, 124, 36)), isTrue);

      // Program audio PCM unchanged with upper-track slide.
      final wa = await _imported(m.root, lib, 'g20-s8-audio', [m.red, m.blue, m.green]);
      addTearDown(wa.close);
      final ba = _setupTwoTrackUpperSlide(wa);
      final pcmNoSlide = await captureExportProgramPcm(() async { await _exportCaptures(wa, m.root, 's8-no-slide', [15], includeAudio: true); });
      wa.edit(SetSlideTransition(ba.upperLeftId, ba.upperRightId, sixth, sixth, direction: 'left'),
          expectedRevision: wa.current.revision);
      final pcmWithSlide = await captureExportProgramPcm(() async { await _exportCaptures(wa, m.root, 's8-with-slide', [15], includeAudio: true); });
      expect(pcmWithSlide.length, greaterThan(0));
      expect(_bytesEqual(pcmNoSlide, pcmWithSlide), isTrue);
    });
  });
}
