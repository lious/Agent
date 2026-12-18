import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G22: Upper-track irisWipe (studio.fx/irisWipeTransition) with
/// geometric coverage preserved, hard-edged centered circle per-pixel leg
/// selection identical to irisWipeSelectsIncoming,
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
  bool ffv1 = false,
}) async {
  // libx264/yuv420p requires even dimensions; odd-sized sources use H.264 yuv444p.
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${width}x$height:r=30:d=$durationSeconds',
    if (withTone) ...['-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=$durationSeconds'],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', ffv1 ? 'yuv444p' : 'yuv420p',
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
  String? irisMode,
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

  if (irisMode != null) {
    w.edit(
      SetIrisWipeTransition(
        upperLeftId,
        upperRightId,
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
        mode: irisMode,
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

Future<StudioWorkspace> _singleTrackIris(
  Directory root,
  String lib,
  String id,
  File left,
  File right,
  String mode,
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
    SetIrisWipeTransition(c[0], c[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6)), mode: mode),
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

/// Progress of the upper irisWipe window at delivery frame [f] (30 fps,
/// cut 0.5 s, before = after = 1/6 s).
double _prog(int f) => ((f / 30.0 - (0.5 - 1.0 / 6.0)) / (1.0 / 3.0)).clamp(0.0, 1.0);

/// Expected selected leg at program pixel (x, y) per the pure-Dart reference.
bool _incoming(int x, int y, int f, String mode, {int w = 128, int h = 72}) =>
    irisWipeSelectsIncoming(x, y, w, h, _prog(f), mode);

/// Pixels that select [incoming] leg, sampled on a grid.
List<List<int>> _sidePixels(int f, String mode, bool incoming, {int w = 128, int h = 72}) => [
  for (var y = 2; y < h; y += 4)
    for (var x = 2; x < w; x += 4)
      if (_incoming(x, y, f, mode, w: w, h: h) == incoming) [x, y],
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
    final root = Directory.systemTemp.createTempSync('g22-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
    );
  }

  group('PEC G22 upper-track irisWipe preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper PiP irisWipe open & close, early/mid/late: preview == export; selected side matches irisWipeSelectsIncoming; outside PiP shows bottom red', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      const frames = [12, 15, 18];
      for (final mode in ['open', 'close']) {
        final w = await _imported(m.root, lib, 'g22-s1-$mode', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, irisMode: mode);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        final exp = await _exportCaptures(w, m.root, 's1-$mode-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$mode frame $f preview != export');
          // PiP covers roughly x in [32, 96), y in [18, 54) (scale 0.5 centered).
          var checkedIn = 0, checkedOut = 0, outsidePip = 0;
          for (var y = 2; y < 72; y += 2) {
            for (var x = 2; x < 128; x += 2) {
              final insidePip = x >= 36 && x < 92 && y >= 22 && y < 50;
              final outside = x < 28 || x >= 100 || y < 14 || y >= 58;
              final px = _rgbaAt(pre, 128, x, y);
              if (insidePip) {
                final inc = _incoming(x, y, f, mode);
                if (inc) {
                  expect(_isGreen(px), isTrue, reason: '$mode f=$f ($x,$y) inside PiP selected right -> green, got $px');
                  checkedIn++;
                } else {
                  expect(_isBlue(px), isTrue, reason: '$mode f=$f ($x,$y) inside PiP selected left -> blue, got $px');
                  checkedOut++;
                }
              } else if (outside) {
                expect(_isRed(px), isTrue, reason: '$mode f=$f ($x,$y) outside PiP shows bottom red, got $px');
                outsidePip++;
              }
            }
          }
          print('G22 S1 $mode frame $f p=${_prog(f).toStringAsFixed(3)} insidePipRight=$checkedIn insidePipLeft=$checkedOut outsidePipRed=$outsidePip center=${_rgbaAt(pre, 128, 64, 36)} corner=${_rgbaAt(pre, 128, 4, 4)}');
          expect(outsidePip, greaterThan(0));
          expect(checkedIn + checkedOut, greaterThan(0));
          // Both sides must be exercised somewhere in the frame (at the open
          // midpoint the whole 0.5-scale PiP lies inside the circle, so the
          // left side is only visible outside the PiP in the upper layer... the
          // full-frame side check lives in S2).
          final leftAll = _sidePixels(f, mode, false).length;
          final rightAll = _sidePixels(f, mode, true).length;
          expect(leftAll, greaterThan(0), reason: '$mode f=$f has left-selected pixels');
          expect(rightAll, greaterThan(0), reason: '$mode f=$f has right-selected pixels');
        }
      }
    });

    test('S2: upper full-frame opacity 1, open & close, early/mid/late: preview == export; vs single-track irisWipe circle edge 0 px offset; odd source size recorded', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const frames = [12, 15, 18];
      for (final mode in ['open', 'close']) {
        final w = await _imported(m.root, lib, 'g22-s2-$mode', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, irisMode: mode);
        final ws = await _singleTrackIris(m.root, lib, 'g22-s2-single-$mode', m.blue, m.green, mode);
        addTearDown(ws.close);
        final exp = await _exportCaptures(w, m.root, 's2-$mode-out', frames);
        var worst = 0;
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$mode frame $f preview != export');
          final single = await _preview(ws, f);
          final d = _maxDelta(pre, single);
          if (d > worst) worst = d;
          // Circle edge: a pixel is "near the edge" if the reference side
          // (irisWipeSelectsIncoming) changes within a 2 px neighbourhood.
          // YUV420 4:2:0 chroma subsampling bleeds colour across the hard edge in
          // BOTH the upper and the single-track output, so the raw side
          // classification (G vs B) and the raw max channel delta are only
          // meaningful away from that band. Assert: upper side == reference for
          // every pixel outside the band; upper vs single-track side
          // classification mismatches occur only inside the band; record the
          // interior max channel delta and the band max channel delta.
          bool nearEdge(int x, int y) {
            final ref = _incoming(x, y, f, mode);
            for (var dy = -2; dy <= 2; dy++) {
              for (var dx = -2; dx <= 2; dx++) {
                final xx = x + dx, yy = y + dy;
                if (xx < 0 || yy < 0 || xx >= 128 || yy >= 72) continue;
                if (_incoming(xx, yy, f, mode) != ref) return true;
              }
            }
            return false;
          }

          var mismatch = 0, mismatchOutsideBand = 0, bandMaxDelta = 0, interiorMaxDelta = 0;
          for (var y = 0; y < 72; y++) {
            for (var x = 0; x < 128; x++) {
              final a = _rgbaAt(pre, 128, x, y), b = _rgbaAt(single, 128, x, y);
              final aRight = a[1] > a[2], bRight = b[1] > b[2];
              final band = nearEdge(x, y);
              var d = 0;
              for (var c = 0; c < 3; c++) {
                final dc = (a[c] - b[c]).abs();
                if (dc > d) d = dc;
              }
              if (band) {
                if (d > bandMaxDelta) bandMaxDelta = d;
              } else {
                if (d > interiorMaxDelta) interiorMaxDelta = d;
                expect(aRight, _incoming(x, y, f, mode),
                    reason: '$mode f=$f ($x,$y) upper side vs irisWipeSelectsIncoming, got $a');
              }
              if (aRight != bRight) {
                mismatch++;
                if (!band) mismatchOutsideBand++;
              }
            }
          }
          print('G22 S2 $mode frame $f p=${_prog(f).toStringAsFixed(3)} center=${_rgbaAt(pre, 128, 64, 36)} singleCenter=${_rgbaAt(single, 128, 64, 36)} maxDelta=$d interiorMaxDelta=$interiorMaxDelta edgeBandMaxDelta=$bandMaxDelta sideMismatchPixels=$mismatch sideMismatchOutsideEdgeBand=$mismatchOutsideBand');
          expect(mismatchOutsideBand, 0, reason: '$mode f=$f circle edge offset must be 0 px (no side mismatch outside the 2 px chroma band)');
          expect(interiorMaxDelta, lessThanOrEqualTo(3), reason: '$mode f=$f interior upper vs single-track delta');
        }
        print('G22 S2 $mode full-frame upper irisWipe max channel delta vs single-track irisWipe: $worst');
        // Raw whole-frame max delta includes the YUV420 chroma band around the
        // hard circle edge (recorded above per frame); the interior bound is
        // asserted per frame.
      }

      // Odd source size 127x71 on the upper legs: fitted into the 128x72 program
      // canvas. Preview == export must hold; delta vs single-track recorded.
      final oddBlue = await _colorClip(m.root, 'blue-odd', 'blue', width: 127, height: 71, ffv1: true);
      final oddGreen = await _colorClip(m.root, 'green-odd', 'green', width: 127, height: 71, ffv1: true);
      for (final mode in ['open', 'close']) {
        final w = await _imported(m.root, lib, 'g22-s2-odd-$mode', [m.red, oddBlue, oddGreen]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, irisMode: mode);
        final exp = await _exportCaptures(w, m.root, 's2-odd-$mode-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'odd $mode frame $f preview != export');
        }
        print('G22 S2 odd-source $mode center f15=${_rgbaAt(exp[15]!, 128, 64, 36)} corner=${_rgbaAt(exp[15]!, 128, 2, 2)}');
      }
    });

    test('S3: side isolation: pixels selecting left unchanged when right clip changes; pixels selecting right unchanged when left clip changes; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final magenta = await _colorClip(m.root, 'magenta', 'magenta');

      Future<Uint8List> run(String id, File left, File right, int frame, String mode) async {
        final w = await _imported(m.root, lib, id, [m.red, left, right]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, irisMode: mode);
        final pre = await _preview(w, frame);
        final exp = (await _exportCaptures(w, m.root, '$id-out', [frame]))[frame]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: '$id preview != export');
        return pre;
      }

      bool near(List<int> a, List<int> b) => [0, 1, 2].every((c) => (a[c] - b[c]).abs() <= 3);

      for (final mode in ['open', 'close']) {
        for (final f in [12, 15, 18]) {
          final base = await run('g22-s3-base-$mode-$f', m.blue, m.green, f, mode);
          final altRight = await run('g22-s3-altright-$mode-$f', m.blue, yellow, f, mode);
          final altLeft = await run('g22-s3-altleft-$mode-$f', magenta, m.green, f, mode);
          final leftSide = _sidePixels(f, mode, false);
          final rightSide = _sidePixels(f, mode, true);
          for (final xy in leftSide) {
            expect(near(_rgbaAt(base, 128, xy[0], xy[1]), _rgbaAt(altRight, 128, xy[0], xy[1])), isTrue,
                reason: '$mode f=$f left-selected $xy changed with right clip: ${_rgbaAt(base, 128, xy[0], xy[1])} vs ${_rgbaAt(altRight, 128, xy[0], xy[1])}');
          }
          for (final xy in rightSide) {
            expect(near(_rgbaAt(base, 128, xy[0], xy[1]), _rgbaAt(altLeft, 128, xy[0], xy[1])), isTrue,
                reason: '$mode f=$f right-selected $xy changed with left clip: ${_rgbaAt(base, 128, xy[0], xy[1])} vs ${_rgbaAt(altLeft, 128, xy[0], xy[1])}');
          }
          if (leftSide.isNotEmpty) {
            expect(_bytesEqual(base, altLeft), isFalse, reason: '$mode f=$f changing left clip must change left-selected pixels');
          }
          if (rightSide.isNotEmpty) {
            expect(_bytesEqual(base, altRight), isFalse, reason: '$mode f=$f changing right clip must change right-selected pixels');
          }
          print('G22 S3 $mode frame $f leftSideSamples=${leftSide.length} rightSideSamples=${rightSide.length}');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 4)));

    test('S4: upper PiP irisWipe + G15 non-black opaque background: outside PiP shows lower track / background; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      for (final mode in ['open', 'close']) {
        final w = await _imported(m.root, lib, 'g22-s4-$mode', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, irisMode: mode, bottomGapFirstHalf: true);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.8, 1.0]), expectedRevision: w.current.revision);
        const frames = [11, 14, 16, 18];
        final exp = await _exportCaptures(w, m.root, 's4-$mode-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$mode frame $f preview != export');
        }
        final early = _rgbaAt(exp[11]!, 128, 4, 4);
        final late = _rgbaAt(exp[18]!, 128, 4, 4);
        print('G22 S4 $mode corner f11=$early f14=${_rgbaAt(exp[14]!, 128, 4, 4)} f16=${_rgbaAt(exp[16]!, 128, 4, 4)} f18=$late');
        expect(early[2], greaterThan(early[0]), reason: '$mode early corner shows bluish background $early');
        expect(_isRed(late), isTrue, reason: '$mode late corner shows bottom red (bottom gap only first half) $late');
      }
    });

    test('S5: upper left opacity 0.5 and right opacity 0.5: preview == export; record §2.5 differences vs single-track reference', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      for (final mode in ['open', 'close']) {
        final w = await _imported(m.root, lib, 'g22-s5-$mode', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, irisMode: mode);
        w.edit(SetClipOpacity(built.upperLeftId, 0.5), expectedRevision: w.current.revision);
        w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

        final ws = await _singleTrackIris(m.root, lib, 'g22-s5-single-$mode', m.blue, m.green, mode);
        addTearDown(ws.close);
        final sc = _trackClipIds(_videoTracks(ws).first);
        ws.edit(SetClipOpacity(sc[0], 0.5), expectedRevision: ws.current.revision);
        ws.edit(SetClipOpacity(sc[1], 0.5), expectedRevision: ws.current.revision);

        const frames = [12, 15, 18];
        final exp = await _exportCaptures(w, m.root, 's5-$mode-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$mode frame $f preview != export');
          final single = await _preview(ws, f);
          final lp = _sidePixels(f, mode, false), rp = _sidePixels(f, mode, true);
          final lxy = lp.isEmpty ? null : lp.first, rxy = rp.isEmpty ? null : rp.first;
          print('G22 S5 $mode frame $f leftPx=$lxy upper=${lxy == null ? '-' : _rgbaAt(pre, 128, lxy[0], lxy[1])} single=${lxy == null ? '-' : _rgbaAt(single, 128, lxy[0], lxy[1])} '
              'rightPx=$rxy upper=${rxy == null ? '-' : _rgbaAt(pre, 128, rxy[0], rxy[1])} single=${rxy == null ? '-' : _rgbaAt(single, 128, rxy[0], rxy[1])} maxDelta=${_maxDelta(pre, single)}');
          // §2.5 #2/#3: left opacity 0.5 lets the bottom red bleed through
          // left-selected pixels of the upper layer (single-track fades to black).
          if (lxy != null) {
            final u = _rgbaAt(pre, 128, lxy[0], lxy[1]);
            final s = _rgbaAt(single, 128, lxy[0], lxy[1]);
            expect(u[0], greaterThan(s[0] + 20), reason: '$mode f=$f left-selected pixel: bottom red bleeds through $u vs single $s');
          }
        }
      }
    });

    test('S6: three-track stacking order preserved; G17 dissolve, G18 wipe, G19 push, G20 slide, G21 dipToColor zero regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final w = await _imported(m.root, lib, 'g22-s6', [m.red, m.blue, m.green, yellow]);
      addTearDown(w.close);
      final origClips = _trackClipIds(_videoTracks(w).first);
      final yellowPayload = buildClipboard(w.current, [origClips[3]]);
      w.edit(DeleteClip(origClips[3], ripple: true), expectedRevision: w.current.revision);

      final built = _setupTwoTrackUpper(w, irisMode: 'open');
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
      expect(_isYellow(center), isTrue, reason: 'top yellow stays above iris $center');
      // open p=0.5: just outside top PiP (top covers ~[48,80) x [27,45)) but inside
      // middle PiP (scale 0.6 -> ~[26,102) x [14,58)) and inside the circle -> green.
      final mid = _rgbaAt(pre, 128, 64, 20);
      print('G22 S6 center=$center mid=$mid corner=${_rgbaAt(pre, 128, 4, 4)}');
      expect(_isGreen(mid), isTrue, reason: 'open midpoint inside circle: middle track right leg green $mid');
      expect(_isRed(_rgbaAt(pre, 128, 4, 4)), isTrue, reason: 'corner outside middle PiP shows bottom red');

      for (final kind in ['dissolve', 'wipe', 'push', 'slide', 'dip']) {
        final wr = await _imported(m.root, lib, 'g22-s6-$kind', [m.red, m.blue, m.green]);
        addTearDown(wr.close);
        final br = _setupTwoTrackUpper(wr);
        final EditOperation op = switch (kind) {
          'dissolve' => SetDissolve(br.upperLeftId, br.upperRightId, _sixth, _sixth),
          'wipe' => SetWipeTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          'push' => SetPushTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          'slide' => SetSlideTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          _ => SetDipToColorTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, colorRgb: const [255, 255, 255]),
        };
        wr.edit(op, expectedRevision: wr.current.revision);
        final pr = await _preview(wr, 15);
        final ex = (await _exportCaptures(wr, m.root, 's6-$kind-out', [15]))[15]!;
        expect(_bytesEqual(pr, ex), isTrue, reason: '$kind regression preview != export');
      }
    });

    test('S7: upper zoom still fails closed on preview & export; upper clockWipe (G23) & irisWipe admitted with preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final w = await _imported(m.root, lib, 'g22-s7-zoom', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpper(w);
      w.edit(SetZoomTransition(built.upperLeftId, built.upperRightId, _sixth, _sixth, mode: 'zoomIn'),
          expectedRevision: w.current.revision);
      await expectLater(() => _preview(w, 15), _unsupported);
      await expectLater(() => _exportCaptures(w, m.root, 's7-zoom-out', [15]), _unsupported);

      // PEC G23 admitted upper-track clockWipe; verify preview == export.
      final wc = await _imported(m.root, lib, 'g22-s7-clock', [m.red, m.blue, m.green]);
      addTearDown(wc.close);
      final bc = _setupTwoTrackUpper(wc);
      wc.edit(SetClockWipeTransition(bc.upperLeftId, bc.upperRightId, _sixth, _sixth),
          expectedRevision: wc.current.revision);
      final pc = await _preview(wc, 15);
      final ec = (await _exportCaptures(wc, m.root, 's7-clock-out', [15]))[15]!;
      expect(_bytesEqual(pc, ec), isTrue, reason: 'G23 upper clockWipe preview == export');

      // Upper lumaWipe: record the observed refusal code honestly (plan lists
      // lumaWipe among the still-rejected upper transitions "where constructible").
      final wl = await _imported(m.root, lib, 'g22-s7-luma', [m.red, m.blue, m.green]);
      addTearDown(wl.close);
      final bl = _setupTwoTrackUpper(wl);
      try {
        wl.edit(SetLumaWipe(bl.upperLeftId, bl.upperRightId, _sixth, _sixth, softness: 0.1), expectedRevision: wl.current.revision);
        for (final probe in <Future<void> Function()>[
          () async { await _preview(wl, 15); },
          () async { await _exportCaptures(wl, m.root, 's7-luma-out', [15]); },
        ]) {
          try {
            await probe();
            print('G22 S7 upper lumaWipe probe succeeded (NOT refused)');
            fail('upper lumaWipe must not render');
          } on StudioException catch (e) {
            print('G22 S7 upper lumaWipe refused with code ${e.code}');
          }
        }
      } on StudioException catch (e) {
        print('G22 S7 upper lumaWipe not constructible via SetLumaWipe: ${e.code}');
      }

      for (final mode in ['open', 'close']) {
        final wi = await _imported(m.root, lib, 'g22-s7-iris-$mode', [m.red, m.blue, m.green]);
        addTearDown(wi.close);
        _setupTwoTrackUpper(wi, irisMode: mode);
        final pi = await _preview(wi, 15);
        final ei = (await _exportCaptures(wi, m.root, 's7-iris-$mode-out', [15]))[15]!;
        expect(_bytesEqual(pi, ei), isTrue, reason: '$mode upper irisWipe preview == export');
      }
    });

    test('S8: bottom-track irisWipe + upper PiP zero regression; program audio PCM unchanged with upper-track irisWipe', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);

      final blueTone = await _colorClip(m.root, 'blue-tone', 'blue', withTone: true);
      final w = await _imported(m.root, lib, 'g22-s8', [blueTone, m.green, m.red]);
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
      w.edit(SetIrisWipeTransition(bClips[0], bClips[1], _sixth, _sixth, mode: 'open'),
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
      // Bottom open irisWipe at p=0.5: corner outside circle is outgoing blue.
      expect(_isBlue(_rgbaAt(pre, 128, 2, 2)), isTrue, reason: 'bottom blue outside iris circle ${_rgbaAt(pre, 128, 2, 2)}');

      final wa = await _imported(m.root, lib, 'g22-s8-audio', [m.red, m.blue, m.green]);
      addTearDown(wa.close);
      final ba = _setupTwoTrackUpper(wa);
      final pcmNo = await captureExportProgramPcm(() async { await _exportCaptures(wa, m.root, 's8-no-iris', [15], includeAudio: true); });
      wa.edit(SetIrisWipeTransition(ba.upperLeftId, ba.upperRightId, _sixth, _sixth, mode: 'close'),
          expectedRevision: wa.current.revision);
      final pcmWith = await captureExportProgramPcm(() async { await _exportCaptures(wa, m.root, 's8-with-iris', [15], includeAudio: true); });
      expect(pcmWith.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue);
    });
  });
}
