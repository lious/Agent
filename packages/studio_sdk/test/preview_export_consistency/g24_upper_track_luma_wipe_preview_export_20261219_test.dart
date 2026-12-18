import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G24: Single-track copy filter fix for studio.fx/lumaWipe +
/// upper-track lumaWipe with premultiplied geometric coverage blending,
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
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${width}x$height:r=30:d=$durationSeconds',
    if (withTone) ...['-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=$durationSeconds'],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', oddYuv444 ? 'yuv444p' : 'yuv420p',
    if (oddYuv444) ...['-qp', '0'],
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ];
  final r = await Process.run('ffmpeg', args);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

/// Horizontal luma gradient clip so lumaWipe weight sweeps smoothly across x.
Future<File> _lumaGradientClip(
  Directory root,
  String name, {
  int width = 128,
  int height = 72,
  int durationSeconds = 1,
  bool oddYuv444 = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=black:s=${width}x$height:r=30:d=$durationSeconds',
    '-vf',
    "format=yuv444p,geq=lum='16+219*X/W':cb=128:cr=128,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited",
    '-c:v', 'libx264', '-pix_fmt', oddYuv444 ? 'yuv444p' : 'yuv420p',
    if (oddYuv444) ...['-qp', '0'],
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an',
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
  bool withLumaWipe = false,
  double softness = 0.1,
  bool invert = false,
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

  if (withLumaWipe) {
    w.edit(
      SetLumaWipe(
        upperLeftId,
        upperRightId,
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
        softness: softness,
        invert: invert,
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

Future<StudioWorkspace> _singleTrackLuma(
  Directory root,
  String lib,
  String id,
  File left,
  File right, {
  double softness = 0.1,
  bool invert = false,
}) async {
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
    SetLumaWipe(
      c[0],
      c[1],
      Q(BigInt.one, BigInt.from(6)),
      Q(BigInt.one, BigInt.from(6)),
      softness: softness,
      invert: invert,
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
bool _isYellow(List<int> p) => p[0] > 180 && p[1] > 180 && p[2] < 60;

({int maxDelta, double meanDelta}) _rgbDiffStats(Uint8List a, Uint8List b) {
  var maxD = 0;
  var sum = 0;
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    for (var ch = 0; ch < 3; ch++) {
      final d = (a[i + ch] - b[i + ch]).abs();
      if (d > maxD) maxD = d;
      sum += d;
      count++;
    }
  }
  return (maxDelta: maxD, meanDelta: count == 0 ? 0.0 : sum / count);
}

final _unsupported = throwsA(
  isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
);

final _sixth = Q(BigInt.one, BigInt.from(6));

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File black, File blue, File green, File darkGray, File grad})> media(String tag, {bool tone = false}) async {
    final root = Directory.systemTemp.createTempSync('g24-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      black: await _colorClip(root, 'black', 'black'),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
      darkGray: await _colorClip(root, 'darkgray', '0x303030'),
      grad: await _lumaGradientClip(root, 'grad'),
    );
  }

  group('PEC G24 upper-track lumaWipe preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper PiP lumaWipe invert false & true, early/mid/late: preview == export; outside PiP shows bottom red', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      const frames = [12, 15, 18];
      for (final invert in [false, true]) {
        final w = await _imported(m.root, lib, 'g24-s1-$invert', [m.red, m.blue, m.grad]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, withLumaWipe: true, softness: 0.1, invert: invert);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        final exp = await _exportCaptures(w, m.root, 's1-$invert-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'invert=$invert frame $f preview != export');
          for (final xy in const [[4, 4], [123, 4], [4, 67], [123, 67]]) {
            expect(_isRed(_rgbaAt(pre, 128, xy[0], xy[1])), isTrue,
                reason: 'invert=$invert f=$f corner $xy must show bottom red');
          }
          final leftIn = _rgbaAt(pre, 128, 38, 36);
          final rightIn = _rgbaAt(pre, 128, 90, 36);
          print('G24 S1 invert=$invert f=$f corner=${_rgbaAt(pre, 128, 4, 4)} leftPip=$leftIn rightPip=$rightIn');
          if (f == 15) {
            if (!invert) {
              expect(leftIn[2], greaterThan(leftIn[0] + 40), reason: 'invert=false mid leftPiP stays blue');
              expect(rightIn[0], greaterThan(100), reason: 'invert=false mid rightPiP reveals bright incoming');
            } else {
              expect(rightIn[2], greaterThan(rightIn[0] + 40), reason: 'invert=true mid rightPiP stays blue');
              expect(leftIn[2], lessThan(100), reason: 'invert=true mid leftPiP reveals dark incoming');
            }
          }
        }
      }
    });

    test('S2: upper full-frame opacity 1, invert false & true, early/mid/late: preview == export; vs single-track reference max delta <= 3; odd 127x71 lossless source', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const frames = [12, 15, 18];
      for (final pair in [('blue-green', m.blue, m.green), ('gray-grad', m.darkGray, m.grad)]) {
      for (final invert in [false, true]) {
        final w = await _imported(m.root, lib, 'g24-s2-${pair.$1}-$invert', [m.black, pair.$2, pair.$3]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, withLumaWipe: true, softness: 0.1, invert: invert);
        final ws = await _singleTrackLuma(m.root, lib, 'g24-s2-single-${pair.$1}-$invert', pair.$2, pair.$3, softness: 0.1, invert: invert);
        addTearDown(ws.close);

        final exp = await _exportCaptures(w, m.root, 's2-${pair.$1}-$invert-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'invert=$invert f=$f preview != export');
          final ref = await _preview(ws, f);
          final stats = _rgbDiffStats(pre, ref);
          print('G24 S2 ${pair.$1} invert=$invert f=$f maxDelta=${stats.maxDelta} meanDelta=${stats.meanDelta.toStringAsFixed(4)}');
          expect(stats.maxDelta, lessThanOrEqualTo(3),
              reason: '${pair.$1} invert=$invert f=$f max channel delta ${stats.maxDelta} > 3 vs single-track reference');
        }
      }
      }

      final oddBlue = await _colorClip(m.root, 'odd-blue', 'blue', width: 127, height: 71, oddYuv444: true);
      final oddGrad = await _lumaGradientClip(m.root, 'odd-grad', width: 127, height: 71, oddYuv444: true);
      final wo = await _imported(m.root, lib, 'g24-s2-odd', [m.red, oddBlue, oddGrad]);
      addTearDown(wo.close);
      _setupTwoTrackUpper(wo, withLumaWipe: true, softness: 0.1, invert: false);
      final expOdd = await _exportCaptures(wo, m.root, 's2-odd-out', [15]);
      final preOdd = await _preview(wo, 15);
      expect(_bytesEqual(preOdd, expOdd[15]!), isTrue, reason: 'odd 127x71 source preview != export');
    });

    test('S3: softness min 0.001 and max 0.5: preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      for (final softness in [0.001, 0.5]) {
        final w = await _imported(m.root, lib, 'g24-s3-$softness', [m.red, m.blue, m.grad]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, withLumaWipe: true, softness: softness, invert: false);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        final exp = await _exportCaptures(w, m.root, 's3-$softness-out', [12, 15, 18]);
        for (final f in [12, 15, 18]) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'softness=$softness f=$f preview != export');
        }
      }
    });

    test('S4: upper PiP lumaWipe + G15 non-black opaque background: outside PiP shows background/lower track; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      for (final invert in [false, true]) {
        final w = await _imported(m.root, lib, 'g24-s4-$invert', [m.red, m.blue, m.grad]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, withLumaWipe: true, softness: 0.1, invert: invert, bottomGapFirstHalf: true);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.8, 1.0]), expectedRevision: w.current.revision);
        const frames = [11, 14, 16, 18];
        final exp = await _exportCaptures(w, m.root, 's4-$invert-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'invert=$invert f=$f preview != export');
        }
        final early = _rgbaAt(exp[11]!, 128, 4, 4);
        final late = _rgbaAt(exp[18]!, 128, 4, 4);
        print('G24 S4 invert=$invert corner f11=$early f18=$late');
        expect(early[2], greaterThan(early[0]), reason: 'early corner shows bluish G15 background');
        expect(_isRed(late), isTrue, reason: 'late corner shows bottom red');
      }
    });

    test('S5: upper left opacity 0.5 & right opacity 0.5: preview == export; record §2.6 differences vs single-track reference', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      for (final invert in [false, true]) {
        final w = await _imported(m.root, lib, 'g24-s5-$invert', [m.red, m.blue, m.grad]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, withLumaWipe: true, softness: 0.1, invert: invert);
        w.edit(SetClipOpacity(built.upperLeftId, 0.5), expectedRevision: w.current.revision);
        w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

        final ws = await _singleTrackLuma(m.root, lib, 'g24-s5-single-$invert', m.blue, m.grad, softness: 0.1, invert: invert);
        addTearDown(ws.close);
        final sc = _trackClipIds(_videoTracks(ws).first);
        ws.edit(SetClipOpacity(sc[0], 0.5), expectedRevision: ws.current.revision);
        ws.edit(SetClipOpacity(sc[1], 0.5), expectedRevision: ws.current.revision);

        const frames = [12, 15, 18];
        final exp = await _exportCaptures(w, m.root, 's5-$invert-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'invert=$invert f=$f preview != export');
          final single = await _preview(ws, f);
          final stats = _rgbDiffStats(pre, single);
          final upperPx = _rgbaAt(pre, 128, 64, 36);
          final singlePx = _rgbaAt(single, 128, 64, 36);
          print('G24 S5 invert=$invert f=$f upperCenter=$upperPx singleCenter=$singlePx maxDelta=${stats.maxDelta}');
          expect(upperPx[0], greaterThan(singlePx[0] + 20),
              reason: 'bottom red bleeds through semi-transparent upper layer');
        }
      }
    });

    test('S6: bottom-track lumaWipe + upper PiP succeeds on both preview and export with byte-exact parity (filter fix)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final w = await _imported(m.root, lib, 'g24-s6', [m.blue, m.grad, m.red]);
      addTearDown(w.close);
      final v0 = _videoTracks(w).first;
      final v0Id = v0['id'] as String;
      final orig = _trackClipIds(v0);
      final redPayload = buildClipboard(w.current, [orig[2]]);
      w.edit(DeleteClip(orig[2], ripple: true), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
      final gradPayload = buildClipboard(w.current, [orig[1]]);
      w.edit(DeleteClip(orig[1], ripple: false), expectedRevision: w.current.revision);
      w.edit(PasteClips(gradPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
      final bClips = _trackClipIds(_videoTracks(w).first);
      w.edit(SetLumaWipe(bClips[0], bClips[1], _sixth, _sixth, softness: 0.1, invert: false),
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
      w.edit(SetClipTransform(topRedId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
          expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's6-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue, reason: 'bottom lumaWipe + upper PiP preview != export');
      expect(_isRed(_rgbaAt(pre, 128, 64, 36)), isTrue, reason: 'upper red PiP center');
      expect(_isBlue(_rgbaAt(pre, 128, 8, 36)), isTrue, reason: 'bottom blue on dark left side');
      expect(_rgbaAt(pre, 128, 120, 36)[0], greaterThan(150), reason: 'bottom bright incoming on right side');
    });

    test('S7: three-track stacking order preserved; G17-G23 upper transitions zero regression; upper zoom still refused', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');

      final w3 = await _imported(m.root, lib, 'g24-s7-3t', [m.red, m.blue, m.grad, yellow]);
      addTearDown(w3.close);
      final origClips = _trackClipIds(_videoTracks(w3).first);
      final yellowPayload = buildClipboard(w3.current, [origClips[3]]);
      w3.edit(DeleteClip(origClips[3], ripple: true), expectedRevision: w3.current.revision);
      final built = _setupTwoTrackUpper(w3, withLumaWipe: true, softness: 0.1, invert: false);
      _pip(w3, built.upperLeftId, built.upperRightId, 0.6);

      final v2 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w3).first)) as Map);
      final v2Id = const Uuid().v7();
      v2['id'] = v2Id;
      v2['items'] = <dynamic>[];
      v2['order'] = 2;
      v2['name'] = 'Video 3';
      w3.edit(AddTrack(v2), expectedRevision: w3.current.revision);
      w3.edit(PasteClips(yellowPayload, at: Q.of(0), targetTrackMap: {built.bottomTrackId: v2Id}),
          expectedRevision: w3.current.revision);
      final topYellowId = _trackClipIds(_videoTracks(w3).singleWhere((t) => t['id'] == v2Id)).single;
      w3.edit(SetClipTransform(topYellowId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
          expectedRevision: w3.current.revision);

      final pre3 = await _preview(w3, 15);
      final exp3 = (await _exportCaptures(w3, m.root, 's7-3t-out', [15]))[15]!;
      expect(_bytesEqual(pre3, exp3), isTrue);
      expect(_isYellow(_rgbaAt(pre3, 128, 64, 36)), isTrue, reason: 'V2 yellow on top');
      expect(_isRed(_rgbaAt(pre3, 128, 4, 4)), isTrue, reason: 'V0 red outside V1 PiP');

      final wz = await _imported(m.root, lib, 'g24-s7-zoom', [m.red, m.blue, m.grad]);
      addTearDown(wz.close);
      final bz = _setupTwoTrackUpper(wz);
      wz.edit(SetZoomTransition(bz.upperLeftId, bz.upperRightId, _sixth, _sixth, mode: 'zoomIn'),
          expectedRevision: wz.current.revision);
      await expectLater(() => _preview(wz, 15), _unsupported);
      await expectLater(() => _exportCaptures(wz, m.root, 's7-zoom-out', [15]), _unsupported);

      final wc = await _imported(m.root, lib, 'g24-s7-clock', [m.red, m.blue, m.grad]);
      addTearDown(wc.close);
      final bc = _setupTwoTrackUpper(wc);
      wc.edit(SetClockWipeTransition(bc.upperLeftId, bc.upperRightId, _sixth, _sixth, direction: 'clockwise'),
          expectedRevision: wc.current.revision);
      final pc = await _preview(wc, 15);
      final ec = (await _exportCaptures(wc, m.root, 's7-clock-out', [15]))[15]!;
      expect(_bytesEqual(pc, ec), isTrue, reason: 'G23 clockWipe zero regression');
    });

    test('S8: single-track bottom lumaWipe zero regression; program audio PCM unchanged with/without upper lumaWipe', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);

      final ws = await _singleTrackLuma(m.root, lib, 'g24-s8-single', m.blue, m.grad, softness: 0.1, invert: false);
      addTearDown(ws.close);
      final preS = await _preview(ws, 15);
      final expS = (await _exportCaptures(ws, m.root, 's8-single-out', [15]))[15]!;
      expect(_bytesEqual(preS, expS), isTrue, reason: 'single-track lumaWipe preview == export');

      final wa = await _imported(m.root, lib, 'g24-s8-audio', [m.red, m.blue, m.grad]);
      addTearDown(wa.close);
      final ba = _setupTwoTrackUpper(wa);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wa, m.root, 's8-no-luma', [15], includeAudio: true);
      });
      wa.edit(SetLumaWipe(ba.upperLeftId, ba.upperRightId, _sixth, _sixth, softness: 0.1, invert: true),
          expectedRevision: wa.current.revision);
      final pcmWith = await captureExportProgramPcm(() async {
        await _exportCaptures(wa, m.root, 's8-with-luma', [15], includeAudio: true);
      });
      expect(pcmWith.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
