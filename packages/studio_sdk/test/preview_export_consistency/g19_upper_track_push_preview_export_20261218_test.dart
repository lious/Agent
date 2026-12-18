import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G19: Upper-track directional push with geometric coverage preserved in
/// pure-Dart linear-light stack, preview == real encodeS1 export.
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

/// Using real StudioWorkspace edits, move clips[1] and clips[2] onto a new
/// upper video track (order=1) trimmed to [0..0.5s) and [0.5s..1s) with
/// 0.5s handles on both sides, keeping clips[0] on bottom track (order=0).
({String bottomClipId, String upperLeftId, String upperRightId, String upperTrackId, String bottomTrackId, String seqId})
_setupTwoTrackUpperPush(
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

  // Trim c1Orig and c2Orig while they are on v0 (tracks[0]) so both have 0.25s+ handles
  // and 0.5s duration, then copy them onto v1 and remove them from v0.
  w.edit(
    TrimClip(c1Orig, 'out', Q(BigInt.from(-1), BigInt.two)),
    expectedRevision: w.current.revision,
  );
  w.edit(
    TrimClip(c2Orig, 'in', Q(BigInt.from(3), BigInt.from(10))),
    expectedRevision: w.current.revision,
  );
  w.edit(
    TrimClip(c2Orig, 'out', Q(BigInt.from(-1), BigInt.from(5))),
    expectedRevision: w.current.revision,
  );

  // Add upper video track (order = 1).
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

  w.edit(
    PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final upperLeftId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(
    PasteClips(p2, at: Q(BigInt.one, BigInt.two), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final upperRightId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != upperLeftId);

  if (bottomGapFirstHalf) {
    // Trim bottom clip 'in' by +0.5s so [0..0.5s) is a gap on v0 and [0.5..1s) is red.
    w.edit(
      TrimClip(c0Id, 'in', Q(BigInt.one, BigInt.two)),
      expectedRevision: w.current.revision,
    );
  }

  if (direction != null) {
    w.edit(
      SetPushTransition(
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

/// Single-track blue [0..0.5s) -> green [0.5s..1s) push reference.
Future<StudioWorkspace> _singleTrackPush(
  Directory root, String lib, String id, File blue, File green, String direction) async {
  final w = await _imported(root, lib, id, [blue, green]);
  final sClips = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(sClips[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
  final rightPayload = buildClipboard(w.current, [sClips[1]]);
  w.edit(DeleteClip(sClips[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(rightPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
  final c = _trackClipIds(_videoTracks(w).first);
  w.edit(
    SetPushTransition(c[0], c[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6)), direction: direction),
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

/// Patterned clip: base colour with a white/magenta vertical band at x in
/// [16,32) and a black/yellow vertical band at x in [80,96), plus a horizontal
/// band pair, so the source coordinate moved by push is observable.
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

/// Pattern class of a decoded pixel: W white, K black, B blue, G green,
/// M magenta, Y yellow. Green is dark (G ~= 107) so it is separated from black
/// by a lower threshold.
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

/// Exact analytical expectation from native render_push_frame source rules.
String _expectedPattern(int x, int y, double p, String d) {
  const w = 128, h = 72;
  final horiz = d == 'left' || d == 'right';
  var s = _disp(p, horiz ? w : h);
  if (d == 'right' || d == 'down') s = -s;
  if (horiz) {
    final sx = x + s;
    final ox = d == 'left' ? x + s - w : x + s + w;
    if (sx >= 0 && sx < w) return _srcLeft(sx, y);
    return _srcRight(ox, y);
  }
  final sy = y + s;
  final oy = d == 'up' ? y + s - h : y + s + h;
  if (sy >= 0 && sy < h) return _srcLeft(x, sy);
  return _srcRight(x, oy);
}

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File blue, File green})> media(String tag, {bool tone = false}) async {
    final root = Directory.systemTemp.createTempSync('g19-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
    );
  }

  group('PEC G19 upper-track directional push preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper PiP (sx=sy=0.5) blue->green push left reveals bottom red outside PiP, preview == export byte-exact', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await _imported(m.root, lib, 'g19-s1', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpperPush(w, direction: 'left');
      _pip(w, built.upperLeftId, built.upperRightId, 0.5);

      const frames = [12, 15, 18];
      final exp = await _exportCaptures(w, m.root, 's1-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        final corner = _rgbaAt(pre, 128, 4, 4);
        expect(_isRed(corner), isTrue, reason: 'frame $f corner $corner (bottom red, not black)');
      }
      final mid = exp[15]!;
      // push left: outgoing blue is pushed out to the left, incoming green enters from the right.
      // PiP 0.5 content lives in x in [32,96). At midpoint s=64 the outgoing blue
      // PiP moves to x in [0,32) and the incoming green PiP enters at x in [96,128);
      // x=40 and x=88 sample uncovered PiP padding, where bottom red shows through.
      expect(_isBlue(_rgbaAt(mid, 128, 16, 36)), isTrue, reason: 'outgoing blue PiP moved left ${_rgbaAt(mid, 128, 16, 36)}');
      expect(_isGreen(_rgbaAt(mid, 128, 112, 36)), isTrue, reason: 'incoming green PiP from right ${_rgbaAt(mid, 128, 112, 36)}');
      expect(_isRed(_rgbaAt(mid, 128, 40, 36)), isTrue, reason: 'uncovered moved padding shows bottom red ${_rgbaAt(mid, 128, 40, 36)}');
      expect(_isRed(_rgbaAt(mid, 128, 88, 36)), isTrue, reason: 'uncovered moved padding shows bottom red ${_rgbaAt(mid, 128, 88, 36)}');
    });

    test('S2: four directions x early/mid/late frames: preview == export, boundary even and leg selection identical to single-track push', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const frames = [12, 15, 18];
      for (final dir in ['left', 'right', 'up', 'down']) {
        final w = await _imported(m.root, lib, 'g19-s2-$dir', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        _setupTwoTrackUpperPush(w, direction: dir);
        final ws = await _singleTrackPush(m.root, lib, 'g19-s2-single-$dir', m.blue, m.green, dir);
        addTearDown(ws.close);

        final exp = await _exportCaptures(w, m.root, 's2-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$dir frame $f preview != export');
          final single = await _preview(ws, f);
          // Single-track native push passes through an extra RGBA->YUV420->RGBA
          // round trip (render_push_frame), so colours differ slightly from the
          // coverage-layer path; geometry (which leg each pixel shows) must match.
          var legMismatch = 0;
          for (var y = 0; y < 72; y++) {
            for (var x = 0; x < 128; x++) {
              if (_leg(_rgbaAt(pre, 128, x, y)) != _leg(_rgbaAt(single, 128, x, y))) legMismatch++;
            }
          }
          expect(legMismatch, 0, reason: '$dir frame $f leg selection differs from single-track push');
          final horizontalDir = dir == 'left' || dir == 'right';
          var maxDelta = 0;
          for (var i = 0; i < pre.length; i++) {
            final dd = (pre[i] - single[i]).abs();
            if (dd > maxDelta) maxDelta = dd;
          }
          expect(maxDelta, lessThanOrEqualTo(horizontalDir ? 2 : 40),
              reason: '$dir frame $f colour delta vs single-track push = $maxDelta');

          final horizontal = dir == 'left' || dir == 'right';
          final n = horizontal ? 128 : 72;
          List<String> legsOf(Uint8List img) => [
            for (var i = 0; i < n; i++)
              horizontal ? _leg(_rgbaAt(img, 128, i, 36)) : _leg(_rgbaAt(img, 128, 64, i)),
          ];
          final legs = legsOf(pre);
          expect(legs, legsOf(single), reason: '$dir frame $f legs');
          expect(legs.every((l) => l == 'blue' || l == 'green'), isTrue, reason: '$dir frame $f $legs');
          var changes = 0;
          for (var i = 1; i < n; i++) {
            if (legs[i] != legs[i - 1]) {
              changes++;
              expect(i.isEven, isTrue, reason: '$dir frame $f boundary at $i not even');
            }
          }
          expect(changes, lessThanOrEqualTo(1));
          if (f == 15) expect(changes, 1, reason: '$dir midpoint must show both legs');
        }
      }
    });

    test('S2b: patterned legs, four directions x early/mid/late: every pixel pattern class of upper-track push equals single-track push and the exact analytical source placement; preview == export byte-exact', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2b');
      const frames = [12, 15, 18];

      // S2 source coordinates: patterned legs make the moved source position
      // observable. Every pixel's pattern class of the upper-track push must
      // equal the single-track push and the exact analytical placement.
      final bp = await _patternClip(m.root, 'blue-pattern', 'blue', 'white', 'black');
      final gp = await _patternClip(m.root, 'green-pattern', 'green', 'magenta', 'yellow');
      for (final dir in ['left', 'right', 'up', 'down']) {
        final w = await _imported(m.root, lib, 'g19-s2-pat-$dir', [m.red, bp, gp]);
        addTearDown(w.close);
        _setupTwoTrackUpperPush(w, direction: dir);
        final ws = await _singleTrackPush(m.root, lib, 'g19-s2-pat-single-$dir', bp, gp, dir);
        addTearDown(ws.close);
        final exp = await _exportCaptures(w, m.root, 's2-pat-$dir-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'pattern $dir frame $f preview != export');
          final single = await _preview(ws, f);
          // Colour magnitude vs the single-track reference is NOT asserted here:
          // the patterned clips carry saturated bands whose horizontal edges make
          // the single-track render_push_frame RGBA->YUV420->RGBA round trip
          // shift chroma by up to ~50 inside the same band. Placement is checked
          // by pattern class of every pixel instead (0 px spatial shift).
          const progressByFrame = {12: 0.2, 15: 0.5, 18: 0.8};
          var upperMismatch = 0;
          var singleMismatch = 0;
          var classMismatch = 0;
          for (var y = 0; y < 72; y++) {
            for (var x = 0; x < 128; x++) {
              final e = _expectedPattern(x, y, progressByFrame[f]!, dir);
              final cu = _patClass(_rgbaAt(pre, 128, x, y));
              final cs = _patClass(_rgbaAt(single, 128, x, y));
              if (cu != e) upperMismatch++;
              if (cs != e) singleMismatch++;
              if (cu != cs) classMismatch++;
            }
          }
          expect(upperMismatch, 0,
              reason: 'pattern $dir frame $f upper-track push differs from analytical source placement at $upperMismatch px');
          expect(singleMismatch, 0,
              reason: 'pattern $dir frame $f single-track push differs from analytical source placement at $singleMismatch px');
          expect(classMismatch, 0, reason: 'pattern $dir frame $f class differs from single-track push');
        }
      }
    });

    test('S3: full-frame upper push (no transform/crop, opacity 1) matches single-track push leg selection, preview == export byte-exact', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final w = await _imported(m.root, lib, 'g19-s3', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      _setupTwoTrackUpperPush(w, direction: 'right');
      final ws = await _singleTrackPush(m.root, lib, 'g19-s3-single', m.blue, m.green, 'right');
      addTearDown(ws.close);
      const frames = [11, 15, 19];
      final exp = await _exportCaptures(w, m.root, 's3-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        final single = await _preview(ws, f);
        var legMismatch = 0;
        for (var y = 0; y < 72; y++) {
          for (var x = 0; x < 128; x++) {
            if (_leg(_rgbaAt(pre, 128, x, y)) != _leg(_rgbaAt(single, 128, x, y))) legMismatch++;
          }
        }
        expect(legMismatch, 0, reason: 'frame $f leg selection differs from single-track push');
        var maxDelta = 0;
        for (var i = 0; i < pre.length; i++) {
          final dd = (pre[i] - single[i]).abs();
          if (dd > maxDelta) maxDelta = dd;
        }
        // direction right: horizontal, native round-trip delta <= 2 (see S2).
        expect(maxDelta, lessThanOrEqualTo(2), reason: 'frame $f colour delta vs single-track push = $maxDelta');
      }
    });

    test('S4: upper PiP push + G15 non-black opaque backgroundRGBA reveals lower track and background in bottom gap', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final w = await _imported(m.root, lib, 'g19-s4', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpperPush(w, direction: 'up', bottomGapFirstHalf: true);
      w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.9, 1]), expectedRevision: w.current.revision);
      _pip(w, built.upperLeftId, built.upperRightId, 0.5);

      final exp = await _exportCaptures(w, m.root, 's4-out', [12, 16]);
      final pre12 = await _preview(w, 12);
      final pre16 = await _preview(w, 16);
      expect(_bytesEqual(pre12, exp[12]!), isTrue);
      expect(_bytesEqual(pre16, exp[16]!), isTrue);
      final corner12 = _rgbaAt(pre12, 128, 4, 4);
      expect((corner12[0] - 51).abs(), lessThanOrEqualTo(2));
      expect((corner12[1] - 153).abs(), lessThanOrEqualTo(2));
      expect((corner12[2] - 230).abs(), lessThanOrEqualTo(2));
      expect(_isRed(_rgbaAt(pre16, 128, 4, 4)), isTrue);
    });

    test('S5: upper right clip opacity 0.5 attenuates incoming coverage so bottom red shows through, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final w = await _imported(m.root, lib, 'g19-s5', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpperPush(w, direction: 'down');
      w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

      final pre = await _preview(w, 19);
      final exp = (await _exportCaptures(w, m.root, 's5-out', [19]))[19]!;
      expect(_bytesEqual(pre, exp), isTrue);
      // push down: incoming green occupies the top; outgoing blue the bottom.
      final top = _rgbaAt(pre, 128, 64, 2);
      expect(top[0], greaterThan(60), reason: 'bottom red should show through right opacity 0.5: $top');
      expect(top[1], greaterThan(55), reason: 'green incoming should contribute: $top');
      expect(_isBlue(_rgbaAt(pre, 128, 64, 70)), isTrue, reason: 'outgoing blue bottom ${_rgbaAt(pre, 128, 64, 70)}');
    });

    test('S6: 3-track stack (middle push, top small yellow PiP) preserves order; G17 upper dissolve regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final w = await _imported(m.root, lib, 'g19-s6', [m.red, m.blue, m.green, yellow]);
      addTearDown(w.close);

      final yellowOrigId = _trackClipIds(_videoTracks(w).first)[3];
      final yellowPayload = buildClipboard(w.current, [yellowOrigId]);
      w.edit(DeleteClip(yellowOrigId, ripple: true), expectedRevision: w.current.revision);

      final built = _setupTwoTrackUpperPush(w, direction: 'left');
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
      expect(_isBlue(_rgbaAt(pre, 128, 32, 36)), isTrue, reason: 'middle outgoing ${_rgbaAt(pre, 128, 32, 36)}');
      expect(_isGreen(_rgbaAt(pre, 128, 96, 36)), isTrue, reason: 'middle incoming ${_rgbaAt(pre, 128, 96, 36)}');
      expect(_isRed(_rgbaAt(pre, 128, 4, 4)), isTrue);

      final wd = await _imported(m.root, lib, 'g19-s6-dissolve', [m.red, m.blue, m.green]);
      addTearDown(wd.close);
      final bd = _setupTwoTrackUpperPush(wd);
      wd.edit(
        SetDissolve(bd.upperLeftId, bd.upperRightId, Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6))),
        expectedRevision: wd.current.revision,
      );
      final preD = await _preview(wd, 15);
      final expD = (await _exportCaptures(wd, m.root, 's6-dissolve-out', [15]))[15]!;
      expect(_bytesEqual(preD, expD), isTrue);
      final cD = _rgbaAt(preD, 128, 64, 36);
      expect(cD[0], lessThan(40));
      expect(cD[1], greaterThan(60));
      expect(cD[2], greaterThan(80));
    });

    test('S7: upper push (G19) and slide (G20) are admitted with preview == export; upper zoom still fails closed on preview & export with S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final sixth = Q(BigInt.one, BigInt.from(6));
      {
        final w = await _imported(m.root, lib, 'g19-s7-push', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpperPush(w);
        w.edit(SetPushTransition(built.upperLeftId, built.upperRightId, sixth, sixth, direction: 'left'),
            expectedRevision: w.current.revision);
        final pre = await _preview(w, 15);
        final exp = (await _exportCaptures(w, m.root, 's7-push-out', [15]))[15]!;
        expect(_bytesEqual(pre, exp), isTrue);
        expect(_isBlue(_rgbaAt(pre, 128, 4, 36)), isTrue, reason: 'outgoing blue left');
        expect(_isGreen(_rgbaAt(pre, 128, 124, 36)), isTrue, reason: 'incoming green right');
      }
      for (final kind in ['slide', 'zoom']) {
        final w = await _imported(m.root, lib, 'g19-s7-$kind', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpperPush(w);
        final EditOperation op = switch (kind) {
          'slide' => SetSlideTransition(built.upperLeftId, built.upperRightId, sixth, sixth, direction: 'left'),
          _ => SetZoomTransition(built.upperLeftId, built.upperRightId, sixth, sixth, mode: 'zoomIn'),
        };
        w.edit(op, expectedRevision: w.current.revision);
        if (kind == 'slide') {
          // PEC G20: upper-track slide is admitted with preview == export.
          final pre = await _preview(w, 15);
          final exp = (await _exportCaptures(w, m.root, 's7-$kind-out', [15]))[15]!;
          expect(_bytesEqual(pre, exp), isTrue);
          expect(_isGreen(_rgbaAt(pre, 128, 4, 36)), isTrue, reason: 'incoming green left');
          expect(_isBlue(_rgbaAt(pre, 128, 124, 36)), isTrue, reason: 'stationary outgoing blue right');
          continue;
        }
        await expectLater(() => _preview(w, 15), _unsupported);
        await expectLater(() => _exportCaptures(w, m.root, 's7-$kind-out', [15]), _unsupported);
      }
    });

    test('S8: bottom-track push + upper PiP zero regression; program audio PCM unchanged with upper-track push', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);
      final sixth = Q(BigInt.one, BigInt.from(6));

      // Bottom blue->green push, upper red 0.5x PiP.
      final blueTone = await _colorClip(m.root, 'blue-tone', 'blue', withTone: true);
      final w = await _imported(m.root, lib, 'g19-s8', [blueTone, m.green, m.red]);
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
      w.edit(SetPushTransition(bClips[0], bClips[1], sixth, sixth, direction: 'left'), expectedRevision: w.current.revision);

      final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v1Id = const Uuid().v7();
      v1['id'] = v1Id;
      v1['items'] = <dynamic>[];
      v1['order'] = 1;
      v1['name'] = 'Video 2';
      w.edit(AddTrack(v1), expectedRevision: w.current.revision);
      w.edit(PasteClips(redPayload, at: Q.of(0), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
      final upperRedId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
      w.edit(SetClipTransform(upperRedId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
          expectedRevision: w.current.revision);

      const frames = [12, 15, 18];
      late Map<int, Uint8List> exp;
      exp = await _exportCaptures(w, m.root, 's8-bottom-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'bottom push frame $f preview != export');
        expect(_isRed(_rgbaAt(pre, 128, 64, 36)), isTrue, reason: 'upper PiP red at centre');
      }
      expect(_isBlue(_rgbaAt(exp[15]!, 128, 4, 4)), isTrue, reason: 'bottom push outgoing left');
      expect(_isGreen(_rgbaAt(exp[15]!, 128, 124, 4)), isTrue, reason: 'bottom push incoming right');

      // Upper-track push must not change program audio vs same project without it.
      final wa = await _imported(m.root, lib, 'g19-s8-audio', [m.blue, m.green, m.red]);
      addTearDown(wa.close);
      final built = _setupTwoTrackUpperPush(wa);
      final basePcm = await captureExportProgramPcm(() async {
        await wa.exportVideo(File('${m.root.path}/s8-base.mp4'),
            captureFrames: const [15], includeEmbeddedAudio: true, includeEmbeddedAudioInProgramAudio: true);
      });
      wa.edit(SetPushTransition(built.upperLeftId, built.upperRightId, sixth, sixth, direction: 'left'),
          expectedRevision: wa.current.revision);
      late Map<String, dynamic> receipt;
      final pushPcm = await captureExportProgramPcm(() async {
        receipt = await wa.exportVideo(File('${m.root.path}/s8-push.mp4'),
            captureFrames: const [15], includeEmbeddedAudio: true, includeEmbeddedAudioInProgramAudio: true);
      });
      expect(receipt['audioSamples'], greaterThan(0));
      expect(pushPcm.length, basePcm.length);
      expect(_bytesEqual(pushPcm, basePcm), isTrue);
    });
  });
}
